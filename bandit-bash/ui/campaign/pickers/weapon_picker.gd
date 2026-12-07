# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     weapon_picker.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name WeaponPicker
extends VBoxContainer
## "Pick a weapon", shared by every screen that asks for one (events, rewards, the Camp, the
## starting heirloom): one [WeaponPickRow] per [WeaponPickEntry] in a column, then Back. A
## showing default is greyed with its [DefaultTag] yet pickable, so a modifying option can make it
## a real item; a weapon that can't be picked is greyed with its reason and is no focus stop.
## Keyboard and pad move by [PickerFocus]; accept or a click on a row picks it
## ([signal weapon_picked]), on Back cancels ([signal cancelled]). It asks no question and reads
## no input action: the screen shows the question above it and maps its own Back key (ui_cancel)
## to [method cancel].
##
## @tutorial(UI redesign plan, open-questions 13): docs/plans/2026-12-03-ui-redesign.md

## The player picked the weapon [param weapon_id] (an item's instance id, or a showing default's).
signal weapon_picked(weapon_id: String)

## The player pressed Back, or the screen called [method cancel].
signal cancelled()

const ROW_SCENE: PackedScene = preload("res://ui/campaign/pickers/weapon_pick_row.tscn")

## Whether Back shows under the rows. [b]Off:[/b] the screen offers its own way back.
@export var shows_back: bool = true:
	set(value):
		shows_back = value
		if not is_node_ready():
			return
		_back_button.visible = shows_back

@onready var _rows: VBoxContainer = %Rows
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_back_button.visible = shows_back
	_back_button.pressed.connect(cancel)


## Lists [param entries] in order, linking focus; focuses the first pickable row (else Back) when
## the picker shows.
func show_weapons(entries: Array[WeaponPickEntry]) -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for entry: WeaponPickEntry in entries:
		var row: WeaponPickRow = ROW_SCENE.instantiate()
		_rows.add_child(row)
		row.show_entry(entry)
		row.pressed.connect(_on_row_pressed.bind(entry.id))
	var rows: Array[Control] = []
	rows.assign(get_rows())
	PickerFocus.link_grid(rows, 1, _back_button if shows_back else null)
	if is_visible_in_tree():
		focus_first()


## The rows shown, in order.
func get_rows() -> Array[WeaponPickRow]:
	var rows: Array[WeaponPickRow] = []
	for child: Node in _rows.get_children():
		if child is WeaponPickRow and not child.is_queued_for_deletion():
			rows.append(child as WeaponPickRow)
	return rows


## The row of [param weapon_id]; null when it isn't listed.
func row_for(weapon_id: String) -> WeaponPickRow:
	for row: WeaponPickRow in get_rows():
		if row.entry != null and row.entry.id == weapon_id:
			return row
	return null


## The Back button.
func get_back_button() -> Button:
	return _back_button


## Focuses the first pickable row, else Back; returns whether one took it.
func focus_first() -> bool:
	for row: WeaponPickRow in get_rows():
		if not row.disabled:
			row.grab_focus()
			return true
	if _back_button.is_visible_in_tree():
		_back_button.grab_focus()
		return true
	return false


## Backs out, as Back does.
func cancel() -> void:
	cancelled.emit()


func _on_row_pressed(weapon_id: String) -> void:
	weapon_picked.emit(weapon_id)
