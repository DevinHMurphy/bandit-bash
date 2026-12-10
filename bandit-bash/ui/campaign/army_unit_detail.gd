# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     army_unit_detail.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name ArmyUnitDetail
extends RefCounted
## A living unit's [UnitDetailViewModel] outside battle, for the [ArmyView]: the seat's army is
## loaded as a battle loads it ([Loadout], its heirlooms first) onto a throwaway [CombatSession]
## of one row of plain tiles, so the battle's [UnitDetailPanel] draws it unchanged. Its values read
## as at a combat's start before any trigger: no Block, no terrain, full Stance. Effect ids are
## minted on a copy of the run's allocator, so the run's own counter never moves, and the session's
## rolls are never drawn. Presentation only; static, never instantiated.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md


## The detail of [param seat_run]'s living unit [param unit_id], named through a copy of
## [param ids] (null: ids alone), read from [param catalog]. Null when the seat has no such living
## unit or it can't be loaded.
static func build(
		seat_run: SeatRun,
		unit_id: String,
		ids: InstanceIdAllocator,
		catalog: EffectCatalog.Index
) -> UnitDetailViewModel:
	if seat_run == null or catalog == null:
		return null
	var shown: UnitInstance = seat_run.unit(unit_id)
	if shown == null or not seat_run.army.has(shown):
		return null
	var session: CombatSession = _session_of(seat_run, ids, catalog)
	return UnitDetailViewModel.build(session, unit_id, shown)


# The seat's army on a throwaway session: heirlooms registered, then each unit's weapons and
# effects before it is placed on its own tile, as deployment orders them (CombatSession.deploy):
# the Pouch weight and the commander are set first, so placement's Stance counts them.
static func _session_of(
		seat_run: SeatRun, ids: InstanceIdAllocator, catalog: EffectCatalog.Index
) -> CombatSession:
	var scratch: InstanceIdAllocator = InstanceIdAllocator.new()
	if ids != null and scratch.restore(ids.capture()) != OK:
		push_error("ArmyUnitDetail: the run's ids didn't copy - seat %d" % [seat_run.seat])
	var layout: MapLayout = MapLayout.new()
	var plain: MapLayout.Terrain = MapLayout.Terrain.new()
	for index: int in seat_run.army.size():
		layout.set_terrain(Vector2i(index, 0), plain)
	var session: CombatSession = CombatSession.new(
			0,
			PackedInt32Array([seat_run.seat]),
			MapGrid.new(layout),
			LiveRolls.new(RngStream.new(0)),
			scratch
	)
	for heirloom_id: String in seat_run.heirloom_ids():
		for instance: EffectInstance in Loadout.heirloom_effects(
				catalog, heirloom_id, seat_run.seat, scratch
		):
			session.engine.register(instance)
	var pouch_weight: int = session.stats(
			InstanceIdAllocator.seat_subject_id(seat_run.seat)
	).get_int(CampaignValue.Key.POUCH_ITEM_WEIGHT)
	if not seat_run.commander_id.is_empty():
		session.state.commander_ids[seat_run.seat] = seat_run.commander_id
	for index: int in seat_run.army.size():
		var loaded: Loadout.LoadedUnit = Loadout.load_unit(
				catalog, seat_run.army[index], seat_run.items, CombatFact.CombatSide.PLAYER,
				seat_run.seat, scratch
		)
		if not loaded.is_loaded():
			continue
		for weapon: CombatState.WeaponStats in loaded.weapons:
			session.state.add_weapon(weapon)
		for instance: EffectInstance in loaded.effects:
			session.engine.register(instance)
		loaded.state.tile = Vector2i(index, 0)
		loaded.state.pouch_item_weight = pouch_weight
		session.add_unit(loaded.state, loaded.bases)
	if session.state.has_unit(seat_run.commander_id):
		session.commander_ids[seat_run.seat] = seat_run.commander_id
	return session
