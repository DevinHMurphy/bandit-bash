# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     map_token_cases.gd
# Author:
# Created:  December 5, 2026
# Modified: December 6, 2026
# ==============================================================================

extends RefCounted
## The map tokens' restyle for the ui/board suite (MapUnits7, MapUnits7Detailed,
## MapUnits7Stripes): each unit's band in its seat's or side's colour, dimmed with its token only
## when spent in its own side's phase (an enemy never in the player's phase, a unit with a move
## left never); every mark on the info shown and hidden in turn; the leader's, the boss's and the
## elite's marks told apart; and the darkness's next hurt striped on the HP only, Block whole, in
## both Block styles, on the bar alone and through the board on a flooded tile. Boards are the
## M1 battle's ([BattleViewCases]); no autoload is named or needed.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")
const BAR_SCENE: PackedScene = preload("res://ui/battle/unit/hp_bar.tscn")

# Any fixed seed: no case compares golden numbers.
const SEED: int = 0x07E4E5

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

var _check: Callable
var _root: Node = null
var _map: CombatMapDefinition = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where boards are added, so their nodes are in the tree.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_map = load(M1_DEFINITION) as CombatMapDefinition
	if _map == null:
		_check.call("map tokens: the M1 map definition loads", false, M1_DEFINITION)
		return
	_test_band_and_greying()
	_test_marks()
	_test_leader_boss_elite()
	_test_darkness_bar()
	_test_darkness_board()


# The band's edge is the seat's colour for a player unit, the enemy hue for an enemy; a unit is
# grayed and its band dimmed only when spent in its own side's phase: never an enemy in the player
# phase, never a unit with its second move left.
func _test_band_and_greying() -> void:
	var board: BattleViewCases.Board = _board("band: the M1 battle begins")
	if board == null:
		return
	var player: UnitToken = board.view.token_of(board.session.state.units_of(PLAYER)[0])
	var enemy: UnitToken = board.view.token_of(board.session.state.units_of(ENEMY)[0])
	var band: UnitBand = player.info.get_band()
	var enemy_band: UnitBand = enemy.info.get_band()
	_check.call("band: a player unit's edge is its seat's colour, an enemy's the enemy hue", (
			player.seat >= 0
			and band.drawn_edge() == UiTokens.combat_seat_color(player.seat)
			and enemy_band.drawn_edge() == UiTokens.combat_color(UiTokens.COMBAT_ENEMY)
	), "%s seat %d, %s" % [band.drawn_edge(), player.seat, enemy_band.drawn_edge()])

	var fresh: bool = player.is_grayed() or band.is_dimmed() or enemy.is_grayed()
	player.show_phase(true)
	player.show_turn(true, true)
	var move_left: bool = player.is_grayed() or band.is_dimmed()
	player.show_turn(true, false)
	var spent: bool = (
			player.is_grayed() and band.is_dimmed()
			and band.drawn_edge() == UiTokens.combat_color(band.dimmed_edge_token)
	)
	player.show_phase(false)
	var other_phase: bool = player.is_grayed() or band.is_dimmed()
	enemy.show_phase(false)
	enemy.show_turn(true, false)
	var enemy_in_player_phase: bool = enemy.is_grayed() or enemy_band.is_dimmed()
	enemy.show_phase(true)
	var enemy_own_phase: bool = enemy.is_grayed() and enemy_band.is_dimmed()
	_check.call("greying: only a spent unit in its own side's phase is gray, its band dimmed", (
			not fresh and not move_left and spent and not other_phase
			and not enemy_in_player_phase and enemy_own_phase
	), "fresh %s, move left %s, spent %s, other phase %s, enemy %s/%s" % [
		fresh, move_left, spent, other_phase, enemy_in_player_phase, enemy_own_phase,
	])
	player.show_turn(false, false)
	player.show_phase(true)
	board.close()


# Each mark shows and hides with its value: the Block ban, the range-tracked icon, the modifier
# row, Stance past the maximum in the overflow colour, a keg's fuse and tier, the elite mark, the
# crown and the objective tile's badge; a unit with no profile has no tab.
func _test_marks() -> void:
	var board: BattleViewCases.Board = _board("marks: the M1 battle begins")
	if board == null:
		return
	var token: UnitToken = board.view.token_of(board.session.state.units_of(PLAYER)[0])
	var info: UnitInfo = token.info
	var wrong: PackedStringArray = []
	token.show_block_ban(true)
	var ban_on: bool = info.is_block_ban_shown()
	token.show_block_ban(false)
	if not ban_on or info.is_block_ban_shown():
		wrong.append("block ban %s" % [ban_on])
	token.show_range_tracked(true)
	var range_on: bool = info.is_range_icon_shown()
	token.show_range_tracked(false)
	if not range_on or info.is_range_icon_shown():
		wrong.append("range icon %s" % [range_on])
	var views: Array[ModifierViewModel] = [_modifier()]
	token.show_modifiers(views)
	var row_on: bool = info.get_modifier_row().get_views().size() == 1
	var none: Array[ModifierViewModel] = []
	token.show_modifiers(none)
	if not row_on or not info.get_modifier_row().get_views().is_empty():
		wrong.append("modifier row %s" % [row_on])
	token.show_stance(token.stance_max + 1, token.stance_max)
	var pips: StancePips = info.get_stance_pips()
	var overflow: bool = pips.pip_at(token.stance_max) == StancePips.Pip.OVERFLOW
	token.show_stance(token.stance_max, token.stance_max)
	if not overflow or pips.pip_at(token.stance_max - 1) != StancePips.Pip.FILLED:
		wrong.append("stance overflow %s" % [overflow])
	token.show_fuse(2)
	token.show_keg_tier(3)
	var keg_on: bool = (
			info.get_fuse_badge().visible and info.get_fuse_badge().get_text() == "2"
			and info.get_keg_tier_mark().visible
	)
	token.show_fuse(-1)
	token.show_keg_tier(0)
	if not keg_on or info.get_fuse_badge().visible or info.get_keg_tier_mark().visible:
		wrong.append("keg %s" % [keg_on])
	info.show_elite(true)
	var elite_on: bool = info.get_elite_mark().is_shown()
	info.show_elite(false)
	if not elite_on or info.get_elite_mark().is_shown():
		wrong.append("elite %s" % [elite_on])
	token.show_leader(true, LeaderMark.Style.LEADER)
	var crown_on: bool = info.get_leader_badge().is_shown()
	token.show_leader(false, LeaderMark.Style.LEADER)
	if not crown_on or info.get_leader_badge().is_shown():
		wrong.append("crown %s" % [crown_on])
	var seize: ObjectiveTileMark = _mark(ObjectiveTileMark.Kind.SEIZE)
	token.show_objective_mark(seize)
	var badge: BadgeGlyph = info.get_objective_badge()
	var badge_on: bool = (
			badge.is_shown() and badge.glyph == ObjectiveTileMark.GLYPHS[seize.kind]
			and badge.drawn_glyph_color() == seize.color()
	)
	token.show_objective_mark(null)
	if not badge_on or badge.is_shown():
		wrong.append("objective badge %s" % [badge_on])
	token.show_profile(WeaponProfile.Profile.NONE)
	var no_tab: bool = not info.get_band().has_tab()
	token.show_profile(WeaponProfile.Profile.POWER)
	if not no_tab or not info.get_band().has_tab():
		wrong.append("tab %s" % [no_tab])
	_check.call("marks: each of a token's marks shows with its value and hides without", (
			wrong.is_empty()
	), "; ".join(wrong))
	board.close()


# The leader's crown sits on gold's fill, the boss's on dark red with a second outline on the
# board, the elite's decagram on neither, so the three never read as one, and an elite leader
# shows both its crown and its mark in the badge column.
func _test_leader_boss_elite() -> void:
	var board: BattleViewCases.Board = _board("leader marks: the M1 battle begins")
	if board == null:
		return
	var enemies: PackedStringArray = board.session.state.units_of(ENEMY)
	var leader: UnitToken = board.view.token_of(enemies[0])
	var boss: UnitToken = board.view.token_of(enemies[1])
	leader.show_leader(true, LeaderMark.Style.LEADER)
	leader.info.show_elite(true)
	boss.show_leader(true, LeaderMark.Style.BOSS)
	var crown: BadgeGlyph = leader.info.get_leader_badge()
	var boss_crown: BadgeGlyph = boss.info.get_leader_badge()
	var elite: EliteMark = leader.info.get_elite_mark()
	var leader_mark: LeaderMark = (
			load("res://ui/battle/objectives/leader_mark.tscn") as PackedScene
	).instantiate()
	var boss_mark: LeaderMark = (
			load("res://ui/battle/objectives/leader_mark.tscn") as PackedScene
	).instantiate()
	boss_mark.style = LeaderMark.Style.BOSS
	_check.call("leader, boss, elite: three marks, each its own look, an elite leader both", (
			crown.drawn_fill() == UiTokens.combat_color(UiTokens.TILE_LEADER_BADGE)
			and boss_crown.drawn_fill() == UiTokens.combat_color(UiTokens.TILE_BOSS_BADGE)
			and crown.glyph == boss_crown.glyph
			and elite.glyph != crown.glyph
			and elite.drawn_fill() != crown.drawn_fill()
			and elite.drawn_fill() != boss_crown.drawn_fill()
			and crown.is_shown() and elite.is_shown()
			and crown.get_parent() == elite.get_parent()
			and not leader_mark.has_inner_outline() and boss_mark.has_inner_outline()
	), "crowns %s/%s, elite %s %s" % [
		crown.drawn_fill(), boss_crown.drawn_fill(), elite.glyph, elite.drawn_fill(),
	])
	leader_mark.free()
	boss_mark.free()
	board.close()


# On a bar of 20 HP with 4 Block, 5 to the darkness: the stripes cover HP 15 to 20 only; in the
# badge style the bar draws no Block, in the segment style Block's segment starts where the
# stripes end, so Block is never striped; a clear removes the stripes.
func _test_darkness_bar() -> void:
	var holder: Control = Control.new()
	_root.add_child(holder)
	var bar: HpBar = BAR_SCENE.instantiate()
	holder.add_child(bar)
	bar.size = Vector2(44.0, 7.0)
	bar.show_hp(20, 30)
	bar.show_block(4)
	bar.show_darkness(15)
	var stripes: Rect2 = bar.darkness_rect()
	var badge_block: Rect2 = bar.block_rect()
	bar.block_style = HpBar.BlockStyle.SEGMENT
	var segment: Rect2 = bar.block_rect()
	var stripes_end: float = stripes.end.x
	var hp_end: float = bar.darkness_rect().end.x
	bar.clear_darkness()
	var cleared: bool = not bar.is_darkness_shown() and not bar.darkness_rect().has_area()
	_check.call("darkness preview: stripes cover only the HP lost, Block whole in both styles", (
			stripes.has_area()
			and not badge_block.has_area()
			and segment.has_area()
			and is_equal_approx(segment.position.x, stripes_end)
			and is_equal_approx(stripes_end, hp_end)
			and not segment.intersects(stripes)
			and cleared
	), "stripes %s, badge block %s, segment %s" % [stripes, badge_block, segment])
	holder.free()


# On the M1 board, a unit on a flooded tile shows the HP the darkness takes next, and only that
# unit; Block stays on the badge, and on the bar's segment past the stripes in the segment style.
func _test_darkness_board() -> void:
	var board: BattleViewCases.Board = _board("darkness board: the M1 battle begins")
	if board == null:
		return
	var state: CombatState = board.session.state
	var unit_id: String = state.units_of(PLAYER)[0]
	var token: UnitToken = board.view.token_of(unit_id)
	state.map.darkness.layers[token.tile] = WhileLayerCondition.Layer.GLOOM
	board.view.show_darkness_damage()
	var expected: int = Darkness.damage_at(board.session.engine, unit_id, token.tile)
	var others: PackedStringArray = []
	for other_id: String in state.unit_ids():
		if other_id != unit_id and board.view.token_of(other_id).darkness_damage != 0:
			others.append(other_id)
	var bar: HpBar = token.info.get_hp_bar()
	token.show_block(3)
	token.info.set_block_style(HpBar.BlockStyle.SEGMENT)
	var segment: Rect2 = bar.block_rect()
	var stripes: Rect2 = bar.darkness_rect()
	var badge: BlockBadge = token.get_block_badge()
	_check.call("darkness preview: only a unit on a flooded tile shows its next hurt", (
			expected > 0
			and token.darkness_damage == expected
			and bar.darkness_after == maxi(token.hp - expected, 0)
			and others.is_empty()
			and badge.visible
			and not segment.intersects(stripes)
	), "%d expected, %d shown, others %s" % [expected, token.darkness_damage, others])
	state.map.darkness.layers.erase(token.tile)
	board.view.show_darkness_damage()
	_check.call("darkness preview: a dry tile clears the stripes", (
			token.darkness_damage == 0 and not bar.is_darkness_shown()
	), str(token.darkness_damage))
	board.close()


# A modifier view for the row: any one will do.
static func _modifier() -> ModifierViewModel:
	var view: ModifierViewModel = ModifierViewModel.new()
	view.source_id = "test"
	view.name = "Test"
	return view


static func _mark(kind: ObjectiveTileMark.Kind) -> ObjectiveTileMark:
	var mark: ObjectiveTileMark = ObjectiveTileMark.new()
	mark.kind = kind
	mark.tile = Vector2i.ZERO
	return mark


# The M1 battle on a bound board, settled; null, with the case failed, when it can't begin.
func _board(case_name: String) -> BattleViewCases.Board:
	var run_session: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, SEED, PackedInt32Array([0])
	)
	var battle: CombatEncounter = BattleViewCases.begin_m1(
			EffectCatalog.index(), _map, run_session
	)
	if battle == null:
		_check.call(case_name, false, "begin_battle gave no battle")
		run_session.close()
		return null
	var board: BattleViewCases.Board = BattleViewCases.Board.new()
	board.run = run_session
	board.battle = battle
	board.session = battle.get_session(0)
	board.view = VIEW_SCENE.instantiate()
	_root.add_child(board.view)
	board.view.bind(board.session)
	BattleViewCases.settle(board.view)
	return board
