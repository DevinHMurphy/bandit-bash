# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     campaign_map_view.gd
# Author:
# Created:  November 14, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name CampaignMapView
extends Control
## The whole campaign map at once (game-vision.md, Run structure: fully visible from the start):
## every node a [MapNodeButton] in its floor and column, floor 1 at the bottom and the Boss at the
## top, the paths between them drawn as lines, the route taken and the next steps in their colours.
## The grid fills the rect less [member padding], re-laid out on resize; its minimum height fits
## every floor at [member node_size] plus [member floor_gap], so the screen scrolls it. Only
## reachable nodes take focus: left and right between them in column order, stopping at the ends
## (Godot_FE), up stays put, down goes to [member focus_below] when set. A press emits
## [signal node_chosen]; the screen sends the command. In co-op a [MapVoteBadge] beside each voted
## node shows its voters. Reading only. Its motion (motion.md), started by the screen and tracked
## on the view ([method Motion.track]) so a press ends it: the floors' reveal, a choice's press and
## dash, the push in and pull out, new teammates' pips and the route draw's frame.

## The player pressed reachable node [param node_id], by click, key or pad.
signal node_chosen(node_id: int)

## Node [param node_id] was hovered or took focus, so the screen can describe it.
signal node_inspected(node_id: int)

const NODE_SCENE: PackedScene = preload("res://ui/campaign/map_node_button.tscn")
const BADGE_SCENE: PackedScene = preload("res://ui/campaign/map_vote_badge.tscn")
const DASH_SCENE: PackedScene = preload("res://ui/campaign/route_dash.tscn")
const FRAME_SCENE: PackedScene = preload("res://ui/campaign/route_draw_frame.tscn")

## How far the map scales about a stop as it pushes in, and starts from as it pulls out
## (motion.md: map scales 1.08 → 1). [b]Units:[/b] times its size.
const PUSH_SCALE: float = 1.08

## How long the route draw's frame steps through the voted stops before it lands (motion.md,
## Co-op: route draw). [b]Units:[/b] seconds.
const DRAW_STEP_SECONDS: float = 1.2

# The share of Motion's Screen token a push in or pull out takes: the half the screen's own exit
# or enter takes in the ScreenHost's swap ("200 out, overlapping 200 in").
const _PUSH_SHARE: float = 0.5

# ASSUMPTION: (P24 504) each floor fades in over Motion's Instant (100 ms), 30 ms after the one
# below: 18 floors end near motion.md's 600 ms.
const _FLOOR_FADE: Motion.Duration = Motion.Duration.INSTANT

# ASSUMPTION: (P24 507) the frame circles the voted stops one or two whole times before it lands,
# the count drawn from the draw itself, so every seat sees the same steps.
const _DRAW_LAPS_MIN: int = 1
const _DRAW_LAPS_MAX: int = 2

# ASSUMPTION: (P24 507) each of the frame's steps takes this many times as long as the one
# before: "slowing over 1.2 s".
const _DRAW_SLOWING: float = 1.25

# How much the winner swells as it pulses after the draw lands: a stop's press peak.
const _WINNER_PEAK: float = 1.08

# The winner's pulse: motion.md's 1.6 s draw less the frame's 1.2 s is 400 ms, Motion's Screen.
const _WINNER_PULSE: Motion.Duration = Motion.Duration.SCREEN

## Each node type's name, as the map's tooltips, its legend and the node placeholder show it.
const TYPE_NAMES: Dictionary[CampaignGraph.NodeType, String] = {
	CampaignGraph.NodeType.STANDARD: "Combat",
	CampaignGraph.NodeType.KEY: "Key combat",
	CampaignGraph.NodeType.BOSS: "Boss",
	CampaignGraph.NodeType.ARMORY: "Armory",
	CampaignGraph.NodeType.GUILDHALL: "Guildhall",
	CampaignGraph.NodeType.UNKNOWN: "Unknown",
	CampaignGraph.NodeType.CAMP: "Camp",
	CampaignGraph.NodeType.TREASURE: "Treasure",
}

# Greybox colours and letters per node type until the map has art; Godot_FE drew an icon per room
# type, which type_icons takes once there are icons.
## Each node type's fill colour.
@export var type_colors: Dictionary[CampaignGraph.NodeType, Color] = {
	CampaignGraph.NodeType.STANDARD: Color(0.75, 0.75, 0.75),
	CampaignGraph.NodeType.KEY: Color(0.95, 0.6, 0.3),
	CampaignGraph.NodeType.BOSS: Color(0.9, 0.3, 0.3),
	CampaignGraph.NodeType.ARMORY: Color(0.45, 0.65, 0.95),
	CampaignGraph.NodeType.GUILDHALL: Color(0.6, 0.5, 0.9),
	CampaignGraph.NodeType.UNKNOWN: Color(0.85, 0.85, 0.5),
	CampaignGraph.NodeType.CAMP: Color(0.45, 0.8, 0.5),
	CampaignGraph.NodeType.TREASURE: Color(0.95, 0.8, 0.3),
}

## Each node type's letter, shown when it has no icon in [member type_icons].
@export var type_letters: Dictionary[CampaignGraph.NodeType, String] = {
	CampaignGraph.NodeType.STANDARD: "S",
	CampaignGraph.NodeType.KEY: "K",
	CampaignGraph.NodeType.BOSS: "B",
	CampaignGraph.NodeType.ARMORY: "A",
	CampaignGraph.NodeType.GUILDHALL: "G",
	CampaignGraph.NodeType.UNKNOWN: "?",
	CampaignGraph.NodeType.CAMP: "C",
	CampaignGraph.NodeType.TREASURE: "T",
}

## Each node type's icon, drawn instead of its letter. [b]A type left out:[/b] its letter shows.
@export var type_icons: Dictionary[CampaignGraph.NodeType, Texture2D] = {}

## The size of each node's square: its click target, so at least 32 by 32 (ui-style.md).[br]
## [b]Units:[/b] pixels at the base size.
@export var node_size: Vector2 = Vector2(32.0, 32.0)

## The least space between one floor's nodes and the next's: the style guide's 4-unit gap
## between rows. Sets the view's minimum height with [member node_size].[br]
## [b]Units:[/b] pixels at the base size. [b]0:[/b] neighbouring floors may touch.
@export_range(0.0, 64.0, 1.0) var floor_gap: float = 4.0

## The gap between the view's edges and the grid.[br]
## [b]Units:[/b] pixels at the base size.
@export var padding: Vector2 = Vector2(16.0, 6.0)

## The gap between a node and its co-op [MapVoteBadge], on the node's right.[br]
## [b]Units:[/b] pixels at the base size. [b]0:[/b] the badge touches the node.
@export_range(0.0, 16.0, 1.0) var badge_gap: float = 4.0

@export_group("Paths")

## How thick a path is drawn.[br]
## [b]Units:[/b] pixels at the base size.
@export_range(1.0, 8.0, 0.5) var edge_width: float = 2.0

## A path off the route and not leading on from the current node. Defaults to the
## [code]border[/code] token.
@export var edge_color: Color = UiTokens.color(UiTokens.BORDER)

## A path the route took. Defaults to the [code]block[/code] token (the player's side) at 0.9.
@export var route_edge_color: Color = UiTokens.with_alpha(UiTokens.BLOCK, 0.9)

## A path from the current node to a node it can enter next. Defaults to the [code]accent[/code]
## token at 0.8.
@export var next_edge_color: Color = UiTokens.with_alpha(UiTokens.ACCENT, 0.8)

@export_group("")

## The control down leads to from every reachable node, such as the co-op vote's Ready, applied
## at the next [method show_run]. [b]Null:[/b] down stays on the node.
var focus_below: Control = null

## Whether [method show_votes] drops in the pip of a teammate whose vote is new or changed since
## the votes shown before (motion.md, Co-op: teammate votes). The screen turns it on once its first
## votes show, so opening the map drops nothing. [b]Off:[/b] pips show at once.
var drops_new_votes: bool = false

var _run: CampaignRunState = null
var _buttons: Dictionary[int, MapNodeButton] = {}
var _badges: Dictionary[int, MapVoteBadge] = {}
var _reachable: PackedInt32Array = []
# The votes last shown, seat to node, and for which viewer: what a new vote is new against.
var _shown_votes: Dictionary[int, int] = {}
var _shown_viewer: int = -1
# While the floors' reveal plays, how far in it is; below 0 while none plays. Units: seconds.
var _reveal_time: float = -1.0
var _dash: RouteDash = null
var _frame: RouteDrawFrame = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_lay_out()


func _draw() -> void:
	if _run == null or _run.graph == null:
		return
	var graph: CampaignGraph = _run.graph
	for parent: int in graph.node_count():
		for child: int in graph.children_of(parent):
			var colour: Color = _edge_colour(parent, child)
			if _reveal_time >= 0.0:
				colour.a *= minf(_floor_alpha(parent), _floor_alpha(child))
			draw_line(node_center(parent), node_center(child), colour, edge_width, true)


## Shows [param run]'s map: every node, marked by the route taken and, when
## [param is_choosing], what it can enter next. Not choosing (the co-op draw shown): no node is
## reachable or takes focus. Clears the vote badges. Call again after the run changes.
func show_run(run: CampaignRunState, is_choosing: bool = true) -> void:
	_run = run
	for button: MapNodeButton in _buttons.values():
		remove_child(button)
		button.queue_free()
	_buttons.clear()
	_clear_badges()
	_reachable = PackedInt32Array()
	if run != null and is_choosing:
		_reachable = run.next_nodes()
	if run == null or run.graph == null:
		queue_redraw()
		return
	var graph: CampaignGraph = run.graph
	custom_minimum_size.y = (
			padding.y * 2.0 + graph.get_floor_count() * (node_size.y + floor_gap)
	)
	for node_id: int in graph.node_count():
		var button: MapNodeButton = NODE_SCENE.instantiate()
		var type: CampaignGraph.NodeType = graph.type_of(node_id)
		var fill: Color = type_colors.get(type, Color.GRAY)
		var letter: String = type_letters.get(type, "?")
		var node_icon: Texture2D = type_icons.get(type, null)
		var type_name: String = TYPE_NAMES.get(type, "?")
		var tooltip: String = "%s · floor %d" % [type_name, graph.floor_of(node_id)]
		add_child(button)
		button.setup(node_id, type, tooltip, fill, letter, node_icon)
		button.set_mark(_mark_of(node_id))
		button.pressed.connect(_on_node_pressed.bind(node_id))
		button.mouse_entered.connect(_on_node_inspected.bind(node_id))
		button.focus_entered.connect(_on_node_inspected.bind(node_id))
		_buttons[node_id] = button
	_link_focus()
	_lay_out()


## Shows [param votes] (seat to node, as [member CampaignRunState.route_votes] holds them): a
## [MapVoteBadge] beside each node voted for, [param viewer]'s own pip marked and the pips of
## [param locked] (the Ready seats) shown locked. Replaces the badges shown; empty votes clear them.
func show_votes(
		votes: Dictionary[int, int],
		viewer: int,
		locked: PackedInt32Array = PackedInt32Array(),
) -> void:
	_clear_badges()
	var dropping: PackedInt32Array = []
	if drops_new_votes and viewer == _shown_viewer:
		for seat: int in votes:
			if seat != viewer and _shown_votes.get(seat, CampaignGraph.NO_NODE) != votes[seat]:
				dropping.append(seat)
	_shown_votes = votes.duplicate()
	_shown_viewer = viewer
	var by_node: Dictionary[int, PackedInt32Array] = {}
	for seat: int in votes:
		var node_id: int = votes[seat]
		if not _buttons.has(node_id):
			continue
		var seats: PackedInt32Array = by_node.get(node_id, PackedInt32Array())
		seats.append(seat)
		by_node[node_id] = seats
	for node_id: int in by_node:
		var badge: MapVoteBadge = BADGE_SCENE.instantiate()
		add_child(badge)
		badge.show_seats(by_node[node_id], viewer, locked)
		_badges[node_id] = badge
		for seat: int in by_node[node_id]:
			if dropping.has(seat):
				Motion.track(self, badge.drop_in(seat))
	_lay_out()


## The vote badge beside node [param node_id]; null when nobody voted for it.
func get_vote_badge(node_id: int) -> MapVoteBadge:
	return _badges.get(node_id, null)


## The nodes the run can enter next, as shown: reachable and focusable, in column order.
func get_reachable() -> PackedInt32Array:
	return _reachable.duplicate()


## The button of node [param node_id]; null when the map has none.
func get_node_button(node_id: int) -> MapNodeButton:
	return _buttons.get(node_id, null)


## Gives focus to the first reachable node, the leftmost; returns whether one took it.
func focus_first_reachable() -> bool:
	if _reachable.is_empty():
		return false
	_buttons[_reachable[0]].grab_focus()
	return true


## Reveals the map floor by floor from the bottom (motion.md, Start run → map): each floor's
## stops, paths and badges fade in over Motion's Instant, 30 ms after the floor below; returns the
## tween, tracked on the view. Under reduced motion the whole map fades in once over 100 ms.
func reveal_floors() -> Tween:
	if _run == null or _run.graph == null:
		return null
	if Motion.reduced:
		modulate.a = 0.0
		return Motion.track(self, Motion.fade(self, 1.0, Motion.REDUCED_DURATION))
	var floors: int = maxi(_run.graph.get_floor_count(), 1)
	var total: float = (
			Motion.stagger_seconds(Motion.Stagger.MAP_FLOORS) * float(floors - 1)
			+ Motion.seconds(_FLOOR_FADE)
	)
	_set_reveal_time(0.0)
	var made: Tween = Motion.tween(self)
	made.tween_method(_set_reveal_time, 0.0, total, total)
	made.tween_callback(_end_reveal)
	return Motion.track(self, made)


## Whether the floors' reveal is playing.
func is_revealing() -> bool:
	return _reveal_time >= 0.0


## Plays a stop's choice (motion.md, Choose a stop): node [param to_id] presses, then a dash draws
## to it from node [param from_id] over Motion's Stage (none from [constant CampaignGraph.NO_NODE],
## the run's start); returns the tween that ends last, tracked on the view.
func play_choice(from_id: int, to_id: int) -> Tween:
	var button: MapNodeButton = get_node_button(to_id)
	if button == null:
		return null
	var pressed: Tween = Motion.track(self, button.play_press())
	if from_id == CampaignGraph.NO_NODE or not _buttons.has(from_id):
		return pressed
	if _dash == null:
		_dash = DASH_SCENE.instantiate()
		add_child(_dash)
	_dash.size = size
	_dash.line_width = edge_width
	var delay: float = 0.0 if Motion.reduced else Motion.seconds(Motion.Duration.INSTANT)
	return Motion.track(self, _dash.draw_to(node_center(from_id), node_center(to_id), delay))


## The dash [method play_choice] drew; null before one. For tests.
func get_route_dash() -> RouteDash:
	return _dash


## Pushes in on node [param node_id] (motion.md, the screen leaving after a choice): the view
## scales from its size to [constant PUSH_SCALE] about the stop, with the Exit ease, over half of
## Motion's Screen; returns the tween, bound to [param holder], which must keep processing while
## the leaving screen is frozen. Null under reduced motion, where the screen only fades.
func push_in(node_id: int, holder: Node) -> Tween:
	if Motion.reduced or not _buttons.has(node_id):
		return null
	_scale_about(node_id, 1.0)
	var made: Tween = Motion.tween(holder)
	Motion.apply_ease(made.tween_property(
			self, ^"offset_transform_scale", Vector2(PUSH_SCALE, PUSH_SCALE), _push_seconds()
	), Motion.Ease.EXIT)
	return made


## Pulls out to node [param node_id] (motion.md, Leave a screen → map): the view scales from
## [constant PUSH_SCALE] back to its size about the stop, with the Enter ease, over half of
## Motion's Screen; returns the tween, tracked on the view. Null under reduced motion.
func pull_out(node_id: int) -> Tween:
	if Motion.reduced or not _buttons.has(node_id):
		return null
	_scale_about(node_id, PUSH_SCALE)
	var made: Tween = Motion.tween(self)
	Motion.apply_ease(made.tween_property(
			self, ^"offset_transform_scale", Vector2.ONE, _push_seconds()
	), Motion.Ease.ENTER)
	return Motion.track(self, made)


## Plays the co-op route draw (motion.md): a frame steps through [param voted] in column order,
## slowing over [constant DRAW_STEP_SECONDS], lands on [param drawn] and the winner pulses. The
## steps come from [param draw_seed] ([method draw_steps]), so every seat shows the same; nothing
## is sent. Returns the tween, tracked on the view. Under reduced motion the frame fades in on the
## winner.
func play_draw(voted: PackedInt32Array, drawn: int, draw_seed: int) -> Tween:
	if not _buttons.has(drawn):
		return null
	if _frame == null:
		_frame = FRAME_SCENE.instantiate()
		add_child(_frame)
	var steps: PackedInt32Array = draw_steps(_in_column_order(voted), drawn, draw_seed)
	var made: Tween = Motion.tween(self)
	if Motion.reduced:
		_frame.frame(node_center(drawn), node_size)
		_frame.modulate.a = 0.0
		Motion.apply_ease(made.tween_property(
				_frame, ^"modulate:a", 1.0, Motion.seconds(Motion.REDUCED_DURATION)
		), Motion.Ease.ENTER)
		return Motion.track(self, made)
	_frame.modulate.a = 1.0
	_frame.frame(node_center(steps[0]), node_size)
	var lengths: PackedFloat32Array = _step_lengths(steps.size() - 1)
	for i: int in range(1, steps.size()):
		var target: Vector2 = _frame.rect_round(node_center(steps[i]), node_size).position
		Motion.apply_ease(made.tween_property(
				_frame, ^"position", target, lengths[i - 1]
		), Motion.Ease.MOVE)
	made.tween_callback(_pulse_winner.bind(drawn))
	return Motion.track(self, made)


## The route draw's frame, once [method play_draw] ran; null before. For tests.
func get_draw_frame() -> RouteDrawFrame:
	return _frame


## The centre of node [param node_id] in the view's own coordinates.
func node_center(node_id: int) -> Vector2:
	var graph: CampaignGraph = _run.graph
	var area: Vector2 = size - padding * 2.0
	var cell: Vector2 = Vector2(
			area.x / maxf(graph.get_column_count(), 1.0),
			area.y / maxf(graph.get_floor_count(), 1.0)
	)
	return Vector2(
			padding.x + (graph.column_of(node_id) + 0.5) * cell.x,
			padding.y + area.y - (graph.floor_of(node_id) - 0.5) * cell.y
	)


func _mark_of(node_id: int) -> MapNodeButton.Mark:
	if _reachable.has(node_id):
		return MapNodeButton.Mark.REACHABLE
	if node_id == _run.node:
		return MapNodeButton.Mark.CURRENT
	if _run.visited.has(node_id):
		return MapNodeButton.Mark.VISITED
	return MapNodeButton.Mark.OTHER


# Reachable nodes link left and right in column order, stopping at the ends; up and the ends point
# back at the node itself, and down too unless focus_below is set, so focus never leaves the
# choices but for it.
func _link_focus() -> void:
	var ordered: Array[MapNodeButton] = []
	for node_id: int in _reachable:
		ordered.append(_buttons[node_id])
	ordered.sort_custom(func(a: MapNodeButton, b: MapNodeButton) -> bool:
		return _run.graph.column_of(a.node_id) < _run.graph.column_of(b.node_id)
	)
	_reachable.clear()
	for i: int in ordered.size():
		var button: MapNodeButton = ordered[i]
		_reachable.append(button.node_id)
		var self_path: NodePath = button.get_path_to(button)
		button.focus_neighbor_left = button.get_path_to(ordered[maxi(i - 1, 0)])
		button.focus_neighbor_right = button.get_path_to(ordered[mini(i + 1, ordered.size() - 1)])
		button.focus_neighbor_top = self_path
		button.focus_neighbor_bottom = (
				button.get_path_to(focus_below) if is_instance_valid(focus_below) else self_path
		)
		button.focus_previous = button.focus_neighbor_left
		button.focus_next = button.focus_neighbor_right


func _lay_out() -> void:
	if _run == null or _run.graph == null:
		return
	for node_id: int in _buttons:
		var button: MapNodeButton = _buttons[node_id]
		button.size = node_size
		button.position = node_center(node_id) - node_size * 0.5
	for node_id: int in _badges:
		var badge: MapVoteBadge = _badges[node_id]
		var center: Vector2 = node_center(node_id)
		badge.position = Vector2(
				center.x + node_size.x * 0.5 + badge_gap, center.y - badge.size.y * 0.5
		)
	queue_redraw()


# Sets the reveal's time: each button's and badge's alpha from its floor's, the paths redrawn.
func _set_reveal_time(seconds: float) -> void:
	_reveal_time = seconds
	for node_id: int in _buttons:
		_buttons[node_id].modulate.a = _floor_alpha(node_id)
	for node_id: int in _badges:
		_badges[node_id].modulate.a = _floor_alpha(node_id)
	queue_redraw()


func _end_reveal() -> void:
	_reveal_time = -1.0
	for node_id: int in _buttons:
		_buttons[node_id].modulate.a = 1.0
	for node_id: int in _badges:
		_badges[node_id].modulate.a = 1.0
	queue_redraw()


# How far node_id's floor has faded in at the reveal's time: 1 while no reveal plays.
func _floor_alpha(node_id: int) -> float:
	if _reveal_time < 0.0 or _run == null:
		return 1.0
	var start: float = (
			Motion.stagger_seconds(Motion.Stagger.MAP_FLOORS)
			* float(_run.graph.floor_of(node_id) - 1)
	)
	return clampf((_reveal_time - start) / Motion.seconds(_FLOOR_FADE), 0.0, 1.0)


# Puts the view's offset transform at from_scale about node_id's centre.
func _scale_about(node_id: int, from_scale: float) -> void:
	offset_transform_enabled = true
	offset_transform_pivot = node_center(node_id)
	offset_transform_scale = Vector2(from_scale, from_scale)


func _push_seconds() -> float:
	return Motion.seconds(Motion.Duration.SCREEN) * _PUSH_SHARE


# The frame's count step lengths, each _DRAW_SLOWING times the one before, together
# DRAW_STEP_SECONDS.
func _step_lengths(count: int) -> PackedFloat32Array:
	var lengths: PackedFloat32Array = []
	var total: float = 0.0
	for i: int in count:
		var length: float = pow(_DRAW_SLOWING, float(i))
		lengths.append(length)
		total += length
	for i: int in count:
		lengths[i] = lengths[i] * DRAW_STEP_SECONDS / total
	return lengths


func _pulse_winner(node_id: int) -> void:
	var button: MapNodeButton = get_node_button(node_id)
	if button != null:
		Motion.track(self, Motion.pulse(button, _WINNER_PEAK, _WINNER_PULSE))


# node_ids shown on the map, each once, in column order.
func _in_column_order(node_ids: PackedInt32Array) -> PackedInt32Array:
	var ordered: Array[int] = []
	for node_id: int in node_ids:
		if _buttons.has(node_id) and not ordered.has(node_id):
			ordered.append(node_id)
	ordered.sort_custom(func(a: int, b: int) -> bool:
		return _run.graph.column_of(a) < _run.graph.column_of(b)
	)
	return PackedInt32Array(ordered)


func _clear_badges() -> void:
	for badge: MapVoteBadge in _badges.values():
		remove_child(badge)
		badge.queue_free()
	_badges.clear()


func _edge_colour(parent: int, child: int) -> Color:
	var parent_at: int = _run.visited.find(parent)
	var is_route: bool = (
			parent_at >= 0
			and parent_at + 1 < _run.visited.size()
			and _run.visited[parent_at + 1] == child
	)
	if is_route:
		return route_edge_color
	if parent == _run.node and _reachable.has(child):
		return next_edge_color
	return edge_color


func _on_node_pressed(node_id: int) -> void:
	node_chosen.emit(node_id)


func _on_node_inspected(node_id: int) -> void:
	node_inspected.emit(node_id)


## The stops the route draw's frame stands on in turn: from the first of [param voted] (in column
## order), round [param voted] a whole number of times drawn from [param draw_seed], to
## [param drawn]. Pure, so the same draw gives the same steps on every machine. A [param drawn]
## not among two or more [param voted] is stood on alone.
static func draw_steps(
		voted: PackedInt32Array, drawn: int, draw_seed: int
) -> PackedInt32Array:
	var at: int = voted.find(drawn)
	if voted.size() < 2 or at < 0:
		return PackedInt32Array([drawn])
	# Cosmetic and unsaved, never one of the run's streams: only the steps shown depend on it.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = draw_seed
	var laps: int = rng.randi_range(_DRAW_LAPS_MIN, _DRAW_LAPS_MAX)
	var steps: PackedInt32Array = []
	for i: int in laps * voted.size() + at + 1:
		steps.append(voted[i % voted.size()])
	return steps
