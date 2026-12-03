# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     key_recruit.gd
# Author:
# Created:  December 2, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name KeyRecruit
extends RefCounted
## One seat's recruit pick from a won Key combat: [constant COUNT] recruits, one of which joins
## for free, or none (game-vision.md, Run structure; unit-roster.md, Recruiting).
##
## [method roll] draws it from the seat's [code]REWARD[/code] stream after its item pick and Key
## heirloom ([method CampaignRunState.apply_battle]): per recruit a type not yet offered from
## [method RecruitOffer.pool] (never a basic), then its prefix, never negative
## ([method UnitPrefixDefinition.roll_recruit]); each made at the army's level then, ids minted.
## Saved in [member SeatRun.pending_offers] under [constant OFFER_KEY] beside the combat's report.
## [KeyRecruitCommand] takes one or skips; the run leaves the node only once it is resolved.
## Pure rules code.
##
## @tutorial(Starting armies plan): docs/plans/2026-12-02-starting-armies.md

## The key of the offer in [member SeatRun.pending_offers].
const OFFER_KEY: String = "key_recruit"

## Recruits offered per pick, each of a different type. [b]Units:[/b] recruits.
const COUNT: int = 3

## [member taken] while no recruit is taken: the pick is open, or was skipped.
const NOT_TAKEN: int = -1

## The source id the pick's facts name in [member CampaignFact.definition_id] (a recruit's
## arrival, a dismissal). Never parsed.
const SOURCE_ID: String = "key_recruit"

# capture()'s keys. Never change them: saved runs are read by these names.
const _KEY_RECRUITS: String = "recruits"
const _KEY_RESOLVED: String = "is_resolved"
const _KEY_TAKEN: String = "taken"

## The recruits offered, in the order drawn; never empty in a stored offer. Each is at the level
## the army stood at when it was drawn, on its default with no items.
var recruits: Array[RecruitOffer] = []

## Whether the seat took a recruit or skipped.
var is_resolved: bool = false

## The index in [member recruits] of the one taken; [constant NOT_TAKEN] while open or after a
## skip.
var taken: int = NOT_TAKEN


## Writes this offer to [param seat_run]'s pending offers, replacing any there.
func store(seat_run: SeatRun) -> void:
	seat_run.pending_offers[OFFER_KEY] = capture()


## The offer as plain JSON.
func capture() -> Dictionary:
	var written: Array = []
	for recruit: RecruitOffer in recruits:
		written.append(recruit.capture())
	return {_KEY_RECRUITS: written, _KEY_RESOLVED: is_resolved, _KEY_TAKEN: taken}


## A new pick for [param seat_run] from [param stream] (see the class doc), its ids from
## [param ids]: up to [constant COUNT] recruits, fewer when the pool runs out. Null, drawing
## nothing, when the pool is empty.
static func roll(
		stream: RngStream,
		seat_run: SeatRun,
		catalog: EffectCatalog.Index,
		ids: InstanceIdAllocator
) -> KeyRecruit:
	var types: PackedStringArray = RecruitOffer.pool(catalog)
	if types.is_empty() or stream == null or ids == null:
		return null
	var level: int = RecruitOffer.level_for(seat_run)
	var offer: KeyRecruit = KeyRecruit.new()
	for _recruit: int in COUNT:
		if types.is_empty():
			break
		var type_id: String = types[stream.pick_index(types.size())]
		types.remove_at(types.find(type_id))
		var prefix_id: String = UnitPrefixDefinition.roll_recruit(stream, catalog)
		var made: RecruitOffer = RecruitOffer.make(catalog, type_id, prefix_id, level, ids)
		if made != null:
			offer.recruits.append(made)
	return offer if not offer.recruits.is_empty() else null


## [param seat_run]'s pick in its pending offers; null when it has none or its data is unusable
## (reported).
static func pending(seat_run: SeatRun) -> KeyRecruit:
	if seat_run == null:
		return null
	var data: Variant = seat_run.pending_offers.get(OFFER_KEY, null)
	if data == null:
		return null
	var read: KeyRecruit = restore(data as Dictionary) if data is Dictionary else null
	if read == null:
		push_error("KeyRecruit: seat %d's pick is unusable - %s" % [seat_run.seat, data])
	return read


## Whether [param seat_run] has a pick it hasn't taken from or skipped.
static func is_open(seat_run: SeatRun) -> bool:
	var offer: KeyRecruit = pending(seat_run)
	return offer != null and not offer.is_resolved


## The pick [param data] describes, as [method capture] wrote it, numbers as whole floats too;
## null for no recruits, a recruit [method RecruitOffer.restore] refuses, a field of the wrong
## type, or a taken index outside the recruits (or set while open).
static func restore(data: Dictionary) -> KeyRecruit:
	var written: Variant = data.get(_KEY_RECRUITS)
	var resolved: Variant = data.get(_KEY_RESOLVED)
	var read_taken: Variant = CampaignRunState.whole_number(data.get(_KEY_TAKEN))
	if not written is Array or (written as Array).is_empty() or not resolved is bool:
		return null
	if read_taken == null:
		return null
	var offer: KeyRecruit = KeyRecruit.new()
	for value: Variant in written as Array:
		var recruit: RecruitOffer = (
				RecruitOffer.restore(value as Dictionary) if value is Dictionary else null
		)
		if recruit == null:
			return null
		offer.recruits.append(recruit)
	var index: int = read_taken as int
	var is_index: bool = index >= 0 and index < offer.recruits.size()
	if index != NOT_TAKEN and (not is_index or not (resolved as bool)):
		return null
	offer.is_resolved = resolved as bool
	offer.taken = index
	return offer
