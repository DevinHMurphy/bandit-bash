# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     reticle_frame_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## The tile cursor's sprite and the selected-unit frame for the ui/board suite ([TileCursor],
## [SelectedFrame]): Godot_FE's selector (two frames) while picking a tile and its crosshair (four)
## while picking a target, each looping at 5 frames a second as Godot_FE plays them, tinted in the
## cursor's colours and held on the first frame under reduced motion and instant; the frame's 3 px
## gold edge, 14% fill and gold pointer above the tile, staying on its tile as the cursor moves;
## both following the cursor's tile size.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const CURSOR_SCENE: PackedScene = preload("res://ui/battle/board/tile_cursor.tscn")

# Godot_FE's combat_map_selector.tscn: each animation's frame count and speed, and the art's
# frame size on its sheet.
const PICK_FRAMES: int = 2
const TARGET_FRAMES: int = 4
const FRAMES_PER_SECOND: float = 5.0
const ART_FRAME: Vector2 = Vector2(32.0, 32.0)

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
	_test_sprite(cursor)
	_test_frame(cursor)
	_test_tile_size(cursor)
	holder.free()


# The selector while picking a tile, the crosshair while is_reticle: Godot_FE's frames, looping at
# its speed, each a different cell of its sheet, tinted in the cursor's colours; played in full
# motion, held on frame 0 under reduced motion and instant.
func _test_sprite(cursor: TileCursor) -> void:
	var motion: Node = _root.get_node_or_null(^"Motion")
	var was_reduced: bool = motion != null and motion.get(&"reduced") == true
	var was_instant: bool = motion != null and motion.get(&"instant") == true
	if motion != null:
		motion.set(&"reduced", false)
		motion.set(&"instant", false)
	var sprite: AnimatedSprite2D = cursor.get_sprite()
	cursor.show_at(Vector2i(1, 1), Vector2(48.0, 48.0))
	var frames: SpriteFrames = sprite.sprite_frames
	var problems: PackedStringArray = []
	for animation: StringName in [TileCursor.PICK_ANIMATION, TileCursor.TARGET_ANIMATION]:
		var count: int = PICK_FRAMES if animation == TileCursor.PICK_ANIMATION else TARGET_FRAMES
		if (
				frames.get_frame_count(animation) != count
				or not is_equal_approx(frames.get_animation_speed(animation), FRAMES_PER_SECOND)
				or not frames.get_animation_loop(animation)
		):
			problems.append("%s: %d frames at %.1f, loop %s" % [
				animation, frames.get_frame_count(animation),
				frames.get_animation_speed(animation), frames.get_animation_loop(animation),
			])
			continue
		var cells: Array[Rect2] = []
		for i: int in count:
			var cell: AtlasTexture = frames.get_frame_texture(animation, i) as AtlasTexture
			if cell == null or cell.region.size != ART_FRAME or cells.has(cell.region):
				problems.append("%s frame %d: %s" % [animation, i, cell])
			else:
				cells.append(cell.region)
	var picks: String = "%s %s %s" % [sprite.animation, sprite.is_playing(), sprite.modulate]
	var picks_ok: bool = (
			sprite.animation == TileCursor.PICK_ANIMATION and sprite.is_playing()
			and sprite.modulate == cursor.color
	)
	cursor.is_reticle = true
	var targets: String = "%s %s %s" % [sprite.animation, sprite.is_playing(), sprite.modulate]
	var targets_ok: bool = (
			sprite.animation == TileCursor.TARGET_ANIMATION and sprite.is_playing()
			and sprite.modulate == cursor.target_color
			and sprite.scale.is_equal_approx(cursor.tile_size / ART_FRAME)
	)
	_check.call("cursor: Godot_FE's selector, and its crosshair while targeting, at 5 fps", (
			problems.is_empty() and picks_ok and targets_ok
	), "%s | pick %s | target %s" % ["; ".join(problems), picks, targets])
	var held: PackedStringArray = []
	if motion != null:
		for mode: StringName in [&"reduced", &"instant"]:
			motion.set(mode, true)
			cursor.show_at(Vector2i(2, 1), Vector2(80.0, 48.0))
			if sprite.is_playing() or sprite.frame != 0:
				held.append("%s: playing %s, frame %d" % [mode, sprite.is_playing(), sprite.frame])
			motion.set(mode, false)
		cursor.show_at(Vector2i(1, 1), Vector2(48.0, 48.0))
	_check.call("cursor: reduced motion and instant hold the first frame, full motion plays", (
			motion != null and held.is_empty() and sprite.is_playing()
	), "; ".join(held))
	cursor.is_reticle = false
	_check.call("cursor: off targeting, the selector is back", (
			sprite.animation == TileCursor.PICK_ANIMATION
	), str(sprite.animation))
	if motion != null:
		motion.set(&"reduced", was_reduced)
		motion.set(&"instant", was_instant)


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


# The cursor's tile size scales the sprite to fill the tile and reaches the frame.
func _test_tile_size(cursor: TileCursor) -> void:
	cursor.tile_size = BIG_TILE
	_check.call("cursor and frame: both take the cursor's tile size", (
			cursor.get_sprite().scale.is_equal_approx(BIG_TILE / ART_FRAME)
			and cursor.get_selected_frame().tile_size == BIG_TILE
	), str(cursor.get_sprite().scale))
