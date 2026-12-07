# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     save_select_screen.gd
# Author:
# Created:  October 14, 2026
# Modified: December 7, 2026
# ==============================================================================

extends Control
## Save Select: the player chooses, makes or deletes a save file.
##
## Shown at launch when no save can be opened, and from the Main Menu's Change save. Entering
## leaves the open save file open, so B returns to the Main Menu while one is; with none open, B
## asks "Quit the game?". Quit closes the game at once.[br]
## One [SaveCard] per save file is added from [code]SaveService.SAVE_FILE_COUNT[/code], in a row
## of the scene's width; the screen is laid out on a 720-unit frame, centred on taller screens.
## Choosing a card opens that file (an empty one is made); delete asks first ([MenuDialog]). An
## open or delete that fails shows on that card's error line, one card's at a time; a file
## restored from its backup says so under its Delete. The row's cards share the tallest one's
## height. Focus starts on the open save, else the last selected. Hints show in the
## [ScreenHost]'s bar; no run bar.

# ============================================================
# INPUT MAP SETUP:
#   "ui_left" / "ui_right" -> arrows; d-pad, left stick   (GUI: move between the cards)
#   "ui_up" / "ui_down"    -> arrows; d-pad, left stick   (GUI: card, its Delete, Quit)
#   "ui_accept"            -> Enter, Space; pad A [Cross] (GUI: press the focused card or button)
#   "ui_cancel"            -> Esc; pad B [Circle]         (read here in _unhandled_input: the Main
#                             Menu with a save open, else the quit question; an open question
#                             reads it first and cancels)
#   "open_menu"            -> not read: Menu does nothing here
#   Mouse: a click on a card or button.
# Hint contexts: MENU (a save open), NO_SAVE (none open), DIALOG (a question open).
# ============================================================

## The hint bar's labels, by [code]CONTEXT/action[/code].
const HINT_LABELS: Dictionary[String, String] = {
	"MENU/ui_left": "Move",
	"MENU/ui_right": "Move",
	"MENU/ui_accept": "Select",
	"MENU/ui_cancel": "Main menu",
	"NO_SAVE/ui_left": "Move",
	"NO_SAVE/ui_right": "Move",
	"NO_SAVE/ui_accept": "Select",
	"NO_SAVE/ui_cancel": "Quit",
	"DIALOG/ui_left": "Move",
	"DIALOG/ui_right": "Move",
	"DIALOG/ui_accept": "Select",
	"DIALOG/ui_cancel": "Cancel",
}

const CARD_SCENE: PackedScene = preload("res://ui/screens/save_card.tscn")

## Called by Quit, and the quit question's Quit, in place of closing the game, when valid; tests
## set it.
var quit_handler: Callable = Callable()

# Save number waiting on the delete question; NO_SAVE_FILE while the quit question is open.
var _pending_delete: int = SaveService.NO_SAVE_FILE

@onready var _cards: HBoxContainer = %Cards
@onready var _quit_button: Button = %QuitButton
@onready var _dialog: MenuDialog = %Dialog
@onready var _hints: ScreenHints = %ScreenHints


func _ready() -> void:
	_quit_button.pressed.connect(_quit)
	_dialog.confirmed.connect(_on_dialog_confirmed)
	_dialog.cancelled.connect(_on_dialog_cancelled)
	_rebuild_cards()
	var first: int = SaveService.current_save_number
	if first == SaveService.NO_SAVE_FILE:
		first = SaveService.get_last_selected()
	_focus_card(first, true)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if SaveService.has_open_save_file():
		SceneRouter.goto_screen(SceneRouter.Screen.MAIN_MENU)
		return
	_pending_delete = SaveService.NO_SAVE_FILE
	# ASSUMPTION: the question stands as the dialog's title with no line under it, as the
	# SaveSelectQuit board draws it.
	_ask("Quit the game?", "", "Quit", MenuDialog.NARROW_WIDTH)


## The hint source the [ScreenHost] draws.
func get_hint_source() -> HintSource:
	return _hints


## The hint labels the [ScreenHost] draws.
func get_hint_labels() -> Dictionary[String, String]:
	return HINT_LABELS


## The cards, in save number order.
func get_cards() -> Array[SaveCard]:
	var shown: Array[SaveCard] = []
	for child: Node in _cards.get_children():
		var card: SaveCard = child as SaveCard
		if card != null and not card.is_queued_for_deletion():
			shown.append(card)
	return shown


## The open question, for tests.
func get_dialog() -> MenuDialog:
	return _dialog


## The error lines shown under the cards, joined by new lines; empty while none shows.
func get_error_text() -> String:
	var lines: PackedStringArray = []
	for card: SaveCard in get_cards():
		if not card.get_error_text().is_empty():
			lines.append(card.get_error_text())
	return "\n".join(lines)


## The notices shown under the cards' Deletes, joined by new lines; empty while none shows.
func get_notice_text() -> String:
	var lines: PackedStringArray = []
	for card: SaveCard in get_cards():
		if not card.get_notice_text().is_empty():
			lines.append(card.get_notice_text())
	return "\n".join(lines)


func _rebuild_cards() -> void:
	for child: Node in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	var floor_count: int = RunSummaryText.floor_count()
	for save_number: int in range(1, SaveService.SAVE_FILE_COUNT + 1):
		var summary: SaveFileSummary = SaveService.get_summary(save_number)
		var card: SaveCard = CARD_SCENE.instantiate()
		_cards.add_child(card)
		card.show_summary(summary, floor_count)
		card.open_requested.connect(_on_card_open_requested)
		card.delete_requested.connect(_on_card_delete_requested)
	_match_card_heights.call_deferred()
	_update_context()


# Raises every card to the tallest one's contents, so the Deletes line up; deferred from a
# rebuild, once the cards' text has its width.
func _match_card_heights() -> void:
	var cards: Array[SaveCard] = get_cards()
	var tallest: int = 0
	for card: SaveCard in cards:
		tallest = maxi(tallest, card.get_needed_height())
	for card: SaveCard in cards:
		card.match_height(tallest)


# Shows text on save_number's error line and clears every other card's.
func _show_error(save_number: int, text: String) -> void:
	for card: SaveCard in get_cards():
		card.show_error(text if card.get_index() == save_number - 1 else "")


func _update_context() -> void:
	if _dialog.is_open():
		_hints.context = &"DIALOG"
	elif SaveService.has_open_save_file():
		_hints.context = &"MENU"
	else:
		_hints.context = &"NO_SAVE"


func _ask(
		heading: String, question: String, confirm_label: String, width: int = MenuDialog.WIDTH
) -> void:
	_dialog.ask(heading, question, "Cancel", confirm_label, width)
	_update_context()


# Focuses the given save's card, or the first that can be opened, else Quit. Deferred at entry,
# when the cards aren't laid out yet.
func _focus_card(save_number: int, is_deferred: bool = false) -> void:
	var target: Control = null
	var cards: Array[SaveCard] = get_cards()
	for card: SaveCard in cards:
		var button: Button = card.get_open_button()
		if button == null:
			continue
		if target == null or card.get_index() == save_number - 1:
			target = button
	if target == null:
		target = _quit_button
	if is_deferred:
		target.grab_focus.call_deferred()
	else:
		target.grab_focus()


func _quit() -> void:
	if quit_handler.is_valid():
		quit_handler.call()
		return
	get_tree().quit()


func _on_card_open_requested(save_number: int) -> void:
	if save_number == SaveService.current_save_number:
		SceneRouter.goto_screen(SceneRouter.Screen.MAIN_MENU)
		return
	var err: Error = SaveService.open_save_file(save_number)
	if err != OK:
		_show_error(save_number, "Couldn't open save %d (%s)." % [save_number, error_string(err)])
		_update_context()
		return
	SceneRouter.goto_screen(SceneRouter.Screen.MAIN_MENU)


func _on_card_delete_requested(save_number: int) -> void:
	_pending_delete = save_number
	_ask("Delete Save", "Delete save %d? This can't be undone." % [save_number], "Delete")


func _on_dialog_confirmed() -> void:
	if _pending_delete == SaveService.NO_SAVE_FILE:
		_update_context()
		_quit()
		return
	var save_number: int = _pending_delete
	var err: Error = SaveService.delete_save_file(save_number)
	_rebuild_cards()
	if err != OK:
		_show_error(
				save_number, "Couldn't delete save %d (%s)." % [save_number, error_string(err)]
		)
	_focus_card(save_number)


func _on_dialog_cancelled() -> void:
	_update_context()
	if _pending_delete == SaveService.NO_SAVE_FILE:
		_focus_card(SaveService.get_last_selected())
		return
	var cards: Array[SaveCard] = get_cards()
	var index: int = _pending_delete - 1
	if index >= 0 and index < cards.size() and cards[index].get_delete_button().visible:
		cards[index].get_delete_button().grab_focus()
	else:
		_focus_card(_pending_delete)
