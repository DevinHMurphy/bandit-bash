# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_picker.gd
# Author:
# Created:  November 30, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name CommanderPicker
extends VBoxContainer
## The commander select, shared by the New Run screen and the lobby's overlay: the selected
## commander's [CommanderDetail] (the faction under its name), then the [CommanderCarousel] on the
## left and Back and the confirm button on the right. The error line ([method show_status]) is a
## [MenuAlert] right-aligned 24 units above the buttons, its line up to 520 wide, drawn over the
## detail so nothing moves when it shows. Each change of selection redraws the detail.
##
## The carousel keeps keyboard and pad focus ([method focus_carousel]); Back and confirm never
## take it and are reached by mouse, or by Esc / B and Enter / A on the carousel, which press them
## so each sounds as a press does. Reports the pick ([signal confirmed]) or leaving
## ([signal back_requested]); never starts a run or sends a pick. Holds no rules. In a lobby
## ([method show_choosers]) the cards mark who chose each commander and a [ChosenByChip], 10 under
## the faction line, names the others who chose the one shown; never a block.
##
## @tutorial(Commanders plan): docs/plans/2026-11-30-commanders.md

# ============================================================
# INPUT MAP SETUP (read by the CommanderCarousel while it has focus; see its block):
#   previous / next  -> ui_left / ui_right, carousel_prev / carousel_next, target_prev / target_next
#   "ui_accept"      -> Enter, Space; pad A  (presses the confirm button)
#   "ui_cancel"      -> Esc; pad B           (presses Back; also Back's shortcut when focus is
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

var _model: CommanderSelectModel = null
var _choosers: CommanderChoosers = null

@onready var _detail: CommanderDetail = %CommanderDetail
@onready var _carousel: CommanderCarousel = %CommanderCarousel
@onready var _back_button: Button = %BackButton
@onready var _confirm_button: Button = %ConfirmButton
# ASSUMPTION: (P24 600) MenuAlert as Main draws it ("!", 10 padding); NewRunError draws neither.
# ASSUMPTION: (P24 601) out of the layout, over the detail; in it, the screen would grow at 720.
@onready var _alert: MenuAlert = %Alert
@onready var _chosen_by: ChosenByChip = %ChosenByChip


func _ready() -> void:
	_confirm_button.text = confirm_text
	_carousel.selection_changed.connect(_on_commander_carousel_selection_changed)
	_carousel.accepted.connect(_on_commander_carousel_accepted)
	_carousel.cancelled.connect(_on_commander_carousel_cancelled)
	_confirm_button.pressed.connect(_on_confirm_button_pressed)
	_back_button.pressed.connect(_on_back_button_pressed)
	# 10 under the faction line, in the detail's chip spot: the detail stays the New Run screen's
	# as it is, and the picker, still its ancestor, keeps the chip as its own.
	_chosen_by.reparent(_detail.get_chip_spot(), false)


## Shows [param model]'s commanders with [param selected_type_id] selected; the faction's first
## when it lists no such commander.
func show_model(model: CommanderSelectModel, selected_type_id: String = "") -> void:
	_model = model
	_detail.faction_name = model.faction_name
	var selected: int = maxi(model.index_of(selected_type_id), 0)
	_carousel.show_commanders(model.type_ids(), model.names(), selected)
	_detail.show_entry(model.entry_at(selected))
	_confirm_button.disabled = model.entries.is_empty()
	_show_chosen_by()


## Marks who of [param choosers] chose each commander, on the cards and under the portrait; null
## clears the marks.
func show_choosers(choosers: CommanderChoosers) -> void:
	_choosers = choosers
	_carousel.show_choosers(choosers)
	_show_chosen_by()


## The chip under the portrait, for tests and captures.
func get_chosen_by_chip() -> ChosenByChip:
	return _chosen_by


## Shows [param text] on the error line above the buttons, in the menus' alert look; empty hides
## the line.
func show_status(text: String) -> void:
	_alert.text = text


## The error line's text; empty while it is hidden.
func get_status() -> String:
	return _alert.text


## The error line, for tests and captures.
func get_alert() -> MenuAlert:
	return _alert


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


## The faction shown under the commander's name; empty before [method show_model].
func get_faction_name() -> String:
	return _model.faction_name if _model != null else ""


# The chip for the commander shown, and its spot only while it shows, so an empty spot leaves the
# hero column's content where it is.
func _show_chosen_by() -> void:
	_chosen_by.show_choosers(_choosers, get_selected_type_id())
	_detail.get_chip_spot().visible = _chosen_by.visible


func _on_commander_carousel_selection_changed(index: int) -> void:
	if _model != null:
		_detail.show_entry(_model.entry_at(index))
	_show_chosen_by()


## Presses the confirm button as Enter or A on the carousel does, so it sounds and acts as a
## click; does nothing while the button is disabled. The screen's own shortcuts call it.
func press_confirm() -> void:
	if not _confirm_button.disabled:
		_confirm_button.pressed.emit()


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
