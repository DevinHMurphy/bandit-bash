# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     camp_unit_card.gd
# Author:
# Created:  December 7, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name CampUnitCard
extends PanelContainer
## One unit in the Camp's army panel ([CampArmyPanel]), as the Camp board draws it: its sprite,
## its name, its HP on the shared [HpBar] filled in the heal token, and its HP in words. While the
## Feast is weighed ([method show_gain]) the bar pulses the HP the Feast would heal and the words
## add it in the heal text token, such as [code]HP 19 / 27 +8[/code]. After a Feast the bar and
## words fill up to the new HP ([method play_fill]). Shows only; takes no focus and reads no input.

## The HP line: HP now, max HP.
const HP_FORMAT: String = "HP %d / %d"

## The Feast's gain after the HP line.
const GAIN_FORMAT: String = "+%d"

## The unit sprites by unit type.
@export var sprites: UnitSpriteTable = null

## The unit's instance id, by [method show_unit]; empty before it.
var unit_id: String = ""

var _hp: int = 0
var _max_hp: int = 1
var _gain: int = 0

@onready var _sprite: TextureRect = %Sprite
@onready var _name_label: Label = %UnitName
@onready var _hp_bar: HpBar = %HpBar
@onready var _hp_label: Label = %HpText
@onready var _gain_label: Label = %Gain


func _ready() -> void:
	# ASSUMPTION: (P24 285) the Camp's bars fill in the heal token, as the Camp board draws them.
	_hp_bar.show_fill(UiTokens.color(UiTokens.HEAL))
	_gain_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.HEAL_TEXT))
	_name_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.TEXT))


## Shows the unit [param shown_id] of type [param type_id], named [param unit_name], at
## [param hp] of [param max_hp], and the [param gain] a Feast would heal it (0: none).
func show_unit(
		shown_id: String, type_id: String, unit_name: String, hp: int, max_hp: int, gain: int
) -> void:
	unit_id = shown_id
	_hp = hp
	_max_hp = max_hp
	_gain = maxi(gain, 0)
	_sprite.texture = sprites.sprite_for(type_id) if sprites != null else null
	_name_label.text = unit_name
	_hp_bar.show_hp(hp, max_hp)
	_hp_label.text = HP_FORMAT % [hp, max_hp]
	_gain_label.text = GAIN_FORMAT % [_gain]
	show_gain(false)


## Shows the Feast's heal on the bar and after the HP line while [param is_shown]; a unit at full
## HP shows none.
func show_gain(is_shown: bool) -> void:
	var is_gaining: bool = is_shown and _gain > 0
	_gain_label.visible = is_gaining
	if is_gaining:
		_hp_bar.show_preview(_hp + _gain)
	else:
		_hp_bar.clear_preview()


## Fills the bar and counts the HP line from [param from_hp] up to the HP shown, over Motion's
## Reveal after [param delay] seconds (motion.md, Camp: Feast); returns the tween. Under reduced
## motion the HP shows at its value at once.
func play_fill(from_hp: int, delay: float = 0.0) -> Tween:
	var made: Tween = Motion.tween(self)
	if Motion.reduced or from_hp >= _hp:
		_show_hp_at(float(_hp))
		made.tween_callback(_show_hp_at.bind(float(_hp)))
		return made
	_show_hp_at(float(from_hp))
	Motion.apply_ease(made.tween_method(
			_show_hp_at, float(from_hp), float(_hp), Motion.seconds(Motion.Duration.REVEAL)
	).set_delay(delay), Motion.Ease.ENTER)
	return made


## The card's words as shown: the name, then the HP line with any gain.
func get_card_text() -> String:
	var line: String = _hp_label.text
	if _gain_label.visible:
		line += " " + _gain_label.text
	return "%s\n%s" % [_name_label.text, line]


## The card's HP bar, for tests.
func get_hp_bar() -> HpBar:
	return _hp_bar


# The bar and the HP line at hp, rounded, of the unit's max HP.
func _show_hp_at(hp: float) -> void:
	_hp_bar.show_hp(roundi(hp), _max_hp)
	_hp_label.text = HP_FORMAT % [roundi(hp), _max_hp]
