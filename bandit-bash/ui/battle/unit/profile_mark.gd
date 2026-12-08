# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     profile_mark.gd
# Author:
# Created:  November 23, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ProfileMark
extends Control
## A held weapon's profile as its line icon (WeaponTypes): Power, Balance and Nimble each have one;
## None, or a unit on neither side, shows nothing. In [member look] [constant Look.ICON] it sits
## beside a weapon's name, in its unit's side's text colour or [member icon_color]; in
## [constant Look.TAB] it is the map token's tab (MapUnits7): a circle in the unit's seat's or
## side's colour, gray while dimmed, under a heavier icon. The icons are white SVGs tinted as they
## draw, in a [member mark_size] square centred in the rect. It sits in each [UnitInfo]'s tab, the
## [UnitPanel]'s weapon line, the unit detail's gear cards, [WeaponCompare] and the [BoardKey].[br]
## [method rule_name] and [method rule_text] hold each profile's rule as players read it
## (profiles-and-defense.md, Weapon profiles), [method marked_rule_text] with its keywords marked:
## the tab's tooltip, the key, the unit detail and the Armory read them from here. No rules.
##
## @tutorial(Profiles and defense): docs/design/profiles-and-defense.md

## How the mark draws its icon.
enum Look {
	## The icon alone, beside a weapon's name.
	ICON = 0,
	## The map token's tab: a circle in the unit's colour, the heavier icon on it.
	TAB = 1,
}

## A shape per profile ([method shape_of]), for callers that key on one; nothing draws it.
enum Shape {
	## Power.
	SQUARE = 0,
	## Balance.
	CIRCLE = 1,
	## Nimble.
	TRIANGLE = 2,
	## None, a profile with no rule.
	BAR = 3,
}

## Each profile's icon in [constant Look.ICON], by [enum WeaponProfile.Profile] value, drawn as
## WeaponTypes draws them (24-unit view, 2-unit round strokes); None has none.
const ICONS: Dictionary[int, Texture2D] = {
	WeaponProfile.Profile.POWER: preload("res://assets/icons/profiles/power.svg"),
	WeaponProfile.Profile.BALANCE: preload("res://assets/icons/profiles/balance.svg"),
	WeaponProfile.Profile.NIMBLE: preload("res://assets/icons/profiles/nimble.svg"),
}

## The same icons for [constant Look.TAB], at MapUnits7's tab stroke (4.5 in the 24-unit view), so
## they read at the tab's size.
const TAB_ICONS: Dictionary[int, Texture2D] = {
	WeaponProfile.Profile.POWER: preload("res://assets/icons/profiles/power_tab.svg"),
	WeaponProfile.Profile.BALANCE: preload("res://assets/icons/profiles/balance_tab.svg"),
	WeaponProfile.Profile.NIMBLE: preload("res://assets/icons/profiles/nimble_tab.svg"),
}

## Each profile's rule name, by [enum WeaponProfile.Profile] value; None has none.
const RULE_NAMES: Dictionary[int, String] = {
	WeaponProfile.Profile.POWER: "Smash",
	WeaponProfile.Profile.NIMBLE: "Slip",
	WeaponProfile.Profile.BALANCE: "Steadfast",
}

# Every glossary keyword in a rule is marked (Block, Stance, HP too), not only armor,
# as keywords.md marks every keyword in effect text.
## Each profile's rule, worded as profiles-and-defense.md's Weapon profiles table words it, by
## [enum WeaponProfile.Profile] value, its keywords marked as [EffectTerms] marks them
## ([method marked_rule_text]; [method rule_text] reads the words alone). None's is
## [constant NO_RULE_TEXT].
const RULE_TEXTS: Dictionary[int, String] = {
	WeaponProfile.Profile.POWER: (
			"[kw=block]Block[/kw] and [kw=armor]armor[/kw] count half against this unit's hits."
	),
	WeaponProfile.Profile.NIMBLE: (
			"This unit's hit costs the target 1 [kw=stance]Stance[/kw] even when it doesn't "
			+ "reach [kw=hp]HP[/kw]. Once per exchange."
	),
	WeaponProfile.Profile.BALANCE: (
			"This unit loses at most 1 [kw=stance]Stance[/kw] per exchange."
	),
}

## The rule text of None (bows, gauntlets, staves).
const NO_RULE_TEXT: String = "No rule."

## The icon alone or the token's tab ([enum Look]).
@export var look: Look = Look.ICON:
	set(value):
		look = value
		queue_redraw()

## The side of the square the icon fills ([constant Look.ICON]), or the circle's diameter
## ([constant Look.TAB]), centred in the mark's rect; the mark asks for at least this much room.[br]
## [b]Units:[/b] screen pixels at info scale 1.0 (base units in a panel).
@export_range(6.0, 48.0, 0.5) var mark_size: float = 14.0:
	set(value):
		mark_size = value
		if not is_node_ready():
			return
		custom_minimum_size = Vector2(mark_size, mark_size)
		queue_redraw()

## In [constant Look.TAB], the icon's side as a share of the circle's diameter: MapUnits7 draws a
## 4.86-unit icon in a 9-unit circle.[br]
## [b]1.0:[/b] the icon's square spans the circle. [b]0.1:[/b] a speck.
@export_range(0.1, 1.0, 0.01) var tab_icon_scale: float = 0.54:
	set(value):
		tab_icon_scale = value
		queue_redraw()

## In [constant Look.ICON], whether the icon takes the unit's seat's text colour, else its side's
## ([constant UiTokens.COMBAT_ALLY_TEXT], [constant UiTokens.COMBAT_ENEMY_TEXT]).[br]
## [b]Off:[/b] [member icon_color], for places that name no unit (the key, WeaponCompare).
@export var is_side_tinted: bool = true:
	set(value):
		is_side_tinted = value
		queue_redraw()

## The icon's colour in [constant Look.ICON] while [member is_side_tinted] is off. Defaults to the
## [code]combat_text[/code] token, as the key's tiles draw it.
@export var icon_color: Color = UiTokens.combat_color(UiTokens.COMBAT_TEXT):
	set(value):
		icon_color = value
		queue_redraw()

## The icon's colour token on the tab ([method UiTokens.combat_color]): MapUnits7's #14171C.
@export var tab_icon_token: StringName = UiTokens.COMBAT_SCREEN:
	set(value):
		tab_icon_token = value
		queue_redraw()

## The tab's circle colour token while dimmed, in place of the unit's colour: [UnitBand]'s dimmed
## edge, so the tab and its band turn gray together.
@export var dimmed_token: StringName = UiTokens.COMBAT_LABEL:
	set(value):
		dimmed_token = value
		queue_redraw()

## The side shown, set by [method show_mark], [method show_side] or [method show_owner]; any side
## but the player's or the enemy's shows nothing.
var side: CombatFact.CombatSide = CombatFact.CombatSide.NONE

## The profile shown, set by [method show_mark] or [method show_profile]; picks the icon.
var profile: WeaponProfile.Profile = WeaponProfile.Profile.NONE

## The seat that owns the unit, set by [method show_owner]: its colour tints the player side's
## mark. -1: none, the player side's own colour.
var seat: int = -1

var _is_dimmed: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(mark_size, mark_size)


func _draw() -> void:
	var icon: Texture2D = get_icon()
	if icon == null:
		return
	var centre: Vector2 = size * 0.5
	var icon_side: float = mark_size
	if look == Look.TAB:
		draw_circle(centre, mark_size * 0.5, drawn_circle_color(), true, -1.0, true)
		icon_side = mark_size * tab_icon_scale
	var half: Vector2 = Vector2(icon_side, icon_side) * 0.5
	draw_texture_rect(icon, Rect2(centre - half, half * 2.0), false, drawn_color())


## Shows [param of_side] and [param of_profile]'s icon, keeping the seat.
func show_mark(of_side: CombatFact.CombatSide, of_profile: WeaponProfile.Profile) -> void:
	side = of_side
	profile = of_profile
	queue_redraw()


## Shows [param of_side], keeping the icon and the seat.
func show_side(of_side: CombatFact.CombatSide) -> void:
	show_mark(of_side, profile)


## Shows [param of_profile]'s icon, keeping the side.
func show_profile(of_profile: WeaponProfile.Profile) -> void:
	show_mark(side, of_profile)


## Shows [param of_side] and [param of_seat] (-1: none), keeping the icon: a player unit's colour
## is its seat's, else the ally hue, as [method UnitBand.show_owner] colours the band.
func show_owner(of_side: CombatFact.CombatSide, of_seat: int) -> void:
	seat = of_seat
	show_mark(of_side, profile)


## Grays the tab's circle while [param is_dimmed]: the unit is spent in its side's phase.
func set_dimmed(is_dimmed: bool) -> void:
	_is_dimmed = is_dimmed
	queue_redraw()


## Whether the tab's circle is grayed.
func is_dimmed() -> bool:
	return _is_dimmed


## Whether anything is drawn: the unit is on the player or the enemy side and its profile has an
## icon (None has none).
func is_shown() -> bool:
	var has_side: bool = (
			side == CombatFact.CombatSide.PLAYER or side == CombatFact.CombatSide.ENEMY
	)
	return has_side and ICONS.has(profile)


## Whether the player side is shown.
func is_filled() -> bool:
	return side == CombatFact.CombatSide.PLAYER


## The shape of the profile shown ([method shape_of]).
func get_shape() -> Shape:
	return shape_of(profile)


## The icon drawn now: [constant TAB_ICONS]' in [constant Look.TAB], else [constant ICONS]'; null
## while nothing is shown.
func get_icon() -> Texture2D:
	if not is_shown():
		return null
	return tab_icon_of(profile) if look == Look.TAB else icon_of(profile)


## The icon's colour as drawn: [member tab_icon_token]'s on the tab; else the side's text colour
## while [member is_side_tinted], or [member icon_color].
func drawn_color() -> Color:
	if look == Look.TAB:
		return UiTokens.combat_color(tab_icon_token)
	return _side_color(true) if is_side_tinted else icon_color


## The tab's circle colour as drawn: [member dimmed_token]'s while dimmed, else the seat's or
## side's; transparent in [constant Look.ICON].
func drawn_circle_color() -> Color:
	if look != Look.TAB:
		return Color.TRANSPARENT
	return UiTokens.combat_color(dimmed_token) if _is_dimmed else _side_color(false)


# The seat's colour for a player unit with one, else the side's hue; as_text picks the text tint.
func _side_color(as_text: bool) -> Color:
	match side:
		CombatFact.CombatSide.PLAYER:
			if seat >= 0:
				return (
						UiTokens.combat_seat_text_color(seat) if as_text
						else UiTokens.combat_seat_color(seat)
				)
			return UiTokens.combat_color(
					UiTokens.COMBAT_ALLY_TEXT if as_text else UiTokens.COMBAT_ALLY
			)
		CombatFact.CombatSide.ENEMY:
			return UiTokens.combat_color(
					UiTokens.COMBAT_ENEMY_TEXT if as_text else UiTokens.COMBAT_ENEMY
			)
	return UiTokens.combat_color(UiTokens.COMBAT_LABEL)


## [param of_profile]'s icon in [constant Look.ICON]; null for None (or any other value).
static func icon_of(of_profile: WeaponProfile.Profile) -> Texture2D:
	var icon: Texture2D = ICONS.get(of_profile, null)
	return icon


## [param of_profile]'s icon on the token's tab; null for None (or any other value).
static func tab_icon_of(of_profile: WeaponProfile.Profile) -> Texture2D:
	var icon: Texture2D = TAB_ICONS.get(of_profile, null)
	return icon


## [param of_profile]'s shape: Power a square, Balance a circle, Nimble a triangle, None (or any
## other value) a bar.
static func shape_of(of_profile: WeaponProfile.Profile) -> Shape:
	match of_profile:
		WeaponProfile.Profile.POWER:
			return Shape.SQUARE
		WeaponProfile.Profile.BALANCE:
			return Shape.CIRCLE
		WeaponProfile.Profile.NIMBLE:
			return Shape.TRIANGLE
	return Shape.BAR


## [param of_profile]'s rule name ("Smash"); empty for None.
static func rule_name(of_profile: WeaponProfile.Profile) -> String:
	return RULE_NAMES.get(of_profile, "")


## [param of_profile]'s rule as one sentence or two, its words alone, for plain labels and logs;
## None's is [constant NO_RULE_TEXT].
static func rule_text(of_profile: WeaponProfile.Profile) -> String:
	return EffectTerms.plain_text(marked_rule_text(of_profile))


## [param of_profile]'s rule with its keywords marked ([constant RULE_TEXTS]), for an
## [EffectText]; None's is [constant NO_RULE_TEXT].
static func marked_rule_text(of_profile: WeaponProfile.Profile) -> String:
	return RULE_TEXTS.get(of_profile, NO_RULE_TEXT)


## The mark's tooltip heading: the profile and its rule, "Power: Smash"; "None" for None.
static func tip_title(of_profile: WeaponProfile.Profile) -> String:
	var shown: String = WeaponProfile.name_of(of_profile)
	var rule: String = rule_name(of_profile)
	return shown if rule.is_empty() else "%s: %s" % [shown, rule]
