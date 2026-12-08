# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     board_key.gd
# Author:
# Created:  November 23, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name BoardKey
extends VBoxContainer
## The battle board's key (RF-039; ui-style.md, Profile marks): under "Weapon profiles", a
## [BoardKeyRow] per [ProfileMark] shape, Power, Balance, Nimble and None, each naming its rule
## ([method ProfileMark.rule_text]), keywords marked; then the side rule, filled for the
## player side and hollow for the enemy. Opened from the [PauseMenu] when its
## [member PauseMenu.board_key_scene] is set (the battle screen's), in the menu column's place.[br]
## [b]Focus:[/b] Back takes it on opening. Up and down step through the rows with keywords and
## Back, top to bottom, and stop at either end; left and right stay put. A focused row shows its
## keywords beside it ([EffectText]). Accept on a row, or pressing Back, asks to go back
## ([signal back_pressed]). Esc and B are the menu's to read.
# ============================================================
# INPUT MAP SETUP (read in a focused row's gui_input; the GUI moves focus by the neighbours set):
#   "ui_accept"         -> Enter, Space; A [Cross]   (on a focused row: go back, as Back does.
#                          On Back the button takes it itself)
#   "ui_up" / "ui_down" -> arrow keys; d-pad, left stick   (not read here: the GUI steps focus
#                          through the rows with keywords and Back, stopping at either end)
#   Mouse: hovering a keyword shows its tooltip; the rows never take a click's focus.
# ============================================================

## Back was pressed, or accept on a row: the menu shows its buttons again.
signal back_pressed()

## The group every key joins, so [method is_open_in] finds one shown.
const GROUP: StringName = &"board_key"

const ROW_SCENE: PackedScene = preload("res://ui/battle/key/board_key_row.tscn")

# The shape rows' order: the three profiles with a rule, then None.
const _PROFILES: Array[WeaponProfile.Profile] = [
	WeaponProfile.Profile.POWER,
	WeaponProfile.Profile.BALANCE,
	WeaponProfile.Profile.NIMBLE,
	WeaponProfile.Profile.NONE,
]

# The row's layout; ui-style.md asks only that each row name the profile's rule.
## A profile's row: [code]%s[/code] its name, its rule's name, then the rule
## ([method ProfileMark.rule_text]), such as "Power · Smash: Block and armor count half…". The row
## shows the rule's name and the rule's keywords marked.
@export var rule_format: String = "%s · %s: %s"

## The None row's text: no profile rule.
@export var none_text: String = "None · no rule"

## The player side's row, drawn filled.
@export var filled_text: String = "Filled — your units"

## The enemy side's row, drawn hollow.
@export var hollow_text: String = "Hollow outline — enemies"

## The side of each row's mark.[br]
## [b]Units:[/b] pixels at the base size; the board draws its marks at 14.
@export_range(8.0, 40.0, 1.0) var mark_size: float = 14.0

@onready var _profiles_heading: Label = %ProfilesHeading
@onready var _rows: VBoxContainer = %Rows
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	add_to_group(GROUP)
	for profile: WeaponProfile.Profile in _PROFILES:
		_add_row(CombatFact.CombatSide.PLAYER, profile, _marked_row_text(profile))
	_add_row(CombatFact.CombatSide.PLAYER, WeaponProfile.Profile.BALANCE, filled_text)
	_add_row(CombatFact.CombatSide.ENEMY, WeaponProfile.Profile.BALANCE, hollow_text)
	_back_button.pressed.connect(back_pressed.emit)
	_link_focus()


## Gives Back focus.
func focus_first() -> void:
	_back_button.grab_focus()


## [param profile]'s row text, its words alone: its name and rule ([member rule_format]), or
## [member none_text] for None.
func row_text(profile: WeaponProfile.Profile) -> String:
	return EffectTerms.plain_text(_marked_row_text(profile))


## The controls up and down step focus through, top to bottom: each row with keywords, then Back.
func get_focus_stops() -> Array[Control]:
	var stops: Array[Control] = []
	for row: BoardKeyRow in get_rows():
		if row.focus_mode != Control.FOCUS_NONE:
			stops.append(row)
	stops.append(_back_button)
	return stops


## Its rows, top to bottom.
func get_rows() -> Array[BoardKeyRow]:
	var rows: Array[BoardKeyRow] = []
	for child: Node in _rows.get_children():
		if child is BoardKeyRow and not child.is_queued_for_deletion():
			rows.append(child)
	return rows


## Its rows' texts, top to bottom, for tests and captures.
func get_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	for row: BoardKeyRow in get_rows():
		lines.append(row.get_text())
	return lines


## The heading over the profile rows: the scene's "Weapon profiles".
func get_profiles_heading() -> String:
	return _profiles_heading.text


## The Back button.
func get_back_button() -> Button:
	return _back_button


func _add_row(
		side: CombatFact.CombatSide, profile: WeaponProfile.Profile, text: String
) -> void:
	var row: BoardKeyRow = ROW_SCENE.instantiate()
	row.mark_size = mark_size
	_rows.add_child(row)
	row.show_row(side, profile, text)
	row.gui_input.connect(_on_row_gui_input)


# profile's row text with its rule's name and the rule's keywords marked; none_text for None.
func _marked_row_text(profile: WeaponProfile.Profile) -> String:
	if profile == WeaponProfile.Profile.NONE:
		return none_text
	return rule_format % [
		WeaponProfile.name_of(profile), EffectTerms.mark(ProfileMark.rule_name(profile)),
		ProfileMark.marked_rule_text(profile),
	]


# Chains the focus stops top to bottom, each end leading to itself so focus never leaves the key
# for the menu's hidden parts; left and right stay put.
func _link_focus() -> void:
	var stops: Array[Control] = get_focus_stops()
	for index: int in stops.size():
		var stop: Control = stops[index]
		var above: NodePath = stop.get_path_to(stops[maxi(index - 1, 0)])
		var below: NodePath = stop.get_path_to(stops[mini(index + 1, stops.size() - 1)])
		stop.focus_neighbor_top = above
		stop.focus_previous = above
		stop.focus_neighbor_bottom = below
		stop.focus_next = below
		stop.focus_neighbor_left = NodePath(".")
		stop.focus_neighbor_right = NodePath(".")


# Accept on a row goes back, as the hint bar's accept says "Back" here and accept on
# a unit detail row closes it.
func _on_row_gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		back_pressed.emit()


## Whether a key in [param tree] is shown: the battle's hints show its Back while one is.
static func is_open_in(tree: SceneTree) -> bool:
	if tree == null:
		return false
	for node: Node in tree.get_nodes_in_group(GROUP):
		var key: Control = node as Control
		if key != null and key.is_visible_in_tree():
			return true
	return false
