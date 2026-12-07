# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     menu_dialog.gd
# Author:
# Created:  December 4, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name MenuDialog
extends Control
## A modal question over a menu screen: the screen dimmed beneath, a titled panel holding a
## [MenuConfirm], at the width the asking screen picks ([constant WIDTH] unless a board draws it
## [constant NARROW_WIDTH] or [constant WIDE_WIDTH]). [method ask] opens it with focus on cancel,
## so a stray accept changes nothing; confirm emits [signal confirmed], cancel or ui_cancel
## [signal cancelled], and either closes it. While open, the dim takes every click and ui_cancel
## stops here, so the screen beneath acts on neither. The screen gives focus back after it closes.
## Shows at once, with no motion.

# ============================================================
# INPUT MAP SETUP:
#   "ui_cancel"            -> Esc; pad B          (read here in _input while open: cancels)
#   "ui_left" / "ui_right" / "ui_accept"          (not read here: the MenuConfirm's buttons, by
#                                                  the GUI)
#   Mouse: the two buttons; a click on the dim does nothing.
# ============================================================

## The player confirmed; the dialog has closed.
signal confirmed()

## The player cancelled, by button or ui_cancel; the dialog has closed.
signal cancelled()

## The panel's width for most questions (Abandon Run, Delete Save), in base units.
const WIDTH: int = 480

## The panel's width for a title with no question under it (Quit the game?), in base units.
const NARROW_WIDTH: int = 400

## The panel's width for the longest question (the hosted campaign's abandon), in base units.
const WIDE_WIDTH: int = 520

## The panel's heading, naming the step ("Delete Save").
@export var title_text: String = "":
	set(value):
		title_text = value
		if not is_node_ready():
			return
		_title_label.text = title_text
		_title_label.visible = not title_text.is_empty()

@onready var _dim: ColorRect = %Dim
@onready var _panel: PanelContainer = %Panel
@onready var _title_label: Label = %Title
@onready var _confirm: MenuConfirm = %Confirm


func _ready() -> void:
	_dim.color = UiTokens.with_alpha(UiTokens.BG, UiTokens.DIM_PAUSE_ALPHA)
	_title_label.text = title_text
	_title_label.visible = not title_text.is_empty()
	_confirm.confirmed.connect(_on_confirm_confirmed)
	_confirm.cancelled.connect(_on_confirm_cancelled)
	hide()


func _input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	_confirm.cancel()


## Opens the dialog over the screen, focus on cancel: [param heading] over [param question] (either
## may be empty), the buttons reading [param cancel_label] and [param confirm_label], the panel
## [param width] base units wide.
func ask(
		heading: String,
		question: String,
		cancel_label: String,
		confirm_label: String,
		width: int = WIDTH
) -> void:
	title_text = heading
	_confirm.question_text = question
	_confirm.cancel_text = cancel_label
	_confirm.confirm_text = confirm_label
	_panel.custom_minimum_size = Vector2(float(width), 0.0)
	show()
	_confirm.focus_first()


## Whether the dialog is open.
func is_open() -> bool:
	return visible


## The question shown.
func get_question() -> String:
	return _confirm.question_text


## The cancel button, for tests.
func get_cancel_button() -> Button:
	return _confirm.get_cancel_button()


## The confirm button, for tests.
func get_confirm_button() -> Button:
	return _confirm.get_confirm_button()


func _on_confirm_confirmed() -> void:
	hide()
	confirmed.emit()


func _on_confirm_cancelled() -> void:
	hide()
	cancelled.emit()
