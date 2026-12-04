# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_stat_line.gd
# Author:
# Created:  November 30, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name CommanderStatLine
extends HBoxContainer
## A unit type's stats in one row of [StatTile]s, each name over its value, sharing the row's width:
## HP / Stance / MGT / SPD / DEF / RES / MOV / CON on the commander select. Shows what it is given
## and holds no rules. Reads no input action.

const _TILE_SCENE: PackedScene = preload("res://ui/run_setup/stat_tile.tscn")


## Shows each of [param names] over its value in [param values], in order, one tile each; a name
## with no value shows 0.
func show_stats(names: PackedStringArray, values: PackedInt32Array) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for i: int in names.size():
		var tile: StatTile = _TILE_SCENE.instantiate()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(tile)
		tile.show_stat(names[i], str(values[i] if i < values.size() else 0))


## The value shown under [param stat_name], as text; empty when it isn't shown.
func get_value_text(stat_name: String) -> String:
	for child: Node in get_children():
		var tile: StatTile = child as StatTile
		if tile != null and tile.label_text == stat_name:
			return tile.value_text
	return ""


## The stat names shown, left to right.
func get_names() -> PackedStringArray:
	var shown: PackedStringArray = []
	for child: Node in get_children():
		var tile: StatTile = child as StatTile
		if tile != null:
			shown.append(tile.label_text)
	return shown
