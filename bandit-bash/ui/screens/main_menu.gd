# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     main_menu.gd
# Author:
# Created:  October 14, 2026
# Modified: December 7, 2026
# ==============================================================================

extends Control
## Main Menu for the open save file (none open: it sends the player to Save Select).[br]
## [b]Solo:[/b] Continue Run, tagged with its floor, and Abandon Run, with the [RunCard], while the
## save file has a solo run; New Run while it doesn't.[br]
## [b]Multiplayer:[/b] Multiplayer opens the lobby. Resume Campaign, tagged with its floor, and
## Abandon Multiplayer Campaign, with the [HostedCampaignCard], while the save file hosts a
## campaign; a save may hold both. Both abandons read in the danger colour and ask first
## ([MenuDialog]), then archive the run as lost. A failed load shows on the error line and leaves
## Continue pressable, focus on it, since a retry can work.[br]
## A menu list, Change save (and B: Save Select) and Quit muted under a divider; hints in the
## [ScreenHost]'s bar, no run bar. On a 720-unit frame, centred on taller screens: the cards sit a
## step below the column's top, rising when a run and a campaign need it; the version line hides
## while they cover it.

# ============================================================
# INPUT MAP SETUP (built-in ui_* actions; read through the GUI, not here):
#   "ui_up" / "ui_down" -> arrows; d-pad, left stick   (move along the buttons)
#   "ui_accept"         -> Enter, Space; pad A [Cross] (press the focused button; Continue Run,
#                          else New Run, has focus first)
#   "ui_cancel"         -> Esc; pad B [Circle]         (Change save's shortcut: Save Select; in the
#                          abandon dialog the dialog reads it and cancels instead)
#   "open_menu"         -> not read: Menu does nothing here
#   Mouse: a click on a button.
# Hint contexts: MENU, DIALOG (the abandon question open).
# ============================================================

## The hint bar's labels, by [code]CONTEXT/action[/code].
const HINT_LABELS: Dictionary[String, String] = {
	"MENU/ui_up": "Move",
	"MENU/ui_down": "Move",
	"MENU/ui_accept": "Select",
	"MENU/ui_cancel": "Change save",
	"DIALOG/ui_left": "Move",
	"DIALOG/ui_right": "Move",
	"DIALOG/ui_accept": "Select",
	"DIALOG/ui_cancel": "Cancel",
}

## The eyebrow over the title: the save number and the player's name.
const EYEBROW_FORMAT: String = "Save %d · %s"

## The eyebrow's name when the save file has no Steam name yet.
const UNKNOWN_PLAYER: String = "Unknown player"

## Called by Quit in place of closing the game, when valid; tests set it.
var quit_handler: Callable = Callable()

# Which slot the open abandon question is for.
var _pending_abandon: CampaignData.Mode = CampaignData.Mode.SOLO

# The cards' drop below the column's top, as the scene sets it; the most the gap opens to.
var _card_drop: float = 0.0

@onready var _margin: MarginContainer = %Margin
@onready var _right: VBoxContainer = %Right
@onready var _top_gap: Control = %TopGap
@onready var _version_label: VersionLabel = %VersionLabel
@onready var _eyebrow_label: Label = %Eyebrow
@onready var _continue_button: Button = %ContinueButton
@onready var _floor_tag: Label = %FloorTag
@onready var _abandon_button: Button = %AbandonButton
@onready var _resume_multi_button: Button = %ResumeMultiButton
@onready var _campaign_floor_tag: Label = %CampaignFloorTag
@onready var _abandon_multi_button: Button = %AbandonMultiButton
@onready var _new_run_button: Button = %NewRunButton
@onready var _multiplayer_button: Button = %MultiplayerButton
@onready var _change_save_button: Button = %ChangeSaveButton
@onready var _quit_button: Button = %QuitButton
@onready var _notice_label: Label = %Notice
@onready var _error_label: Label = %Error
@onready var _run_card: RunCard = %RunCard
@onready var _hosted_card: HostedCampaignCard = %HostedCampaignCard
@onready var _dialog: MenuDialog = %AbandonDialog
@onready var _hints: ScreenHints = %ScreenHints


func _ready() -> void:
	if not SaveService.has_open_save_file():
		SceneRouter.goto_screen.call_deferred(SceneRouter.Screen.SAVE_SELECT)
		return

	_continue_button.pressed.connect(_on_continue_button_pressed)
	_abandon_button.pressed.connect(_on_abandon_button_pressed)
	_resume_multi_button.pressed.connect(_on_resume_multi_button_pressed)
	_abandon_multi_button.pressed.connect(_on_abandon_multi_button_pressed)
	_new_run_button.pressed.connect(_on_new_run_button_pressed)
	_multiplayer_button.pressed.connect(_on_multiplayer_button_pressed)
	_change_save_button.pressed.connect(_on_change_save_button_pressed)
	_quit_button.pressed.connect(_on_quit_button_pressed)
	_dialog.confirmed.connect(_on_abandon_dialog_confirmed)
	_dialog.cancelled.connect(_on_abandon_dialog_cancelled)
	_card_drop = _top_gap.custom_minimum_size.y
	_show_line(_notice_label, "")
	_show_line(_error_label, "")
	_refresh()
	_first_button().grab_focus.call_deferred()


## The hint source the [ScreenHost] draws.
func get_hint_source() -> HintSource:
	return _hints


## The hint labels the [ScreenHost] draws.
func get_hint_labels() -> Dictionary[String, String]:
	return HINT_LABELS


## The abandon question, for tests.
func get_dialog() -> MenuDialog:
	return _dialog


## The error line's text; empty while hidden.
func get_error_text() -> String:
	return _error_label.text if _error_label.visible else ""


## The notice line's text (an abandon's outcome); empty while hidden.
func get_notice_text() -> String:
	return _notice_label.text if _notice_label.visible else ""


## The run card, for tests.
func get_run_card() -> RunCard:
	return _run_card


## The hosted campaign card, for tests.
func get_hosted_card() -> HostedCampaignCard:
	return _hosted_card


func _refresh() -> void:
	var player_name: String = SaveService.profile.last_steam_name
	if player_name.is_empty():
		player_name = UNKNOWN_PLAYER
	_eyebrow_label.text = EYEBROW_FORMAT % [SaveService.current_save_number, player_name]

	var summary: SaveFileSummary = SaveService.get_summary(SaveService.current_save_number)
	var floor_count: int = RunSummaryText.floor_count()
	var has_run: bool = SaveService.has_solo_campaign()
	_continue_button.visible = has_run
	_abandon_button.visible = has_run
	_new_run_button.visible = not has_run
	var is_run_readable: bool = has_run and summary.solo_state == SaveFileSummary.State.READY
	_run_card.visible = is_run_readable
	_floor_tag.visible = is_run_readable
	if is_run_readable:
		_run_card.show_run(summary.solo_summary, summary.solo_floors_climbed, floor_count)
		_floor_tag.text = RunSummaryText.floor_text(summary.solo_floors_climbed, floor_count)

	var hosts_campaign: bool = SaveService.has_multiplayer_campaign()
	_resume_multi_button.visible = hosts_campaign
	_abandon_multi_button.visible = hosts_campaign
	_hosted_card.visible = hosts_campaign and summary.multi_state == SaveFileSummary.State.READY
	_campaign_floor_tag.visible = _hosted_card.visible
	if _hosted_card.visible:
		_campaign_floor_tag.text = RunSummaryText.floor_text(
				summary.multi_floors_climbed, floor_count
		)
		_hosted_card.show_campaign(
				summary.multi_steam_ids,
				summary.multi_commander_type_ids,
				summary.multi_floors_climbed,
				floor_count,
				summary.multi_last_opened
		)
	_fit_cards.call_deferred()


# Opens the cards' drop as far as the frame allows: the boards' full drop while the cards fit,
# less as a run and a hosted campaign together near the frame's foot. Deferred from a refresh,
# once the hosted rows are in.
# The version line hides while the cards reach down to it.
# ASSUMPTION: with both cards shown they may rise above the boards' 128 as far as the frame's top
# margin, every size kept as drawn, and cover the version line's place; no board draws a run and
# a hosted campaign together.
func _fit_cards() -> void:
	var top: float = _margin.get_theme_constant(&"margin_top")
	var frame: float = (
			_margin.offset_bottom - _margin.offset_top
			- top
			- _margin.get_theme_constant(&"margin_bottom")
	)
	var cards: float = _right.get_combined_minimum_size().y - _top_gap.custom_minimum_size.y
	var gap: float = clampf(frame - cards, 0.0, _card_drop)
	_top_gap.custom_minimum_size.y = gap
	var version_top: float = _version_label.offset_top - _margin.offset_top
	_version_label.visible = top + gap + cards <= version_top


# Continue Run with a run, else New Run.
func _first_button() -> Button:
	return _continue_button if _continue_button.visible else _new_run_button


func _show_line(label: Label, text: String) -> void:
	label.text = text
	label.visible = not text.is_empty()


func _ask_abandon(mode: CampaignData.Mode) -> void:
	_pending_abandon = mode
	_hints.context = &"DIALOG"
	if mode == CampaignData.Mode.SOLO:
		_dialog.ask(
				"Abandon Run",
				"Abandon this run? It counts as a loss and can't be undone.",
				"Keep run",
				"Abandon run"
		)
		return
	_dialog.ask(
			"Abandon Run",
			"Abandon this multiplayer campaign? It counts as a loss for you, and nobody can resume"
			+ " it. This can't be undone.",
			"Keep campaign",
			"Abandon campaign",
			MenuDialog.WIDE_WIDTH
	)


# The button that opened the question has focus again.
func _abandon_button_of(mode: CampaignData.Mode) -> Button:
	return _abandon_button if mode == CampaignData.Mode.SOLO else _abandon_multi_button


func _on_continue_button_pressed() -> void:
	var err: Error = SaveService.continue_solo_run()
	if err != OK:
		_show_line(_notice_label, "")
		_show_line(
				_error_label,
				"Couldn't load the run (%s). You can abandon it." % [error_string(err)]
		)
		return
	SceneRouter.goto_screen(SceneRouter.Screen.LOADING)


func _on_abandon_button_pressed() -> void:
	_ask_abandon(CampaignData.Mode.SOLO)


func _on_resume_multi_button_pressed() -> void:
	var err: Error = SaveService.load_multiplayer_campaign()
	if err != OK:
		_show_line(_notice_label, "")
		_show_line(
				_error_label,
				"Couldn't load the campaign (%s). You can abandon it." % [error_string(err)]
		)
		return
	SceneRouter.goto_screen(SceneRouter.Screen.LOBBY)


# ASSUMPTION: the host may abandon a hosted campaign alone (not in the plan); without it a
# campaign whose players are gone could never be cleared short of deleting the save file.
func _on_abandon_multi_button_pressed() -> void:
	_ask_abandon(CampaignData.Mode.MULTIPLAYER)


func _on_new_run_button_pressed() -> void:
	SceneRouter.goto_screen(SceneRouter.Screen.NEW_RUN)


# The lobby treats a loaded multiplayer campaign as "resume", so clear any left from before.
func _on_multiplayer_button_pressed() -> void:
	SaveService.clear_campaign()
	SceneRouter.goto_screen(SceneRouter.Screen.LOBBY)


func _on_change_save_button_pressed() -> void:
	SceneRouter.goto_screen(SceneRouter.Screen.SAVE_SELECT)


# Quit closes the game at once, with no question; only B on Save Select with no save open asks
# "Quit the game?". Nothing is lost: every change is already saved.
func _on_quit_button_pressed() -> void:
	if quit_handler.is_valid():
		quit_handler.call()
		return
	get_tree().quit()


func _on_abandon_dialog_confirmed() -> void:
	_hints.context = &"MENU"
	var err: Error = SaveService.abandon_run(_pending_abandon)
	var what: String = "Run" if _pending_abandon == CampaignData.Mode.SOLO else "Campaign"
	_show_line(_error_label, "")
	_show_line(_notice_label, "")
	if err != OK:
		_show_line(_error_label, "Couldn't abandon it (%s)." % [error_string(err)])
	elif SaveService.last_archive_error != OK:
		_show_line(_error_label, "%s abandoned. It couldn't be saved to the archive." % [what])
	else:
		_show_line(_notice_label, "%s abandoned and saved to the archive." % [what])
	_refresh()
	var target: Button = _abandon_button_of(_pending_abandon)
	if not target.visible:
		target = _first_button()
	target.grab_focus()


func _on_abandon_dialog_cancelled() -> void:
	_hints.context = &"MENU"
	_abandon_button_of(_pending_abandon).grab_focus()
