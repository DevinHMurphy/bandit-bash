# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     background_glow.gd
# Author:
# Created:  December 3, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name BackgroundGlow
extends TextureRect
## A screen's background glow: one radial gradient, [member colour] at [member alpha] at
## [member centre] fading to clear at [member fade_radius], with no blur and no shader. Make it the
## screen's first child, so it draws under everything; it fills its parent and lets the mouse
## through.[br]
## [member preset] sets the four from the style guide's recipes; [constant Preset.NONE] keeps the
## values set here. Positions and radii are fractions of the glow's own rect, so on a wide screen
## the glow is an ellipse with the screen's shape.
##
## @tutorial(UI style guide, Background glow): docs/design/ui-style.md

## The style guide's glows. [constant EVENT] keeps [member colour], which the event screen sets
## per event; the others set it from a token. [constant COMMANDER] is the commander select's,
## behind the hero column ([CommanderDetail]).
enum Preset { NONE, EVENT, MAP, TREASURE, CAMP, MAIN_EXTRA, COMMANDER }

## The gradient texture's side, in pixels. It is stretched over the rect, so it sets only how
## smooth the fade is.
const TEXTURE_SIZE: int = 256

# Each preset's colour token (none for EVENT), alpha, centre and fade radius: tokens.json glow,
# and the radial-gradient recipes of the Event, CampaignMap, Treasure, Camp, Main and NewRun
# boards. Treasure, Camp and Commander fade at their rect's closest side, so from the centre to
# the edge.
const _PRESET_COLOURS: Dictionary[Preset, StringName] = {
	Preset.MAP: UiTokens.ACCENT,
	Preset.TREASURE: UiTokens.ACCENT,
	Preset.CAMP: UiTokens.FIRE,
	Preset.MAIN_EXTRA: UiTokens.DARKNESS,
	Preset.COMMANDER: UiTokens.ACCENT,
}
const _PRESET_ALPHAS: Dictionary[Preset, float] = {
	Preset.EVENT: 0.10,
	Preset.MAP: 0.06,
	Preset.TREASURE: 0.16,
	Preset.CAMP: 0.16,
	Preset.MAIN_EXTRA: 0.10,
	Preset.COMMANDER: 0.13,
}
const _PRESET_CENTRES: Dictionary[Preset, Vector2] = {
	Preset.EVENT: Vector2(0.30, 0.45),
	Preset.MAP: Vector2(0.50, 0.70),
	Preset.TREASURE: Vector2(0.50, 0.50),
	Preset.CAMP: Vector2(0.50, 0.50),
	Preset.MAIN_EXTRA: Vector2(0.70, 0.40),
	Preset.COMMANDER: Vector2(0.50, 0.50),
}
const _PRESET_FADES: Dictionary[Preset, float] = {
	Preset.EVENT: 0.55,
	Preset.MAP: 0.60,
	Preset.TREASURE: 0.50,
	Preset.CAMP: 0.50,
	Preset.MAIN_EXTRA: 0.60,
	Preset.COMMANDER: 0.50,
}

## Which recipe sets [member colour], [member alpha], [member centre] and [member fade_radius]
## when the glow is ready or the preset changes.[br]
## [b]NONE:[/b] the four keep the values set on this node.
@export var preset: Preset = Preset.NONE:
	set(value):
		preset = value
		if not is_node_ready():
			return
		_apply_preset()
		_rebuild()

## The glow's hue at its centre; its strength is [member alpha], not this colour's own alpha.
## A screen sets a token's colour ([method UiTokens.color]).
@export var colour: Color = Color.WHITE: # ASSUMPTION: white until a screen or preset sets one
	set(value):
		colour = value
		if not is_node_ready():
			return
		_rebuild()

## How strong the glow is at its centre, fading to clear at [member fade_radius].[br]
## [b]0.0:[/b] no glow. [b]1.0:[/b] [member colour] fully opaque at the centre.
@export_range(0.0, 1.0, 0.01) var alpha: float = 0.10: # ASSUMPTION: the event strength until set
	set(value):
		alpha = value
		if not is_node_ready():
			return
		_rebuild()

## Where the glow is brightest, as a fraction of the rect: (0, 0) its top left, (1, 1) its bottom
## right, (0.5, 0.5) its centre.
@export var centre: Vector2 = Vector2(0.5, 0.5):
	set(value):
		centre = value
		if not is_node_ready():
			return
		_rebuild()

## How far from [member centre] the glow fades to clear, as a fraction of the rect's width
## across and of its height down.[br]
## [b]0.0:[/b] no glow. [b]0.5:[/b] from the centre to the rect's edge.
@export_range(0.0, 1.5, 0.01) var fade_radius: float = 0.5:
	set(value):
		fade_radius = value
		if not is_node_ready():
			return
		_rebuild()

var _gradient: Gradient = Gradient.new()
var _gradient_texture: GradientTexture2D = GradientTexture2D.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	_gradient_texture.gradient = _gradient
	_gradient_texture.fill = GradientTexture2D.FILL_RADIAL
	_gradient_texture.width = TEXTURE_SIZE
	_gradient_texture.height = TEXTURE_SIZE
	texture = _gradient_texture
	_apply_preset()
	_rebuild()


## The gradient drawn: two stops, [member colour] at [member alpha], then the same hue clear.
func gradient() -> Gradient:
	return _gradient


# Sets the four values from the preset; NONE leaves them, EVENT leaves the colour.
func _apply_preset() -> void:
	if preset == Preset.NONE:
		return
	if _PRESET_COLOURS.has(preset):
		colour = UiTokens.color(_PRESET_COLOURS[preset])
	alpha = _PRESET_ALPHAS[preset]
	centre = _PRESET_CENTRES[preset]
	fade_radius = _PRESET_FADES[preset]


# Draws the values into the gradient texture.
func _rebuild() -> void:
	var hue: Color = Color(colour, 1.0)
	_gradient.offsets = PackedFloat32Array([0.0, 1.0])
	_gradient.colors = PackedColorArray([Color(hue, alpha), Color(hue, 0.0)])
	_gradient_texture.fill_from = centre
	_gradient_texture.fill_to = centre + Vector2(fade_radius, 0.0)
