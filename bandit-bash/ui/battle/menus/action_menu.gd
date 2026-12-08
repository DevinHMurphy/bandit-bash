# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     action_menu.gd
# Author:
# Created:  November 4, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ActionMenu
extends BattlePanel
## The radial action menu around the acting unit (feature 10, CActionMenu6): eight wedges clockwise
## from up, Attack (Staff while a Block or heal staff is held), Use, Wait, Rune, Cancel, Item (the
## Pouch), Shove, Demolish, each with its key beside it. A legal wedge acts on choosing; a greyed
## one shows the game's reason beside it ([WedgeReason]) and does nothing else. Pointing is by the
## mouse, the stick or the arrows, snapped to 45°; a letter acts at once. Holding fast_forward
## peeks: the ring fades so the board shows. Its motion goes through Motion.[br]
## Opened by [BattleController] through [PanelHost] with a [ActionMenu.Request] (or, as before, an
## [code]Array[TurnInputModel.ActionOption][/code], greyed wedges then giving no reason). Choosing
## emits [signal BattlePanel.confirmed] with the option (Item's the Pouch's, a stand-in with no
## targets when nothing in it can be used now); Cancel emits [signal BattlePanel.cancelled]. The
## panel itself holds focus and draws nothing in the slot; the ring sits on the unit. No rules.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

# ============================================================
# INPUT MAP SETUP (Project Settings -> Input Map). Read in _gui_input while the menu has focus:
#   "menu_attack"  -> A          (Attack's wedge, or Staff's: acts at once; greyed, shows why)
#   "menu_use"     -> U          (Use's wedge, as menu_attack)
#   "menu_wait"    -> W          (Wait's wedge, as menu_attack)
#   "menu_rune"    -> V          (Rune's wedge, as menu_attack; V is open_runes elsewhere)
#   "menu_item"    -> I          (Item's wedge, the Pouch, as menu_attack; I is intent_info in IDLE
#                                   and MOVE)
#   "menu_shove"   -> S          (Shove's wedge, as menu_attack)
#   "menu_demolish"-> D          (Demolish's wedge, as menu_attack)
#   The letters have no pad binding: a pad points with the stick or the d-pad and chooses with A.
#   "ui_up" / "ui_down" /        (point at the wedge their held directions make, snapped to 45°:
#   "ui_left" / "ui_right"          up and right together is Use's. Presses only; a release is
#                                   left to the board's pad repeat)
#   (left stick)                 (points at the wedge it is pushed toward, past stick_deadzone)
#   "ui_accept"    -> Enter, A   (chooses the pointed wedge; nothing with none pointed)
#   "fast_forward" -> F, RT      (held: peeks, the ring at peek_alpha; let go, back. Not consumed,
#                                   so the battle sees the release; nothing points or acts while
#                                   it is held)
#   (mouse)                      (hovering a wedge points at it; a click chooses it)
#   "ui_cancel" is the battle's (BattleController steps back); the Cancel wedge emits cancelled.
# ============================================================

## The slot of each wedge, clockwise from up (CActionMenu6).
enum Slot {
	## Attack, or Staff while a Block or heal staff is held.
	ATTACK = 0,
	## Use: a map object.
	USE = 1,
	## Wait.
	WAIT = 2,
	## Rune: the rune menu.
	RUNE = 3,
	## Cancel: back to the move.
	CANCEL = 4,
	## Item: the Pouch.
	ITEM = 5,
	## Shove.
	SHOVE = 6,
	## Demolish.
	DEMOLISH = 7,
}

## Each slot's key action, by [enum Slot] value: [code]project.godot[/code]'s menu letters, and
## Cancel's ui_cancel.
const KEY_ACTIONS: Array[StringName] = [
	&"menu_attack", &"menu_use", &"menu_wait", &"menu_rune", &"ui_cancel", &"menu_item",
	&"menu_shove", &"menu_demolish",
]

## Each slot's action kind, by [enum Slot] value; Cancel has none (-1). Slot 0 is Staff's while a
## staff is held ([member Request.is_staff_held]).
const SLOT_KINDS: Array[int] = [
	TurnInputModel.ActionKind.ATTACK,
	TurnInputModel.ActionKind.USE,
	TurnInputModel.ActionKind.WAIT,
	TurnInputModel.ActionKind.RUNE,
	-1,
	TurnInputModel.ActionKind.ITEM,
	TurnInputModel.ActionKind.SHOVE,
	TurnInputModel.ActionKind.DEMOLISH,
]

## The Cancel wedge's name and glyph key.
const CANCEL_LABEL: String = "Cancel"

# motion.md's radial menu timings. Units: seconds.
const _PLATE_SECONDS: float = 0.18
const _POP_SECONDS: float = 0.16
const _POINT_SECONDS: float = 0.09
const _NOTCH_SECONDS: float = 0.12
const _PEEK_SECONDS: float = 0.12
# The plate's scale as the ring opens (motion.md: grows from 60%).
const _PLATE_FROM: float = 0.6

# Preloaded script used as a type (gdscript.md, Naming).
const MotionScript = preload("res://scripts/autoload/motion.gd")

## The glyphs drawn in the wedges, by action kind name in lower case and "cancel".[br]
## [b]Unset:[/b] the wedges show their names alone.
@export var glyphs: GlyphTable = null

## The ring's opacity while peeking (CActionMenu6Peek: 15%).[br]
## [b]0.0:[/b] the ring vanishes. [b]1.0:[/b] peeking changes nothing.
@export_range(0.0, 1.0, 0.01) var peek_alpha: float = 0.15

# ASSUMPTION: (P24 423) the arrows and d-pad point by the vector they hold together, the stick by
# its axes past this deadzone; no board gives a deadzone.
## How far the left stick must be pushed before it points.[br]
## [b]0.0:[/b] any push points. [b]1.0:[/b] only a full push.
@export_range(0.0, 1.0, 0.05) var stick_deadzone: float = 0.5

var _request: Request = null
var _options_by_slot: Dictionary[int, TurnInputModel.ActionOption] = {}
var _reasons_by_slot: Dictionary[int, String] = {}
var _wedges: Array[ActionWedge] = []
var _pointed: int = -1
var _is_peeking: bool = false

# The arrows held, from their own events (a pushed event never reaches the Input singleton), and
# the stick as its last motion events left it.
var _held: Dictionary[StringName, bool] = {}
var _stick: Vector2 = Vector2.ZERO

var _open_tween: Tween = null
var _peek_tween: Tween = null
var _notch_tween: Tween = null
var _wedge_tweens: Dictionary[int, Tween] = {}

@onready var _ring: ActionRing = %Ring
@onready var _reason: WedgeReason = _ring.get_reason()


func _gui_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	# ASSUMPTION: (P24 431) Peek is fast_forward (F, RT) held in the menu; nothing points or acts.
	if event.is_action(&"fast_forward"):
		peek(event.is_action_pressed(&"fast_forward"))
		return
	if _is_peeking:
		return
	for slot: int in KEY_ACTIONS.size():
		if slot != Slot.CANCEL and event.is_action_pressed(KEY_ACTIONS[slot]):
			press_key(slot)
			accept_event()
			return
	if event.is_action_pressed(&"ui_accept"):
		if _pointed >= 0:
			choose(_pointed)
		accept_event()
		return
	var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	if motion != null and (motion.axis == JOY_AXIS_LEFT_X or motion.axis == JOY_AXIS_LEFT_Y):
		if motion.axis == JOY_AXIS_LEFT_X:
			_stick.x = motion.axis_value
		else:
			_stick.y = motion.axis_value
		if _stick.length() > stick_deadzone:
			point_toward(_stick)
		accept_event()
		return
	for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right"]:
		if motion == null and event.is_action(action):
			_held[action] = event.is_action_pressed(action)
			if _held[action]:
				point_toward(_held_vector())
				accept_event()
			return


## [param payload]: a [ActionMenu.Request], or an [code]Array[TurnInputModel.ActionOption][/code].
func open_with(payload: Variant) -> void:
	_request = payload as Request
	if _request == null:
		_request = Request.new()
		var listed: Array = payload
		_request.options.assign(listed)
	_options_by_slot.clear()
	_reasons_by_slot.clear()
	# ASSUMPTION: (P24 422) no wedge is pointed on opening, so accept alone does nothing.
	_pointed = -1
	_wedges = _ring.build()
	if _wedges.size() != ActionWedge.SLOT_COUNT:
		return
	_fill_slots()
	for slot: int in _wedges.size():
		var wedge: ActionWedge = _wedges[slot]
		var kind: int = _kind_of(slot)
		var key: String = "cancel"
		if kind >= 0:
			key = TurnInputModel.ActionKind.find_key(kind)
		wedge.label_text = CANCEL_LABEL if kind < 0 else TurnInputModel.ACTION_LABELS[kind]
		wedge.glyph_text = "" if glyphs == null else glyphs.glyph_text(key.to_lower())
		wedge.set_key_action(KEY_ACTIONS[slot])
		wedge.is_greyed = slot != Slot.CANCEL and not _options_by_slot.has(slot)
		wedge.mouse_entered.connect(_on_wedge_mouse_entered.bind(slot))
		wedge.pressed.connect(_on_wedge_pressed.bind(slot))
	_place_ring()
	_play_open()


func focus_first() -> void:
	grab_focus()


## The legal options, one per wedge that acts, in slot order (Swap has no wedge: the Pouch shows
## it).
func get_options() -> Array[TurnInputModel.ActionOption]:
	var listed: Array[TurnInputModel.ActionOption] = []
	for slot: int in ActionWedge.SLOT_COUNT:
		if _options_by_slot.has(slot):
			listed.append(_options_by_slot[slot])
	return listed


## The wedges of [method get_options], in its order, for tests that press them.
func get_rows() -> Array[Button]:
	var rows: Array[Button] = []
	for slot: int in ActionWedge.SLOT_COUNT:
		if _options_by_slot.has(slot):
			rows.append(_wedges[slot])
	return rows


## Every wedge, by [enum Slot].
func get_wedges() -> Array[ActionWedge]:
	return _wedges.duplicate()


## The ring around the unit.
func get_ring() -> ActionRing:
	return _ring


## The slot of the wedge [param kind] is in; -1 when no wedge shows it (Swap; Attack while Staff
## holds the slot, and the other way round).
func slot_of(kind: TurnInputModel.ActionKind) -> int:
	for slot: int in ActionWedge.SLOT_COUNT:
		if _kind_of(slot) == kind:
			return slot
	return -1


## The pointed wedge's slot; -1 with none.
func get_pointed() -> int:
	return _pointed


## The reason shown beside the pointed wedge; empty while none shows.
func get_shown_reason() -> String:
	return _reason.get_reason()


## Why the wedge in [param slot] is greyed; empty for a legal wedge, Cancel, or a greyed one with
## no reason given.
func reason_of(slot: int) -> String:
	return _reasons_by_slot.get(slot, "")


## Whether the wedge in [param slot] acts when chosen.
func is_legal(slot: int) -> bool:
	return slot == Slot.CANCEL or _options_by_slot.has(slot)


## Whether the ring is faded for a peek.
func is_peeking() -> bool:
	return _is_peeking


## Points at the wedge in [param slot] (-1: none): it slides out and turns gold, the notch turns to
## it, and a greyed one shows its reason. Emits [signal BattlePanel.highlighted] with the slot.
## Returns whether the pointed wedge changed.
func point(slot: int) -> bool:
	if slot == _pointed or slot >= _wedges.size():
		return false
	var previous: int = _pointed
	_pointed = slot
	if previous >= 0:
		_animate_wedge(previous, false)
	if slot >= 0:
		_animate_wedge(slot, true)
		_animate_notch(_wedges[slot].get_direction_angle())
	_show_reason()
	highlighted.emit(slot)
	return true


## Points at the wedge [param direction] leans toward, snapped to the nearest of the eight; a zero
## vector points at nothing new.
func point_toward(direction: Vector2) -> bool:
	if direction.is_zero_approx():
		return false
	var turned: float = direction.angle() + PI * 0.5
	return point(posmod(roundi(turned / ActionWedge.SLOT_ANGLE), ActionWedge.SLOT_COUNT))


## A letter for the wedge in [param slot]: a legal wedge acts at once, a greyed one is pointed at,
## showing why.
func press_key(slot: int) -> void:
	# ASSUMPTION: (P24 430) a letter on a greyed wedge points at it, showing why, and does no more.
	if is_legal(slot):
		choose(slot)
	else:
		point(slot)


## Chooses the wedge in [param slot]: Cancel emits [signal BattlePanel.cancelled], a legal wedge
## [signal BattlePanel.confirmed] with its option; a greyed one is only pointed at. The opening's
## motion ends at once, so the press is never held back.
func choose(slot: int) -> void:
	_skip(_open_tween)
	if slot == Slot.CANCEL:
		cancelled.emit()
		return
	if not _options_by_slot.has(slot):
		point(slot)
		return
	confirmed.emit(_options_by_slot[slot])


## Starts or ends a peek: the ring and its key chips fade to [member peek_alpha] while
## [param is_on], and back to full when let go.
func peek(is_on: bool) -> void:
	if is_on == _is_peeking:
		return
	_is_peeking = is_on
	if _peek_tween != null and _peek_tween.is_valid():
		_peek_tween.kill()
	var target: float = peek_alpha if is_on else 1.0
	var motion: Node = _motion()
	if motion == null:
		_ring.modulate.a = target
		return
	var reduced: bool = motion.get(&"reduced")
	_peek_tween = motion.call(&"tween", _ring)
	var length: float = motion.call(&"seconds", MotionScript.Duration.INSTANT) if reduced else (
			_PEEK_SECONDS
	)
	motion.call(&"apply_ease", _peek_tween.tween_property(
			_ring, ^"modulate:a", target, length
	), MotionScript.Ease.ENTER)


# Which option or reason each slot shows: slot 0 is Staff's while a staff is held; Item's option
# is the Pouch's, a stand-in when nothing in it can be used now.
func _fill_slots() -> void:
	# ASSUMPTION: (P24 433) Swap has no wedge (the Pouch shows it); Item opens the Pouch whenever
	# it holds anything, a stand-in option when nothing in it can be used now.
	var by_kind: Dictionary[int, TurnInputModel.ActionOption] = {}
	for option: TurnInputModel.ActionOption in _request.options:
		by_kind[option.kind] = option
	for slot: int in ActionWedge.SLOT_COUNT:
		var kind: int = _kind_of(slot)
		if kind < 0:
			continue
		if by_kind.has(kind):
			_options_by_slot[slot] = by_kind[kind]
		elif kind == TurnInputModel.ActionKind.ITEM and _request.is_pouch_filled:
			_options_by_slot[slot] = TurnInputModel.ActionOption.new(
					TurnInputModel.ActionKind.ITEM
			)
		if not _options_by_slot.has(slot):
			_reasons_by_slot[slot] = _request.refusals.get(kind, "")


# The kind in slot: SLOT_KINDS', with Staff in slot 0 while a staff is held; -1 for Cancel.
func _kind_of(slot: int) -> int:
	# ASSUMPTION: (P24 432) Staff takes Attack's slot and A while a Block or heal staff is held; a
	# Sidearm attack by that unit then has no wedge.
	if slot == Slot.ATTACK and _request != null and _request.is_staff_held:
		return TurnInputModel.ActionKind.STAFF
	return SLOT_KINDS[slot]


# The arrows held, as one vector: up and right together lean up-right.
func _held_vector() -> Vector2:
	var vector: Vector2 = Vector2.ZERO
	if _held.get(&"ui_up", false):
		vector.y -= 1.0
	if _held.get(&"ui_down", false):
		vector.y += 1.0
	if _held.get(&"ui_left", false):
		vector.x -= 1.0
	if _held.get(&"ui_right", false):
		vector.x += 1.0
	return vector


# Centres the ring on the request's anchor, or on the panel's slot with none, inside the screen.
func _place_ring() -> void:
	# ASSUMPTION: (P24 420) the ring sits on top of the screen, centred on the unit and kept inside
	# the screen; the panel holds focus and draws nothing in its slot.
	var bounds: Rect2 = get_viewport_rect()
	var at: Vector2 = _request.anchor if _request.has_anchor else get_global_rect().get_center()
	_ring.centre_on(at, bounds)


# The reason beside the pointed wedge when it is greyed and has one; hidden otherwise.
func _show_reason() -> void:
	var reason: String = reason_of(_pointed)
	if _pointed < 0 or reason.is_empty():
		_reason.hide_reason()
		return
	var wedge: ActionWedge = _wedges[_pointed]
	_reason.show_reason(reason, wedge.get_tip_anchor(), wedge.get_direction())


# The opening (motion.md): the plate grows from 60% and the wedges pop out clockwise from Attack,
# 20 ms apart; under reduced motion, a fade alone. With no Motion, the ring shows at once.
func _play_open() -> void:
	var motion: Node = _motion()
	if motion == null:
		return
	var reduced: bool = motion.get(&"reduced")
	_open_tween = motion.call(&"tween", _ring)
	_ring.modulate.a = 0.0
	# ASSUMPTION: (P24 434) motion.md's radial menu timings; reduced motion is a fade alone.
	if reduced:
		var fade: float = motion.call(&"seconds", MotionScript.Duration.INSTANT)
		_open_tween.tween_property(_ring, ^"modulate:a", 1.0, fade)
		return
	_ring.plate_scale = _PLATE_FROM
	_open_tween.set_parallel(true)
	motion.call(&"apply_ease", _open_tween.tween_property(
			_ring, ^"plate_scale", 1.0, _PLATE_SECONDS
	), MotionScript.Ease.ENTER)
	motion.call(&"apply_ease", _open_tween.tween_property(
			_ring, ^"modulate:a", 1.0, _PLATE_SECONDS
	), MotionScript.Ease.ENTER)
	var gap: float = motion.call(&"stagger_seconds", MotionScript.Stagger.RADIAL_WEDGES)
	for slot: int in _wedges.size():
		var wedge: ActionWedge = _wedges[slot]
		wedge.scale = Vector2.ZERO
		motion.call(&"apply_ease", _open_tween.tween_property(
				wedge, ^"scale", Vector2.ONE, _POP_SECONDS
		).set_delay(gap * float(slot)), MotionScript.Ease.SETTLE)


# A wedge pointed at (is_pointed) slides out 6 and turns gold, or back; under reduced motion it
# only changes colour, over Motion's reduced fade.
func _animate_wedge(slot: int, is_pointed: bool) -> void:
	var wedge: ActionWedge = _wedges[slot]
	var old: Tween = _wedge_tweens.get(slot, null)
	if old != null and old.is_valid():
		old.kill()
	var weight: float = 1.0 if is_pointed else 0.0
	var motion: Node = _motion()
	var reduced: bool = motion != null and motion.get(&"reduced")
	var slide: float = wedge.slide_distance if is_pointed and not reduced else 0.0
	if motion == null:
		wedge.point_weight = weight
		wedge.slide = slide
		return
	var t: Tween = motion.call(&"tween", wedge)
	t.set_parallel(true)
	var length: float = motion.call(&"seconds", MotionScript.Duration.INSTANT) if reduced else (
			_POINT_SECONDS
	)
	motion.call(&"apply_ease", t.tween_property(wedge, ^"point_weight", weight, length),
			MotionScript.Ease.ENTER)
	if reduced:
		wedge.slide = 0.0
	else:
		motion.call(&"apply_ease", t.tween_property(wedge, ^"slide", slide, length),
				MotionScript.Ease.ENTER)
	_wedge_tweens[slot] = t


# The notch turns to angle the short way round (Move ease), or shows there at once under reduced
# motion.
func _animate_notch(angle: float) -> void:
	if _notch_tween != null and _notch_tween.is_valid():
		_notch_tween.kill()
	var motion: Node = _motion()
	var target: float = _ring.notch_angle + angle_difference(_ring.notch_angle, angle)
	if _ring.notch_weight <= 0.0:
		_ring.notch_angle = angle
		target = angle
	if motion == null or motion.get(&"reduced"):
		_ring.notch_angle = target
		_ring.notch_weight = 1.0
		return
	_notch_tween = motion.call(&"tween", _ring)
	_notch_tween.set_parallel(true)
	motion.call(&"apply_ease", _notch_tween.tween_property(
			_ring, ^"notch_angle", target, _NOTCH_SECONDS
	), MotionScript.Ease.MOVE)
	_notch_tween.tween_property(_ring, ^"notch_weight", 1.0, _NOTCH_SECONDS)


# Ends t at once through Motion's skip; nothing with no Motion or no tween.
func _skip(t: Tween) -> void:
	var motion: Node = _motion()
	if motion != null and t != null:
		motion.call(&"skip", t)


# The Motion autoload, reached as a node so this script compiles in --script runs; null there.
func _motion() -> Node:
	return get_node_or_null(^"/root/Motion") if is_inside_tree() else null


func _on_wedge_mouse_entered(slot: int) -> void:
	if not _is_peeking:
		point(slot)


func _on_wedge_pressed(slot: int) -> void:
	if not _is_peeking:
		choose(slot)


## What the battle opens the menu with: the legal options, the reasons for the rest, where the unit
## stands on screen, and whether slot 0 is Staff's.
class Request:
	extends RefCounted

	## The legal actions ([method TurnInputModel.actions_at]).
	var options: Array[TurnInputModel.ActionOption] = []
	## Why each greyed action is refused ([method TurnInputModel.refusals_at]).
	var refusals: Dictionary[TurnInputModel.ActionKind, String] = {}
	## The unit's tile centre on screen, in the canvas's space, which the ring centres on.
	var anchor: Vector2 = Vector2.ZERO
	## Whether [member anchor] is set; without it the ring centres on the panel's slot.
	var has_anchor: bool = false
	## Whether the held weapon is a Block or heal staff: slot 0 is Staff's, with A.
	var is_staff_held: bool = false
	## Whether the Pouch holds anything: Item acts, opening it, even with nothing usable now.
	var is_pouch_filled: bool = false
