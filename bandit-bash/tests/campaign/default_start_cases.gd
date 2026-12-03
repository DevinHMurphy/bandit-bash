# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     default_start_cases.gd
# Author:
# Created:  December 2, 2026
# Modified: December 2, 2026
# ==============================================================================

extends RefCounted
## Units starting on their defaults for tests/campaign/run_all.gd, on real runs from the real
## catalog: every faction's starting army, every recruit and a new run hold no items; placement,
## the Armory, dismissal and both hand-overs onto a showing default need no convoy room and
## displace nothing; re-gearing reveals and covers the default, which can't be moved; the Pouch
## refuses every Basic weapon, a modified copy included; old saves' Basic items, in a slot, a
## Pouch or a saved recruit, load and move as before. Reports each case through the check
## callable it is given.
##
## @tutorial(Default weapon plan): docs/plans/2026-12-02-default-weapon.md

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "campaign"

const Fixture = preload("res://tests/campaign/node_fixture.gd")

# Any fixed seed: no check depends on what it draws.
const RUN_SEED: int = 0xDE_FA02

# Gold a staged seat holds, enough for anything stocked. Units: gold.
const RICH: int = 1000

# A Basic weapon and a Common one of the same type, for the Pouch and old-save cases.
const BASIC_SWORD: String = "simple_sword"
const COMMON_POTION: String = "potion"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER

# A modification staged on a Basic weapon: +1 damage.
const MOD_DAMAGE: float = 1.0

var _report: Callable
var _catalog: EffectCatalog.Index = null


func _init(check: Callable) -> void:
	_report = check


func run() -> void:
	_catalog = EffectCatalog.index()
	_check("defaults: the catalog loads", _catalog != null)
	if _catalog == null:
		return
	_test_starting_armies()
	_test_recruits()
	_test_new_run()
	_test_placement()
	_test_armory()
	_test_dismissal()
	_test_guildhall_hand_over()
	_test_event_hand_over()
	_test_regear()
	_test_pouch_rule()
	_test_old_items()


func _test_starting_armies() -> void:
	var wrong: PackedStringArray = []
	var built: int = 0
	for resource: Resource in _catalog.all_of(EffectCatalog.Kind.FACTION):
		var faction: FactionDefinition = resource as FactionDefinition
		for commander_id: String in faction.commander_ids:
			var ids: InstanceIdAllocator = InstanceIdAllocator.new()
			var army: StartingArmy = StartingArmy.build(_catalog, faction.id, commander_id, ids)
			built += 1
			if not army.items.is_empty():
				wrong.append("%s holds %d items" % [commander_id, army.items.size()])
			for unit: UnitInstance in army.units:
				if not unit.item_ids().is_empty() or unit.default_weapon(_catalog) == null:
					wrong.append("%s: %s" % [unit.instance_id, unit.item_ids()])
	_check("start: every commander and starting unit is on its default and holds no item", (
			built > 0 and wrong.is_empty()
	), ", ".join(wrong))


func _test_recruits() -> void:
	var wrong: PackedStringArray = []
	var pool: PackedStringArray = RecruitOffer.pool(_catalog)
	for type_id: String in pool:
		var ids: InstanceIdAllocator = InstanceIdAllocator.new()
		var made: RecruitOffer = RecruitOffer.make(_catalog, type_id, "", 3, ids)
		if made == null:
			wrong.append("%s isn't made" % [type_id])
		elif not made.items.is_empty() or not made.unit.item_ids().is_empty():
			wrong.append("%s holds %s" % [type_id, made.unit.item_ids()])
		elif made.unit.default_weapon(_catalog) == null:
			wrong.append("%s has no default" % [type_id])
	_check("recruits: every recruit type joins on its default and holds no item", (
			not pool.is_empty() and wrong.is_empty()
	), ", ".join(wrong))
	var saved: RecruitOffer = RecruitOffer.restore(Fixture.json(
			RecruitOffer.make(_catalog, pool[0], "", 1, InstanceIdAllocator.new()).capture()
	))
	_check("recruits: a recruit on its default saves and loads with no items", (
			saved != null and saved.items.is_empty() and saved.unit.weapon_id.is_empty()
	))


func _test_new_run() -> void:
	var session: CampaignSession = Fixture.session(RUN_SEED)
	var seat_run: SeatRun = session.run.seat_run(0)
	var empty_slots: bool = true
	for unit: UnitInstance in seat_run.army:
		empty_slots = empty_slots and unit.item_ids().is_empty()
	var loaded: Loadout.LoadedUnit = _load(seat_run, seat_run.army[0])
	_check("run start: the run holds no items, and every unit fights with its default", (
			seat_run.items.is_empty() and seat_run.convoy.is_empty() and empty_slots
			and loaded.state != null
			and loaded.state.equipped_weapon_id == InstanceIdAllocator.default_weapon_id(
					seat_run.army[0].instance_id
			)
	), "%s" % [seat_run.items.keys()])


func _test_placement() -> void:
	var session: CampaignSession = Fixture.session(RUN_SEED)
	var seat_run: SeatRun = session.run.seat_run(0)
	_fill_convoy(seat_run, session.ids)
	var unit: UnitInstance = seat_run.army[0]
	var weapon: WeaponDefinition = _wieldable(unit, ItemDefinition.Rarity.COMMON)
	var item: ItemInstance = ItemInstance.new(session.ids.next_item_id(weapon.id), weapon.id)
	var scrap_it: ItemPlacement = ItemPlacement.new(
			ItemPlacement.Destination.EQUIP, unit.instance_id, true
	)
	_check("placement: nothing is displaced from a slot showing the default, so none is scrapped", (
			not scrap_it.validate(seat_run, weapon, _catalog).is_empty()
	), scrap_it.validate(seat_run, weapon, _catalog))
	var placement: ItemPlacement = ItemPlacement.new(
			ItemPlacement.Destination.EQUIP, unit.instance_id
	)
	var convoy_before: PackedStringArray = seat_run.convoy.duplicate()
	var problem: String = placement.validate(seat_run, weapon, _catalog)
	var first: int = session.run.fact_log.size()
	if problem.is_empty():
		placement.apply(session.run, 0, item, _catalog)
	var facts: Array[CampaignFact] = session.run.fact_log.slice(first)
	_check("placement: equipping onto the default needs no convoy room and covers it", (
			problem.is_empty() and unit.weapon_id == item.instance_id
			and seat_run.convoy == convoy_before
			and _kinds(facts) == [CampaignFact.Kind.GAINED, CampaignFact.Kind.ITEM_EQUIPPED]
			and facts[1].target_id == unit.instance_id
			and Fixture.is_whole(seat_run)
	), "%s %s" % [problem, _kinds(facts)])


func _test_armory() -> void:
	var session: CampaignSession = Fixture.session(RUN_SEED)
	Fixture.enter(session.run, CampaignGraph.NodeType.ARMORY)
	session.submit(OpenArmoryCommand.for_session(session, _catalog))
	var seat_run: SeatRun = session.run.seat_run(0)
	seat_run.gold = RICH
	_fill_convoy(seat_run, session.ids)
	var unit: UnitInstance = seat_run.army[0]
	var weapon: WeaponDefinition = _wieldable(unit, ItemDefinition.Rarity.COMMON)
	var entry: ArmoryStock.Entry = ArmoryStock.Entry.new(
			ArmoryStock.CATEGORY_WEAPON, weapon.id, session.ids.next_item_id(weapon.id), false
	)
	var stock: ArmoryStock = ArmoryStock.new()
	stock.entries.append(entry)
	stock.store(session.run)
	var trade_in: String = Armory.purchase_problem(
			session.run, 0, 0, unit.instance_id, true, _catalog
	)
	_check("armory: a default can't be traded in", (
			trade_in.contains("empty")
			and Armory.trade_in_value(seat_run, unit.instance_id, weapon, _catalog) == 0
	), trade_in)
	var price: int = Armory.price(seat_run, entry, _catalog)
	var gold_before: int = seat_run.gold
	var convoy_before: PackedStringArray = seat_run.convoy.duplicate()
	var bought: CampaignBatch = session.submit(ArmoryPurchaseCommand.for_session(
			session, 0, 0, unit.instance_id, false, _catalog
	))
	_check("armory: buying onto the default pays the full price and needs no convoy room", (
			not bought.is_rejected()
			and Fixture.kinds(bought) == [
				CampaignFact.Kind.ITEM_BOUGHT, CampaignFact.Kind.GAINED,
				CampaignFact.Kind.ITEM_EQUIPPED,
			]
			and seat_run.gold == gold_before - price
			and unit.weapon_id == entry.instance_id
			and seat_run.convoy == convoy_before
			and Fixture.is_whole(seat_run)
	), "%s %s" % [bought.rejected_reason, Fixture.kinds(bought)])


func _test_dismissal() -> void:
	var session: CampaignSession = Fixture.session(RUN_SEED)
	var seat_run: SeatRun = session.run.seat_run(0)
	_fill_convoy(seat_run, session.ids)
	var leaving: UnitInstance = seat_run.army[seat_run.army.size() - 1]
	var problem: String = RunOperations.dismiss_problem(
			session.run, 0, leaving.instance_id, _catalog
	)
	var convoy_before: PackedStringArray = seat_run.convoy.duplicate()
	var first: int = session.run.fact_log.size()
	if problem.is_empty():
		RunOperations.dismiss(session.run, 0, leaving.instance_id, "test")
	var facts: Array[CampaignFact] = session.run.fact_log.slice(first)
	_check("dismissal: a unit on its default leaves a full convoy as it was", (
			problem.is_empty() and seat_run.unit(leaving.instance_id) == null
			and seat_run.convoy == convoy_before
			and _kinds(facts) == [CampaignFact.Kind.UNIT_DISMISSED]
			and Fixture.is_whole(seat_run)
	), "%s %s" % [problem, _kinds(facts)])


func _test_guildhall_hand_over() -> void:
	var session: CampaignSession = Fixture.session(RUN_SEED)
	Fixture.enter(session.run, CampaignGraph.NodeType.GUILDHALL)
	session.submit(OpenGuildhallCommand.for_session(session, _catalog))
	var seat_run: SeatRun = session.run.seat_run(0)
	seat_run.gold = RICH
	var stock: GuildhallStock = GuildhallStock.pending(session.run)
	var index: int = stock.indexes_of(GuildhallStock.CATEGORY_RECRUIT)[0]
	var joining: RecruitOffer = Guildhall.recruit_for(session.run, 0, index, _catalog)
	while not Guildhall.is_army_full(session.run, 0, _catalog):
		seat_run.army.append(UnitInstance.new(
				session.ids.next_unit_id("Filler"), seat_run.army[1].unit_type_id
		))
	var leaving: UnitInstance = _holder_for(seat_run, joining)
	var weapon_id: String = Fixture.give_weapon(
			seat_run, leaving, joining.unit.default_weapon(_catalog).id, session.ids
	)
	_fill_convoy(seat_run, session.ids)
	var listed: PackedStringArray = Guildhall.hand_over_items(
			session.run, 0, leaving.instance_id, joining
	)
	var plan: Dictionary[String, int] = Guildhall.best_fit(
			session.run, 0, index, leaving.instance_id, _catalog
	)
	var placed: int = plan.get(weapon_id, -1)
	_check("guildhall: the hand-over lists the leaver's items only; Best fit hands its weapon", (
			listed == PackedStringArray([weapon_id])
			and placed == Guildhall.HandOver.RECRUIT
	), "%s %s" % [listed, plan])
	var command: GuildhallPurchaseCommand = GuildhallPurchaseCommand.new(0, index)
	command.replaced_id = leaving.instance_id
	command.hand_over.assign(plan)
	command.catalog = _catalog
	var convoy_before: PackedStringArray = seat_run.convoy.duplicate()
	var bought: CampaignBatch = session.submit(command)
	var joined: UnitInstance = seat_run.unit(joining.unit.instance_id)
	_check("guildhall: the weapon handed over covers the recruit's default; the convoy holds", (
			not bought.is_rejected() and joined != null and joined.weapon_id == weapon_id
			and seat_run.convoy == convoy_before and Fixture.is_whole(seat_run)
	), bought.rejected_reason)


func _test_event_hand_over() -> void:
	var session: CampaignSession = Fixture.session(RUN_SEED)
	var seat_run: SeatRun = session.run.seat_run(0)
	var joining: RecruitOffer = RecruitOffer.make(
			_catalog, seat_run.army[1].unit_type_id, "", 1, session.ids
	)
	var leaving: UnitInstance = seat_run.army[1]
	var weapon_id: String = Fixture.give_weapon(
			seat_run, leaving, joining.unit.default_weapon(_catalog).id, session.ids
	)
	_fill_convoy(seat_run, session.ids)
	var hand_over: Dictionary[String, int] = {weapon_id: Guildhall.HandOver.RECRUIT}
	var problem: String = EventHandOver.problem(seat_run, leaving, joining, hand_over, _catalog)
	_check("event hand-over: a weapon handed onto a default displaces nothing to the convoy", (
			problem.is_empty()
			and EventHandOver.displaced(seat_run, leaving, joining, hand_over, _catalog).is_empty()
			and EventHandOver.convoy_count(seat_run, leaving, joining, hand_over, _catalog) == 0
	), problem)
	var taken: PackedStringArray = EventHandOver.set_aside(
			session.run, 0, leaving.instance_id, hand_over, _catalog
	)
	RunOperations.dismiss(session.run, 0, leaving.instance_id, "test", joining.unit.instance_id)
	RunOperations.recruit(session.run, 0, joining, "test", leaving.instance_id)
	var convoy_before: PackedStringArray = seat_run.convoy.duplicate()
	var first: int = session.run.fact_log.size()
	EventHandOver.hand_to(session.run, 0, joining.unit, taken, _catalog)
	var facts: Array[CampaignFact] = session.run.fact_log.slice(first)
	_check("event hand-over: the newcomer takes the weapon over its default", (
			joining.unit.weapon_id == weapon_id and seat_run.convoy == convoy_before
			and _kinds(facts) == [CampaignFact.Kind.ITEM_EQUIPPED]
			and facts[0].target_id == joining.unit.instance_id
			and Fixture.is_whole(seat_run)
	), str(_kinds(facts)))


func _test_regear() -> void:
	var session: CampaignSession = _at_camp()
	var seat_run: SeatRun = session.run.seat_run(0)
	var holder: UnitInstance = seat_run.army[0]
	var other: UnitInstance = _same_weapons(seat_run, holder)
	var weapon_id: String = Fixture.give_weapon(
			seat_run, holder, holder.default_weapon(_catalog).id, session.ids
	)
	var out: CampaignBatch = session.submit(RegearCommand.new(0, weapon_id))
	var revealed: Loadout.LoadedUnit = _load(seat_run, holder)
	_check("re-gear: moving the weapon out reveals the default, which the unit fights with", (
			not out.is_rejected() and holder.weapon_id.is_empty()
			and seat_run.convoy.has(weapon_id)
			and revealed.state.equipped_weapon_id == InstanceIdAllocator.default_weapon_id(
					holder.instance_id
			)
	), out.rejected_reason)
	var moved: CampaignBatch = session.submit(RegearCommand.new(
			0, weapon_id, other.instance_id, Loadout.Slot.WEAPON
	))
	_check("re-gear: a weapon moved onto a default covers it, and nothing goes back", (
			not moved.is_rejected() and other.weapon_id == weapon_id
			and seat_run.convoy.is_empty()
			and Fixture.kinds(moved) == [CampaignFact.Kind.ITEM_EQUIPPED]
			and Fixture.is_whole(seat_run)
	), "%s %s" % [moved.rejected_reason, Fixture.kinds(moved)])
	var default_id: String = InstanceIdAllocator.default_weapon_id(holder.instance_id)
	var picked: CampaignBatch = session.submit(RegearCommand.new(0, default_id))
	var stowed: CampaignBatch = session.submit(RegearCommand.new(
			0, default_id, other.instance_id, Loadout.Slot.POUCH
	))
	_check("re-gear: a default is no item, so it can't be moved", (
			picked.is_rejected() and picked.rejected_reason.contains("default")
			and stowed.is_rejected() and holder.weapon_id.is_empty()
	), "%s; %s" % [picked.rejected_reason, stowed.rejected_reason])


func _test_pouch_rule() -> void:
	var session: CampaignSession = _at_camp()
	var seat_run: SeatRun = session.run.seat_run(0)
	var unit: UnitInstance = _sword_unit(seat_run)
	var basic: WeaponDefinition = _catalog.weapon(BASIC_SWORD)
	var common: WeaponDefinition = _wieldable(unit, ItemDefinition.Rarity.COMMON)
	_check("pouch: a Basic weapon can't be stowed; a Common one can", (
			not Regear.fits(unit, Loadout.Slot.POUCH, basic, _catalog)
			and Regear.fits(unit, Loadout.Slot.WEAPON, basic, _catalog)
			and Regear.fits(unit, Loadout.Slot.POUCH, common, _catalog)
	), Regear.fit_problem(unit, Loadout.Slot.POUCH, basic, _catalog))
	var modified_id: String = Fixture.add_to_convoy(seat_run, BASIC_SWORD, session.ids)
	seat_run.items[modified_id].stat_deltas.append(
			ItemInstance.StatDelta.new(DamageStage.Key.ATTACK, MOD_DAMAGE, "test", "Test")
	)
	var refused: CampaignBatch = session.submit(RegearCommand.new(
			0, modified_id, unit.instance_id, Loadout.Slot.POUCH
	))
	_check("pouch: a modified Basic weapon is refused too", (
			refused.is_rejected() and refused.rejected_reason.contains("Basic")
			and unit.pouch_id.is_empty() and seat_run.convoy.has(modified_id)
	), refused.rejected_reason)
	var old_id: String = Fixture.give_pouch(seat_run, unit, BASIC_SWORD, session.ids)
	var loaded: Loadout.LoadedUnit = _load(seat_run, unit)
	_check("pouch: an old save's Basic weapon in the Pouch stays and loads stowed", (
			loaded.problems.is_empty() and loaded.state.stowed_weapon_id == old_id
	), ", ".join(loaded.problems))
	var out: CampaignBatch = session.submit(RegearCommand.new(0, old_id))
	var back: CampaignBatch = session.submit(RegearCommand.new(
			0, old_id, unit.instance_id, Loadout.Slot.POUCH
	))
	_check("pouch: once moved out, an old Basic weapon can't go back", (
			not out.is_rejected() and back.is_rejected() and seat_run.convoy.has(old_id)
	), "%s; %s" % [out.rejected_reason, back.rejected_reason])


func _test_old_items() -> void:
	var session: CampaignSession = _at_camp()
	Fixture.stage_starting_weapons(session.run, session.ids)
	var resumed: CampaignRunState = Fixture.through_json(session.run)
	var seat_run: SeatRun = resumed.seat_run(0) if resumed != null else null
	var unit: UnitInstance = null if seat_run == null else seat_run.army[0]
	var loaded: Loadout.LoadedUnit = null if unit == null else _load(seat_run, unit)
	_check("old saves: Basic items load, and a unit fights with its own, not its default", (
			unit != null and not unit.weapon_id.is_empty()
			and seat_run.items.has(unit.weapon_id)
			and loaded.state.equipped_weapon_id == unit.weapon_id
	))
	if unit == null:
		return
	session.run = resumed
	var item_id: String = unit.weapon_id
	var gold_before: int = seat_run.gold
	var out: CampaignBatch = session.submit(RegearCommand.new(0, item_id))
	var scrapped: CampaignBatch = session.submit(ScrapItemCommand.new(0, item_id))
	_check("old saves: a Basic item moves to the convoy and scraps for 0", (
			not out.is_rejected() and not scrapped.is_rejected()
			and not seat_run.items.has(item_id) and seat_run.gold == gold_before
			and unit.weapon_id.is_empty()
	), "%s; %s" % [out.rejected_reason, scrapped.rejected_reason])
	var soldier: UnitInstance = seat_run.army[1]
	var old_recruit: RecruitOffer = RecruitOffer.make(
			_catalog, soldier.unit_type_id, "", 1, session.ids
	)
	var starting: String = soldier.default_weapon(_catalog).id
	var old_weapon: String = session.ids.next_item_id(starting)
	old_recruit.items[old_weapon] = ItemInstance.new(old_weapon, starting)
	old_recruit.unit.weapon_id = old_weapon
	var restored: RecruitOffer = RecruitOffer.restore(Fixture.json(old_recruit.capture()))
	_check("old saves: a recruit saved with its Basic weapon loads with it", (
			restored != null and restored.unit.weapon_id == old_weapon
			and restored.items.has(old_weapon)
	))


# A new run on the M1 army (node_fixture.gd's m1_session), whose commander has a lance wielder to
# pass a weapon to, inside a Camp.
func _at_camp() -> CampaignSession:
	var session: CampaignSession = Fixture.m1_session(RUN_SEED)
	Fixture.enter(session.run, CampaignGraph.NodeType.CAMP)
	return session


# Fills seat_run's convoy to its capacity with new Potions, ids from ids.
func _fill_convoy(seat_run: SeatRun, ids: InstanceIdAllocator) -> void:
	while not ItemPlacement.is_convoy_full(seat_run, _catalog):
		Fixture.add_to_convoy(seat_run, COMMON_POTION, ids)


# The first weapon of rarity unit can wield, in catalog order; null for none.
func _wieldable(unit: UnitInstance, rarity: ItemDefinition.Rarity) -> WeaponDefinition:
	var types: PackedStringArray = ItemPlacement.weapon_types_of(unit, _catalog)
	for resource: Resource in _catalog.all_of(EffectCatalog.Kind.WEAPON):
		var weapon: WeaponDefinition = resource as WeaponDefinition
		if weapon != null and weapon.rarity == rarity and types.has(weapon.weapon_type):
			return weapon
	return null


# seat_run's first living unit other than unit that wields every type unit's default is.
func _same_weapons(seat_run: SeatRun, unit: UnitInstance) -> UnitInstance:
	var weapon_type: String = unit.default_weapon(_catalog).weapon_type
	for other: UnitInstance in seat_run.army:
		if other != unit and ItemPlacement.weapon_types_of(other, _catalog).has(weapon_type):
			return other
	return null


# seat_run's first living unit that wields a sword; null for none.
func _sword_unit(seat_run: SeatRun) -> UnitInstance:
	for unit: UnitInstance in seat_run.army:
		if ItemPlacement.weapon_types_of(unit, _catalog).has(
				_catalog.weapon(BASIC_SWORD).weapon_type
		):
			return unit
	return null


# seat_run's first non-commander unit, the one that leaves for joining.
func _holder_for(seat_run: SeatRun, _joining: RecruitOffer) -> UnitInstance:
	for unit: UnitInstance in seat_run.army:
		if unit.instance_id != seat_run.commander_id:
			return unit
	return null


func _load(seat_run: SeatRun, unit: UnitInstance) -> Loadout.LoadedUnit:
	return Loadout.load_unit(
			_catalog, unit, seat_run.items, PLAYER, seat_run.seat, InstanceIdAllocator.new()
	)


func _kinds(facts: Array[CampaignFact]) -> Array[CampaignFact.Kind]:
	var found: Array[CampaignFact.Kind] = []
	for fact: CampaignFact in facts:
		found.append(fact.kind)
	return found


func _check(case_name: String, passed: bool, detail: String = "") -> void:
	_report.call(case_name, passed, detail)
