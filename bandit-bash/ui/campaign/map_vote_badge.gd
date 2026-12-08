# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     map_vote_badge.gd
# Author:
# Created:  November 23, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name MapVoteBadge
extends Control
## Who voted for one node of the co-op campaign map: a pip per voting seat, numbered as its
## player (seat + 1), in a grid of [member columns] beside the node. The viewer's own pip is
## filled with [member own_color]; a Ready seat's vote is locked, its pip outlined thicker in
## [member locked_color]; hovering names every voter and who is Ready, a Steam name that arrives
## late redrawing that tooltip. Sizes itself; placed by [CampaignMapView]. Reads no input. Drawn,
## not built from labels, so its pips fit a map row (about 36 base units tall at 1280×720) with no
## theme override. A new vote's pip drops in ([method drop_in]).

## Each pip's size.[br]
## [b]Units:[/b] base units. At least the number's text height at [member font_size].
@export var pip_size: Vector2 = Vector2(18.0, 18.0):
	set(value):
		pip_size = value
		if not is_node_ready():
			return
		_resize()

## The gap between pips.[br]
## [b]Units:[/b] base units. [b]0:[/b] pips touch.
@export_range(0.0, 8.0, 1.0) var pip_gap: float = 2.0:
	set(value):
		pip_gap = value
		if not is_node_ready():
			return
		_resize()

## Pips per row: 2 fits four seats in two rows beside a 32-unit node.[br]
## [b]1:[/b] one column.
@export_range(1, 4, 1) var columns: int = 2:
	set(value):
		columns = value
		if not is_node_ready():
			return
		_resize()

## The number's font size: the style guide's 14-unit floor.[br]
## [b]Units:[/b] base units.
@export_range(14, 24, 1) var font_size: int = 14

## The viewer's own pip. Defaults to the [code]accent[/code] token.
@export var own_color: Color = UiTokens.color(UiTokens.ACCENT)

## A teammate's pip. Defaults to the [code]panel_raised[/code] token.
@export var teammate_color: Color = UiTokens.color(UiTokens.PANEL_RAISED)

## Every pip's outline. Defaults to the [code]border[/code] token.
@export var outline_color: Color = UiTokens.color(UiTokens.BORDER)

## The outline of a Ready seat's pip, whose vote is locked. Defaults to the [code]text[/code]
## token.
@export var locked_color: Color = UiTokens.color(UiTokens.TEXT)

## How thick a Ready seat's outline is drawn.[br]
## [b]Units:[/b] base units. [b]1:[/b] as thin as any pip's.
@export_range(1.0, 4.0, 0.5) var locked_width: float = 2.0

## The number on a teammate's pip. Defaults to the [code]text[/code] token.
@export var text_color: Color = UiTokens.color(UiTokens.TEXT)

## The number on the viewer's own pip, on [member own_color]. Defaults to the [code]bg[/code]
## token.
@export var own_text_color: Color = UiTokens.color(UiTokens.BG)

## How far above its place a new vote's pip starts as it drops in (the Motion board: −24 → 0).
## [b]Units:[/b] base units, cut to Motion's longest move. Ignored under reduced motion.
@export_range(0.0, 24.0, 1.0) var drop_distance: float = 24.0

var _seats: PackedInt32Array = []
var _locked: PackedInt32Array = []
var _viewer: int = CampaignData.HOST_SEAT
# Each dropping pip's progress, by seat: 0 above its place and clear, 1 landed. A seat not here is
# landed.
var _drops: Dictionary[int, float] = {}


# Follows late Steam names while in the tree, so a badge taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_resize()


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


func _draw() -> void:
	var font: Font = get_theme_default_font()
	for i: int in _seats.size():
		var seat: int = _seats[i]
		var is_own: bool = seat == _viewer
		var drop: float = _drops.get(seat, 1.0)
		var lift: float = 0.0
		if not Motion.reduced:
			lift = (1.0 - drop) * minf(drop_distance, Motion.MAX_MOVE)
		var alpha: float = clampf(drop, 0.0, 1.0)
		var box: Rect2 = Rect2(_pip_origin(i) - Vector2(0.0, lift), pip_size)
		draw_rect(box, _faded(own_color if is_own else teammate_color, alpha), true)
		if _locked.has(seat):
			var inset: float = locked_width * 0.5
			draw_rect(box.grow(-inset), _faded(locked_color, alpha), false, locked_width)
		else:
			draw_rect(box, _faded(outline_color, alpha), false, 1.0)
		var number: String = str(seat + 1)
		var width: float = font.get_string_size(
				number, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size
		).x
		var baseline: float = (
				box.position.y + (pip_size.y + font.get_ascent(font_size)
				- font.get_descent(font_size)) * 0.5
		)
		draw_string(
				font, Vector2(box.position.x + (pip_size.x - width) * 0.5, baseline), number,
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size,
				_faded(own_text_color if is_own else text_color, alpha)
		)


## Shows [param seats] (ascending) as the voters, [param viewer] being the one who reads it; those
## of [param locked] are Ready, their votes locked.
func show_seats(
		seats: PackedInt32Array,
		viewer: int,
		locked: PackedInt32Array = PackedInt32Array(),
) -> void:
	_seats = seats.duplicate()
	_seats.sort()
	_locked = locked.duplicate()
	_viewer = viewer
	tooltip_text = _voters_tip()
	_resize()
	queue_redraw()


## The seats shown, ascending, for tests.
func get_seats() -> PackedInt32Array:
	return _seats.duplicate()


## Whether [param seat]'s pip shows its vote locked (the seat is Ready), for tests.
func is_locked(seat: int) -> bool:
	return _seats.has(seat) and _locked.has(seat)


## Drops [param seat]'s pip in (motion.md, Co-op: teammate votes): from
## [member drop_distance] above its place, clear, it lands with the Settle ease over Motion's
## Panel; returns the tween. Under reduced motion it fades in where it sits over 100 ms. Never
## takes focus. Null for a seat not shown.
func drop_in(seat: int) -> Tween:
	if not _seats.has(seat):
		return null
	_drops[seat] = 0.0
	queue_redraw()
	var made: Tween = Motion.tween(self)
	var length: float = Motion.seconds(
			Motion.REDUCED_DURATION if Motion.reduced else Motion.Duration.PANEL
	)
	var landed: MethodTweener = made.tween_method(_set_drop.bind(seat), 0.0, 1.0, length)
	Motion.apply_ease(landed, Motion.Ease.ENTER if Motion.reduced else Motion.Ease.SETTLE)
	made.tween_callback(_land.bind(seat))
	return made


## How far [param seat]'s pip has dropped in: 1 once landed, as every pip shows at rest. For
## tests.
func get_drop(seat: int) -> float:
	return _drops.get(seat, 1.0)


func _set_drop(progress: float, seat: int) -> void:
	_drops[seat] = progress
	queue_redraw()


func _land(seat: int) -> void:
	_drops.erase(seat)
	queue_redraw()


# colour with its alpha times alpha.
func _faded(colour: Color, alpha: float) -> Color:
	return Color(colour, colour.a * alpha)


# "Voted for it: " and each voter by name ([method CampaignLink.seat_name]), the viewer marked
# "(you)", each Ready seat ", Ready".
func _voters_tip() -> String:
	var names: PackedStringArray = []
	for seat: int in _seats:
		names.append(
				CampaignLink.seat_name(seat) + (" (you)" if seat == _viewer else "")
				+ (", Ready" if _locked.has(seat) else "")
		)
	return "Voted for it: %s" % [", ".join(names)]


# The top-left of pip index i.
func _pip_origin(index: int) -> Vector2:
	return Vector2(
			(index % columns) * (pip_size.x + pip_gap),
			floori(float(index) / float(columns)) * (pip_size.y + pip_gap)
	)


func _resize() -> void:
	var count: int = maxi(_seats.size(), 1)
	var used_columns: int = mini(count, columns)
	var rows: int = ceili(float(count) / float(columns))
	var grid: Vector2 = Vector2(
			used_columns * pip_size.x + (used_columns - 1) * pip_gap,
			rows * pip_size.y + (rows - 1) * pip_gap
	)
	custom_minimum_size = grid
	size = grid


# Steam reported a name late: the tooltip again, the pips as they are.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if not _seats.is_empty():
		tooltip_text = _voters_tip()
