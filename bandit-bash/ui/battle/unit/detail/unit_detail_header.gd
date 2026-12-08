# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_detail_header.gd
# Author:
# Created:  November 7, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name UnitDetailHeader
extends VBoxContainer
## The top of the [UnitDetailPanel] (CUnitDetail6): the sprite in its side's frame, the name in its
## side's colour with its chips (Extended details, the prefix, Enemy) and summary (type, side, in
## co-op the owner, commander, level, acted); HP on the shared [HpBar] with the Block shield and
## count beside it, or the ban mark ([BlockBanMark]) and its words while the unit can't gain
## Block, in one fixed slot so the numbers line up; HP growth; Stance on the shared [StanceBar]
## ("Stance 3 / 2 · 1 over" past its maximum); a player unit's XP ([DetailProgress]); then
## Previous (LB, Q), its place, Next (RB, E) and Close (B, Esc), each naming its key.[br]
## It only reports presses ([signal step_pressed], [signal close_pressed]). Previous and Next
## never take focus; keys and pads step with target_prev and target_next, which [BattleController]
## reads. Holds no rules.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## Previous ([param forward] false) or Next (true) was clicked.
signal step_pressed(forward: bool)

## Close was clicked or accepted.
signal close_pressed()

## The unit sprites by unit type, as the board's tokens draw them.[br]
## [b]Unset:[/b] no sprite shows.
@export var sprites: UnitSpriteTable = null

## The line beside the name: [code]%s[/code] the unit type, then its side.
@export var summary_format: String = "%s · %s"

## Added to the summary for its army's commander.[br]
## [b]Empty:[/b] commanders aren't called out.
@export var commander_text: String = "Commander"

## Added to the summary once the unit has acted this phase.[br]
## [b]Empty:[/b] it isn't called out.
@export var acted_text: String = "Has acted"

## Added to an enemy's summary: [code]%d[/code] its level. A player unit's level shows with its
## XP instead. [b]Empty:[/b] an enemy's level isn't shown.
@export var enemy_level_format: String = "Lv %d"

## The chip after an enemy's name, as the HUD unit panel's.[br]
## [b]Empty:[/b] no chip; the name's colour still shows the side.
@export var enemy_chip_text: String = "Enemy"

## The chip after the name while Item and trait details are Extended (P24 209).[br]
## [b]Empty:[/b] no chip.
@export var extended_chip_text: String = "Extended details"

## The HP value after the bar: [code]%d[/code] HP now, then its maximum.
@export var hp_format: String = "%d / %d"

## The HP growth after the HP value: [code]%d[/code] the growth in percent. Hidden for an enemy
## and with no run record.
@export var hp_growth_format: String = "HP growth %d%%"

## The Stance value after its bar: [code]%d[/code] Stance now, then after a refresh.
@export var stance_format: String = "Stance %d / %d"

## Added to the Stance value past its maximum (Triage, Command): [code]%d[/code] the points over.
@export var stance_over_format: String = " · %d over"

## The words after the HP value while the unit can't gain Block (Haunted's ban), as the HUD unit
## panel names it. [b]Empty:[/b] only the mark shows the ban.
@export var block_ban_text: String = "Can't gain Block"

## The place among its side's units: [code]%d[/code] its place from 1, then how many.
@export var place_format: String = "%d of %d"

var _summary_text: String = ""

# The view last drawn, so a name Steam reports late redraws the owner in the summary.
var _view: UnitDetailViewModel = null

@onready var _sprite_frame: PanelContainer = %SpriteFrame
@onready var _sprite: TextureRect = %Sprite
@onready var _name: Label = %UnitName
@onready var _extended_chip: Control = %ExtendedChip
@onready var _extended_text: Label = %ExtendedText
@onready var _prefix_chip: Control = %PrefixChip
@onready var _prefix_text: Label = %PrefixText
@onready var _enemy_chip: Label = %EnemyChip
@onready var _summary: Label = %Summary
@onready var _hp_bar: HpBar = %HpBar
@onready var _block_badge: BlockBadge = %BlockBadge
@onready var _ban_mark: BlockBanMark = %BanMark
@onready var _hp: Label = %Hp
@onready var _hp_growth: Label = %HpGrowth
@onready var _ban_text: Label = %BanText
@onready var _stance_bar: StanceBar = %StanceBar
@onready var _stance: Label = %Stance
@onready var _progress: DetailProgress = %Progress
@onready var _previous: DetailKeyButton = %PreviousButton
@onready var _place: Label = %Place
@onready var _next: DetailKeyButton = %NextButton
@onready var _close: DetailKeyButton = %CloseButton


# Follows late Steam names while in the tree, so a header taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	_previous.pressed.connect(_on_previous_button_pressed)
	_next.pressed.connect(_on_next_button_pressed)
	_close.pressed.connect(_on_close_button_pressed)
	_extended_text.text = extended_chip_text
	_enemy_chip.text = enemy_chip_text


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


## Draws [param view]'s header; [param is_extended] shows the Extended details chip.
func show_header(view: UnitDetailViewModel, is_extended: bool = false) -> void:
	if view == null:
		return
	_view = view
	var is_player: bool = view.side == CombatFact.CombatSide.PLAYER
	var is_enemy: bool = view.side == CombatFact.CombatSide.ENEMY
	var texture: Texture2D = sprites.sprite_for(view.type_id) if sprites != null else null
	_sprite.texture = texture
	_sprite.visible = texture != null
	_sprite_frame.theme_type_variation = &"UnitPanelEnemy" if is_enemy else &"UnitSpriteFrame"
	_name.text = view.name
	_name.theme_type_variation = (
			&"DetailNameAlly" if is_player else &"DetailNameEnemy" if is_enemy else &"DetailName"
	)
	# ASSUMPTION: (P24 412) no Leader chip: the game marks a commander in the summary line.
	_extended_chip.visible = is_extended and not extended_chip_text.is_empty()
	_prefix_text.text = view.prefix_name
	_prefix_chip.visible = not view.prefix_name.is_empty()
	_enemy_chip.visible = is_enemy and not enemy_chip_text.is_empty()
	_summary_text = _summary_of(view)
	_summary.text = _summary_text
	_show_vitals(view)
	_progress.show_progress(view.level, view.xp, view.xp_per_level)
	_place.text = place_format % [view.place + 1, view.side_count]
	var can_step: bool = view.side_count > 1
	_previous.disabled = not can_step
	_next.disabled = not can_step


## Hands [param bar] to the key buttons, so their chips show the keys of the device in use.
func set_hints(bar: ControlHintBar) -> void:
	for button: DetailKeyButton in [_previous, _next, _close]:
		button.hints = bar


## The Close button, which holds focus while the panel is open.
func get_close_button() -> Button:
	return _close


## The Previous and Next buttons, for tests that press them.
func get_step_buttons() -> Array[Button]:
	return [_previous, _next]


## The HP bar, for tests.
func get_hp_bar() -> HpBar:
	return _hp_bar


## The Stance bar, for tests.
func get_stance_bar() -> StanceBar:
	return _stance_bar


## The Block shield, for tests.
func get_block_badge() -> BlockBadge:
	return _block_badge


## The ban mark beside the HP bar, for tests.
func get_ban_mark() -> BlockBanMark:
	return _ban_mark


## Its lines as shown, for tests: name, summary, HP, Block ("" while the shield hides), Stance,
## HP growth ("" while hidden), level, XP, place, the ban's words ("" while hidden).
func get_texts() -> PackedStringArray:
	var progress: PackedStringArray = _progress.get_texts()
	return PackedStringArray([
		_name.text, _summary_text, _hp.text,
		_block_badge.get_text() if _block_badge.visible else "", _stance.text,
		_hp_growth.text if _hp_growth.visible else "", progress[0], progress[1], _place.text,
		_ban_text.text if _ban_text.visible else "",
	])


func _summary_of(view: UnitDetailViewModel) -> String:
	var summary: String = summary_format % [
		view.type_name, (CombatFact.CombatSide.find_key(view.side) as String).capitalize(),
	]
	if view.side == CombatFact.CombatSide.PLAYER:
		var seat: int = CampaignLink.local_coop_seat()
		var owner_line: String = CoopViewModel.owner_text(view.seat, seat)
		if not owner_line.is_empty():
			summary += " · " + owner_line
	if view.is_commander and not commander_text.is_empty():
		summary += " · " + commander_text
	if view.side == CombatFact.CombatSide.ENEMY and not enemy_level_format.is_empty():
		summary += " · " + enemy_level_format % [view.level]
	if view.has_acted and not acted_text.is_empty():
		summary += " · " + acted_text
	return summary


# HP on the shared bar with the shield or the ban mark beside it, then Stance on its bar.
func _show_vitals(view: UnitDetailViewModel) -> void:
	_hp_bar.show_fill(_fill_of(view))
	_hp_bar.show_hp(view.hp, view.max_hp)
	_hp_bar.show_block(view.block)
	_block_badge.show_block(view.block)
	# The ban takes the shield's place; a unit holding Block when banned shows its count.
	_ban_mark.show_ban(not view.can_gain_block and view.block <= 0)
	_hp.text = hp_format % [view.hp, view.max_hp]
	_hp_growth.text = hp_growth_format % [view.hp_growth] if view.hp_growth >= 0 else ""
	_hp_growth.visible = view.hp_growth >= 0
	_ban_text.text = block_ban_text
	_ban_text.visible = not view.can_gain_block and not block_ban_text.is_empty()
	_stance_bar.show_stance(view.stance, view.stance_max)
	_stance.text = stance_format % [view.stance, view.stance_max]
	if view.stance > view.stance_max and not stance_over_format.is_empty():
		_stance.text += stance_over_format % [view.stance - view.stance_max]


# The HP fill by side, as the HUD unit panel's: a seat's colour, the enemy's, else muted.
func _fill_of(view: UnitDetailViewModel) -> Color:
	match view.side:
		CombatFact.CombatSide.PLAYER:
			return (
					UiTokens.combat_seat_color(view.seat) if view.seat >= 0
					else UiTokens.combat_color(UiTokens.COMBAT_ALLY)
			)
		CombatFact.CombatSide.ENEMY:
			return UiTokens.combat_color(UiTokens.COMBAT_ENEMY)
	return UiTokens.combat_color(UiTokens.COMBAT_TEXT_MUTED)


func _on_previous_button_pressed() -> void:
	step_pressed.emit(false)


func _on_next_button_pressed() -> void:
	step_pressed.emit(true)


func _on_close_button_pressed() -> void:
	close_pressed.emit()


# Steam reported a name late: the header again, for the owner in its summary.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if _view != null:
		show_header(_view, _extended_chip.visible)
