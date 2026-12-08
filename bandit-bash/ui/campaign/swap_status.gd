# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     swap_status.gd
# Author:
# Created:  November 23, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name SwapStatus
extends VBoxContainer
## The co-op unit swaps in the campaign map's side panel, for the viewer: a line per teammate
## with an open proposal or an accepted swap ([method SwapText.status_line]), then, while one
## waits for the viewer's answer, where to answer it ([constant ANSWER_HINT]), so it is seen
## without opening the [SwapPanel]. Hidden when there is none, and always in solo. A Steam name
## that arrives late redraws the lines. Reads no input and never takes focus. A teammate's offer
## arriving after the first show slides it in with one gold border pulse ([method play_offer]),
## tracked here ([method Motion.track]).
##
## @tutorial(Unit swaps): docs/design/coop-unit-swaps.md

## The last line while a teammate's proposal waits for the viewer: how to reach the [SwapPanel].
const ANSWER_HINT: String = "Answer in Army, then Swaps."

## How far right of its place an arriving offer starts, sliding in (motion.md, Co-op: swap offer).
## [b]Units:[/b] base units, cut to Motion's longest move. [b]0:[/b] a fade alone. Ignored under
## reduced motion.
@export_range(0.0, 24.0, 1.0) var offer_slide: float = 24.0

## How thick the border is that pulses once as an offer arrives, drawn in the
## [code]accent[/code] token inside the edge. [b]Units:[/b] base units.
# ASSUMPTION: (P24 512) the focus ring's 2-unit accent border; no board gives the pulse's width.
@export_range(1.0, 4.0, 0.5) var pulse_width: float = 2.0

# The run and viewer last shown, the lines drawn again from them when Steam reports a name late;
# null before show_swaps.
var _run: CampaignRunState = null
var _viewer: int = CampaignData.HOST_SEAT
# The teammates whose proposal waited for the viewer when last shown, and whether anything was
# shown yet: an offer is new against them.
var _waiting_partners: PackedInt32Array = []
var _has_shown: bool = false
# The pulsing border's opacity: 0 at rest.
var _pulse_alpha: float = 0.0

@onready var _lines_label: Label = %Lines


# Follows late Steam names while in the tree, so a status taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	visible = false


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


func _draw() -> void:
	if _pulse_alpha <= 0.0:
		return
	var colour: Color = UiTokens.with_alpha(UiTokens.ACCENT, _pulse_alpha)
	draw_rect(Rect2(Vector2.ZERO, size).grow(-pulse_width * 0.5), colour, false, pulse_width)


## Shows [param run]'s swaps for [param viewer]; hides when none names the viewer. A teammate's
## proposal newly waiting for the same viewer since the last show plays [method play_offer].
func show_swaps(run: CampaignRunState, viewer: int) -> void:
	var was_waiting: PackedInt32Array = _waiting_partners
	var had_shown: bool = _has_shown and viewer == _viewer
	_run = run
	_viewer = viewer
	_has_shown = true
	_waiting_partners = PackedInt32Array()
	var lines: PackedStringArray = []
	var is_waiting: bool = false
	if run != null and run.seats.size() > 1:
		for partner: int in run.seat_numbers():
			if partner == viewer:
				continue
			var line: String = SwapText.status_line(run, viewer, partner)
			if not line.is_empty():
				lines.append(line)
			if (
					SwapText.status_of(run, viewer, partner)
					== SwapText.PairStatus.PROPOSED_TO_VIEWER
			):
				is_waiting = true
				_waiting_partners.append(partner)
	if is_waiting:
		lines.append(ANSWER_HINT)
	_lines_label.text = "\n".join(lines)
	visible = not lines.is_empty()
	var arrived: bool = false
	for partner: int in _waiting_partners:
		arrived = arrived or not was_waiting.has(partner)
	if had_shown and arrived:
		Motion.track(self, play_offer())


## Plays an offer arriving (motion.md, Co-op: swap offer): the status slides in from
## [member offer_slide] to the right and fades in over Motion's Panel, its border pulsing gold
## once; returns the tween. Under reduced motion it fades in, the border pulsing over 100 ms. Never
## takes focus.
func play_offer() -> Tween:
	# ASSUMPTION: (P24 516) this status is motion.md's offer card; no card or answer hint is added.
	var reduced: bool = Motion.reduced
	var length: float = Motion.seconds(
			Motion.REDUCED_DURATION if reduced else Motion.Duration.PANEL
	)
	offset_transform_enabled = true
	offset_transform_position = Vector2(
			0.0 if reduced else clampf(offer_slide, 0.0, Motion.MAX_MOVE), 0.0
	)
	modulate.a = 0.0
	var made: Tween = Motion.tween(self).set_parallel(true)
	Motion.apply_ease(made.tween_property(
			self, ^"offset_transform_position", Vector2.ZERO, length
	), Motion.Ease.ENTER)
	Motion.apply_ease(made.tween_property(self, ^"modulate:a", 1.0, length), Motion.Ease.ENTER)
	_set_pulse(0.0)
	Motion.apply_ease(made.tween_method(_set_pulse, 0.0, 1.0, length * 0.5), Motion.Ease.ENTER)
	var faded: MethodTweener = made.tween_method(_set_pulse, 1.0, 0.0, length * 0.5)
	Motion.apply_ease(faded.set_delay(length * 0.5), Motion.Ease.EXIT)
	return made


## The pulsing border's opacity now: 0 at rest. For tests.
func get_pulse_alpha() -> float:
	return _pulse_alpha


## The lines shown, in seat order, then [constant ANSWER_HINT] when it shows, for tests.
func get_lines() -> PackedStringArray:
	if _lines_label.text.is_empty():
		return PackedStringArray()
	return _lines_label.text.split("\n")


func _set_pulse(alpha: float) -> void:
	_pulse_alpha = alpha
	queue_redraw()


# Steam reported a name late: the lines again, from the run last shown.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if _run != null:
		show_swaps(_run, _viewer)
