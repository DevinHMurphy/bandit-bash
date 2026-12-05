# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     teammate_row.gd
# Author:
# Created:  November 21, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name TeammateRow
extends VBoxContainer
## One teammate in the [TeamPanel], a card edged in their seat's colour: a button naming them with
## their gold and army size, their commander and army as sprites ([UnitSpriteTable]) with their
## [HeirloomBar] beside them as the run saved it, and a note (none held, or what the screen adds,
## such as their vote or Camp choice). Reading only: it changes nothing in the run.
##
## Keys and pads read the heirlooms by pressing the button, which moves focus onto the bar's
## icons (each showing its tooltip); Back gives the focus back to the button. The mouse hovers
## the icons at any time, and a sprite names its unit. A Steam name that arrives late redraws the
## button's text only.

# ============================================================
# INPUT MAP SETUP (built-in ui_* actions):
#   "ui_accept"            -> Enter, Space; pad A [Cross]   (on the button, read through the GUI:
#                             focus onto the heirlooms)
#   "ui_left" / "ui_right" -> arrows; d-pad, left stick     (on the heirlooms, through the GUI:
#                             between icons, wrapping)
#   "ui_cancel"            -> Esc; pad B [Circle] (read in _input while the
#                             heirlooms have focus: back to the button, before the panel closes)
#   Mouse: a click on the button; hovering an icon shows its tooltip.
# ============================================================

## Focus moved onto the teammate's heirlooms.
signal heirlooms_opened()

## Focus left the teammate's heirlooms, back to the button.
signal heirlooms_closed()

const ICON_SCENE: PackedScene = preload("res://ui/campaign/item_user_icon.tscn")

## The button's least size; it fills the card's width, so names, gold and army line up across
## rows.[br]
## [b]Units:[/b] base units. [b](0, 0):[/b] as tall as its text.
@export var button_size: Vector2 = Vector2(0.0, 36.0):
	set(value):
		button_size = value
		if not is_node_ready():
			return
		_name_button.custom_minimum_size = button_size

## The unit sprites by unit type, as the board's tokens draw them.[br]
## [b]Unset:[/b] each unit shows its name's initial.
@export var sprites: UnitSpriteTable = null

## Each unit sprite's width and height.[br]
## [b]Units:[/b] base units. 40 is the team board's.
@export_range(16.0, 64.0, 4.0) var sprite_size: float = 40.0

## The seat shown; [constant CampaignData.HOST_SEAT] until [method show_seat].
var shown_seat: int = CampaignData.HOST_SEAT

# The run and catalog last shown, the button's text drawn again from them when Steam reports a
# name late; null before show_seat.
var _run: CampaignRunState = null
var _catalog: EffectCatalog.Index = null

@onready var _edge: ColorRect = %Edge
@onready var _name_button: Button = %NameButton
@onready var _sprites_box: HBoxContainer = %Sprites
@onready var _heirlooms: HeirloomBar = %HeirloomBar
@onready var _note_label: Label = %Note


# Follows late Steam names while in the tree, so a row taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	_name_button.custom_minimum_size = button_size
	_name_button.pressed.connect(_on_name_button_pressed)
	_heirlooms.navigation_ended.connect(_on_heirloom_bar_navigation_ended)


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


func _input(event: InputEvent) -> void:
	if not _heirlooms.is_navigable() or not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	_heirlooms.close_focus()


## Shows seat [param teammate] of [param run]: its colour, name, gold, army against its max (read
## through [param catalog]), units and heirlooms, and [param note] under them; with no note and no
## heirlooms, says it holds none.
func show_seat(
		run: CampaignRunState, teammate: int, catalog: EffectCatalog.Index, note: String = ""
) -> void:
	shown_seat = teammate
	_run = run
	_catalog = catalog
	_edge.color = UiTokens.seat_color(teammate)
	_name_button.text = _button_text()
	var seat_run: SeatRun = run.seat_run(teammate)
	_show_units(seat_run)
	if seat_run == null:
		var none: Array[HeirloomViewModel] = []
		_heirlooms.show_views(none)
		_note_label.text = "Not in this run."
		_note_label.visible = true
		return
	_heirlooms.show_views(HeirloomViewModel.for_run(seat_run))
	var lines: PackedStringArray = []
	if not _heirlooms.has_icons():
		lines.append("No heirlooms yet.")
	if not note.is_empty():
		lines.append(note)
	_note_label.text = " ".join(lines)
	_note_label.visible = not lines.is_empty()


## The button naming the teammate, for the panel's focus and for tests.
func get_name_button() -> Button:
	return _name_button


## The teammate's heirloom bar, for tests.
func get_heirloom_bar() -> HeirloomBar:
	return _heirlooms


## The note's text, for tests.
func get_note_text() -> String:
	return _note_label.text


## Whether keys and pads are on the heirlooms.
func is_reading_heirlooms() -> bool:
	return _heirlooms.is_navigable()


## The units shown as sprites, commander first, by their names, for tests.
func get_unit_names() -> PackedStringArray:
	var names: PackedStringArray = []
	for child: Node in _sprites_box.get_children():
		var icon: ItemUserIcon = child as ItemUserIcon
		if icon != null and not icon.is_queued_for_deletion():
			names.append(icon.tooltip_text)
	return names


# A sprite per unit of seat_run's army, the commander first, each naming its unit on hover; none
# for a seat not in the run.
func _show_units(seat_run: SeatRun) -> void:
	for child: Node in _sprites_box.get_children():
		_sprites_box.remove_child(child)
		child.queue_free()
	if seat_run == null:
		return
	for unit: UnitInstance in seat_run.army:
		var shown_name: String = CombatResultsModel.unit_name(
				null, seat_run, unit.instance_id, _catalog
		)
		var sprite: Texture2D = null if sprites == null else sprites.sprite_for(unit.unit_type_id)
		var icon: ItemUserIcon = ICON_SCENE.instantiate()
		icon.icon_size = sprite_size
		_sprites_box.add_child(icon)
		icon.show_unit(unit.instance_id, shown_name, sprite)
		icon.tooltip_text = shown_name


# The button's text: the teammate's name, then their gold and army against its max; the name
# alone for a seat not in the run.
func _button_text() -> String:
	var seat_run: SeatRun = _run.seat_run(shown_seat)
	if seat_run == null:
		return CampaignLink.seat_name(shown_seat)
	return "%s · Gold %d · Army %d / %d" % [
		CampaignLink.seat_name(shown_seat), seat_run.gold, seat_run.army.size(),
		RunOperations.max_army_size(seat_run, _catalog),
	]


func _on_name_button_pressed() -> void:
	if _heirlooms.open_focus():
		heirlooms_opened.emit()


func _on_heirloom_bar_navigation_ended() -> void:
	heirlooms_closed.emit()


# Steam reported a name late: the button's text again, from the run last shown.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if _run != null:
		_name_button.text = _button_text()
