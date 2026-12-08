# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     rule_keywords_detail_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 8, 2026
# ==============================================================================

extends "res://tests/ui/battle/unit/unit_detail_cases.gd"
## The profile rule's keywords in the unit detail's weapon row (docs/design/keywords.md), for the
## ui/input suite, on the first unit of the M1 battle whose weapon has a rule: the rule line
## marking the rule's name and the rule's keywords, its words as get_texts() reports them
## unchanged; the d-pad's down and the Down key focusing the weapon row, showing those keywords
## with the row's others; a hover on the rule's name showing its own; and the column fitting
## 720 tall. The rig and drivers are unit_detail_cases.gd's.

const PAD_DOWN: JoyButton = JOY_BUTTON_DPAD_DOWN

# The screen the fit is measured on, the project's window. Units: pixels.
const SCREEN: Vector2 = Vector2(1280.0, 720.0)


## Runs every case.
func run() -> void:
	_map = load(M1_DEFINITION) as CombatMapDefinition
	if _map == null:
		_check.call("rule keywords (detail): the M1 map definition loads", false, M1_DEFINITION)
		return
	var rig: Rig = _rig()
	if rig == null:
		return
	var unit_id: String = _ruled_unit(rig.h.session)
	if unit_id.is_empty():
		_check.call("rule keywords (detail): a unit holds a weapon with a rule", false, "none")
		rig.close()
		return
	_test_marks(rig, unit_id)
	for is_pad: bool in [false, true]:
		_test_focus(rig, unit_id, is_pad)
	_test_hover_and_fit(rig, unit_id)
	rig.close()


# The rule line marks the rule's name and its keywords; get_texts() keeps the words.
func _test_marks(rig: Rig, unit_id: String) -> void:
	var panel: UnitDetailPanel = _open(rig, unit_id)
	if panel == null:
		return
	var line: UnitDetailViewModel.WeaponLine = panel.get_view().weapon
	var marked: String = panel.rule_format % [
		EffectTerms.mark(line.rule_name), ProfileMark.marked_rule_text(line.triangle_profile),
	]
	var plain: String = panel.rule_format % [line.rule_name, line.rule_text]
	var text: EffectText = _weapon_text(panel)
	var ids: PackedStringArray = text.get_keyword_ids()
	var missing: PackedStringArray = []
	for id: String in _rule_ids(line):
		if not ids.has(id):
			missing.append(id)
	_check.call("rule keywords (detail): the rule line marks its name and the rule's keywords", (
			text.marked_text.contains(marked) and missing.is_empty()
			and EffectTerms.markup_problems(text.marked_text).is_empty()
	), "'%s'; missing %s" % [text.marked_text.replace("\n", " / "), missing])
	_check.call("rule keywords (detail): get_texts() and the row's words keep the plain rule", (
			panel.get_texts()[5].contains(plain) and text.get_plain_text().contains(plain)
	), panel.get_texts()[5].replace("\n", " / "))
	rig.h.controller.step_back()


# Down by pad or key focuses the weapon row after the grid, its column holding the rule's keywords.
func _test_focus(rig: Rig, unit_id: String, is_pad: bool) -> void:
	var tag: String = "rule keywords (detail, %s)" % ["pad" if is_pad else "keyboard"]
	var panel: UnitDetailPanel = _open(rig, unit_id)
	if panel == null:
		return
	# The first down lands on the effective grid, the second on the weapon row.
	for _i: int in 2:
		if is_pad:
			_press_pad(PAD_DOWN)
		else:
			_press_key(KEY_DOWN)
	var weapon: Control = panel.get_node(^"%WeaponRow") as Control
	var focused: Control = _root.get_viewport().gui_get_focus_owner()
	var text: EffectText = _weapon_text(panel)
	var shown: PackedStringArray = _shown_ids(text)
	var missing: PackedStringArray = []
	for id: String in _rule_ids(panel.get_view().weapon):
		if not shown.has(id):
			missing.append(id)
	_check.call(tag + ": down focuses the weapon row, its column holding the rule's keywords", (
			focused == weapon and shown == text.get_keyword_ids() and missing.is_empty()
	), "focus %s; shows %s; missing %s" % [focused, shown, missing])
	panel.get_close_button().grab_focus()
	rig.h.controller.step_back()


# A hover on the rule's name shows its own tooltip; the weapon row's column fits 720 tall.
func _test_hover_and_fit(rig: Rig, unit_id: String) -> void:
	var panel: UnitDetailPanel = _open(rig, unit_id)
	if panel == null:
		return
	var text: EffectText = _weapon_text(panel)
	var id: String = EffectTerms.KEYWORD_IDS.get(panel.get_view().weapon.rule_name, "")
	text.meta_hover_started.emit(id)
	var on_hover: PackedStringArray = _shown_ids(text)
	text.meta_hover_ended.emit(id)
	_check.call("rule keywords (detail, mouse): a hover on the rule's name shows its own", (
			not id.is_empty() and on_hover == PackedStringArray([id])
			and _shown_ids(text).is_empty()
	), "%s shows %s" % [id, on_hover])
	text.show_all_keywords()
	var column: Vector2 = text.get_tooltip_column().get_combined_minimum_size()
	text.hide_tooltips()
	_check.call("rule keywords (detail, fit): the weapon row's column fits 720 tall", (
			column.y > 0.0 and column.y <= SCREEN.y and column.x < SCREEN.x
	), str(column))
	rig.h.controller.step_back()


# Opens unit_id's detail from IDLE with Close focused; null, with a failed check, when it can't.
func _open(rig: Rig, unit_id: String) -> UnitDetailPanel:
	rig.h.controller.move_cursor(rig.h.session.state.tile_of(unit_id))
	rig.h.controller.request_unit_detail()
	var problem: String = _open_problem(rig, unit_id)
	if not problem.is_empty():
		_check.call("rule keywords (detail): the detail opens on Close", false, problem)
		return null
	return rig.h.controller.get_detail_panel()


# The ids of line's rule's name and the rule's keywords, the name's first.
static func _rule_ids(line: UnitDetailViewModel.WeaponLine) -> PackedStringArray:
	var ids: PackedStringArray = [EffectTerms.KEYWORD_IDS.get(line.rule_name, "?")]
	for piece: PackedStringArray in EffectTerms.split_marked(
			ProfileMark.marked_rule_text(line.triangle_profile)
	):
		if not piece[0].is_empty() and not ids.has(piece[0]):
			ids.append(piece[0])
	return ids


# The first unit, player side then enemy, whose weapon in hand has a profile rule; empty for none.
static func _ruled_unit(session: CombatSession) -> String:
	for side: CombatFact.CombatSide in [PLAYER, ENEMY]:
		for unit_id: String in session.state.units_of(side):
			var held: CombatState.WeaponStats = session.state.equipped_weapon(unit_id)
			if held != null and not held.is_staff() and not ProfileMark.rule_name(
					held.profile
			).is_empty():
				return unit_id
	return ""


static func _weapon_text(panel: UnitDetailPanel) -> EffectText:
	return (panel.get_node(^"%WeaponRow") as DetailGearRow).get_effect_text()


static func _shown_ids(text: EffectText) -> PackedStringArray:
	var ids: PackedStringArray = []
	for tooltip: KeywordTooltip in text.get_shown_tooltips():
		ids.append(tooltip.keyword_id)
	return ids
