# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     profile_key_tile.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ProfileKeyTile
extends VBoxContainer
## One weapon profile's tile in the [BoardKey] (WeaponTypes): a [member tile_size] square on the
## combat chip colour holding the profile's [ProfileMark] icon at [member icon_size] in the text
## colour, the profile's name under it. None, which has no icon, is the same square drawn dashed
## ([DashedBorder]) around [member none_text], its name muted. The column is [member column_width]
## wide so every row's text starts at one edge. Filled by [method show_profile]; holds no rules.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The tile's side.[br]
## [b]Units:[/b] base units; WeaponTypes draws 40.
@export_range(16.0, 96.0, 1.0) var tile_size: float = 40.0:
	set(value):
		tile_size = value
		if not is_node_ready():
			return
		_apply_sizes()

## The icon's side on the tile.[br]
## [b]Units:[/b] base units; WeaponTypes draws 26. At or above [member tile_size] the icon fills
## the tile.
@export_range(8.0, 64.0, 1.0) var icon_size: float = 26.0:
	set(value):
		icon_size = value
		if not is_node_ready():
			return
		_apply_sizes()

## The column's width, tile and name centred in it.[br]
## [b]Units:[/b] base units; WeaponTypes' four columns are 68 each. [b]0:[/b] as wide as the tile
## or the name, so rows' text may start at different places.
@export_range(0.0, 160.0, 1.0) var column_width: float = 68.0:
	set(value):
		column_width = value
		if not is_node_ready():
			return
		_apply_sizes()

## The word in None's dashed tile.
@export var none_text: String = "none"

## The profile shown, set by [method show_profile].
var profile: WeaponProfile.Profile = WeaponProfile.Profile.NONE

@onready var _tile: PanelContainer = %Tile
# ASSUMPTION: (P24 464) the dash is DashedBorder's `border` token (#4A5560); WeaponTypes' #5A636F
# has no token.
@onready var _dashes: DashedBorder = %Dashes
@onready var _mark: ProfileMark = %ProfileMark
@onready var _none: Label = %NoneText
# ASSUMPTION: (P24 465) the name's weight 600 is the battle theme's Fira Sans 700, its only bold.
@onready var _name: Label = %Name


func _ready() -> void:
	_apply_sizes()
	show_profile(profile)


## Shows [param of_profile]: its icon on the chip tile and its name
## ([method WeaponProfile.name_of]), or for a profile with no icon (None) the dashed tile and the
## muted name.
func show_profile(of_profile: WeaponProfile.Profile) -> void:
	profile = of_profile
	if not is_node_ready():
		return
	var has_icon: bool = ProfileMark.icon_of(of_profile) != null
	_tile.theme_type_variation = &"ProfileKeyTile" if has_icon else &"ProfileKeyTileNone"
	_dashes.visible = not has_icon
	_mark.show_mark(CombatFact.CombatSide.PLAYER, of_profile)
	_mark.visible = has_icon
	_none.text = none_text
	_none.visible = not has_icon
	_name.text = WeaponProfile.name_of(of_profile)
	_name.theme_type_variation = &"ProfileKeyName" if has_icon else &"ProfileKeyNameNone"


## Whether None's dashed tile shows.
func is_dashed() -> bool:
	return _dashes.visible


## The name under the tile.
func get_profile_name() -> String:
	return _name.text


## The word in the dashed tile; empty while the tile shows an icon.
func get_none_text() -> String:
	return _none.text if _none.visible else ""


## The tile's square, for tests of its size and colour.
func get_tile() -> PanelContainer:
	return _tile


## The icon.
func get_profile_mark() -> ProfileMark:
	return _mark


func _apply_sizes() -> void:
	_tile.custom_minimum_size = Vector2(tile_size, tile_size)
	_mark.mark_size = minf(icon_size, tile_size)
	custom_minimum_size = Vector2(column_width, 0.0)
