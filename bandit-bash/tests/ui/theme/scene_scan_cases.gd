# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     scene_scan_cases.gd
# Author:
# Created:  November 18, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The scenes, scripts and project settings against the shared theme, for the ui/theme suite: no
## [code].tscn[/code] under [code]ui/[/code] sets a colour, font, font size or style box override,
## or a theme of its own; text under 14 units (a type from the battle theme's 12 floor) only in a
## scene under [code]ui/battle/[/code]; no [code].gd[/code] under [code]ui/[/code] writes a token's
## colour as a literal; the project's base viewport, stretch, window, theme and pointer-focus
## settings; the red and blue tile overlays drawing their tokens. Reads files as text, so no scene
## is loaded but the overlays.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/theme"

const UI_FOLDER: String = "res://ui/"

# The only folder whose scenes may use a type under the out-of-battle floor.
const BATTLE_FOLDER: String = "res://ui/battle/"

# ASSUMPTION: the shared bars keep the battle floor: their only small text is the forecast's
# chips, shown in battle alone (P24 232).
const BATTLE_FLOOR_FOLDERS: PackedStringArray = ["res://ui/battle/", "res://ui/common/bars/"]

# The text floors, in base units: out of battle, and in battle.
const MIN_FONT_SIZE: int = 14
const MIN_BATTLE_FONT_SIZE: int = 12

const THEMES: PackedStringArray = [
	"res://ui/theme/game_theme.tres", "res://ui/theme/battle_theme.tres",
]

# The 12-unit battle text type the floor rule is proven on.
const PROBE_TYPE: StringName = &"CombatSmall"

# A scene line naming a node's theme type.
const TYPE_LINE: String = "^theme_type_variation = &\"([A-Za-z0-9_]+)\""

# A scene line that sets a look outside the theme.
const OVERRIDE_PREFIXES: PackedStringArray = [
	"theme_override_colors/", "theme_override_fonts/", "theme_override_font_sizes/",
	"theme_override_styles/",
]

# The red and blue tile overlays and their tokens.
const OVERLAYS: Dictionary[String, StringName] = {
	"res://ui/battle/board/move_overlay.tscn": UiTokens.BLOCK,
	"res://ui/battle/board/attack_overlay.tscn": UiTokens.DANGER,
	"res://ui/battle/board/enemy_range_overlay.tscn": UiTokens.DANGER,
	"res://ui/battle/board/danger_overlay.tscn": UiTokens.DANGER,
}

var _check: Callable
var _root: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the overlays are added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_test_scenes()
	_test_floors()
	_test_scripts()
	_test_project()
	_test_overlays()


func _test_scenes() -> void:
	var scenes: PackedStringArray = files_under(UI_FOLDER, ".tscn")
	var found: PackedStringArray = []
	for path: String in scenes:
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for i: int in lines.size():
			var line: String = lines[i]
			var is_override: bool = false
			for prefix: String in OVERRIDE_PREFIXES:
				is_override = is_override or line.begins_with(prefix)
			var is_own_theme: bool = (
					line.begins_with("[sub_resource type=\"Theme\"")
					or line.begins_with("theme = SubResource(")
			)
			if is_override or is_own_theme:
				found.append("%s:%d %s" % [path, i + 1, line])
	_check.call("scenes: none of %d under ui/ sets a colour, font, size or style override" % [
		scenes.size(),
	], found.is_empty() and scenes.size() > 50, "; ".join(found))


# Types under 14 units (the battle theme's 12 floor) appear only in scenes under ui/battle/; the
# rule itself, on a probe line: a 12-unit type outside fails, the same line inside passes.
func _test_floors() -> void:
	var themes: Array[Theme] = []
	for path: String in THEMES:
		themes.append(load(path) as Theme)
	var small: Dictionary[StringName, int] = small_types(themes)
	var found: PackedStringArray = []
	var scenes: PackedStringArray = files_under(UI_FOLDER, ".tscn")
	for path: String in scenes:
		found.append_array(floor_breaks(path, FileAccess.get_file_as_string(path), small))
	_check.call("scenes: text under %d units only under ui/battle/, at %d or more there" % [
		MIN_FONT_SIZE, MIN_BATTLE_FONT_SIZE,
	], found.is_empty() and not small.is_empty(), "; ".join(found))
	var twelve: StringName = &""
	if small.get(PROBE_TYPE, 0) == MIN_BATTLE_FONT_SIZE:
		twelve = PROBE_TYPE
	var line: String = "theme_type_variation = &\"%s\"\n" % [twelve]
	var outside: PackedStringArray = floor_breaks("res://ui/campaign/probe.tscn", line, small)
	var inside: PackedStringArray = floor_breaks(BATTLE_FOLDER + "probe.tscn", line, small)
	_check.call("scenes: a 12-unit type (%s) outside ui/battle/ fails the scan, inside passes" % [
		twelve,
	], twelve != &"" and outside.size() == 1 and inside.is_empty(), "; ".join(outside))


# A Color(r, g, b[, a]) literal with a token's red, green and blue, in any script under ui/.
func _test_scripts() -> void:
	var literal: RegEx = RegEx.create_from_string(
			"Color\\(\\s*([0-9.]+)\\s*,\\s*([0-9.]+)\\s*,\\s*([0-9.]+)"
	)
	var hex: RegEx = RegEx.create_from_string("Color\\(\"#?([0-9a-fA-F]{6})")
	var tokens: Array[Color] = []
	for token: StringName in UiTokens.ALL:
		tokens.append(UiTokens.color(token))
	var scripts: PackedStringArray = files_under(UI_FOLDER, ".gd")
	var found: PackedStringArray = []
	for path: String in scripts:
		var text: String = FileAccess.get_file_as_string(path)
		var colours: Array[Color] = []
		for hit: RegExMatch in literal.search_all(text):
			colours.append(Color(
					hit.get_string(1).to_float(), hit.get_string(2).to_float(),
					hit.get_string(3).to_float()
			))
		for hit: RegExMatch in hex.search_all(text):
			colours.append(Color(hit.get_string(1)))
		for colour: Color in colours:
			for token: Color in tokens:
				if _same_rgb(colour, token):
					found.append("%s %s" % [path, colour])
	_check.call("scripts: none of %d under ui/ writes a token's colour as a literal" % [
		scripts.size(),
	], found.is_empty() and scripts.size() > 50, "; ".join(found))


func _test_project() -> void:
	var settings: Dictionary[String, Variant] = {
		"display/window/size/viewport_width": 1280,
		"display/window/size/viewport_height": 720,
		"display/window/size/mode": DisplayServer.WINDOW_MODE_MAXIMIZED,
		"display/window/stretch/mode": "canvas_items",
		"display/window/stretch/aspect": "expand",
		"gui/theme/custom": "res://ui/theme/game_theme.tres",
		"gui/common/show_focus_state_on_pointer_event": 0,
	}
	var wrong: PackedStringArray = []
	for key: String in settings:
		if ProjectSettings.get_setting(key) != settings[key]:
			wrong.append("%s is %s" % [key, ProjectSettings.get_setting(key)])
	_check.call("project: 1280×720 base, canvas_items, expand, maximized, theme, focus", (
			wrong.is_empty()
	), "; ".join(wrong))


func _test_overlays() -> void:
	var wrong: PackedStringArray = []
	for path: String in OVERLAYS:
		var scene: PackedScene = load(path)
		var overlay: TileOverlay = scene.instantiate()
		_root.add_child(overlay)
		var token: Color = UiTokens.color(OVERLAYS[path])
		var fill: Color = overlay.drawn_fill_color()
		var edge: Color = overlay.drawn_edge_color()
		if (
				overlay.color_token != OVERLAYS[path]
				or not _same_rgb(fill, token)
				or not is_equal_approx(fill.a, overlay.fill_color.a)
				or not _same_rgb(edge, token)
		):
			wrong.append("%s fill %s edge %s" % [path.get_file(), fill, edge])
		overlay.free()
	_check.call("overlays: move draws block, attack, enemy range and danger draw danger", (
			wrong.is_empty()
	), "; ".join(wrong))


func _same_rgb(a: Color, b: Color) -> bool:
	return Color(a, 1.0).is_equal_approx(Color(b, 1.0))


## Each type in [param themes] with a font size under [constant MIN_FONT_SIZE], and its smallest.
static func small_types(themes: Array[Theme]) -> Dictionary[StringName, int]:
	var small: Dictionary[StringName, int] = {}
	for theme: Theme in themes:
		for type: StringName in theme.get_type_list():
			for name: StringName in theme.get_font_size_list(type):
				var size: int = theme.get_font_size(name, type)
				if size < MIN_FONT_SIZE and size < small.get(type, MIN_FONT_SIZE):
					small[type] = size
	return small


## The lines of scene [param text] at [param path] naming a type of [param small] below the
## floor there: [constant MIN_BATTLE_FONT_SIZE] under [constant BATTLE_FLOOR_FOLDERS], else
## [constant MIN_FONT_SIZE].
static func floor_breaks(
		path: String, text: String, small: Dictionary[StringName, int]
) -> PackedStringArray:
	var floor_size: int = MIN_FONT_SIZE
	for folder: String in BATTLE_FLOOR_FOLDERS:
		if path.begins_with(folder):
			floor_size = MIN_BATTLE_FONT_SIZE
	var type_line: RegEx = RegEx.create_from_string(TYPE_LINE)
	var found: PackedStringArray = []
	var lines: PackedStringArray = text.split("\n")
	for i: int in lines.size():
		var hit: RegExMatch = type_line.search(lines[i])
		if hit == null:
			continue
		var type: StringName = StringName(hit.get_string(1))
		if small.has(type) and small[type] < floor_size:
			found.append("%s:%d %s %d" % [path, i + 1, type, small[type]])
	return found


## Every file under [param folder], at any depth, whose name ends with [param suffix], sorted.
static func files_under(folder: String, suffix: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(suffix):
			found.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		found.append_array(files_under(folder.path_join(sub), suffix))
	found.sort()
	return found
