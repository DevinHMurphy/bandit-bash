# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     camp_screen.gd
# Author:
# Created:  November 19, 2026
# Modified: December 2, 2026
# ==============================================================================

extends Control
## A Camp for the local seat: choose one of Feast or Train ([CampChoiceCard]s), re-gear freely
## alongside ([ArmyView] in its re-gear mode), then Leave ([ReadyToggle]: Ready in co-op, taken
## back by a refusal), under the run's header and [HeirloomBar]. In co-op, each teammate's choice
## shows ([CampTeamStatus]) above the ready gate's [TeamReadyStatus], and Team opens the
## [TeamPanel].[br]
## Feast asks which ingredient to cook ([IngredientPanel]) and sends [FeastCommand]; Train asks
## which unit ([UnitChoicePanel], each with what its upgrade gives, [UpgradePreviewModel]) and
## sends [TrainCommand]. Once one is made, Leave opens up: the
## seat's Ready at the gate ([ScreenGate]); once every seat is through (solo: at once)
## [LeaveNodeCommand] goes and the run returns to the map. Every command goes through a
## [CampaignLink], which saves; a refusal shows its reason. Every batch rebuilds the screen; the
## run's facts play ([CampaignPlayback]) after each. Opened at another stage, it sends the run on.
##
## @tutorial(Campaign and run flow): docs/plans/2026-10-24-campaign-run-flow.md

# ============================================================
# INPUT MAP SETUP (built-in ui_* actions, read through the GUI; the panels read their own
# ui_cancel first):
#   "ui_left" / "ui_right" -> arrows; d-pad, left stick      (between the cards; the buttons, Team
#                             among them in co-op)
#   "ui_up" / "ui_down"    -> arrows; d-pad, left stick      (cards to buttons; a panel's column;
#                             the army view's rows; the team panel's rows)
#   "ui_accept"            -> Enter, Space; pad A [Cross]    (press the focused card or button)
#   "ui_cancel"            -> Esc; pad B [Circle], Menu [Options] (the pause menu reads it; read
#                             here in _input while the unit choice shows: Back; the ingredient
#                             panel, army view and team panel read their own)
#   "heirloom_bar_focus"   -> H; RS pushed left [R stick]    (read by the HeirloomBar: focuses
#                             it, then back; hints HEIRLOOMS meanwhile)
#   Mouse: clicks on the cards, buttons and choices; hovering an heirloom shows its tooltip.
# ============================================================

## The hint context while the choices show.
const HINT_CHOOSE: StringName = &"CHOOSE"

## The hint context while a panel asks (an ingredient, a unit).
const HINT_ASK: StringName = &"ASK"

## The hint context while the army view shows.
const HINT_ARMY: StringName = &"ARMY"

## The name each choice is shown by.
const CHOICE_NAMES: Dictionary[Camp.Choice, String] = {
	Camp.Choice.FEAST: "Feast",
	Camp.Choice.TRAIN: "Train",
}

var _is_leaving: bool = false
var _seat: int = 0
var _context: StringName = HINT_CHOOSE
var _link: CampaignLink = null
var _gate: ScreenGate = null

@onready var _header: RunHeader = %RunHeader
@onready var _heirlooms: HeirloomBar = %HeirloomBar
@onready var _feast_card: CampChoiceCard = %FeastCard
@onready var _train_card: CampChoiceCard = %TrainCard
@onready var _team_status: CampTeamStatus = %CampTeamStatus
@onready var _status_label: Label = %Status
@onready var _army_button: Button = %ArmyButton
@onready var _leave_button: ReadyToggle = %LeaveButton
@onready var _team_button: Button = %TeamButton
@onready var _ready_status: TeamReadyStatus = %TeamReadyStatus
@onready var _ingredients: IngredientPanel = %IngredientPanel
@onready var _train_overlay: Control = %TrainOverlay
@onready var _train_backdrop: ColorRect = %TrainBackdrop
@onready var _unit_choice: UnitChoicePanel = %UnitChoicePanel
@onready var _army_view: ArmyView = %ArmyView
@onready var _team_panel: TeamPanel = %TeamPanel
@onready var _hints: ScreenHints = %ScreenHints
@onready var _hint_bar: ControlHintBar = %ControlHintBar


# Follows late Steam names while in the tree, so a screen taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	var session: CampaignSession = CampaignService.session
	if RunScreen.of(session) != SceneRouter.Screen.CAMP:
		_is_leaving = true
		RunScreen.go()
		return
	_seat = CampaignService.local_seat()
	_link = CampaignLink.new(session, _seat, CampaignService.submit_command)
	_link.batch_resolved.connect(_on_link_batch_resolved)
	_link.refused.connect(_on_link_refused)
	_header.title = "Camp"
	_train_overlay.visible = false
	_train_backdrop.color = UiTokens.with_alpha(UiTokens.BG, _ingredients.backdrop_alpha)
	_heirlooms.navigation_started.connect(_on_heirloom_bar_navigation_started)
	_heirlooms.navigation_ended.connect(_on_heirloom_bar_navigation_ended)
	_feast_card.pressed.connect(_on_feast_card_pressed)
	_train_card.pressed.connect(_on_train_card_pressed)
	_army_button.pressed.connect(_on_army_button_pressed)
	_gate = ScreenGate.new(SceneRouter.Screen.CAMP, _ready_status)
	_gate.released.connect(_on_gate_released)
	_leave_button.is_coop = _link.is_coop()
	_leave_button.hint_bar = _hint_bar
	_leave_button.pressed.connect(_on_leave_button_pressed)
	_leave_button.ready_changed.connect(_on_leave_button_ready_changed)
	_team_button.visible = _link.is_coop()
	_team_button.pressed.connect(_on_team_button_pressed)
	_ingredients.ingredient_chosen.connect(_on_ingredients_ingredient_chosen)
	_ingredients.cancelled.connect(_on_panel_cancelled)
	_unit_choice.unit_chosen.connect(_on_unit_choice_unit_chosen)
	_unit_choice.cancelled.connect(_on_panel_cancelled)
	_army_view.command_ready.connect(_on_army_view_command_ready)
	_army_view.closed.connect(_on_army_view_closed)
	_refresh()
	_set_context(HINT_CHOOSE)
	CampaignPlayback.play_pending(session)
	_focus_default.call_deferred()


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)
	if _link != null:
		_link.close()
	if _gate != null:
		_gate.close()


func _input(event: InputEvent) -> void:
	if not _train_overlay.visible or not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	_on_panel_cancelled()


## The Feast card, for tests and captures.
func get_feast_card() -> CampChoiceCard:
	return _feast_card


## The Train card, for tests.
func get_train_card() -> CampChoiceCard:
	return _train_card


## The re-gear button, for tests.
func get_army_button() -> Button:
	return _army_button


## The Leave button, for tests.
func get_leave_button() -> Button:
	return _leave_button


## The Team button, shown in co-op, for tests.
func get_team_button() -> Button:
	return _team_button


## Who the team waits for, from the ready gate's state, shown in a session; for tests and
## captures.
func get_ready_status() -> TeamReadyStatus:
	return _ready_status


## The teammates' choices, for tests.
func get_team_status() -> CampTeamStatus:
	return _team_status


## The ingredient panel, for tests.
func get_ingredient_panel() -> IngredientPanel:
	return _ingredients


## The unit choice for Train, for tests; shown while its overlay is.
func get_unit_choice() -> UnitChoicePanel:
	return _unit_choice


## Whether Train's unit choice shows, for tests.
func is_unit_choice_shown() -> bool:
	return _train_overlay.visible


## The army view, for tests and captures.
func get_army_view() -> ArmyView:
	return _army_view


## The team panel, for tests and captures.
func get_team_panel() -> TeamPanel:
	return _team_panel


## The status line's text, for tests.
func get_status_text() -> String:
	return _status_label.text


# Shows the run as saved: the header, the bar, the two cards, the teammates' choices and whether
# Leave can go.
func _refresh() -> void:
	var session: CampaignSession = CampaignService.session
	var run: CampaignRunState = session.run
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var seat_run: SeatRun = run.seat_run(_seat)
	_header.show_run(run, _seat)
	_heirlooms.show_views(HeirloomViewModel.for_run(seat_run))
	var chosen: Camp.Choice = Camp.choice_of(seat_run)
	var made: String = (
			"" if chosen == Camp.Choice.NONE
			else "you chose %s at this Camp" % [CHOICE_NAMES[chosen]]
	)
	_feast_card.show_choice("Feast", PackedStringArray([
		"Every unit heals %d%% of its max HP." % [Camp.FEAST_HEAL_PERCENT],
		"Cook one ingredient for the army's next level-up (%d on hand)." % [
			Camp.ingredients(seat_run, catalog).size(),
		],
	]), made)
	var train_refusal: String = made
	if train_refusal.is_empty():
		train_refusal = Camp.train_option_problem(run, _seat, catalog)
	# NOTE: "+1 Stance" holds while every unit type's UnitTypeDefinition.upgrade_stance_gain is 1;
	# reword it when one differs.
	_train_card.show_choice("Train", PackedStringArray([
		"Upgrade one unit: its \"+\" trait, stat gains and +1 Stance.",
		"The commander is never upgraded.",
	]), train_refusal)
	_team_status.show_choices(run, _link.teammates())
	var can_leave: bool = chosen != Camp.Choice.NONE
	_leave_button.disabled = not can_leave
	_leave_button.focus_mode = Control.FOCUS_ALL if can_leave else Control.FOCUS_NONE
	_leave_button.detail = "" if can_leave else "choose Feast or Train first"


# The first card that can be chosen, else Leave. Deferred from _ready, so the screen may be gone.
func _focus_default() -> void:
	if not is_inside_tree() or _is_leaving:
		return
	for control: Button in [_feast_card, _train_card, _leave_button, _army_button]:
		if not control.disabled:
			control.grab_focus()
			return


func _set_context(context: StringName) -> void:
	_context = context
	_hints.context = context


# Back to the cards after a panel, focusing Leave once the choice is made.
func _back_to_choices() -> void:
	_ingredients.close()
	_train_overlay.visible = false
	_set_context(HINT_CHOOSE)
	_refresh()
	_focus_default()


# Each teammate's choice as a note for the team panel's rows.
func _team_notes() -> Dictionary[int, String]:
	var notes: Dictionary[int, String] = {}
	for teammate: int in _link.teammates():
		notes[teammate] = CampTeamStatus.choice_text(_link.session.run, teammate)
	return notes


func _on_feast_card_pressed() -> void:
	var session: CampaignSession = CampaignService.session
	_ingredients.open(session.run.seat_run(_seat), EffectCatalog.index(), session.ids)
	_set_context(HINT_ASK)


func _on_train_card_pressed() -> void:
	var run: CampaignRunState = CampaignService.session.run
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var seat_run: SeatRun = run.seat_run(_seat)
	var eligible: PackedStringArray = Camp.trainable_units(run, _seat, catalog)
	# ASSUMPTION: each unit that can't be upgraded says why in the rules' words: the commander, a
	# basic unit, one upgraded already (P23 row 53).
	var refusals: Dictionary[String, String] = {}
	for unit: UnitInstance in seat_run.army:
		if not eligible.has(unit.instance_id):
			refusals[unit.instance_id] = RunOperations.upgrade_problem(
					run, _seat, unit.instance_id, catalog
			)
	_train_overlay.visible = true
	_unit_choice.show_units(
			"Upgrade which unit?", seat_run, catalog, eligible, "Upgrade", "can't be upgraded",
			UpgradePreviewModel.lines_for(seat_run, catalog, eligible), refusals
	)
	_set_context(HINT_ASK)


func _on_army_button_pressed() -> void:
	_army_view.open(CampaignService.session, _seat, ArmyView.Mode.REGEAR)
	_set_context(HINT_ARMY)


func _on_team_button_pressed() -> void:
	_team_panel.open(_link.session, _seat, _team_notes())


# A second press takes the seat's Ready back.
func _on_leave_button_ready_changed(is_ready: bool) -> void:
	if not _is_leaving and not is_ready:
		_gate.set_ready(false)


# The press into Ready; a take-back comes as ready_changed.
func _on_leave_button_pressed() -> void:
	if not _is_leaving and not _leave_button.is_taking_back():
		_gate.set_ready(true)


# Every seat is through (solo: the press): the host's or solo's Leave.
func _on_gate_released() -> void:
	if _is_leaving:
		return
	_link.send(LeaveNodeCommand.new(_seat))


func _on_ingredients_ingredient_chosen(item_id: String) -> void:
	_link.send(FeastCommand.new(_seat, item_id), _on_feast_resolved.bind(item_id))


func _on_feast_resolved(_batch: CampaignBatch, item_id: String) -> void:
	if _is_leaving:
		return
	_status_label.text = (
			"The army feasted." if item_id.is_empty()
			else "The army feasted; the cooked gain lands on each unit's next level-up."
	)
	_back_to_choices()


func _on_unit_choice_unit_chosen(unit_id: String) -> void:
	_link.send(TrainCommand.new(_seat, unit_id), _on_train_resolved.bind(unit_id))


func _on_train_resolved(_batch: CampaignBatch, unit_id: String) -> void:
	if _is_leaving:
		return
	var session: CampaignSession = CampaignService.session
	_status_label.text = "%s trained." % [CombatResultsModel.unit_name(
			session.ids, session.run.seat_run(_seat), unit_id, EffectCatalog.index()
	)]
	_back_to_choices()


func _on_panel_cancelled() -> void:
	_back_to_choices()


func _on_army_view_command_ready(command: CampaignCommand) -> void:
	_link.send(command)


# Any seat's batch: one the screen follows plays its facts and, once the run left the Camp, moves
# the team on (the host and solo; a client waits for the route); while the run is still here the
# screen shows it again, the army view only when the batch changed this seat's part, so a
# teammate's choice never drops an item being moved.
func _on_link_batch_resolved(batch: CampaignBatch, is_answer: bool) -> void:
	if _is_leaving:
		return
	var follows: bool = _link.moves_with(batch, is_answer)
	if follows:
		CampaignPlayback.play_pending(_link.session)
	if RunScreen.of(_link.session) != SceneRouter.Screen.CAMP:
		if follows:
			_is_leaving = true
			if _gate.routes_here():
				RunScreen.go()
		return
	if _army_view.visible:
		_header.show_run(_link.session.run, _seat)
		_team_status.show_choices(_link.session.run, _link.teammates())
		if _link.touches_seat(batch):
			_army_view.refresh()
	else:
		_refresh()
	_team_panel.refresh(_team_notes())


# A refusal says why where the player is looking, and Ready goes back; a refused Leave after the
# gate let the team through opens it again (host).
func _on_link_refused(reason: String) -> void:
	_leave_button.set_ready(false)
	if not _gate.hand_off_refused() and _gate.is_ready():
		_gate.set_ready(false)
	var shown: String = "Can't do that: %s." % [reason]
	if _ingredients.visible:
		_ingredients.show_problem(shown)
	elif _army_view.visible:
		_army_view.show_problem(shown)
	else:
		_status_label.text = shown


func _on_army_view_closed() -> void:
	_set_context(HINT_CHOOSE)
	_refresh()
	_army_button.grab_focus()


func _on_heirloom_bar_navigation_started() -> void:
	_hints.context = HeirloomBar.HINT_CONTEXT


func _on_heirloom_bar_navigation_ended() -> void:
	_hints.context = _context

# Steam reported a name late: the open Team view's notes again, each row redrawn in place so focus
# on a teammate's heirlooms stays (TeamPanel.refresh() would rebuild the rows and drop it).
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if _is_leaving or _link == null or _link.session == null or not _team_panel.visible:
		return
	var notes: Dictionary[int, String] = _team_notes()
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	# The screen redraws the panel's rows (TeamPanel.get_rows()) in place, so no TeamPanel method
	# takes the notes and focus on a teammate's heirlooms stays.
	for row: TeammateRow in _team_panel.get_rows():
		var note: String = notes.get(row.shown_seat, "")
		row.show_seat(_link.session.run, row.shown_seat, catalog, note)
