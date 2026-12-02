# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_panel.gd
# Author:
# Created:  November 5, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name UnitPanel
extends PanelContainer
## The hovered or selected unit: HP, base stats, weapon, Block and Stance, and whether it can't
## gain Block (combat UI plan, question 11 and UI12; Godot_FE FR-UI-3's footer, XP left to P08). A
## default weapon, in hand or stowed, has its [DefaultTag] beside its line; a powder keg shows its
## tier by its name and its blast for the weapon. It draws the [HudViewModel.UnitView] [BattleHud]
## builds for the unit under the cursor, else the selected one; no rules; with none it hides.[br]
## Its Details button is a mouse way to the [UnitDetailPanel] ([signal details_pressed], which
## [BattleScreen] hands on); while the mouse is over the panel ([method is_mouse_over]) [BattleHud]
## keeps it on its unit. It never takes focus, so a click leaves accept with the board. An enemy's
## name is [code]text[/code] with an "Enemy" chip, as [code]danger[/code] text fails contrast. In
## co-op a player unit's owner shows under its name, beside its seat's [SeatSwatch].
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

## The Details button was clicked. [param unit_id]: the unit shown.
signal details_pressed(unit_id: String)

## The HP line: [code]%d[/code] HP now, then its maximum.
@export var hp_format: String = "HP %d / %d"

## The Block and Stance line: [code]%d[/code] Block, then Stance now and after a refresh.
@export var guard_format: String = "Block %d · Stance %d / %d"

## Added to the Block and Stance line while the unit can't gain Block (Haunted's ban), so the
## ban reads in words on keyboard, mouse and pad alike.[br]
## [b]Empty:[/b] the panel doesn't name the ban; the token's mark still shows it.
@export var block_ban_text: String = " · Can't gain Block"

## The weapon line: [code]%s[/code] its name, then [code]%d[/code] damage, Hit and a range text.
@export var weapon_format: String = "%s · Dmg %d · Hit %d · Rng %s"

## The weapon line for a staff: [code]%s[/code] its name and a range text.
@export var staff_format: String = "%s (staff) · Rng %s"

## The weapon line when the Weapon slot is empty.
@export var no_weapon_text: String = "No weapon"

## A powder keg's name line: [code]%s[/code] its name ("Powder Keg", which its sprite keys by),
## then its tier's numeral ([method KegTierMark.numeral_of]). The unit detail's wording.[br]
## [b]Empty:[/b] the name shows alone; the token's mark still shows the tier.
@export var keg_name_format: String = UnitDetailViewModel.KEG_NAME_FORMAT

## A powder keg's line in place of the weapon line: [code]%d[/code] its splash damage
## ([member HudViewModel.UnitView.keg_splash]). The unit detail's wording.[br]
## [b]Empty:[/b] a keg shows the weapon line ([member no_weapon_text]).
@export var keg_blast_format: String = UnitDetailViewModel.KEG_BLAST_FORMAT

## The line under the name once the unit has acted this phase; empty hides it.
@export var acted_text: String = "Has acted"

## The name's colour for player units. Defaults to the [code]block[/code] token (5.01:1 on
## [code]panel[/code]).
@export var player_color: Color = UiTokens.color(UiTokens.BLOCK)

## The name's colour for enemy units; anything else (a breakable) keeps the theme's. Defaults to
## the [code]text[/code] token: the side shows in the chip ([member enemy_chip_text]).
@export var enemy_color: Color = UiTokens.color(UiTokens.TEXT)

## The chip beside an enemy's name, [code]text[/code] on [code]danger_fill[/code] (5.42:1).[br]
## [b]Empty:[/b] no chip; the side shows only in the token on the board.
@export var enemy_chip_text: String = "Enemy"

var _view: HudViewModel.UnitView = null

@onready var _name: Label = %UnitName
@onready var _side_chip: Label = %SideChip
@onready var _owner_row: Control = %OwnerRow
@onready var _owner_swatch: SeatSwatch = %OwnerSwatch
@onready var _owner: Label = %Owner
@onready var _status: Label = %Status
@onready var _hp_bar: ProgressBar = %HpBar
@onready var _hp: Label = %Hp
@onready var _guard: Label = %Guard
@onready var _stats: Label = %Stats
@onready var _weapon: Label = %Weapon
@onready var _weapon_tag: DefaultTag = %WeaponTag
@onready var _gear: Label = %Gear
@onready var _stowed_tag: DefaultTag = %StowedTag
@onready var _details: Button = %DetailsButton


# Follows late Steam names while in the tree, so a panel taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	_details.pressed.connect(_on_details_button_pressed)
	_side_chip.text = enemy_chip_text
	_side_chip.visible = false


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


## Shows [param view]; hides for null.
func show_unit(view: HudViewModel.UnitView) -> void:
	_view = view
	visible = view != null
	if view == null:
		return
	_name.text = view.name
	if view.keg_tier > 0 and not keg_name_format.is_empty():
		_name.text = keg_name_format % [view.name, KegTierMark.numeral_of(view.keg_tier)]
	match view.side:
		CombatFact.CombatSide.PLAYER:
			_name.add_theme_color_override(&"font_color", player_color)
		CombatFact.CombatSide.ENEMY:
			_name.add_theme_color_override(&"font_color", enemy_color)
		_:
			_name.remove_theme_color_override(&"font_color")
	var is_enemy: bool = view.side == CombatFact.CombatSide.ENEMY
	_side_chip.visible = is_enemy and not enemy_chip_text.is_empty()
	_show_owner(view)
	_status.text = acted_text if view.has_acted else ""
	_status.visible = not _status.text.is_empty()
	_hp_bar.max_value = maxf(float(view.max_hp), 1.0)
	_hp_bar.value = float(view.hp)
	_hp.text = hp_format % [view.hp, view.max_hp]
	_guard.text = guard_format % [view.block, view.stance, view.stance_max]
	if not view.can_gain_block:
		_guard.text += block_ban_text
	var stats: PackedStringArray = []
	for i: int in view.stat_names.size():
		stats.append("%s %d" % [view.stat_names[i], view.stat_values[i]])
	# Two rows of three, which fit the HUD column.
	var half: int = ceili(stats.size() / 2.0)
	_stats.text = "%s\n%s" % ["  ".join(stats.slice(0, half)), "  ".join(stats.slice(half))]
	_weapon.text = _weapon_text(view)
	_weapon_tag.visible = view.is_weapon_default and view.keg_tier <= 0
	var gear: PackedStringArray = []
	if not view.stowed_name.is_empty():
		gear.append("Stowed: %s" % [view.stowed_name])
	if not view.pouch_name.is_empty():
		gear.append("Pouch: %s" % [view.pouch_name])
	_gear.text = " · ".join(gear)
	_gear.visible = not gear.is_empty()
	# The Pouch holds one thing, so a stowed weapon is the gear line's only entry.
	_stowed_tag.visible = view.is_stowed_default and not view.stowed_name.is_empty()


## Whether the mouse is over the panel while it shows, so [BattleHud] keeps it on its unit.
func is_mouse_over() -> bool:
	return is_visible_in_tree() and get_global_rect().has_point(get_global_mouse_position())


## Whether the "Enemy" chip shows, for tests.
func is_enemy_chip_shown() -> bool:
	return _side_chip.visible


## Whether the [DefaultTag] shows beside the weapon line, for tests.
func is_weapon_tag_shown() -> bool:
	return _weapon_tag.visible


## Whether the [DefaultTag] shows beside the stowed weapon, for tests.
func is_stowed_tag_shown() -> bool:
	return _stowed_tag.visible


## The owner line as shown ("Player 2's unit"), empty while hidden, for tests.
func get_owner_text() -> String:
	return _owner.text if _owner_row.visible else ""


## The owner line's swatch, for tests.
func get_owner_swatch() -> SeatSwatch:
	return _owner_swatch


## The Details button, for tests and the mouse.
func get_details_button() -> Button:
	return _details


## The view shown; null when none is.
func get_view() -> HudViewModel.UnitView:
	return _view


## Every line shown, for tests: name, status, HP, Block and Stance, stats, weapon, gear.
func get_texts() -> PackedStringArray:
	return PackedStringArray([
		_name.text, _status.text, _hp.text, _guard.text, _stats.text, _weapon.text, _gear.text,
	])


# The owner line in co-op, for a player unit: its owner named for this machine's seat, beside its
# seat's swatch; hidden in solo and for any other side.
func _show_owner(view: HudViewModel.UnitView) -> void:
	var text: String = ""
	if view.side == CombatFact.CombatSide.PLAYER:
		text = CoopViewModel.owner_text(view.seat, CampaignLink.local_coop_seat())
	_owner.text = text
	_owner_swatch.seat = view.seat if not text.is_empty() else -1
	_owner_row.visible = not text.is_empty()


func _weapon_text(view: HudViewModel.UnitView) -> String:
	if view.keg_tier > 0 and not keg_blast_format.is_empty():
		return keg_blast_format % [view.keg_splash]
	if view.weapon_name.is_empty():
		return no_weapon_text
	var reach: String = "%d" % [view.range_max]
	if view.range_min != view.range_max:
		reach = "%d-%d" % [view.range_min, view.range_max]
	if view.is_staff:
		return staff_format % [view.weapon_name, reach]
	return weapon_format % [view.weapon_name, view.weapon_damage, view.weapon_hit, reach]


func _on_details_button_pressed() -> void:
	if _view != null:
		details_pressed.emit(_view.unit_id)


# Steam reported a name late: the owner line again.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if _view != null:
		_show_owner(_view)

