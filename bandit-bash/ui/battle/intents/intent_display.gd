# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     intent_display.gd
# Author:
# Created:  November 5, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name IntentDisplay
extends Node2D
## The enemies' intents on the board (game-vision.md, Enemy intentions; CIntents): an
## [IntentIcon] chip in each acting enemy's tile, a numbered [IntentLine] from each to its target
## in the expected enemy-phase order, and one enemy's description in the [IntentRuleTooltip].
##
## A child of the board ([BattleView]). [BattleController] calls [method show_intents] with an
## [IntentViewModel], [method set_hovered] as the cursor moves (it narrows the lines),
## [method toggle_info] on [code]intent_info[/code], and [method clear] when none apply (Clouded
## Sight among them). The description shows while the mouse is over a chip
## ([method point_at]), or for the toggled enemy while the cursor stays on it. Chips and numbers
## are drawn at the HUD's size inside the map area, placed again when the camera moves.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## Which lines show while an enemy is hovered or not.
enum LineMode {
	## Every enemy's line; hovering an enemy shows its line alone.
	ALL = 0,
	## Only the hovered enemy's line; none while no enemy is hovered.
	HOVERED = 1,
}

## The icon placed over each acting enemy: an [IntentIcon] scene.[br]
## [b]Unset:[/b] no icon shows and an error is reported once.
@export var icon_scene: PackedScene = null

## The line drawn from each enemy to its target: an [IntentLine] scene.[br]
## [b]Unset:[/b] no line shows and an error is reported once.
@export var line_scene: PackedScene = null

# ASSUMPTION: "for one when it is hovered" read as hovering narrowing the lines to that enemy's.
## Which lines show: all, narrowed to the hovered enemy's, or the hovered enemy's only.
@export var line_mode: LineMode = LineMode.ALL:
	set(value):
		line_mode = value
		if is_node_ready():
			_apply_hover()

var _model: IntentViewModel = null
var _icons: Array[IntentIcon] = []
var _lines: Array[IntentLine] = []
var _positions: Dictionary[String, Vector2] = {}
var _hovered_id: String = ""
var _pointed_id: String = ""
var _info_id: String = ""
var _has_reported: bool = false
# The canvas transform, bounds and item slots the chips were last placed for, and the mouse's last
# position on the canvas (a chip moving under a still mouse points at it).
var _placed_for: Transform2D = Transform2D()
var _placed_in: Rect2 = Rect2()
var _placed_with_slots: bool = false
var _mouse_at: Vector2 = Vector2.ZERO
var _has_mouse: bool = false

@onready var _line_layer: Node2D = %Lines
@onready var _icon_layer: Node2D = %Icons
@onready var _tooltip: IntentRuleTooltip = %RuleTooltip


func _ready() -> void:
	clear()


# Reads the mouse without taking it, so the board's clicks and hover go on underneath.
func _input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion == null:
		return
	_mouse_at = motion.position
	_has_mouse = true
	_point_at_mouse()


func _process(_delta: float) -> void:
	if _model == null or not is_inside_tree():
		return
	if (
			get_viewport().get_canvas_transform() != _placed_for
			or map_bounds(self) != _placed_in
			or _are_slots_shown() != _placed_with_slots
	):
		_place_all()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_has_mouse = false
		point_at("")


## Draws [param model], with [param to_position] giving a tile's centre in the board's space
## (called as to_position(tile: Vector2i) -> Vector2, such as [method BattleView.tile_to_position]).
## The hovered, pointed and toggled enemies are kept while they still have an intent.
func show_intents(model: IntentViewModel, to_position: Callable) -> void:
	_model = model
	_positions.clear()
	if icon_scene == null or line_scene == null:
		if not _has_reported:
			push_error("IntentDisplay: the icon and line scenes must be set")
			_has_reported = true
		_release_all()
		return
	var origin: Vector2 = to_position.call(Vector2i.ZERO)
	var tile_size: float = absf((to_position.call(Vector2i(1, 0)) as Vector2).x - origin.x)
	var lined: Array[IntentViewModel.Entry] = model.lines()
	_grow(_icons, icon_scene, _icon_layer, model.entries.size())
	_grow(_lines, line_scene, _line_layer, lined.size())
	for i: int in _icons.size():
		if i >= model.entries.size():
			_icons[i].release()
			continue
		var entry: IntentViewModel.Entry = model.entries[i]
		var at: Vector2 = to_position.call(entry.enemy_tile)
		_positions[entry.enemy_id] = at
		_icons[i].show_entry(entry, at, model.is_preview, tile_size)
	for i: int in _lines.size():
		if i >= lined.size():
			_lines[i].release()
			continue
		var entry: IntentViewModel.Entry = lined[i]
		var to: Vector2 = to_position.call(entry.target_tile)
		_lines[i].show_entry(entry, _positions[entry.enemy_id], to, model.is_preview)
	if not has_entry(_info_id):
		_info_id = ""
	_place_all()
	if _has_mouse:
		_point_at_mouse()
	_apply_hover()


## Narrows the lines, by [member line_mode], to [param enemy_id]'s, the enemy under the cursor;
## empty, or an enemy with no intent shown, hovers none. A toggled description closes when the
## cursor leaves its enemy.
func set_hovered(enemy_id: String) -> void:
	# ASSUMPTION: (P24 267) a toggled description closes when the cursor leaves its enemy.
	if enemy_id != _hovered_id and _info_id != enemy_id:
		_info_id = ""
	_hovered_id = enemy_id
	_apply_hover()


## Shows [param enemy_id]'s description while the mouse is over its chip; empty points at none.
func point_at(enemy_id: String) -> void:
	_pointed_id = enemy_id
	_apply_hover()


## Opens [param enemy_id]'s description, or closes it when it is open; false, changing nothing,
## when the enemy has no intent shown.
func toggle_info(enemy_id: String) -> bool:
	if not has_entry(enemy_id):
		return false
	_info_id = "" if _info_id == enemy_id else enemy_id
	_apply_hover()
	return true


## The enemy whose description [method toggle_info] opened; empty when none.
func get_info_enemy() -> String:
	return _info_id


## Whether [param enemy_id] has an intent shown.
func has_entry(enemy_id: String) -> bool:
	return _model != null and not enemy_id.is_empty() and _model.entry_of(enemy_id) != null


## Draws nothing.
func clear() -> void:
	_model = null
	_positions.clear()
	_info_id = ""
	if is_node_ready():
		_release_all()


## The model drawn; null after [method clear].
func get_model() -> IntentViewModel:
	return _model


## The icon of [param enemy_id]; null when none shows.
func icon_of(enemy_id: String) -> IntentIcon:
	for icon: IntentIcon in _icons:
		if icon.visible and icon.enemy_id == enemy_id:
			return icon
	return null


## The lines showing, in order, for tests.
func shown_lines() -> Array[IntentLine]:
	var shown: Array[IntentLine] = []
	for line: IntentLine in _lines:
		if line.visible:
			shown.append(line)
	return shown


## The enemies with an icon showing, in order, for tests.
func shown_icons() -> PackedStringArray:
	var shown: PackedStringArray = []
	for icon: IntentIcon in _icons:
		if icon.visible:
			shown.append(icon.enemy_id)
	return shown


## The description's text, one shown row per line ([method IntentRuleTooltip.get_text]); empty
## while it is hidden.
func get_rule_text() -> String:
	return _tooltip.get_text()


## The description, for tests and captures.
func get_tooltip() -> IntentRuleTooltip:
	return _tooltip


## The rect, on the canvas, of the map area [param node] draws in: its [BattleView] ancestor's
## [member BattleView.map_area] within the visible rect, or the visible rect without one.
static func map_bounds(node: Node) -> Rect2:
	var visible_rect: Rect2 = node.get_viewport().get_visible_rect()
	var view: Node = node.get_parent()
	while view != null and not (view is BattleView):
		view = view.get_parent()
	if view == null:
		return visible_rect
	var area: Control = (view as BattleView).map_area
	if not is_instance_valid(area) or not area.is_inside_tree():
		return visible_rect
	var drawn: Transform2D = area.get_global_transform_with_canvas()
	var rect: Rect2 = Rect2(drawn.origin, area.size * drawn.get_scale()).intersection(visible_rect)
	return rect if rect.has_area() else visible_rect


# The description shows for the enemy whose chip the mouse is over, else the toggled one; the
# hovered enemy narrows the lines.
func _apply_hover() -> void:
	if _model == null:
		_tooltip.hide_rule()
		return
	var described: IntentViewModel.Entry = _model.entry_of(_pointed_id)
	if described == null:
		described = _model.entry_of(_info_id)
	if described != null:
		var icon: IntentIcon = icon_of(described.enemy_id)
		var kind_icon: Texture2D = icon.get_icon() if icon != null else null
		_tooltip.show_entry(described, _positions[described.enemy_id], kind_icon)
	else:
		_tooltip.hide_rule()
	var hovered: IntentViewModel.Entry = _model.entry_of(_hovered_id)
	var lined: int = _model.lines().size()
	for i: int in mini(lined, _lines.size()):
		var line: IntentLine = _lines[i]
		if hovered != null:
			line.visible = line.enemy_id == hovered.enemy_id
		else:
			line.visible = line_mode == LineMode.ALL


# Draws every chip and number at the HUD's size for the camera as it is now.
func _place_all() -> void:
	if not is_inside_tree():
		return
	var canvas: Transform2D = get_viewport().get_canvas_transform()
	var bounds: Rect2 = map_bounds(self)
	_placed_for = canvas
	_placed_in = bounds
	_placed_with_slots = _are_slots_shown()
	for icon: IntentIcon in _icons:
		if icon.visible:
			icon.place(canvas, bounds, _placed_with_slots)
	for line: IntentLine in _lines:
		if not line.enemy_id.is_empty():
			line.place(canvas)


# Whether the board's tokens show their item slots ([method UnitInfoLayer.is_items_shown]); false
# off a [BattleView].
func _are_slots_shown() -> bool:
	var view: BattleView = get_parent() as BattleView
	if view == null or view.get_info_layer() == null:
		return false
	return view.get_info_layer().is_items_shown()


# Points at the chip under the mouse; none while the mouse is over a control that takes it (a HUD
# panel, a pop-up).
func _point_at_mouse() -> void:
	var pointed: String = ""
	if _model != null and not _is_mouse_over_gui():
		for icon: IntentIcon in _icons:
			if icon.get_canvas_rect().has_point(_mouse_at):
				pointed = icon.enemy_id
				break
	if pointed != _pointed_id:
		point_at(pointed)


# Whether the mouse is over a control that stops it, as UnitInfoLayer judges it.
func _is_mouse_over_gui() -> bool:
	var control: Control = get_viewport().gui_get_hovered_control()
	while control != null:
		if control.mouse_filter == Control.MOUSE_FILTER_STOP:
			return true
		if control.top_level:
			return false
		control = control.get_parent() as Control
	return false


func _release_all() -> void:
	for icon: IntentIcon in _icons:
		icon.release()
	for line: IntentLine in _lines:
		line.release()
	_tooltip.hide_rule()


# Adds instances of scene under layer until pool holds count.
func _grow(pool: Array, scene: PackedScene, layer: Node2D, count: int) -> void:
	while pool.size() < count:
		var added: Node2D = scene.instantiate()
		layer.add_child(added)
		pool.append(added)
