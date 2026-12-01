# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_portraits.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

class_name CommanderPortraits
extends Resource
## The portrait each commander shows on the commander select, kept in one editable table:
## [code]ui/run_setup/commander_portraits.tres[/code]. Keys are commander unit type ids. It is
## empty until portrait art exists: a commander with no entry shows its map sprite scaled up with
## nearest filtering instead ([CommanderDetail]), so a portrait drops in here with no code change.
## Presentation only: rules never read it.
##
## @tutorial(Commanders plan): docs/plans/2026-11-30-commanders.md

## The portrait of each commander unit type id.[br]
## [b]Empty:[/b] every commander shows its scaled map sprite.
@export var portraits: Dictionary[String, Texture2D] = {}


## The portrait for [param type_id]; null when the table has none.
func portrait_for(type_id: String) -> Texture2D:
	return portraits.get(type_id, null)
