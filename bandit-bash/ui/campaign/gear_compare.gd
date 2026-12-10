# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     gear_compare.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name GearCompare
extends Control
## The [ArmyView]'s Compare, over its pages: one item's numbers, alone or against what a unit holds
## where it would go (an item there, or the default it would cover), a weapon on the shared
## [WeaponCompare] and anything else on [ItemComparison], as the Armory compares. Shows only: no
## choice is made here, so Close, Esc / B or the compare key again closes it, focus going back to
## where it was. The view decides what is compared ([method open]).
##
## @tutorial(UI redesign): docs/plans/2026-12-03-ui-redesign.md

# ============================================================
# INPUT MAP SETUP (named actions in project.godot; built-in ui_* actions through the GUI):
#   "compare_item" -> C; pad X [Square]   (read in _input while shown: closes it)
#   "ui_cancel"    -> Esc; pad B [Circle] (read in _input while shown: closes it, taken first so
#                     the army view doesn't also step back)
#   "ui_accept"    -> Enter, Space; pad A [Cross]   (presses Close, which holds focus)
#   Mouse: a click on Close; the backdrop takes clicks outside the panel.
# ============================================================

## Compare closed.
signal closed()

## The action that opens and closes Compare.
const COMPARE_ACTION: StringName = &"compare_item"

## The heading: [code]%s[/code] the item compared.
@export var title_format: String = "%s"

# ASSUMPTION: (P24 631) "On ‹unit›" names the unit compared on, under the heading.
## The line under the heading when compared on a unit: [code]%s[/code] its name.[br]
## [b]Empty:[/b] no line.
@export var unit_format: String = "On %s"

## How dark the backdrop over the army view is.[br]
## [b]0.0:[/b] no dimming; [b]1.0:[/b] the view hidden. 0.6 matches the [PlacementPanel]'s.
@export_range(0.0, 1.0, 0.05) var backdrop_alpha: float = 0.6

var _focus_before: Control = null

@onready var _backdrop: ColorRect = %Backdrop
@onready var _title_label: Label = %Title
@onready var _note_label: Label = %Note
@onready var _weapon_compare: WeaponCompare = %WeaponCompare
@onready var _comparison: ItemComparison = %ItemComparison
@onready var _close_button: Button = %CloseButton


func _ready() -> void:
	_backdrop.color = UiTokens.with_alpha(UiTokens.BG, backdrop_alpha)
	visible = false
	_close_button.pressed.connect(close)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event.is_echo():
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(COMPARE_ACTION):
		get_viewport().set_input_as_handled()
		close()


## Shows [param offered] (its definition; [param offered_item] its instance, null for a default)
## named [param offered_name], against [param held] or else the default [param covered] that a
## unit named [param unit_name] holds where it would go; with neither, its numbers alone. Empty
## [param unit_name]: compared on no unit. [param catalog] is the content read.
func open(
		offered_name: String,
		offered: ItemDefinition,
		offered_item: ItemInstance,
		held: ItemInstance,
		covered: WeaponDefinition,
		unit_name: String,
		catalog: EffectCatalog.Index
) -> void:
	if offered == null:
		return
	_focus_before = get_viewport().gui_get_focus_owner()
	_title_label.text = title_format % [offered_name]
	_note_label.text = "" if unit_name.is_empty() else unit_format % [unit_name]
	_note_label.visible = not _note_label.text.is_empty()
	var before: String = ArmoryModel.before_name(held, covered, catalog)
	_weapon_compare.visible = offered is WeaponDefinition
	_comparison.visible = not _weapon_compare.visible
	if offered is WeaponDefinition:
		var held_weapon: WeaponDefinition = covered
		if held != null:
			held_weapon = catalog.item(held.definition_id) as WeaponDefinition
		_weapon_compare.show_rows(
				WeaponCompareModel.NONE if before == ArmoryModel.NONE else before,
				offered_name,
				WeaponCompareModel.rows(
						held_weapon, held, offered as WeaponDefinition, offered_item
				)
		)
	else:
		_comparison.show_comparison(
				before, offered_name,
				ArmoryModel.comparison_rows(held, offered, catalog, covered)
		)
	visible = true
	_close_button.grab_focus()


## Hides it, gives focus back where it was, and says so ([signal closed]); nothing while hidden.
func close() -> void:
	if not visible:
		return
	visible = false
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	_focus_before = null
	closed.emit()


## The heading, for tests.
func get_title() -> String:
	return _title_label.text


## The line naming the unit compared on; empty while hidden.
func get_note() -> String:
	return _note_label.text if _note_label.visible else ""


## The weapon table, shown for a weapon.
func get_weapon_compare() -> WeaponCompare:
	return _weapon_compare


## The kind-and-effects table, shown for anything but a weapon.
func get_comparison() -> ItemComparison:
	return _comparison


## Close, for tests.
func get_close_button() -> Button:
	return _close_button
