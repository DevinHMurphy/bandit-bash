# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     objective_panel.gd
# Author:
# Created:  November 5, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name ObjectivePanel
extends PanelContainer
## The map's objective on the HUD: its text, such as "Rout: defeat every enemy" (combat UI plan,
## question 11; game-vision.md, Combat maps: Objectives), and under it the objective's own HUD.
##
## The objectives' scenes ([RoutObjective], [LeaderObjective], [SeizeObjective],
## [SurviveObjective], [DefendObjective]) and the [ReinforcementStatus] are children of
## [code]%Details[/code], each an [ObjectiveDetail]; [method show_view] shows those whose
## [method ObjectiveDetail.is_shown_for] holds for the map and hides the rest, so a new
## objective's scene is added there in the editor. [BattleHud] draws it on every settle, so it
## follows enemies falling and turns passing. Under them, while the objective marks something to
## go to ([ObjectiveFinder]), the Find row shows Find's key ([method show_find]). Holds no rules.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

## The line shown before the objective; empty shows the objective alone.
@export var heading: String = "Objective"

## The Find row's word, after its key.
@export var find_text: String = "Find"

## Draws the Find row's key chip as the hint bar draws a key, for the device family in use.[br]
## [b]Unset:[/b] no key chip shows; the word does.
@export var hints: ControlHintBar = null

## The action whose key the Find row shows.
@export var find_action: StringName = &"find_objective"

## How tall the key chip draws a glyph.[br]
## [b]Units:[/b] pixels at the base size.
@export_range(8, 32, 1) var glyph_height: int = 16

var _view: HudViewModel.ObjectiveView = null
# The family the key chip was last drawn for; -2 before the first draw (-1 is no hint bar).
var _chip_family: int = -2
# KeyBindings.revision() when the chip was last drawn; -1 before the first draw.
var _chip_bindings: int = -1

@onready var _heading: Label = %Heading
@onready var _text: Label = %Text
@onready var _details: VBoxContainer = %Details
@onready var _find_row: Control = %FindRow
@onready var _find_chip: Control = %FindKeyChip
@onready var _find_key: RichTextLabel = %FindKey
@onready var _find_label: Label = %FindText


func _ready() -> void:
	_heading.text = heading
	_heading.visible = not heading.is_empty()
	_find_label.text = find_text
	_find_row.visible = false


# The key chip follows the device in use and the bindings; drawn again only when either changes.
func _process(_delta: float) -> void:
	var family: int = hints.get_family() if is_instance_valid(hints) else -1
	if family != _chip_family or KeyBindings.revision() != _chip_bindings:
		_chip_family = family
		_chip_bindings = KeyBindings.revision()
		_draw_find_key()


## Shows [param text] as the objective, with no details; [method show_view] shows both.
func show_objective(text: String) -> void:
	_text.text = text


## Shows [param view]'s text and the details that apply to it; null shows no objective.
func show_view(view: HudViewModel.ObjectiveView) -> void:
	_view = view
	show_objective("" if view == null else view.text)
	for detail: ObjectiveDetail in get_details():
		detail.visible = view != null and detail.is_shown_for(view)
		if detail.visible:
			detail.show_objective(view)


## Shows the Find row while [param has_targets]: the objective marks somewhere Find goes.
func show_find(has_targets: bool) -> void:
	_find_row.visible = has_targets


## The Find row's key without markup or glyphs, then its word; empty while hidden, for tests.
func get_find_text() -> String:
	if not _find_row.visible:
		return ""
	var key: String = _find_key.get_parsed_text() if _find_chip.visible else ""
	return ("%s %s" % [key, _find_label.text]).strip_edges()


## The view shown; null before [method show_view].
func get_view() -> HudViewModel.ObjectiveView:
	return _view


## The objective shown.
func get_text() -> String:
	return _text.text


## Every detail scene under [code]%Details[/code], shown or not, in order.
func get_details() -> Array[ObjectiveDetail]:
	var found: Array[ObjectiveDetail] = []
	for child: Node in _details.get_children():
		var detail: ObjectiveDetail = child as ObjectiveDetail
		if detail != null:
			found.append(detail)
	return found


## The details shown now, for tests.
func get_shown_details() -> Array[ObjectiveDetail]:
	var shown: Array[ObjectiveDetail] = []
	for detail: ObjectiveDetail in get_details():
		if detail.visible:
			shown.append(detail)
	return shown


# The chip shows the Find action's key for the family in use; hidden with no hint bar or binding.
func _draw_find_key() -> void:
	var markup: String = ""
	if is_instance_valid(hints) and hints.is_bound(find_action):
		markup = hints.key_markup(find_action, glyph_height)
	_find_key.text = markup
	_find_chip.visible = not markup.is_empty()
