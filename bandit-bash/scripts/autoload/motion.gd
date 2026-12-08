# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     motion.gd
# Author:
# Created:  December 3, 2026
# Modified: December 8, 2026
# ==============================================================================

extends Node
## The UI's shared timings and eases, and the three switches that change every tween at once:
## [member speed], [member reduced] and [member instant].
##
## Autoload [code]Motion[/code], last. Screens build tweens through [method tween] and the
## helpers ([method fade] to [method pop]), so reduced motion is applied in one place. Motion never
## blocks input: a press ([method is_press]) ends a sequence ([method skip_sequence]). Focus lands
## when an enter starts, and co-op never waits on a tween: each machine's motion is its own.
## [member reduced] follows the settings in effect ([code]SaveService.settings[/code]), read each
## frame and at once by [method follow_settings]. Runs while paused. Nothing is saved or sent.
##
## @tutorial(Motion): docs/design/ui-redesign/motion.md

## [member reduced] changed. [param is_reduced]: its new value.
signal reduced_changed(is_reduced: bool)

## The duration tokens (tokens.json, motion.duration); [method seconds] gives each one's length.
enum Duration {
	## 100 ms: presses, focus moving, hint bar swaps; every fade under reduced motion.
	INSTANT = 0,
	## 150 ms: panels, tooltips, rows entering.
	PANEL = 1,
	## 250 ms: steps in a sequence, banners, the ribbon.
	STAGE = 2,
	## 400 ms: screen to screen, 200 out overlapping 200 in.
	SCREEN = 3,
	## 600 ms: bars filling and numbers counting up.
	REVEAL = 4,
}

## The ease tokens (motion.md, Tokens); [method apply_ease] sets one on a tweener.
enum Ease {
	## Cubic, easing out: anything arriving.
	ENTER = 0,
	## Quadratic, easing in: anything leaving.
	EXIT = 1,
	## Sine, easing in and out: the focus ring, the map view, the draw frame.
	MOVE = 2,
	## Back, easing out (overshoots, then settles): rewards, level-ups, ribbon, pips. Use rarely.
	SETTLE = 3,
}

## The stagger tokens (tokens.json, motion.stagger): the gap between one item and the next in a
## [method stagger]; [method stagger_seconds] gives each one's length.
enum Stagger {
	## 40 ms: menu and screen rows.
	ROWS = 0,
	## 60 ms: reward cards dealt in.
	REWARD_CARDS = 1,
	## 80 ms: the Camp feast's HP bars.
	CAMP_FEAST_BARS = 2,
	## 30 ms: map floors appearing from the bottom.
	MAP_FLOORS = 3,
	## 20 ms: the radial menu's wedges.
	RADIAL_WEDGES = 4,
}

## How far [method rise] and [method stagger] move an item by default (motion.md: content rises
## 16). [b]Units:[/b] base units.
const RISE_DISTANCE: float = 16.0

## The longest move motion.md allows; a longer [method rise] is cut to it.
## [b]Units:[/b] base units.
const MAX_MOVE: float = 24.0

## What every helper becomes under [member reduced]: a fade of this length.
const REDUCED_DURATION: Duration = Duration.INSTANT

## How far [method shake] moves a refused control each way (motion.md: a 4-unit shake).
## [b]Units:[/b] base units.
const SHAKE_DISTANCE: float = 4.0

## The alpha a control already shown fades up from when reduced motion turns its
## [method pulse], [method shake] or [method pop] into a fade.
# ASSUMPTION: (P24 501) motion.md names no start for the fade a pulse or shake becomes; 40% is
# the event pick's faded options.
const REDUCED_FLASH_ALPHA: float = 0.4

const _DURATION_SECONDS: Dictionary[Duration, float] = {
	Duration.INSTANT: 0.1,
	Duration.PANEL: 0.15,
	Duration.STAGE: 0.25,
	Duration.SCREEN: 0.4,
	Duration.REVEAL: 0.6,
}

const _TRANSITIONS: Dictionary[Ease, Tween.TransitionType] = {
	Ease.ENTER: Tween.TRANS_CUBIC,
	Ease.EXIT: Tween.TRANS_QUAD,
	Ease.MOVE: Tween.TRANS_SINE,
	Ease.SETTLE: Tween.TRANS_BACK,
}

const _EASE_TYPES: Dictionary[Ease, Tween.EaseType] = {
	Ease.ENTER: Tween.EASE_OUT,
	Ease.EXIT: Tween.EASE_IN,
	Ease.MOVE: Tween.EASE_IN_OUT,
	Ease.SETTLE: Tween.EASE_OUT,
}

const _STAGGER_SECONDS: Dictionary[Stagger, float] = {
	Stagger.ROWS: 0.04,
	Stagger.REWARD_CARDS: 0.06,
	Stagger.CAMP_FEAST_BARS: 0.08,
	Stagger.MAP_FLOORS: 0.03,
	Stagger.RADIAL_WEDGES: 0.02,
}

# The speed scale of a tween built while instant: any tween this file's tokens can make, the
# longest sequence included, ends in the first frame it is stepped.
const _INSTANT_SPEED_SCALE: float = 1.0e6

# How far skip() steps a tween: far past any sequence motion.md lists (2.4 s at most), at any speed
# the battle sets. Units: seconds.
const _SKIP_SECONDS: float = 999.0

# One step of a shake: the Motion board's four chained steps of about 40 ms each. Units: seconds.
const _SHAKE_STEP_SECONDS: float = 0.04

# A shake's offsets in shake distances, one per step: there and back twice.
const _SHAKE_STEPS: Array[float] = [1.0, -1.0, 1.0, 0.0]

# The most rounds skip_sequence() ends: a sequence's steps track the next from a callback, and
# none of motion.md's has more than this many steps.
const _MAX_SKIP_ROUNDS: int = 16

const _SAVE_SERVICE_PATH: NodePath = ^"/root/SaveService"

## How fast tweens built by [method tween] play: 1.0 out of battle; the battle sets its playback's
## fast multiplier while fast forward is held during playback, 1.0 otherwise. [b]Range:[/b] above
## 0; 2.0 plays twice as fast. A tween keeps the speed it was built with (P24 decision 60). A value
## of 0 or less is refused and reported.
var speed: float = 1.0:
	set(value):
		if value <= 0.0:
			push_error("Motion: speed must be above 0 - %s" % [value])
			return
		speed = value

## Reduced motion: every helper becomes a [constant REDUCED_DURATION] fade with nothing moving or
## scaling, and numbers show their final value. Follows the settings in effect; a change emits
## [signal reduced_changed].
var reduced: bool = false:
	set(value):
		if value == reduced:
			return
		reduced = value
		reduced_changed.emit(reduced)

## For tests and captures: every tween built by [method tween] ends in the first frame it plays.
## [br][b]Note:[/b] a tween that loops forever would loop thousands of times a frame; build none
## while this is on.
var instant: bool = false

# The SaveService autoload, reached as a node, so this script also compiles in --script runs.
var _save_service: Node = null
# The settings object last followed: Apply and opening a save file replace it, so a new one is a
# change.
var _settings_seen: SettingsData = null
# Each owner's sequence (track()), by the owner's instance id: the tweens a press ends. Ids, not
# nodes, so a freed owner's entry is still found and dropped.
var _sequences: Dictionary[int, Array] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_save_service = get_node_or_null(_SAVE_SERVICE_PATH)
	follow_settings()


# One reference compared a frame: the settings in effect are only ever replaced, never edited.
func _process(_delta: float) -> void:
	follow_settings()


## Takes [member reduced] from the settings in effect, if they were replaced since the last look.
## Options' Apply calls it, so the change shows at once; each frame calls it too, for a save file
## opened or the start-up settings loaded.
func follow_settings() -> void:
	if not is_instance_valid(_save_service):
		return
	var settings: SettingsData = _save_service.get(&"settings") as SettingsData
	if settings == null or settings == _settings_seen:
		return
	_settings_seen = settings
	reduced = settings.is_reduced_motion_on


## The length of [param duration]. [b]Units:[/b] seconds.
func seconds(duration: Duration) -> float:
	return _DURATION_SECONDS[duration]


## The gap between items of a [param step] stagger. [b]Units:[/b] seconds.
func stagger_seconds(step: Stagger) -> float:
	return _STAGGER_SECONDS[step]


## The [enum Tween.TransitionType] of [param e].
func transition_of(e: Ease) -> Tween.TransitionType:
	return _TRANSITIONS[e]


## The [enum Tween.EaseType] of [param e].
func ease_type_of(e: Ease) -> Tween.EaseType:
	return _EASE_TYPES[e]


## Sets [param tweener]'s transition and ease to [param e]'s and returns it. Only property and
## method tweeners have them; any other kind is reported and returned unchanged.
func apply_ease(tweener: Tweener, e: Ease) -> Tweener:
	var property: PropertyTweener = tweener as PropertyTweener
	if property != null:
		property.set_trans(_TRANSITIONS[e]).set_ease(_EASE_TYPES[e])
		return tweener
	var method: MethodTweener = tweener as MethodTweener
	if method != null:
		method.set_trans(_TRANSITIONS[e]).set_ease(_EASE_TYPES[e])
		return tweener
	push_error("Motion: only property and method tweeners take an ease - %s" % [tweener])
	return tweener


## A new tween bound to [param node] (it dies with the node and follows its pause mode), at
## [member speed], or ending in its first frame while [member instant]. Add its tweeners at once,
## as for [method Node.create_tween]. A freed or null node is reported and an unbound tween given.
func tween(node: Node) -> Tween:
	var made: Tween = null
	if is_instance_valid(node):
		made = node.create_tween()
	else:
		push_error("Motion: tween() needs a node - %s" % [node])
		made = get_tree().create_tween()
	made.set_speed_scale(_INSTANT_SPEED_SCALE if instant else speed)
	return made


## Ends [param t] at once, every property at its final value and every callback called. Does
## nothing to a null, finished or killed tween, nor to one that loops forever, which has no end.
func skip(t: Tween) -> void:
	if t == null or not t.is_valid() or t.get_loops_left() < 0:
		return
	t.custom_step(_SKIP_SECONDS)


## Fades [param item] from its alpha now to [param to_alpha] over [param duration], with
## [param easing], after [param delay] seconds; returns the tween. Under [member reduced] the fade
## takes [constant REDUCED_DURATION].
func fade(
		item: CanvasItem,
		to_alpha: float,
		duration: Duration = Duration.PANEL,
		easing: Ease = Ease.ENTER,
		delay: float = 0.0,
) -> Tween:
	var made: Tween = tween(item)
	var length: float = seconds(REDUCED_DURATION if reduced else duration)
	apply_ease(made.tween_property(item, ^"modulate:a", to_alpha, length).set_delay(delay), easing)
	return made


## Brings [param control] in: from transparent and [param distance] base units below its place
## (cut to [constant MAX_MOVE]; negative is above), it rises and fades in over [param duration]
## with the Enter ease, after [param delay] seconds; returns the tween. Moves the offset transform,
## never the position, so it works inside a Container. Under [member reduced] it only fades in,
## over [constant REDUCED_DURATION], already in its place.
func rise(
		control: Control,
		distance: float = RISE_DISTANCE,
		duration: Duration = Duration.PANEL,
		delay: float = 0.0,
) -> Tween:
	var made: Tween = tween(control)
	_add_rise(made, control, distance, duration, delay, false)
	return made


## Brings [param controls] in one after another, each a [method rise] of [param distance] (0: a
## fade alone) starting [param step]'s gap after the one before; returns the one tween that plays
## them all, bound to the first one's parent. Under [member reduced] they all fade in together
## over [constant REDUCED_DURATION]. Null for an empty list.
func stagger(
		controls: Array[Control],
		step: Stagger,
		distance: float = RISE_DISTANCE,
		duration: Duration = Duration.PANEL,
) -> Tween:
	if controls.is_empty():
		return null
	var first: Control = controls[0]
	var holder: Node = first.get_parent() if first.get_parent() != null else first
	var made: Tween = tween(holder)
	var gap: float = stagger_seconds(step)
	for index: int in controls.size():
		# Under reduced motion the items fade in together, not one after another, so the whole
		# stagger is one 100 ms fade.
		var delay: float = 0.0 if reduced else gap * float(index)
		_add_rise(made, controls[index], distance, duration, delay, index > 0)
	return made


## Counts a number from [param from] to [param to] over [param duration] with [param easing],
## calling [param setter] with each value between (a bar's [code]set_value[/code], or a method
## that writes a label); returns the tween, bound to [param node]. Under [member reduced]
## [param setter] gets [param to] at once.
func count(
		node: Node,
		setter: Callable,
		from: float,
		to: float,
		duration: Duration = Duration.REVEAL,
		easing: Ease = Ease.ENTER,
) -> Tween:
	var made: Tween = tween(node)
	if reduced:
		setter.call(to)
		made.tween_method(setter, to, to, 0.0)
		return made
	apply_ease(made.tween_method(setter, from, to, seconds(duration)), easing)
	return made


## Swells [param control] about its centre to [param peak] times its size and back over
## [param duration] (Enter out, Settle back), after [param delay] seconds; returns the tween. Moves
## the offset transform, so it works inside a Container. Under [member reduced] it fades up from
## [constant REDUCED_FLASH_ALPHA] instead, its size untouched.
func pulse(
		control: Control,
		peak: float,
		duration: Duration = Duration.STAGE,
		delay: float = 0.0,
) -> Tween:
	var made: Tween = tween(control)
	_prepare_scale(control)
	if reduced:
		_add_flash(made, control, delay)
		return made
	var half: float = seconds(duration) * 0.5
	control.offset_transform_scale = Vector2.ONE
	var grown: Tweener = made.tween_property(
			control, ^"offset_transform_scale", Vector2(peak, peak), half
	).set_delay(delay)
	apply_ease(grown, Ease.ENTER)
	apply_ease(made.tween_property(
			control, ^"offset_transform_scale", Vector2.ONE, half
	), Ease.SETTLE)
	return made


## Shakes [param control] sideways by [param distance] base units, there and back twice in four
## steps of about 40 ms, ending in its place; returns the tween. Moves the offset transform. Under
## [member reduced] it fades up from [constant REDUCED_FLASH_ALPHA] instead, never moving.
func shake(control: Control, distance: float = SHAKE_DISTANCE) -> Tween:
	var made: Tween = tween(control)
	control.offset_transform_enabled = true
	control.offset_transform_position = Vector2.ZERO
	if reduced:
		_add_flash(made, control, 0.0)
		return made
	var reach: float = clampf(distance, -MAX_MOVE, MAX_MOVE)
	for share: float in _SHAKE_STEPS:
		apply_ease(made.tween_property(
				control, ^"offset_transform_position:x", reach * share, _SHAKE_STEP_SECONDS
		), Ease.MOVE)
	return made


## Pops [param control] in about its centre: from [param from_scale] times its size to its own,
## with the Settle ease, over [param duration], after [param delay] seconds; returns the tween.
## Under [member reduced] it fades in from transparent over [constant REDUCED_DURATION], at its
## own size.
func pop(
		control: Control,
		from_scale: float = 0.0,
		duration: Duration = Duration.PANEL,
		delay: float = 0.0,
) -> Tween:
	var made: Tween = tween(control)
	_prepare_scale(control)
	if reduced:
		control.offset_transform_scale = Vector2.ONE
		control.modulate.a = 0.0
		apply_ease(made.tween_property(
				control, ^"modulate:a", 1.0, seconds(REDUCED_DURATION)
		).set_delay(delay), Ease.ENTER)
		return made
	control.offset_transform_scale = Vector2(from_scale, from_scale)
	apply_ease(made.tween_property(
			control, ^"offset_transform_scale", Vector2.ONE, seconds(duration)
	).set_delay(delay), Ease.SETTLE)
	return made


## Unfurls [param control] sideways about its centre: its width from nothing to its own, height
## untouched, with the Settle ease over [param duration] after [param delay] seconds; returns the
## tween. Under [member reduced] it fades in from transparent over [constant REDUCED_DURATION].
func unfurl(
		control: Control,
		duration: Duration = Duration.STAGE,
		delay: float = 0.0,
) -> Tween:
	var made: Tween = tween(control)
	_prepare_scale(control)
	if reduced:
		control.offset_transform_scale = Vector2.ONE
		control.modulate.a = 0.0
		apply_ease(made.tween_property(
				control, ^"modulate:a", 1.0, seconds(REDUCED_DURATION)
		).set_delay(delay), Ease.ENTER)
		return made
	control.offset_transform_scale = Vector2(0.0, 1.0)
	apply_ease(made.tween_property(
			control, ^"offset_transform_scale", Vector2.ONE, seconds(duration)
	).set_delay(delay), Ease.SETTLE)
	return made


## Whether [param event] is a press that ends a transition (motion.md, Rules): a key going down
## that isn't an echo, or a pad or mouse button going down. Stick and mouse motion are not.
func is_press(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key: InputEventKey = event
		return key.pressed and not key.echo
	if event is InputEventJoypadButton or event is InputEventMouseButton:
		return event.is_pressed()
	return false


## Records [param t] as part of [param owner]'s sequence, for [method skip_sequence] and
## [method is_playing]; returns [param t]. A tween that ends drops out by itself. Null is ignored.
## While [member instant], [param t] ends here, its callbacks called before this returns, so a
## screen's state after a sequence holds in the same frame.
func track(owner: Node, t: Tween) -> Tween:
	if t == null or not is_instance_valid(owner):
		return t
	if instant:
		skip(t)
		return t
	_prune_sequences()
	var id: int = owner.get_instance_id()
	var tweens: Array = _sequences.get(id, [])
	tweens.append(t)
	_sequences[id] = tweens
	return t


## Ends every tween of [param owner]'s sequence at once, each at its final values with its
## callbacks called; returns whether any was still playing. The owner calls it on a press
## ([method is_press]) and still acts on that press: motion never holds input back.
func skip_sequence(owner: Node) -> bool:
	if owner == null:
		return false
	var id: int = owner.get_instance_id()
	var was_playing: bool = false
	var rounds: int = 0
	# A skipped tween's callback may track another (a sequence's next step); end those too, a
	# bounded number of times, so a step that always tracks a new one can't hang the frame.
	while _is_id_playing(id) and rounds < _MAX_SKIP_ROUNDS:
		rounds += 1
		was_playing = true
		var tweens: Array = _sequences.get(id, [])
		_sequences.erase(id)
		for t: Tween in tweens:
			skip(t)
	_sequences.erase(id)
	return was_playing


## Whether any tween of [param owner]'s sequence is still playing.
func is_playing(owner: Node) -> bool:
	return owner != null and _is_id_playing(owner.get_instance_id())


# Whether a tween tracked under the owner id still plays.
func _is_id_playing(id: int) -> bool:
	for t: Tween in _sequences.get(id, []):
		if t.is_valid() and t.is_running():
			return true
	return false


# Drops every entry whose tweens have all ended, a freed owner's included.
func _prune_sequences() -> void:
	for id: int in _sequences.keys():
		if not _is_id_playing(id):
			_sequences.erase(id)


# Turns on control's offset transform about its centre, for a scale.
func _prepare_scale(control: Control) -> void:
	control.offset_transform_enabled = true
	control.offset_transform_pivot_ratio = Vector2(0.5, 0.5)


# The fade a shown control's pulse or shake becomes under reduced motion: up from
# REDUCED_FLASH_ALPHA to fully shown over REDUCED_DURATION, after delay.
func _add_flash(t: Tween, control: Control, delay: float) -> void:
	control.modulate.a = REDUCED_FLASH_ALPHA
	apply_ease(t.tween_property(
			control, ^"modulate:a", 1.0, seconds(REDUCED_DURATION)
	).set_delay(delay), Ease.ENTER)


# Adds control's rise (see rise()) to tween t as one step, or, when joins_previous, to the step t
# added last, so a stagger's items play together. Tweeners added to t afterwards follow it.
func _add_rise(
		t: Tween,
		control: Control,
		distance: float,
		duration: Duration,
		delay: float,
		joins_previous: bool,
) -> void:
	control.offset_transform_enabled = true
	control.modulate.a = 0.0
	var target: Tween = t.parallel() if joins_previous else t
	if reduced:
		control.offset_transform_position = Vector2.ZERO
		var faded: Tweener = target.tween_property(
				control, ^"modulate:a", 1.0, seconds(REDUCED_DURATION)
		).set_delay(delay)
		apply_ease(faded, Ease.ENTER)
		return
	var length: float = seconds(duration)
	control.offset_transform_position = Vector2(0.0, clampf(distance, -MAX_MOVE, MAX_MOVE))
	var moved: Tweener = target.tween_property(
			control, ^"offset_transform_position", Vector2.ZERO, length
	).set_delay(delay)
	apply_ease(moved, Ease.ENTER)
	var shown: PropertyTweener = t.parallel().tween_property(control, ^"modulate:a", 1.0, length)
	apply_ease(shown.set_delay(delay), Ease.ENTER)
