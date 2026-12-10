# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_detail.gd
# Author:
# Created:  November 30, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name CommanderDetail
extends HBoxContainer
## The selected commander on the commander select, as the New Run board lays it out. Left, the
## hero column, 400 by 420 and 48 in from the detail's left edge, its content at the bottom: its
## portrait, its name and, in capitals, its faction and weapon types, over the commander glow
## ([constant BackgroundGlow.Preset.COMMANDER]). Right, 64 after it and 672 wide, 12 apart: the
## stat tiles with Stance second ([CommanderStatLine]), its default weapon ([CommanderWeaponRow]),
## the trait and the Commander Heirloom (icon, name and [EffectText]) each in a tile, and the
## starting army ([StartingArmyRow]). New Run and the lobby's picker share it.[br]
## [b]Portrait:[/b] the [member portraits] table's entry; a commander with none shows its map
## sprite [member fallback_scale] times larger with nearest filtering. Read only: never takes
## focus, holds no rules, reads no input action; keyword tooltips open on hover ([EffectText]).
##
## @tutorial(Commanders plan): docs/plans/2026-11-30-commanders.md

# The edge of the map sprites, 32 × 32.
const _SPRITE_SIDE: float = 32.0

# The glow (HeroFrame/GlowAnchor/Glow in the scene) is NewRun's 520 × 620, 56 left of and 70 above
# the hero column, which puts it at the board's (40, 40) on both screens (their margins are 48).
# ASSUMPTION: (P24 645) the hero column's top 27 under the detail's (HeroFrame's margin_top): the
# board's 110 with the details at 83, a unit above the board's 84.

## The unit sprites by unit type, the portrait's fallback.[br]
## [b]Unset:[/b] a commander with no portrait shows none.
@export var sprites: UnitSpriteTable = null

## The commanders' portraits ([code]ui/run_setup/commander_portraits.tres[/code]).[br]
## [b]Unset or empty:[/b] every commander shows its scaled map sprite.
@export var portraits: CommanderPortraits = null

## How many times the 32 × 32 map sprite is drawn larger when a commander has no portrait; the
## portrait box is that size square too. [b]7.5:[/b] the board's 240 units. A whole multiple
## keeps pixels square; a fraction draws some pixel rows a unit wider than others.
@export_range(1.0, 8.0, 0.125) var fallback_scale: float = 4.0 # ASSUMPTION: (P24 603) 7.5 set

## The line under the name: [code]%s[/code] the faction's name, then [code]%s[/code] the weapon
## types' names, joined by ", ".
@export var weapons_format: String = "%s · %s"

## The Stance tile's name, second in the stat line.
@export var stance_name: String = "Stance"

## The faction's name, before the weapon types under the name; the picker sets it from its model.
## [b]Empty:[/b] the weapon types alone.
var faction_name: String = ""

var _entry: CommanderSelectModel.Entry = null
var _is_fallback: bool = false

@onready var _name: Label = %NameLabel
@onready var _weapons: Label = %Weapons
@onready var _stat_line: CommanderStatLine = %StatLine
@onready var _army_row: StartingArmyRow = %ArmyRow
@onready var _weapon_row: CommanderWeaponRow = %WeaponRow
@onready var _trait_name: Label = %TraitName
@onready var _trait_text: EffectText = %TraitText
@onready var _heirloom_icon: TextureRect = %HeirloomIcon
@onready var _heirloom_name: Label = %HeirloomName
@onready var _heirloom_text: EffectText = %HeirloomText
@onready var _portrait: TextureRect = %Portrait
@onready var _glow: BackgroundGlow = %Glow
@onready var _chip_spot: MarginContainer = %ChipSpot


## Shows [param entry]; null clears nothing and shows nothing new.
func show_entry(entry: CommanderSelectModel.Entry) -> void:
	if entry == null:
		return
	_entry = entry
	_name.text = entry.display_name
	var weapon_types: String = ", ".join(entry.weapon_names)
	_weapons.text = weapon_types
	if not faction_name.is_empty():
		_weapons.text = weapons_format % [faction_name, weapon_types]
	var names: PackedStringArray = entry.stat_names.duplicate()
	var values: PackedInt32Array = entry.stat_values.duplicate()
	names.insert(1, stance_name)
	values.insert(1, entry.stance)
	_stat_line.show_stats(names, values)
	_weapon_row.show_weapon(entry.weapon, entry.weapon_line)
	_army_row.show_army(entry.army_type_ids, entry.army_names)
	_trait_name.text = entry.trait_name
	_trait_name.visible = not entry.trait_name.is_empty()
	_trait_text.marked_text = entry.trait_marked_text
	_heirloom_icon.texture = entry.heirloom_icon
	_heirloom_name.text = entry.heirloom_name
	_heirloom_text.marked_text = entry.heirloom_marked_text
	_show_portrait(entry.type_id)


## The commander shown; null before [method show_entry].
func get_entry() -> CommanderSelectModel.Entry:
	return _entry


## The texture in the portrait box: the portrait, or the fallback map sprite.
func get_portrait() -> Texture2D:
	return _portrait.texture


## Whether the portrait box shows the scaled map sprite, the commander having no portrait.
func is_portrait_fallback() -> bool:
	return _is_fallback


func get_portrait_rect() -> TextureRect:
	return _portrait


func get_stat_line() -> CommanderStatLine:
	return _stat_line


func get_army_row() -> StartingArmyRow:
	return _army_row


func get_weapon_row() -> CommanderWeaponRow:
	return _weapon_row


## The glow behind the hero column.
func get_glow() -> BackgroundGlow:
	return _glow


## The spot 10 under the faction line where a picker puts a chip: hidden; whoever fills it shows
## it, so an empty spot takes no room.
func get_chip_spot() -> MarginContainer:
	return _chip_spot


func get_trait_text() -> EffectText:
	return _trait_text


func get_heirloom_text() -> EffectText:
	return _heirloom_text


func _show_portrait(type_id: String) -> void:
	var portrait: Texture2D = portraits.portrait_for(type_id) if portraits != null else null
	_is_fallback = portrait == null
	if _is_fallback:
		portrait = sprites.sprite_for(type_id) if sprites != null else null
	_portrait.texture = portrait
	_portrait.texture_filter = (
			CanvasItem.TEXTURE_FILTER_NEAREST if _is_fallback
			else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	)
	var side: float = _SPRITE_SIDE * fallback_scale
	_portrait.custom_minimum_size = Vector2(side, side)
