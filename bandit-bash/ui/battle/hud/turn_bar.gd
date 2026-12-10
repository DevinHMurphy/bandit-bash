# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     turn_bar.gd
# Author:
# Created:  November 4, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name TurnBar
extends PanelContainer
## End Turn, at the foot of the battle HUD's right column: a gold button reading "End Turn" over
## one line, the units that can still act ([method show_units_left]) while any can, else the
## status ("Turn 3 · enemy phase", "Opening swap"), led by a "Darkness" chip during a darkness
## phase ([method show_darkness]). In the opening swap it is Start ([method set_is_start]). Its key
## chip names the hold that presses it, and while that hold runs ([member hold_source]) the button
## fills from the left as the hint bar's label does.
##
## It only reports the press; [BattleController] turns it into a [StartCommand] in the swap, else
## an [EndTurnCommand], asking first while units can still act, and says when it can be pressed
## ([method set_can_end_turn]).
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md
## @tutorial(Battle HUD): docs/design/ui-redesign/decisions.md

## The button was pressed: End Turn, or Start in the opening swap ([method set_is_start]).
signal end_turn_pressed()

## The count line while units can still act: [code]%d[/code] how many, then "unit" or "units".
## End Turn's question reads the same words ([method units_left_text]).
const UNITS_LEFT_FORMAT: String = "%d %s can still act"

## Reads the hold that ends the turn ([method HintSource.get_hold_action] and its progress), which
## the button's fill follows while it can be pressed: the battle's [BattleController].[br]
## [b]Unset:[/b] the button never fills.
@export var hold_source: HintSource = null

## The actions whose hold ends the turn here: Menu on a pad, the End Turn key held.
@export var hold_actions: Array[StringName] = [&"open_menu", &"end_turn"]

## Draws the key chip's binding as the hint bar draws it, for the device family in use: on a pad
## [member hold_word] and Menu's glyph, on keyboard and mouse End Turn's key.[br]
## [b]Unset:[/b] no key chip shows.
@export var hints: ControlHintBar = null

## The word before Menu's glyph on a pad's key chip.
@export var hold_word: String = "Hold"

## The button's title outside the opening swap.
@export var end_turn_word: String = "End Turn"

## The button's title in the opening swap ([method set_is_start]), where it starts turn 1.
@export var start_word: String = "Start"

## How tall the key chip draws a glyph, to sit in the chip beside its 12-unit word.[br]
## [b]Units:[/b] pixels at the base size.
@export_range(8, 32, 1) var glyph_height: int = 16

var _units_left: int = 0
var _status: String = ""
var _can_end_turn: bool = true
var _is_start: bool = false
# The family the key chip was last drawn for; -1 before the first draw.
var _chip_family: int = -1
# KeyBindings.revision() when the chip was last drawn; -1 before the first draw.
var _chip_bindings: int = -1

@onready var _end_turn_button: Button = %EndTurnButton
@onready var _hold_fill: ProgressBar = %HoldFill
@onready var _title: Label = %Title
@onready var _darkness_chip: Control = %DarknessChip
@onready var _status_label: Label = %Status
@onready var _hold_chip: Control = %HoldChip
@onready var _hold_key: RichTextLabel = %HoldKey


func _ready() -> void:
	_end_turn_button.pressed.connect(_on_end_turn_button_pressed)
	_status = _status_label.text
	_title.text = start_word if _is_start else end_turn_word
	_show_line()


# The fill follows the hold each frame, as the hint bar's label does; the chip its device and
# the bindings ([method KeyBindings.revision]).
func _process(_delta: float) -> void:
	_hold_fill.value = get_hold_fill()
	var family: int = -1
	if is_instance_valid(hints):
		family = hints.get_family()
	if family != _chip_family or KeyBindings.revision() != _chip_bindings:
		_chip_family = family
		_chip_bindings = KeyBindings.revision()
		_draw_hold_chip()


## Shows [param text] as the status line, under the count while units can still act.
func show_status(text: String) -> void:
	_status = text
	_show_line()


## The status line set, whether or not the count shows in its place.
func get_status() -> String:
	return _status


## Shows the darkness chip before the status while [param is_darkness] (a darkness phase plays).
func show_darkness(is_darkness: bool) -> void:
	_darkness_chip.visible = is_darkness
	_show_line()


## Whether the darkness chip shows.
func is_darkness_shown() -> bool:
	return _darkness_chip.visible


## Shows [param count], the units that can still act (End Turn's question's count), as the line
## while it is over 0 and End Turn can be pressed; 0 shows the status.
func show_units_left(count: int) -> void:
	_units_left = maxi(count, 0)
	_show_line()


## Whether End Turn can be pressed. It greys out, and neither fills nor shows its key, while not.
func set_can_end_turn(can_end_turn: bool) -> void:
	_can_end_turn = can_end_turn
	_end_turn_button.disabled = not can_end_turn
	_title.theme_type_variation = &"EndTurnTitle" if can_end_turn else &"EndTurnTitleDisabled"
	_status_label.theme_type_variation = (
			&"EndTurnLine" if can_end_turn else &"EndTurnLineDisabled"
	)
	_draw_hold_chip()
	_show_line()


## Makes the button Start while [param is_start] (the opening swap), else End Turn: its title
## changes, and its line shows the status, never the units left.
func set_is_start(is_start: bool) -> void:
	_is_start = is_start
	if not is_node_ready():
		return
	_title.text = start_word if is_start else end_turn_word
	_show_line()


## Whether the button is Start ([method set_is_start]).
func is_start() -> bool:
	return _is_start


## The button's title as shown: [member end_turn_word] or [member start_word].
func get_title() -> String:
	return _title.text


## The line under the title as shown.
func get_line() -> String:
	return _status_label.text


## How far the button is filled, 0.0 to 1.0: the hold of [member hold_actions] while End Turn can
## be pressed, else 0.0.
func get_hold_fill() -> float:
	if not _can_end_turn or not is_instance_valid(hold_source):
		return 0.0
	if not hold_actions.has(hold_source.get_hold_action()):
		return 0.0
	return clampf(hold_source.get_hold_progress(), 0.0, 1.0)


## The key chip's text without markup or glyphs; empty while it is hidden.
func get_hold_key_text() -> String:
	return _hold_key.get_parsed_text() if _hold_chip.visible else ""


## The End Turn button, for tests that press it.
func get_end_turn_button() -> Button:
	return _end_turn_button


# The count while units can act and End Turn can be pressed, else the status.
func _show_line() -> void:
	if not is_node_ready():
		return
	if _can_end_turn and _units_left > 0 and not _is_start:
		_status_label.text = units_left_text(_units_left)
	else:
		_status_label.text = _status


# The chip: on a pad "Hold" and Menu's glyph, on keyboard and mouse End Turn's key; hidden with
# no hint bar, no binding, or while End Turn can't be pressed.
func _draw_hold_chip() -> void:
	if not is_node_ready():
		return
	var markup: String = ""
	if is_instance_valid(hints) and _can_end_turn:
		var is_keyboard: bool = hints.get_family() == InputDeviceAdapter.Family.KEYBOARD_MOUSE
		var action: StringName = &"end_turn" if is_keyboard else &"open_menu"
		if hints.is_bound(action):
			markup = hints.key_markup(action, glyph_height)
			if not is_keyboard:
				markup = "%s %s" % [hold_word, markup]
	_hold_key.text = markup
	_hold_chip.visible = not markup.is_empty()


func _on_end_turn_button_pressed() -> void:
	end_turn_pressed.emit()


## The count line for [param count] units ("1 unit can still act", "2 units can still act").
static func units_left_text(count: int) -> String:
	return UNITS_LEFT_FORMAT % [count, "unit" if count == 1 else "units"]
