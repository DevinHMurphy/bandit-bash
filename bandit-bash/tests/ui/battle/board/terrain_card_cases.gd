# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     terrain_card_cases.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The [TerrainCard]'s states (TerrainCards; P24 199, 206, 207), for the ui/board suite: every
## terrain under [code]data/terrain/[/code] by name with its Avoid, Armor and vs Magic capsules
## signed and its zeros hidden; each objective mark's hint in its colours, and with tile hints off
## no hint line while the mark still shows by the name; each Use object's hint in the Use blue,
## a lever's with its group letter, a door a lever moves with that lever's, a container opened or
## searched in grey; no lever ever greys, as a lever is no container; and a tile shown before the
## card is ready draws once it is. No autoload is named.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const TERRAIN_DIR: String = "res://data/terrain/"
const CARD_SCENE: PackedScene = preload("res://ui/battle/board/terrain_card.tscn")
const BATTLE_THEME: Theme = preload("res://ui/theme/battle_theme.tres")

# Each mark's hint box type.
const MARK_TYPES: Dictionary[ObjectiveTileMark.Kind, StringName] = {
	ObjectiveTileMark.Kind.SEIZE: &"TerrainHintSeize",
	ObjectiveTileMark.Kind.DEFEND: &"TerrainHintDefend",
	ObjectiveTileMark.Kind.DEFEND_TAKEN: &"TerrainHintDanger",
	ObjectiveTileMark.Kind.POINT_OPEN: &"TerrainHintReinforce",
	ObjectiveTileMark.Kind.POINT_CLOSED: &"TerrainHintClosed",
}

# The wave turn an open point's case sets.
const WAVE_TURN: int = 3

var _check: Callable
var _root: Node = null
var _holder: Control = null
var _card: TerrainCard = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where the card is added, so its nodes are in the tree.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_holder = Control.new()
	_holder.theme = BATTLE_THEME
	_root.add_child(_holder)
	_card = CARD_SCENE.instantiate()
	_holder.add_child(_card)
	_test_terrains()
	_test_marks()
	_test_hints_off()
	_test_use()
	_test_before_ready()
	_holder.free()


# A card handed its tile before it enters the tree draws that tile once it is ready.
func _test_before_ready() -> void:
	var card: TerrainCard = CARD_SCENE.instantiate()
	var view: HudViewModel.TileView = _tile_view()
	view.terrain_name = "Forest"
	view.objective_mark = _mark(ObjectiveTileMark.Kind.SEIZE)
	card.show_tile(view)
	_holder.add_child(card)
	var texts: PackedStringArray = card.get_texts()
	_check.call("terrain card: a tile shown before the card is ready draws once it is", (
			texts[0] == "Forest" and card.is_mark_shown()
	), "%s, mark %s" % [texts, card.is_mark_shown()])
	card.free()


# Every terrain: its name, an "Empty" occupant, and each non-zero bonus as a signed capsule.
func _test_terrains() -> void:
	var wrong: PackedStringArray = []
	var count: int = 0
	for file_name: String in DirAccess.get_files_at(TERRAIN_DIR):
		if file_name.get_extension() != "tres":
			continue
		var terrain: TerrainDefinition = load(TERRAIN_DIR + file_name) as TerrainDefinition
		if terrain == null:
			wrong.append("%s doesn't load" % [file_name])
			continue
		count += 1
		var view: HudViewModel.TileView = _tile_view()
		view.terrain_name = terrain.display_name
		view.avoid = terrain.avoid
		view.defense = terrain.defense
		view.resistance = terrain.resistance
		_card.show_tile(view)
		var expected: PackedStringArray = []
		var bonuses: Array[Array] = [
			[_card.avoid_label, terrain.avoid],
			[_card.armor_label, terrain.defense],
			[_card.magic_label, terrain.resistance],
		]
		for bonus: Array in bonuses:
			var value: int = bonus[1]
			if value != 0:
				expected.append("%s %s" % [bonus[0], _card.bonus_format % [value]])
		var texts: PackedStringArray = _card.get_texts()
		var capsules: PackedStringArray = _card.get_capsule_texts()
		if (
				texts[0] != terrain.display_name
				or texts[1] != _card.empty_text
				or capsules != expected
				or _card.is_mark_shown()
				or not _card.get_hint_text().is_empty()
		):
			wrong.append("%s: %s, %s (expected %s)" % [terrain.id, texts, capsules, expected])
	_check.call("terrain card: every terrain's name and signed capsules, zeros hidden", (
			count > 20 and wrong.is_empty()
	), "%d terrains; %s" % [count, "; ".join(wrong.slice(0, 3))])


# Each mark: its glyph by the name, its hint, its colours.
func _test_marks() -> void:
	var wrong: PackedStringArray = []
	for kind: ObjectiveTileMark.Kind in MARK_TYPES:
		var view: HudViewModel.TileView = _tile_view()
		view.objective_mark = _mark(kind)
		_card.show_tile(view)
		if (
				not _card.is_mark_shown()
				or _card.get_hint_text() != view.objective_mark.hint()
				or _card.get_hint_type() != MARK_TYPES[kind]
		):
			wrong.append("%d: '%s' %s" % [kind, _card.get_hint_text(), _card.get_hint_type()])
	var open: ObjectiveTileMark = _mark(ObjectiveTileMark.Kind.POINT_OPEN)
	_check.call("terrain card: each objective mark's hint in its colours, the point's wave named", (
			wrong.is_empty() and open.hint().contains("turn %d" % [WAVE_TURN])
	), "; ".join(wrong))


# Tile hints off: no hint line, the mark still by the name; on again, the hint is back.
func _test_hints_off() -> void:
	var view: HudViewModel.TileView = _tile_view()
	view.objective_mark = _mark(ObjectiveTileMark.Kind.SEIZE)
	_card.show_tile(view)
	_card.are_hints_shown = false
	var off_text: String = _card.get_hint_text()
	var off_mark: bool = _card.is_mark_shown()
	_card.are_hints_shown = true
	var on_text: String = _card.get_hint_text()
	_check.call("terrain card: with tile hints off no hint line, the mark still by the name", (
			off_text.is_empty()
			and off_mark
			and on_text == ObjectiveTileMark.HINTS[ObjectiveTileMark.Kind.SEIZE]
	), "off '%s' (mark %s), on '%s'" % [off_text, off_mark, on_text])


# Use objects: blue with their hint; a lever's letter; a door's lever; spent containers grey; and
# a lever is no container, so it never greys.
func _test_use() -> void:
	var wrong: PackedStringArray = []
	var chest: String = _use_problem(
			MapLayout.ObjectKind.CHEST, "", false,
			_card.use_hints[MapLayout.ObjectKind.CHEST], &"TerrainHintUse",
	)
	var opened: String = _use_problem(
			MapLayout.ObjectKind.CHEST, "", true, _card.opened_hint, &"TerrainHintClosed",
	)
	var searched: String = _use_problem(
			MapLayout.ObjectKind.HOUSE, "", true, _card.searched_hint, &"TerrainHintClosed",
	)
	var lever: String = _use_problem(
			MapLayout.ObjectKind.LEVER, "A", false,
			_card.use_hints[MapLayout.ObjectKind.LEVER] % ["A"], &"TerrainHintUse",
	)
	var door: String = _use_problem(
			MapLayout.ObjectKind.DOOR, "A", false, _card.lever_door_hint % ["A"], &"TerrainHintUse",
	)
	for problem: String in [chest, opened, searched, lever, door]:
		if not problem.is_empty():
			wrong.append(problem)
	_check.call("terrain card: Use objects blue with their hint; spent containers grey", (
			wrong.is_empty()
	), "; ".join(wrong))
	_check.call("terrain card: a lever is no container, so it never greys; a chest is", (
			not MapLayout.CONTAINERS.has(MapLayout.ObjectKind.LEVER)
			and MapLayout.CONTAINERS.has(MapLayout.ObjectKind.CHEST)
			and MapObjects.USED_ON_TILE.has(MapLayout.ObjectKind.LEVER)
			and MapObjects.USED_ON_TILE.has(MapLayout.ObjectKind.CHEST)
	), "")


# Why the card doesn't show kind (tag, spent) with hint in box; empty when it does.
func _use_problem(
		kind: MapLayout.ObjectKind, tag: String, is_spent: bool, hint: String, box: StringName
) -> String:
	var view: HudViewModel.TileView = _tile_view()
	view.use_kind = kind
	view.use_tag = tag
	view.is_use_spent = is_spent
	_card.show_tile(view)
	if (
			not _card.is_mark_shown()
			or _card.get_hint_text() != hint
			or _card.get_hint_type() != box
	):
		return "%d%s: '%s' %s" % [
			kind, " spent" if is_spent else "", _card.get_hint_text(), _card.get_hint_type(),
		]
	return ""


func _tile_view() -> HudViewModel.TileView:
	var view: HudViewModel.TileView = HudViewModel.TileView.new()
	view.is_on_map = true
	view.tile = Vector2i(2, 2)
	view.terrain_name = "Plain"
	return view


func _mark(kind: ObjectiveTileMark.Kind) -> ObjectiveTileMark:
	var mark: ObjectiveTileMark = ObjectiveTileMark.new()
	mark.kind = kind
	mark.tile = Vector2i(2, 2)
	mark.wave_turn = WAVE_TURN if kind == ObjectiveTileMark.Kind.POINT_OPEN else -1
	return mark
