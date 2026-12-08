# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     combat_general_page.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name CombatGeneralPage
extends VBoxContainer
## Combat options' General tab: the event log's kinds and whether it opens at battle start, the
## enemy and Darkness phases' playback, and the battle's rows (opening swap, inventory on units,
## tile hints, item and trait details).
##
## Edits the [SettingsData] given to [method show_settings] in place, emitting [signal changed]
## on each edit; the [CombatOptions] panel holds that copy and applies it. Keys, pads and the mouse
## reach every row: up and down move between rows, left and right between cards and segments.
##
## @tutorial(Save system, Settings): docs/design/save-system.md

## A row changed the settings being edited.
signal changed()

## The count beside "Show in the log": [code]%d[/code] the kinds shown, then the kinds there are.
@export var count_format: String = "%d of %d on"

var _settings: SettingsData = SettingsData.new()
var _cards: Array[LogKindCard] = []

@onready var _grid: GridContainer = %LogGrid
@onready var _count: Label = %Count
@onready var _open_log: OptionToggleRow = %OpenLogRow
@onready var _playback: OptionChoice = %PlaybackChoice
# ASSUMPTION: (P24 301) the row states the game's co-op rule (each player's own setting decides
# their units' swap) in place of open-questions.md 104's "solo battles only".
@onready var _opening_swap: OptionToggleRow = %OpeningSwapRow
@onready var _inventory: OptionToggleRow = %InventoryRow
@onready var _tile_hints: OptionToggleRow = %TileHintsRow
@onready var _details: OptionChoice = %DetailChoice


func _ready() -> void:
	for child: Node in _grid.get_children():
		var card: LogKindCard = child as LogKindCard
		if card == null:
			continue
		_cards.append(card)
		card.toggled_on.connect(_on_card_toggled_on.bind(card))
	_open_log.toggled_on.connect(_on_open_log_toggled_on)
	_playback.chosen.connect(_on_playback_chosen)
	_opening_swap.toggled_on.connect(_on_opening_swap_toggled_on)
	_inventory.toggled_on.connect(_on_inventory_toggled_on)
	_tile_hints.toggled_on.connect(_on_tile_hints_toggled_on)
	_details.chosen.connect(_on_details_chosen)
	show_settings(_settings)


## Shows [param settings] and edits it from now on.
func show_settings(settings: SettingsData) -> void:
	_settings = settings
	if not is_node_ready():
		return
	for card: LogKindCard in _cards:
		card.set_checked(settings.is_log_kind_shown(card.kind))
	_open_log.set_on(settings.is_log_open_at_start)
	_playback.choose(settings.playback_mode)
	_opening_swap.set_on(settings.is_opening_swap_on)
	_inventory.set_on(settings.is_unit_inventory_shown)
	_tile_hints.set_on(settings.are_tile_hints_shown)
	_details.choose(settings.detail_level)
	_refresh_count()


## Focuses the page's first row, the first log kind.
func focus_first() -> void:
	if not _cards.is_empty():
		_cards[0].grab_focus()


## The card for [param kind] (one of [constant SettingsData.LOG_KINDS]); null for none.
func get_log_card(kind: String) -> LogKindCard:
	for card: LogKindCard in _cards:
		if card.kind == kind:
			return card
	return null


## The "Open the log at battle start" row.
func get_open_log_row() -> OptionToggleRow:
	return _open_log


## The playback choice: its index is a [enum SettingsData.PlaybackMode].
func get_playback_choice() -> OptionChoice:
	return _playback


## The opening swap row.
func get_opening_swap_row() -> OptionToggleRow:
	return _opening_swap


## The "Show inventory on units" row.
func get_inventory_row() -> OptionToggleRow:
	return _inventory


## The tile hints row.
func get_tile_hints_row() -> OptionToggleRow:
	return _tile_hints


## The item and trait details choice: its index is a [enum SettingsData.DetailLevel].
func get_detail_choice() -> OptionChoice:
	return _details


## The count beside "Show in the log".
func get_count_text() -> String:
	return _count.text


func _refresh_count() -> void:
	_count.text = count_format % [_settings.log_filters.size(), SettingsData.LOG_KINDS.size()]


func _on_card_toggled_on(is_shown: bool, card: LogKindCard) -> void:
	_settings.set_log_kind_shown(card.kind, is_shown)
	_refresh_count()
	changed.emit()


func _on_open_log_toggled_on(is_on: bool) -> void:
	_settings.is_log_open_at_start = is_on
	changed.emit()


func _on_playback_chosen(index: int) -> void:
	_settings.playback_mode = index as SettingsData.PlaybackMode
	changed.emit()


func _on_opening_swap_toggled_on(is_on: bool) -> void:
	_settings.is_opening_swap_on = is_on
	changed.emit()


func _on_inventory_toggled_on(is_on: bool) -> void:
	_settings.is_unit_inventory_shown = is_on
	changed.emit()


func _on_tile_hints_toggled_on(is_on: bool) -> void:
	_settings.are_tile_hints_shown = is_on
	changed.emit()


func _on_details_chosen(index: int) -> void:
	_settings.detail_level = index as SettingsData.DetailLevel
	changed.emit()
