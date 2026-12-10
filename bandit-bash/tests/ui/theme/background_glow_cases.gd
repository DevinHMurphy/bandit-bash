# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     background_glow_cases.gd
# Author:
# Created:  December 3, 2026
# Modified: December 9, 2026
# ==============================================================================

extends RefCounted
## [BackgroundGlow] against the style guide's Background glow, for the ui/theme suite: the scene a
## full-rect TextureRect that lets the mouse through; its five exports, each documented; the
## texture one radial GradientTexture2D with two stops, the colour at the alpha fading to clear,
## from the centre out to the fade radius; each preset's colour, alpha, centre and fade
## (tokens.json glow and the boards' recipes), the event preset keeping the screen's colour; a
## preset or value changed after the glow is ready redrawing it. Needs the root viewport (context).

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/theme"

const SCENE: String = "res://ui/common/background_glow.tscn"
const SCRIPT: String = "res://ui/common/background_glow.gd"

## The exports, in the order the Inspector shows them.
const EXPORTS: PackedStringArray = ["preset", "colour", "alpha", "centre", "fade_radius"]

## Each preset's colour token ("" keeps the colour), alpha, centre and fade radius.
const PRESETS: Dictionary[BackgroundGlow.Preset, Array] = {
	BackgroundGlow.Preset.EVENT: [&"", 0.10, Vector2(0.30, 0.45), 0.55],
	BackgroundGlow.Preset.MAP: [&"accent", 0.06, Vector2(0.50, 0.70), 0.60],
	BackgroundGlow.Preset.TREASURE: [&"accent", 0.16, Vector2(0.50, 0.50), 0.50],
	BackgroundGlow.Preset.CAMP: [&"fire", 0.16, Vector2(0.50, 0.50), 0.50],
	BackgroundGlow.Preset.MAIN_EXTRA: [&"darkness", 0.10, Vector2(0.70, 0.40), 0.60],
	BackgroundGlow.Preset.COMMANDER: [&"accent", 0.13, Vector2(0.50, 0.50), 0.50],
}

var _check: Callable
var _root: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the glows are added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	var scene: PackedScene = load(SCENE) as PackedScene
	if scene == null:
		_check.call("glow: the scene loads", false, SCENE)
		return
	_test_scene(scene)
	_test_exports()
	_test_presets(scene)
	_test_changes(scene)


func _test_scene(scene: PackedScene) -> void:
	var glow: BackgroundGlow = scene.instantiate() as BackgroundGlow
	_root.add_child(glow)
	_check.call("glow: a full-rect TextureRect that lets the mouse through, stretched", (
			glow != null
			and glow.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and is_equal_approx(glow.anchor_right, 1.0)
			and is_equal_approx(glow.anchor_bottom, 1.0)
			and is_zero_approx(glow.anchor_left) and is_zero_approx(glow.anchor_top)
			and glow.expand_mode == TextureRect.EXPAND_IGNORE_SIZE
			and glow.stretch_mode == TextureRect.STRETCH_SCALE
	))
	_check.call("glow: no preset at first, white at 0.10 from the centre to the edge", (
			glow.preset == BackgroundGlow.Preset.NONE
			and glow.colour == Color.WHITE
			and is_equal_approx(glow.alpha, 0.10)
			and glow.centre.is_equal_approx(Vector2(0.5, 0.5))
			and is_equal_approx(glow.fade_radius, 0.5)
	))
	_check.call("glow: one radial gradient texture, its two stops the colour at alpha to clear", (
			_drawn_problems(glow).is_empty()
	), "; ".join(_drawn_problems(glow)))
	glow.free()


# The five exports, each with a ## doc directly above it (or above its range annotation).
func _test_exports() -> void:
	var script: GDScript = load(SCRIPT) as GDScript
	var found: PackedStringArray = []
	for property: Dictionary in script.get_script_property_list():
		var usage: int = property["usage"]
		var name: String = property["name"]
		if usage & PROPERTY_USAGE_EDITOR:
			found.append(name)
	_check.call("glow: the exports are preset, colour, alpha, centre and fade radius", (
			found == EXPORTS
	), ", ".join(found))
	var lines: PackedStringArray = script.source_code.split("\n")
	var undocumented: PackedStringArray = []
	for i: int in lines.size():
		if lines[i].begins_with("@export") and (i == 0 or not lines[i - 1].begins_with("##")):
			undocumented.append(lines[i])
	_check.call("glow: every export has its doc directly above it", (
			undocumented.is_empty()
	), "; ".join(undocumented))


# Each preset sets the four values, set before the glow is ready, and draws them.
func _test_presets(scene: PackedScene) -> void:
	for preset: BackgroundGlow.Preset in PRESETS:
		var expected: Array = PRESETS[preset]
		var token: StringName = expected[0]
		var alpha: float = expected[1]
		var centre: Vector2 = expected[2]
		var fade: float = expected[3]
		var screen_colour: Color = UiTokens.color(UiTokens.DANGER)
		var glow: BackgroundGlow = scene.instantiate() as BackgroundGlow
		glow.colour = screen_colour
		glow.preset = preset
		_root.add_child(glow)
		var colour: Color = screen_colour if token == &"" else UiTokens.color(token)
		var wrong: PackedStringArray = []
		if not glow.colour.is_equal_approx(colour):
			wrong.append("colour %s" % [glow.colour])
		if not is_equal_approx(glow.alpha, alpha):
			wrong.append("alpha %.2f" % [glow.alpha])
		if not glow.centre.is_equal_approx(centre):
			wrong.append("centre %s" % [glow.centre])
		if not is_equal_approx(glow.fade_radius, fade):
			wrong.append("fade %.2f" % [glow.fade_radius])
		wrong.append_array(_drawn_problems(glow))
		_check.call("glow preset %s: %s at %.2f, centre %s, fading at %.2f" % [
			BackgroundGlow.Preset.find_key(preset),
			"the screen's colour" if token == &"" else String(token),
			alpha, centre, fade,
		], wrong.is_empty(), "; ".join(wrong))
		glow.free()


# A preset or value set on a ready glow redraws it; NONE leaves the values as they are.
func _test_changes(scene: PackedScene) -> void:
	var glow: BackgroundGlow = scene.instantiate() as BackgroundGlow
	_root.add_child(glow)
	glow.preset = BackgroundGlow.Preset.CAMP
	var camp_ok: bool = (
			glow.colour.is_equal_approx(UiTokens.color(UiTokens.FIRE))
			and _drawn_problems(glow).is_empty()
	)
	glow.preset = BackgroundGlow.Preset.NONE
	var kept: bool = glow.colour.is_equal_approx(UiTokens.color(UiTokens.FIRE))
	glow.alpha = 0.25
	glow.centre = Vector2(0.2, 0.8)
	glow.fade_radius = 0.3
	_check.call("glow: a preset or value set on a ready glow redraws it; NONE keeps the values", (
			camp_ok and kept and _drawn_problems(glow).is_empty()
	), "; ".join(_drawn_problems(glow)))
	glow.free()


# How the drawn texture differs from the glow's values, or nothing.
func _drawn_problems(glow: BackgroundGlow) -> PackedStringArray:
	var wrong: PackedStringArray = []
	var texture: GradientTexture2D = glow.texture as GradientTexture2D
	if texture == null:
		wrong.append("no gradient texture")
		return wrong
	var gradient: Gradient = texture.gradient
	if texture.fill != GradientTexture2D.FILL_RADIAL:
		wrong.append("fill %d" % [texture.fill])
	if gradient == null or gradient.get_point_count() != 2 or gradient != glow.gradient():
		wrong.append("not two stops")
		return wrong
	var hue: Color = Color(glow.colour, 1.0)
	if (
			not is_zero_approx(gradient.get_offset(0))
			or not is_equal_approx(gradient.get_offset(1), 1.0)
	):
		wrong.append("offsets %.2f %.2f" % [gradient.get_offset(0), gradient.get_offset(1)])
	if not gradient.get_color(0).is_equal_approx(Color(hue, glow.alpha)):
		wrong.append("centre stop %s" % [gradient.get_color(0)])
	if not gradient.get_color(1).is_equal_approx(Color(hue, 0.0)):
		wrong.append("edge stop %s" % [gradient.get_color(1)])
	if not texture.fill_from.is_equal_approx(glow.centre):
		wrong.append("from %s" % [texture.fill_from])
	if not texture.fill_to.is_equal_approx(glow.centre + Vector2(glow.fade_radius, 0.0)):
		wrong.append("to %s" % [texture.fill_to])
	return wrong
