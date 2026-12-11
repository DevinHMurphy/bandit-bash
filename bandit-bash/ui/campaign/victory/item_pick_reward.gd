# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     item_pick_reward.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name ItemPickReward
extends VictoryReward
## A won combat's item pick as a reward row: take one of the offers or skip, in the
## [ItemRewardPicker]. Taken once the saved pick is resolved, either way. [SearchPickReward]
## extends it: the picker reads the pick and sends its commands through [method pick_in],
## [method offers_in], [method take_command] and [method skip_command].
##
## @tutorial(UL5 plan): docs/plans/2026-11-19-ul5-victory-sequence.md

## The picker that takes an item pick.
const PICKER_PATH: String = "res://ui/campaign/victory/item_reward_picker.tscn"

## The row's second line per slot kind.
const SLOT_DETAILS: Dictionary[ItemPick.Slot, String] = {
	ItemPick.Slot.WEAPON: "Choose a weapon, or skip",
	ItemPick.Slot.EQUIPMENT: "Choose equipment, or skip",
	ItemPick.Slot.POUCH: "Choose a pouch item, or skip",
}

## The saved pick.
var pick: ItemPick = null

## The overlay's status line after a skip.
var skip_note: String = "Skipped the item pick."


## A reward for [param item_pick].
func _init(item_pick: ItemPick) -> void:
	pick = item_pick
	title = "Item pick"
	detail = SLOT_DETAILS.get(item_pick.slot, "Choose an item, or skip")
	picker_path = PICKER_PATH


func is_taken() -> bool:
	return pick == null or pick.is_resolved


func skip_command(seat: int) -> CampaignCommand:
	return ItemPickCommand.new(seat, ItemPickCommand.SKIP)


## This reward's pick as [param model] reads it now; null when it has none.
func pick_in(model: CombatResultsModel) -> ItemPick:
	return model.pick


## The definitions of [param model]'s offers for this reward's pick, in order.
func offers_in(model: CombatResultsModel) -> Array[ItemDefinition]:
	return model.offers


## The command that takes offer [param index] for seat [param seat], placed by [param placement].
func take_command(seat: int, index: int, placement: ItemPlacement) -> CampaignCommand:
	return ItemPickCommand.new(seat, index, placement)
