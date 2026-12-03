# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_choice_panel.gd
# Author:
# Created:  November 19, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name UnitChoicePanel
extends VBoxContainer
## Which of the army's living units a choice names: the one to upgrade, the one a recruit
## replaces. One column of buttons, a unit each in roster order, then Back; a unit that can't be
## named (the commander, a basic unit, one upgraded already) is greyed out with the reason, its own
## when given, and left out of the focus order, as [PlacementPanel]'s choices are. Given previews
## (the Camp's Train), a unit's [UpgradePreviewLine] sits under its button, outside the focus order.
##
## The column links up and down and stops at its ends; left and right stay put. It only asks:
## [signal unit_chosen] and [signal cancelled] go to its screen ([StartingOfferView], the Camp, an
## event), which builds the command. It reads no input action itself.

## The player chose the unit [param unit_id].
signal unit_chosen(unit_id: String)

## The player pressed Back.
signal cancelled()

## Each choice's least width, so a unit's name and its reason fit on one line at 1280×720.[br]
## [b]Units:[/b] base units. [b]0:[/b] as wide as its text.
@export var choice_width: float = 420.0

## The line placed under a unit's button when [method show_units] is given its preview: an
## [UpgradePreviewLine] scene.[br]
## [b]Unset:[/b] no preview shows and an error is reported when one is asked for.
@export var preview_line_scene: PackedScene = null

@onready var _question_label: Label = %Question
@onready var _choices: VBoxContainer = %Choices


## Asks [param question] about [param seat_run]'s living units, each shown as [param verb] and
## its name ([method RecruitOfferCard.title_of]); only those in [param eligible] can be pressed,
## the rest show their reason in [param refusals] (by instance id), else [param refusal]. Focuses
## the first that can.[br]
## [param previews]: a line under a unit's button, by instance id ([UpgradePreviewModel]); empty,
## as the starting offer and events pass, shows none.
func show_units(
		question: String,
		seat_run: SeatRun,
		catalog: EffectCatalog.Index,
		eligible: PackedStringArray,
		verb: String,
		refusal: String,
		previews: Dictionary[String, String] = {},
		refusals: Dictionary[String, String] = {},
) -> void:
	_question_label.text = question
	for child: Node in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	for unit: UnitInstance in seat_run.army:
		var can: bool = eligible.has(unit.instance_id)
		var text: String = "%s %s" % [verb, RecruitOfferCard.title_of(unit, catalog)]
		if not can:
			text += " (%s)" % [refusals.get(unit.instance_id, refusal)]
		var button: Button = _add_choice(text, can, _on_unit_pressed.bind(unit.instance_id))
		if previews.has(unit.instance_id):
			_add_preview(previews[unit.instance_id], unit.instance_id, button)
	_add_choice("Back", true, _on_back_pressed)
	var column: Array[Button] = []
	for button: Button in get_choice_buttons():
		if not button.disabled:
			column.append(button)
	for i: int in column.size():
		var button: Button = column[i]
		var self_path: NodePath = button.get_path_to(button)
		button.focus_neighbor_top = button.get_path_to(column[maxi(i - 1, 0)])
		button.focus_neighbor_bottom = button.get_path_to(column[mini(i + 1, column.size() - 1)])
		button.focus_neighbor_left = self_path
		button.focus_neighbor_right = self_path
		button.focus_previous = button.focus_neighbor_top
		button.focus_next = button.focus_neighbor_bottom
	column[0].grab_focus()


## Every choice button shown, units then Back, for the view and tests.
func get_choice_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	for child: Node in _choices.get_children():
		if child is Button and not child.is_queued_for_deletion():
			buttons.append(child as Button)
	return buttons


## Every preview line shown, in roster order, for the view and tests; empty without previews.
func get_preview_lines() -> Array[UpgradePreviewLine]:
	var lines: Array[UpgradePreviewLine] = []
	for child: Node in _choices.get_children():
		if child is UpgradePreviewLine and not child.is_queued_for_deletion():
			lines.append(child as UpgradePreviewLine)
	return lines


func _add_choice(text: String, is_enabled: bool, chosen: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(choice_width, 0.0)
	button.disabled = not is_enabled
	button.focus_mode = Control.FOCUS_ALL if is_enabled else Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(chosen)
	_choices.add_child(button)
	return button


# The preview line under button, as wide as the choices, so a long line wraps under its unit.
func _add_preview(text: String, unit_id: String, button: Button) -> void:
	if preview_line_scene == null:
		push_error("UnitChoicePanel: no preview line scene set")
		return
	var line: UpgradePreviewLine = preview_line_scene.instantiate() as UpgradePreviewLine
	if line == null:
		push_error("UnitChoicePanel: the preview line scene isn't an UpgradePreviewLine")
		return
	line.custom_minimum_size = Vector2(choice_width, 0.0)
	_choices.add_child(line)
	line.show_line(text, unit_id, button)


func _on_unit_pressed(unit_id: String) -> void:
	unit_chosen.emit(unit_id)


func _on_back_pressed() -> void:
	cancelled.emit()
