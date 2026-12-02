# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     instance_id_allocator.gd
# Author:
# Created:  October 28, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name InstanceIdAllocator
extends RefCounted
## Mints every instance id of a run, such as [code]item:412[/code] or [code]unit:57[/code], from one
## counter shared by a preset per kind.
##
## Owned by the host's [CampaignSession]. Every session on the host mints from it on the main
## thread, so parallel maps can't collide. Ids are never parsed and never reused: what an instance
## is lives in its own data, and the kind prefix is only for people reading logs. Log and error text
## comes from [method describe], never from taking an id apart.[br]
## The counter is saved with the campaign and at every combat checkpoint (event bus plan EB7), so
## a resumed enemy phase mints the same ids: [method capture] and [method restore] carry the
## counter and the labels.
##
## @tutorial(Event bus plan): docs/plans/2026-10-23-event-bus-and-effects.md

## The value the first id of a run carries: ids count from 1.
const FIRST_VALUE: int = 1

# The next value to mint, shared by every kind.
var _next: int = FIRST_VALUE

# Display text per id: every minted id (empty text when it has none) and ids named later.
var _labels: Dictionary[String, String] = {}


## A new item id. [param label]: display text for [method describe], such as "Iron Axe".
func next_item_id(label: String = "") -> String:
	return _mint("item", label)


## A new id for a player's unit. [param label]: display text, such as its unit type.
func next_unit_id(label: String = "") -> String:
	return _mint("unit", label)


## A new id for an enemy unit. [param label]: display text, such as its class.
func next_enemy_id(label: String = "") -> String:
	return _mint("enemy", label)


## A new rune id, so two copies of one rune are told apart (event bus plan, fix F2).
## [param label]: display text, such as "Mend".
func next_rune_id(label: String = "") -> String:
	return _mint("rune", label)


## A new effect instance id, the [member CombatFact.source_effect_id] of what it causes.
## [param label]: display text, usually empty: [method CombatSession.describe] names an effect by
## its definition and owner.
func next_effect_id(label: String = "") -> String:
	return _mint("effect", label)


## The value the next id will carry. Never decreases while minting; only [method restore] sets it.
func get_next_value() -> int:
	return _next


## The counter and every label as plain JSON values: [code]{"next": N, "labels": {id: text}}[/code],
## the [code]instance_ids[/code] save section's data ([InstanceIdSaveSection]).
func capture() -> Dictionary:
	var labels: Dictionary = {}
	for id: String in _labels:
		labels[id] = _labels[id]
	return {"next": _next, "labels": labels}


## Replaces the counter and labels with [param data] from [method capture], also after a trip
## through JSON, so ids minted from here on continue the saved run. Returns
## [constant ERR_INVALID_DATA], changing nothing, when the counter is missing, below
## [constant FIRST_VALUE] or not whole, or a label isn't text.
func restore(data: Dictionary) -> Error:
	var next: Variant = data.get("next", null)
	var labels: Variant = data.get("labels", {})
	if not (next is int or next is float) or not labels is Dictionary:
		return ERR_INVALID_DATA
	var next_number: float = next
	if next_number != floorf(next_number) or next_number < FIRST_VALUE:
		return ERR_INVALID_DATA
	var restored: Dictionary[String, String] = {}
	var entries: Dictionary = labels
	for id: Variant in entries:
		if not id is String or not entries[id] is String:
			return ERR_INVALID_DATA
		restored[id as String] = entries[id] as String
	_next = roundi(next_number)
	_labels = restored
	return OK


## Names [param id] in [method describe]. Also how an id not minted here, such as a seat's subject
## id ([method seat_subject_id]), becomes known.
func set_label(id: String, label: String) -> void:
	if id.is_empty():
		return
	_labels[id] = label


## Whether [param id] was minted here or named with [method set_label].
func is_known(id: String) -> bool:
	return _labels.has(id)


## The display text of [param id]; empty when it has none or is unknown.
func label_of(id: String) -> String:
	return _labels.get(id, "")


## [param id] with its display text, such as [code]item:412 (Iron Axe)[/code]; the bare id when it
## has no text or is unknown.
func describe(id: String) -> String:
	var label: String = label_of(id)
	return id if label.is_empty() else "%s (%s)" % [id, label]


func _mint(kind: String, label: String) -> String:
	var id: String = "%s:%d" % [kind, _next]
	_next += 1
	_labels[id] = label
	return id


# A seat, not an instance, so it never comes from the counter.
## The id [param seat]'s army is queried by, [code]seat:N[/code]: the
## [member EffectOwner.owner_id] of its heirlooms and curses.
static func seat_subject_id(seat: int) -> String:
	return "seat:%d" % [seat]


# A map object's spot, not a minted instance: its id is the same on every co-op copy of the map
# and every load (combat map plan, Authoring and loading), so it never comes from the counter.
## The id of the map object on spot [param spot_index] ([member MapLayout.Marker.index]),
## [code]object:N[/code]. Named with [method set_label] when the object is placed.
static func object_id(spot_index: int) -> String:
	return "object:%d" % [spot_index]


# Not minted: a thrown keg is made in intent sandboxes too, which share this allocator, so a
# minted id would move the counter for a keg the real phase may never throw.
## The id of the [param reaction]th own reaction of the map object on spot [param spot_index],
## [code]effect:object:N:R[/code]: a powder keg thrown during the battle ([KegBarrage]).
static func object_effect_id(spot_index: int, reaction: int) -> String:
	return "effect:object:%d:%d" % [spot_index, reaction]


# Not minted, for the same reason as object_id().
## The id of reinforcement point [param point_index] ([member MapLayout.Marker.index]),
## [code]point:N[/code]. Named with [method set_label] when its waves are loaded.
static func point_id(point_index: int) -> String:
	return "point:%d" % [point_index]


# Not minted: a default is no item. A derived id is the same on every load, a resume's scratch
# load and every mirror, and after a send, so the relink matches it and anything can name it.
## The id of [param unit_id]'s default weapon, [code]default:<unit id>[/code]: the weapon its empty
## Weapon slot holds in battle ([method UnitInstance.default_weapon]). Named with
## [method set_label] when [Loadout] loads it. Find a default's unit by comparing this id for
## each candidate unit, never by taking it apart.
static func default_weapon_id(unit_id: String) -> String:
	return "default:%s" % [unit_id]
