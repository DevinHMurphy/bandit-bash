# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_info.gd
# Author:
# Created:  November 6, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name UnitInfo
extends Control
## One unit's bars, numbers and icons on the screen-space [UnitInfoLayer]: its [HpBar] with the HP
## inside and its [ProfileMark] at the end, its [StancePips], [ModifierRow], [BlockBadge] and
## [BlockBanMark], the range-tracked icon (UI12), a lit keg's [FuseBadge] or an elite's [EliteMark]
## in that corner, a keg's [KegTierMark], and while shown its [ItemSlots] down the left (RF-074).
##
## Its origin is the unit's centre on screen, in screen pixels around a tile about 59 px wide.
## [UnitToken] gives it each value as the facts play, [UnitInfoLayer] its slots; this only draws
## them. The layer places it over its token as the camera or the token moves.[br]
## [b]The pips and the modifier row[/b] are children of the HP bar, anchored along its bottom
## edge, the row just under the pips, so both span the bar's width however it is sized or moved.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

@onready var _hp_bar: HpBar = %HpBar
@onready var _stance_pips: StancePips = %StancePips
# ASSUMPTION: the scene leaves 2 units between the pips and the row (no basis); its icons' 16-unit
# circles then reach 23 units below the bar.
@onready var _modifier_row: ModifierRow = %ModifierRow
@onready var _block_badge: BlockBadge = %BlockBadge
@onready var _block_ban: BlockBanMark = %BlockBanMark
@onready var _range_icon: Control = %RangeTrackedIcon
@onready var _fuse_badge: FuseBadge = %FuseBadge
# A keg (the fuse's owner) is never prefixed, so the elite mark shares the fuse's corner.
@onready var _elite_mark: EliteMark = %EliteMark
@onready var _profile_mark: ProfileMark = %ProfileMark
@onready var _keg_tier_mark: KegTierMark = %KegTierMark
# ASSUMPTION: the slots' size and place have no basis: 12-unit squares 1 apart, x -40 to -28 and
# y -28 to 10, clear of the Block badge, ban mark, range icon and profile mark; about 10 units of
# the column lie over the left neighbour's tile, under an elite's crown or a keg's fuse there.
@onready var _item_slots: ItemSlots = %ItemSlots


## Shows [param current] HP of [param maximum] on the bar and in its number.
func show_hp(current: int, maximum: int) -> void:
	_hp_bar.show_hp(current, maximum)


## Shows [param current] Stance of [param maximum] on the pips; returns their change tween on a
## drop, paused for the caller to step, else null ([method StancePips.show_stance]).
func show_stance(current: int, maximum: int) -> Tween:
	return _stance_pips.show_stance(current, maximum)


## Shows [param views], the unit's active modifiers, on the [ModifierRow]; none hides it.
func show_modifiers(views: Array[ModifierViewModel]) -> void:
	_modifier_row.show_modifiers(views)


## Shows [param views], the unit's three inventory slots, on its [ItemSlots] (only while
## [method set_items_shown] shows them).
func show_items(views: Array[ItemSlotViewModel]) -> void:
	_item_slots.show_slots(views)


## Shows the [ItemSlots] while [param is_shown] (the "Show inventory on units" setting); off, the
## info is as it was without them.
func set_items_shown(is_shown: bool) -> void:
	_item_slots.visible = is_shown


## Flashes the HP bar from the HP shown to [param after] HP, the open forecast's
## ([method HpBar.show_preview]).
func show_hp_preview(after: int) -> void:
	_hp_bar.show_preview(after)


## Flashes no HP.
func clear_hp_preview() -> void:
	_hp_bar.clear_preview()


## Dims and flashes the pips the open forecast would break, down to [param after] Stance.
func show_stance_preview(after: int) -> void:
	_stance_pips.show_preview(after)


## Dims and flashes no pip.
func clear_stance_preview() -> void:
	_stance_pips.clear_preview()


## Shows [param amount] Block on the badge.
func show_block(amount: int) -> void:
	_block_badge.show_block(amount)


## Shows the [BlockBanMark] while [param is_banned]: the unit can't gain Block.
func show_block_ban(is_banned: bool) -> void:
	_block_ban.show_ban(is_banned)


## Shows or hides the range-tracked icon.
func show_range_tracked(is_tracked: bool) -> void:
	_range_icon.visible = is_tracked


## Shows a lit keg's [param fuse] on the [FuseBadge]; below 0 hides it.
func show_fuse(fuse: int) -> void:
	_fuse_badge.show_fuse(fuse)


## Shows a powder keg's [param tier] on the [KegTierMark]; 0 or below hides it.
func show_keg_tier(tier: int) -> void:
	_keg_tier_mark.show_tier(tier)


## Shows the [EliteMark] while [param is_elite]: an enemy with a prefix.
func show_elite(is_elite: bool) -> void:
	_elite_mark.show_elite(is_elite)


## Shows [param side]'s style on the [ProfileMark] at the HP bar's end: filled for the player
## side, hollow for the enemy, nothing for neither.
func show_side(side: CombatFact.CombatSide) -> void:
	_profile_mark.show_side(side)


## Shows [param profile], the held weapon's, as the [ProfileMark]'s shape.
func show_profile(profile: WeaponTriangle.Profile) -> void:
	_profile_mark.show_profile(profile)


## The fuse badge.
func get_fuse_badge() -> FuseBadge:
	return _fuse_badge


## The keg tier mark.
func get_keg_tier_mark() -> KegTierMark:
	return _keg_tier_mark


## The elite mark.
func get_elite_mark() -> EliteMark:
	return _elite_mark


## The profile mark.
func get_profile_mark() -> ProfileMark:
	return _profile_mark


## The HP bar.
func get_hp_bar() -> HpBar:
	return _hp_bar


## The Stance pips.
func get_stance_pips() -> StancePips:
	return _stance_pips


## The modifier row.
func get_modifier_row() -> ModifierRow:
	return _modifier_row


## The inventory slots.
func get_item_slots() -> ItemSlots:
	return _item_slots


## The Block badge.
func get_block_badge() -> BlockBadge:
	return _block_badge


## Whether the range-tracked icon shows.
func is_range_icon_shown() -> bool:
	return _range_icon.visible


## Whether the [BlockBanMark] shows.
func is_block_ban_shown() -> bool:
	return _block_ban.is_shown()
