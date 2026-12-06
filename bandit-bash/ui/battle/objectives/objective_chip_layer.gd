# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     objective_chip_layer.gd
# Author:
# Created:  December 5, 2026
# Modified: December 6, 2026
# ==============================================================================

class_name ObjectiveChipLayer
extends CanvasLayer
## The screen-space layer of the reinforcement points' [ObjectiveChip]s, one per point with a chip
## and no unit on it (that unit's badge column carries the point). [BattleView] gives it the marks
## and each tile's foot on the board ([method show_marks]), and the camera's transform as it moves
## ([method follow]); each chip sits centred on its tile's foot, inside the tile. Sits under the
## [UnitInfoLayer], so a unit's info is drawn over a chip it reaches. Holds no rules.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The chip instanced per point ([code]objective_chip.tscn[/code]).[br]
## [b]Null:[/b] no chips are drawn.
@export var chip_scene: PackedScene = null

var _chips: Array[ObjectiveChip] = []
var _feet: Array[Vector2] = []
var _to_screen: Transform2D = Transform2D.IDENTITY


## Shows a chip for each of [param marks] that has one and stands on no tile [param occupied]
## lists, at its tile's foot in [param feet] (the same order as [param marks], in global board
## space), in place of those shown.
func show_marks(
		marks: Array[ObjectiveTileMark], feet: Array[Vector2], occupied: Array[Vector2i],
) -> void:
	clear()
	if chip_scene == null:
		return
	for index: int in mini(marks.size(), feet.size()):
		var mark: ObjectiveTileMark = marks[index]
		# ASSUMPTION: a unit on a point hides its chip, as its icon moves to the unit's badges.
		if mark.chip_text().is_empty() or occupied.has(mark.tile):
			continue
		var chip: ObjectiveChip = chip_scene.instantiate()
		add_child(chip)
		chip.show_mark(mark)
		_chips.append(chip)
		_feet.append(feet[index])
	follow(_to_screen)


## Shows no chip.
func clear() -> void:
	for chip: ObjectiveChip in _chips:
		if is_instance_valid(chip):
			chip.queue_free()
	_chips.clear()
	_feet.clear()


## Places each chip by [param to_screen], the transform from global board space to the screen
## ([method CameraRig.board_to_screen]).
func follow(to_screen: Transform2D) -> void:
	_to_screen = to_screen
	for index: int in _chips.size():
		var chip: ObjectiveChip = _chips[index]
		if not is_instance_valid(chip):
			continue
		var foot: Vector2 = to_screen * _feet[index]
		chip.position = (foot - Vector2(chip.size.x * 0.5, chip.size.y)).round()


## The chips shown, in the marks' order.
func get_chips() -> Array[ObjectiveChip]:
	var shown: Array[ObjectiveChip] = []
	for chip: ObjectiveChip in _chips:
		if is_instance_valid(chip) and not chip.is_queued_for_deletion():
			shown.append(chip)
	return shown
