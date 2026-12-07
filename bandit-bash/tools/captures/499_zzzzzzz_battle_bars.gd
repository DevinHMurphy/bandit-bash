# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzz_battle_bars.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The shared bars and the terrain cards (BarsReference, TerrainCards), staged on a sheet laid
## over the screen and taken away after, so the screen and the run are as they were: the HP bar at
## 40 and 23 HP, 12 HP with 45 Block, and each forecast state (loss, defeat with its odds, heal,
## Block taken, the darkness, an object destroyed) with its chip in the forecast's 18-unit slot,
## beside the Stance bar kept, breaking, may-break and Broken; then a card for each terrain bonus
## shape and each hint: seize, defend, defend taken, open and closed points, a chest and a lever
## to Use, a chest opened, a door a lever moves, and a seize tile with hints off. Every shot is
## staged. Runs after 499_zzzzzz_map_tokens by name; needs no screen in particular.

const HP_BAR_SCENE: PackedScene = preload("res://ui/common/bars/hp_bar.tscn")
const STANCE_BAR_SCENE: PackedScene = preload("res://ui/common/bars/stance_bar.tscn")
const CARD_SCENE: PackedScene = preload("res://ui/battle/board/terrain_card.tscn")
const BATTLE_THEME: Theme = preload("res://ui/theme/battle_theme.tres")

# Above every screen layer, so the sheet covers the screen.
const SHEET_LAYER: int = 100

# The forecast's bar slot (P24 201), and the Stance bar's beside it.
const BAR_SLOT: Vector2 = Vector2(220.0, 18.0)
const STANCE_SLOT: Vector2 = Vector2(90.0, 18.0)

# The label column's width, and the number's before each bar: wide enough for "40/40".
const LABEL_WIDTH: float = 140.0
const NUMBER_WIDTH: float = 40.0

# The terrain card's width in the right column.
const CARD_WIDTH: float = 250.0

# The sheet's margin and the gap between rows and cards.
const MARGIN: int = 24
const GAP: int = 12

var _layer: CanvasLayer = null


func run() -> bool:
	await _bar_shots()
	await _card_shots()
	return true


# Each HP bar state beside a Stance bar state, labelled.
func _bar_shots() -> void:
	var rows: VBoxContainer = _sheet()
	# [label, hp, max, block, after, after_block, darkness, odds, is_object, stance, max, after,
	# maybe]
	var states: Array[Array] = [
		["40 HP", 40, 40, 0, -1, -1, -1, "", false, 3, 3, -1, -1],
		["23 HP", 23, 23, 0, -1, -1, -1, "", false, 2, 2, -1, -1],
		["12 HP + 45 Block", 12, 40, 45, -1, -1, -1, "", false, 3, 3, -1, -1],
		["Loss 30 to 20", 30, 40, 6, 20, 0, -1, "", false, 3, 3, 2, -1],
		["Defeated, 62%", 12, 40, 4, 0, 0, -1, "62%", false, 3, 3, 2, 1],
		["Heal 30 to 36", 30, 40, 0, 36, -1, -1, "", false, 3, 3, -1, -1],
		["Blocked", 30, 40, 6, 30, 2, -1, "", false, 2, 3, 0, -1],
		["Darkness 30 to 22", 30, 40, 6, -1, -1, 22, "", false, 3, 3, -1, -1],
		["Object destroyed", 8, 20, 0, 0, -1, -1, "", true, 0, 0, -1, -1],
	]
	for state: Array in states:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", GAP)
		rows.add_child(row)
		var label: Label = Label.new()
		label.theme_type_variation = &"CombatLabel"
		label.custom_minimum_size = Vector2(LABEL_WIDTH, 0.0)
		label.text = state[0]
		row.add_child(label)
		var hp: int = state[1]
		var max_hp: int = state[2]
		var block: int = state[3]
		var after: int = state[4]
		var after_block: int = state[5]
		var darkness: int = state[6]
		var odds: String = state[7]
		var bar: HpBar = HP_BAR_SCENE.instantiate()
		bar.custom_minimum_size = BAR_SLOT
		bar.are_chips_shown = true
		bar.is_number_shown = true
		bar.number_width = NUMBER_WIDTH
		bar.is_object = state[8]
		row.add_child(bar)
		bar.show_hp(hp, max_hp)
		bar.show_block(block)
		if after >= 0:
			bar.show_preview(after, after_block, odds)
		elif darkness >= 0:
			bar.show_darkness(darkness)
		var stance_now: int = state[9]
		var stance_max: int = state[10]
		var stance_after: int = state[11]
		var stance_maybe: int = state[12]
		if stance_max <= 0:
			continue
		var stance: StanceBar = STANCE_BAR_SCENE.instantiate()
		stance.custom_minimum_size = STANCE_SLOT
		stance.are_chips_shown = true
		row.add_child(stance)
		stance.show_stance(stance_now, stance_max)
		if stance_after >= 0:
			stance.show_preview(stance_after, stance_maybe)
	await frames(SETTLE_FRAMES)
	note("499_ur14b_bars: staged bars, not a battle's")
	await capture("499_ur14b_bars")
	_layer.free()


# A card for each bonus shape and each hint.
func _card_shots() -> void:
	var rows: VBoxContainer = _sheet()
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", GAP)
	grid.add_theme_constant_override(&"v_separation", GAP)
	rows.add_child(grid)
	var cards: Array[HudViewModel.TileView] = [
		_terrain("Fort", 20, 2, 2, "Serjeant"),
		_terrain("Forest", 15, 1, 0, ""),
		_terrain("Pit", -5, 0, 0, ""),
		_terrain("Plain", 0, 0, 0, ""),
		_marked(ObjectiveTileMark.Kind.SEIZE),
		_marked(ObjectiveTileMark.Kind.DEFEND),
		_marked(ObjectiveTileMark.Kind.DEFEND_TAKEN),
		_marked(ObjectiveTileMark.Kind.POINT_OPEN),
		_marked(ObjectiveTileMark.Kind.POINT_CLOSED),
		_used(MapLayout.ObjectKind.CHEST, "", false),
		_used(MapLayout.ObjectKind.CHEST, "", true),
		_used(MapLayout.ObjectKind.LEVER, "A", false),
		_used(MapLayout.ObjectKind.DOOR, "A", false),
	]
	for view: HudViewModel.TileView in cards:
		grid.add_child(_card(view, true))
	grid.add_child(_card(_marked(ObjectiveTileMark.Kind.SEIZE), false))
	await frames(SETTLE_FRAMES)
	note("499_ur14b_terrain_cards: staged tiles, not a map's; the last with tile hints off")
	await capture("499_ur14b_terrain_cards")
	_layer.free()


# A fresh sheet over the screen in the battle theme, its rows' column returned.
func _sheet() -> VBoxContainer:
	_layer = CanvasLayer.new()
	_layer.layer = SHEET_LAYER
	tree.root.add_child(_layer)
	var back: ColorRect = ColorRect.new()
	back.color = UiTokens.combat_color(UiTokens.COMBAT_SCREEN)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(back)
	var margin: MarginContainer = MarginContainer.new()
	margin.theme = BATTLE_THEME
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		margin.add_theme_constant_override(side, MARGIN)
	_layer.add_child(margin)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", GAP)
	margin.add_child(rows)
	return rows


func _card(view: HudViewModel.TileView, are_hints_shown: bool) -> TerrainCard:
	var card: TerrainCard = CARD_SCENE.instantiate()
	card.custom_minimum_size = Vector2(CARD_WIDTH, 0.0)
	card.are_hints_shown = are_hints_shown
	card.show_tile(view)
	return card


func _terrain(
		terrain_name: String, avoid: int, defense: int, resistance: int, occupant: String
) -> HudViewModel.TileView:
	var view: HudViewModel.TileView = HudViewModel.TileView.new()
	view.is_on_map = true
	view.terrain_name = terrain_name
	view.avoid = avoid
	view.defense = defense
	view.resistance = resistance
	view.occupant_name = occupant
	return view


func _marked(kind: ObjectiveTileMark.Kind) -> HudViewModel.TileView:
	var view: HudViewModel.TileView = _terrain("Plain", 0, 0, 0, "")
	var mark: ObjectiveTileMark = ObjectiveTileMark.new()
	mark.kind = kind
	mark.wave_turn = 3 if kind == ObjectiveTileMark.Kind.POINT_OPEN else -1
	view.objective_mark = mark
	return view


func _used(kind: MapLayout.ObjectKind, tag: String, is_spent: bool) -> HudViewModel.TileView:
	var view: HudViewModel.TileView = _terrain("Floor", 0, 0, 0, "")
	view.use_kind = kind
	view.use_tag = tag
	view.is_use_spent = is_spent
	return view
