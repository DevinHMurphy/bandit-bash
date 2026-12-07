# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     weapon_pick_entry.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name WeaponPickEntry
extends RefCounted
## One weapon a [WeaponPicker] lists: what picking it names, its icon, name and profile line,
## whether it is a unit's showing default, who holds it, and why it can't be picked. Built by the
## screen that asks; the picker only draws it. Plain data.

## What picking it names: an item's instance id, or a showing default's id
## ([method InstanceIdAllocator.default_weapon_id]).
var id: String = ""

## Its icon. [b]Null:[/b] the missing-art placeholder.
var icon: Texture2D = null

## Its name, such as "Infused Ash Spear" or "Simple Lance".
var title: String = ""

## Its profile line under the name, such as "Lance · Dmg 4 · Hit 85 · Crit 0 · Rng 1 · Wt 8".
## [b]Empty:[/b] none.
var detail: String = ""

## Whether it is a unit's showing default: its name greyed, with the [DefaultTag]. It can still be
## picked when [member reason] is empty.
var is_default: bool = false

## The unit type of the unit holding it, for the holder's sprite. [b]Empty:[/b] none, such as an
## item in the convoy.
var holder_type_id: String = ""

## Where it is, at the row's right: the holder's name, or "Convoy". [b]Empty:[/b] nothing shown.
var holder_text: String = ""

## Why it can't be picked, under its name. [b]Empty:[/b] it can.
var reason: String = ""

## What its tooltip says while the row holds key or pad focus or the pointer, under its name,
## such as what a default weapon is. [b]Empty:[/b] no tooltip.
var tip_text: String = ""

## The tooltip's footer, such as the slot it fills. [b]Empty:[/b] none.
var tip_footer: String = ""


func _init(
		entry_id: String = "", entry_title: String = "", entry_detail: String = "",
		refusal: String = ""
) -> void:
	id = entry_id
	title = entry_title
	detail = entry_detail
	reason = refusal


## Whether it can be picked.
func is_available() -> bool:
	return reason.is_empty()
