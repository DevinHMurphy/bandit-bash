# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     search_pick.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name SearchPick
extends RefCounted
## A pick a searched house or weapon rack adds at a won combat's results: take one of its offers,
## or skip (game-vision.md, Interactables; map-objects.md, Searchable).
##
## [method roll] makes one per item the seat's map gave up: the item found first, then up to
## [member CombatRewardRules.offer_count] in all, each other drawn from the seat's
## [code]REWARD[/code] stream as the reward pick draws ([ItemPick]), but from the source's own pool
## and at the combat's plain rarity table: the seat's rare offset is neither read nor moved. Saved
## as a list under [constant OFFER_KEY], in the order searched; [SearchPickCommand] takes or skips
## one; the run leaves the node only once all are settled. Pure rules code.
##
## @tutorial(Game vision: Interactables): docs/design/game-vision.md

## Where a pick's item was found. Saved by name ([constant SOURCE_IDS]), so values may be
## renumbered, never renamed without a migration.
enum Source {
	## A house holding a consumable: a pick of consumables.
	HOUSE,
	## A weapon rack: a pick of weapons.
	WEAPON_RACK,
}

## The key of the seat's search picks in [member SeatRun.pending_offers]: a list, in the order
## searched.
const OFFER_KEY: String = "search_picks"

## The saved name of each [enum Source]. Never change one: saved runs are read by these names.
const SOURCE_IDS: Dictionary[Source, String] = {
	Source.HOUSE: "house",
	Source.WEAPON_RACK: "weapon_rack",
}

## The map loot kinds ([method MapObjects.roll]'s [code]"kind"[/code]) that become a pick, and
## their source. Every other kind reaches the run as it is found.
const LOOT_SOURCES: Dictionary[String, Source] = {
	"consumable": Source.HOUSE,
	"weapon": Source.WEAPON_RACK,
}

## The [enum ItemPick.Slot] each source's offers share.
const SLOTS: Dictionary[Source, ItemPick.Slot] = {
	Source.HOUSE: ItemPick.Slot.POUCH,
	Source.WEAPON_RACK: ItemPick.Slot.WEAPON,
}

# capture()'s key beside the pick's own. Never change it: saved runs are read by this name.
const _KEY_SOURCE: String = "source"

## Where the item was found.
var source: Source = Source.HOUSE

## The offers, and whether and which one was taken. Its offers are never empty.
var pick: ItemPick = null


## This pick as plain JSON: [method ItemPick.capture]'s keys and [code]"source"[/code].
func capture() -> Dictionary:
	var data: Dictionary = pick.capture()
	data[_KEY_SOURCE] = SOURCE_IDS[source]
	return data


## A pick for the item [param found_id] that [param from_source] gave, after a won combat of
## [param combat_type] (see the class doc). Offers mint their ids from [param ids]. Null, drawing
## nothing, when [param catalog] lacks the item or an argument is missing.
static func roll(
		stream: RngStream,
		found_id: String,
		from_source: Source,
		combat_type: CombatMapDefinition.CombatType,
		seat_run: SeatRun,
		rules: CombatRewardRules,
		catalog: EffectCatalog.Index,
		ids: InstanceIdAllocator
) -> SearchPick:
	if stream == null or rules == null or catalog == null or ids == null:
		return null
	var found: ItemDefinition = catalog.item(found_id)
	if found == null:
		return null
	var made: SearchPick = SearchPick.new()
	made.source = from_source
	made.pick = ItemPick.new()
	made.pick.slot = SLOTS[from_source]
	made.pick.offers.append(ItemPick.Offer.new(found.id, ids.next_item_id(found.display_name)))
	var candidates: Array[ItemDefinition] = candidates_for(from_source, catalog)
	var usable: PackedStringArray = ItemPick.usable_weapon_types(seat_run, catalog)
	var weights: PackedInt32Array = ItemPick.rarity_weights(rules.rarity_table(combat_type), 0)
	var offered: Dictionary[String, bool] = {found.id: true}
	for _offer: int in maxi(rules.offer_count - 1, 0):
		var rarity_index: int = stream.pick_weighted(weights)
		var needs_usable: bool = (
				from_source == Source.WEAPON_RACK
				and stream.roll_percent(rules.usable_weapon_chance)
		)
		var drawn: ItemDefinition = ItemPools.draw(
				stream,
				candidates,
				maxi(rarity_index, 0),
				offered,
				usable if needs_usable else PackedStringArray()
		)
		if drawn == null:
			break
		offered[drawn.id] = true
		made.pick.offers.append(ItemPick.Offer.new(drawn.id, ids.next_item_id(drawn.display_name)))
	return made


## The items [param from_source] offers beside what it held: a rack any weapon, staves and tomes
## included; a house the consumables it may hold ([constant MapObjects.HOUSE_USE_KINDS]).
static func candidates_for(
		from_source: Source, catalog: EffectCatalog.Index
) -> Array[ItemDefinition]:
	if from_source == Source.WEAPON_RACK:
		return ItemPick.items_for(ItemPick.Slot.WEAPON, catalog)
	var kinds: Array[EffectCatalog.Kind] = [EffectCatalog.Kind.CONSUMABLE]
	return ItemPools.with_use_kinds(ItemPools.items_of(catalog, kinds), MapObjects.HOUSE_USE_KINDS)


## [param seat_run]'s search picks, in the order searched; empty with none. A list with any
## unusable entry reads as empty, reported, so indices always match the saved list.
static func pending(seat_run: SeatRun) -> Array[SearchPick]:
	var picks: Array[SearchPick] = []
	var data: Variant = seat_run.pending_offers.get(OFFER_KEY, null)
	if data == null:
		return picks
	if not data is Array:
		push_error("SearchPick: seat %d's search picks are unusable - %s" % [seat_run.seat, data])
		return picks
	for entry: Variant in data as Array:
		var read: SearchPick = restore(entry as Dictionary) if entry is Dictionary else null
		if read == null:
			push_error("SearchPick: seat %d's search pick is unusable - %s" % [
				seat_run.seat, entry,
			])
			picks.clear()
			return picks
		picks.append(read)
	return picks


## Writes [param picks] to [param seat_run]'s pending offers, in order, replacing any there; an
## empty list removes the key.
static func store_all(seat_run: SeatRun, picks: Array[SearchPick]) -> void:
	if picks.is_empty():
		seat_run.pending_offers.erase(OFFER_KEY)
		return
	var written: Array = []
	for each: SearchPick in picks:
		written.append(each.capture())
	seat_run.pending_offers[OFFER_KEY] = written


## Whether any of [param seat_run]'s search picks is still open.
static func is_any_open(seat_run: SeatRun) -> bool:
	for each: SearchPick in pending(seat_run):
		if not each.pick.is_resolved:
			return true
	return false


## The pick [param data] describes, as [method capture] wrote it; null for an unknown source, an
## unusable pick ([method ItemPick.restore]) or one with no offers.
static func restore(data: Dictionary) -> SearchPick:
	var source_key: Variant = SOURCE_IDS.find_key(data.get(_KEY_SOURCE))
	var read: ItemPick = ItemPick.restore(data)
	if source_key == null or read == null or read.offers.is_empty():
		return null
	var made: SearchPick = SearchPick.new()
	made.source = source_key as Source
	made.pick = read
	return made
