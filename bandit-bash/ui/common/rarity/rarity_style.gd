# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     rarity_style.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name RarityStyle
extends RefCounted
## How a card shows its item's rarity, three ways at once: a 3 px band on top, the art frame in the
## rarity colour, and the rarity written under the name (revision 6, "Reward cards";
## [code]tokens.json[/code] → rarity). Unit detail's gear cards and UR13's reward cards share it,
## through [RarityCardFrame] and [RarityArtFrame]. Static; never instanced.[br]
## Looks: Basic shows the item's type alone, with no band, gem or glow, and a slate frame. Common
## and Unique take Common's look, Unique written out. Uncommon adds a gem; Rare a hairline and a
## soft glow; Legendary a purple-to-gold band and a gold gem. Heirloom tiers map in
## [constant HEIRLOOM_LOOKS] (common, uncommon and rare to those looks, the rest to the slate).
## [method line_type] names battle-theme label types; a screen out of battle mirrors them.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

## A card's rarity look.
enum Look {
	## Off the loot ladder with no band: Basic items (starting gear).
	NONE = 0,
	## The slate band and frame of a card off the ladder that names its tier (heirlooms).
	NEUTRAL = 1,
	## Common, and Unique until it has a look of its own.
	COMMON = 2,
	UNCOMMON = 3,
	RARE = 4,
	LEGENDARY = 5,
}

## The look of each heirloom tier ([constant ContentIds.HEIRLOOM_TIERS]), for the reward cards:
## the pool's tiers read like loot, Shop, starting and Commander heirlooms take the slate. Unit
## detail's heirloom cards don't use it yet.
const HEIRLOOM_LOOKS: Dictionary[String, Look] = {
	ContentIds.HEIRLOOM_COMMON: Look.COMMON,
	ContentIds.HEIRLOOM_UNCOMMON: Look.UNCOMMON,
	ContentIds.HEIRLOOM_RARE: Look.RARE,
	ContentIds.HEIRLOOM_SHOP: Look.NEUTRAL,
	ContentIds.HEIRLOOM_STARTING: Look.NEUTRAL,
	ContentIds.HEIRLOOM_COMMANDER: Look.NEUTRAL,
}

## The rarity line: [code]%s[/code] the rarity's name, then the item's kind ("Common · lance").
const LINE_FORMAT: String = "%s · %s"

## Each [enum ItemDefinition.Rarity]'s written name, by value; Basic's is never written.
const RARITY_NAMES: PackedStringArray = [
	"Basic", "Common", "Uncommon", "Rare", "Legendary", "Unique",
]


## The look of an item of [param rarity] ([enum ItemDefinition.Rarity]).
static func look_of(rarity: ItemDefinition.Rarity) -> Look:
	match rarity:
		ItemDefinition.Rarity.COMMON, ItemDefinition.Rarity.UNIQUE:
			return Look.COMMON
		ItemDefinition.Rarity.UNCOMMON:
			return Look.UNCOMMON
		ItemDefinition.Rarity.RARE:
			return Look.RARE
		ItemDefinition.Rarity.LEGENDARY:
			return Look.LEGENDARY
	return Look.NONE


## The look of a heirloom of [param tier] ([constant HEIRLOOM_LOOKS]); the slate for an unknown
## tier.
static func heirloom_look(tier: String) -> Look:
	return HEIRLOOM_LOOKS.get(tier, Look.NEUTRAL)


## The line under an item's name: its kind alone, capitalised, for Basic ("Lance"); else its
## rarity then its kind ("Common · lance", "Unique · trinket").
static func line_text(rarity: ItemDefinition.Rarity, kind: String) -> String:
	if rarity == ItemDefinition.Rarity.BASIC or rarity >= RARITY_NAMES.size():
		return kind.capitalize()
	return LINE_FORMAT % [RARITY_NAMES[rarity], kind]


## [param look]'s colour: its band, frame, hairline and written line.
static func color_of(look: Look) -> Color:
	match look:
		Look.COMMON:
			return UiTokens.rarity_color(UiTokens.RARITY_COMMON)
		Look.UNCOMMON:
			return UiTokens.rarity_color(UiTokens.RARITY_UNCOMMON)
		Look.RARE:
			return UiTokens.rarity_color(UiTokens.RARITY_RARE)
		Look.LEGENDARY:
			return UiTokens.rarity_color(UiTokens.RARITY_LEGENDARY)
	return UiTokens.rarity_color(UiTokens.RARITY_NEUTRAL)


## The written line's battle-theme label type for [param look]; muted for none and the slate.
static func line_type(look: Look) -> StringName:
	match look:
		Look.COMMON:
			return &"RarityLineCommon"
		Look.UNCOMMON:
			return &"RarityLineUncommon"
		Look.RARE:
			return &"RarityLineRare"
		Look.LEGENDARY:
			return &"RarityLineLegendary"
	return &"DetailCardNote"


## Whether [param look] draws the band on top.
static func has_band(look: Look) -> bool:
	return look != Look.NONE


## Whether [param look]'s art frame carries a gem: Uncommon and up.
static func has_gem(look: Look) -> bool:
	return look >= Look.UNCOMMON


## Whether [param look] draws the hairline and soft glow: Rare and up.
static func has_glow(look: Look) -> bool:
	return look >= Look.RARE


## The gem's colour for [param look]: Legendary's gold, else the rarity's.
static func gem_color(look: Look) -> Color:
	if look == Look.LEGENDARY:
		return UiTokens.rarity_color(UiTokens.RARITY_LEGENDARY_GOLD)
	return color_of(look)


## The setting behind [param look]'s gem.
static func gem_setting_color(look: Look) -> Color:
	match look:
		Look.UNCOMMON:
			return UiTokens.rarity_color(UiTokens.RARITY_GEM_UNCOMMON)
		Look.RARE:
			return UiTokens.rarity_color(UiTokens.RARITY_GEM_RARE)
	return UiTokens.rarity_color(UiTokens.RARITY_LEGENDARY_GOLD)
