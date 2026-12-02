# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     item_slot_view_model.gd
# Author:
# Created:  December 1, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name ItemSlotViewModel
extends RefCounted
## One of a unit's three inventory slots (game-vision.md, Inventory) as plain data for an
## [ItemSlotIcon] on its token and the slot's tooltip (RF-074): the item's id, name, icon and uses
## left, and whether it is its unit's default weapon, or nothing. The Pouch shows a stowed weapon
## when it holds one, else its consumable or trinket. Holds no rule: [method read_unit] reads the
## session's slots and the item's use effects ([method ItemUseResolver.use_effects]);
## [method after_fact] carries the slots shown through one played fact, so the icons never run
## ahead of playback, and the next read puts right anything it can't know. The tooltip's text is the unit detail's gear row's ([method tip_body]).
##
## @tutorial(RF-074): docs/design/rebalance-and-features.md

## A unit's inventory slot, top to bottom on the token.
enum Slot {
	## The weapon or tool in hand.
	WEAPON = 0,
	## One piece of passive gear.
	EQUIPMENT = 1,
	## One trinket or consumable, or a stowed weapon.
	POUCH = 2,
}

## Each [enum Slot]'s name, by value: the tooltip's footer.
const SLOT_NAMES: Array[String] = ["Weapon", "Equipment", "Pouch"]

## The footer's uses: [code]%d[/code] the uses left, then "use" or "uses".
const USES_FORMAT: String = " · %d %s left"

# The tooltip is the GameTooltip with the gear row's text, its formats copied here.
# The unit detail's gear row texts, as UnitDetailPanel's defaults (weapon_profile_format,
# staff_profile_format, effect_format, charges_format): change them together, or a slot's tooltip
# and the detail's row read differently.
const _WEAPON_FORMAT: String = (
		"%s, %s · Dmg %d %s · AtkX %d · Hit %d · Crit %d ×%.1f · Rng %s · Wt %d"
)
const _STAFF_FORMAT: String = "Staff, %s · %d + Might · Rng %s · Wt %d"
const _EFFECT_FORMAT: String = "%s: %s"
const _CHARGES_FORMAT: String = " (%d left)"
const _EFFECTIVE_FORMAT: String = " · Effective vs %s"

## Which slot it is.
var slot: Slot = Slot.WEAPON
## The unit whose slot it is.
var unit_id: String = ""
## The item's instance id; empty when the slot holds nothing.
var item_id: String = ""
## The item's name ([method BattleText.name_of]); empty for none.
var name: String = ""
## The item's icon ([method BattleText.item_icon]); null for none, which draws the fallback glyph.
var icon: Texture2D = null
## Uses left of an item with limited uses (a potion's this map, a Key's in all); -1 for an item
## whose uses are unlimited, or none.
var uses_left: int = -1
## Whether the item leaves its slot once its uses run out (campaign-lane uses: the Elixir, the
## Key); a potion's per-map uses refill, so it stays, spent, until the next map.
var is_lost_when_spent: bool = false
## Whether the item is [member unit_id]'s default weapon
## ([method InstanceIdAllocator.default_weapon_id]): its tooltip shows the [DefaultTag], in the
## Weapon slot or stowed in the Pouch after a swap.
var is_default: bool = false
## Whether the slot shows a dim outline while it holds nothing: on a player unit's slots, so a
## missing item reads at a glance. An enemy shows only the slots it fills.
var is_outlined: bool = false


## Whether the slot holds nothing.
func is_empty() -> bool:
	return item_id.is_empty()


## Whether the item has limited uses, so its count shows.
func has_uses() -> bool:
	return uses_left >= 0


## A copy, moved to [param to] (a swap's weapons trade the Weapon slot and the Pouch).
func copy(to: Slot = slot) -> ItemSlotViewModel:
	var view: ItemSlotViewModel = ItemSlotViewModel.new()
	view.slot = to
	view.unit_id = unit_id
	view.item_id = item_id
	view.name = name
	view.icon = icon
	view.uses_left = uses_left
	view.is_lost_when_spent = is_lost_when_spent
	view.is_outlined = is_outlined
	view.is_default = is_default
	return view


## The tooltip's footer: the slot's name and, for an item with limited uses, how many are left.
func tip_footer() -> String:
	var footer: String = SLOT_NAMES[slot]
	if has_uses():
		footer += USES_FORMAT % [uses_left, "use" if uses_left == 1 else "uses"]
	return footer


## The tooltip's body, keywords marked, as the unit detail's gear row shows the item: a weapon's
## profile (the unit's Hit and range for the weapon in hand, its own for a stowed one), then each
## effect it carries as "Name: text". Read from [param session] when asked, so a mouse that never
## points at a slot costs nothing; empty for none.
func tip_body(session: CombatSession) -> String:
	if is_empty() or session == null:
		return ""
	var lines: PackedStringArray = []
	var record: CombatState.WeaponStats = session.state.weapon(item_id)
	if record != null:
		lines.append(_profile_text(session, record))
	for instance: EffectInstance in session.engine.get_instances():
		var owner: EffectOwner = instance.owner
		if owner == null or instance.definition == null:
			continue
		if owner.kind != EffectOwner.Kind.ITEM or owner.owner_id != item_id:
			continue
		var line: UnitDetailViewModel.EffectLine = (
				UnitDetailViewModel.EffectLine.from_instance(instance)
		)
		if line.text.is_empty():
			continue
		var text: String = _EFFECT_FORMAT % [line.label, line.marked_text]
		if line.charges_left >= 0:
			text += _CHARGES_FORMAT % [line.charges_left]
		lines.append(text)
	return "\n".join(lines)


# A weapon's profile line, as the detail's Weapon and Stowed rows give it.
func _profile_text(session: CombatSession, record: CombatState.WeaponStats) -> String:
	var reach: Vector2i = ExchangeResolver.weapon_range(session.engine, unit_id, item_id)
	var range_text: String = "%d" % [reach.y]
	if reach.x != reach.y:
		range_text = "%d-%d" % [reach.x, reach.y]
	var text: String = ""
	if record.is_staff():
		text = _STAFF_FORMAT % [
			(CombatState.WeaponStats.Staff.find_key(record.staff) as String).capitalize(),
			record.staff_amount, range_text, record.weight,
		]
	else:
		var hit: int = record.hit
		if session.state.equipped_weapon_id(unit_id) == item_id:
			hit = session.stats(unit_id).get_int(CombatValue.Key.HIT)
		text = _WEAPON_FORMAT % [
			record.weapon_type.capitalize(),
			(WeaponProfile.Profile.find_key(record.profile) as String).capitalize(),
			record.damage,
			(CombatFact.DamageType.find_key(record.damage_type) as String).capitalize(),
			record.atk_x, hit, record.crit,
			UnitDetailViewModel.crit_multiplier_of(session.engine, unit_id, record.weapon_type),
			range_text, record.weight,
		]
	if not record.effective_against.is_empty():
		text += _EFFECTIVE_FORMAT % [", ".join(record.effective_against)]
	return text


## [param unit_id]'s three slots on [param session] as it is now, in [enum Slot] order; empty for
## a unit not on the map or on neither side (a map object). [param charged]: the
## [method charged_items] of the session's engine, read once for many units; empty reads it here.
static func read_unit(
		session: CombatSession, unit_id: String, charged: Dictionary[String, bool] = {}
) -> Array[ItemSlotViewModel]:
	var views: Array[ItemSlotViewModel] = []
	if session == null or not session.state.has_unit(unit_id):
		return views
	var unit: CombatUnitState = session.state.unit(unit_id)
	if unit.side == CombatFact.CombatSide.NONE:
		return views
	var known: Dictionary[String, bool] = charged
	if known.is_empty():
		known = charged_items(session.engine)
	var pouch_id: String = unit.pouch_item_id
	if not unit.stowed_weapon_id.is_empty() and unit.stowed_weapon_id != unit.equipped_weapon_id:
		pouch_id = unit.stowed_weapon_id
	views.append(of_item(session, unit_id, Slot.WEAPON, unit.equipped_weapon_id, known))
	views.append(of_item(session, unit_id, Slot.EQUIPMENT, unit.equipment_id, known))
	views.append(of_item(session, unit_id, Slot.POUCH, pouch_id, known))
	for view: ItemSlotViewModel in views:
		view.is_outlined = unit.side == CombatFact.CombatSide.PLAYER
	return views


## The slot [param at] of [param unit_id] holding [param item_id] (empty for nothing), read from
## [param session]: its name, icon, whether it is the unit's default and, when [param charged]
## lists it, its uses.
static func of_item(
		session: CombatSession,
		unit_id: String,
		at: Slot,
		item_id: String,
		charged: Dictionary[String, bool],
) -> ItemSlotViewModel:
	var view: ItemSlotViewModel = ItemSlotViewModel.new()
	view.slot = at
	view.unit_id = unit_id
	view.item_id = item_id
	if item_id.is_empty():
		return view
	view.name = BattleText.name_of(session, item_id)
	view.icon = BattleText.item_icon(session, item_id)
	view.is_default = item_id == InstanceIdAllocator.default_weapon_id(unit_id)
	if charged.has(item_id):
		_read_uses(view, session.engine)
	return view


## The ids of the items on [param engine] whose use effects may count uses: one pass over its
## instances, so [method read_unit] scans them in full only for those.
static func charged_items(engine: EffectEngine) -> Dictionary[String, bool]:
	var found: Dictionary[String, bool] = {}
	for instance: EffectInstance in engine.get_instances():
		var owner: EffectOwner = instance.owner
		if owner == null or owner.kind != EffectOwner.Kind.ITEM or instance.definition == null:
			continue
		if instance.definition.charges > 0:
			found[owner.owner_id] = true
	return found


## [param views], one unit's slots as shown, after [param fact] plays: a new list when the fact
## changes them, else [param views] itself. A swap trades the Weapon slot and the Pouch; an item
## used from the Pouch, or a key used on a lock, spends a use, and one whose uses ran out for good
## leaves it. [param session] names a weapon swapped in that the Pouch didn't show.
static func after_fact(
		views: Array[ItemSlotViewModel], fact: CombatFact, session: CombatSession
) -> Array[ItemSlotViewModel]:
	if views.size() != SLOT_NAMES.size() or fact == null:
		return views
	# No fact takes or gives an item in battle yet; the read at catch-up covers one.
	match fact.kind:
		CombatFact.Kind.WEAPON_SWAPPED:
			return _after_swap(views, fact.item_id, session)
		CombatFact.Kind.ITEM_USED, CombatFact.Kind.OBJECT_USED:
			return _after_use(views, fact.item_id)
	return views


static func _after_swap(
		views: Array[ItemSlotViewModel], weapon_id: String, session: CombatSession
) -> Array[ItemSlotViewModel]:
	var weapon: ItemSlotViewModel = views[Slot.WEAPON]
	var pouch: ItemSlotViewModel = views[Slot.POUCH]
	var swapped: Array[ItemSlotViewModel] = views.duplicate()
	if pouch.item_id == weapon_id:
		swapped[Slot.WEAPON] = pouch.copy(Slot.WEAPON)
	elif session != null:
		var charged: Dictionary[String, bool] = charged_items(session.engine)
		swapped[Slot.WEAPON] = of_item(session, weapon.unit_id, Slot.WEAPON, weapon_id, charged)
		swapped[Slot.WEAPON].is_outlined = weapon.is_outlined
	else:
		return views
	swapped[Slot.POUCH] = weapon.copy(Slot.POUCH)
	return swapped


static func _after_use(
		views: Array[ItemSlotViewModel], item_id: String
) -> Array[ItemSlotViewModel]:
	var pouch: ItemSlotViewModel = views[Slot.POUCH]
	if item_id.is_empty() or pouch.item_id != item_id or not pouch.has_uses():
		return views
	var used: ItemSlotViewModel = pouch.copy()
	# A spent per-map item (a Potion) stays, dimmed at 0, as the rules keep it in the
	# Pouch until the next map; only one whose campaign-lane uses ran out leaves.
	used.uses_left = maxi(used.uses_left - 1, 0)
	if used.uses_left == 0 and used.is_lost_when_spent:
		used = ItemSlotViewModel.new()
		used.slot = Slot.POUCH
		used.unit_id = pouch.unit_id
		used.is_outlined = pouch.is_outlined
	var spent: Array[ItemSlotViewModel] = views.duplicate()
	spent[Slot.POUCH] = used
	return spent


# The item's uses, as the rules count them: its use effects' charges, the fewest left of those
# that carry any; it leaves its slot when spent if every one counts campaign-lane uses
# (ItemUseResolver's used-up rule).
static func _read_uses(view: ItemSlotViewModel, engine: EffectEngine) -> void:
	var left: int = -1
	var is_campaign: bool = true
	for instance: EffectInstance in ItemUseResolver.use_effects(engine, view.item_id):
		if instance.definition.charges <= 0:
			continue
		var charges: int = maxi(instance.charges_left, 0)
		left = charges if left < 0 else mini(left, charges)
		if instance.definition.charge_lane != EffectTerms.Lane.CAMPAIGN:
			is_campaign = false
	view.uses_left = left
	view.is_lost_when_spent = left >= 0 and is_campaign
