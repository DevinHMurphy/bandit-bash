# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_info.gd
# Author:
# Created:  November 6, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name UnitInfo
extends Control
## One unit's bars, numbers and icons on the screen-space [UnitInfoLayer] (MapUnits7): its
## [UnitBand] in its seat's or side's colour with the [ProfileMark]'s tab look in its tab (the
## circle in the same colour, the held weapon's profile icon on it), the HP number and
## the shared [HpBar] (Block after HP) on the band, its [StancePips] under the bar and its
## [ModifierRow] below the tile, its [BlockBadge] shield and [BlockBanMark] above the band, the
## badge column top left (a marked enemy's crown, an [EliteMark], the objective tile it stands
## on), a forecast defeat's [DefeatMark], the range-tracked icon, a keg's [FuseBadge] and
## [KegTierMark], and while shown its [ItemSlots] down the left (RF-074).[br]
## Its origin is the unit's centre on screen, in screen pixels around a tile about 64 px wide.
## [UnitToken] gives it each value as the facts play; this only draws them.[br]
## [b]The pips and the modifier row[/b] are children of the HP bar, anchored along its bottom
## edge, so both span the bar's width however it is sized or moved.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

# ASSUMPTION: the band shows the current HP alone, before the bar (MapUnits7), not "14/22".
@onready var _hp_bar: HpBar = %HpBar
@onready var _stance_pips: StancePips = %StancePips
# ASSUMPTION: the scene leaves 2 units between the pips and the row (no basis); its icons' 16-unit
# circles then reach 23 units below the bar.
@onready var _modifier_row: ModifierRow = %ModifierRow
@onready var _block_badge: BlockBadge = %BlockBadge
@onready var _block_ban: BlockBanMark = %BlockBanMark
@onready var _range_icon: Control = %RangeTrackedIcon
@onready var _fuse_badge: FuseBadge = %FuseBadge
# A keg (the fuse's owner) is never prefixed nor marked, so the column shares the fuse's corner.
# ASSUMPTION: three badges at once (crown, elite, objective) run down onto the profile tab; no map
# marks an elite leader on an objective tile. A keg is never marked, so the column shares the top
# left with its tier mark (P24 198).
@onready var _badge_column: VBoxContainer = %BadgeColumn
@onready var _leader_badge: BadgeGlyph = %LeaderBadge
@onready var _elite_mark: EliteMark = %EliteMark
@onready var _objective_badge: BadgeGlyph = %ObjectiveBadge
@onready var _band: UnitBand = %UnitBand
# ASSUMPTION: (P24 468) the tab's circle is 10.5 across, MapUnits7's share of its tab (9 of 12) of
# the tab's 14-unit height; the tab is 16 wide, so it centres with room either side.
@onready var _profile_mark: ProfileMark = %ProfileMark
@onready var _keg_tier_mark: KegTierMark = %KegTierMark
# The slots' size and place have no basis: 12-unit squares 1 apart, x -46 to -34 and
# y -28 to 10, clear of the band and its tab; the column lies over the left neighbour's tile.
@onready var _item_slots: ItemSlots = %ItemSlots
@onready var _defeat_mark: DefeatMark = %DefeatMark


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


## Flashes the HP bar from the HP shown to [param after] HP and the Block to [param after_block]
## (-1: whole), the open forecast's ([method HpBar.show_preview]); a defeat shows the
## [DefeatMark] too.
func show_hp_preview(after: int, after_block: int = -1) -> void:
	_hp_bar.show_preview(after, after_block)
	_defeat_mark.show_defeat(_hp_bar.is_defeat())


## Flashes no HP.
func clear_hp_preview() -> void:
	_hp_bar.clear_preview()
	_defeat_mark.show_defeat(false)


## Dims and flashes the pips the open forecast would break, down to [param after] Stance.
func show_stance_preview(after: int) -> void:
	_stance_pips.show_preview(after)


## Dims and flashes no pip.
func clear_stance_preview() -> void:
	_stance_pips.clear_preview()


## Shows [param amount] Block on the bar, after the HP, and its count on the shield badge.
func show_block(amount: int) -> void:
	_block_badge.show_block(amount)
	_hp_bar.show_block(amount)


## Pulses in purple the HP the darkness takes when it next hurts the unit, down to [param after]
## ([method HpBar.show_darkness]); Block stays whole.
func show_darkness(after: int) -> void:
	_hp_bar.show_darkness(after)


## Shows no darkness: it won't hurt the unit next.
func clear_darkness() -> void:
	_hp_bar.clear_darkness()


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


## Shows [param side] with no seat: the band, the tab's circle and the HP fill take the side's
## colour; a unit on neither side shows no tab icon.
func show_side(side: CombatFact.CombatSide) -> void:
	show_owner(side, -1)


## Shows [param side] and [param seat]: the band's edge, the tab's circle and the HP fill in the
## seat's colour, else the side's ([method UnitBand.show_owner], [method ProfileMark.show_owner]).
func show_owner(side: CombatFact.CombatSide, seat: int) -> void:
	_profile_mark.show_owner(side, seat)
	_band.show_owner(side, seat)
	if side == CombatFact.CombatSide.ENEMY:
		_hp_bar.show_fill(UiTokens.combat_color(UiTokens.COMBAT_ENEMY))
	elif side == CombatFact.CombatSide.PLAYER:
		_hp_bar.show_fill(
				UiTokens.combat_seat_color(seat) if seat >= 0
				else UiTokens.combat_color(UiTokens.COMBAT_ALLY)
		)
	else:
		# ASSUMPTION: a breakable on neither side fills in muted grey; no board draws one (P24 225).
		_hp_bar.show_fill(UiTokens.combat_color(UiTokens.COMBAT_TEXT_MUTED))


## Dims the band's edge and the tab's circle to gray while [param is_dimmed]: the unit is spent
## in its side's phase.
func set_dimmed(is_dimmed: bool) -> void:
	_band.set_dimmed(is_dimmed)
	_profile_mark.set_dimmed(is_dimmed)


## Shows the crown badge while [param is_marked]: the objective's leader or boss, on a boss's dark
## red fill for [constant LeaderMark.BOSS], else the leader's.
func show_leader(is_marked: bool, style: LeaderMark.Style) -> void:
	_leader_badge.fill_token = (
			UiTokens.TILE_BOSS_BADGE if style == LeaderMark.Style.BOSS
			else UiTokens.TILE_LEADER_BADGE
	)
	_leader_badge.visible = is_marked


## Shows [param mark], the objective tile the unit stands on, in the badge column; null hides it.
func show_objective_mark(mark: ObjectiveTileMark) -> void:
	_objective_badge.visible = mark != null
	if mark == null:
		return
	_objective_badge.show_glyph(ObjectiveTileMark.GLYPHS[mark.kind],
			ObjectiveTileMark.COLOR_TOKENS[mark.kind])
	_objective_badge.is_struck = mark.is_struck()


## Shows [param profile], the held weapon's, as the [ProfileMark]'s icon; None has no icon, and
## the band no tab.
func show_profile(profile: WeaponProfile.Profile) -> void:
	_profile_mark.show_profile(profile)
	_band.show_tab(profile != WeaponProfile.Profile.NONE)


## The band.
func get_band() -> UnitBand:
	return _band


## The crown badge.
func get_leader_badge() -> BadgeGlyph:
	return _leader_badge


## The objective tile's badge.
func get_objective_badge() -> BadgeGlyph:
	return _objective_badge


## The badge column.
func get_badge_column() -> VBoxContainer:
	return _badge_column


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


## The forecast defeat's mark.
func get_defeat_mark() -> DefeatMark:
	return _defeat_mark


## Whether the range-tracked icon shows.
func is_range_icon_shown() -> bool:
	return _range_icon.visible


## Whether the [BlockBanMark] shows.
func is_block_ban_shown() -> bool:
	return _block_ban.is_shown()
