# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_recap_row.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name UnitRecapRow
extends Button
## One unit's card in the victory's battle report, as the Victory board draws it: its sprite, name,
## the Standout or Fallen tag, its level, its battle stats, its HP now on the shared [HpBar] (HP
## alone: Block exists only in battle), a [RecapHealLine] per heirloom that healed it after the
## combat, and its [XpBar] with the XP earned; the XP's parts are its tooltip. As the bar reaches a
## level the level turns into a "Level N" chip and the gains line lists what each level gave, each
## stat's growth % beside its points ([method CombatResultsModel.gains_text]).[br]
## A flat [Button] over an inset panel, so it takes focus (the theme's ring) and the report's
## scroll follows a pad; pressing it does nothing. Its height follows its content. A fallen unit
## has no HP, XP or gains, and its name is muted. A report saved before battle stats shows "—".
##
## @tutorial(UL5 plan): docs/plans/2026-11-19-ul5-victory-sequence.md

## The fill reached [param level] on this card's bar: its chip and gains now show it.
signal level_reached(level: int)

## What the stats read when the report has none.
const NO_STATS: String = "Kills — · Dealt — · Taken — · Healed —"

const HEAL_LINE_SCENE: PackedScene = preload("res://ui/campaign/victory/recap_heal_line.tscn")

## The unit sprites by unit type. [b]Unset:[/b] the sprite slot stays empty.
@export var sprites: UnitSpriteTable = null

var _line: CombatResultsModel.XpLine = null
var _level_ups: Array[CombatResultsModel.LevelUpLine] = []
# The highest level the card shows as reached this combat; 0 while none is.
var _reached: int = 0

@onready var _content: MarginContainer = %Content
@onready var _sprite: TextureRect = %Sprite
@onready var _name_label: Label = %Name
@onready var _tag_label: Label = %Tag
@onready var _level_label: Label = %Level
@onready var _stats_label: Label = %Stats
@onready var _hp_row: HBoxContainer = %HpRow
@onready var _hp_label: Label = %HpLabel
@onready var _hp_bar: HpBar = %HpBar
@onready var _heals: VBoxContainer = %Heals
@onready var _gains_label: Label = %Gains
@onready var _xp_row: HBoxContainer = %XpRow
@onready var _xp_label: Label = %Xp
@onready var _xp_bar: XpBar = %XpBar


func _ready() -> void:
	_content.minimum_size_changed.connect(_fit)
	_xp_bar.level_reached.connect(_on_xp_bar_level_reached)
	_fit()


## Shows [param line], its bar still at the XP it has now and its level as before any level-up;
## [param per_level] is XP per level. [param level_ups] are this unit's level-ups, in the order
## reached: the bar's fill, or [method show_reached], shows them.
func show_line(
		line: CombatResultsModel.XpLine,
		per_level: int,
		level_ups: Array[CombatResultsModel.LevelUpLine] = [],
) -> void:
	_line = line
	_level_ups = level_ups
	_sprite.texture = sprites.sprite_for(line.unit_type_id) if sprites != null else null
	_name_label.text = line.name
	_name_label.theme_type_variation = &"MutedLabel" if line.is_fallen else &"CardNameLabel"
	var is_standout: bool = line.award != null and line.award.is_standout
	_tag_label.text = "Fallen" if line.is_fallen else ("Standout" if is_standout else "")
	_tag_label.theme_type_variation = &"MutedLabel" if line.is_fallen else &"TagLabel"
	_tag_label.visible = not _tag_label.text.is_empty()
	_stats_label.text = stats_text(line.stats)
	# HP after the combat on the shared HpBar, no Block; none when fallen (P24 440).
	_hp_row.visible = not line.is_fallen and line.max_hp > 0
	if _hp_row.visible:
		_hp_label.text = hp_text(line.hp, line.max_hp)
		_hp_bar.show_hp(line.hp, line.max_hp)
	_show_heals(line.heals)
	_xp_row.visible = line.award != null
	# ASSUMPTION: (P24 652) the XP's parts in the card's tooltip; the board draws only "+N XP".
	tooltip_text = xp_text(line.award) if line.award != null else ""
	if line.award != null:
		_xp_label.text = gain_text(line.award)
		_xp_bar.show_still(line.level, line.xp, per_level)
	_show_reached(0)


## Readies the bar's fill from the XP before the combat, no level yet reached; false for a card
## with no bar.
func prepare_fill(per_level: int) -> bool:
	if _line == null or _line.award == null:
		return false
	_xp_bar.prepare(_line.level_before, _line.xp_before, _line.award.total, per_level)
	_show_reached(0)
	return true


## Shows every level-up reached at once, still, as after the fill: a resumed sequence's report.
func show_reached() -> void:
	if _line != null:
		_show_reached(_line.level if not _level_ups.is_empty() else 0)


## Pulses each heal line's heirloom icon once; nothing for a card with none.
func pulse_heals() -> void:
	for heal: RecapHealLine in get_heal_lines():
		heal.pulse()


## The level label, which turns into the "Level N" chip once a level is reached: what pops.
func get_level_chip() -> Label:
	return _level_label


## The level shown, such as [code]Lv 2[/code] or the chip's [code]Level 3[/code], for tests.
func get_level_text() -> String:
	return _level_label.text


## Whether the level shows as reached this combat (the chip), for tests.
func is_level_reached() -> bool:
	return _reached > 0


## The gains line ("Level 3: MGT +1 (45%), SPD +1 (30%)", each growth beside its points where
## the unit has one); empty while hidden, for tests.
func get_gains_text() -> String:
	return _gains_label.text if _gains_label.visible else ""


## The card's HP bar, hidden for a fallen unit.
func get_hp_bar() -> HpBar:
	return _hp_bar


## The HP line ("HP 18 / 25"); empty while hidden, for tests.
func get_hp_text() -> String:
	return _hp_label.text if _hp_row.visible else ""


## The card's bar.
func get_xp_bar() -> XpBar:
	return _xp_bar


## Whether the XP bar and its gain show: false for a fallen unit.
func is_xp_shown() -> bool:
	return _xp_row.visible


## The XP gain beside the bar ("+40 XP"); empty while hidden, for tests.
func get_xp_text() -> String:
	return _xp_label.text if _xp_row.visible else ""


## The sprite shown; null when the table has none for the unit's type.
func get_sprite() -> Texture2D:
	return _sprite.texture


## The heal lines shown, one per heirloom in the order owned.
func get_heal_lines() -> Array[RecapHealLine]:
	var lines: Array[RecapHealLine] = []
	for child: Node in _heals.get_children():
		if child is RecapHealLine and not child.is_queued_for_deletion():
			lines.append(child as RecapHealLine)
	return lines


## Each heal line's text, in order, for tests.
func get_heal_texts() -> PackedStringArray:
	var texts: PackedStringArray = []
	for heal: RecapHealLine in get_heal_lines():
		texts.append(heal.get_text())
	return texts


## The line shown; null before [method show_line].
func get_line() -> CombatResultsModel.XpLine:
	return _line


## The stats line, for tests.
func get_stats_text() -> String:
	return _stats_label.text


## The tag shown ("Standout", "Fallen"), empty for none, for tests.
func get_tag_text() -> String:
	return _tag_label.text if _tag_label.visible else ""


# The button sizes to its content, which it doesn't lay out itself.
func _fit() -> void:
	custom_minimum_size = Vector2(0.0, _content.get_combined_minimum_size().y)


# Shows level reached as this combat's highest (0: none yet): before any, the muted "Lv N" at the
# level the bar shows (a fallen unit's own); after, the "Level N" chip and the gains of every
# level-up up to it.
func _show_reached(level: int) -> void:
	_reached = level
	var shown: int = level
	if level <= 0 and _line != null:
		shown = _xp_bar.get_shown_level() if _line.award != null else _line.level
	_level_label.text = ("Level %d" if level > 0 else "Lv %d") % [shown]
	# The reached level as the theme's chip; the board draws no level-up (P24 651).
	_level_label.theme_type_variation = &"ChipLabel" if level > 0 else &"MutedLabel"
	var gains: PackedStringArray = []
	for leveled: CombatResultsModel.LevelUpLine in _level_ups:
		if leveled.level <= level:
			gains.append("Level %d: %s" % [leveled.level, leveled.gains])
	_gains_label.text = " · ".join(gains)
	_gains_label.visible = not gains.is_empty()


# A heal line per entry of heals in place of those shown; the box hides with none.
func _show_heals(heals: Array[CombatResultsModel.HealLine]) -> void:
	for child: Node in _heals.get_children():
		_heals.remove_child(child)
		child.queue_free()
	for heal: CombatResultsModel.HealLine in heals:
		var shown: RecapHealLine = HEAL_LINE_SCENE.instantiate()
		_heals.add_child(shown)
		shown.show_heal(heal, CombatResultsModel.heal_text(heal))
	_heals.visible = not heals.is_empty()


func _on_xp_bar_level_reached(level: int) -> void:
	_show_reached(level)
	level_reached.emit(level)


## [param stats] (indexed by [enum BattleStats.Stat]) as the card reads them; [constant NO_STATS]
## when empty.
static func stats_text(stats: PackedInt32Array) -> String:
	if stats.size() < BattleStats.STAT_IDS.size():
		return NO_STATS
	# ASSUMPTION: (P24 653) the board's short words, with Healed, which the game also counts.
	return "Kills %d · Dealt %d · Taken %d · Healed %d" % [
		stats[BattleStats.Stat.KILLS], stats[BattleStats.Stat.DAMAGE_DEALT],
		stats[BattleStats.Stat.DAMAGE_TAKEN], stats[BattleStats.Stat.HEALED],
	]


## [param hp] of [param max_hp] as the card reads it, as the army view does:
## [code]HP 18 / 25[/code].
static func hp_text(hp: int, max_hp: int) -> String:
	return "HP %d / %d" % [hp, max_hp]


## [param award]'s total as the card shows it beside the bar: [code]+23 XP[/code].
static func gain_text(award: XpAward) -> String:
	return "+%d XP" % [award.total]


## [param award] in parts, the card's tooltip: [code]+23 XP: shared 15 · personal 3 · Standout 5
## [/code], the Standout part only for the Standout, and the unit's own percent when it isn't 100.
static func xp_text(award: XpAward) -> String:
	var parts: PackedStringArray = ["shared %d" % [award.shared], "personal %d" % [award.personal]]
	if award.is_standout:
		parts.append("Standout %d" % [award.standout])
	if award.percent != 100:
		parts.append("×%d%%" % [award.percent])
	return "%s: %s" % [gain_text(award), " · ".join(parts)]
