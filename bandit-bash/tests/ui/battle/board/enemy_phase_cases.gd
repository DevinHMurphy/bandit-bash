# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     enemy_phase_cases.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## The enemy phase's pacing and marks for the ui/board suite ([BattleView]): a Block gain holds
## for Motion's Stage token; a trait's, item's or heirloom's Effect activated holds for its Screen
## token, a rune's nothing; the enemy's Phase Start waits out the [PhaseBanner] in each motion
## mode, the player's not at all; each acting enemy's defender is outlined from its Before Combat
## to its After Combat, a player's attack outlining nothing; and a move preview's re-planned
## intents pulse their damage on the HP bars with the darkness's, cleared with the preview.
## Facts are played on a bound M1 board, as combat_feedback_cases.gd plays them.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const MotionScript = preload("res://scripts/autoload/motion.gd")

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")
const BANNER_SCENE: PackedScene = preload("res://ui/battle/hud/phase_banner.tscn")

# The other UI cases' seed: no case compares golden numbers.
const SEED: int = 0x0C0FFEE

# A Block gain's size; any above 0 holds.
const BLOCK_GAIN: int = 3

# A step longer than any wait, to run out the last fact's.
const LONG_STEP: float = 10.0

# Player phases the preview case may wait through to find a tile whose intents hit a unit.
const MAX_PHASES: int = 4

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null
var _map: CombatMapDefinition = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where boards are added, so their nodes are in the tree; it holds Motion.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_map = load(M1_DEFINITION) as CombatMapDefinition
	if _map == null:
		_check.call("enemy phase: the M1 map definition loads", false, M1_DEFINITION)
		return
	var motion: Node = _root.get_node_or_null(^"Motion")
	if motion == null:
		_check.call("enemy phase: the Motion autoload is there", false)
		return
	var board: BattleViewCases.Board = _board()
	if board == null:
		return
	_test_block_hold(board, motion)
	_test_trigger_beat(board, motion)
	_test_banner_wait(board, motion)
	_test_act_mark(board, motion)
	board.close()
	_test_preview_damage()


# A Block gain holds for Motion's Stage token, at every motion setting; a gain of 0 holds nothing.
func _test_block_hold(board: BattleViewCases.Board, motion: Node) -> void:
	var unit_id: String = board.session.state.units_of(PLAYER)[0]
	var stage: float = motion.call(&"seconds", MotionScript.Duration.STAGE)
	var holds: PackedStringArray = []
	for amount: int in [BLOCK_GAIN, 0]:
		var fact: CombatFact = _fact(CombatFact.Kind.BLOCK_GAINED, unit_id, "", amount)
		holds.append("%d: %.2f" % [amount, _hold_of(board, fact)])
	_check.call("enemy phase: a Block gain holds for Motion's Stage token; none for 0", (
			holds == PackedStringArray(["%d: %.2f" % [BLOCK_GAIN, stage], "0: 0.00"])
			and is_equal_approx(stage, 0.25)
	), ", ".join(holds))


# A trait's Effect activated holds for Motion's Screen token; a rune's, and one whose effect is
# gone, hold nothing.
func _test_trigger_beat(board: BattleViewCases.Board, motion: Node) -> void:
	var unit_id: String = board.session.state.units_of(PLAYER)[0]
	var owners: Dictionary[String, EffectOwner] = {
		"trait": EffectOwner.for_unit(unit_id, 0, PLAYER),
		"heirloom": EffectOwner.for_army("army:0", 0),
		"rune": EffectOwner.for_rune("rune:test", 0),
	}
	var holds: PackedStringArray = []
	for owner_name: String in owners:
		var instance_id: String = "effect:test_%s" % [owner_name]
		board.session.engine.register(EffectInstance.new(
				instance_id, EffectDefinition.new(), owners[owner_name],
				Modifier.SourceKind.UNIT_TRAIT, instance_id
		))
		holds.append("%s %.2f" % [owner_name, _hold_of(board, _activated(unit_id, instance_id))])
	holds.append("gone %.2f" % [_hold_of(board, _activated(unit_id, "effect:test_gone"))])
	var beat: float = motion.call(&"seconds", MotionScript.Duration.SCREEN)
	var expected: PackedStringArray = [
		"trait %.2f" % [beat], "heirloom %.2f" % [beat], "rune 0.00", "gone 0.00",
	]
	_check.call("enemy phase: a trait's or heirloom's trigger beats for the Screen token", (
			holds == expected and is_equal_approx(beat, 0.4)
	), ", ".join(holds))


# The enemy's Phase Start waits for the banner's whole length in full motion, its shorter fades
# under reduced motion and nothing while instant; the player's Phase Start waits for nothing.
func _test_banner_wait(board: BattleViewCases.Board, motion: Node) -> void:
	var banner: PhaseBanner = BANNER_SCENE.instantiate()
	_root.add_child(banner)
	board.view.phase_banner = banner
	var was_reduced: bool = motion.get(&"reduced") == true
	var was_instant: bool = motion.get(&"instant") == true
	var waits: Dictionary[String, float] = {}
	for mode: String in ["full", "reduced", "instant"]:
		motion.set(&"reduced", mode == "reduced")
		motion.set(&"instant", mode == "instant")
		var enemy: CombatFact = _fact(CombatFact.Kind.PHASE_START, "", "", 2)
		enemy.side = ENEMY
		waits[mode] = _hold_of(board, enemy)
		var player: CombatFact = _fact(CombatFact.Kind.PHASE_START, "", "", 2)
		player.side = PLAYER
		waits[mode + " player"] = _hold_of(board, player)
	motion.set(&"reduced", was_reduced)
	motion.set(&"instant", was_instant)
	_check.call("enemy phase: its first move waits for the banner, in each motion mode", (
			is_equal_approx(waits["full"], banner.phase_time())
			and waits["full"] > 0.0
			and waits["reduced"] > 0.0 and waits["reduced"] < waits["full"]
			and is_zero_approx(waits["instant"])
			and is_zero_approx(waits["full player"])
			and is_zero_approx(waits["reduced player"])
	), str(waits))
	board.view.phase_banner = null
	banner.free()


# An enemy's Before Combat outlines its defender, picked, on the defender's tile; the defender's
# own Before Combat keeps it; After Combat clears it. A player's attack outlines nothing. Each
# fact is followed by a Block gain, whose hold stops playback there to look.
func _test_act_mark(board: BattleViewCases.Board, motion: Node) -> void:
	var player_id: String = board.session.state.units_of(PLAYER)[0]
	var enemy_id: String = board.session.state.units_of(ENEMY)[0]
	# One Block gain's hold: each step plays the next fact and its gain.
	var step: float = motion.call(&"seconds", MotionScript.Duration.STAGE)
	board.view.advance(LONG_STEP)
	var facts: Array[CombatFact] = []
	for fact: CombatFact in [
		_fact(CombatFact.Kind.BEFORE_COMBAT, enemy_id, player_id),
		_fact(CombatFact.Kind.BEFORE_COMBAT, player_id, enemy_id),
		_fact(CombatFact.Kind.AFTER_COMBAT, enemy_id, player_id),
		_fact(CombatFact.Kind.BEFORE_COMBAT, player_id, enemy_id),
		_fact(CombatFact.Kind.BEFORE_COMBAT, enemy_id, player_id),
		_fact(CombatFact.Kind.AFTER_COMBAT, player_id, enemy_id),
	]:
		facts.append(fact)
		facts.append(_fact(CombatFact.Kind.BLOCK_GAINED, player_id, "", BLOCK_GAIN))
	board.session.playback.enqueue(facts)
	board.view.advance(0.0)
	var mark: TargetMark = board.view.get_act_mark()
	var on_defender: bool = (
			mark != null and mark.is_picked
			and mark.tile == board.view.token_of(player_id).tile
	)
	board.view.advance(step)
	var kept: bool = board.view.get_act_mark() != null
	var in_marks: bool = board.view.get_target_marks().has(board.view.get_act_mark())
	board.view.advance(step)
	var cleared: bool = board.view.get_act_mark() == null
	board.view.advance(step)
	var player_marks: bool = board.view.get_act_mark() != null
	BattleViewCases.settle(board.view)
	_check.call("enemy phase: each acting enemy's defender is outlined until After Combat", (
			on_defender and kept and not in_marks and cleared and not player_marks
	), "on defender %s, kept %s, among the target marks %s, cleared %s, player's %s" % [
		on_defender, kept, in_marks, cleared, player_marks,
	])


# A move preview whose re-planned intents hit units pulses each one's damage on its HP bar, with
# the darkness's; damage_of sums the forecasts' HP losses; a null preview clears it.
func _test_preview_damage() -> void:
	var board: BattleViewCases.Board = _board()
	if board == null:
		return
	var found: MovePreview = null
	for _phase: int in MAX_PHASES:
		found = _hitting_preview(board.session)
		if found != null or board.session.is_finished:
			break
		_wait_phase(board)
	if found == null:
		_check.call("hover damage: a move whose re-planned intents hit a unit", false, (
				"within %d phases" % [MAX_PHASES]
		))
		board.close()
		return
	board.view.show_preview_damage(found)
	var wrong: PackedStringArray = []
	for unit_id: String in board.view.token_ids():
		var token: UnitToken = board.view.token_of(unit_id)
		var incoming: int = found.intent_damage.get(unit_id, 0)
		var darkness: int = token.darkness_damage
		var bar: HpBar = token.info.get_hp_bar()
		var expected: int = token.hp - (darkness + incoming) if darkness + incoming > 0 else -1
		if token.incoming_damage != incoming or bar.darkness_after != expected:
			wrong.append("%s: incoming %d of %d, bar %d not %d" % [
				unit_id, token.incoming_damage, incoming, bar.darkness_after, expected,
			])
	var summed: Dictionary[String, int] = MovePreview.damage_of(found.intents)
	_check.call("hover damage: the re-planned intents' damage pulses on each HP bar", (
			wrong.is_empty() and summed == found.intent_damage
			and board.view.get_preview_damage() == found
	), "; ".join(wrong))
	board.view.show_preview_damage(null)
	var left: PackedStringArray = []
	for unit_id: String in board.view.token_ids():
		if board.view.token_of(unit_id).incoming_damage != 0:
			left.append(unit_id)
	_check.call("hover damage: no preview, no incoming damage", left.is_empty(), str(left))
	board.close()


# The first player unit's move whose re-planned intents take HP from some unit; null for none.
func _hitting_preview(session: CombatSession) -> MovePreview:
	for unit_id: String in TurnInputModel.acting_units(session, 0):
		for tile: Vector2i in TurnInputModel.move_tiles(session, unit_id):
			var preview: MovePreview = MovePreview.compute(session, unit_id, tile)
			if preview != null and not preview.intent_damage.is_empty():
				return preview
	return null


# Plays fact alone, after any wait left from the last, and returns the wait the board gave it.
func _hold_of(board: BattleViewCases.Board, fact: CombatFact) -> float:
	board.view.advance(LONG_STEP)
	var facts: Array[CombatFact] = [fact]
	board.session.playback.enqueue(facts)
	board.view.advance(0.0)
	var seconds: float = board.session.playback.duration_hook.call(fact)
	BattleViewCases.settle(board.view)
	return seconds


# Every acting unit waits where it stands, then End Turn, the board playing it out.
func _wait_phase(board: BattleViewCases.Board) -> void:
	for unit_id: String in TurnInputModel.acting_units(board.session, 0):
		board.battle.submit(
				UnitTurnCommand.new(0, unit_id, UnitTurnCommand.Action.WAIT),
				board.session.session_id
		)
		board.battle.resolve_queued()
	if not board.session.is_finished:
		board.battle.submit(EndTurnCommand.new(0), board.session.session_id)
		board.battle.resolve_queued()
	BattleViewCases.settle(board.view)


# An M1 board past its opening swap, bound and settled; null (reported) when the battle won't
# begin.
func _board() -> BattleViewCases.Board:
	var run: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, SEED, PackedInt32Array([0])
	)
	var battle: CombatEncounter = BattleViewCases.begin_m1(_catalog, _map, run)
	if battle == null:
		_check.call("enemy phase: the M1 battle begins", false, "begin_battle gave no battle")
		run.close()
		return null
	var board: BattleViewCases.Board = BattleViewCases.Board.new()
	board.run = run
	board.battle = battle
	board.session = battle.get_session(0)
	board.view = VIEW_SCENE.instantiate()
	_root.add_child(board.view)
	board.view.bind(board.session)
	if board.session.state.map.opening_swap_open:
		board.battle.submit(StartCommand.new(0), board.session.session_id)
		board.battle.resolve_queued()
	BattleViewCases.settle(board.view)
	return board


static func _activated(unit_id: String, instance_id: String) -> CombatFact:
	var fact: CombatFact = _fact(CombatFact.Kind.EFFECT_ACTIVATED, unit_id)
	fact.source_effect_id = instance_id
	return fact


static func _fact(
		kind: CombatFact.Kind, actor: String, target: String = "", amount: int = 0,
) -> CombatFact:
	var fact: CombatFact = CombatFact.new(kind, actor, target)
	fact.amount = amount
	return fact
