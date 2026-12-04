# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     fly_layer.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name FlyLayer
extends Control
## The layer over the screens and the run bar where an icon flies from where it was got to where
## it goes (motion.md: gold and HP to the run bar, a bought item to its unit or the convoy).
## [method fly] carries a Control, [method fly_texture] a texture; rects are in this layer's space
## ([method rect_of] gives a control's). A flier belongs to the layer until it lands, then is
## freed. Not a Container, so moving the position is safe. Ignores the mouse, takes no focus.
## Nothing flies yet: the screen steps call it.
##
## @tutorial(Motion): docs/design/ui-redesign/motion.md

# The fliers in the air, each with its tween.
var _flights: Dictionary[Control, Tween] = {}


## Flies [param item] from [param from] to [param to] over [param duration] with the Move ease,
## its size following the rects; returns the tween, finished when it lands. [param item] is
## reparented here (any parent before is left) and freed on landing. Under reduced motion it
## shows at [param to] and fades out over 100 ms instead.
func fly(
		item: Control,
		from: Rect2,
		to: Rect2,
		duration: Motion.Duration = Motion.Duration.STAGE,
) -> Tween:
	if item.get_parent() != null:
		item.get_parent().remove_child(item)
	add_child(item)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.focus_mode = Control.FOCUS_NONE
	var flight: Tween = Motion.tween(self)
	if Motion.reduced:
		# ASSUMPTION: under reduced motion a flier shows where it lands and fades out there.
		_place(item, to)
		Motion.apply_ease(flight.tween_property(
				item, ^"modulate:a", 0.0, Motion.seconds(Motion.REDUCED_DURATION)
		), Motion.Ease.EXIT)
	else:
		_place(item, from)
		var length: float = Motion.seconds(duration)
		flight.set_parallel(true)
		# ASSUMPTION: a flight uses the Move ease, as motion.md's other moves between two places.
		Motion.apply_ease(flight.tween_property(item, ^"position", to.position, length), (
				Motion.Ease.MOVE
		))
		Motion.apply_ease(flight.tween_property(item, ^"size", to.size, length), Motion.Ease.MOVE)
		flight.chain()
	flight.tween_callback(_land.bind(item))
	_flights[item] = flight
	return flight


## As [method fly], for a texture drawn to fill its rect.
func fly_texture(
		texture: Texture2D,
		from: Rect2,
		to: Rect2,
		duration: Motion.Duration = Motion.Duration.STAGE,
) -> Tween:
	var icon: TextureRect = TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return fly(icon, from, to, duration)


## [param control]'s rect in this layer's space, wherever it sits (a CanvasLayer included).
func rect_of(control: Control) -> Rect2:
	var on_screen: Rect2 = control.get_global_transform_with_canvas() * Rect2(
			Vector2.ZERO, control.size
	)
	return get_global_transform_with_canvas().affine_inverse() * on_screen


## Lands every flier now.
func skip_all() -> void:
	for flight: Tween in _flights.values():
		Motion.skip(flight)


## Whether anything is in the air.
func is_flying() -> bool:
	return not _flights.is_empty()


func _place(item: Control, rect: Rect2) -> void:
	item.position = rect.position
	item.size = rect.size


func _land(item: Control) -> void:
	_flights.erase(item)
	if is_instance_valid(item):
		item.queue_free()
