# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     hint_fit_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The battle hint bar's fit and glyphs, for the ui/display suite. Every battle hint context's
## full row ([constant BattleController.LIVE_ACTIONS], a co-op battle's panels', and Maps where
## that panel opens) is drawn by the [ControlHintBar] scene, set as [code]gameplay.tscn[/code] sets
## it (its type, height and margins, read from the scene), at 1280×720, 1920×1080 and 1280×800, for
## keyboard and mouse, an Xbox pad, a PlayStation pad and another pad: the controller's rows at
## the solo width and at co-op's beside the [CoopBar] (884 at the base size), co-op's own at
## co-op's (BUG-102). Each line must fit
## inside the bar, in width and, glyphs included, in height; hints may be left out only by
## [member ControlHintBar.drop_order], and only where the line wouldn't fit with every hint. On a
## pad, every d-pad, face, shoulder and menu button draws as its glyph, never as text. The checks
## are themselves checked: a bar that doesn't give way and writes pad keys as text must fail the
## clip check, and a bar with the plain panel's 12 px top and bottom margins the height check.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"

const HINT_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/control_hint_bar.tscn")
const ADAPTER_SCENE: PackedScene = preload("res://ui/battle/input/input_device_adapter.tscn")
# Read, not instanced: the battle bar's settings and the co-op bar's width come from their scenes.
const GAMEPLAY_PATH: String = "res://ui/battle/gameplay.tscn"
const COOP_BAR_PATH: String = "res://ui/battle/coop/coop_bar.tscn"

# The frame's gap between the hint bar and the co-op bar, and the co-op bar's from the edge.
const FRAME_GAP: float = 8.0

# The co-op hint bar's width at the base size, which the boards draw (P24 125).
const COOP_BAR_ROOM: float = 884.0
const HELPER_PATH: NodePath = ^"/root/InputHelper"

# The UI style guide's window sizes: the base, 1080p and the Steam Deck.
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1280, 800)]

# A device name the Input Helper addon reports for each family; one InputDeviceAdapter doesn't
# list reads as another pad.
const DEVICES: Dictionary[InputDeviceAdapter.Family, String] = {
	InputDeviceAdapter.Family.KEYBOARD_MOUSE: "keyboard",
	InputDeviceAdapter.Family.XBOX: "xbox",
	InputDeviceAdapter.Family.PLAYSTATION: "playstation",
	InputDeviceAdapter.Family.OTHER_PAD: "generic",
}

# The pad buttons every family has a glyph for: the face buttons, View / Create, Menu / Options,
# the shoulders and the d-pad. Stick presses, sticks and triggers have no art yet and show names.
const GLYPH_BUTTONS: Array[JoyButton] = [
	JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_BACK, JOY_BUTTON_START,
	JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER,
	JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT,
]

# The longest row on every family, which the bar without give-way can't fit.
const LONGEST: StringName = &"IDLE"

var _check: Callable
var _root: Window = null

# The rows drawn: a name for the detail, the hint context, its actions, and whether only co-op
# shows it, by index.
var _names: PackedStringArray = []
var _contexts: Array[StringName] = []
var _rows: Array[PackedStringArray] = []
var _coop_only: Array[bool] = []

# The battle bar's right margin in solo and in co-op, as gameplay.tscn sets them.
var _solo_margin: float = 0.0
var _coop_margin: float = 0.0


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, sized to each window size in turn and restored.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root as Window


func run() -> void:
	_collect_rows()
	var old_size: Vector2i = _root.size
	var hints: ScreenHints = ScreenHints.new()
	_root.add_child(hints)
	var adapter: InputDeviceAdapter = ADAPTER_SCENE.instantiate()
	_root.add_child(adapter)
	var layer: CanvasLayer = CanvasLayer.new()
	_root.add_child(layer)
	var bar: ControlHintBar = HINT_BAR_SCENE.instantiate()
	layer.add_child(bar)
	bar.controller = hints
	bar.device = adapter
	_set_as_battle(bar)
	var helper: Node = _root.get_node_or_null(HELPER_PATH)
	_check.call("hint fit: the Input Helper autoload is loaded", helper != null)
	if helper != null:
		for family: InputDeviceAdapter.Family in DEVICES:
			helper.emit_signal(&"device_changed", DEVICES[family], 0)
			for size: Vector2i in SIZES:
				_root.size = size
				_test_rows(bar, hints, adapter, family, size)
		helper.emit_signal(&"device_changed", DEVICES[InputDeviceAdapter.Family.KEYBOARD_MOUSE], -1)
		_test_old_bar(bar, hints, adapter, helper)
		_test_old_margins(bar, hints, adapter, helper)
	_root.size = old_size
	for node: Node in [layer, adapter, hints]:
		_root.remove_child(node)
		node.free()


# Every row drawn for family at size: fitting, left out only as drop_order allows, glyphs drawn.
func _test_rows(
		bar: ControlHintBar,
		hints: ScreenHints,
		adapter: InputDeviceAdapter,
		family: InputDeviceAdapter.Family,
		size: Vector2i,
) -> void:
	var tag: String = "hint fit (%s, %dx%d)" % [DEVICES[family], size.x, size.y]
	var clipped: PackedStringArray = []
	var cut: PackedStringArray = []
	var dropped: PackedStringArray = []
	var texts: PackedStringArray = []
	for i: int in _rows.size():
		var margins: Array[float] = [_coop_margin]
		if not _coop_only[i]:
			margins.push_front(_solo_margin)
		for margin: float in margins:
			bar.right_margin = margin
			_show(bar, hints, _contexts[i], _rows[i])
			var row_name: String = "%s @%d" % [_names[i], roundi(bar.size.x)]
			var clip: String = clip_problem(bar)
			if not clip.is_empty():
				clipped.append("%s %s" % [row_name, clip])
			var tall: String = height_problem(bar)
			if not tall.is_empty():
				cut.append("%s %s" % [row_name, tall])
			var left: String = _drop_problem(bar, hints, i)
			if not left.is_empty():
				dropped.append("%s %s" % [row_name, left])
			if adapter.is_pad():
				var text: String = glyph_problem(bar)
				if not text.is_empty():
					texts.append("%s %s" % [row_name, text])
	bar.right_margin = _solo_margin
	_check.call(tag + ": the family in use is the one drawn", (
			adapter.get_family() == family and bar.get_family() == family
	), str(bar.get_family()))
	_check.call(tag + ": every battle context's full row fits on the bar", clipped.is_empty(), (
			"; ".join(clipped)
	))
	_check.call(tag + ": every battle context's row, glyphs included, fits the bar's height", (
			cut.is_empty()
	), "; ".join(cut))
	_check.call(tag + ": hints left out only by drop_order, and only where the line can't fit", (
			dropped.is_empty()
	), "; ".join(dropped))
	if adapter.is_pad():
		_check.call(tag + ": d-pad, face, shoulder and menu buttons draw as glyphs, not text", (
				texts.is_empty()
		), "; ".join(texts))


# Why the left-out hints of row i are wrong: one not in drop_order, or any left out at all while
# the line fits with every hint (gaps narrowed); empty when none is.
func _drop_problem(bar: ControlHintBar, hints: ScreenHints, i: int) -> String:
	var shown: Array[StringName] = bar.get_shown_actions()
	var left_out: PackedStringArray = []
	for action: String in _rows[i]:
		var name: StringName = StringName(action)
		# A panel's own action (Find on the Objective panel) is never on the bar.
		if bar.is_bound(name) and not shown.has(name) and not bar.panel_actions.has(name):
			left_out.append(action)
	if left_out.is_empty():
		return ""
	for action: String in left_out:
		if not bar.drop_order.has(StringName(action)):
			return "left out %s, not in drop_order" % [action]
	var order: Array[StringName] = bar.drop_order.duplicate()
	bar.drop_order = []
	_show(bar, hints, _contexts[i], _rows[i])
	var needed: bool = not clip_problem(bar).is_empty()
	bar.drop_order = order
	_show(bar, hints, _contexts[i], _rows[i])
	return "" if needed else "left out %s, though every hint fits" % [left_out]


# The bar before the fix: no narrowed gaps, nothing left out, pad keys as text. The longest row
# on another pad at the base size, at co-op's width, must fail both the clip and the glyph check.
func _test_old_bar(
		bar: ControlHintBar, hints: ScreenHints, adapter: InputDeviceAdapter, helper: Node
) -> void:
	var order: Array[StringName] = bar.drop_order.duplicate()
	var compact: String = bar.compact_separator
	var glyphs: ControlGlyphTable = bar.glyphs
	bar.drop_order = []
	bar.compact_separator = bar.separator
	bar.glyphs = null
	bar.right_margin = _coop_margin
	_root.size = SIZES[0]
	helper.emit_signal(&"device_changed", DEVICES[InputDeviceAdapter.Family.OTHER_PAD], 0)
	var row: int = _contexts.find(LONGEST)
	_show(bar, hints, _contexts[row], _rows[row])
	var clip: String = clip_problem(bar)
	var text: String = glyph_problem(bar)
	_check.call("hint fit: the bar without give-way or glyphs fails the clip and glyph checks", (
			adapter.is_pad() and not clip.is_empty() and not text.is_empty()
	), "clip '%s', glyphs '%s'" % [clip, text])
	helper.emit_signal(&"device_changed", DEVICES[InputDeviceAdapter.Family.KEYBOARD_MOUSE], -1)
	bar.drop_order = order
	bar.compact_separator = compact
	bar.glyphs = glyphs
	bar.right_margin = _solo_margin


# The bar before its own panel style: the battle theme's plain PanelContainer panel, 12 px top and
# bottom, whose 16 px text box cut the 20 px glyphs. Overridden here only, for the check's sake;
# the longest row on an Xbox pad at the base size must fail the height check.
func _test_old_margins(
		bar: ControlHintBar, hints: ScreenHints, adapter: InputDeviceAdapter, helper: Node
) -> void:
	# From the theme itself: the bar's own lookup of PanelContainer still resolves its variation.
	var plain: StyleBox = null
	if bar.theme != null:
		plain = bar.theme.get_stylebox(&"panel", &"PanelContainer")
	if plain == null:
		_check.call("hint fit: the bar's theme has a plain PanelContainer panel", false)
		return
	bar.add_theme_stylebox_override(&"panel", plain)
	_root.size = SIZES[0]
	helper.emit_signal(&"device_changed", DEVICES[InputDeviceAdapter.Family.XBOX], 0)
	var row: int = _contexts.find(LONGEST)
	_show(bar, hints, _contexts[row], _rows[row])
	var tall: String = height_problem(bar)
	_check.call("hint fit: the bar with the plain panel's 12 px margins fails the height check", (
			adapter.is_pad() and not tall.is_empty()
	), "height '%s', plain panel %s" % [tall, plain.get_minimum_size()])
	helper.emit_signal(&"device_changed", DEVICES[InputDeviceAdapter.Family.KEYBOARD_MOUSE], -1)
	bar.remove_theme_stylebox_override(&"panel")
	bar.refresh()


# Draws context with row as its live actions, now.
func _show(
		bar: ControlHintBar, hints: ScreenHints, context: StringName, row: PackedStringArray
) -> void:
	var actions: Dictionary[StringName, PackedStringArray] = {}
	actions[context] = row
	hints.actions = actions
	hints.context = context
	# ScreenHints answers PAUSED with its paused_actions: the battle's PAUSED row stands for them.
	hints.paused_actions = row
	bar.refresh()


# The rows: BattleController's, a co-op battle's own panels', and the contexts where a co-op
# battle adds ally_maps to open the maps panel (CoopBattle.get_live_actions()).
func _collect_rows() -> void:
	for context: StringName in BattleController.LIVE_ACTIONS:
		_add_row(String(context), context, BattleController.LIVE_ACTIONS[context], false)
	for context: StringName in CoopBattle.LIVE_ACTIONS:
		_add_row("co-op %s" % [context], context, CoopBattle.LIVE_ACTIONS[context], true)
	for context: StringName in CoopBattle.MAPS_CONTEXTS:
		var row: Array = (BattleController.LIVE_ACTIONS.get(context, []) as Array).duplicate()
		row.append(&"ally_maps")
		_add_row("co-op %s with Maps" % [context], context, row, true)


func _add_row(row_name: String, context: StringName, actions: Array, is_coop_only: bool) -> void:
	var row: PackedStringArray = []
	for action: StringName in actions:
		row.append(String(action))
	_names.append(row_name)
	_contexts.append(context)
	_rows.append(row)
	_coop_only.append(is_coop_only)


# Sets bar as gameplay.tscn sets the battle's (its type, height and solo margin) and reads co-op's
# margin from its CoopBattle; checks the co-op bar fills the room that margin leaves at 884 wide.
func _set_as_battle(bar: ControlHintBar) -> void:
	var gameplay: PackedScene = load(GAMEPLAY_PATH) as PackedScene
	var coop_bar: PackedScene = load(COOP_BAR_PATH) as PackedScene
	var type: Variant = scene_value(gameplay, &"ControlHintBar", &"theme_type_variation")
	var solo: Variant = scene_value(gameplay, &"ControlHintBar", &"right_margin")
	var height: Variant = scene_value(gameplay, &"ControlHintBar", &"height")
	var coop: Variant = scene_value(gameplay, &"CoopBattle", &"hint_bar_right_margin")
	var coop_left: Variant = scene_value(coop_bar, &"CoopBar", &"offset_left")
	var coop_right: Variant = scene_value(coop_bar, &"CoopBar", &"offset_right")
	var found: bool = (
			type is StringName and solo is float and height is float and coop is float
			and coop_left is float and coop_right is float
	)
	_check.call("hint fit: gameplay.tscn sets the bar's type, height and both margins", found, (
			"%s %s %s %s %s %s" % [type, solo, height, coop, coop_left, coop_right]
	))
	if not found:
		_solo_margin = bar.right_margin
		_coop_margin = bar.right_margin
		return
	bar.theme_type_variation = type
	bar.height = height
	_solo_margin = solo
	_coop_margin = coop
	bar.right_margin = _solo_margin
	var coop_width: float = (coop_right as float) - (coop_left as float)
	var room: float = SIZES[0].x - bar.left_margin - _coop_margin
	_check.call("hint fit: co-op's bar is 884 wide at 1280, the co-op bar beside it, 8 apart", (
			is_equal_approx(room, COOP_BAR_ROOM)
			and is_equal_approx(_coop_margin, coop_width + FRAME_GAP - (coop_right as float))
	), "bar %d wide, co-op bar %d wide at %d" % [room, coop_width, coop_right])


## [param property] of the node named [param node_name] in [param scene] as the scene sets it,
## read from its [SceneState] without instancing it; null when unset or not found.
static func scene_value(
		scene: PackedScene, node_name: StringName, property: StringName
) -> Variant:
	if scene == null:
		return null
	var state: SceneState = scene.get_state()
	for node: int in state.get_node_count():
		if state.get_node_name(node) != node_name:
			continue
		for i: int in state.get_node_property_count(node):
			if state.get_node_property_name(node, i) == property:
				return state.get_node_property_value(node, i)
	return null


## Why [param bar]'s line is clipped: its width against the room inside the panel's margins;
## empty when it fits. The bar's own test, measured as [method ControlHintBar] measures it.
static func clip_problem(bar: ControlHintBar) -> String:
	var room: float = bar.size.x - bar.get_theme_stylebox(&"panel").get_minimum_size().x
	var width: int = bar.get_text_label().get_content_width()
	if room > 0.0 and width <= room:
		return ""
	return "clipped: %d of %d px ('%s')" % [width, room, bar.get_text()]


## Why [param bar]'s line is cut top or bottom: its height, glyphs included, against the text box
## the panel's margins leave, as the capture scan measures a RichTextLabel; empty when it fits.
## Read from the bar's size, not the label's, which its container sorts a frame late.
static func height_problem(bar: ControlHintBar) -> String:
	var label: RichTextLabel = bar.get_text_label()
	var room: float = (
			bar.size.y
			- bar.get_theme_stylebox(&"panel").get_minimum_size().y
			- label.get_theme_stylebox(&"normal").get_minimum_size().y
	)
	var height: int = label.get_content_height()
	if room > 0.0 and height <= room:
		return ""
	return "cut: %d of %d px ('%s')" % [height, room, bar.get_text()]


## Why [param bar]'s pad keys aren't glyphs: each shown action bound to a [constant GLYPH_BUTTONS]
## button whose glyph isn't drawn, and any "D-pad" written out; empty when every one is.
static func glyph_problem(bar: ControlHintBar) -> String:
	var problems: PackedStringArray = []
	var markup: String = bar.get_markup()
	for action: StringName in bar.get_shown_actions():
		var event: InputEvent = ControlHintBar.pad_event(action)
		var button: InputEventJoypadButton = event as InputEventJoypadButton
		if button == null or not GLYPH_BUTTONS.has(button.button_index):
			continue
		var glyph: Texture2D = bar.glyph_of(action)
		if glyph == null or not markup.contains(glyph.resource_path):
			problems.append("%s as '%s'" % [action, bar.key_text(action)])
	if bar.get_text().contains("D-pad"):
		problems.append("'D-pad' written out")
	return ", ".join(problems)
