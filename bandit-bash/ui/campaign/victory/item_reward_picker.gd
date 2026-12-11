# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     item_reward_picker.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name ItemRewardPicker
extends RewardPicker
## The picker of an item pick or a search pick ([ItemPickReward]): the offers and Skip
## ([ItemPickPanel]) under the reward's title in a modal, Compare ([ItemPickCompare]) on the focused
## offer, then where a taken item goes ([PlacementPanel]). A take with its placement goes as one
## command of the reward's ([method ItemPickReward.take_command]), Skip as another, through a
## [CampaignLink]; once either resolves the pick is settled, its row leaves the list, and its facts
## play ([CampaignPlayback]: the take and the scrap sound). A refusal shows its reason and changes
## nothing. Back, or ui_cancel, closes it untouched. The cards deal in as it opens and the chosen
## one lifts while it is placed ([RunMotion]).
##
## @tutorial(UL5 plan): docs/plans/2026-11-19-ul5-victory-sequence.md

# ============================================================
# INPUT MAP SETUP (named actions in project.godot; built-in ui_* actions through the GUI, except
# where noted):
#   "ui_left" / "ui_right" -> Left / Right arrows; d-pad, left stick   (ITEM: along the offers
#                             and Skip, the ends stopping; between Compare and Back)
#   "ui_up" / "ui_down"    -> Up / Down arrows; d-pad, left stick      (ITEM: between the row and
#                             the buttons; PLACE: the panel's column)
#   "ui_accept"            -> Enter, Space; pad A [Cross]              (press the focused choice)
#   "compare_item"         -> C; pad X [Square]  (read in _input in ITEM: Compare on the focused
#                             offer, the first with none focused; COMPARE: the pane's own)
#   "ui_cancel"            -> Esc; pad B [Circle] (read in _input in ITEM: closes the picker;
#                             PLACE and COMPARE: their panel reads it first and steps back;
#                             taken first, so the pause menu doesn't open over it)
#   Any key, pad button or click first ends the cards' motion (Motion.skip_sequence).
#   Mouse: clicks on the same buttons; the backdrop takes clicks outside the panel.
# Hint contexts: ITEM while the offers show (PICK's moves and Compare), COMPARE while Compare
# shows, PLACE while the placement panel shows.
# ============================================================

## The action that opens Compare on the focused offer (P24 389).
const COMPARE_ACTION: StringName = &"compare_item"

## How dark the backdrop over the Rewards stage is.[br]
## [b]0.0:[/b] no dimming; [b]1.0:[/b] the stage hidden. 0.6 matches the [PlacementPanel]'s.
@export_range(0.0, 1.0, 0.05) var backdrop_alpha: float = 0.6

var _reward: ItemPickReward = null
var _seat: int = 0
var _model: CombatResultsModel = null
var _link: CampaignLink = null
# The reward's pick and its offers' definitions, as _model read them; null and empty unread.
var _pick: ItemPick = null
var _offers: Array[ItemDefinition] = []

# The offer the placement panel is placing or Compare compares; ItemPickCommand.SKIP while both
# are closed.
var _offer_index: int = ItemPickCommand.SKIP

@onready var _backdrop: ColorRect = %Backdrop
@onready var _pick_panel: ItemPickPanel = %ItemPickPanel
@onready var _status_label: Label = %Status
@onready var _compare_button: Button = %CompareButton
@onready var _back_button: Button = %BackButton
@onready var _compare: ItemPickCompare = %ItemPickCompare
@onready var _placement_panel: PlacementPanel = %PlacementPanel


func _ready() -> void:
	_backdrop.color = UiTokens.with_alpha(UiTokens.BG, backdrop_alpha)
	_pick_panel.offer_chosen.connect(_on_pick_panel_offer_chosen)
	_pick_panel.skip_chosen.connect(_on_pick_panel_skip_chosen)
	_compare.take_chosen.connect(_on_compare_take_chosen)
	_compare.closed.connect(_on_compare_closed)
	_placement_panel.placement_chosen.connect(_on_placement_panel_placement_chosen)
	_placement_panel.cancelled.connect(_on_placement_panel_cancelled)
	_compare_button.pressed.connect(open_compare)
	_back_button.pressed.connect(_on_back_button_pressed)


func _exit_tree() -> void:
	if _link != null:
		_link.close()


func _input(event: InputEvent) -> void:
	if Motion.is_press(event):
		Motion.skip_sequence(self)
	if not is_visible_in_tree() or _placement_panel.visible or _compare.visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_button_pressed()
	elif event.is_action_pressed(COMPARE_ACTION):
		get_viewport().set_input_as_handled()
		open_compare()


func open(reward: VictoryReward, seat: int) -> void:
	_reward = reward as ItemPickReward
	_seat = seat
	if _link != null:
		_link.close()
	_link = CampaignLink.new(CampaignService.session, seat, CampaignService.submit_command)
	_link.refused.connect(_on_link_refused)
	_offer_index = ItemPickCommand.SKIP
	_model = CombatResultsModel.build(CampaignService.session, seat)
	_pick = null
	_offers = []
	if _model != null and _reward != null:
		_pick = _reward.pick_in(_model)
		_offers = _reward.offers_in(_model)
	_status_label.text = ""
	visible = true
	if _pick == null:
		_status_label.text = "This item pick couldn't be read; see the log."
		_compare_button.disabled = true
		_back_button.grab_focus()
		return
	var session: CampaignSession = CampaignService.session
	_pick_panel.show_offers(
			_pick, _offers, _reward.title, _reward.detail,
			CombatResultsModel.outcome_of(_pick, _offers), session.run.seat_run(seat),
			EffectCatalog.index(), session.ids
	)
	_link_buttons()
	if not _pick_panel.focus_first():
		_back_button.grab_focus()
	if not _pick.is_resolved:
		Motion.track(self, RunMotion.deal_cards(_pick_panel.get_row()))
	hint_context_changed.emit()


func get_hint_context() -> StringName:
	if _placement_panel.visible:
		return &"PLACE"
	return &"COMPARE" if _compare.visible else &"ITEM"


## Opens Compare on the focused offer, the first when none has focus; nothing while the pick
## can't be read.
func open_compare() -> void:
	if _pick == null or _pick.is_resolved:
		return
	# ASSUMPTION: (P24 442) a modal over the cards; Take goes on to the placement.
	var index: int = maxi(_pick_panel.get_focused_index(), 0)
	if index >= _offers.size():
		return
	var session: CampaignSession = CampaignService.session
	_offer_index = index
	_compare.open(
			session.run.seat_run(_seat), _offers[index],
			_pick.offers[index].definition_id, EffectCatalog.index(), session.ids
	)
	hint_context_changed.emit()


## The offers and Skip, for tests.
func get_pick_panel() -> ItemPickPanel:
	return _pick_panel


## Compare, for tests.
func get_compare() -> ItemPickCompare:
	return _compare


## The placement panel, for tests.
func get_placement_panel() -> PlacementPanel:
	return _placement_panel


## The Compare button, for tests.
func get_compare_button() -> Button:
	return _compare_button


## The Back button, for tests.
func get_back_button() -> Button:
	return _back_button


## The status line, for tests.
func get_status_text() -> String:
	return _status_label.text


## Whether the cards' motion still plays, for tests.
func is_motion_playing() -> bool:
	return Motion.is_playing(self)


# The offers row and Skip lead down to Compare; Compare and Back are a row, leading up to the
# first offer.
func _link_buttons() -> void:
	var buttons: Array[Control] = [_compare_button, _back_button]
	for control: Control in _pick_panel.get_row():
		control.focus_neighbor_bottom = control.get_path_to(_compare_button)
	var first: Control = _pick_panel.get_row()[0]
	for i: int in buttons.size():
		var button: Control = buttons[i]
		var self_path: NodePath = button.get_path_to(button)
		button.focus_neighbor_top = button.get_path_to(first)
		button.focus_neighbor_bottom = self_path
		button.focus_neighbor_left = button.get_path_to(buttons[maxi(i - 1, 0)])
		button.focus_neighbor_right = button.get_path_to(buttons[mini(i + 1, buttons.size() - 1)])


# Settles the pick: its facts play, the picker closes and reports note.
func _settle(note: String) -> void:
	CampaignPlayback.play_pending(CampaignService.session)
	_offer_index = ItemPickCommand.SKIP
	_close()
	resolved.emit(note)


func _on_link_refused(reason: String) -> void:
	if not visible or is_closing():
		return
	if _placement_panel.visible:
		_placement_panel.show_problem("Can't do that: %s." % [reason])
	else:
		_status_label.text = "Can't do that: %s." % [reason]


# What became of the taken item, for the overlay's status line.
func _placement_note(index: int, placement: ItemPlacement) -> String:
	var session: CampaignSession = CampaignService.session
	var seat_run: SeatRun = session.run.seat_run(_seat)
	var item: String = CombatResultsModel.item_name(
			_offers[index], _pick.offers[index].definition_id
	)
	match placement.destination:
		ItemPlacement.Destination.EQUIP:
			var unit_name: String = CombatResultsModel.unit_name(
					session.ids, seat_run, placement.unit_id, EffectCatalog.index()
			)
			return "%s equipped %s." % [unit_name, item]
		ItemPlacement.Destination.SCRAP:
			return "Scrapped %s for %d gold." % [
				item, ItemPlacement.scrap_value(_offers[index], seat_run),
			]
	return "%s went to the convoy." % [item]


# Closes its panels and hides; the overlay plays the exit.
func _close() -> void:
	_placement_panel.close()
	_compare.visible = false
	visible = false


# Lifts offer index's card and fades the rest of the row, or sets them back (motion.md, Reward
# pick); the placement panel or Compare takes focus as without motion.
func _lift_offer(index: int, is_lifted: bool) -> void:
	var cards: Array[RewardCard] = _pick_panel.get_offer_cards()
	if index < 0 or index >= cards.size():
		return
	Motion.track(self, RunMotion.lift_card(cards[index], _pick_panel.get_row(), is_lifted))


func _open_placement(index: int) -> void:
	var session: CampaignSession = CampaignService.session
	_lift_offer(index, true)
	_offer_index = index
	_placement_panel.open(
			session.run.seat_run(_seat), _offers[index],
			_pick.offers[index].definition_id, EffectCatalog.index(), session.ids
	)
	hint_context_changed.emit()


func _on_pick_panel_offer_chosen(index: int) -> void:
	_open_placement(index)


func _on_pick_panel_skip_chosen() -> void:
	var note: String = _reward.skip_note
	_link.send(
			_reward.skip_command(_seat),
			func(_batch: CampaignBatch) -> void: _settle(note)
	)


func _on_compare_take_chosen() -> void:
	_open_placement(_offer_index)


func _on_compare_closed() -> void:
	var index: int = _offer_index
	_offer_index = ItemPickCommand.SKIP
	hint_context_changed.emit()
	_pick_panel.focus_first(index)


func _on_placement_panel_placement_chosen(placement: ItemPlacement) -> void:
	var index: int = _offer_index
	_link.send(
			_reward.take_command(_seat, index, placement),
			func(_batch: CampaignBatch) -> void: _settle(_placement_note(index, placement))
	)


func _on_placement_panel_cancelled() -> void:
	var index: int = _offer_index
	_lift_offer(index, false)
	_offer_index = ItemPickCommand.SKIP
	hint_context_changed.emit()
	_pick_panel.focus_first(index)


func _on_back_button_pressed() -> void:
	_close()
	cancelled.emit()
