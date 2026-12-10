# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     coop_bar.gd
# Author:
# Created:  November 23, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name CoopBar
extends PanelContainer
## A co-op battle's strip at the right of the HUD's bottom row, beside the hint bar. Maps holds the
## ally_maps key chip, the viewed map's owner colour and "Maps · Yours" or "Maps · Player 2", and an
## orange "· Aid called" while a teammate calls; the seat's own [AidButton] sits beside it, drawn in
## the aid colours while its call is up. The mouse's way in: keys and pads open the [MapsPanel]
## with ally_maps (M, LT), and reach the call for aid there. Only asks: [CoopBattle] acts. Its
## buttons never take focus, so they never take ui_accept from the board.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## Maps was pressed.
signal maps_pressed()

## The call for aid was pressed: [param is_raised] the flag asked for.
signal aid_requested(is_raised: bool)

# ASSUMPTION: P24 520, the key chip on Maps with the owner's swatch kept beside the words.
## Maps' words: [code]%s[/code] whose map is viewed ("Yours", "Player 2", a Steam name); words
## that don't fit end in an ellipsis.
@export var maps_text: String = "Maps · %s"

## The orange mark after Maps' words while a teammate's call for aid is up.
@export var aid_mark_text: String = " · Aid called"

## The action whose key the chip on Maps shows.
@export var maps_action: StringName = &"ally_maps"

## How tall the chip draws a pad glyph, to sit in the 30-unit strip.[br]
## [b]Units:[/b] pixels at the base size.
@export_range(8, 24, 1) var glyph_height: int = 14

## Draws the chip as the hint bar draws a key, for the device family in use. [b]Unset:[/b] no chip
## shows.
var hints: ControlHintBar = null:
	set(value):
		hints = value
		_chip_family = -2

# The family the chip was last drawn for; -2 before the first draw (-1 is no hint bar).
var _chip_family: int = -2
# KeyBindings.revision() when the chip was last drawn; -1 before the first draw.
var _chip_bindings: int = -1

@onready var _maps_button: Button = %MapsButton
@onready var _content: HBoxContainer = %Content
@onready var _chip: PanelContainer = %KeyChip
@onready var _key: RichTextLabel = %Key
@onready var _swatch: SeatSwatch = %Swatch
@onready var _maps_label: Label = %MapsLabel
@onready var _aid_mark: Label = %AidMark
@onready var _aid_button: AidButton = %AidButton


func _ready() -> void:
	_aid_mark.text = aid_mark_text
	_aid_mark.visible = false
	_maps_button.pressed.connect(_on_maps_button_pressed)
	_maps_button.resized.connect(_on_maps_button_resized)
	_aid_button.aid_requested.connect(_on_aid_button_aid_requested)
	_draw_chip()


# The chip follows the device in use and the bindings; drawn again only when either changes.
func _process(_delta: float) -> void:
	var family: int = hints.get_family() if is_instance_valid(hints) else -1
	if family != _chip_family or KeyBindings.revision() != _chip_bindings:
		_chip_family = family
		_chip_bindings = KeyBindings.revision()
		_draw_chip()


## Shows [param viewed_title], whose map is viewed, beside the colour of [param viewed_seat], its
## owner (below 0: no colour); [param is_teammate_calling]: a teammate's call for aid is up; the
## seat's own call as [param is_aid_raised] while [param is_own_open], disabled while
## [param is_aid_waiting].
func show_bar(
		viewed_title: String,
		is_teammate_calling: bool,
		is_aid_raised: bool,
		is_own_open: bool,
		is_aid_waiting: bool,
		viewed_seat: int = -1
) -> void:
	_maps_label.text = maps_text % [viewed_title]
	_swatch.seat = viewed_seat
	_aid_mark.visible = is_teammate_calling
	_maps_button.tooltip_text = get_maps_text()
	_aid_button.show_flag(is_aid_raised, is_own_open, is_aid_waiting)
	_fit_label()


## Maps' words as shown, the aid mark after them while it shows: "Maps · Yours · Aid called".
func get_maps_text() -> String:
	return _maps_label.text + (_aid_mark.text if _aid_mark.visible else "")


## The seat whose colour Maps shows; -1 for none.
func get_maps_seat() -> int:
	return _swatch.seat


## Whether the orange "· Aid called" mark shows.
func is_aid_mark_shown() -> bool:
	return _aid_mark.visible


## The chip's key without markup or glyphs ("M", "LT"); empty while no chip shows.
func get_key_text() -> String:
	return _key.get_parsed_text() if _chip.visible else ""


## Maps, for tests.
func get_maps_button() -> Button:
	return _maps_button


## The call for aid, for tests.
func get_aid_button() -> AidButton:
	return _aid_button


func _draw_chip() -> void:
	var markup: String = ""
	if is_instance_valid(hints) and hints.is_bound(maps_action):
		markup = hints.key_markup(maps_action, glyph_height)
	_key.text = markup
	_chip.visible = not markup.is_empty()
	_fit_label()


# Maps' words take their own width, so the aid mark follows them, and no more than the button
# leaves once the chip, swatch and mark are placed: a longer name ends in an ellipsis.
func _fit_label() -> void:
	var font: Font = _maps_label.get_theme_font(&"font")
	var font_size: int = _maps_label.get_theme_font_size(&"font_size")
	var natural: float = font.get_string_size(
			_maps_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size
	).x
	var gap: float = float(_content.get_theme_constant(&"separation"))
	var room: float = _maps_button.size.x - _content.offset_left + _content.offset_right
	for other: Control in [_chip, _swatch, _aid_mark]:
		if other.visible:
			room -= other.get_combined_minimum_size().x + gap
	_maps_label.custom_minimum_size.x = clampf(natural, 0.0, maxf(room, 0.0))


func _on_maps_button_resized() -> void:
	_fit_label()


func _on_maps_button_pressed() -> void:
	maps_pressed.emit()


func _on_aid_button_aid_requested(is_raised: bool) -> void:
	aid_requested.emit(is_raised)
