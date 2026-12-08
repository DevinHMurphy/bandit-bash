# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     phase_banner.gd
# Author:
# Created:  November 5, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name PhaseBanner
extends PanelContainer
## The banner at each phase change, "Player Phase", "Enemy Phase" or "Darkness", which rises in,
## holds and fades out; at the battle's end, "Victory" or "Defeat", which stays (the CBanners
## board; motion.md, Phase and result banners). Each kind pairs a tint, an icon and a word, so
## none depends on colour alone; a note on the right gives its turn or outcome.
##
## [BattleHud] calls [method show_phase] as each side's Phase Start fact plays and
## [method show_darkness] as a darkness phase that does anything begins; it holds nothing up.
## [BattleScreen] calls [method show_result] once the battle has settled. A new banner replaces
## one still showing. Built through Motion: under reduced motion it only fades, under instant it
## ends at once, and any press skips it to its end. It runs at the board's pace
## ([method set_speed_scale]) and pauses with the pause menu.
##
## @tutorial(Motion): docs/design/ui-redesign/motion.md

# ============================================================
# INPUT MAP SETUP (read while a banner moves; nothing is consumed):
#   (any key, pad button or mouse button pressed)   (skips the banner to its end: a phase's
#                                                     hides, a result's is fully shown)
# ============================================================

## The banner kinds, each with its theme types (PhaseBannerKind, Icon and Title plus the kind's
## name).
enum Kind {
	PLAYER = 0,
	ENEMY = 1,
	DARKNESS = 2,
	VICTORY = 3,
	DEFEAT = 4,
}

const MotionScript = preload("res://scripts/autoload/motion.gd")

const _KIND_NAMES: Dictionary[Kind, String] = {
	Kind.PLAYER: "Player",
	Kind.ENEMY: "Enemy",
	Kind.DARKNESS: "Darkness",
	Kind.VICTORY: "Victory",
	Kind.DEFEAT: "Defeat",
}

# The note's theme type on the gold Victory banner, and on every other.
const _NOTE_TYPE: StringName = &"PhaseBannerNote"
const _VICTORY_NOTE_TYPE: StringName = &"PhaseBannerNoteVictory"

## The player phase's word.
@export var player_text: String = "Player Phase"

## The enemy phase's word.
@export var enemy_text: String = "Enemy Phase"

## The darkness phase's word.
@export var darkness_text: String = "Darkness"

## The note on a side's phase banner: [code]%d[/code] the turn. Empty shows no note.
@export var turn_format: String = "Turn %d"

## The note on the darkness phase's banner. Empty shows no note.
@export var darkness_note: String = "The Darkness acts"

## The word when the player side wins.
@export var victory_text: String = "Victory"

# ASSUMPTION: (P24 311) no Victory note: the board's "Every enemy defeated" is untrue on Seize,
# Survive and Defend maps.
## The note on the Victory banner. Empty shows no note.
@export var victory_note: String = ""

## The word when the player side loses.
@export var defeat_text: String = "Defeat"

## The note on the Defeat banner. Empty shows no note.
@export var defeat_note: String = "Battle lost"

## Each kind's icon: one Material Design Icons character, drawn in the kind's PhaseBannerIcon
## type. A kind missing here shows no icon.
@export var icons: Dictionary[Kind, String] = {
	Kind.PLAYER: "\U0F0499",
	Kind.ENEMY: "\U0F0156",
	Kind.DARKNESS: "\U0F0594",
	Kind.VICTORY: "\U0F0538",
	Kind.DEFEAT: "\U0F068C",
}

## How long the banner takes to rise and fade in: motion.md's Stage step.[br]
## [b]Units:[/b] seconds at speed scale 1.0. [b]0.0:[/b] it appears at once. Reduced motion uses
## Motion's reduced fade instead.
@export_range(0.0, 3.0, 0.05) var fade_in_time: float = 0.25

## How long a phase's banner stays fully shown between its fades (motion.md: 900 ms).[br]
## [b]Units:[/b] seconds at speed scale 1.0. [b]0.0:[/b] it fades out as soon as it is in.
@export_range(0.0, 5.0, 0.05) var hold_time: float = 0.9

## How long the banner takes to fade out: motion.md's Stage step.[br]
## [b]Units:[/b] seconds at speed scale 1.0. [b]0.0:[/b] it vanishes at once. Reduced motion uses
## Motion's reduced fade instead.
@export_range(0.0, 3.0, 0.05) var fade_out_time: float = 0.25

var _tween: Tween = null
var _shown_count: int = 0
var _kind: Kind = Kind.PLAYER

# How many times faster than real time the banner plays (set_speed_scale()).
var _speed_scale: float = 1.0

# Whether the banner showing was built while Motion was instant, which keeps its own speed.
var _is_instant: bool = false

# The last banner's enter, hold and exit lengths, in seconds at speed scale 1.0; its rise.
var _timing: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
var _rise: float = 0.0

@onready var _tint: PanelContainer = %Tint
@onready var _icon: Label = %Icon
@onready var _text: Label = %Text
@onready var _note: Label = %Note


func _ready() -> void:
	visible = false


func _input(event: InputEvent) -> void:
	if not is_moving():
		return
	var is_press: bool = (
			event is InputEventKey or event is InputEventJoypadButton
			or event is InputEventMouseButton
	)
	if is_press and event.is_pressed() and not event.is_echo():
		skip()


## Shows the banner for [param side]'s phase of turn [param turn]. Sides other than player and
## enemy show nothing.
func show_phase(side: CombatFact.CombatSide, turn: int) -> void:
	var is_player: bool = side == CombatFact.CombatSide.PLAYER
	if not is_player and side != CombatFact.CombatSide.ENEMY:
		return
	var note: String = "" if turn_format.is_empty() else turn_format % [turn]
	if is_player:
		_play(Kind.PLAYER, player_text, note, true)
	else:
		_play(Kind.ENEMY, enemy_text, note, true)


## Shows the darkness phase's banner, which rises in and fades out as a side's does.
func show_darkness() -> void:
	_play(Kind.DARKNESS, darkness_text, darkness_note, true)


## Shows the battle's end: Victory when [param is_won], else Defeat. It rises in and stays until
## hidden or replaced.
func show_result(is_won: bool) -> void:
	if is_won:
		_play(Kind.VICTORY, victory_text, victory_note, false)
	else:
		_play(Kind.DEFEAT, defeat_text, defeat_note, false)


## Ends the banner's motion at once: a phase's banner hides, a result's is fully shown.
func skip() -> void:
	if _tween == null or not _tween.is_valid():
		return
	var motion: Node = _motion()
	if motion != null:
		motion.call(&"skip", _tween)
		return
	_tween.custom_step(phase_time() * 1000.0)


## Runs the banner [param scale] times faster than real time, the one showing included: the
## board's [method BattleView.time_scale], so held fast-forward and the game speed pace it too.
## Values at or below 0 count as 1.0. A banner built under instant motion keeps its speed.
func set_speed_scale(scale: float) -> void:
	_speed_scale = scale if scale > 0.0 else 1.0
	if _tween != null and _tween.is_valid() and not _is_instant:
		_tween.set_speed_scale(_speed_scale)


## How long a phase's banner shows from start to hidden at speed scale 1.0, at normal motion.
func phase_time() -> float:
	return fade_in_time + hold_time + fade_out_time


## Whether the banner is still entering, holding or leaving.
func is_moving() -> bool:
	return visible and _tween != null and _tween.is_valid() and _tween.is_running()


## How many banners have been shown since the scene loaded.
func get_shown_count() -> int:
	return _shown_count


## The last banner's word and note.
func get_texts() -> PackedStringArray:
	return PackedStringArray([_text.text, _note.text])


## The last banner's kind.
func get_kind() -> Kind:
	return _kind


## The last banner's enter, hold and exit lengths in seconds at speed scale 1.0; a result's
## hold and exit are 0.0.
func get_timing() -> PackedFloat32Array:
	return _timing


## Whether the last banner was built under Motion's instant, so it ends in its first frame.
func is_instant() -> bool:
	return _is_instant


## How far below its place the last banner started its rise; 0.0 under reduced motion.[br]
## [b]Units:[/b] base units.
func get_rise() -> float:
	return _rise


# Shows kind's word and note, rising in; then, when leaves, holding and fading out to hidden.
func _play(kind: Kind, text: String, note: String, leaves: bool) -> void:
	_kind = kind
	var kind_name: String = _KIND_NAMES[kind]
	_tint.theme_type_variation = StringName("PhaseBannerKind" + kind_name)
	_icon.theme_type_variation = StringName("PhaseBannerIcon" + kind_name)
	_text.theme_type_variation = StringName("PhaseBannerTitle" + kind_name)
	_note.theme_type_variation = _VICTORY_NOTE_TYPE if kind == Kind.VICTORY else _NOTE_TYPE
	_icon.text = icons[kind] if icons.has(kind) else ""
	_icon.visible = not _icon.text.is_empty()
	_text.text = text
	_note.text = note
	_note.visible = not note.is_empty()
	_shown_count += 1
	if _tween != null and _tween.is_valid():
		_tween.kill()
	visible = true
	_tween = _build_tween(leaves)


# The banner's tween, built through Motion when it is there: rise and fade in (a fade alone under
# reduced motion), then, when leaves, the hold and the fade out to hidden.
func _build_tween(leaves: bool) -> Tween:
	var motion: Node = _motion()
	var is_reduced: bool = motion != null and motion.get(&"reduced") == true
	_is_instant = motion != null and motion.get(&"instant") == true
	var made: Tween = null
	if motion != null:
		made = motion.call(&"tween", self)
	else:
		made = create_tween()
	if not _is_instant:
		made.set_speed_scale(_speed_scale)
	var enter: float = fade_in_time
	var exit: float = fade_out_time
	if is_reduced:
		var reduced_time: float = motion.call(&"seconds", MotionScript.REDUCED_DURATION)
		enter = minf(enter, reduced_time)
		exit = minf(exit, reduced_time)
	_rise = 0.0 if is_reduced or enter <= 0.0 else MotionScript.RISE_DISTANCE
	_timing = PackedFloat32Array([enter, hold_time if leaves else 0.0, exit if leaves else 0.0])
	offset_transform_enabled = true
	offset_transform_position = Vector2(0.0, _rise)
	modulate.a = 0.0 if enter > 0.0 else 1.0
	_ease(made.tween_property(self, ^"modulate:a", 1.0, enter), MotionScript.Ease.ENTER)
	if _rise > 0.0:
		_ease(
				made.parallel().tween_property(
						self, ^"offset_transform_position", Vector2.ZERO, enter
				),
				MotionScript.Ease.ENTER
		)
	if not leaves:
		return made
	if hold_time > 0.0:
		made.tween_interval(hold_time)
	_ease(made.tween_property(self, ^"modulate:a", 0.0, exit), MotionScript.Ease.EXIT)
	made.tween_callback(hide)
	return made


# Gives tweener Motion's ease e: Enter's cubic ease out, Exit's quadratic ease in, also with no
# Motion autoload (a suite run before autoloads).
func _ease(tweener: PropertyTweener, e: MotionScript.Ease) -> void:
	var motion: Node = _motion()
	if motion != null:
		motion.call(&"apply_ease", tweener, e)
		return
	if e == MotionScript.Ease.EXIT:
		tweener.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		tweener.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# The Motion autoload, reached as a node, as BattleController does: a script naming it can't be
# checked alone. Null outside the tree or before autoloads.
func _motion() -> Node:
	return get_node_or_null(^"/root/Motion") if is_inside_tree() else null
