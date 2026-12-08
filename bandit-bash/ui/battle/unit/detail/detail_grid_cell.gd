# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     detail_grid_cell.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name DetailGridCell
extends PanelContainer
## One cell of the [UnitDetailPanel]'s effective grid (CUnitDetail6, the HUD panel's grid): its
## short name over its value, in gold when the prefix changes it, blue when anything else does,
## "—" for DMG, HIT and CRIT while the unit can't strike. A focus stop for keys and pads and a
## click target: [signal pressed] asks the panel to explain it. Draws the theme's focus look
## ([code]Button[/code]'s [code]focus[/code] style) on its edge while focused, and a hover look
## under the mouse. Draws a [UnitDetailViewModel.GridCell]; holds no rules.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## Clicked, or accept pressed on it while focused: show its explanation.
signal pressed()

## The value of a cell that doesn't apply (a staff's or an empty hand's DMG, HIT and CRIT).
@export var dash_text: String = "—"

var _cell: UnitDetailViewModel.GridCell = null
var _is_hovered: bool = false

@onready var _label: Label = %Label
@onready var _value: Label = %Value


func _ready() -> void:
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit()


func _draw() -> void:
	if has_focus(true):
		draw_style_box(get_theme_stylebox(&"focus", &"Button"), Rect2(Vector2.ZERO, size))
	elif _is_hovered:
		draw_style_box(get_theme_stylebox(&"hover", &"Button"), Rect2(Vector2.ZERO, size))


## Draws [param cell].
func show_cell(cell: UnitDetailViewModel.GridCell) -> void:
	_cell = cell
	if cell == null:
		return
	_label.text = cell.label
	_value.text = "%d" % [cell.value] if cell.is_shown else dash_text
	match cell.bonus:
		UnitDetailViewModel.Bonus.PREFIX:
			_value.theme_type_variation = &"DetailValueGold"
		UnitDetailViewModel.Bonus.GEAR:
			_value.theme_type_variation = &"DetailValueAlly"
		_:
			_value.theme_type_variation = &"DetailValue"


## The cell shown; null before [method show_cell].
func get_cell() -> UnitDetailViewModel.GridCell:
	return _cell


## Its texts as shown, for tests: name, value.
func get_texts() -> PackedStringArray:
	return PackedStringArray([_label.text, _value.text])


func _on_mouse_entered() -> void:
	_is_hovered = true
	queue_redraw()


func _on_mouse_exited() -> void:
	_is_hovered = false
	queue_redraw()
