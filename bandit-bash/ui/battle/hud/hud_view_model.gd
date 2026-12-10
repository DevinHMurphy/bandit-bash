# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     hud_view_model.gd
# Author:
# Created:  November 5, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name HudViewModel
extends RefCounted
## What the battle HUD shows, as plain data read from a [CombatSession]: a tile's terrain and what
## stands on it, a unit's panel, the turn against par, the darkness's counter, the objective and
## its progress (combat UI plan, question 11: Godot_FE FR-UI-3 minus XP; UI11: every objective's
## HUD).
##
## Each builder reads state and [method CombatSession.stats] only, never changes either, and holds
## no rule of its own: the numbers are the session's ([Objectives], [Reinforcements]), the names
## [method BattleText.name_of]'s. The widgets ([TerrainCard], [UnitPanel], [TurnTrack],
## [ObjectivePanel] and its objective scenes) format them; tests check the views without
## rendering.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

## The base stats a unit panel lists, in order: each its short name and [enum CombatValue.Key].
const STAT_ROWS: Array[Array] = [
	["MGT", CombatValue.Key.MGT],
	["SPD", CombatValue.Key.SPD],
	["DEF", CombatValue.Key.DEF],
	["RES", CombatValue.Key.RES],
	["CON", CombatValue.Key.CON],
	["MOV", CombatValue.Key.MOVEMENT],
]

## The effective values a unit panel lists, in order (P24 196): DMG, HIT, CRIT and AS, then DEF,
## RES and MOV. [member UnitView.effective_values] holds them in this order.
const EFFECTIVE_NAMES: PackedStringArray = ["DMG", "HIT", "CRIT", "AS", "DEF", "RES", "MOV"]

## How many of [constant EFFECTIVE_NAMES], from the first, a unit that can't strike (a staff, or
## no weapon) shows as a dash: DMG, HIT and CRIT.
const STRIKE_VALUES: int = 3

## Each objective's text, by [enum CombatMapDefinition.Objective]; [code]%d[/code] is
## [member CombatMapDefinition.survive_turns] (game-vision.md, Combat maps: Objectives).
const OBJECTIVE_TEXT: Dictionary[CombatMapDefinition.Objective, String] = {
	CombatMapDefinition.Objective.ROUT: "Rout: defeat every enemy",
	CombatMapDefinition.Objective.DEFEAT_LEADER: "Defeat the leader",
	CombatMapDefinition.Objective.DEFEAT_BOSS: "Defeat the boss",
	CombatMapDefinition.Objective.SEIZE: "Seize the marked tile",
	CombatMapDefinition.Objective.SURVIVE: "Survive %d turns",
	CombatMapDefinition.Objective.DEFEND: "Defend the marked tile for %d turns",
}

## The objectives a map is held for, which the turn track counts down to END in place of par:
## their grade counts turns ended early, and the darkness never comes to them.
const HOLD_OBJECTIVES: Array[CombatMapDefinition.Objective] = [
	CombatMapDefinition.Objective.SURVIVE,
	CombatMapDefinition.Objective.DEFEND,
]

## What a door's tile says when a Sapper's lever could move it next turn
## ([member DangerZone.doors]): a pull flips every door of its group, so an open door is closed and
## a closed one opened.
const DOOR_CLOSE_WARNING: String = "A Sapper can close this door"
const DOOR_OPEN_WARNING: String = "A Sapper can open this door"

# Terrain display names by terrain id, read once from res://data/terrain/: content is read-only.
static var _terrain_names: Dictionary[String, String] = {}


## [param tile]'s view on [param session]: its terrain and bonuses, its occupant, the map objects
## on it, and a door's warning from the session's current danger zone, whether or not the zone is
## drawn. Off the map, [member TileView.is_on_map] is false and the rest is empty.
static func tile_view(session: CombatSession, tile: Vector2i) -> TileView:
	var view: TileView = TileView.new()
	view.tile = tile
	var terrain: MapLayout.Terrain = session.layout.terrain_at(tile)
	if terrain == null:
		return view
	view.is_on_map = true
	view.terrain_name = terrain_name(terrain.id)
	view.avoid = terrain.bonus.avoid
	view.defense = terrain.bonus.defense
	view.resistance = terrain.bonus.resistance
	view.occupant_id = session.state.occupant_at(tile)
	view.occupant_name = BattleText.name_of(session, view.occupant_id)
	view.occupant_side = session.state.side_of(view.occupant_id)
	view.objective_mark = ObjectiveTileMark.mark_at(objective_view(session), tile)
	for placed: MapState.ObjectState in session.state.map.objects_at(tile):
		# A standing breakable is the occupant already; a broken one is off the map.
		if placed.is_destroyed or placed.id == view.occupant_id:
			continue
		var object_name: String = BattleText.name_of(session, placed.id)
		var note: String = BoardViewModel.object_note(session.state, placed)
		var shown: String = object_name if note.is_empty() else "%s (%s)" % [object_name, note]
		view.object_names.append(shown)
		if view.use_kind == MapLayout.ObjectKind.NONE and _is_usable(placed.kind):
			view.use_kind = placed.kind
			view.use_tag = BoardViewModel.tag_of(placed)
			view.is_use_spent = MapLayout.CONTAINERS.has(placed.kind) and placed.is_used
		if placed.kind == MapLayout.ObjectKind.DOOR and _is_sapper_door(session, tile):
			view.door_warning = DOOR_CLOSE_WARNING if placed.is_open else DOOR_OPEN_WARNING
	return view


## [param unit_id]'s panel on [param session]; null when it isn't on the map.
static func unit_view(session: CombatSession, unit_id: String) -> UnitView:
	var state: CombatState = session.state
	if unit_id.is_empty() or not state.has_unit(unit_id):
		return null
	var unit: CombatUnitState = state.unit(unit_id)
	var sheet: StatSheet = session.stats(unit_id)
	var view: UnitView = UnitView.new()
	view.unit_id = unit_id
	view.name = BattleText.name_of(session, unit_id)
	view.unit_type = state.unit_type_of(unit_id)
	view.side = unit.side
	view.seat = state.seat_of(unit_id)
	view.hp = unit.hp
	view.max_hp = sheet.get_int(CombatValue.Key.HP)
	view.block = unit.block
	view.stance = unit.stance
	view.stance_max = sheet.get_int(CombatValue.Key.STANCE_MAX)
	view.can_gain_block = sheet.is_allowed(CombatValue.Permission.CAN_GAIN_BLOCK)
	for row: Array in STAT_ROWS:
		view.stat_names.append(row[0] as String)
		view.stat_values.append(sheet.get_int(row[1] as int))
	view.has_acted = unit.has_acted and not unit.is_second_move_pending
	var held: CombatState.WeaponStats = state.equipped_weapon(unit_id)
	view.effective_values = effective_values(session, unit_id)
	# ASSUMPTION: a unit with no weapon can't strike, so it dashes DMG, HIT and CRIT as a staff
	# does; the boards draw only armed units (P24 226).
	view.can_strike = held != null and not held.is_staff()
	if held != null:
		view.weapon_name = BattleText.name_of(session, held.id)
		view.is_weapon_default = held.id == InstanceIdAllocator.default_weapon_id(unit_id)
		view.weapon_profile = held.profile
		view.is_staff = held.is_staff()
		view.weapon_damage = held.damage
		view.weapon_hit = sheet.get_int(CombatValue.Key.HIT)
		view.range_min = sheet.get_int(CombatValue.Key.RANGE_MIN)
		view.range_max = sheet.get_int(CombatValue.Key.RANGE_MAX)
	if not unit.stowed_weapon_id.is_empty() and unit.stowed_weapon_id != unit.equipped_weapon_id:
		view.stowed_name = BattleText.name_of(session, unit.stowed_weapon_id)
		view.is_stowed_default = (
				unit.stowed_weapon_id == InstanceIdAllocator.default_weapon_id(unit_id)
		)
	view.pouch_name = BattleText.name_of(session, unit.pouch_item_id)
	view.keg_tier = MapObjects.keg_tier_of(state, unit_id)
	if view.keg_tier > 0:
		view.keg_splash = MapObjects.keg_splash(view.keg_tier)
	return view


## [param unit_id]'s effective values on [param session], in [constant EFFECTIVE_NAMES] order, as
## an exchange reads them with no target (P24 196): DMG is the weapon's damage, Might and Attack
## effects; HIT its Hit before Avoid; CRIT the base 25, the weapon's and effects' Crit; AS
## [method ExchangeResolver.attack_speed]; DEF, RES and MOV with effects, no terrain.
static func effective_values(session: CombatSession, unit_id: String) -> PackedInt32Array:
	var sheet: StatSheet = session.stats(unit_id)
	var damage: float = (
			sheet.get_value(DamageStage.Key.ATTACK)
			+ DamagePipeline.SCALING_MODIFIER * sheet.get_value(CombatValue.Key.MGT)
	)
	# A read: the exchange's rule, with no action in flight, changes nothing.
	var speed: int = ExchangeResolver.attack_speed(session.engine, unit_id, null).get_int()
	return PackedInt32Array([
		ValueBreakdown.round_to_int(damage, ValueBreakdown.Rounding.HALF_UP),
		sheet.get_int(CombatValue.Key.HIT),
		ExchangeResolver.CRIT_BASE + sheet.get_int(CombatValue.Key.CRIT_CHANCE),
		speed,
		sheet.get_int(CombatValue.Key.DEF),
		sheet.get_int(CombatValue.Key.RES),
		sheet.get_int(CombatValue.Key.MOVEMENT),
	])


## The turn against the map's par on [param session].
static func turn_view(session: CombatSession) -> TurnView:
	var view: TurnView = TurnView.new()
	view.turn = session.state.turn
	view.par = session.setup.map.turn_par if session.setup != null else 0
	return view


## The turn panel on [param session]: the turn against par, the darkness's counter, on a Survive
## or Defend map the turns left to hold ([member ObjectiveView.turns_left]), and with
## [param encounter] (co-op) each seat's reinforcements on their way to the map.
static func track_view(session: CombatSession, encounter: CombatEncounter = null) -> TrackView:
	var view: TrackView = TrackView.new()
	var turn: TurnView = turn_view(session)
	view.turn = turn.turn
	view.par = turn.par
	view.darkness = darkness_view(session)
	var objective: ObjectiveView = objective_view(session)
	if objective != null and HOLD_OBJECTIVES.has(objective.objective):
		view.hold_turns = objective.survive_turns
		view.turns_to_hold = objective.turns_left
	if encounter != null:
		_add_support(view, session, encounter)
	return view


## The darkness's counter on [param session]: the turns until it arrives, then until the next
## wave, from [method Darkness.source_counters] (every source counts alike, so the first is
## shown).
static func darkness_view(session: CombatSession) -> DarknessView:
	var view: DarknessView = DarknessView.new()
	var counters: PackedInt32Array = Darkness.source_counters(session.state)
	if counters.is_empty():
		return view
	view.is_coming = true
	view.turns = counters[0]
	view.has_arrived = session.state.map.has_darkness_arrived
	return view


## The objective's text on [param session] ([constant OBJECTIVE_TEXT]); empty with no map.
static func objective_text(session: CombatSession) -> String:
	if session.setup == null or session.setup.map == null:
		return ""
	var definition: CombatMapDefinition = session.setup.map
	var text: String = OBJECTIVE_TEXT.get(definition.objective, "")
	return text % [definition.survive_turns] if text.contains("%d") else text


## The objective's progress on [param session] (game-vision.md, Combat maps: Objectives; combat
## map plan, Objectives): the enemies left (Rout), the marked enemies left
## ([method Objectives.marked_ids]; Defeat the Leader and the Boss), the seize and defend tiles
## (the layout's markers), whether an enemy stands on a defend tile, the turns left of
## [member CombatMapDefinition.survive_turns] ([method Objectives.turns_early]; Survive and
## Defend), and every reinforcement point. Every field is filled whatever the objective; the
## panel shows the objective's own. Null with no map.
static func objective_view(session: CombatSession) -> ObjectiveView:
	if session.setup == null or session.setup.map == null:
		return null
	var state: CombatState = session.state
	var definition: CombatMapDefinition = session.setup.map
	var view: ObjectiveView = ObjectiveView.new()
	view.objective = definition.objective
	view.combat_type = definition.combat_type
	view.text = objective_text(session)
	view.enemies_left = state.units_of(CombatFact.CombatSide.ENEMY).size()
	view.marked_ids = Objectives.marked_ids(session)
	for marked_id: String in view.marked_ids:
		if state.has_unit(marked_id):
			view.marked_left_ids.append(marked_id)
			view.marked_left_names.append(BattleText.name_of(session, marked_id))
	view.seize_tiles = session.layout.tiles_of(MapLayout.MarkerKind.SEIZE)
	view.defend_tiles = session.layout.tiles_of(MapLayout.MarkerKind.DEFEND)
	for tile: Vector2i in view.defend_tiles:
		if state.side_of(state.occupant_at(tile)) == CombatFact.CombatSide.ENEMY:
			view.is_defend_tile_taken = true
			view.taken_defend_tiles.append(tile)
	view.survive_turns = definition.survive_turns
	# turns_early counts the turns not finished; before turn 1 it would count the window as one.
	view.turns_left = mini(Objectives.turns_early(session), definition.survive_turns)
	for marker: MapLayout.Marker in session.layout.markers_of(
			MapLayout.MarkerKind.REINFORCEMENT_POINT
	):
		view.points.append(_point_view(state, marker))
	return view


## The display name of terrain [param terrain_id] ([member TerrainDefinition.display_name]); the id
## made readable when its definition has none.
static func terrain_name(terrain_id: String) -> String:
	if _terrain_names.has(terrain_id):
		return _terrain_names[terrain_id]
	var shown: String = terrain_id.capitalize()
	var definition: TerrainDefinition = MapLoader.load_terrain(terrain_id)
	if definition != null and not definition.display_name.is_empty():
		shown = definition.display_name
	_terrain_names[terrain_id] = shown
	return shown


# One reinforcement point's view: open while it has a wave or waiting units to come
# (Reinforcements.waves_left). Its next arrival follows Reinforcements.warn: waiting units arrive
# after this turn's enemy phase, else its next wave on that wave's turn.
static func _point_view(state: CombatState, marker: MapLayout.Marker) -> PointView:
	var point: PointView = PointView.new()
	point.index = marker.index
	point.tile = marker.tile
	point.waves_left = Reinforcements.waves_left(state, marker.index)
	if point.waves_left <= 0:
		return point
	var held: MapState.PointState = state.map.points.get(marker.index, null)
	if held == null:
		return point
	if not held.waiting.is_empty():
		point.next_turn = state.turn
	elif held.sent < held.waves.size():
		var wave: Dictionary = held.waves[held.sent]
		var turn: float = wave.get(Reinforcements.TURN_KEY, -1.0)
		point.next_turn = roundi(turn)
	return point


# Whether tile is a door some Sapper's lever could move next turn, in the danger zone of
# session's current intents; false while it has none.
# Whether a unit Uses kind, from its tile or from next to it (MapObjects).
static func _is_usable(kind: MapLayout.ObjectKind) -> bool:
	return MapObjects.USED_ON_TILE.has(kind) or MapObjects.USED_FROM_NEXT_TO.has(kind)


# Each seat's units on their way to session's map, one entry per seat at its soonest arrival
# (CoopViewModel.arrival_turn); a send that lands at once (a frozen map) has none. A unit's last
# UNIT_SENT names its target; the won map it left keeps its record until it lands.
static func _add_support(
		view: TrackView, session: CombatSession, encounter: CombatEncounter
) -> void:
	var soonest: Dictionary[int, int] = {}
	for unit_id: String in encounter.units_in_transit():
		if _sent_to(encounter, unit_id) != session.session_id:
			continue
		var source: CombatSession = encounter.session_of_unit(unit_id)
		if source == null:
			continue
		var turn: int = CoopViewModel.arrival_turn(
				encounter, source.session_id, session.session_id
		)
		if turn <= CoopViewModel.AT_ONCE:
			continue
		var seat: int = source.state.seat_of(unit_id)
		soonest[seat] = mini(soonest[seat], turn) if soonest.has(seat) else turn
	var seats: Array[int] = []
	for seat: int in soonest:
		seats.append(seat)
	seats.sort()
	for seat: int in seats:
		view.support_seats.append(seat)
		view.support_turns.append(soonest[seat])


# The map unit_id was last sent to: the key of its latest UNIT_SENT on the encounter's log.
static func _sent_to(encounter: CombatEncounter, unit_id: String) -> int:
	for i: int in range(encounter.fact_log.size() - 1, -1, -1):
		var fact: CombatFact = encounter.fact_log[i]
		if fact.kind == CombatFact.Kind.UNIT_SENT and fact.actor_id == unit_id:
			return fact.key
	return -1


static func _is_sapper_door(session: CombatSession, tile: Vector2i) -> bool:
	return (
			session.intents != null
			and session.intents.danger != null
			and session.intents.danger.doors.has(tile)
	)


## One tile's terrain and what stands on it.
class TileView:
	extends RefCounted

	## The tile.
	var tile: Vector2i = CombatFact.NO_TILE
	## Whether it is on the map; everything below is empty when it isn't.
	var is_on_map: bool = false
	## Its terrain's name, such as "Forest".
	var terrain_name: String = ""
	## Avoid a defender gets here. [b]Units:[/b] Hit percent.
	var avoid: int = 0
	## DEF a unit gets here.
	var defense: int = 0
	## RES a unit gets here.
	var resistance: int = 0
	## The unit (or standing breakable) on it; empty for none.
	var occupant_id: String = ""
	## Its name; empty for none.
	var occupant_name: String = ""
	## Its side; [constant CombatFact.CombatSide.NONE] for none or a breakable.
	var occupant_side: CombatFact.CombatSide = CombatFact.CombatSide.NONE
	## The names of the map objects on it besides the occupant, in spot order, each with its state
	## and link in brackets when it has one ([method BoardViewModel.object_note]), such as
	## [code]Door (closed, lever A)[/code].
	var object_names: PackedStringArray = []
	## A door a Sapper's lever could move next turn: [constant HudViewModel.DOOR_CLOSE_WARNING]
	## or [constant HudViewModel.DOOR_OPEN_WARNING]; empty for any other tile.
	var door_warning: String = ""
	## The objective's mark on it, as the board draws it ([ObjectiveTileMark]); null for none.
	var objective_mark: ObjectiveTileMark = null
	## The first object on it a unit can Use ([constant MapObjects.USED_ON_TILE],
	## [constant MapObjects.USED_FROM_NEXT_TO]); [constant MapLayout.ObjectKind.NONE] for none.
	var use_kind: MapLayout.ObjectKind = MapLayout.ObjectKind.NONE
	## That object's link tag, a door group's letter or a passage's number
	## ([method BoardViewModel.tag_of]); empty for none.
	var use_tag: String = ""
	## Whether that object is a container already opened or searched, which works once.
	var is_use_spent: bool = false


## One unit's panel.
class UnitView:
	extends RefCounted

	## Its instance id.
	var unit_id: String = ""
	## Its name ([method BattleText.name_of]).
	var name: String = ""
	## Its unit type or enemy class id ([method CombatState.unit_type_of]), which keys its sprite.
	var unit_type: String = ""
	## Its side.
	var side: CombatFact.CombatSide = CombatFact.CombatSide.NONE
	## The seat that owns it ([method CombatState.seat_of]); -1 for none (an enemy).
	var seat: int = -1
	## HP now.
	var hp: int = 0
	## Maximum HP ([method CombatSession.stats]).
	var max_hp: int = 0
	## Block now.
	var block: int = 0
	## Stance now.
	var stance: int = 0
	## Stance after a refresh ([constant CombatValue.Key.STANCE_MAX]).
	var stance_max: int = 0
	## Whether it may gain Block ([constant CombatValue.Permission.CAN_GAIN_BLOCK]); Haunted's
	## ban denies it.
	var can_gain_block: bool = true
	## The base stats' short names, in [constant HudViewModel.STAT_ROWS] order.
	var stat_names: PackedStringArray = []
	## The base stats' values, in the same order ([method CombatSession.stats]).
	var stat_values: PackedInt32Array = []
	## The effective values, in [constant HudViewModel.EFFECTIVE_NAMES] order
	## ([method HudViewModel.effective_values]).
	var effective_values: PackedInt32Array = []
	## Whether it holds a weapon that strikes; without one the panel dashes DMG, HIT and CRIT.
	var can_strike: bool = false
	## Whether it has taken its turn's action, with no second move left.
	var has_acted: bool = false
	## The Weapon slot's name; empty when it holds nothing.
	var weapon_name: String = ""
	## Whether the weapon in hand is the unit's default
	## ([method InstanceIdAllocator.default_weapon_id]), which [UnitPanel] tags.
	var is_weapon_default: bool = false
	## The weapon in hand's profile, whose icon [UnitPanel] shows beside its name; None when it
	## holds none.
	var weapon_profile: WeaponProfile.Profile = WeaponProfile.Profile.NONE
	## Whether that is a staff, which never counters.
	var is_staff: bool = false
	## The weapon's damage, before Might.
	var weapon_damage: int = 0
	## Hit before the defender's avoid ([constant CombatValue.Key.HIT]).
	var weapon_hit: int = 0
	## Its shortest range, in tiles, effects included.
	var range_min: int = 0
	## Its longest range, in tiles, effects included.
	var range_max: int = 0
	## The stowed weapon's name; empty for none.
	var stowed_name: String = ""
	## Whether the stowed weapon is the unit's default, swapped to the Pouch, which [UnitPanel]
	## tags.
	var is_stowed_default: bool = false
	## The Pouch item's name; empty for none.
	var pouch_name: String = ""
	## A powder keg's tier, 1 to 3 ([method MapObjects.keg_tier_of]); 0 for anything else.
	var keg_tier: int = 0
	## A powder keg's splash to each unit in its blast ([method MapObjects.keg_splash]); 0 for
	## anything else.
	var keg_splash: int = 0


## The turn against par.
class TurnView:
	extends RefCounted

	## The turn: 0 before turn 1's Phase Start (the opening swap window).
	var turn: int = 0
	## The map's par; 0 when it has none set.
	var par: int = 0

	## Whether the turn is past par, which colours the counter. Never with no par set.
	func is_past_par() -> bool:
		return par > 0 and turn > par


## The turn panel: the turn, par, a held map's turns, the darkness's counter and the allies'
## reinforcements, read from the same session values as [TurnView] and [DarknessView].
## [TurnTrack] draws them as text.
class TrackView:
	extends RefCounted

	## The turn: 0 before turn 1's Phase Start (the opening swap window).
	var turn: int = 0
	## The map's par; 0 when it has none set.
	var par: int = 0
	## The darkness's counter; never null.
	var darkness: DarknessView = DarknessView.new()
	## A Survive or Defend map's turns to hold ([member CombatMapDefinition.survive_turns]); 0 on
	## any other map, which [method is_hold] reads.
	var hold_turns: int = 0
	## Turns left to hold, this one included ([member ObjectiveView.turns_left]).
	var turns_to_hold: int = 0
	## The seats whose units are on their way to the map, ascending; empty in solo.
	var support_seats: PackedInt32Array = []
	## Each of [member support_seats]' soonest arrival: the turn whose player phase it lands at.
	var support_turns: PackedInt32Array = []

	## Whether the map is held for its turns (Survive, Defend).
	func is_hold() -> bool:
		return hold_turns > 0

	## Whether the map has a par set; a held map's grades its win like any other's.
	func has_par() -> bool:
		return par > 0

	## The first turn played in the darkness, the turn after the one it arrives at the end of;
	## before arrival only, else 0.
	func darkness_turn() -> int:
		if not darkness.is_coming or darkness.has_arrived:
			return 0
		return maxi(turn, 1) + darkness.turns


## The darkness's counter.
class DarknessView:
	extends RefCounted

	## Whether the darkness comes to this map at all.
	var is_coming: bool = false
	## Whether it has arrived.
	var has_arrived: bool = false
	## Turns until it arrives, or after arrival until the next wave, this turn included: 1 means
	## at the end of this turn.
	var turns: int = 0


## The objective and its progress; [ObjectivePanel] shows the parts its objective uses.
class ObjectiveView:
	extends RefCounted

	## The map's objective.
	var objective: CombatMapDefinition.Objective = CombatMapDefinition.Objective.ROUT
	## The map's combat type: a boss map draws its marked enemy in the boss style, any other map
	## (a key map's mini-boss included) in the leader style ([LeaderMark]).
	var combat_type: CombatMapDefinition.CombatType = CombatMapDefinition.CombatType.STANDARD
	## Its text ([method HudViewModel.objective_text]).
	var text: String = ""
	## Enemies on the map now.
	var enemies_left: int = 0
	## Every enemy marked as a leader or boss, in the order they appeared, defeated ones included.
	var marked_ids: PackedStringArray = []
	## The marked enemies still on the map, in [member marked_ids] order; outlined on the board.
	var marked_left_ids: PackedStringArray = []
	## Their names, in the same order.
	var marked_left_names: PackedStringArray = []
	## The seize tiles, in marker order; drawn on the board.
	var seize_tiles: Array[Vector2i] = []
	## The defend tiles, in marker order; drawn on the board.
	var defend_tiles: Array[Vector2i] = []
	## Whether an enemy stands on a defend tile now: ending its turn there loses the map.
	var is_defend_tile_taken: bool = false
	## The defend tiles an enemy stands on now, in marker order; drawn red on the board.
	var taken_defend_tiles: Array[Vector2i] = []
	## [member CombatMapDefinition.survive_turns]; 0 when unset.
	var survive_turns: int = 0
	## Turns left to survive, this one included until its enemy phase ends; 0 for other
	## objectives and once the last has ended.
	var turns_left: int = 0
	## Every reinforcement point on the map, in marker order, open or closed.
	var points: Array[PointView] = []

	## The tiles of the points still open, in marker order; drawn on the board.
	func open_point_tiles() -> Array[Vector2i]:
		var tiles: Array[Vector2i] = []
		for point: PointView in points:
			if point.is_open():
				tiles.append(point.tile)
		return tiles

	## The soonest turn an open point sends on; -1 when none is open.
	func next_arrival_turn() -> int:
		var soonest: int = -1
		for point: PointView in points:
			if point.next_turn >= 0 and (soonest < 0 or point.next_turn < soonest):
				soonest = point.next_turn
		return soonest


## One reinforcement point.
class PointView:
	extends RefCounted

	## Its [member MapLayout.Marker.index].
	var index: int = -1
	## Its tile.
	var tile: Vector2i = CombatFact.NO_TILE
	## Waves still to come, waiting units counting as one ([method Reinforcements.waves_left]).
	var waves_left: int = 0
	## The turn it next sends on, after that turn's enemy phase; -1 when closed.
	var next_turn: int = -1

	## Whether it can still send.
	func is_open() -> bool:
		return waves_left > 0
