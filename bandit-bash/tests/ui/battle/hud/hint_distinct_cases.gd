# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     hint_distinct_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: December 4, 2026
# ==============================================================================

extends RefCounted
## The battle hint bar's keys told apart, for the ui/display suite: in every battle hint context's
## row (hint_fit_cases.gd's rows), on keyboard and mouse, an Xbox pad, a PlayStation pad and another
## pad, no two actions with different labels draw the same key (X and LT carry two actions, read
## by stage, never both in one row). The right stick's four actions read their own binding from
## the [InputMap]: on Xbox and other pads Danger zone "RS" (the press), Heirlooms "RS ←", Scroll
## "RS ↑" and "RS ↓" (RS → is unbound); on PlayStation the R3 glyph and the stick glyph with each
## push's arrow. The stick's table label alone is the same for every push, so the arrow is what
## tells them apart.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"

const HintFitCases = preload("res://tests/ui/battle/hud/hint_fit_cases.gd")
const HINT_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/control_hint_bar.tscn")
const ADAPTER_SCENE: PackedScene = preload("res://ui/battle/input/input_device_adapter.tscn")
const HELPER_PATH: NodePath = ^"/root/InputHelper"

# The right stick's actions and the text each shows on an Xbox pad and another pad.
const STICK_TEXT: Dictionary[StringName, String] = {
	&"toggle_danger_zone": "RS",
	&"heirloom_bar_focus": "RS ←",
	&"event_log_scroll_up": "RS ↑",
	&"event_log_scroll_down": "RS ↓",
}

# The arrow after the PlayStation stick glyph of each push.
const STICK_ARROWS: Dictionary[StringName, String] = {
	&"heirloom_bar_focus": "←",
	&"event_log_scroll_up": "↑",
	&"event_log_scroll_down": "↓",
}

var _check: Callable
var _root: Window = null

# The rows drawn: a name for the detail, the hint context, and its actions, by index.
var _names: PackedStringArray = []
var _contexts: Array[StringName] = []
var _rows: Array[PackedStringArray] = []


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the bar and its device adapter are added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root as Window


func run() -> void:
	_collect_rows()
	var adapter: InputDeviceAdapter = ADAPTER_SCENE.instantiate()
	_root.add_child(adapter)
	var layer: CanvasLayer = CanvasLayer.new()
	_root.add_child(layer)
	var bar: ControlHintBar = HINT_BAR_SCENE.instantiate()
	layer.add_child(bar)
	bar.device = adapter
	var helper: Node = _root.get_node_or_null(HELPER_PATH)
	_check.call("distinct hints: the Input Helper autoload is loaded", helper != null)
	if helper != null:
		for family: InputDeviceAdapter.Family in HintFitCases.DEVICES:
			helper.emit_signal(&"device_changed", HintFitCases.DEVICES[family], 0)
			_test_rows(bar, adapter, family)
			_test_stick(bar, family)
		helper.emit_signal(&"device_changed", HintFitCases.DEVICES[
			InputDeviceAdapter.Family.KEYBOARD_MOUSE
		], -1)
	for node: Node in [layer, adapter]:
		_root.remove_child(node)
		node.free()


# No row on family has two actions with different labels drawing the same key.
func _test_rows(
		bar: ControlHintBar, adapter: InputDeviceAdapter, family: InputDeviceAdapter.Family
) -> void:
	var clashes: PackedStringArray = []
	for i: int in _rows.size():
		var by_key: Dictionary[String, String] = {}
		for name: String in _rows[i]:
			var action: StringName = StringName(name)
			if not bar.is_bound(action):
				continue
			var key: String = bar.key_markup(action)
			var label: String = bar.label_for(_contexts[i], action)
			if by_key.has(key) and by_key[key] != label:
				clashes.append("%s: %s and %s both '%s'" % [
					_names[i], by_key[key], label, bar.key_text(action),
				])
			by_key[key] = label
	_check.call("distinct hints (%s): no two hints in a battle row draw the same key" % [
		HintFitCases.DEVICES[family],
	], adapter.get_family() == family and clashes.is_empty(), "; ".join(clashes))


# The right stick's four actions on family, each by its own binding.
func _test_stick(bar: ControlHintBar, family: InputDeviceAdapter.Family) -> void:
	var device: String = HintFitCases.DEVICES[family]
	match family:
		InputDeviceAdapter.Family.XBOX, InputDeviceAdapter.Family.OTHER_PAD:
			var wrong: PackedStringArray = []
			for action: StringName in STICK_TEXT:
				if bar.key_text(action) != STICK_TEXT[action]:
					wrong.append("%s '%s'" % [action, bar.key_text(action)])
			_check.call("distinct hints (%s): RS press, then RS ← ↑ ↓ by binding" % [device], (
					wrong.is_empty() and _labels_alike(bar, family)
			), "; ".join(wrong))
		InputDeviceAdapter.Family.PLAYSTATION:
			var wrong: PackedStringArray = []
			var press: Texture2D = bar.glyph_of(&"toggle_danger_zone")
			for action: StringName in STICK_ARROWS:
				var glyph: Texture2D = bar.glyph_of(action)
				var markup: String = bar.key_markup(action)
				if (
						glyph == null
						or glyph == press
						or not markup.contains(glyph.resource_path)
						or not markup.ends_with(" " + STICK_ARROWS[action])
				):
					wrong.append("%s '%s'" % [action, markup])
			_check.call("distinct hints (%s): R3, then the stick glyph with ← ↑ ↓" % [device], (
					press != null and wrong.is_empty() and _labels_alike(bar, family)
			), "; ".join(wrong))


# Whether the glyph table gives the four right-stick pushes one label and one glyph on family, so
# only the arrow from the binding tells them apart.
func _labels_alike(bar: ControlHintBar, family: InputDeviceAdapter.Family) -> bool:
	var labels: Dictionary[String, bool] = {}
	var glyphs: Dictionary[String, bool] = {}
	for action: StringName in STICK_ARROWS:
		var id: String = ControlGlyphTable.input_id(ControlHintBar.pad_event(action))
		labels[bar.glyphs.label_for(family, id)] = true
		var glyph: Texture2D = bar.glyphs.glyph_for(family, id)
		glyphs["" if glyph == null else glyph.resource_path] = true
	return labels.size() == 1 and glyphs.size() == 1


# hint_fit_cases.gd's rows: BattleController's, a co-op battle's own panels', and the contexts
# where a co-op battle adds ally_maps to open the maps panel.
func _collect_rows() -> void:
	for context: StringName in BattleController.LIVE_ACTIONS:
		_add_row(String(context), context, BattleController.LIVE_ACTIONS[context])
	for context: StringName in CoopBattle.LIVE_ACTIONS:
		_add_row("co-op %s" % [context], context, CoopBattle.LIVE_ACTIONS[context])
	for context: StringName in CoopBattle.MAPS_CONTEXTS:
		var row: Array = (BattleController.LIVE_ACTIONS.get(context, []) as Array).duplicate()
		row.append(&"ally_maps")
		_add_row("co-op %s with Maps" % [context], context, row)


func _add_row(row_name: String, context: StringName, actions: Array) -> void:
	var row: PackedStringArray = []
	for action: StringName in actions:
		row.append(String(action))
	_names.append(row_name)
	_contexts.append(context)
	_rows.append(row)
