# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     icon_licence_cases.gd
# Author:
# Created:  December 3, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The redesign's icons and the shipped licences, for the content suite: every SVG under
## [code]assets/icons/[/code] is imported with the one shared setting (scale 2, mipmaps) and loads
## as a 48-pixel texture (the Block shield 48 by 54), folder by folder as the hand-off laid them
## out, save the folders in [constant OWN_IMPORT_FOLDERS]; every font folder and the icon folder
## has a licence file beside it, the icon font its Apache 2.0 text too;
## [code]CREDITS.md[/code] names each of them and its licence file; the game's own
## [code]LICENSE[/code] is the MIT text naming Derc Development, credited as the game's; and every
## export preset's include filter ships each licence and [code]CREDITS.md[/code].

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "content"

const ICONS_DIR: String = "res://assets/icons/"
const FONTS_DIR: String = "res://assets/fonts/"
const CREDITS: String = "res://CREDITS.md"
const EXPORT_PRESETS: String = "res://export_presets.cfg"

# The game's own licence, inside the game; the repository root holds the same text.
const GAME_LICENCE: String = "LICENSE"

# Lines the game's licence holds: the MIT License's title, notice and disclaimer, and its holder.
const MIT_LINES: PackedStringArray = [
	"MIT License",
	"Copyright (c) 2026 Derc Development",
	"Permission is hereby granted, free of charge, to any person obtaining a copy",
	"The above copyright notice and this permission notice shall be included in all",
	"THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR",
]

# How many SVGs each icons folder holds, as in docs/design/ui-redesign/icons/; battle/ adds the
# Block shield drawn from the MapUnits7 board to the hand-off's five.
const ICON_COUNTS: Dictionary[String, int] = {
	"battle": 6,
	"intents/intent": 6,
	"intents/object": 11,
	"intents/rule": 12,
	"intents/signature": 5,
	"intents/song": 3,
	"objectives": 7,
	"profiles": 6,
}

# Folders whose icons import at their own setting, checked by their own cases: the profile icons
# draw up to 26 units across and import at scale 4 to stay sharp at a 4K window
# (tests/ui/battle/unit/profile_icon_cases.gd).
# ASSUMPTION: (no P24 row; 460 to 469 are full) the profile icons keep scale 4, not the shared 2.
const OWN_IMPORT_FOLDERS: PackedStringArray = ["profiles"]

# The import settings every other icon shares, as lines of its .import file.
const IMPORT_LINES: PackedStringArray = ["svg/scale=2.0", "mipmaps/generate=true"]

# The size every icon imports at: the 24-unit art at scale 2.
const ICON_PIXELS: int = 48

# Icons whose art isn't square, with the size each imports at: the shield is 24 by 27 units.
const ICON_SIZES: Dictionary[String, Vector2i] = {
	"res://assets/icons/battle/block_shield.svg": Vector2i(48, 54),
}

# The licence files a font folder may carry, in the order they are looked for.
const FONT_LICENCES: PackedStringArray = ["OFL.txt", "LICENSE"]

# Licence files that ship besides a font folder's own, each with its folder.
const OTHER_LICENCES: PackedStringArray = [
	"assets/fonts/material_design_icons/APACHE-2.0.txt",
	"assets/icons/LICENSE.txt",
	"addons/godotsteam/license.md",
	"addons/input_helper/LICENSE",
]

var _check: Callable


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


## Runs every case.
func run() -> void:
	_test_icon_layout()
	_test_icons_load()
	var licences: PackedStringArray = _test_font_licences()
	licences.append_array(OTHER_LICENCES)
	_test_other_licences()
	_test_credits(licences)
	_test_game_licence()
	licences.append(GAME_LICENCE)
	_test_shipped(licences)


# Each icons folder holds the hand-off's count of SVGs, and there are no other folders.
func _test_icon_layout() -> void:
	var wrong: PackedStringArray = []
	for folder: String in ICON_COUNTS:
		var count: int = _svgs_in(ICONS_DIR + folder).size()
		if count != ICON_COUNTS[folder]:
			wrong.append("%s has %d" % [folder, count])
	var folders: PackedStringArray = []
	for top: String in DirAccess.get_directories_at(ICONS_DIR):
		var inner: PackedStringArray = DirAccess.get_directories_at(ICONS_DIR + top)
		if inner.is_empty():
			folders.append(top)
		for folder: String in inner:
			folders.append(top + "/" + folder)
	folders.sort()
	var listed: PackedStringArray = PackedStringArray(ICON_COUNTS.keys())
	listed.sort()
	_check.call("icons: each folder holds the hand-off's icons, and there are no others", (
			wrong.is_empty() and folders == listed
	), "%s; folders %s" % ["; ".join(wrong), folders])


# Every icon has an import file with the shared settings, and loads as a 48-pixel texture.
func _test_icons_load() -> void:
	var bad: PackedStringArray = []
	var total: int = 0
	var expected: int = 0
	for folder: String in ICON_COUNTS:
		if folder in OWN_IMPORT_FOLDERS:
			continue
		expected += ICON_COUNTS[folder]
		for path: String in _svgs_in(ICONS_DIR + folder):
			total += 1
			var import_text: String = FileAccess.get_file_as_string(path + ".import")
			for line: String in IMPORT_LINES:
				if not import_text.contains(line):
					bad.append("%s: no %s" % [path, line])
			var texture: Texture2D = load(path) as Texture2D
			var pixels: Vector2i = ICON_SIZES.get(path, Vector2i.ONE * ICON_PIXELS)
			if texture == null:
				bad.append("%s: doesn't load" % [path])
			elif Vector2i(texture.get_size()) != pixels:
				bad.append("%s: %dx%d" % [path, texture.get_width(), texture.get_height()])
	_check.call("icons: every icon is imported alike and loads at 48 pixels", (
			total == expected and bad.is_empty()
	), "%d icons of %d; %s" % [total, expected, "; ".join(bad)])


# Every font folder has its licence file beside the font; returns their paths, inside the game.
func _test_font_licences() -> PackedStringArray:
	var found: PackedStringArray = []
	var missing: PackedStringArray = []
	var folders: PackedStringArray = DirAccess.get_directories_at(FONTS_DIR)
	for folder: String in folders:
		var licence: String = ""
		for file_name: String in FONT_LICENCES:
			if FileAccess.file_exists(FONTS_DIR + folder + "/" + file_name):
				licence = file_name
				break
		if licence.is_empty():
			missing.append(folder)
		else:
			found.append("assets/fonts/%s/%s" % [folder, licence])
	_check.call("licences: every font folder has its licence beside it", (
			folders.size() >= 3 and missing.is_empty()
	), "missing in %s" % [", ".join(missing)])
	return found


# The icon font's Apache 2.0 text, the icons' licence and the addons' licences are all there.
func _test_other_licences() -> void:
	var missing: PackedStringArray = []
	for path: String in OTHER_LICENCES:
		if not FileAccess.file_exists("res://" + path):
			missing.append(path)
	var apache: String = FileAccess.get_file_as_string(
			"res://assets/fonts/material_design_icons/APACHE-2.0.txt"
	)
	_check.call("licences: the icon font's Apache 2.0 text, the icons' and addons' are there", (
			missing.is_empty() and apache.contains("Apache License")
			and apache.contains("Version 2.0, January 2004")
	), ", ".join(missing))


# CREDITS.md names every font folder, the icon font, the icons and the addons, each with its
# licence file.
func _test_credits(licences: PackedStringArray) -> void:
	var text: String = FileAccess.get_file_as_string(CREDITS)
	var missing: PackedStringArray = []
	for path: String in licences:
		var folder: String = "`%s/`" % [path.get_base_dir()]
		if not text.contains("`%s`" % [path]) or not text.contains(folder):
			missing.append(path)
	for heading: String in ["## Fonts", "## Icon font", "## Icons", "## Art", "## Audio"]:
		if not text.contains(heading):
			missing.append(heading)
	_check.call("credits: CREDITS.md names each font, icon set and addon with its licence", (
			not text.is_empty() and missing.is_empty()
	), ", ".join(missing))


# The game's LICENSE is the MIT text naming Derc Development, and CREDITS.md names it as the
# game's licence.
func _test_game_licence() -> void:
	var text: String = FileAccess.get_file_as_string("res://" + GAME_LICENCE)
	var missing: PackedStringArray = []
	for line: String in MIT_LINES:
		if not text.contains(line):
			missing.append(line)
	_check.call("licences: the game's LICENSE is the MIT text naming Derc Development", (
			not text.is_empty() and missing.is_empty()
	), "missing: %s" % ["; ".join(missing)])
	var credits: String = FileAccess.get_file_as_string(CREDITS)
	var game: String = credits.get_slice("## The game", 1).get_slice("
## ", 0)
	_check.call("credits: CREDITS.md names the game's own licence, MIT, in LICENSE", (
			game.contains("MIT License") and game.contains("`%s`" % [GAME_LICENCE])
	), game.strip_edges())


# Every export preset's include filter takes CREDITS.md and every licence file.
func _test_shipped(licences: PackedStringArray) -> void:
	var presets: ConfigFile = ConfigFile.new()
	var error: Error = presets.load(EXPORT_PRESETS)
	var missing: PackedStringArray = []
	var count: int = 0
	var wanted: PackedStringArray = ["CREDITS.md"]
	wanted.append_array(licences)
	if error == OK:
		for section: String in presets.get_sections():
			if not section.begins_with("preset.") or section.count(".") != 1:
				continue
			count += 1
			var filters: PackedStringArray = []
			var raw: String = presets.get_value(section, "include_filter", "")
			for filter: String in raw.split(",", false):
				filters.append(filter.strip_edges())
			for path: String in wanted:
				if not _is_taken(path, filters):
					missing.append("%s in %s" % [path, section])
	_check.call("licences: every export preset ships CREDITS.md and every licence file", (
			error == OK and count > 0 and missing.is_empty()
	), "error %d; %d presets; not shipped %s" % [error, count, ", ".join(missing)])


# Whether one of [param filters] matches [param path], as an include filter does.
func _is_taken(path: String, filters: PackedStringArray) -> bool:
	for filter: String in filters:
		if path.matchn(filter):
			return true
	return false


# The SVG files in [param folder], as res:// paths, sorted.
func _svgs_in(folder: String) -> PackedStringArray:
	var paths: PackedStringArray = []
	for file_name: String in DirAccess.get_files_at(folder):
		if file_name.get_extension() == "svg":
			paths.append(folder + "/" + file_name)
	paths.sort()
	return paths
