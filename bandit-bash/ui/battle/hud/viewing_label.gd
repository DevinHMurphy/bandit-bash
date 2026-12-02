# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     viewing_label.gd
# Author:
# Created:  November 30, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name ViewingLabel
extends PanelContainer
## The top strip's "Viewing <name>'s map" chip while this player views a teammate's map in co-op:
## the map owner's name ([method CampaignLink.seat_name]) on a chip bordered in their seat colour
## (the [code]ViewingChipSeatN[/code] types of [code]battle_theme.tres[/code]). [BattleHud] shows
## it and places it; hidden on the player's own map and in solo. A name too long for the chip is
## cut further, ending in an ellipsis, so the words around it always show. Reading only; takes no
## input.
##
## @tutorial(UI style guide, Seat colours): docs/design/ui-style.md

## The chip's theme type, then the seat, one per seat colour.
const VARIATION_PREFIX: String = "ViewingChipSeat"

# Ends a name cut to fit.
const _CUT_MARK: String = "…"

## The chip's text: [code]%s[/code] is the map owner's name.
@export var text_format: String = "Viewing %s's map"

## The seat whose map is viewed; -1 while hidden.
var owner_seat: int = -1

@onready var _text: Label = %Text


# Follows late Steam names while in the tree, so a chip taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	visible = false


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


## Shows the chip for the map of [param seat], a teammate's; below 0 hides it (the player's own
## map, solo).
func show_owner(seat: int) -> void:
	owner_seat = seat
	visible = seat >= 0
	if seat < 0:
		theme_type_variation = &""
		return
	theme_type_variation = StringName(VARIATION_PREFIX + str(seat % UiTokens.SEATS.size()))
	_text.text = _fitted(CampaignLink.seat_name(seat))


## The chip's text as shown; empty while hidden.
func get_text() -> String:
	return _text.text if visible else ""


# text_format with shown_name, the name cut a character at a time, ending in an ellipsis, until
# the line fits the chip's inside; as it is when the chip has no width yet (before layout).
func _fitted(shown_name: String) -> String:
	var line: String = text_format % [shown_name]
	var room: float = size.x - get_theme_stylebox(&"panel").get_minimum_size().x
	if room <= 0.0:
		return line
	var font: Font = _text.get_theme_font(&"font")
	var font_size: int = _text.get_theme_font_size(&"font_size")
	var whole: String = shown_name.trim_suffix(_CUT_MARK)
	var kept: int = whole.length()
	while kept > 1 and _width_of(line, font, font_size) > room:
		kept -= 1
		line = text_format % [whole.left(kept).strip_edges() + _CUT_MARK]
	return line


func _width_of(line: String, font: Font, font_size: int) -> float:
	return font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x


# Steam reported a name late: the owner's name again. The text only: BattleHud decides whether
# the chip shows.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if owner_seat >= 0:
		_text.text = _fitted(CampaignLink.seat_name(owner_seat))
