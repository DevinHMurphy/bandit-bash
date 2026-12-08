# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     key_recruit_picker.gd
# Author:
# Created:  December 2, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name KeyRecruitPicker
extends RewardPicker
## A Key combat's recruit pick in a modal ([enum Step]): the seat's own recruits and Skip
## ([RecruitPickPanel]); with a full army, which unit leaves ([EventChooser], the commander greyed
## out) and where each of its items goes ([EventHandOverPanel], opened at Best fit). The take goes
## as one [KeyRecruitCommand], Skip as another, through a [CampaignLink]; once either resolves the
## pick is settled, its row leaves the list and its facts play ([CampaignPlayback]). A refusal
## shows its reason and changes nothing. Back, or ui_cancel, steps back, closing it untouched from
## the cards. The cards deal in as it opens ([method RunMotion.deal_cards]).
##
## @tutorial(Starting armies plan): docs/plans/2026-12-02-starting-armies.md

# ============================================================
# INPUT MAP SETUP (built-in ui_* actions; read through the GUI, except where noted):
#   "ui_left" / "ui_right" -> Left / Right arrows; d-pad, left stick   (CARDS: along the cards and
#                             Skip, the ends stopping; HAND_OVER: along a row's places)
#   "ui_up" / "ui_down"    -> Up / Down arrows; d-pad, left stick      (CARDS: between the row and
#                             Back; REPLACE: the unit column; HAND_OVER: rows and buttons)
#   "ui_accept"            -> Enter, Space; pad A [Cross]              (press the focused choice)
#   "ui_cancel"            -> Esc; pad B [Circle] (read in _input while shown:
#                             steps back, as Back does; taken first, so the pause menu doesn't
#                             open over it)
#   Any key, pad button or click first ends the cards' motion (Motion.skip_sequence).
#   Mouse: clicks on the same buttons; the backdrop takes clicks outside the panel.
# Hint contexts: PICK on the cards and the hand-over, HEIRLOOM (a column) on the unit to replace.
# ============================================================

# --- Pick step (meaningful only while the picker shows, after open()) ------------------------
# CARDS:     the recruits and Skip, Back below. A card with room in the army sends the take; with
#            a full army -> REPLACE. Skip sends the skip. Back closes (cancelled).
# REPLACE:   the army's units, the commander greyed out. A unit holding no item sends the take;
#            any other -> HAND_OVER. Back -> CARDS.
# HAND_OVER: the leaving unit's items, each placed (Best fit to start), Best fit, Confirm and Back.
#            Confirm sends the take; Back -> REPLACE.
# A send that resolves closes the picker (resolved); one refused stays on its step, saying why.
# ui_cancel acts as Back in every step.
## Which question the picker asks.
enum Step {
	## The recruits and Skip.
	CARDS = 0,
	## Which unit the recruit replaces.
	REPLACE = 1,
	## Where each of the leaving unit's items goes.
	HAND_OVER = 2,
}

# The notes after a take or a skip are worded as the item pick's.
## The overlay's status line after a take: [code]%s[/code] the recruit's name.
const TAKEN_FORMAT: String = "%s joined the army."

## The overlay's status line after a skip.
const SKIPPED_TEXT: String = "Skipped the recruit pick."

## How dark the backdrop over the Rewards stage is.[br]
## [b]0.0:[/b] no dimming; [b]1.0:[/b] the stage hidden. 0.6 matches the [PlacementPanel]'s.
@export_range(0.0, 1.0, 0.05) var backdrop_alpha: float = 0.6

var _seat: int = 0
var _link: CampaignLink = null
var _step: Step = Step.CARDS
# The recruit chosen, by its index in the pick; KeyRecruitCommand.SKIP before a card is pressed.
var _index: int = KeyRecruitCommand.SKIP
# The unit the recruit replaces; empty while none is chosen or the army has room.
var _replaced_id: String = ""

@onready var _backdrop: ColorRect = %Backdrop
@onready var _pick_panel: RecruitPickPanel = %RecruitPickPanel
@onready var _chooser: EventChooser = %EventChooser
@onready var _hand_over: EventHandOverPanel = %EventHandOverPanel
@onready var _status_label: Label = %Status
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_backdrop.color = UiTokens.with_alpha(UiTokens.BG, backdrop_alpha)
	_pick_panel.recruit_chosen.connect(_on_pick_panel_recruit_chosen)
	_pick_panel.skip_chosen.connect(_on_pick_panel_skip_chosen)
	_chooser.entry_chosen.connect(_on_chooser_entry_chosen)
	_chooser.cancelled.connect(_on_chooser_cancelled)
	_hand_over.hand_over_chosen.connect(_on_hand_over_hand_over_chosen)
	_hand_over.cancelled.connect(_on_hand_over_cancelled)
	_back_button.pressed.connect(_on_back_button_pressed)
	var self_path: NodePath = _back_button.get_path_to(_back_button)
	_back_button.focus_neighbor_bottom = self_path
	_back_button.focus_neighbor_left = self_path
	_back_button.focus_neighbor_right = self_path


func _exit_tree() -> void:
	if _link != null:
		_link.close()


func _input(event: InputEvent) -> void:
	if Motion.is_press(event):
		Motion.skip_sequence(self)
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		step_back()


func open(_reward: VictoryReward, seat: int) -> void:
	_seat = seat
	if _link != null:
		_link.close()
	_link = CampaignLink.new(CampaignService.session, seat, CampaignService.submit_command)
	_link.refused.connect(_on_link_refused)
	_status_label.text = ""
	visible = true
	var pick: KeyRecruit = _pick()
	if pick == null or pick.is_resolved:
		_status_label.text = "This recruit pick couldn't be read; see the log."
		_show_only(null)
		_back_button.visible = true
		_back_button.grab_focus()
		return
	_show_cards(0)
	# The cards deal in as the picker opens, not on a step back to them (motion.md, Reward pick).
	var row: Array[Control] = []
	for card: RewardCard in _pick_panel.get_cards():
		row.append(card)
	row.append(_pick_panel.get_skip_button())
	Motion.track(self, RunMotion.deal_cards(row))


## PICK on the cards and the hand-over, which move every way; HEIRLOOM on the unit column, which
## moves up and down. A key of the overlay's [ScreenHints] actions.
func get_hint_context() -> StringName:
	return &"HEIRLOOM" if _step == Step.REPLACE else &"PICK"


## Goes back one step, or closes the picker untouched from the cards ([signal cancelled]).
func step_back() -> void:
	match _step:
		Step.HAND_OVER:
			_show_replace()
		Step.REPLACE:
			_show_cards(_index)
		Step.CARDS:
			visible = false
			cancelled.emit()


## The step shown.
func get_step() -> Step:
	return _step


## The recruits and Skip, for tests.
func get_pick_panel() -> RecruitPickPanel:
	return _pick_panel


## The unit the recruit replaces, asked at [constant Step.REPLACE], for tests.
func get_chooser() -> EventChooser:
	return _chooser


## The leaving unit's items, placed at [constant Step.HAND_OVER], for tests.
func get_hand_over_panel() -> EventHandOverPanel:
	return _hand_over


## The Back button under the cards, for tests.
func get_back_button() -> Button:
	return _back_button


## The status line, for tests.
func get_status_text() -> String:
	return _status_label.text


# The seat's pick as saved; null with no session or no pick.
func _pick() -> KeyRecruit:
	var session: CampaignSession = CampaignService.session
	if session == null or session.run == null:
		return null
	return KeyRecruit.pending(session.run.seat_run(_seat))


# The recruit chosen, as it joins; null before a card is pressed.
func _joining() -> RecruitOffer:
	var pick: KeyRecruit = _pick()
	if pick == null or _index < 0 or _index >= pick.recruits.size():
		return null
	return pick.recruits[_index]


func _seat_run() -> SeatRun:
	return CampaignService.session.run.seat_run(_seat)


# Shows shown alone of the three steps' panels (null: none), Back only with the cards.
func _show_only(shown: Control) -> void:
	for panel: Control in [_pick_panel, _chooser, _hand_over]:
		panel.visible = panel == shown
	_back_button.visible = shown == _pick_panel


func _show_cards(focus_index: int) -> void:
	_step = Step.CARDS
	_replaced_id = ""
	_show_only(_pick_panel)
	_pick_panel.show_pick(_pick(), _seat_run(), EffectCatalog.index())
	_pick_panel.link_below(_back_button)
	var cards: Array[RewardCard] = _pick_panel.get_cards()
	var top: Control = _pick_panel.get_skip_button() if cards.is_empty() else cards[0]
	_back_button.focus_neighbor_top = _back_button.get_path_to(top)
	if not _pick_panel.focus_card(focus_index):
		_pick_panel.get_skip_button().grab_focus()
	hint_context_changed.emit()


func _show_replace() -> void:
	_step = Step.REPLACE
	_replaced_id = ""
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var seat_run: SeatRun = _seat_run()
	var joining: RecruitOffer = _joining()
	_show_only(_chooser)
	_chooser.show_entries(
			EventScreenModel.leaving_question(
					RecruitOfferCard.title_of(joining.unit, catalog), seat_run, catalog
			),
			EventScreenModel.leaving_entries(CampaignService.session.run, _seat, catalog)
	)
	hint_context_changed.emit()


func _show_hand_over() -> void:
	_step = Step.HAND_OVER
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var seat_run: SeatRun = _seat_run()
	_show_only(_hand_over)
	_hand_over.show_hand_over(
			seat_run, seat_run.unit(_replaced_id), _joining(), false, catalog
	)
	# Opened at Best fit, as the Guildhall's hand-over opens.
	_hand_over.best_fit()
	_hand_over.focus_first()
	hint_context_changed.emit()


# Sends the take of the chosen recruit, replacing _replaced_id (empty: none) with every one of its
# items placed by hand_over.
func _send_take(hand_over: Dictionary[String, int]) -> void:
	var command: KeyRecruitCommand = KeyRecruitCommand.new(_seat, _index, _replaced_id)
	command.hand_over = hand_over
	var joining: RecruitOffer = _joining()
	var shown: String = RecruitOfferCard.title_of(joining.unit, EffectCatalog.index())
	_link.send(command, func(_batch: CampaignBatch) -> void: _settle(TAKEN_FORMAT % [shown]))


# Settles the pick: its facts play, the picker closes and reports note.
func _settle(note: String) -> void:
	CampaignPlayback.play_pending(CampaignService.session)
	visible = false
	resolved.emit(note)


func _on_link_refused(reason: String) -> void:
	if visible:
		_status_label.text = "Can't do that: %s." % [reason]


func _on_pick_panel_recruit_chosen(index: int) -> void:
	_index = index
	_status_label.text = ""
	if Guildhall.is_army_full(CampaignService.session.run, _seat, EffectCatalog.index()):
		_show_replace()
		return
	var none: Dictionary[String, int] = {}
	_send_take(none)


func _on_pick_panel_skip_chosen() -> void:
	_status_label.text = ""
	_link.send(
			KeyRecruitCommand.new(_seat, KeyRecruitCommand.SKIP),
			func(_batch: CampaignBatch) -> void: _settle(SKIPPED_TEXT)
	)


# A unit holding no item leaves at once; any other asks where its items go. A unit the seat no
# longer has goes as named, for the rules to refuse by name.
func _on_chooser_entry_chosen(unit_id: String) -> void:
	_replaced_id = unit_id
	_status_label.text = ""
	var leaving: UnitInstance = _seat_run().unit(unit_id)
	if leaving == null or leaving.item_ids().is_empty():
		var none: Dictionary[String, int] = {}
		_send_take(none)
		return
	_show_hand_over()


func _on_chooser_cancelled() -> void:
	step_back()


# Every item named, as the command needs, not the panel's compacted hand-over.
func _on_hand_over_hand_over_chosen(_compacted: Dictionary) -> void:
	_send_take(_hand_over.get_hand_over())


func _on_hand_over_cancelled() -> void:
	step_back()


func _on_back_button_pressed() -> void:
	step_back()
