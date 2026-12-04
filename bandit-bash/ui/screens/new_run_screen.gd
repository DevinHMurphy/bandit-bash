# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     new_run_screen.gd
# Author:
# Created:  October 14, 2026
# Modified: December 4, 2026
# ==============================================================================

extends Control
## New Run: picks the commander and starts a solo run.
##
## The [CommanderPicker] shows [constant CampaignService.DEFAULT_FACTION_ID]'s commanders, opening
## on the faction's default. Start run (its button, Enter / A on the carousel, or a tap of ☰)
## writes the run's first save with the pick ([code]SaveService.start_new_solo_run()[/code]) and
## only then moves on to loading, so a run that couldn't be saved never begins; a failure shows on
## the picker's error line. Back returns to the Main Menu without creating anything. Its hints show
## in the [ScreenHost]'s bar; it shows no run bar.
##
## @tutorial(Commanders plan): docs/plans/2026-11-30-commanders.md

# ============================================================
# INPUT MAP SETUP (the carousel keeps focus and reads all but open_menu; see the CommanderPicker's
# block):
#   "ui_left" / "ui_right"            -> arrows; d-pad, left stick (previous / next commander)
#   "carousel_prev" / "carousel_next" -> A / D                     (previous / next commander)
#   "target_prev" / "target_next"     -> Q / E; LB / RB            (previous / next commander)
#   "ui_accept"                       -> Enter, Space; pad A       (Start run)
#   "ui_cancel"                       -> Esc; pad B                (Back)
#   "open_menu"                       -> no key; Menu              (read here in _unhandled_input:
#                                                                   a tap, acting on release
#                                                                   after a press seen here,
#                                                                   presses Start run)
#   Mouse: the arrows or a side card, Start run and Back.
# Hint context: MENU.
# ============================================================

## The error line's text when the run's first save fails; [code]%s[/code] is the engine's reason.
const START_FAILED_FORMAT: String = "Couldn't start the run (%s)."

## The hint bar's labels, by [code]CONTEXT/action[/code].
const HINT_LABELS: Dictionary[String, String] = {
	"MENU/target_prev": "Commander",
	"MENU/target_next": "Commander",
	"MENU/ui_accept": "Start run",
	"MENU/open_menu": "Start run",
	"MENU/ui_cancel": "Back",
}

# Whether an open_menu press reached this screen and its release hasn't yet: only then is a
# release a tap, so a Menu held in from another screen does nothing here.
var _is_menu_down: bool = false

@onready var _picker: CommanderPicker = %CommanderPicker
@onready var _hints: ScreenHints = %ScreenHints


func _ready() -> void:
	_picker.confirmed.connect(_on_commander_picker_confirmed)
	_picker.back_requested.connect(_on_commander_picker_back_requested)
	_picker.show_model(
			CommanderSelectModel.build(CampaignService.DEFAULT_FACTION_ID),
			CampaignService.default_commander_type_id()
	)
	_picker.focus_carousel.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action(&"open_menu") or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed():
		_is_menu_down = true
		return
	if not _is_menu_down:
		return
	_is_menu_down = false
	_picker.press_confirm()


## The commander picker, for tests and captures.
func get_picker() -> CommanderPicker:
	return _picker


## The hint source the [ScreenHost] draws.
func get_hint_source() -> HintSource:
	return _hints


## The hint labels the [ScreenHost] draws.
func get_hint_labels() -> Dictionary[String, String]:
	return HINT_LABELS


func _on_commander_picker_confirmed(type_id: String) -> void:
	var err: Error = SaveService.start_new_solo_run(RunSeed.NO_SEED, type_id)
	if err != OK:
		_picker.show_status(START_FAILED_FORMAT % [error_string(err)])
		return
	SceneRouter.goto_screen(SceneRouter.Screen.LOADING)


func _on_commander_picker_back_requested() -> void:
	SceneRouter.goto_screen(SceneRouter.Screen.MAIN_MENU)
