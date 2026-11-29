# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_sprite_table.gd
# Author:
# Created:  November 5, 2026
# Modified: November 29, 2026
# ==============================================================================

class_name UnitSpriteTable
extends Resource
## The sprite each unit type and enemy class is drawn with on the battle board (combat UI plan,
## question 22), kept in one editable table: [code]assets/sprites/units/unit_sprites.tres[/code].
##
## Keys are content ids, a [UnitTypeDefinition]'s or an [EnemyClassDefinition]'s [code]id[/code],
## as [method CombatState.unit_type_of] gives them. A type with no entry, or a null one, is drawn
## with its letters ([UnitToken]). Presentation only: rules never read it.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md
## @tutorial(Art sources): docs/design/art-sources.md

# The table's picks where Godot_FE had no exact match (ui-lift.md decision 10; art-sources.md lists
# every file's source):
# brute - the user's goblin_brute.png, the user's pick.
# crossbowman - the user's goblin_bow.png, the user's pick.
# hedge_healer - the user's goblin_cleric.png, the user's pick.
# cutthroat - the user's goblin_cutthroat.png, the user's pick.
# hexer - the user's goblin_caster.png, the user's pick.
# hound - the user's hound.png (32rogues' wolf), the user's pick.
# raider - the user's goblin_rider.png (a goblin on a boar, still mounted), the user's pick.
# stonelet - the user's minor_golem.png (32rogues), the user's pick.
# warcaller - the user's goblin_warcaller.png, the user's pick.
# goblin_axe, goblin_sword, goblin_lance - the user's goblin_axe.png, goblin_sword.png and
# goblin_lance.png, one per loadout, the user's pick.
# armored_goblin - the user's goblin_shield.png, the user's pick.
# sapper - the user's goblin_sapper.png, the user's pick.
# bloodhound - the user's own blood_hound.png, the user's pick.
# ASSUMPTION: brigand_captain - Destroyer; a tinted vandal and tier4/captain rejected.
# ASSUMPTION: hex_matron - tier1/herbalist (crooked staff, earthy greens), apart from the pale,
# purple Shaman and the Hexer; bone_mancer, dark_imp, bishop, Cleric and goblin_caster rejected.
# stone_golem - the user's stone_golem_large.png, the user's pick.
# ASSUMPTION: powder_baron - gunner (a firearm, for the powder); a tinted vandal rejected.
# ASSUMPTION: powder kegs - the dungeon tile sheet's barrel; Godot_FE has no keg.
# NOTE: breakables key by their display label ("Powder Keg"), which MapObjects sets as their type.
## The sprite of each unit type or enemy class id, or breakable label: one 32 × 32 image, drawn
## whole.[br]
## [b]Empty:[/b] every unit shows its letters.
@export var sprites: Dictionary[String, Texture2D] = {}


## The sprite for [param unit_type]; null when the table has none.
func sprite_for(unit_type: String) -> Texture2D:
	var texture: Texture2D = sprites.get(unit_type, null)
	return texture
