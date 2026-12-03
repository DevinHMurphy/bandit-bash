# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     key_recruit_command.gd
# Author:
# Created:  December 2, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name KeyRecruitCommand
extends CampaignCommand
## Takes one recruit of a seat's pick from a won Key combat ([KeyRecruit]), free, or skips it
## ([member index] [constant SKIP]). A recruit joins on the Guildhall's terms
## ([method Guildhall.join_problem], [method Guildhall.join]): into room left, or, in a full army,
## replacing [member replaced_id] with its items settled by [member hand_over]; it records
## [constant CampaignFact.Kind.UNIT_RECRUITED] (and the dismissal's facts) by
## [constant KeyRecruit.SOURCE_ID]. A skip records nothing. Valid at the combat's results while
## the seat's pick is open, once per pick; each co-op seat has its own.
##
## @tutorial(Starting armies plan): docs/plans/2026-12-02-starting-armies.md

## [member index] for skipping the pick.
const SKIP: int = -1

## Its name on the wire ([method CampaignCommand.get_wire_type]): the index, the replaced unit and
## the hand-over as [code][item id, HandOver][/code] pairs in order travel.
const WIRE_TYPE: String = "key_recruit"

## The recruit taken, its index in [member KeyRecruit.recruits]; [constant SKIP] to take none.
var index: int = SKIP

## Instance id of the living unit the recruit replaces; empty while the army has room, and for a
## skip.
var replaced_id: String = ""

## Where each of the replaced unit's items goes, by instance id ([enum Guildhall.HandOver]): every
## one of them. Empty when no unit is replaced.
var hand_over: Dictionary[String, int] = {}

## Content the recruits and the seat's items come from; null: the loaded catalog.
var catalog: EffectCatalog.Index = null


func _init(sender: int = -1, recruit_index: int = SKIP, replaced: String = "") -> void:
	seat = sender
	index = recruit_index
	replaced_id = replaced


func get_label() -> String:
	if index == SKIP:
		return "skip key recruit"
	var replacing: String = "" if replaced_id.is_empty() else " replacing %s" % [replaced_id]
	return "take key recruit %d%s" % [index, replacing]


func validate(run: CampaignRunState) -> String:
	if run.flow.stage != RunFlow.Stage.RESULTS:
		return "the run isn't at a combat's results"
	var offer: KeyRecruit = KeyRecruit.pending(run.seat_run(seat))
	if offer == null:
		return "seat %d has no key combat recruit pick" % [seat]
	if offer.is_resolved:
		return "seat %d already took or skipped its recruit pick" % [seat]
	if index == SKIP:
		if not replaced_id.is_empty() or not hand_over.is_empty():
			return "a skip takes no recruit, so no unit is replaced"
		return ""
	if index < 0 or index >= offer.recruits.size():
		return "the pick holds no recruit %d" % [index]
	var joining: RecruitOffer = offer.recruits[index]
	var contents: EffectCatalog.Index = _contents()
	if contents.unit_type(joining.unit.unit_type_id) == null:
		return "the recruit's unit type isn't in the catalog"
	return Guildhall.join_problem(run, seat, joining, replaced_id, hand_over, contents)


func resolve(run: CampaignRunState) -> void:
	var seat_run: SeatRun = run.seat_run(seat)
	var offer: KeyRecruit = KeyRecruit.pending(seat_run)
	offer.is_resolved = true
	offer.taken = index if index != SKIP else KeyRecruit.NOT_TAKEN
	offer.store(seat_run)
	if index == SKIP:
		return
	Guildhall.join(
			run, seat, offer.recruits[index], replaced_id, hand_over, _contents(),
			KeyRecruit.SOURCE_ID
	)


func get_wire_type() -> String:
	return WIRE_TYPE


func _wire_fields() -> Array:
	var pairs: Array = []
	for item_id: String in hand_over:
		pairs.append([item_id, hand_over[item_id]])
	return [index, replaced_id, pairs]


func _read_wire_fields(values: Array) -> bool:
	if values.size() != 3 or not values[1] is String or not values[2] is Array:
		return false
	var recruit_index: Variant = _wire_at_least(values[0], SKIP)
	if recruit_index == null:
		return false
	var handed: Dictionary[String, int] = {}
	for pair: Variant in values[2] as Array:
		if not pair is Array or (pair as Array).size() != 2:
			return false
		var item_id: Variant = (pair as Array)[0]
		var where: Variant = _wire_enum((pair as Array)[1], Guildhall.HandOver.values())
		if not item_id is String or where == null or handed.has(item_id):
			return false
		handed[item_id as String] = where
	index = recruit_index
	replaced_id = values[1]
	hand_over = handed
	return true


func _contents() -> EffectCatalog.Index:
	return catalog if catalog != null else EffectCatalog.index()
