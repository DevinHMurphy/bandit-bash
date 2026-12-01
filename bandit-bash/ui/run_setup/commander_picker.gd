# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_picker.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

class_name CommanderPicker
extends VBoxContainer
## The commander select, shared by the New Run screen and the lobby's overlay: the faction header,
## the selected commander's [CommanderDetail], the [CommanderCarousel], and Back and the confirm
## button. Each change of selection redraws the detail.
##
## The carousel keeps keyboard and pad focus ([method focus_carousel]); Back and confirm never
## take it and are reached by mouse, or by Esc / B and Enter / A on the carousel, which press them
## so each sounds as a press does. It reports the pick ([signal confirmed]) or leaving
## ([signal back_requested]) and never starts a run or sends a pick itself. Holds no rules.
##
## @tutorial(Commanders plan): docs/plans/2026-11-30-commanders.md

# ============================================================
# INPUT MAP SETUP (read by the CommanderCarousel while it has focus; see its block):
#   previous / next  -> ui_left / ui_right, carousel_prev / carousel_next, target_prev / target_next
#   "ui_accept"      -> Enter, Space; pad A  (presses the confirm button)
#   "ui_cancel"      -> Esc; pad B, Menu     (presses Back; also Back's shortcut when focus is
#                       elsewhere)
#   Mouse: the arrows and side cards, Back and the confirm button.
# ============================================================

## The player confirmed [param type_id], the selected commander's unit type id.
signal confirmed(type_id: String)

## The player asked to leave without picking.
signal back_requested()

## The confirm button's text: "Start run" on the New Run screen, "Choose" in the lobby.
@export var confirm_text: String = "Start run":
	set(value):
		confirm_text = value
		if is_node_ready():
			_confirm_button.text = confirm_text

## The faction header's caption, before the faction's name.
@export var faction_caption: String = "Faction"

var _model: CommanderSelectModel = null

@onready var _faction_caption: Label = %FactionCaption
@onready var _faction_name: Label = %FactionName
@onready var _detail: CommanderDetail = %CommanderDetail
@onready var _carousel: CommanderCarousel = %CommanderCarousel
@onready var _back_button: Button = %BackButton
@onready var _confirm_button: Button = %ConfirmButton


func _ready() -> void:
	_confirm_button.text = confirm_text
	_faction_caption.text = faction_caption
	_carousel.selection_changed.connect(_on_commander_carousel_selection_changed)
	_carousel.accepted.connect(_on_commander_carousel_accepted)
	_carousel.cancelled.connect(_on_commander_carousel_cancelled)
	_confirm_button.pressed.connect(_on_confirm_button_pressed)
	_back_button.pressed.connect(_on_back_button_pressed)


## Shows [param model]'s commanders with [param selected_type_id] selected; the faction's first
## when it lists no such commander.
func show_model(model: CommanderSelectModel, selected_type_id: String = "") -> void:
	_model = model
	_faction_name.text = model.faction_name
	var selected: int = maxi(model.index_of(selected_type_id), 0)
	_carousel.show_commanders(model.type_ids(), model.names(), selected)
	_detail.show_entry(model.entry_at(selected))
	_confirm_button.disabled = model.entries.is_empty()


## Gives the carousel keyboard and pad focus.
func focus_carousel() -> void:
	if is_visible_in_tree():
		_carousel.grab_focus()


## The selected commander's unit type id; empty with none.
func get_selected_type_id() -> String:
	return _carousel.get_selected_type_id()


func get_carousel() -> CommanderCarousel:
	return _carousel


func get_detail() -> CommanderDetail:
	return _detail


func get_confirm_button() -> Button:
	return _confirm_button


func get_back_button() -> Button:
	return _back_button


func get_faction_name() -> String:
	return _faction_name.text


func _on_commander_carousel_selection_changed(index: int) -> void:
	if _model != null:
		_detail.show_entry(_model.entry_at(index))


# Enter or A on the carousel presses confirm, so it sounds and acts as a click does.
func _on_commander_carousel_accepted() -> void:
	_confirm_button.pressed.emit()


# Esc or B on the carousel presses Back, so it sounds as Back.
func _on_commander_carousel_cancelled() -> void:
	_back_button.pressed.emit()


func _on_confirm_button_pressed() -> void:
	var type_id: String = get_selected_type_id()
	if not type_id.is_empty():
		confirmed.emit(type_id)


func _on_back_button_pressed() -> void:
	back_requested.emit()
