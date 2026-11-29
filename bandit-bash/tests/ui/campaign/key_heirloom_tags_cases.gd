# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     key_heirloom_tags_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: November 29, 2026
# ==============================================================================

extends RefCounted
## The key heirloom picker's keyword tags for the ui/campaign suite (BUG-062): at each window size
## the style guide shows, every heirloom a Key combat can draw ([HeirloomDraw]) whose text holds a
## keyword is shown on the picker's card, and its tooltip column, opened by keyboard focus (Up from
## Back), pad focus (the d-pad) and a mouse hover on each keyword, covers no other choice (the
## picker has one card, so Back) and stays on screen; mouse focus opens none. The card is filled as
## [method KeyHeirloomPicker.open] fills it, without the CampaignService run it reads.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const PICKER_SCENE: PackedScene = preload("res://ui/campaign/victory/key_heirloom_picker.tscn")

# The window sizes the style guide shows the UI at.
const SCREEN_SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1280, 800),
]

# Layout passes until the card's height settles to its wrapped text.
const LAYOUT_PASSES: int = 4

# Rects meeting along an edge, or within this much of one, don't count as covering.
const TOUCH: float = 0.5

var _check: Callable
var _root: Window = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the picker is added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


func run() -> void:
	_catalog = EffectCatalog.index()
	var heirlooms: Array[HeirloomDefinition] = _keyworded_heirlooms()
	_ok("key tags: the catalog loads, with key heirlooms that carry keywords", (
			_catalog != null and not heirlooms.is_empty()
	), "%d heirlooms" % [heirlooms.size()])
	if heirlooms.is_empty():
		return
	var old_size: Vector2i = _root.size
	for screen_size: Vector2i in SCREEN_SIZES:
		_root.size = screen_size
		_test_size(screen_size, heirlooms)
	_root.size = old_size


# Each heirloom on the card at screen_size, its column opened by key, pad and mouse.
func _test_size(screen_size: Vector2i, heirlooms: Array[HeirloomDefinition]) -> void:
	var tag: String = "%dx%d" % [screen_size.x, screen_size.y]
	var picker: KeyHeirloomPicker = _open()
	var problems: PackedStringArray = []
	var mouse_focus: PackedStringArray = []
	var columns: int = 0
	for heirloom: HeirloomDefinition in heirlooms:
		_show(picker, heirloom)
		for device: String in ["keyboard", "pad", "mouse"]:
			columns += _open_tags(picker, device, heirloom.id, problems)
		picker.get_card().grab_focus(true)
		for text: EffectText in _texts(picker.get_card()):
			if not text.get_shown_tooltips().is_empty():
				mouse_focus.append("%s: mouse focus opened a column" % [heirloom.id])
		picker.get_card().release_focus()
	_close(picker)
	_ok("key tags: %s, no tag column covers another choice or leaves the screen, by key, pad " % [
		tag,
	] + "and mouse", problems.is_empty() and columns > 0, "%d columns; %s" % [
		columns, "; ".join(problems),
	])
	_ok("key tags: %s, mouse focus on the card opens no column" % [tag], mouse_focus.is_empty(), (
			"; ".join(mouse_focus)
	))


# Opens the card's tags by device: keyboard and pad focus it from Back with Up; the mouse hovers
# each keyword of each text. Adds a line to problems for each column that covers another choice
# or leaves the screen, and when focus never reaches the card; returns how many were checked.
func _open_tags(
		picker: KeyHeirloomPicker, device: String, label: String, problems: PackedStringArray
) -> int:
	var card: HeirloomOfferCard = picker.get_card()
	var checked: int = 0
	if device == "mouse":
		for text: EffectText in _texts(card):
			for id: String in text.get_keyword_ids():
				text.meta_hover_started.emit(id)
				_settle(text)
				checked += _column_problems(picker, text, "%s mouse %s" % [label, id], problems)
				text.meta_hover_ended.emit(id)
		return checked
	picker.get_back_button().grab_focus()
	if device == "pad":
		_press_pad(JOY_BUTTON_DPAD_UP)
	else:
		_press_key(KEY_UP)
	if not card.has_focus():
		problems.append("%s %s: the card never took focus" % [label, device])
		return 0
	for text: EffectText in _texts(card):
		_settle(text)
		checked += _column_problems(picker, text, "%s %s" % [label, device], problems)
	card.release_focus()
	return checked


# Checks text's column, if it shows: it must miss Back, the picker's other choice, and lie inside
# the visible rect. Returns 1 when a column was checked, else 0.
func _column_problems(
		picker: KeyHeirloomPicker, text: EffectText, label: String, problems: PackedStringArray
) -> int:
	if text.get_shown_tooltips().is_empty():
		return 0
	var column: Rect2 = text.get_tooltip_column().get_global_rect()
	var screen: Rect2 = _root.get_visible_rect()
	var back: Rect2 = picker.get_back_button().get_global_rect().grow(-TOUCH)
	if column.intersects(back):
		problems.append("%s: column %s covers Back %s" % [label, column, back])
	if not screen.grow(TOUCH).encloses(column):
		problems.append("%s: column %s leaves the screen %s" % [label, column, screen])
	return 1


# Every heirloom a Key combat can draw, co-op-only ones included, whose text holds a keyword.
func _keyworded_heirlooms() -> Array[HeirloomDefinition]:
	var found: Array[HeirloomDefinition] = []
	if _catalog == null:
		return found
	for resource: Resource in _catalog.all_of(EffectCatalog.Kind.HEIRLOOM):
		var heirloom: HeirloomDefinition = resource as HeirloomDefinition
		if heirloom == null or heirloom is CurseDefinition:
			continue
		if not HeirloomDraw.TIERS.has(heirloom.tier):
			continue
		if "\n".join(heirloom.describe_marked()).contains("[kw="):
			found.append(heirloom)
	return found


func _texts(card: Control) -> Array[EffectText]:
	var found: Array[EffectText] = []
	for node: Node in card.find_children("*", "RichTextLabel", true, false):
		var text: EffectText = node as EffectText
		if text != null and text.is_visible_in_tree():
			found.append(text)
	return found


# --- Helpers -----------------------------------------------------------------------------------


# The picker over the visible rect, shown with its card.
func _open() -> KeyHeirloomPicker:
	var picker: KeyHeirloomPicker = PICKER_SCENE.instantiate()
	_root.add_child(picker)
	picker.set_anchors_preset(Control.PRESET_TOP_LEFT)
	picker.position = _root.get_visible_rect().position
	picker.size = _root.get_visible_rect().size
	picker.visible = true
	return picker


# heirloom on the card as open() shows it, laid out.
func _show(picker: KeyHeirloomPicker, heirloom: HeirloomDefinition) -> void:
	picker.get_card().visible = true
	picker.get_card().show_heirloom(heirloom, heirloom.id, "")
	_lay_out(picker)


func _close(picker: KeyHeirloomPicker) -> void:
	_root.remove_child(picker)
	picker.free()


# Lays the picker out as frames would: sorts its containers, parents first, then has each text and
# the card refit its height to the width it got, until the sizes settle.
func _lay_out(picker: KeyHeirloomPicker) -> void:
	for _pass: int in LAYOUT_PASSES:
		for node: Node in picker.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)
		for type: String in ["Label", "RichTextLabel"]:
			for node: Node in picker.find_children("*", type, true, false):
				(node as Control).update_minimum_size()
		picker.get_card().fit_content()


# The tooltips' deferred refit and placement, done now.
func _settle(text: EffectText) -> void:
	var column: Control = text.get_tooltip_column()
	for _pass: int in 2:
		for tooltip: KeywordTooltip in text.get_shown_tooltips():
			tooltip.notification(Container.NOTIFICATION_SORT_CHILDREN)
			tooltip.get_node("Lines").notification(Container.NOTIFICATION_SORT_CHILDREN)
			tooltip.reset_size()
		column.notification(Container.NOTIFICATION_SORT_CHILDREN)
		text.place_tooltips()


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)


func _press_pad(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = is_down
		_root.push_input(event, true)


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)
