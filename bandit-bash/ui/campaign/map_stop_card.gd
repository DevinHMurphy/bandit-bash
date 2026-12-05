# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     map_stop_card.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name MapStopCard
extends PanelContainer
## One stop the run can enter next, in the campaign map's side panel: its type's badge (the map's
## letter in the type's colour), its name and what it holds ([method description_of]). Outlined in
## the accent token while the map's focus or the mouse is on its stop ([method set_highlighted]).
## Reading only: it takes no focus and lets clicks through; the map's own node chooses.
##
## @tutorial(UI redesign, CampaignMap): docs/design/ui-redesign/revision-3.md

## A badge's ring width ([method paint_badge]), in base units: the boards' 2.
const BADGE_RING: int = 2

## The badge's side; the badge is a circle.[br]
## [b]Units:[/b] base units.
@export_range(24.0, 64.0, 1.0) var badge_size: float = 40.0:
	set(value):
		badge_size = value
		if not is_node_ready():
			return
		_badge.custom_minimum_size = Vector2(badge_size, badge_size)
		_apply_badge()

## The outline's width while highlighted.[br]
## [b]Units:[/b] base units. [b]0:[/b] no outline; the highlight doesn't show.
@export_range(0, 4, 1) var highlight_width: int = 2

## The stop's [CampaignGraph] id; [constant CampaignGraph.NO_NODE] before [method show_stop].
var node_id: int = CampaignGraph.NO_NODE

var _color: Color = Color.GRAY
var _is_highlighted: bool = false

@onready var _badge: Label = %Badge
@onready var _name_label: Label = %Name
@onready var _description_label: Label = %Description


func _ready() -> void:
	_badge.custom_minimum_size = Vector2(badge_size, badge_size)
	_apply_badge()


## Shows stop [param id]: [param letter] in a badge of [param color], [param stop_name], and
## [param description] under it (hidden when empty).
func show_stop(
		id: int, color: Color, letter: String, stop_name: String, description: String
) -> void:
	node_id = id
	_color = color
	_badge.text = letter
	_name_label.text = stop_name
	_description_label.text = description
	_description_label.visible = not description.is_empty()
	_apply_badge()


## Outlines the card while [param is_highlighted]: its stop has the map's focus or the mouse.
func set_highlighted(is_highlighted: bool) -> void:
	if is_highlighted == _is_highlighted:
		return
	_is_highlighted = is_highlighted
	if not is_highlighted or highlight_width <= 0:
		remove_theme_stylebox_override(&"panel")
		return
	var box: StyleBoxFlat = get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat
	if box == null:
		return
	box.border_color = UiTokens.color(UiTokens.ACCENT)
	box.set_border_width_all(highlight_width)
	add_theme_stylebox_override(&"panel", box)


## Whether the card is outlined.
func is_highlighted() -> bool:
	return _is_highlighted


## The card's text, "Armory: Buy weapons…", for tests.
func get_text() -> String:
	if _description_label.text.is_empty():
		return _name_label.text
	return "%s: %s" % [_name_label.text, _description_label.text]


func _apply_badge() -> void:
	paint_badge(_badge, _color, badge_size)


## Draws [param badge] as the map draws a stop: a circle of [param side] base units on the panel
## token, ringed and lettered in [param color]. The side panel's cards, the key and the quiet road
## share it.
static func paint_badge(badge: Label, color: Color, side: float) -> void:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = UiTokens.color(UiTokens.PANEL)
	box.border_color = color
	box.set_border_width_all(BADGE_RING)
	box.set_corner_radius_all(roundi(side * 0.5))
	badge.add_theme_stylebox_override(&"normal", box)
	badge.add_theme_color_override(&"font_color", color)


## What a stop of [param type] holds, for [param gold] gold in the seat's purse: the side panel's
## line under its name. Empty for a type with no line yet.
static func description_of(type: CampaignGraph.NodeType, gold: int) -> String:
	# Drafts for the wording pass; the other types have no line yet.
	match type:
		CampaignGraph.NodeType.ARMORY:
			return (
					"Buy weapons, equipment, trinkets, consumables and heirlooms. You have %d gold."
					% [gold]
			)
		CampaignGraph.NodeType.UNKNOWN:
			return "Usually an event; sometimes a fight, a shop or a treasure."
	return ""
