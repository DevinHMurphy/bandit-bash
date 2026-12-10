# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     camp_screen.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

extends Control
## A Camp for the local seat in a [ScreenHost], under its run bar and over its hint bar: choose
## Feast or Train ([CampChoiceCard]s) over the army's HP ([CampArmyPanel], showing what the Feast
## heals while its card is weighed), re-gear freely ([ArmyView]), then Leave ([ReadyToggle], Ready
## in co-op). In co-op the teammates' choices ([CampTeamStatus]) sit above the [TeamReadyStatus];
## Team opens the [TeamPanel].[br]
## Feast asks for an ingredient ([IngredientPanel]) and sends [FeastCommand]; Train asks for a unit
## ([UnitPicker], rows from [UpgradePreviewModel]) and sends [TrainCommand]. Then Leave is the
## seat's Ready at the [ScreenGate]; once every seat is through (solo: at once) [LeaveNodeCommand]
## goes. Commands go through a [CampaignLink], which saves; a refusal shows its reason. Each batch
## rebuilds the screen and plays its facts ([CampaignPlayback]). Opened at another stage, it moves
## the run on.
##
## @tutorial(Campaign and run flow): docs/plans/2026-10-24-campaign-run-flow.md

# ============================================================
# INPUT MAP SETUP (project.godot [input]; ui_* through the GUI; the panels read their own
# ui_cancel first):
#   "ui_left" / "ui_right" -> arrows; d-pad, left stick      (between the cards; the buttons, Team
#                             among them in co-op; the Train picker's two columns)
#   "ui_up" / "ui_down"    -> arrows; d-pad, left stick      (cards to buttons; a panel's column;
#                             the Train picker's rows; the army view's and team panel's rows)
#   "ui_accept"            -> Enter, Space; pad A [Cross]    (press the focused card, row or button)
#   "ui_cancel"            -> Esc; pad B [Circle] (the pause menu reads it; read here in _input
#                             while the Train picker shows: Back, and while the heirlooms have
#                             focus: back to the Camp; the ingredient panel, army view and team
#                             panel read their own)
#   "open_menu"            -> no key; pad Menu    (the pause menu, which reads it)
#   "open_heirlooms"       -> H; pad R3           (read in _unhandled_input: focus onto the run
#                             bar's heirlooms; again, or ui_cancel, back to the Camp)
#   "ready_toggle"         -> R; pad Y            (co-op, read in _unhandled_input while Leave is
#                             open: presses it, the seat's Ready, or takes Ready back)
#   "team_panel"           -> Tab; pad X          (co-op, read in _input before the GUI, which
#                             takes Tab for focus: opens the team panel; again closes it. Not
#                             while the pause menu is open)
#   "open_army"            -> U; pad L3           (read in _unhandled_input while no panel is
#                             open: the army view to re-gear, as Army does; it reads its own keys,
#                             Compare and Details among them, while shown)
#   Any key, pad button or click first ends the Feast's motion (Motion.skip_sequence).
#   Mouse: clicks on the cards, rows, buttons and choices; hovering the Feast card shows its heal;
#   hovering an heirloom shows its tooltip.
# ============================================================

## The hint context while the choices show.
const HINT_CHOOSE: StringName = &"CHOOSE"

## The choices' hint context in co-op, where Ready and Team have their own buttons.
const HINT_CHOOSE_COOP: StringName = &"CHOOSE_COOP"

## The hint context while a panel asks (an ingredient, a unit).
const HINT_ASK: StringName = &"ASK"

## The hint context while the army view shows.
const HINT_ARMY: StringName = &"ARMY"

## The run bar's title while the Camp shows.
const RUN_BAR_TITLE: String = "Camp"

## The input action that moves focus onto the run bar's heirlooms.
const HEIRLOOMS_ACTION: StringName = &"open_heirlooms"

## The input action that presses Leave, the seat's Ready, in co-op.
const READY_ACTION: StringName = &"ready_toggle"

## The input action that opens and closes the team panel, in co-op.
const TEAM_ACTION: StringName = &"team_panel"

## The input action that opens the army view to re-gear.
const ARMY_ACTION: StringName = &"open_army"

## Train's question over its picker.
const TRAIN_QUESTION: String = "Upgrade which unit?"

## The name each choice is shown by.
const CHOICE_NAMES: Dictionary[Camp.Choice, String] = {
	Camp.Choice.FEAST: "Feast",
	Camp.Choice.TRAIN: "Train",
}

## What the host's hint bar calls each action, by action or [code]CONTEXT/action[/code], as
## [member ControlHintBar.labels] reads them ([method get_hint_labels]).
@export var hint_labels: Dictionary[String, String] = {}

var _is_leaving: bool = false
var _seat: int = 0
var _context: StringName = HINT_CHOOSE
var _link: CampaignLink = null
var _gate: ScreenGate = null
var _chrome: RunScreenChrome = null
var _feast_hp: Dictionary[String, int] = {}

@onready var _title_label: Label = %Title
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
@onready var _train_question: Label = %TrainQuestion
@onready var _unit_picker: UnitPicker = %UnitPicker
@onready var _army_panel: CampArmyPanel = %CampArmyPanel
@onready var _army_view: ArmyView = %ArmyView
@onready var _team_panel: TeamPanel = %TeamPanel
@onready var _hints: ScreenHints = %ScreenHints
@onready var _pause_menu: PauseMenu = %PauseMenu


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
	# ASSUMPTION: (P24 280) the title reads in the text token, as the board's does.
	_title_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.TEXT))
	# ASSUMPTION: (P24 284) hosted: the host's run bar and hint bar, the heirlooms on its bar.
	_chrome = RunScreenChrome.new(self)
	_chrome.heirlooms_opened.connect(_on_chrome_heirlooms_opened)
	_chrome.heirlooms_closed.connect(_on_chrome_heirlooms_closed)
	_train_overlay.visible = false
	_train_backdrop.color = UiTokens.with_alpha(UiTokens.BG, _ingredients.backdrop_alpha)
	_train_question.text = TRAIN_QUESTION
	_feast_card.pressed.connect(_on_feast_card_pressed)
	for weighed: Signal in [
		_feast_card.focus_entered, _feast_card.focus_exited, _feast_card.mouse_entered,
		_feast_card.mouse_exited,
	]:
		weighed.connect(_refresh_feast_preview)
	_train_card.pressed.connect(_on_train_card_pressed)
	_army_button.pressed.connect(_on_army_button_pressed)
	_gate = ScreenGate.new(SceneRouter.Screen.CAMP, _ready_status)
	_gate.released.connect(_on_gate_released)
	_leave_button.is_coop = _link.is_coop()
	_leave_button.hint_bar = _chrome.get_hint_bar()
	_leave_button.pressed.connect(_on_leave_button_pressed)
	_leave_button.ready_changed.connect(_on_leave_button_ready_changed)
	_team_button.visible = _link.is_coop()
	_team_button.pressed.connect(_on_team_button_pressed)
	_ingredients.ingredient_chosen.connect(_on_ingredients_ingredient_chosen)
	_ingredients.cancelled.connect(_on_panel_cancelled)
	_unit_picker.unit_picked.connect(_on_unit_picker_unit_picked)
	_unit_picker.cancelled.connect(_on_panel_cancelled)
	_team_panel.closed.connect(_on_team_panel_closed)
	_army_view.command_ready.connect(_on_army_view_command_ready)
	_army_view.closed.connect(_on_army_view_closed)
	_refresh()
	_set_context(HINT_CHOOSE)
	CampaignPlayback.play_pending(session)
	_focus_default.call_deferred()


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)
	if _chrome != null:
		_chrome.release()
	if _link != null:
		_link.close()
	if _gate != null:
		_gate.close()


func _input(event: InputEvent) -> void:
	if Motion.is_press(event):
		Motion.skip_sequence(self)
	if _is_leaving or _link == null or not event.is_pressed() or event.is_echo():
		return
	if _chrome.is_on_heirlooms():
		if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(HEIRLOOMS_ACTION):
			get_viewport().set_input_as_handled()
			_chrome.close_heirlooms()
		return
	if _train_overlay.visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_unit_picker.cancel()
		return
	if not event.is_action_pressed(TEAM_ACTION) or not _link.is_coop() or _pause_menu.is_open():
		return
	if _team_panel.visible:
		get_viewport().set_input_as_handled()
		_team_panel.close()
	elif _team_button.is_visible_in_tree() and not _is_panel_open():
		get_viewport().set_input_as_handled()
		_on_team_button_pressed()


func _unhandled_input(event: InputEvent) -> void:
	if _is_leaving or _link == null or _team_panel.visible or event.is_echo():
		return
	if _is_panel_open():
		return
	if event.is_action_pressed(HEIRLOOMS_ACTION):
		get_viewport().set_input_as_handled()
		_chrome.toggle_heirlooms()
		return
	if event.is_action_pressed(ARMY_ACTION) and not _chrome.is_on_heirlooms():
		get_viewport().set_input_as_handled()
		_on_army_button_pressed()
		return
	if event.is_action_pressed(READY_ACTION) and _link.is_coop() and not _leave_button.disabled:
		get_viewport().set_input_as_handled()
		_leave_button.press()


## The run bar's title while the Camp shows ([ScreenHost]).
func get_run_bar_title() -> String:
	return RUN_BAR_TITLE


## The hints the host's hint bar draws ([ScreenHost]).
func get_hint_source() -> HintSource:
	return _hints


## What the host's hint bar calls each action ([member hint_labels]).
func get_hint_labels() -> Dictionary[String, String]:
	return hint_labels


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


## Train's unit picker, for tests and captures; shown while its overlay is.
func get_unit_picker() -> UnitPicker:
	return _unit_picker


## The army's HP panel, for tests and captures.
func get_army_panel() -> CampArmyPanel:
	return _army_panel


## The run bar's heirlooms the screen moves focus onto, for tests; null outside a [ScreenHost].
func get_heirloom_bar() -> HeirloomBar:
	return _chrome.get_heirlooms() if _chrome != null else null


## The hint context shown, for tests.
func get_hint_context() -> StringName:
	return _hints.context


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


## Whether the Feast's motion still plays, for tests.
func is_motion_playing() -> bool:
	return Motion.is_playing(self)


# Shows the run as saved: the two cards, the army's HP, the teammates' choices and whether Leave
# can go.
func _refresh() -> void:
	var session: CampaignSession = CampaignService.session
	var run: CampaignRunState = session.run
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var seat_run: SeatRun = run.seat_run(_seat)
	_army_panel.show_army(seat_run, catalog, session.ids)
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
	_status_label.visible = not _status_label.text.is_empty()
	_refresh_feast_preview()


# The army panel shows the Feast's heal while its card, open to choose, holds focus or the
# pointer.
func _refresh_feast_preview() -> void:
	var is_weighed: bool = _feast_card.has_focus() or _feast_card.is_hovered()
	_army_panel.show_feast_preview(is_weighed and not _feast_card.disabled)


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
	if context == HINT_CHOOSE and _link != null and _link.is_coop():
		_context = HINT_CHOOSE_COOP
	if not _chrome.is_on_heirlooms() and not _team_panel.visible:
		_hints.context = _context


# Whether a panel over the Camp holds it: the ingredients, Train's picker, the army view.
func _is_panel_open() -> bool:
	return (
			_ingredients.visible or _train_overlay.visible or _army_view.visible
			or _pause_menu.is_open()
	)


# Back to the cards after a panel, focusing Leave once the choice is made.
func _back_to_choices() -> void:
	_ingredients.close()
	_train_overlay.visible = false
	_set_context(HINT_CHOOSE)
	_refresh()
	_focus_default()


# The local army's HP now, by unit instance id.
func _army_hp() -> Dictionary[String, int]:
	var hp: Dictionary[String, int] = {}
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	for unit: UnitInstance in CampaignService.session.run.seat_run(_seat).army:
		hp[unit.instance_id] = EventOutcome.current_hp(unit, EventOutcome.max_hp(unit, catalog))
	return hp


# The Feast landing (motion.md): each card's bar fills from its HP before the Feast, the cards
# 80 ms apart, and each healed card floats its "+N". Focus is placed as without motion.
func _play_feast() -> void:
	var step: float = Motion.stagger_seconds(Motion.Stagger.CAMP_FEAST_BARS)
	var index: int = 0
	var now: Dictionary[String, int] = _army_hp()
	for card: CampUnitCard in _army_panel.get_cards():
		var before: int = _feast_hp.get(card.unit_id, now.get(card.unit_id, 0))
		var gain: int = now.get(card.unit_id, before) - before
		var delay: float = step * index
		Motion.track(self, card.play_fill(before, delay))
		if gain > 0:
			var floated: Tween = RunMotion.float_amount(
					card, gain, FlyAmountLabel.Kind.HEAL, delay
			)
			if floated != null:
				Motion.track(self, floated)
		index += 1
	_feast_hp.clear()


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
	# Each unit that can't be upgraded says why in the rules' words: the commander, a basic unit,
	# one upgraded already.
	var refusals: Dictionary[String, String] = {}
	for unit: UnitInstance in seat_run.army:
		if not eligible.has(unit.instance_id):
			refusals[unit.instance_id] = RunOperations.upgrade_problem(
					run, _seat, unit.instance_id, catalog
			)
	var previews: Dictionary[String, String] = UpgradePreviewModel.lines_for(
			seat_run, catalog, eligible
	)
	var ids: InstanceIdAllocator = CampaignService.session.ids
	var entries: Array[UnitPickEntry] = []
	for unit: UnitInstance in seat_run.army:
		var refusal: String = refusals.get(unit.instance_id, "")
		var preview: String = previews.get(unit.instance_id, "")
		var entry: UnitPickEntry = UnitPickEntry.new(
				unit.instance_id, unit.unit_type_id,
				CombatResultsModel.unit_name(ids, seat_run, unit.instance_id, catalog),
				EventScreenModel.unit_detail(unit, seat_run, catalog), refusal
		)
		entry.max_hp = EventOutcome.max_hp(unit, catalog)
		entry.hp = EventOutcome.current_hp(unit, entry.max_hp)
		entry.preview = preview
		entries.append(entry)
	_train_overlay.visible = true
	_unit_picker.show_units(entries)
	_unit_picker.focus_first()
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
	_feast_hp = _army_hp()
	_link.send(FeastCommand.new(_seat, item_id), _on_feast_resolved.bind(item_id))


func _on_feast_resolved(_batch: CampaignBatch, item_id: String) -> void:
	if _is_leaving:
		return
	_status_label.text = (
			"The army feasted." if item_id.is_empty()
			else "The army feasted; the cooked gain lands on each unit's next level-up."
	)
	_back_to_choices()
	_play_feast()


func _on_unit_picker_unit_picked(unit_id: String) -> void:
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
		_status_label.visible = true


func _on_army_view_closed() -> void:
	_set_context(HINT_CHOOSE)
	_refresh()
	_army_button.grab_focus()


func _on_team_panel_closed() -> void:
	_hints.context = _context


func _on_chrome_heirlooms_opened() -> void:
	_hints.context = HeirloomBar.HINT_CONTEXT


func _on_chrome_heirlooms_closed() -> void:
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
