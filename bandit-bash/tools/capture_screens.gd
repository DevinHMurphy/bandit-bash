# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     capture_screens.gd
# Author:
# Created:  November 18, 2026
# Modified: December 5, 2026
# ==============================================================================

extends SceneTree
## Screenshots every screen at one window size, for checking the UI's layout by eye (UI style
## guide: base 1280×720, shown at 1920×1080 and the Steam Deck's 1280×800). Runs each group in
## [code]tools/captures/[/code] in its file number's order on one throwaway run; each shot is
## [code]<out>/<size>/<nn>_<name>.png[/code]. Each shot lists as issues visible text under its
## floor ([constant BATTLE_MIN_FONT_SIZE] under the battle theme, else [constant MIN_FONT_SIZE]),
## visible controls outside the window, and labels whose text runs past their box
## ([method text_overflow]); the count is printed at the end.[br]
## To add shots, add [code]tools/captures/<number>_<name>.gd[/code] extending
## [code]capture_group.gd[/code] by path; its number places it; its doc names what it needs.[br]
## Run it through [code]tools/run_captures.sh[/code]: the run writes save file 1, so the tool
## refuses any user folder but the throwaway one that script makes ([constant USER_DIR_PREFIX]).
## Never names an autoload (a [code]--script[/code] run compiles before they register).
## @tutorial(UI style guide): docs/design/ui-style.md

const CaptureGroup = preload("res://tools/captures/capture_group.gd")

# The groups' folder: every [code]<number>_<name>.gd[/code] in it is a group.
const GROUP_DIR: String = "res://tools/captures"

## The tool runs only when a folder on the user folder's path starts with this: the name
## tools/run_captures.sh gives its throwaway folder, so the two change together. A name, not a
## comparison with the default path, so any folder the script didn't make is refused too.
const USER_DIR_PREFIX: String = "bandit_bash_captures"

## The style guide's text floor out of battle, in base units: for text whose theme
## ([method _font_floor_of]) is any but the battle theme, or none (the project theme's).
const MIN_FONT_SIZE: int = 14

## The style guide's text floor in battle, in base units: for text whose theme
## ([method _font_floor_of]) is the battle theme, [constant UiTokens.BATTLE_THEME_PATH].
const BATTLE_MIN_FONT_SIZE: int = 12

## Pixels text may run past its box before [method text_overflow] reports it: the same half pixel
## of rounding the outside-the-window check allows.
const TEXT_FIT_SLACK: float = 0.5

## Clipped text the bug tracker already holds, counted apart from issues so a run fails only on new
## clipping: a node path pattern ([method String.match]: [code]*[/code] is any run of characters)
## and the one overflow it covers, "too wide" or "too tall". Remove an entry once its bug is fixed;
## the run notes every entry that matched nothing.
const KNOWN_CLIPS: Dictionary[String, String] = {}

# The self-test's text: far wider than its 80 px boxes at any font size the theme sets, and wraps
# to two lines inside SELF_TEST_ROOMY.
const SELF_TEST_TEXT: String = "A line of text far too long for the narrow box it sits in"
const SELF_TEST_ROOMY: Vector2 = Vector2(400.0, 200.0)

var _out_dir: String = ""
var _size: Vector2i = Vector2i(1280, 720)
var _shot: int = 0
var _issues: int = 0
# Labels each KNOWN_CLIPS pattern has covered this run, by pattern.
var _known_hits: Dictionary[String, int] = {}
# The current shot's covered clips, printed as KNOWN lines after its issues.
var _known_found: PackedStringArray = []


func _initialize() -> void:
	if not _is_throwaway_user_dir():
		push_error((
			"CaptureScreens: refusing to run in the user folder %s, which isn't a throwaway one:"
			+ " run bandit-bash/tools/run_captures.sh (or run_captures.cmd) instead"
		) % [OS.get_user_data_dir()])
		quit(1)
		return
	if not _read_args():
		quit(1)
		return
	_run.call_deferred()


# Whether user:// sits under a folder named for run_captures.sh's throwaway one. Reads the folder
# Godot actually resolved, so an override.cfg or a project setting can't slip past it.
func _is_throwaway_user_dir() -> bool:
	for part: String in OS.get_user_data_dir().split("/"):
		if part.begins_with(USER_DIR_PREFIX):
			return true
	return false


func _read_args() -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in args.size() - 1:
		if args[i] == "--out":
			_out_dir = args[i + 1]
		elif args[i] == "--size":
			var parts: PackedStringArray = args[i + 1].split("x")
			if parts.size() == 2:
				_size = Vector2i(parts[0].to_int(), parts[1].to_int())
	if _out_dir.is_empty() or DisplayServer.get_name() == "headless":
		push_error("CaptureScreens: run windowed with -- --out <dir> [--size WxH]")
		return false
	_out_dir = _out_dir.path_join("%dx%d" % [_size.x, _size.y])
	return DirAccess.make_dir_recursive_absolute(_out_dir) == OK


# Sizes the window, then runs the groups in order until one ends the run.
func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = _size
	root.position = Vector2i.ZERO
	for _frame: int in CaptureGroup.SETTLE_FRAMES:
		await process_frame
	if root.size != _size:
		print("NOTE  the window is %s, not %s (screen %s)" % [
			root.size, _size, DisplayServer.screen_get_size(),
		])
	await _self_test_text_fit()
	for group: CaptureGroup in _load_groups():
		group.attach(self, _capture)
		var goes_on: bool = await group.run()
		if not goes_on:
			break
	_print_known_clips()
	print("--- %d shots, %d issues ---" % [_shot, _issues])
	quit(0)


# Every group in GROUP_DIR, by file number, then name where numbers tie. A file that doesn't load
# as a group is skipped with a FAIL line.
func _load_groups() -> Array[CaptureGroup]:
	var files: Array[String] = []
	for file: String in DirAccess.get_files_at(GROUP_DIR):
		if file.get_extension() == "gd" and file.get_slice("_", 0).is_valid_int():
			files.append(file)
	files.sort_custom(_is_group_before)
	var groups: Array[CaptureGroup] = []
	for file: String in files:
		var script: GDScript = load(GROUP_DIR.path_join(file))
		var group: CaptureGroup = null
		if script != null and script.can_instantiate():
			group = script.new() as CaptureGroup
		if group == null:
			print("FAIL  %s didn't load as a capture group" % [file])
			continue
		groups.append(group)
	return groups


func _is_group_before(a: String, b: String) -> bool:
	var a_number: int = a.get_slice("_", 0).to_int()
	var b_number: int = b.get_slice("_", 0).to_int()
	if a_number != b_number:
		return a_number < b_number
	return a < b


# Saves the window as the next shot and lists its text and clipping issues.
func _capture(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	_shot += 1
	var path: String = _out_dir.path_join("%02d_%s.png" % [_shot, shot_name])
	var image: Image = root.get_texture().get_image()
	var err: Error = image.save_png(path)
	print("SHOT  %s%s" % [path, "" if err == OK else " (%s)" % [error_string(err)]])
	for issue: String in _issues_in(root):
		_issues += 1
		print("  ISSUE  %s: %s" % [shot_name, issue])
	for known: String in _known_found:
		print("  KNOWN  %s: %s" % [shot_name, known])
	_known_found.clear()


# Visible text under the floor or past its box, and visible controls reaching outside the window.
func _issues_in(top: Node) -> PackedStringArray:
	var found: PackedStringArray = []
	var bounds: Rect2 = root.get_visible_rect().grow(0.5)
	for node: Node in top.find_children("*", "Control", true, false):
		var control: Control = node
		if not control.is_visible_in_tree():
			continue
		var size: int = _font_size_of(control)
		if size > 0 and size < _font_floor_of(control) and _has_text(control):
			found.append("%s text at %d" % [control.get_path(), size])
		var overflow: String = _unknown_overflow(control, text_overflow(control))
		if not overflow.is_empty():
			found.append("%s text clipped: %s" % [control.get_path(), overflow])
		# A scroll container's content may run past it; the container itself is checked.
		if _is_scrolled(control):
			continue
		# On screen, through any camera or canvas layer above it.
		var to_screen: Transform2D = control.get_global_transform_with_canvas()
		var rect: Rect2 = to_screen * Rect2(Vector2.ZERO, control.size)
		if rect.has_area() and not bounds.encloses(rect):
			found.append("%s outside the window %s" % [control.get_path(), rect])
	return found


func _font_size_of(control: Control) -> int:
	if control is RichTextLabel:
		return control.get_theme_font_size(&"normal_font_size")
	if control is Label or control is Button or control is LineEdit:
		return control.get_theme_font_size(&"font_size")
	return 0


# The text floor for control's theme: the nearest set on it or an ancestor, which Godot reads its
# font size from first. Like Godot, the walk climbs only through Controls and Windows; any other
# parent (a CanvasLayer, a Node2D) ends it, and the project theme applies.
func _font_floor_of(control: Control) -> int:
	var holder: Node = control
	while holder is Control or holder is Window:
		var theme: Theme = holder.get(&"theme")
		if theme != null:
			if theme.resource_path == UiTokens.BATTLE_THEME_PATH:
				return BATTLE_MIN_FONT_SIZE
			return MIN_FONT_SIZE
		holder = holder.get_parent()
	return MIN_FONT_SIZE


func _has_text(control: Control) -> bool:
	if control is Label:
		return not (control as Label).text.is_empty()
	if control is RichTextLabel:
		return not (control as RichTextLabel).get_parsed_text().is_empty()
	if control is Button:
		return not (control as Button).text.is_empty()
	return true


func _is_scrolled(control: Control) -> bool:
	var parent: Node = control.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			return true
		parent = parent.get_parent()
	return false


# The parts of control's overflow that KNOWN_CLIPS doesn't cover. The parts it does are counted
# and kept for the shot's KNOWN lines.
func _unknown_overflow(control: Control, overflow: String) -> String:
	if overflow.is_empty():
		return ""
	var path: String = str(control.get_path())
	var unknown: PackedStringArray = []
	for part: String in overflow.split(", "):
		var pattern: String = _known_pattern(path, part)
		if pattern.is_empty():
			unknown.append(part)
			continue
		var hits: int = _known_hits.get(pattern, 0)
		_known_hits[pattern] = hits + 1
		_known_found.append("%s text clipped: %s" % [path, part])
	return ", ".join(unknown)


# The KNOWN_CLIPS pattern covering one part of an overflow ("5 px too tall") at path, else "".
func _known_pattern(path: String, part: String) -> String:
	for pattern: String in KNOWN_CLIPS:
		if path.match(pattern) and part.ends_with(KNOWN_CLIPS[pattern]):
			return pattern
	return ""


# A NOTE line per KNOWN_CLIPS entry: the labels it covered, or that it matched none this run.
func _print_known_clips() -> void:
	for pattern: String in KNOWN_CLIPS:
		var hits: int = _known_hits.get(pattern, 0)
		if hits > 0:
			print("NOTE  known clip %s %s: %d labels, not counted as issues" % [
				pattern, KNOWN_CLIPS[pattern], hits,
			])
		else:
			print("NOTE  known clip %s %s matched nothing: remove it if its bug is fixed" % [
				pattern, KNOWN_CLIPS[pattern],
			])


# Judges labels built to clip and to fit with text_overflow before any shot. A wrong verdict prints
# a FAIL line, which fails the size in run_captures.sh, so a rule that stops seeing clipped text
# can't pass as a clean run.
func _self_test_text_fit() -> void:
	var box: Control = Control.new()
	root.add_child(box)
	var narrow: Vector2 = Vector2(80.0, 30.0)
	var text: String = SELF_TEST_TEXT
	var lines: String = " ".join([text, text, text])
	var wrap: TextServer.AutowrapMode = TextServer.AUTOWRAP_WORD_SMART
	# Each fixture, and whether text_overflow must report it.
	var expected: Dictionary[Control, bool] = {
		_add_fixture(box, Label.new(), {&"text": text, &"clip_text": true}, narrow): true,
		_add_fixture(box, Label.new(), {&"text": "Fits"}, narrow): false,
		_add_fixture(box, Label.new(), {
			&"text": text, &"text_overrun_behavior": TextServer.OVERRUN_TRIM_ELLIPSIS,
		}, narrow): false,
		_add_fixture(box, Label.new(), {
			&"text": lines, &"autowrap_mode": wrap, &"clip_text": true,
		}, narrow): true,
		_add_fixture(box, Label.new(), {&"text": lines, &"autowrap_mode": wrap}, narrow): false,
		_add_fixture(box, Label.new(), {
			&"text": lines, &"autowrap_mode": wrap, &"clip_text": true, &"max_lines_visible": 1,
		}, narrow): false,
		_add_fixture(box, RichTextLabel.new(), {
			&"text": text, &"autowrap_mode": TextServer.AUTOWRAP_OFF, &"scroll_active": false,
		}, narrow): true,
		_add_fixture(box, RichTextLabel.new(), {&"text": lines, &"scroll_active": false}, narrow): (
			true
		),
		_add_fixture(box, RichTextLabel.new(), {&"text": lines}, narrow): false,
		_add_fixture(box, RichTextLabel.new(), {&"text": text, &"scroll_active": false}, (
			SELF_TEST_ROOMY
		)): false,
	}
	for _frame: int in CaptureGroup.SETTLE_FRAMES:
		await process_frame
	var wrong: PackedStringArray = []
	var index: int = 0
	for control: Control in expected:
		index += 1
		var overflow: String = text_overflow(control)
		if overflow.is_empty() == expected[control]:
			wrong.append("fixture %d (%s) %s" % [
				index, control.get_class(), "fits" if overflow.is_empty() else overflow,
			])
	box.free()
	if wrong.is_empty():
		print("NOTE  text-fit self-test: %d fixtures judged right" % [expected.size()])
	else:
		print("FAIL  text-fit self-test judged wrongly: %s" % ["; ".join(wrong)])


# Sets properties on control, adds it to box, then sizes it, so the size isn't reset by a property
# that changes its minimum size.
func _add_fixture(
		box: Control,
		control: Control,
		properties: Dictionary[StringName, Variant],
		rect_size: Vector2,
) -> Control:
	for property: StringName in properties:
		control.set(property, properties[property])
	box.add_child(control)
	control.size = rect_size
	return control


## How far [param control]'s text runs past its box less its [code]normal[/code] style's margins,
## as "N px too wide" and "N px too tall"; empty when it fits or isn't a [Label] or
## [RichTextLabel]. Clipping on purpose isn't reported: a Label that trims or ellipsizes, a Label's
## lines past [member Label.max_lines_visible], or a RichTextLabel's height while it scrolls.
static func text_overflow(control: Control) -> String:
	var over: Vector2 = Vector2.ZERO
	if control is Label:
		over = _label_overflow(control as Label)
	elif control is RichTextLabel:
		over = _rich_text_overflow(control as RichTextLabel)
	var parts: PackedStringArray = []
	if over.x > TEXT_FIT_SLACK:
		parts.append("%d px too wide" % [ceili(over.x)])
	if over.y > TEXT_FIT_SLACK:
		parts.append("%d px too tall" % [ceili(over.y)])
	return ", ".join(parts)


# A Label's overflow. Unless it clips or trims, a Label's minimum size holds its text, so in
# practice only clip_text labels report; trimmed ones show the cut and are left alone.
static func _label_overflow(label: Label) -> Vector2:
	if label.text.is_empty() or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
		return Vector2.ZERO
	var room: Vector2 = label.size - label.get_theme_stylebox(&"normal").get_minimum_size()
	var over: Vector2 = Vector2.ZERO
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		over.x = _label_text_width(label) - room.x
	var lines: int = label.get_line_count() - label.lines_skipped
	if label.max_lines_visible < 0 and lines > label.get_visible_line_count():
		var spacing: float = _label_line_spacing(label)
		over.y = lines * (label.get_line_height() + spacing) - spacing - room.y
	return over


# The widest of a Label's lines unwrapped, in its own font and size.
static func _label_text_width(label: Label) -> float:
	var font: Font = label.get_theme_font(&"font")
	var font_size: int = label.get_theme_font_size(&"font_size")
	var settings: LabelSettings = label.label_settings
	if settings != null:
		font_size = settings.font_size
		if settings.font != null:
			font = settings.font
	var text: String = label.text.to_upper() if label.uppercase else label.text
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x


static func _label_line_spacing(label: Label) -> float:
	if label.label_settings != null:
		return label.label_settings.line_spacing
	return float(label.get_theme_constant(&"line_spacing"))


# A RichTextLabel's overflow. It never scrolls sideways, so too wide is always a clip; too tall is
# one only while it doesn't scroll (a scrolling one shows its scroll bar instead).
static func _rich_text_overflow(rich: RichTextLabel) -> Vector2:
	if not rich.is_ready():
		return Vector2.ZERO
	var room: Vector2 = rich.size - rich.get_theme_stylebox(&"normal").get_minimum_size()
	var over: Vector2 = Vector2(float(rich.get_content_width()) - room.x, 0.0)
	if not rich.scroll_active:
		over.y = float(rich.get_content_height()) - room.y
	return over
