# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     search_pick_command.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name SearchPickCommand
extends CampaignCommand
## The seat takes one offer of one of its [SearchPick]s and places it, or skips that pick
## ([constant SKIP]), at a combat's results.
##
## Valid only while the run is at [constant RunFlow.Stage.RESULTS] and that pick is still open,
## once per pick. A take works as [ItemPickCommand]'s: a new item with the offer's instance id,
## placed by [member placement] ([method ItemPlacement.apply]), which records its facts; a full
## convoy refuses a take to it, so the screen asks where it goes and nothing found is lost. A skip
## gives nothing. Either way that pick is resolved.
##
## @tutorial(Game vision: Interactables): docs/design/game-vision.md

## [member index] for skipping the pick.
const SKIP: int = -1

## Its name on the wire ([method CampaignCommand.get_wire_type]): the pick's index, the offer
## index and the placement travel; the catalog is the host's.
const WIRE_TYPE: String = "search_pick"

## The pick, its index in the seat's saved search picks ([method SearchPick.pending]).
var search_index: int = 0

## The offer taken, its index in the pick's offers; [constant SKIP] to take none.
var index: int = SKIP

## Where a taken item goes. [b]Null:[/b] to the convoy, which a full convoy rejects. Must be null
## for a skip.
var placement: ItemPlacement = null

## The content the offers and the seat's items come from. [b]Null:[/b] the loaded catalog.
var catalog: EffectCatalog.Index = null


func _init(
		sender: int = -1,
		pick_index: int = 0,
		offer_index: int = SKIP,
		item_placement: ItemPlacement = null
) -> void:
	seat = sender
	search_index = pick_index
	index = offer_index
	placement = item_placement


func get_label() -> String:
	if index == SKIP:
		return "skip search pick %d" % [search_index]
	return "take search pick %d offer %d (%s)" % [search_index, index, _placement().describe()]


func validate(run: CampaignRunState) -> String:
	if run.flow.stage != RunFlow.Stage.RESULTS:
		return "the run isn't at a combat's results"
	var seat_run: SeatRun = run.seat_run(seat)
	if seat_run == null:
		return "seat %d isn't in the run" % [seat]
	var picks: Array[SearchPick] = SearchPick.pending(seat_run)
	if search_index < 0 or search_index >= picks.size():
		return "seat %d has no search pick %d" % [seat, search_index]
	var pick: ItemPick = picks[search_index].pick
	if pick.is_resolved:
		return "seat %d already took or skipped that search pick" % [seat]
	if index == SKIP:
		return "" if placement == null else "a skip places nothing"
	if index < 0 or index >= pick.offers.size():
		return "the search pick has no offer %d" % [index]
	var offer: ItemPick.Offer = pick.offers[index]
	if seat_run.items.has(offer.instance_id):
		return "the seat already holds %s" % [offer.instance_id]
	var contents: EffectCatalog.Index = _contents()
	return _placement().validate(seat_run, contents.item(offer.definition_id), contents)


func resolve(run: CampaignRunState) -> void:
	var seat_run: SeatRun = run.seat_run(seat)
	var picks: Array[SearchPick] = SearchPick.pending(seat_run)
	var pick: ItemPick = picks[search_index].pick
	pick.is_resolved = true
	pick.taken = ItemPick.NOT_TAKEN if index == SKIP else index
	SearchPick.store_all(seat_run, picks)
	if index == SKIP:
		# A skip records no fact, as an item pick's doesn't: nothing is gained.
		return
	var offer: ItemPick.Offer = pick.offers[index]
	_placement().apply(
			run, seat, ItemInstance.new(offer.instance_id, offer.definition_id), _contents()
	)


func get_wire_type() -> String:
	return WIRE_TYPE


func _wire_fields() -> Array:
	return [search_index, index, _placement_to_wire(placement)]


func _read_wire_fields(values: Array) -> bool:
	if values.size() != 3 or not _is_placement_wire(values[2]):
		return false
	var pick_index: Variant = _wire_at_least(values[0], 0)
	var offer_index: Variant = _wire_at_least(values[1], SKIP)
	if pick_index == null or offer_index == null:
		return false
	search_index = pick_index
	index = offer_index
	placement = _placement_of_wire(values[2] as Array)
	return true


func _placement() -> ItemPlacement:
	return placement if placement != null else ItemPlacement.new()


func _contents() -> EffectCatalog.Index:
	return catalog if catalog != null else EffectCatalog.index()
