# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     board_key.gd
# Author:
# Created:  November 23, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name BoardKey
extends VBoxContainer
## The battle board's key (RF-039; ui-style.md, Profile marks): a [BoardKeyRow] per
## [ProfileMark] shape, Power, Balance, Nimble and None, each naming its profile and the rule it
## gives ([method ProfileMark.rule_text]); then the side rule, filled for the player side and
## hollow for the enemy. Opened from the [PauseMenu] when its
## [member PauseMenu.board_key_scene] is set (the battle screen's), in the menu column's place.[br]
## [b]Focus:[/b] the rows take none; Back holds it, up and down kept on it, and pressing it asks
## to go back ([signal back_pressed]). Esc and B are the menu's to read.

## Back was pressed: the menu shows its buttons again.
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

# ASSUMPTION: the row's layout; ui-style.md asks only that each row name the profile's rule.
## A profile's row: [code]%s[/code] its name, its rule's name, then the rule
## ([method ProfileMark.rule_text]), such as "Power · Smash: Block and armor count half…".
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

@onready var _rows: VBoxContainer = %Rows
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	add_to_group(GROUP)
	for profile: WeaponProfile.Profile in _PROFILES:
		_add_row(CombatFact.CombatSide.PLAYER, profile, row_text(profile))
	_add_row(CombatFact.CombatSide.PLAYER, WeaponProfile.Profile.BALANCE, filled_text)
	_add_row(CombatFact.CombatSide.ENEMY, WeaponProfile.Profile.BALANCE, hollow_text)
	_back_button.pressed.connect(back_pressed.emit)
	for neighbour: StringName in [
		&"focus_neighbor_top", &"focus_neighbor_bottom", &"focus_neighbor_left",
		&"focus_neighbor_right", &"focus_next", &"focus_previous",
	]:
		_back_button.set(neighbour, NodePath("."))


## Gives Back focus.
func focus_first() -> void:
	_back_button.grab_focus()


## [param profile]'s row text: its name and rule ([member rule_format]), or [member none_text]
## for None.
func row_text(profile: WeaponProfile.Profile) -> String:
	if profile == WeaponProfile.Profile.NONE:
		return none_text
	return rule_format % [
		WeaponProfile.name_of(profile), ProfileMark.rule_name(profile),
		ProfileMark.rule_text(profile),
	]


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


## Whether a key in [param tree] is shown: the battle's hints show its Back while one is.
static func is_open_in(tree: SceneTree) -> bool:
	if tree == null:
		return false
	for node: Node in tree.get_nodes_in_group(GROUP):
		var key: Control = node as Control
		if key != null and key.is_visible_in_tree():
			return true
	return false
