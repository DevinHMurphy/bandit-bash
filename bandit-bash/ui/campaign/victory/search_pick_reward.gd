# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     search_pick_reward.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name SearchPickReward
extends ItemPickReward
## A searched house's or weapon rack's pick as a reward row, named for where it was found: take
## one of the offers or skip, in the same [ItemRewardPicker] as the item pick, through
## [SearchPickCommand]. Taken once the saved pick is resolved, either way.
##
## @tutorial(Game vision: Interactables): docs/design/game-vision.md

## The row's and the picker's title per source.
const TITLES: Dictionary[SearchPick.Source, String] = {
	SearchPick.Source.HOUSE: "From the house",
	SearchPick.Source.WEAPON_RACK: "From the weapon rack",
}

## The row's second line per source.
const DETAILS: Dictionary[SearchPick.Source, String] = {
	SearchPick.Source.HOUSE: "Choose a consumable, or skip",
	SearchPick.Source.WEAPON_RACK: "Choose a weapon, or skip",
}

## The overlay's status line after a skip, per source.
const SKIP_NOTES: Dictionary[SearchPick.Source, String] = {
	SearchPick.Source.HOUSE: "Skipped the house's pick.",
	SearchPick.Source.WEAPON_RACK: "Skipped the weapon rack's pick.",
}

## The pick's index in the seat's saved search picks ([method SearchPick.pending]).
var search_index: int = 0

## Where the pick's item was found.
var source: SearchPick.Source = SearchPick.Source.HOUSE


## A reward for [param search], the seat's search pick [param index].
func _init(search: SearchPick, index: int) -> void:
	super(search.pick)
	search_index = index
	source = search.source
	title = TITLES[source]
	detail = DETAILS[source]
	skip_note = SKIP_NOTES[source]


func skip_command(seat: int) -> CampaignCommand:
	return SearchPickCommand.new(seat, search_index, SearchPickCommand.SKIP)


func pick_in(model: CombatResultsModel) -> ItemPick:
	if search_index < 0 or search_index >= model.search_lines.size():
		return null
	return model.search_lines[search_index].search.pick


func offers_in(model: CombatResultsModel) -> Array[ItemDefinition]:
	var none: Array[ItemDefinition] = []
	if search_index < 0 or search_index >= model.search_lines.size():
		return none
	return model.search_lines[search_index].offers


func take_command(seat: int, index: int, placement: ItemPlacement) -> CampaignCommand:
	return SearchPickCommand.new(seat, search_index, index, placement)
