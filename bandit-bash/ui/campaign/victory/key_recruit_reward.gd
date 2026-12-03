# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     key_recruit_reward.gd
# Author:
# Created:  December 2, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name KeyRecruitReward
extends VictoryReward
## A won Key combat's recruit pick as a reward row: take one recruit free or skip, in the
## [KeyRecruitPicker]. Taken once the saved pick is resolved, either way. Leave never gives it up
## ([method leave_problem]): a free unit is taken or skipped by hand, and the run leaves the node
## only once it is ([LeaveNodeCommand]).
##
## @tutorial(Starting armies plan): docs/plans/2026-12-02-starting-armies.md

## The picker that takes a Key combat's recruit pick.
const PICKER_PATH: String = "res://ui/campaign/victory/key_recruit_picker.tscn"

# ASSUMPTION: the row's and the refusal's wordings (P23 row 49); the plan words neither.
## The row's title.
const TITLE: String = "Recruit"

## The row's second line.
const DETAIL: String = "Choose a recruit to join free, or skip"

## Why Leave is refused while the pick is open.
const LEAVE_PROBLEM: String = "take or skip the recruit pick first"

## The saved pick.
var offer: KeyRecruit = null


## A reward for [param recruit_offer], its icon [param first_sprite] (the first recruit's map
## sprite; null shows the placeholder mark).
func _init(recruit_offer: KeyRecruit, first_sprite: Texture2D) -> void:
	offer = recruit_offer
	title = TITLE
	detail = DETAIL
	icon = first_sprite
	picker_path = PICKER_PATH


func is_taken() -> bool:
	return offer == null or offer.is_resolved


# ASSUMPTION: Leave is refused while the pick is open, never giving it up as its dialog gives up
# the item pick and the heirloom (P23 row 50).
func leave_problem() -> String:
	return "" if is_taken() else LEAVE_PROBLEM
