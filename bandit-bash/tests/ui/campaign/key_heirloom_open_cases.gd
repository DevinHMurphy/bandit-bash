# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     key_heirloom_open_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: November 29, 2026
# ==============================================================================

extends RefCounted
## The key heirloom picker's keyword column as it opens, for the ui/campaign suite (BUG-065): at
## each window size the style guide shows, a fresh picker is opened through
## [method KeyHeirloomPicker.open] on a won Key combat's Results offering each heirloom a Key combat
## can draw whose text holds a keyword. open() focuses the card before the modal lays out, so the
## column it opens must follow the card as the layout settles and end level with it, beside it.
## The run is built in memory and handed to CampaignService for the open, then put back; nothing
## is saved. It names no autoload: CampaignService is reached as a node.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const Fixture = preload("res://tests/campaign/node_fixture.gd")

const PICKER_SCENE: String = "res://ui/campaign/victory/key_heirloom_picker.tscn"

# The window sizes the style guide shows the UI at.
const SCREEN_SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1280, 800),
]

# Any seed whose map has a Key combat.
const RUN_SEED: int = 4242

# Layout passes until the card's height settles to its wrapped text.
const LAYOUT_PASSES: int = 4

# How far a column may sit from where beside the card puts it, in base units.
const TOUCH: float = 0.5

var _check: Callable
var _root: Window = null
var _service: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the picker is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_service = root.get_node(^"CampaignService")


func run() -> void:
	_catalog = EffectCatalog.index()
	var heirlooms: Array[HeirloomDefinition] = _keyworded_heirlooms()
	var session: CampaignSession = Fixture.session(RUN_SEED)
	var entered: bool = session.run != null and Fixture.enter(
			session.run, CampaignGraph.NodeType.KEY
	)
	_ok("key open: a solo run inside a Key combat, with key heirlooms that carry keywords", (
			entered and not heirlooms.is_empty()
	), "%d heirlooms" % [heirlooms.size()])
	if not entered or heirlooms.is_empty():
		session.close()
		return
	session.run.flow.stage = RunFlow.Stage.RESULTS
	var old_session: CampaignSession = _service.get(&"session") as CampaignSession
	var old_size: Vector2i = _root.size
	_service.set(&"session", session)
	for screen_size: Vector2i in SCREEN_SIZES:
		_root.size = screen_size
		_test_size(screen_size, session.run.seat_run(0), heirlooms)
	_root.size = old_size
	_service.set(&"session", old_session)
	session.close()


# Each heirloom offered and the picker opened on it at screen_size: the column open() shows by
# focusing the card ends beside the card and level with it once the modal has laid out.
func _test_size(
		screen_size: Vector2i, seat_run: SeatRun, heirlooms: Array[HeirloomDefinition]
) -> void:
	var tag: String = "%dx%d" % [screen_size.x, screen_size.y]
	var problems: PackedStringArray = []
	var columns: int = 0
	for heirloom: HeirloomDefinition in heirlooms:
		_stage_offer(seat_run, heirloom.id)
		var picker: KeyHeirloomPicker = _add()
		picker.open(null, 0)
		var text: EffectText = _shown_text(picker.get_card())
		if picker.get_card().heirloom_name != heirloom.display_name or text == null:
			problems.append("%s: open() showed %s with no column" % [
				heirloom.id, picker.get_card().heirloom_name,
			])
			_remove(picker)
			continue
		_size_column(text)
		_lay_out(picker)
		columns += 1
		var problem: String = _placement_problem(picker.get_card(), text)
		if not problem.is_empty():
			problems.append("%s: %s" % [heirloom.id, problem])
		_remove(picker)
	_ok("key open: %s, open()'s column sits beside the card, level with it" % [tag], (
			problems.is_empty() and columns == heirlooms.size()
	), "%d columns; %s" % [columns, "; ".join(problems)])


# Why text's column isn't beside card and level with it, or empty when it is. Level: its top is
# the card's, unless the visible rect's bottom pushes it up. Beside: wholly right or left of it.
func _placement_problem(card: Control, text: EffectText) -> String:
	var column: Rect2 = text.get_tooltip_column().get_global_rect()
	var rect: Rect2 = card.get_global_rect()
	var screen: Rect2 = _root.get_visible_rect()
	var is_level: bool = absf(column.position.y - rect.position.y) <= TOUCH or (
			column.position.y < rect.position.y
			and absf(column.end.y - screen.end.y) <= TOUCH
	)
	var is_beside: bool = (
			column.position.x >= rect.end.x - TOUCH or column.end.x <= rect.position.x + TOUCH
	)
	if is_level and is_beside:
		return ""
	return "column %s, card %s" % [column, rect]


# heirloom_id as the seat's Key combat heirloom, on a won combat's report.
func _stage_offer(seat_run: SeatRun, heirloom_id: String) -> void:
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(), "xp": [], "level_ups": [],
	}
	var offer: KeyHeirloom = KeyHeirloom.new()
	offer.heirloom_id = heirloom_id
	offer.store(seat_run)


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


# The text on card showing a column; null when none does.
func _shown_text(card: Control) -> EffectText:
	for node: Node in card.find_children("*", "RichTextLabel", true, false):
		var text: EffectText = node as EffectText
		if text != null and not text.get_shown_tooltips().is_empty():
			return text
	return null


# --- Helpers -----------------------------------------------------------------------------------


# The picker over the visible rect, not yet laid out, as the overlay shows it before a frame.
func _add() -> KeyHeirloomPicker:
	var scene: PackedScene = load(PICKER_SCENE)
	var picker: KeyHeirloomPicker = scene.instantiate()
	_root.add_child(picker)
	picker.set_anchors_preset(Control.PRESET_TOP_LEFT)
	picker.position = _root.get_visible_rect().position
	picker.size = _root.get_visible_rect().size
	return picker


func _remove(picker: KeyHeirloomPicker) -> void:
	_root.remove_child(picker)
	picker.free()


# The column's tooltips refit to their wrapped text, as a frame does, without placing the column
# again: only the picker's own layout may move it.
func _size_column(text: EffectText) -> void:
	var column: Control = text.get_tooltip_column()
	for _pass: int in 2:
		for tooltip: KeywordTooltip in text.get_shown_tooltips():
			tooltip.notification(Container.NOTIFICATION_SORT_CHILDREN)
			tooltip.get_node("Lines").notification(Container.NOTIFICATION_SORT_CHILDREN)
			tooltip.reset_size()
		column.notification(Container.NOTIFICATION_SORT_CHILDREN)
		column.reset_size()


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


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)
