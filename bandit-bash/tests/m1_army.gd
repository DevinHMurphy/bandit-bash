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
## commander kept, its three other units turned in place into those three, each on its type's
## default weapon and holding no item, as every new unit starts. A test shortcut, never a rule: it
## stands for recruiting them, and records no fact.
##
## Every starting army is a commander and three units, so the swapped units keep the ids the
## default army gave them: the second, third and fourth units are the Hakkapel, the Archer and the
## Battle Medic, as the fixtures name them.
##
## @tutorial(Starting armies plan): docs/plans/2026-12-02-starting-armies.md

## The M1 army's units after its commander, in roster order.
const TYPES: PackedStringArray = ["hakkapel", "archer", "battle_medic"]


## Turns [param units]' non-commander units (every unit after the first) into [constant TYPES] in
## order, renamed in [param ids]. Returns what was wrong, empty when the swap was made; on a
## problem nothing changes.
static func swap_in(
		units: Array[UnitInstance], ids: InstanceIdAllocator, catalog: EffectCatalog.Index
) -> String:
	if units.size() != TYPES.size() + 1:
		return "the army has %d units, not a commander and %d" % [units.size(), TYPES.size()]
	for index: int in TYPES.size():
		var unit: UnitInstance = units[index + 1]
		if catalog.unit_type(TYPES[index]) == null:
			return "%s isn't in the catalog" % [TYPES[index]]
		if not unit.item_ids().is_empty():
			return "%s holds items, not its default alone" % [unit.instance_id]
	for index: int in TYPES.size():
		var unit: UnitInstance = units[index + 1]
		var unit_type: UnitTypeDefinition = catalog.unit_type(TYPES[index])
		unit.unit_type_id = unit_type.id
		ids.set_label(unit.instance_id, unit_type.display_name)
	return ""


## [method swap_in] on seat [param seat]'s army in [param session]'s run, ids from the session,
## over the real catalog.
static func swap_in_run(session: CampaignSession, seat: int = 0) -> String:
	if session == null or session.run == null or session.run.seat_run(seat) == null:
		return "no run with seat %d" % [seat]
	return swap_in(session.run.seat_run(seat).army, session.ids, EffectCatalog.index())
