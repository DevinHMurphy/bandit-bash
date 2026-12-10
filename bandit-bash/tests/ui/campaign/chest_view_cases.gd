# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     chest_view_cases.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## The Treasure chest's looks (RF-097) on the ChestView alone, for tests/ui/campaign/run_all.gd:
## an unsettled chest shut until revealed, nothing inside shown and the shut note in its place, the
## chest clickable (its press emitted); revealed, its heirloom and gold shown, the look open; a
## taken chest open whether revealed or not, a chest left closed shut with its line, neither
## clickable. Each look draws its own art once set (opening falling back to open's), else the
## emblem's glyph, so the art reskins without code. Needs no test user folder: nothing is saved.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const VIEW_SCENE: PackedScene = preload("res://ui/campaign/chest_view.tscn")

# A real heirloom, and the chest's gold.
const IRON_HEART: String = "iron_heart"
const GOLD: int = 25

var _check: Callable
var _root: Window = null
var _catalog: EffectCatalog.Index = null
var _presses: int = 0


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the view is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


func run() -> void:
	_catalog = EffectCatalog.index()
	_check.call("chest view: the catalog and Iron Heart load", (
			_catalog != null and _catalog.heirloom(IRON_HEART) != null
	))
	if _catalog == null or _catalog.heirloom(IRON_HEART) == null:
		return
	var view: ChestView = VIEW_SCENE.instantiate()
	_root.add_child(view)
	view.chest_pressed.connect(_on_view_chest_pressed)
	_test_shut(view)
	_test_revealed(view)
	_test_settled(view)
	_test_art(view)
	_root.remove_child(view)
	view.free()


func _test_shut(view: ChestView) -> void:
	view.show_chest(_chest(false, false), _catalog, null, null, false)
	var note: Control = view.find_child("ShutNote", true, false) as Control
	_presses = 0
	view.get_chest_button().pressed.emit()
	_check.call("shut: nothing inside shows, the shut note does, the chest can be pressed", (
			view.is_shut() and view.get_look() == ChestView.Look.SHUT
			and view.get_contents().is_empty() and view.get_gold_text().is_empty()
			and not view.get_heirloom_card().visible
			and note != null and note.visible
			and not view.get_chest_button().disabled and _presses == 1
			and view.get_size_text().ends_with("chest")
	), "%d shown, %d presses" % [view.get_contents().size(), _presses])


func _test_revealed(view: ChestView) -> void:
	view.show_chest(_chest(false, false), _catalog, null, null, true)
	var note: Control = view.find_child("ShutNote", true, false) as Control
	var contents: Array[Control] = view.get_contents()
	_check.call("revealed: the look open, the heirloom and gold shown, the note gone", (
			not view.is_shut() and view.get_look() == ChestView.Look.OPEN
			and contents.size() == 2
			and contents[0] == view.get_heirloom_card() and view.get_heirloom_card().visible
			and view.get_gold_text() == "+%d" % [GOLD]
			and not note.visible and not view.get_chest_button().disabled
	), "%d shown" % [contents.size()])


func _test_settled(view: ChestView) -> void:
	view.show_chest(_chest(true, true), _catalog, null, null, false)
	var taken_open: bool = (
			not view.is_shut() and view.get_heirloom_card().visible
			and view.get_chest_button().disabled
	)
	view.show_chest(_chest(true, false), _catalog, null, null, false)
	_check.call("settled: a taken chest shows open, one left closed shut, neither pressable", (
			taken_open
			and view.is_shut() and view.get_state_text() == "Left closed."
			and view.get_chest_button().disabled
	), view.get_state_text())


func _test_art(view: ChestView) -> void:
	view.show_chest(_chest(false, false), _catalog, null, null, false)
	var glyph: bool = view.get_emblem().texture == null
	var shut: PlaceholderTexture2D = PlaceholderTexture2D.new()
	var opening: PlaceholderTexture2D = PlaceholderTexture2D.new()
	var open: PlaceholderTexture2D = PlaceholderTexture2D.new()
	view.shut_art = shut
	view.open_art = open
	var on_shut: bool = view.get_emblem().texture == shut
	view.show_look(ChestView.Look.OPENING)
	var opening_falls_back: bool = view.get_emblem().texture == open
	view.opening_art = opening
	var on_opening: bool = view.get_emblem().texture == opening
	view.show_look(ChestView.Look.OPEN)
	_check.call("art: each look draws its own art once set, opening falling back to open's", (
			glyph and on_shut and opening_falls_back and on_opening
			and view.get_emblem().texture == open
	), "glyph %s, shut %s, fallback %s, opening %s" % [
		glyph, on_shut, opening_falls_back, on_opening,
	])
	view.shut_art = null
	view.opening_art = null
	view.open_art = null


# A chest of the Iron Heart and GOLD gold; resolved as is_taken when is_resolved.
func _chest(is_resolved: bool, is_taken: bool) -> TreasureChest:
	var chest: TreasureChest = TreasureChest.new()
	chest.tier = ContentIds.HEIRLOOM_COMMON
	chest.heirloom_id = IRON_HEART
	chest.gold = GOLD
	chest.is_resolved = is_resolved
	chest.is_taken = is_taken
	return chest


func _on_view_chest_pressed() -> void:
	_presses += 1
