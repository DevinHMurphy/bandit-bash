# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     boot.gd
# Author:
# Created:  October 9, 2026
# Modified: December 4, 2026
# ==============================================================================

extends Node
## Entry point (project.godot main scene). Initializes Steam and settings, then opens the first
## screen, which replaces boot with the [ScreenHost] that shows every screen out of battle
## ([code]SceneRouter[/code] builds it, as it does after each battle).
##
## Steam initializes before any screen loads so every screen reads
## [member SteamManager.is_available] as a settled fact. A failed init is not fatal: solo play
## works without Steam.[br]
## There is no start screen: the last selected save file opens and the Main Menu shows; with none
## to open, or one that fails to, Save Select shows. Settings come from that file first, so the
## first screen already uses them.[br]
## An invite accepted while the game was closed arrives as a launch argument; it is checked after
## the first screen opens, so accepting it routes from there like any other invite.[br]
## It also sets the window's clear colour to the style guide's [code]bg[/code] token, which every
## screen without a background of its own shows through.


func _ready() -> void:
	RenderingServer.set_default_clear_color(UiTokens.color(UiTokens.BG))
	SteamManager.initialize()
	SaveService.load_startup_settings()
	# Deferred because the tree is still being built during the main scene's _ready(). The invite
	# check is queued after it so the first screen is current when the invite is handled.
	SceneRouter.goto_screen.call_deferred(first_screen())
	SteamNetwork.check_launch_invite.call_deferred()


## Opens the last selected save file and returns the Main Menu, or returns Save Select when there
## is none or it fails to open (the file stays closed then).
static func first_screen() -> SceneRouter.Screen:
	var save_number: int = SaveService.get_last_selected()
	if save_number == SaveService.NO_SAVE_FILE:
		return SceneRouter.Screen.SAVE_SELECT
	var err: Error = SaveService.open_save_file(save_number)
	if err != OK:
		push_warning("Boot: save %d didn't open - %s" % [save_number, error_string(err)])
		return SceneRouter.Screen.SAVE_SELECT
	return SceneRouter.Screen.MAIN_MENU
