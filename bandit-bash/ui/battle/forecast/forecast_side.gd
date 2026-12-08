# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     forecast_side.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ForecastSide
extends VBoxContainer
## One column of the forecast's header (Panel11): the unit's name in its side's colour, its
## weapon with its [ProfileMark] (or a staff's line), the crit line, then HP and Stance, each a
## number over its shared bar ([HpBar], [StanceBar]) with the forecast's change pulsing on it.[br]
## [b]HP is HP + Block[/b] in one number, now and after; the current Block sits on the shield by
## the HP label. A defeat puts the Defeated chip with the game's odds on the bar (Destroyed for a
## map object, which has no Stance rows). It holds no rules: [method show_side] takes a
## [ForecastViewModel.SideView].
##
## @tutorial(UR18): docs/plans/2026-12-03-ui-redesign.md

## Each side's name type ([code]battle_theme.tres[/code]): the player's, an enemy's, a map
## object's.
const NAME_TYPES: Dictionary[CombatFact.CombatSide, StringName] = {
	CombatFact.CombatSide.PLAYER: &"ForecastNameAlly",
	CombatFact.CombatSide.ENEMY: &"ForecastNameEnemy",
	CombatFact.CombatSide.NONE: &"ForecastNameNeutral",
}

## What a value with no number shows, such as a defeated unit's Stance.
@export var none_text: String = "—"

## What joins a value now and after ("19 → 0").
@export var arrow_text: String = " → "

var _shown: ForecastViewModel.SideView = null

@onready var _name: Label = %Name
@onready var _weapon_row: HBoxContainer = %WeaponRow
@onready var _mark: ProfileMark = %Mark
@onready var _icon: TextureRect = %Icon
@onready var _weapon: Label = %Weapon
@onready var _line: Label = %Line
@onready var _crit: Label = %Crit
@onready var _shield: HBoxContainer = %Shield
@onready var _block: Label = %Block
@onready var _hp_now: Label = %HpNow
@onready var _hp_after: Label = %HpAfter
@onready var _hp_bar: HpBar = %HpBar
@onready var _stance_head: HBoxContainer = %StanceHead
@onready var _stance_now: Label = %StanceNow
@onready var _stance_after: Label = %StanceAfter
@onready var _stance_bar: StanceBar = %StanceBar


## Shows [param side]; null shows nothing.
func show_side(side: ForecastViewModel.SideView) -> void:
	_shown = side
	visible = side != null
	if side == null:
		return
	_name.text = side.name
	_name.theme_type_variation = NAME_TYPES.get(side.side, NAME_TYPES[CombatFact.CombatSide.NONE])
	_weapon_row.visible = not side.weapon.is_empty() or side.is_object
	_weapon.text = side.weapon if not side.weapon.is_empty() else none_text
	_mark.visible = side.profile != WeaponProfile.Profile.NONE
	_mark.show_mark(side.side, side.profile)
	_icon.texture = side.weapon_icon
	_icon.visible = side.weapon_icon != null
	_line.text = side.line
	_line.visible = not side.line.is_empty()
	_crit.text = side.crit_line
	_crit.visible = not side.crit_line.is_empty()
	_show_hp(side)
	_show_stance(side)


## The side shown; null before [method show_side].
func get_side() -> ForecastViewModel.SideView:
	return _shown


## The words shown, for tests: name, weapon, line, crit, HP, Block on the shield, Stance.
func get_texts() -> PackedStringArray:
	return PackedStringArray([
		_name.text,
		_weapon.text if _weapon_row.visible else "",
		_line.text if _line.visible else "",
		_crit.text if _crit.visible else "",
		_joined(_hp_now, _hp_after),
		_block.text if _shield.visible else "",
		_joined(_stance_now, _stance_after) if _stance_head.visible else "",
	])


## The HP bar, for tests.
func get_hp_bar() -> HpBar:
	return _hp_bar


## The Stance bar, for tests.
func get_stance_bar() -> StanceBar:
	return _stance_bar


func _show_hp(side: ForecastViewModel.SideView) -> void:
	var before: int = side.total_before()
	var after: int = side.total_after()
	_hp_now.text = "%d" % [before]
	_hp_after.visible = after != before
	_hp_after.text = arrow_text + "%d" % [after]
	_hp_after.theme_type_variation = (
			&"ForecastStatHeal" if after > before else &"ForecastStatLoss"
	)
	_shield.visible = side.block_before > 0
	_block.text = "%d" % [side.block_before]
	_hp_bar.is_object = side.is_object
	_hp_bar.fill_token = (
			UiTokens.COMBAT_ENEMY if side.side == CombatFact.CombatSide.ENEMY
			else UiTokens.COMBAT_ALLY
	)
	_hp_bar.show_hp(side.hp_before, side.max_hp)
	_hp_bar.show_block(side.block_before)
	var block_after: int = -1 if side.block_after == side.block_before else side.block_after
	_hp_bar.show_preview(side.hp_after, block_after, side.defeat_odds)


# A map object has no Stance rows; a defeated unit's Stance reads none_text over an empty bar.
func _show_stance(side: ForecastViewModel.SideView) -> void:
	var has_stance: bool = not side.is_object and side.stance_max > 0
	_stance_head.visible = has_stance
	_stance_bar.visible = has_stance
	if not has_stance:
		return
	if side.is_defeated:
		_stance_now.text = none_text
		_stance_after.visible = false
		_stance_bar.show_stance(0, side.stance_max)
		_stance_bar.clear_preview()
		return
	_stance_now.text = "%d" % [side.stance_before]
	_stance_after.visible = side.stance_after != side.stance_before
	_stance_after.text = arrow_text + "%d" % [side.stance_after]
	_stance_bar.show_stance(side.stance_before, side.stance_max)
	if side.stance_after != side.stance_before:
		_stance_bar.show_preview(side.stance_after)
	else:
		_stance_bar.clear_preview()


func _joined(now: Label, after: Label) -> String:
	return now.text + (after.text if after.visible else "")
