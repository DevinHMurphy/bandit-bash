# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     new_run_screen.gd
# Author:
# Created:  October 14, 2026
# Modified: November 30, 2026
# ==============================================================================

extends Control
## New Run: picks the commander and starts a solo run.
##
## The [CommanderPicker] shows [constant CampaignService.DEFAULT_FACTION_ID]'s commanders, opening
## on the faction's default. Start run writes the run's first save with the pick
## ([code]SaveService.start_new_solo_run()[/code]) and only then moves on to loading, so a run that
## couldn't be saved never begins. Back returns to the Main Menu without creating anything. There
## is one faction, so it can't be changed here yet.
##
## @tutorial(Commanders plan): docs/plans/2026-11-30-commanders.md

# ============================================================
# INPUT MAP SETUP (read by the CommanderPicker's carousel, which keeps focus; see its block):
#   "ui_left" / "ui_right"            -> arrows; d-pad, left stick (previous / next commander)
#   "carousel_prev" / "carousel_next" -> A / D                     (previous / next commander)
#   "target_prev" / "target_next"     -> Q / E; LB / RB            (previous / next commander)
#   "ui_accept"                       -> Enter, Space; pad A       (Start run)
#   "ui_cancel"                       -> Esc; pad B, Menu          (Back)
#   Mouse: the arrows or a side card, Start run and Back.
# Hint context: MENU.
# ============================================================

@onready var _status_label: Label = %Status
@onready var _picker: CommanderPicker = %CommanderPicker


func _ready() -> void:
	_picker.confirmed.connect(_on_commander_picker_confirmed)
	_picker.back_requested.connect(_on_commander_picker_back_requested)
	_picker.show_model(
			CommanderSelectModel.build(CampaignService.DEFAULT_FACTION_ID),
			CampaignService.default_commander_type_id()
	)
	_picker.focus_carousel.call_deferred()


## The commander picker, for tests and captures.
func get_picker() -> CommanderPicker:
	return _picker


func _on_commander_picker_confirmed(type_id: String) -> void:
	var err: Error = SaveService.start_new_solo_run(RunSeed.NO_SEED, type_id)
	if err != OK:
		_status_label.text = "Couldn't start the run (%s)." % [error_string(err)]
		return
	SceneRouter.goto_screen(SceneRouter.Screen.LOADING)


func _on_commander_picker_back_requested() -> void:
	SceneRouter.goto_screen(SceneRouter.Screen.MAIN_MENU)
