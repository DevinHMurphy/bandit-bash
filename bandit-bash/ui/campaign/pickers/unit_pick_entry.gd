# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_pick_entry.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name UnitPickEntry
extends RefCounted
## One unit a [UnitPicker] lists: what picking it names, its sprite's unit type, its name and
## detail lines, an optional preview of what picking it does, and why it can't be picked. Built by
## the screen that asks; the picker only draws it. Plain data.

## What picking it names: a unit's instance id.
var id: String = ""

## Its unit type's content id, for its sprite. [b]Empty:[/b] no sprite.
var unit_type_id: String = ""

## Its name, such as "Steady (+1) Archer".
var title: String = ""

## The line under its name, such as "Lv 1 · HP 25 / 25". [b]Empty:[/b] none.
var detail: String = ""

## What picking it would change, at the row's right while it holds focus or the pointer, such as
## "MGT 5 → 7 · Max HP 23 → 19". [b]Empty:[/b] none.
var preview: String = ""

## Why it can't be picked, under its name. [b]Empty:[/b] it can.
var reason: String = ""


func _init(
		entry_id: String = "",
		type_id: String = "",
		entry_title: String = "",
		entry_detail: String = "",
		refusal: String = ""
) -> void:
	id = entry_id
	unit_type_id = type_id
	title = entry_title
	detail = entry_detail
	reason = refusal


## Whether it can be picked.
func is_available() -> bool:
	return reason.is_empty()
