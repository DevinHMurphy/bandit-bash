# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     check_cases.gd
# Author:
# Created:  October 28, 2026
# Modified: November 29, 2026
# ==============================================================================

extends RefCounted
## The authoring check cases for tests/map/run_all.gd: the M1 map passes [MapCheck], a good
## hand-built fixture passes, one bad fixture per [enum MapCheck.Rule] fails that rule alone, on
## the tiles it names, and the door rules hold with fliers outdoors and indoors. Reports each case
## through the check callable it is given.
##
## The good fixture is 10 × 8 plain with a river tile at (5, 0), and holds one of everything the
## check looks at: 8 deployment tiles, a reinforcement point, a two-door lever group, a door no
## lever pulls (a lockpick opens it), a passage pair, 3 powder kegs and 2 containers, and no turn
## par, so no darkness; the darkness cases give it a par and source candidates. Each bad fixture
## changes one thing. The reachability cases wall in a one-tile room at (8, 2) and change how it
## is entered.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "map"

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"

const OBJECT_SPOT: MapLayout.MarkerKind = MapLayout.MarkerKind.OBJECT_SPOT
const DEPLOYMENT: MapLayout.MarkerKind = MapLayout.MarkerKind.DEPLOYMENT
const DOOR: MapLayout.ObjectKind = MapLayout.ObjectKind.DOOR
const LEVER: MapLayout.ObjectKind = MapLayout.ObjectKind.LEVER
const PASSAGE: MapLayout.ObjectKind = MapLayout.ObjectKind.PASSAGE

const ROUT: CombatMapDefinition.Objective = CombatMapDefinition.Objective.ROUT
const SURVIVE: CombatMapDefinition.Objective = CombatMapDefinition.Objective.SURVIVE

const WIDTH: int = 10
const HEIGHT: int = 8
const RIVER: Vector2i = Vector2i(5, 0)

# A free plain tile the bad fixtures add their marker on.
const SPARE: Vector2i = Vector2i(7, 1)

# The reachability cases' walled room and the one wall tile a door or debris may replace.
const ROOM: Vector2i = Vector2i(8, 2)
const ROOM_DOOR: Vector2i = Vector2i(8, 3)
const REACH: MapCheck.Rule = MapCheck.Rule.REACHABILITY

var _check: Callable
var _terrains: Dictionary[String, MapLayout.Terrain] = {}


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_test_m1_passes()
	_test_good_fixture()
	_test_load_problem()
	_test_negative_tile()
	_test_deployment_tiles()
	_test_powder_kegs()
	_test_container_index()
	_test_objective_tile()
	_test_reinforcement_point()
	_test_door_group()
	_test_lever_group()
	_test_passage_pair()
	_test_darkness_sources()
	_test_reachability()
	_test_flier_doors()


func _test_m1_passes() -> void:
	var definition: CombatMapDefinition = load(M1_DEFINITION) as CombatMapDefinition
	_ok("check: the M1 definition loads", definition != null)
	if definition == null:
		return
	var layout: MapLayout = MapLoader.load_layout(definition)
	_ok("check: the M1 map loads", layout != null)
	if layout == null:
		return
	var failures: Array[MapCheck.Failure] = MapCheck.check(definition, layout)
	_ok("check: the M1 map passes", failures.is_empty(), MapCheck.describe(failures))


func _test_good_fixture() -> void:
	for objective: CombatMapDefinition.Objective in [ROUT, SURVIVE]:
		var label: String = (CombatMapDefinition.Objective.find_key(objective) as String)
		var failures: Array[MapCheck.Failure] = MapCheck.check(
				_definition(objective), _good_layout(true)
		)
		_ok(
				"check: the good fixture passes as %s" % [label.to_lower()],
				failures.is_empty(),
				MapCheck.describe(failures)
		)


func _test_load_problem() -> void:
	var layout: MapLayout = _good_layout(true)
	layout.problems.append("no terrain \"lava\" at (3, 3)")
	_only("load problem: fails", layout, _definition(), MapCheck.Rule.LOAD_PROBLEM, [null])
	_same(
			"load problem: the loader's text",
			MapCheck.describe(MapCheck.check(_definition(), layout)),
			"LOAD_PROBLEM: no terrain \"lava\" at (3, 3)"
	)


func _test_negative_tile() -> void:
	var layout: MapLayout = _good_layout(false)
	layout.set_terrain(Vector2i(-1, 2), _terrain("plain"))
	layout.index_markers()
	_only(
			"negative tile: a tile",
			layout,
			_definition(),
			MapCheck.Rule.NEGATIVE_TILE,
			[Vector2i(-1, 2)]
	)

	var marked: MapLayout = _good_layout(false)
	marked.set_terrain(Vector2i(3, -1), _terrain("plain"))
	marked.add_marker(MapLayout.MarkerKind.ENEMY_SLOT, Vector2i(3, -1))
	marked.index_markers()
	_only(
			"negative tile: a tile and its marker",
			marked,
			_definition(),
			MapCheck.Rule.NEGATIVE_TILE,
			[Vector2i(3, -1), Vector2i(3, -1)]
	)


func _test_deployment_tiles() -> void:
	var layout: MapLayout = _good_layout(false)
	layout.markers.erase(layout.markers_of(DEPLOYMENT)[0])
	layout.index_markers()
	_only(
			"deployment: 7 tiles fail",
			layout,
			_definition(),
			MapCheck.Rule.DEPLOYMENT_TILES,
			[null]
	)
	_same(
			"deployment: says how many",
			MapCheck.describe(MapCheck.check(_definition(), layout)),
			"DEPLOYMENT_TILES: 7 deployment tiles, 8 needed"
	)


func _test_powder_kegs() -> void:
	var layout: MapLayout = _good_layout(false)
	layout.add_marker(OBJECT_SPOT, Vector2i(6, 6), MapLayout.ObjectKind.POWDER_KEG)
	layout.index_markers()
	_only(
			"kegs: a fourth fails, on its tile",
			layout,
			_definition(),
			MapCheck.Rule.POWDER_KEGS,
			[Vector2i(6, 6)]
	)


func _test_container_index() -> void:
	var repeated: MapLayout = _good_layout(true)
	var containers: Array[MapLayout.Marker] = _containers(repeated)
	containers[1].container_index = containers[0].container_index
	_only(
			"containers: a repeated index",
			repeated,
			_definition(),
			MapCheck.Rule.CONTAINER_INDEX,
			[containers[1].tile]
	)

	var missing: MapLayout = _good_layout(true)
	var unindexed: MapLayout.Marker = _containers(missing)[0]
	unindexed.container_index = -1
	_only(
			"containers: no index",
			missing,
			_definition(),
			MapCheck.Rule.CONTAINER_INDEX,
			[unindexed.tile]
	)


func _test_objective_tile() -> void:
	var needs: Dictionary[CombatMapDefinition.Objective, MapLayout.MarkerKind] = {
		CombatMapDefinition.Objective.SEIZE: MapLayout.MarkerKind.SEIZE,
		CombatMapDefinition.Objective.DEFEND: MapLayout.MarkerKind.DEFEND,
		CombatMapDefinition.Objective.DEFEAT_LEADER: MapLayout.MarkerKind.LEADER_SLOT,
		CombatMapDefinition.Objective.DEFEAT_BOSS: MapLayout.MarkerKind.LEADER_SLOT,
	}
	for objective: CombatMapDefinition.Objective in needs:
		var label: String = (CombatMapDefinition.Objective.find_key(objective) as String)
		label = label.to_lower()
		_only(
				"objective: %s without its tile" % [label],
				_good_layout(true),
				_definition(objective),
				MapCheck.Rule.OBJECTIVE_TILE,
				[null]
		)
		var marked: MapLayout = _good_layout(false)
		marked.add_marker(needs[objective], SPARE)
		marked.index_markers()
		var failures: Array[MapCheck.Failure] = MapCheck.check(_definition(objective), marked)
		_ok(
				"objective: %s with its tile passes" % [label],
				failures.is_empty(),
				MapCheck.describe(failures)
		)
	_only(
			"objective: no definition",
			_good_layout(true),
			null,
			MapCheck.Rule.OBJECTIVE_TILE,
			[null]
	)


func _test_reinforcement_point() -> void:
	var layout: MapLayout = _good_layout(false)
	layout.add_marker(MapLayout.MarkerKind.REINFORCEMENT_POINT, RIVER)
	layout.index_markers()
	_only(
			"reinforcement: a point on a river",
			layout,
			_definition(),
			MapCheck.Rule.REINFORCEMENT_POINT,
			[RIVER]
	)
	_same(
			"reinforcement: names who can't stand there",
			MapCheck.describe(MapCheck.check(_definition(), layout)),
			"REINFORCEMENT_POINT at (5, 0): point 0: DEFAULT, HEAVY, MOUNTED can't stand here"
	)


func _test_door_group() -> void:
	var layout: MapLayout = _good_layout(false)
	_spot(layout, SPARE, DOOR, 5)
	layout.index_markers()
	_only(
			"doors: a group no lever pulls",
			layout,
			_definition(),
			MapCheck.Rule.DOOR_GROUP,
			[SPARE]
	)


func _test_lever_group() -> void:
	var no_group: MapLayout = _good_layout(false)
	_spot(no_group, SPARE, LEVER)
	no_group.index_markers()
	_only("levers: in no group", no_group, _definition(), MapCheck.Rule.LEVER_GROUP, [SPARE])

	var no_door: MapLayout = _good_layout(false)
	_spot(no_door, SPARE, LEVER, 3)
	no_door.index_markers()
	_only(
			"levers: a group with no door",
			no_door,
			_definition(),
			MapCheck.Rule.LEVER_GROUP,
			[SPARE]
	)


func _test_passage_pair() -> void:
	var no_pair: MapLayout = _good_layout(false)
	_spot(no_pair, SPARE, PASSAGE)
	no_pair.index_markers()
	_only(
			"passages: an end in no pair",
			no_pair,
			_definition(),
			MapCheck.Rule.PASSAGE_PAIR,
			[SPARE]
	)

	var one_end: MapLayout = _good_layout(false)
	_spot(one_end, SPARE, PASSAGE, -1, 4)
	one_end.index_markers()
	_only(
			"passages: a pair with one end",
			one_end,
			_definition(),
			MapCheck.Rule.PASSAGE_PAIR,
			[SPARE]
	)

	var three_ends: MapLayout = _good_layout(false)
	_spot(three_ends, SPARE, PASSAGE, -1, 0)
	three_ends.index_markers()
	_only(
			"passages: a pair with three ends",
			three_ends,
			_definition(),
			MapCheck.Rule.PASSAGE_PAIR,
			[Vector2i(2, 0), SPARE, Vector2i(7, 7)]
	)


# With a turn par the good fixture needs its candidates: a two-tile one at (0, 0)-(0, 1), group 0,
# and a one-tile one at (9, 7).
func _test_darkness_sources() -> void:
	var dark: CombatMapDefinition = _definition()
	dark.turn_par = 5
	var failures: Array[MapCheck.Failure] = MapCheck.check(dark, _dark_layout([]))
	_ok("darkness: two candidates pass", failures.is_empty(), MapCheck.describe(failures))

	var one: MapLayout = _good_layout(false)
	_source(one, Vector2i(0, 0), 0)
	_source(one, Vector2i(0, 1), 0)
	one.index_markers()
	_only("darkness: one candidate fails", one, dark, MapCheck.Rule.DARKNESS_SOURCES, [null])
	_same(
			"darkness: says how many",
			MapCheck.describe(MapCheck.check(dark, one)),
			"DARKNESS_SOURCES: 1 source candidates, 2 needed"
	)
	_only(
			"darkness: none fails",
			_good_layout(true),
			dark,
			MapCheck.Rule.DARKNESS_SOURCES,
			[null]
	)

	_only(
			"darkness: a candidate only on a closed door fails",
			_dark_layout([[Vector2i(5, 5), -1]]),
			dark,
			MapCheck.Rule.DARKNESS_SOURCES,
			[Vector2i(5, 5)]
	)
	var walled: MapLayout = _dark_layout([[SPARE, -1]])
	walled.set_terrain(SPARE, _terrain("wall"))
	_only(
			"darkness: a candidate only on a wall fails",
			walled,
			dark,
			MapCheck.Rule.DARKNESS_SOURCES,
			[SPARE]
	)
	var half: Array[MapCheck.Failure] = MapCheck.check(
			dark, _dark_layout([[Vector2i(5, 5), 3], [Vector2i(5, 6), 3]])
	)
	_ok(
			"darkness: one floodable tile is enough for a candidate",
			half.is_empty(),
			MapCheck.describe(half)
	)

	var survive: CombatMapDefinition = _definition(SURVIVE)
	survive.turn_par = 5
	var undrained: Array[MapCheck.Failure] = MapCheck.check(survive, _good_layout(true))
	_ok(
			"darkness: a Survive map with a par needs none",
			undrained.is_empty(),
			MapCheck.describe(undrained)
	)


# The reachability cases wall in ROOM, a one-tile room at (8, 2), leaving the wall at ROOM_DOOR
# (8, 3) open only where a case puts a door or debris; each changes one thing.
func _test_reachability() -> void:
	var own: MapLayout = _room_layout(true)
	_spot(own, ROOM_DOOR, DOOR, 7)
	_spot(own, ROOM, LEVER, 7)
	own.index_markers()
	_only("reach: a lever behind its own door", own, _definition(), REACH, [ROOM])
	_same(
			"reach: says the lever is behind its own door",
			MapCheck.describe(MapCheck.check(_definition(), own)),
			"REACHABILITY at (8, 2): lever of group 7 is behind its own door (group 7)"
	)

	var seize: CombatMapDefinition = _definition(CombatMapDefinition.Objective.SEIZE)
	var keyed: MapLayout = _room_layout(true)
	_spot(keyed, ROOM_DOOR, DOOR)
	keyed.add_marker(MapLayout.MarkerKind.SEIZE, ROOM)
	keyed.index_markers()
	_only("reach: an objective behind a key-only door", keyed, seize, REACH, [ROOM])
	_same(
			"reach: names the key-only door",
			MapCheck.describe(MapCheck.check(seize, keyed)),
			"REACHABILITY at (8, 2): the seize tile is behind key-only door at (8, 3)"
	)
	var chest: MapLayout = _room_layout(true)
	_spot(chest, ROOM_DOOR, DOOR)
	_spot(chest, ROOM, MapLayout.ObjectKind.BOOK_SHELF)
	chest.index_markers()
	var looted: Array[MapCheck.Failure] = MapCheck.check(_definition(), chest)
	_ok("reach: loot behind a key-only door passes", looted.is_empty(), MapCheck.describe(looted))

	var walled: MapLayout = _room_layout(false)
	walled.add_marker(MapLayout.MarkerKind.ENEMY_SLOT, ROOM)
	walled.index_markers()
	_only("reach: an enemy slot walled off", walled, _definition(), REACH, [ROOM])
	_same(
			"reach: says the slot is walled off",
			MapCheck.describe(MapCheck.check(_definition(), walled)),
			"REACHABILITY at (8, 2): an enemy slot is walled off"
	)
	var survive: Array[MapCheck.Failure] = MapCheck.check(_definition(SURVIVE), walled)
	_ok(
			"reach: Survive needs no enemy slot reached",
			survive.is_empty(),
			MapCheck.describe(survive)
	)

	var trap: MapLayout = _room_layout(true)
	_spot(trap, ROOM_DOOR, DOOR, 7)
	_spot(trap, Vector2i(6, 6), LEVER, 7)
	trap.index_markers()
	_only("reach: a lever door with no lever on its far side", trap, _definition(), REACH, [ROOM])
	_same(
			"reach: says who is shut in",
			MapCheck.describe(MapCheck.check(_definition(), trap)),
			"REACHABILITY at (8, 2): shut in when group 7's doors close: no lever of the group on"
					+ " this side"
	)
	var both: MapLayout = _room_layout(true)
	_spot(both, ROOM_DOOR, DOOR, 7)
	_spot(both, Vector2i(6, 6), LEVER, 7)
	_spot(both, ROOM, LEVER, 7)
	both.index_markers()
	var sided: Array[MapCheck.Failure] = MapCheck.check(_definition(), both)
	_ok("reach: a lever on each side passes", sided.is_empty(), MapCheck.describe(sided))

	var tunnel: MapLayout = _room_layout(false)
	_spot(tunnel, ROOM, PASSAGE, -1, 1)
	_spot(tunnel, Vector2i(6, 6), PASSAGE, -1, 1)
	tunnel.add_marker(MapLayout.MarkerKind.ENEMY_SLOT, ROOM)
	tunnel.index_markers()
	var passed: Array[MapCheck.Failure] = MapCheck.check(_definition(), tunnel)
	_ok("reach: a passage is a route", passed.is_empty(), MapCheck.describe(passed))

	var debris: MapLayout = _room_layout(true)
	_spot(debris, ROOM_DOOR, MapLayout.ObjectKind.WOODEN_DEBRIS)
	debris.add_marker(MapLayout.MarkerKind.ENEMY_SLOT, ROOM)
	debris.index_markers()
	_only("reach: debris is not a route", debris, _definition(), REACH, [ROOM])
	_same(
			"reach: says it takes breaking",
			MapCheck.describe(MapCheck.check(_definition(), debris)),
			"REACHABILITY at (8, 2): an enemy slot is reached only by breaking debris or a"
					+ " powder keg"
	)


# The door rules with fliers (RF-042). The commander's walk proves every map, indoors or out, so
# a key-only door still guards an objective on both. Outdoors no door stops a flier, so a room
# only fliers stand in (a river ringed by spiked walls) behind a lever door with no lever inside
# passes; indoors a flier is shut in there. A room the commander is shut in is named once.
func _test_flier_doors() -> void:
	var indoor: CombatMapDefinition = _definition(CombatMapDefinition.Objective.SEIZE)
	indoor.is_indoors = true
	var keyed: MapLayout = _room_layout(true)
	_spot(keyed, ROOM_DOOR, DOOR)
	keyed.add_marker(MapLayout.MarkerKind.SEIZE, ROOM)
	keyed.index_markers()
	_only(
			"flier doors: outdoors, a key-only door still guards an objective",
			keyed,
			_definition(CombatMapDefinition.Objective.SEIZE),
			REACH,
			[ROOM]
	)
	_only("flier doors: so it does indoors", keyed, indoor, REACH, [ROOM])

	var roofed: CombatMapDefinition = _definition()
	roofed.is_indoors = true
	var pocket: MapLayout = _room_layout(true, "spiked_wall")
	pocket.set_terrain(ROOM, _terrain("river"))
	_spot(pocket, ROOM_DOOR, DOOR, 7)
	_spot(pocket, Vector2i(6, 6), LEVER, 7)
	pocket.index_markers()
	var outside: Array[MapCheck.Failure] = MapCheck.check(_definition(), pocket)
	_ok(
			"flier doors: outdoors, a fliers' room behind a lever door passes",
			outside.is_empty(),
			MapCheck.describe(outside)
	)
	_only("flier doors: indoors, a flier is shut in there", pocket, roofed, REACH, [ROOM])
	_same(
			"flier doors: says a flier is shut in",
			MapCheck.describe(MapCheck.check(roofed, pocket)),
			"REACHABILITY at (8, 2): a flier is shut in when group 7's doors close: no lever of the"
					+ " group on this side"
	)

	var trap: MapLayout = _room_layout(true, "spiked_wall")
	_spot(trap, ROOM_DOOR, DOOR, 7)
	_spot(trap, Vector2i(6, 6), LEVER, 7)
	trap.index_markers()
	_only("flier doors: indoors, the commander's trap is named once", trap, roofed, REACH, [ROOM])


# The good fixture, unindexed, with border (walls unless named) around ROOM; ROOM_DOOR stays
# plain when has_gap.
func _room_layout(has_gap: bool, border: String = "wall") -> MapLayout:
	var layout: MapLayout = _good_layout(false)
	for y: int in range(ROOM.y - 1, ROOM.y + 2):
		for x: int in range(ROOM.x - 1, ROOM.x + 2):
			var tile: Vector2i = Vector2i(x, y)
			if tile != ROOM and not (has_gap and tile == ROOM_DOOR):
				layout.set_terrain(tile, _terrain(border))
	return layout


# The good fixture with the two darkness candidates of _test_darkness_sources(), plus extra
# [tile, group id] darkness markers, indexed.
func _dark_layout(extra: Array) -> MapLayout:
	var layout: MapLayout = _good_layout(false)
	_source(layout, Vector2i(0, 0), 0)
	_source(layout, Vector2i(0, 1), 0)
	_source(layout, Vector2i(9, 7), -1)
	# Untyped: each entry is an array literal.
	for entry: Variant in extra:
		var marker: Array = entry
		_source(layout, marker[0] as Vector2i, marker[1] as int)
	layout.index_markers()
	return layout


func _source(layout: MapLayout, tile: Vector2i, group_id: int) -> void:
	layout.add_marker(MapLayout.MarkerKind.DARKNESS_SOURCE, tile).group_id = group_id


# The good fixture (see the class doc), indexed when is_indexed; bad fixtures add markers first.
func _good_layout(is_indexed: bool) -> MapLayout:
	var layout: MapLayout = MapLayout.new()
	layout.map_id = "check_fixture"
	for y: int in HEIGHT:
		for x: int in WIDTH:
			var tile: Vector2i = Vector2i(x, y)
			layout.set_terrain(tile, _terrain("river" if tile == RIVER else "plain"))
	for y: int in range(4, 8):
		for x: int in 2:
			layout.add_marker(DEPLOYMENT, Vector2i(x, y))
	layout.add_marker(MapLayout.MarkerKind.REINFORCEMENT_POINT, Vector2i(9, 0))
	_spot(layout, Vector2i(3, 1), LEVER, 0)
	_spot(layout, Vector2i(4, 3), DOOR, 0)
	_spot(layout, Vector2i(4, 4), DOOR, 0)
	_spot(layout, Vector2i(5, 5), DOOR)
	_spot(layout, Vector2i(2, 0), PASSAGE, -1, 0)
	_spot(layout, Vector2i(7, 7), PASSAGE, -1, 0)
	for y: int in range(2, 5):
		_spot(layout, Vector2i(6, y), MapLayout.ObjectKind.POWDER_KEG)
	_spot(layout, Vector2i(8, 5), MapLayout.ObjectKind.CHEST)
	_spot(layout, Vector2i(8, 6), MapLayout.ObjectKind.HOUSE)
	if is_indexed:
		layout.index_markers()
	return layout


func _spot(
		layout: MapLayout,
		tile: Vector2i,
		object_kind: MapLayout.ObjectKind,
		group_id: int = -1,
		pair_id: int = -1
) -> MapLayout.Marker:
	var marker: MapLayout.Marker = layout.add_marker(OBJECT_SPOT, tile, object_kind)
	marker.group_id = group_id
	marker.pair_id = pair_id
	return marker


func _containers(layout: MapLayout) -> Array[MapLayout.Marker]:
	var found: Array[MapLayout.Marker] = []
	for marker: MapLayout.Marker in layout.markers_of(OBJECT_SPOT):
		if MapLayout.CONTAINERS.has(marker.object_kind):
			found.append(marker)
	return found


func _terrain(id: String) -> MapLayout.Terrain:
	if not _terrains.has(id):
		_terrains[id] = MapLayout.Terrain.from_definition(MapLoader.load_terrain(id))
	return _terrains[id]


func _definition(objective: CombatMapDefinition.Objective = ROUT) -> CombatMapDefinition:
	var definition: CombatMapDefinition = CombatMapDefinition.new()
	definition.id = "check_fixture"
	definition.objective = objective
	return definition


# Passes when the check fails layout on rule alone, one failure per entry of tiles, in order: a
# Vector2i is that failure's tile, null a failure about no tile.
func _only(
		case_name: String,
		layout: MapLayout,
		definition: CombatMapDefinition,
		rule: MapCheck.Rule,
		tiles: Array
) -> void:
	var failures: Array[MapCheck.Failure] = MapCheck.check(definition, layout)
	var where: Array = []
	var is_only_rule: bool = true
	for failure: MapCheck.Failure in failures:
		is_only_rule = is_only_rule and failure.rule == rule
		where.append(failure.tile if failure.has_tile else null)
	_ok(
			case_name,
			is_only_rule and where == tiles,
			MapCheck.describe(failures).replace("\n", "; ")
	)


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])
