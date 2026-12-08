# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     team_panel.gd
# Author:
# Created:  November 21, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name TeamPanel
extends Control
## A co-op run's teammates, over the campaign screen that opened it on request: its [TeamList] (a
## [TeammateRow] per seat but the screen's own, each with their gold, army, units and heirlooms as
## the run saved them and the screen's note), then Close at the end. Reading only; the dimmed
## backdrop takes every click outside the panel. The campaign map shows the same list as the
## [ArmyView]'s Team tab instead.
##
## The screen calls [method open] from its Team button or the team_panel action and
## [method refresh] after any batch while it shows. It sets [member hints]' context to TEAM while
## open, TEAM_HEIRLOOMS while a row's heirlooms have focus, and gives back the context and the
## focus it found when it closes.

# ============================================================
# INPUT MAP SETUP (built-in ui_* actions; "team_panel" (Tab; pad X) is read by the screen, which
# opens and closes the panel):
#   "ui_up" / "ui_down" -> arrows; d-pad, left stick   (through the GUI: along the rows and Close;
#                          the ends stop)
#   "ui_accept"         -> Enter, Space; pad A [Cross] (through the GUI: a row's heirlooms, or
#                          Close)
#   "ui_cancel"         -> Esc; pad B [Circle] (read in _input while shown: closes,
#                          after a row with focus on its heirlooms has taken it; taken first, so
#                          the pause menu doesn't open over the panel)
#   Mouse: clicks on the rows' buttons and Close; hovering a heirloom shows its tooltip.
# ============================================================

## The panel closed.
signal closed()

## The hint context while the rows show.
const HINT_TEAM: StringName = &"TEAM"

## The hint context while a row's heirlooms have focus.
const HINT_HEIRLOOMS: StringName = &"TEAM_HEIRLOOMS"

## How dark the backdrop over the screen is.[br]
## [b]0.0:[/b] no dimming; [b]1.0:[/b] the screen hidden. 0.6 matches the [ArmyView]'s.
@export_range(0.0, 1.0, 0.05) var backdrop_alpha: float = 0.6

## The screen's hints, whose context follows the panel. [b]Unset:[/b] the hints stay as they are.
@export var hints: ScreenHints = null

# The hint context and the focus found at open(), given back at close().
var _context_before: StringName = &""
var _focus_before: Control = null

@onready var _backdrop: ColorRect = %Backdrop
@onready var _list: TeamList = %TeamList
@onready var _close_button: Button = %CloseButton


func _ready() -> void:
	visible = false
	_backdrop.color = UiTokens.with_alpha(UiTokens.BG, backdrop_alpha)
	_close_button.pressed.connect(close)
	_list.heirlooms_opened.connect(_on_list_heirlooms_opened)
	_list.heirlooms_closed.connect(_on_list_heirlooms_closed)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	close()


## Opens over the screen with every teammate of seat [param seat] in [param session]'s run,
## [param notes] (by seat) under their heirlooms, focusing the first row.
func open(
		session: CampaignSession, seat: int, notes: Dictionary[int, String] = {}
) -> void:
	_focus_before = get_viewport().gui_get_focus_owner()
	if hints != null:
		_context_before = hints.context
		hints.context = HINT_TEAM
	visible = true
	_list.show_team(session, seat, notes)
	_list.link_column(_close_button)
	var rows: Array[TeammateRow] = get_rows()
	(rows[0].get_name_button() if not rows.is_empty() else _close_button).grab_focus()


## Shows the run as saved again, [param notes] (by seat) replacing the rows' notes when given.
## Keeps focus on the same row. Does nothing while closed.
func refresh(notes: Dictionary[int, String] = {}) -> void:
	if not visible:
		return
	_list.refresh(notes)
	_list.link_column(_close_button)


## Hides the panel, gives back the focus and hint context it found, and reports [signal closed].
func close() -> void:
	if not visible:
		return
	visible = false
	if hints != null:
		hints.context = _context_before
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	_focus_before = null
	closed.emit()


## Each teammate's row, in seat order, for tests.
func get_rows() -> Array[TeammateRow]:
	return _list.get_rows()


## The Close button, for tests.
func get_close_button() -> Button:
	return _close_button


func _on_list_heirlooms_opened() -> void:
	if hints != null:
		hints.context = HINT_HEIRLOOMS


func _on_list_heirlooms_closed() -> void:
	if hints != null and visible:
		hints.context = HINT_TEAM
