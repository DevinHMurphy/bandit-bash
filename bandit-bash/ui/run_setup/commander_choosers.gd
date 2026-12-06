# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_choosers.gd
# Author:
# Created:  December 4, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name CommanderChoosers
extends RefCounted
## Who in a lobby has chosen which commander, for the [CommanderPicker]'s marks: each chooser's
## seat by commander type, each seat's name, and this machine's seat. A sole chooser's mark is
## their name, or "You" for this machine's own; two or more read "N players", everyone counted.
## Never a block: a commander chosen by others can still be chosen. Holds no rules; the lobby fills
## it from [code]SteamNetwork.member_commander()[/code].

## The mark of this machine's own pick when it is the only chooser.
const OWN_MARK: String = "You"

## The mark of two or more choosers: [code]%d[/code] how many.
const MANY_FORMAT: String = "%d players"

## The chip under the portrait: [code]%s[/code] the other choosers' names.
const ALSO_FORMAT: String = "Also chosen by %s"

## This machine's seat; -1 when it has none.
var own_seat: int = -1

# The seats that chose each commander, by type id, lowest seat first.
var _seats_by_type: Dictionary[String, PackedInt32Array] = {}
# Each seat's shown name.
var _names: Dictionary[int, String] = {}


## Records that [param seat], shown as [param seat_name], has chosen [param type_id].
func add(type_id: String, seat: int, seat_name: String) -> void:
	_names[seat] = seat_name
	if type_id.is_empty():
		return
	var seats: PackedInt32Array = _seats_by_type.get(type_id, PackedInt32Array())
	if seats.has(seat):
		return
	seats.append(seat)
	seats.sort()
	_seats_by_type[type_id] = seats


## The seats that chose [param type_id], lowest first; empty when nobody has.
func seats_for(type_id: String) -> PackedInt32Array:
	var seats: PackedInt32Array = _seats_by_type.get(type_id, PackedInt32Array())
	return seats.duplicate()


## The seats other than this machine's that chose [param type_id], lowest first.
func others_for(type_id: String) -> PackedInt32Array:
	var others: PackedInt32Array = []
	for seat: int in seats_for(type_id):
		if seat != own_seat:
			others.append(seat)
	return others


## The name [param seat] shows by; "" for a seat not added.
func name_of(seat: int) -> String:
	return _names.get(seat, "")


## The card's mark for [param type_id]: "" with no chooser, [constant OWN_MARK] or the chooser's
## name for one, "N players" for two or more.
func mark_for(type_id: String) -> String:
	var choosers: PackedInt32Array = seats_for(type_id)
	if choosers.is_empty():
		return ""
	if choosers.size() > 1:
		return MANY_FORMAT % [choosers.size()]
	return OWN_MARK if choosers[0] == own_seat else name_of(choosers[0])


## The chip's line for [param type_id]: "Also chosen by Player 1", others only; "" with none.
func also_text(type_id: String) -> String:
	var shown: PackedStringArray = []
	for seat: int in others_for(type_id):
		shown.append(name_of(seat))
	if shown.is_empty():
		return ""
	# ASSUMPTION: two or more names join as "A and B", "A, B and C" (TX2 wording).
	var joined: String = shown[shown.size() - 1]
	if shown.size() > 1:
		joined = "%s and %s" % [", ".join(shown.slice(0, shown.size() - 1)), joined]
	return ALSO_FORMAT % [joined]
