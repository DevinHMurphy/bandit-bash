# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     song_intent_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: November 29, 2026
# ==============================================================================

extends RefCounted
## The Warcaller's coming song on the [IntentDisplay], for the ui/board suite: on a small battle
## with the real catalog's Warcaller and Brute ([code]tests/enemies/ai_world.gd[/code]), the
## hovered Warcaller's text has "Sing War Song" on odd turns and "Sing Blade Ward" on even ones,
## the line after its action, by the song's name and never an id, and a move preview's text
## says it too; its icon carries the song mark. The Brute, which sings nothing, shows no song line
## and no mark.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const AiWorld = preload("res://tests/enemies/ai_world.gd")
const DISPLAY_SCENE: PackedScene = preload("res://ui/battle/intents/intent_display.tscn")

const WARCALLER: String = "warcaller"
const BRUTE: String = "brute"
const SINGER_ID: String = "e1"
const SILENT_ID: String = "e2"
const PLAYER_ID: String = "p1"
const PLAYER_NAME: String = "Archer"

# Enough HP that the player unit stands through every turn the cases read.
const PLAYER_HP: float = 99.0

# The songs by turn, from 1: War Song on odd turns, Blade Ward on even ones (enemy-roster.md).
const SONGS: Array[String] = ["War Song", "Blade Ward", "War Song"]

# The tile the preview moves the player unit to.
const PREVIEW_TILE: Vector2i = Vector2i(7, 6)

# A tile's centre on the display: any spacing reads the same.
const TILE_SIZE: float = 32.0

const PLAIN_8X8: Array[String] = [
	"plain plain plain plain plain plain plain plain",
	"plain plain plain plain plain plain plain plain",
	"plain plain plain plain plain plain plain plain",
	"plain plain plain plain plain plain plain plain",
	"plain plain plain plain plain plain plain plain",
	"plain plain plain plain plain plain plain plain",
	"plain plain plain plain plain plain plain plain",
	"plain plain plain plain plain plain plain plain",
]

var _check: Callable
var _root: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the display is added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


func run() -> void:
	var world: AiWorld = AiWorld.new(EffectCatalog.index(), PLAIN_8X8)
	world.add_enemy(SINGER_ID, WARCALLER, Vector2i(0, 0))
	world.add_enemy(SILENT_ID, BRUTE, Vector2i(0, 2))
	world.add_player(PLAYER_ID, Vector2i(7, 7), "bow", {CombatValue.Key.HP: PLAYER_HP})
	world.session.ids.set_label(PLAYER_ID, PLAYER_NAME)
	EnemyAI.register(world.session, world.catalog)
	Intents.register(world.session, world.catalog)
	world.session.open_battle()
	_check.call("songs: the Warcaller and the Brute load", world.problems.is_empty(), (
			"; ".join(world.problems)
	))
	var display: IntentDisplay = DISPLAY_SCENE.instantiate()
	_root.add_child(display)
	var ids: PackedStringArray = _ids(world)
	for turn: int in range(1, SONGS.size() + 1):
		var song: String = SONGS[turn - 1]
		var model: IntentViewModel = IntentViewModel.build(
				world.session, world.session.intents, false
		)
		_test_turn(display, model, "turn %d" % [turn], song, ids)
		if turn == 2:
			var preview: Intents = Intents.preview(world.session, PLAYER_ID, PREVIEW_TILE)
			_test_turn(display, IntentViewModel.build(world.session, preview, true), (
					"turn 2's move preview"
			), song, ids)
		_send(world.session, EndTurnCommand.new(0))
	_root.remove_child(display)
	display.free()


# On model, the Warcaller's hover sings song on the line after its action, its icon marked, and
# the Brute's has neither; ids are what the text must never show.
func _test_turn(
		display: IntentDisplay,
		model: IntentViewModel,
		label: String,
		song: String,
		ids: PackedStringArray,
) -> void:
	display.show_intents(model, _to_position)
	display.set_hovered(SINGER_ID)
	var lines: PackedStringArray = display.get_rule_text().split("\n")
	var shown_ids: PackedStringArray = []
	for id: String in ids:
		if display.get_rule_text().contains(id):
			shown_ids.append(id)
	var singer: IntentIcon = display.icon_of(SINGER_ID)
	_check.call("songs: %s, the Warcaller's hover says \"Sing %s\" after its action, no id" % [
		label, song,
	], (
			lines.size() >= 2
			and lines[1] == IntentViewModel.SONG_LINE % [song]
			and lines.count(IntentViewModel.SONG_LINE % [song]) == 1
			and shown_ids.is_empty()
	), "shows '%s'; ids %s" % [" / ".join(lines), shown_ids])
	_check.call("songs: %s, the Warcaller's icon carries the song mark" % [label], (
			singer != null and not singer.get_song_mark().is_empty()
	), "" if singer == null else singer.get_song_mark())
	display.set_hovered(SILENT_ID)
	var silent_text: String = display.get_rule_text()
	var silent: IntentIcon = display.icon_of(SILENT_ID)
	_check.call("songs: %s, the Brute's hover has no song line and its icon no mark" % [label], (
			not silent_text.is_empty()
			and not silent_text.contains(IntentViewModel.SONG_LINE % [""])
			and silent != null
			and silent.get_song_mark().is_empty()
	), "shows '%s'" % [silent_text.replace("\n", " / ")])
	display.set_hovered("")


# Every id the hover must not show: the units' and the Warcaller's effects' instance and
# definition ids.
func _ids(world: AiWorld) -> PackedStringArray:
	var found: PackedStringArray = [SINGER_ID, SILENT_ID, PLAYER_ID]
	for instance: EffectInstance in world.session.engine.get_instances():
		if instance.owner == null or instance.owner.subject_id() != SINGER_ID:
			continue
		found.append(instance.instance_id)
		if instance.definition != null and not instance.definition.id.is_empty():
			found.append(instance.definition.id)
	return found


static func _to_position(tile: Vector2i) -> Vector2:
	return Vector2(tile) * TILE_SIZE


func _send(session: CombatSession, command: Command) -> void:
	session.submit(command)
	var batch: CombatSession.FactBatch = session.resolve_next()
	if batch != null and batch.is_rejected():
		_check.call("songs: %s accepted" % [batch.label], false, batch.rejected_reason)
