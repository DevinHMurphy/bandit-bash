# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     reticle_frame_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The target reticle and the selected-unit frame for the ui/board suite ([TargetReticle],
## [SelectedFrame], on the [TileCursor] that carries both): the reticle's gold corner brackets
## just outside the tile with ticks pointing in, shown in place of the outline; the frame's 3 px
## gold edge, 14% fill and gold pointer above the tile, staying on its tile as the cursor moves;
## both with a thin dark edge, and both following the cursor's tile size.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const CURSOR_SCENE: PackedScene = preload("res://ui/battle/board/tile_cursor.tscn")

# A tile size other than the default, to check both follow the cursor's.
const BIG_TILE: Vector2 = Vector2(48.0, 48.0)

var _check: Callable
var _root: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the cursor is added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	var holder: Node2D = Node2D.new()
	_root.add_child(holder)
	var cursor: TileCursor = CURSOR_SCENE.instantiate()
	holder.add_child(cursor)
	_test_reticle(cursor)
	_test_frame(cursor)
	_test_tile_size(cursor)
	holder.free()


# Hidden until is_reticle; gold corner brackets outside the tile, each tick pointing in; a dark
# edge under the gold.
func _test_reticle(cursor: TileCursor) -> void:
	var reticle: TargetReticle = cursor.get_reticle()
	var hidden_first: bool = not reticle.visible
	cursor.is_reticle = true
	var shown: bool = reticle.visible
	var half: Vector2 = cursor.tile_size * 0.5
	var problems: PackedStringArray = []
	var strokes: Array[PackedVector2Array] = reticle.get_strokes()
	for i: int in 4:
		var corner: Vector2 = strokes[i][1]
		if absf(corner.x) <= half.x or absf(corner.y) <= half.y:
			problems.append("corner %s inside the tile" % [corner])
	for i: int in range(4, strokes.size()):
		if strokes[i][1].length() >= strokes[i][0].length():
			problems.append("tick %s points out" % [strokes[i]])
	var gold: Color = UiTokens.combat_color(UiTokens.COMBAT_GOLD)
	var dark: Color = UiTokens.combat_color(UiTokens.COMBAT_SCREEN)
	_check.call("reticle: gold corner brackets outside the tile, ticks in, a dark edge", (
			hidden_first and shown and problems.is_empty() and strokes.size() == 8
			and reticle.color == gold and reticle.edge_color == dark and reticle.edge_width > 0.0
	), "hidden first %s, shown %s, %s" % [hidden_first, shown, "; ".join(problems)])
	cursor.is_reticle = false
	_check.call("reticle: off again, the outline is back", not reticle.visible)


# Hidden until shown; 3 px gold, 14% fill, the pointer above the tile; it stays on its tile as
# the cursor moves, and hides on request.
func _test_frame(cursor: TileCursor) -> void:
	var frame: SelectedFrame = cursor.get_selected_frame()
	var hidden_first: bool = not cursor.is_selected_shown()
	var home: Vector2 = Vector2(64.0, 96.0)
	cursor.show_at(Vector2i(2, 3), home)
	cursor.show_selected(home)
	var at_home: Vector2 = frame.global_position
	cursor.show_at(Vector2i(5, 3), Vector2(160.0, 96.0))
	var after_move: Vector2 = frame.global_position
	var pointer: PackedVector2Array = frame.get_pointer()
	var above: bool = true
	for point: Vector2 in pointer:
		above = above and point.y < -cursor.tile_size.y * 0.5
	var gold: Color = UiTokens.combat_color(UiTokens.COMBAT_GOLD)
	_check.call("selected frame: 3 px gold, 14% fill, a pointer above, a dark edge", (
			hidden_first and cursor.is_selected_shown()
			and is_equal_approx(frame.frame_width, 3.0)
			and is_equal_approx(frame.fill_alpha, 0.14)
			and frame.color == gold and frame.edge_width > 0.0
			and frame.edge_color == UiTokens.combat_color(UiTokens.COMBAT_SCREEN)
			and above
	), "hidden first %s, pointer %s" % [hidden_first, pointer])
	_check.call("selected frame: it stays on its tile as the cursor moves", (
			at_home.is_equal_approx(after_move)
	), "%s then %s" % [at_home, after_move])
	cursor.hide_selected()
	_check.call("selected frame: hide_selected hides it", not cursor.is_selected_shown())


# The cursor's tile size reaches the reticle and the frame.
func _test_tile_size(cursor: TileCursor) -> void:
	cursor.tile_size = BIG_TILE
	_check.call("reticle and frame: both take the cursor's tile size", (
			cursor.get_reticle().tile_size == BIG_TILE
			and cursor.get_selected_frame().tile_size == BIG_TILE
	))
