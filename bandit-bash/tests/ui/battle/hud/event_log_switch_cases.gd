# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     event_log_switch_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends RefCounted
## The event log's container per map for the ui/display suite (ui-lift.md, Event log), on a log
## of its own at the base size tracking two M1 battles' maps as a co-op battle's: a switch away
## and back keeps each map's lines (the same nodes, none freed), the filters and open state (one
## set for the log) and its scroll and "↓ N new"; a hidden map's log grows as its facts play and
## trims at [member EventLog.max_lines], freeing the oldest node; [method EventLog.track_maps]
## dropping a map frees its container; a solo log holds one container. No autoload is named or
## needed.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const LOG_SCENE: PackedScene = preload("res://ui/battle/hud/event_log/event_log.tscn")
const BATTLE_THEME: Theme = preload("res://ui/theme/battle_theme.tres")
const SEED: int = 0x0C0FFFA
const BASE_SCREEN_SIZE: Vector2i = Vector2i(1280, 720)

# Waits each map's log is filled with: more than the log shows at the base size, so it scrolls.
const FILL: int = 60

# The cap the trim case sets, below FILL so a hidden map passes it.
const SMALL_CAP: int = 30

const EVENTS: EventLogWriter.Group = EventLogWriter.Group.EVENTS
const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null
var _map: CombatMapDefinition = null
var _runs: Array[CampaignSession] = []
var _layer: CanvasLayer = null

# Facts _fill has played, so each move goes to a tile of its own.
var _played: int = 0


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the log is added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_map = load(M1_DEFINITION) as CombatMapDefinition
	if _map == null:
		_check.call("log switch: the M1 map definition loads", false, M1_DEFINITION)
		return
	var window: Window = _root.get_window()
	var old_size: Vector2i = window.size
	window.size = BASE_SCREEN_SIZE
	_test_switch()
	_test_hidden_growth()
	_test_drop()
	_test_solo()
	window.size = old_size


# Two maps filled, the first scrolled up, a filter off: switching to the second and back keeps
# every node, the filter and the open state, and the first's scroll; its facts played meanwhile
# count in its "↓ N new".
func _test_switch() -> void:
	var log: EventLog = _new_log()
	var a: CombatSession = _new_map()
	var b: CombatSession = _new_map()
	if a == null or b == null:
		_close()
		return
	log.track_maps([a, b] as Array[CombatSession])
	log.bind(a)
	_fill(a, FILL)
	_fill(b, FILL)
	log.get_filter_row().set_group_shown(EVENTS, false)
	var mask: int = log.get_filter_row().get_shown_mask()
	_lay_out(log)
	log.scroll_to_end()
	_lay_out(log)
	log.scroll_lines(-5)
	var scroll_a: int = log.get_scroll()
	var texts_a: PackedStringArray = log.get_texts()
	var shown_a: int = log.get_shown_texts().size()
	var ids_a: Array[int] = _ids(log.get_entry_nodes())
	log.bind(b)
	_lay_out(log)
	var ids_b: Array[int] = _ids(log.get_entry_nodes())
	var b_filtered: bool = log.get_shown_texts().size() < log.get_texts().size()
	var b_following: bool = log.is_following()
	log.scroll_lines(-3)
	var scroll_b: int = log.get_scroll()
	log.set_open(false)
	_fill(a, 3)
	log.bind(a)
	_lay_out(log)
	var a_closed: bool = not log.is_open()
	log.set_open(true)
	_lay_out(log)
	var jump: Button = log.get_node(^"%JumpButton")
	var jump_text: String = jump.text if jump.visible else "(hidden)"
	var ids_a_back: Array[int] = _ids(log.get_entry_nodes())
	var ids_both: Array[int] = ids_a.duplicate()
	ids_both.append_array(ids_b)
	_check.call("log switch: a map shown again has the same nodes, its old lines first", (
			ids_a_back.slice(0, ids_a.size()) == ids_a
			and ids_a_back.size() == ids_a.size() + 3
			and log.get_texts().slice(0, texts_a.size()) == texts_a
			and _all_live(ids_both)
	), "%d nodes, then %d" % [ids_a.size(), ids_a_back.size()])
	_check.call("log switch: the filters and open state carry from map to map", (
			b_filtered
			and log.get_filter_row().get_shown_mask() == mask
			and a_closed
	), "b filtered %s, mask %d, a closed %s" % [b_filtered, mask, a_closed])
	# The facts played on the hidden map that the filter shows: the waits hidden count for none.
	var shown_new: int = log.get_shown_texts().size() - shown_a
	_check.call("log switch: each map keeps its scroll and its '↓ N new'", (
			b_following
			and scroll_a > 0
			and log.get_scroll() == scroll_a
			and not log.is_following()
			and shown_new > 0
			and jump_text == log.jump_format % [shown_new]
	), "a %d of %d, jump '%s' of %d" % [log.get_scroll(), scroll_a, jump_text, shown_new])
	log.get_filter_row().set_group_shown(EVENTS, true)
	log.bind(b)
	_lay_out(log)
	_check.call("log switch: the other map back at its own scroll", (
			log.get_scroll() == scroll_b and _ids(log.get_entry_nodes()) == ids_b
	), "b %d of %d" % [log.get_scroll(), scroll_b])
	_close()


# A hidden map's container takes a node per fact as it plays, and past the cap frees the oldest.
func _test_hidden_growth() -> void:
	var log: EventLog = _new_log()
	log.max_lines = SMALL_CAP
	var a: CombatSession = _new_map()
	var b: CombatSession = _new_map()
	if a == null or b == null:
		_close()
		return
	log.track_maps([a, b] as Array[CombatSession])
	log.bind(b)
	_fill(b, 1)
	var b_box: Node = log.get_entry_nodes()[0].get_parent()
	var oldest: Control = log.get_entry_nodes()[0]
	log.bind(a)
	var start: int = b_box.get_child_count()
	_fill(b, 5)
	var grown: int = b_box.get_child_count()
	_fill(b, FILL)
	var capped: int = b_box.get_child_count()
	log.bind(b)
	_check.call("log switch: a hidden map's log grows as its facts play", (
			grown == start + 5 and log.get_entry_nodes()[0].get_parent() == b_box
	), "%d, then %d" % [start, grown])
	_check.call("log switch: a hidden map's log trims at max_lines, freeing the oldest node", (
			capped == SMALL_CAP
			and log.get_texts().size() == SMALL_CAP
			and oldest.get_parent() == null
			and oldest.is_queued_for_deletion()
	), "%d kept, oldest in tree %s" % [capped, oldest.get_parent() != null])
	_close()


# track_maps without a map frees its container; the map kept is untouched.
func _test_drop() -> void:
	var log: EventLog = _new_log()
	var a: CombatSession = _new_map()
	var b: CombatSession = _new_map()
	if a == null or b == null:
		_close()
		return
	log.track_maps([a, b] as Array[CombatSession])
	log.bind(b)
	_fill(b, 4)
	var b_box: Node = log.get_entry_nodes()[0].get_parent()
	log.bind(a)
	_fill(a, 4)
	var ids_a: Array[int] = _ids(log.get_entry_nodes())
	log.track_maps([a] as Array[CombatSession])
	_check.call("log switch: a map track_maps drops has its container freed", (
			not log.is_tracking(b)
			and b_box.get_parent() == null
			and b_box.is_queued_for_deletion()
			and _ids(log.get_entry_nodes()) == ids_a
			and _containers(log) == 1
	), "b tracked %s, %d containers" % [log.is_tracking(b), _containers(log)])
	_close()


# A solo battle's one map: one container, its lines as written, a rebind starting it afresh.
func _test_solo() -> void:
	var log: EventLog = _new_log()
	var a: CombatSession = _new_map()
	if a == null:
		_close()
		return
	log.track_maps([a] as Array[CombatSession])
	log.bind(a)
	_fill(a, 4)
	var waits: int = 0
	for text: String in log.get_texts():
		waits += 1 if text.ends_with(" waits") else 0
	_check.call("log switch: a solo log has one container and its lines", (
			_containers(log) == 1 and waits == 2 and log.get_texts().size() == 4
	), "%d containers, %s" % [_containers(log), log.get_texts()])
	_close()


# A log on its own in the right column at the base size, under the battle theme.
func _new_log() -> EventLog:
	_layer = CanvasLayer.new()
	_root.add_child(_layer)
	var holder: Control = Control.new()
	holder.theme = BATTLE_THEME
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(holder)
	var log: EventLog = LOG_SCENE.instantiate()
	holder.add_child(log)
	return log


# A new M1 battle's map, its run kept to close; null, failing, when it can't begin.
func _new_map() -> CombatSession:
	var run: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, SEED, PackedInt32Array([0])
	)
	_runs.append(run)
	var battle: CombatEncounter = BattleViewCases.begin_m1(_catalog, _map, run)
	if battle == null:
		_check.call("log switch: the M1 battle begins", false, "begin_battle gave no battle")
		return null
	return battle.get_session(0)


# Plays count facts of map's first player unit on its bus, as playback does: a move (Movement)
# then a wait (Events), by turns, each move to a tile of its own, so no two move lines match.
func _fill(map: CombatSession, count: int) -> void:
	var unit: String = map.state.units_of(PLAYER)[0]
	for _i: int in count:
		_played += 1
		if _played % 2 == 0:
			map.bus.play(CombatFact.new(CombatFact.Kind.UNIT_WAITED, unit))
			continue
		var move: CombatFact = CombatFact.new(CombatFact.Kind.UNIT_MOVED, unit)
		move.tile = Vector2i(_played, 0)
		map.bus.play(move)


func _close() -> void:
	if is_instance_valid(_layer):
		_layer.free()
	_layer = null
	for run: CampaignSession in _runs:
		run.close()
	_runs.clear()


# Sorts the log's containers twice, as a frame's layout would.
static func _lay_out(log: EventLog) -> void:
	for _pass: int in 2:
		log.notification(Container.NOTIFICATION_SORT_CHILDREN)
		for node: Node in log.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)


static func _ids(nodes: Array[Control]) -> Array[int]:
	var ids: Array[int] = []
	for node: Control in nodes:
		ids.append(node.get_instance_id())
	return ids


# Whether every instance id is a node still in the tree, none freed or queued to be.
static func _all_live(ids: Array[int]) -> bool:
	for id: int in ids:
		var node: Node = instance_from_id(id) as Node
		if node == null or not node.is_inside_tree() or node.is_queued_for_deletion():
			return false
	return true


# The map containers under the log's lines: none queued to be freed.
static func _containers(log: EventLog) -> int:
	var count: int = 0
	for child: Node in log.get_node(^"%Lines").get_children():
		if not child.is_queued_for_deletion():
			count += 1
	return count
