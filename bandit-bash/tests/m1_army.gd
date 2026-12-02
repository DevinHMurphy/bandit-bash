# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     m1_army.gd
# Author:
# Created:  December 2, 2026
# Modified: December 2, 2026
# ==============================================================================

extends RefCounted
## The M1 army for test fixtures that need a Hakkapel, an Archer and a Battle Medic: a new army's
## commander kept, its three other units turned in place into those three, each with its type's
## starting weapon only. A test shortcut, never a rule: it stands for recruiting them, and records
## no fact.
##
## Every starting army is a commander and three units, each unit minting a unit id and then its
## weapon's item id, so the swapped units and weapons keep the ids the default army had: unit:3,
## unit:5 and unit:7 stay the Hakkapel, the Archer and the Battle Medic, as the fixtures name them.
##
## @tutorial(Starting armies plan): docs/plans/2026-12-02-starting-armies.md

## The M1 army's units after its commander, in roster order.
const TYPES: PackedStringArray = ["hakkapel", "archer", "battle_medic"]


## Turns [param units]' non-commander units (every unit after the first) into [constant TYPES] in
## order, their weapons in [param items] into each type's starting weapon, renamed in [param ids].
## Returns what was wrong, empty when the swap was made; on a problem nothing changes.
static func swap_in(
		units: Array[UnitInstance],
		items: Dictionary[String, ItemInstance],
		ids: InstanceIdAllocator,
		catalog: EffectCatalog.Index
) -> String:
	if units.size() != TYPES.size() + 1:
		return "the army has %d units, not a commander and %d" % [units.size(), TYPES.size()]
	for index: int in TYPES.size():
		var unit: UnitInstance = units[index + 1]
		var unit_type: UnitTypeDefinition = catalog.unit_type(TYPES[index])
		if unit_type == null:
			return "%s isn't in the catalog" % [TYPES[index]]
		if catalog.item(unit_type.starting_weapon_id) == null:
			return "%s's starting weapon isn't in the catalog" % [TYPES[index]]
		if not items.has(unit.weapon_id) or not unit.equipment_id.is_empty() or (
				not unit.pouch_id.is_empty()
		):
			return "%s doesn't hold its starting weapon alone" % [unit.instance_id]
	for index: int in TYPES.size():
		var unit: UnitInstance = units[index + 1]
		var unit_type: UnitTypeDefinition = catalog.unit_type(TYPES[index])
		var weapon: ItemDefinition = catalog.item(unit_type.starting_weapon_id)
		unit.unit_type_id = unit_type.id
		ids.set_label(unit.instance_id, unit_type.display_name)
		var item: ItemInstance = items[unit.weapon_id]
		item.definition_id = weapon.id
		ids.set_label(item.instance_id, weapon.display_name)
	return ""


## [method swap_in] on seat [param seat]'s army in [param session]'s run, ids from the session,
## over the real catalog.
static func swap_in_run(session: CampaignSession, seat: int = 0) -> String:
	if session == null or session.run == null or session.run.seat_run(seat) == null:
		return "no run with seat %d" % [seat]
	var seat_run: SeatRun = session.run.seat_run(seat)
	return swap_in(seat_run.army, seat_run.items, session.ids, EffectCatalog.index())
