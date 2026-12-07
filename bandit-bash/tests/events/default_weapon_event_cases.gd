# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     default_weapon_event_cases.gd
# Author:
# Created:  December 2, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## An event modifying a showing default, for tests/events/run_all.gd, on real runs: the host mints
## a real item of the default's weapon into the Weapon slot (GAINED, ITEM_EQUIPPED, ITEM_MODIFIED)
## and modifies it, so it is worth what a modified Basic item is; validation mints nothing; a
## covered or fallen unit's default is refused; a weapon prefix follows the same rule; two weapon
## blocks share the one item; the picker lists each showing default as "Simple Sword (default), on
## Sellsword"; and a co-op seat's choice naming its own default crosses the wire and is validated
## on the host, a teammate's refused naming its seat. The three real events' values are
## content_cases.gd's.
##
## @tutorial(Default weapon plan): docs/plans/2026-12-02-default-weapon.md

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "events"

const Fixture = preload("res://tests/events/event_fixture.gd")
const NodeFixture = preload("res://tests/campaign/node_fixture.gd")

# +10 Hit: 1 point at a weapon's 20 gold a point (prices.gd), so a Basic weapon is worth 20.
# Units: Hit; gold.
const HIT_GAIN: float = 10.0
const HIT_WORTH: int = 20

var _report: Callable
var _fx: Fixture = null


func _init(check: Callable) -> void:
	_report = check


func run() -> void:
	_fx = Fixture.new()
	_check("default events: the catalog and rules load", _fx.is_ready())
	if not _fx.is_ready():
		return
	_test_modify_default()
	_test_refusals()
	_test_prefix()
	_test_two_blocks()
	_test_picker()
	_test_coop()


func _test_modify_default() -> void:
	var made: CampaignSession = _fx.session()
	var seat_run: SeatRun = made.run.seat_run(0)
	var soldier: UnitInstance = _fx.soldier(seat_run)
	var default_id: String = InstanceIdAllocator.default_weapon_id(soldier.instance_id)
	var block: ItemModificationOutcome = _hit_block()
	var ctx: EventContext = _fx.context(
			made, _fx.event_of([block]), EventChoice.new("", default_id)
	)
	var items_before: int = seat_run.items.size()
	var log_size: int = made.run.fact_log.size()
	var refusal: String = EventResolver.refusal(ctx)
	_check("default: validating a choice of a showing default mints nothing", (
			refusal.is_empty() and seat_run.items.size() == items_before
			and made.run.fact_log.size() == log_size and soldier.weapon_id.is_empty()
	), refusal)
	var result: EventResult = EventResolver.resolve(ctx)
	var item: ItemInstance = seat_run.items.get(soldier.weapon_id, null)
	var kinds: Array[CampaignFact.Kind] = _fx.kinds(result.facts)
	_check("default: the host mints a real item of it into the slot, then modifies that", (
			not result.is_rejected() and item != null and item.instance_id != default_id
			and item.definition_id == soldier.default_weapon(_fx.catalog).id
			and item.is_modified() and seat_run.items.size() == items_before + 1
			and kinds == [
				CampaignFact.Kind.GAINED, CampaignFact.Kind.ITEM_EQUIPPED,
				CampaignFact.Kind.ITEM_MODIFIED,
			]
			and result.facts[1].target_id == soldier.instance_id
			and result.facts[2].actor_id == soldier.weapon_id
			and _fx.is_whole(seat_run)
	), "%s %s" % [result.rejected_reason, kinds])
	_check("default: the new item is worth what a modified Basic weapon is", (
			item != null and Prices.item_value(item, _fx.catalog) == HIT_WORTH
			and ItemPlacement.held_scrap_value(item, _fx.catalog) == ItemPlacement.held_scrap_value(
					_modified_copy(item.definition_id), _fx.catalog
			)
	), "" if item == null else str(Prices.item_value(item, _fx.catalog)))


func _test_refusals() -> void:
	var made: CampaignSession = _fx.session()
	var seat_run: SeatRun = made.run.seat_run(0)
	var soldier: UnitInstance = _fx.soldier(seat_run)
	var default_id: String = InstanceIdAllocator.default_weapon_id(soldier.instance_id)
	NodeFixture.give_weapon(
			seat_run, soldier, soldier.default_weapon(_fx.catalog).id, made.ids
	)
	var items_before: int = seat_run.items.size()
	var covered: EventResult = _resolve(made, [_hit_block()], default_id)
	_check("default: a covered default is refused, minting nothing", (
			covered.is_rejected() and covered.rejected_reason.contains("showing default")
			and seat_run.items.size() == items_before
	), covered.rejected_reason)
	var other: UnitInstance = seat_run.army[seat_run.army.size() - 1]
	var other_default: String = InstanceIdAllocator.default_weapon_id(other.instance_id)
	_fx.fell(seat_run, other)
	var fallen: EventResult = _resolve(made, [_hit_block()], other_default)
	_check("default: a fallen unit's default is refused", (
			fallen.is_rejected() and other.weapon_id.is_empty()
	), fallen.rejected_reason)


func _test_prefix() -> void:
	var made: CampaignSession = _fx.m1_session()
	var seat_run: SeatRun = made.run.seat_run(0)
	var archer: UnitInstance = _fx.unit_of_type(seat_run, "archer")
	var default_id: String = InstanceIdAllocator.default_weapon_id(archer.instance_id)
	var wrong: EventResult = _resolve(made, [_prefix_block(Fixture.HEAVY_SWORD)], default_id)
	_check("default prefix: a prefix that doesn't fit the default is refused, minting nothing", (
			wrong.is_rejected() and wrong.rejected_reason.contains("doesn't fit")
			and archer.weapon_id.is_empty()
	), wrong.rejected_reason)
	var fitted: EventResult = _resolve(made, [_prefix_block(Fixture.HEAVY_BOW)], default_id)
	var bow: ItemInstance = seat_run.items.get(archer.weapon_id, null)
	_check("default prefix: a fitting prefix makes the default a real bow with it", (
			not fitted.is_rejected() and bow != null and bow.prefix_id == Fixture.HEAVY_BOW
			and _fx.kinds(fitted.facts) == [
				CampaignFact.Kind.GAINED, CampaignFact.Kind.ITEM_EQUIPPED,
				CampaignFact.Kind.ITEM_MODIFIED,
			]
	), fitted.rejected_reason)


func _test_two_blocks() -> void:
	var made: CampaignSession = _fx.m1_session()
	var seat_run: SeatRun = made.run.seat_run(0)
	var archer: UnitInstance = _fx.unit_of_type(seat_run, "archer")
	var default_id: String = InstanceIdAllocator.default_weapon_id(archer.instance_id)
	var items_before: int = seat_run.items.size()
	var result: EventResult = _resolve(
			made, [_hit_block(), _prefix_block(Fixture.HEAVY_BOW)], default_id
	)
	var bow: ItemInstance = seat_run.items.get(archer.weapon_id, null)
	_check("default: two weapon blocks naming one default share the one item minted", (
			not result.is_rejected() and seat_run.items.size() == items_before + 1
			and bow != null and bow.is_modified() and bow.prefix_id == Fixture.HEAVY_BOW
	), result.rejected_reason)


func _test_picker() -> void:
	var made: CampaignSession = _fx.session()
	var seat_run: SeatRun = made.run.seat_run(0)
	var event: EventDefinition = _fx.event_of([_hit_block()])
	var covered: UnitInstance = seat_run.army[0]
	var held: String = NodeFixture.give_weapon(
			seat_run, covered, covered.default_weapon(_fx.catalog).id, made.ids
	)
	var entries: Array[EventScreenModel.Entry] = EventScreenModel.chooser_entries(
			made.run, 0, event, 0, _fx.catalog
	)
	var texts: PackedStringArray = []
	var ids: PackedStringArray = []
	for entry: EventScreenModel.Entry in entries:
		texts.append(entry.text)
		ids.append(entry.id)
	var wanted: PackedStringArray = []
	for unit: UnitInstance in seat_run.army:
		if unit != covered:
			wanted.append("%s (default), on %s" % [
				unit.default_weapon(_fx.catalog).display_name,
				EventScreenModel.title_of(unit, _fx.catalog),
			])
	_check("picker: each showing default reads \"Simple Sword (default), on Sellsword\"", (
			entries.size() == seat_run.army.size()
			and ids[0] == held
			and texts.slice(1) == wanted
			and not ids.has(InstanceIdAllocator.default_weapon_id(covered.instance_id))
	), " | ".join(texts))


func _test_coop() -> void:
	var made: CampaignSession = _fx.unknown_session(2)
	var event: EventDefinition = _fx.event_of([_hit_block()])
	var pool: EventPool = EventPool.new([event])
	var opened: CampaignBatch = _fx.open(made, pool)
	var own: SeatRun = made.run.seat_run(1)
	var mate: SeatRun = made.run.seat_run(0)
	var own_default: String = InstanceIdAllocator.default_weapon_id(_fx.soldier(own).instance_id)
	var mate_default: String = InstanceIdAllocator.default_weapon_id(
			_fx.soldier(mate).instance_id
	)
	_fx.chooser(made, pool, 1, 0)
	var stolen: CampaignBatch = made.submit(_through_wire(made, pool, mate_default))
	_check("co-op default: a choice naming a teammate's default is refused, naming its seat", (
			not opened.is_rejected() and stolen.is_rejected()
			and stolen.rejected_reason.contains("belongs to seat 0's army, not seat 1's")
			and _fx.soldier(mate).weapon_id.is_empty()
	), "%s / %s" % [opened.rejected_reason, stolen.rejected_reason])
	var sent: EventOptionCommand = _through_wire(made, pool, own_default)
	var applied: CampaignBatch = made.submit(sent)
	var item: ItemInstance = own.items.get(_fx.soldier(own).weapon_id, null)
	_check("co-op default: the wire keeps the default's id; the host mints the item for its seat", (
			sent != null and sent.choice.weapon_id == own_default
			and not applied.is_rejected() and item != null and item.is_modified()
			and mate.items.is_empty() and _fx.is_whole(own)
	), applied.rejected_reason)


# Seat 1's command choosing option 0 with weapon_id, sent through JSON as a client sends it, then
# filled in by the host's factory.
func _through_wire(
		made: CampaignSession, pool: EventPool, weapon_id: String
) -> EventOptionCommand:
	var sent: EventOptionCommand = EventNode.choose(
			made, 1, 0, EventChoice.new("", weapon_id), pool, _fx.catalog
	)
	var parsed: Variant = JSON.parse_string(JSON.stringify(sent.to_wire()))
	var decoded: EventOptionCommand = (
			CampaignCommand.from_wire(parsed as Array) as EventOptionCommand
			if parsed is Array else null
	)
	if decoded == null:
		return null
	return EventNode.choose(made, 1, decoded.option_index, decoded.choice, pool, _fx.catalog)


func _resolve(
		made: CampaignSession, outcomes: Array[EventOutcome], weapon_id: String
) -> EventResult:
	return EventResolver.resolve(
			_fx.context(made, _fx.event_of(outcomes), EventChoice.new("", weapon_id))
	)


func _hit_block() -> ItemModificationOutcome:
	var block: ItemModificationOutcome = ItemModificationOutcome.new()
	block.stat_deltas = {CombatValue.Key.HIT: HIT_GAIN}
	return block


func _prefix_block(prefix_id: String) -> WeaponPrefixOutcome:
	var block: WeaponPrefixOutcome = WeaponPrefixOutcome.new()
	block.prefix_id = prefix_id
	return block


# A loose item of definition_id with _hit_block's change, never held, to price against.
func _modified_copy(definition_id: String) -> ItemInstance:
	var copy: ItemInstance = ItemInstance.new("item:copy", definition_id)
	copy.stat_deltas.append(
			ItemInstance.StatDelta.new(CombatValue.Key.HIT, HIT_GAIN, "test", "Test")
	)
	return copy


func _check(case_name: String, passed: bool, detail: String = "") -> void:
	_report.call(case_name, passed, detail)
