# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     rule_keywords_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 8, 2026
# ==============================================================================

extends "res://tests/ui/battle/key/board_key_cases.gd"
## The profile rules' keywords (docs/design/keywords.md) in the board key and the board's mark
## tooltip, for the ui/display suite: every rule text's markup sound, no keyword in it unmarked,
## its words as before; each key row marking its rule's name and the rule's keywords; the rows
## with keywords, then Back, as the key's focus stops; by keyboard and by pad events from the
## InputMap, up from Back stepping through those rows, each showing its own keywords and no other
## row any, stopping at the top, down back to Back with none, left and right staying put, and
## accept on a row going back as Back does; mouse focus on a row showing none while a hover still
## shows its keyword; the key and its columns within 1280x720; and a mark's tooltip marking the
## rule's keywords and showing their tooltips beside it. The menu and drivers are
## board_key_cases.gd's.

const LAYER_SCENE: PackedScene = preload("res://ui/battle/unit/unit_info_layer.tscn")
const MARK_SCENE: PackedScene = preload("res://ui/battle/unit/profile_mark.tscn")

# The profiles with a rule, as the key's first rows list them.
const RULED: Array[WeaponProfile.Profile] = [
	WeaponProfile.Profile.POWER, WeaponProfile.Profile.BALANCE, WeaponProfile.Profile.NIMBLE,
]

# Each ruled profile's keywords in the rule as the key and the detail show it: its name first.
const RULE_IDS: Dictionary[int, Array] = {
	WeaponProfile.Profile.POWER: ["smash", "block", "armor"],
	WeaponProfile.Profile.BALANCE: ["steadfast", "stance"],
	WeaponProfile.Profile.NIMBLE: ["slip", "stance", "hp"],
}

# The rules' words, as profiles-and-defense.md words them and CR3 showed them.
const RULE_WORDS: Dictionary[int, String] = {
	WeaponProfile.Profile.POWER: "Block and armor count half against this unit's hits.",
	WeaponProfile.Profile.BALANCE: "This unit loses at most 1 Stance per exchange.",
	WeaponProfile.Profile.NIMBLE: (
			"This unit's hit costs the target 1 Stance even when it doesn't reach HP. "
			+ "Once per exchange."
	),
}

# The screen the fit is measured on, the project's window. Units: pixels.
const SCREEN: Vector2 = Vector2(1280.0, 720.0)

# How each keyword is found unmarked in a plain stretch, as tests/content/keyword_cases.gd finds
# one: the lower-case terms in any case.
const LOOSE_PATTERNS: Dictionary[String, String] = {
	"armor": "\\b[Aa]rmor\\b",
	"damage": "\\b[Dd]amage\\b",
	"heal": "\\b[Hh]eal(s|ed|ing)?\\b",
	"Darkness": "\\b[Dd]arkness\\b",
}


## Runs every case.
func run() -> void:
	_test_rule_texts()
	_test_key_marks()
	for is_pad: bool in [false, true]:
		_test_key_focus(is_pad)
	_test_key_mouse()
	_test_key_fit()
	_test_mark_tooltip()


# Every rule text and key row: sound markup, no keyword unmarked, the words as before.
func _test_rule_texts() -> void:
	var key: BoardKey = KEY_SCENE.instantiate()
	_root.add_child(key)
	var texts: PackedStringArray = [ProfileMark.NO_RULE_TEXT]
	for profile: int in ProfileMark.RULE_TEXTS:
		texts.append(ProfileMark.RULE_TEXTS[profile])
	for row: BoardKeyRow in key.get_rows():
		texts.append(row.get_effect_text().marked_text)
	var broken: PackedStringArray = []
	var unmarked: PackedStringArray = []
	for text: String in texts:
		for problem: String in EffectTerms.markup_problems(text):
			broken.append("%s (%s)" % [text, problem])
		for keyword: String in _unmarked_keywords(text):
			unmarked.append("%s (%s)" % [text, keyword])
	_check.call("rule keywords: every rule text and key row passes markup_problems()", (
			texts.size() == 8 and broken.is_empty()
	), "%d texts; %s" % [texts.size(), "; ".join(broken)])
	_check.call("rule keywords: no keyword in a rule text or key row is left unmarked", (
			unmarked.is_empty()
	), "; ".join(unmarked))
	var words: PackedStringArray = []
	for profile: WeaponProfile.Profile in RULED:
		if ProfileMark.rule_text(profile) != RULE_WORDS[profile]:
			words.append(ProfileMark.rule_text(profile))
	_check.call("rule keywords: each rule's words stay as worded; None's plain", (
			words.is_empty()
			and ProfileMark.rule_text(WeaponProfile.Profile.NONE) == ProfileMark.NO_RULE_TEXT
			and ProfileMark.marked_rule_text(WeaponProfile.Profile.NONE) == ProfileMark.NO_RULE_TEXT
	), " / ".join(words))
	key.free()


# Each ruled row marks its rule's name and the rule's keywords; the rest mark none.
func _test_key_marks() -> void:
	var key: BoardKey = KEY_SCENE.instantiate()
	_root.add_child(key)
	var rows: Array[BoardKeyRow] = key.get_rows()
	var wrong: PackedStringArray = []
	for index: int in rows.size():
		var expected: PackedStringArray = []
		if index < RULED.size():
			expected = PackedStringArray(RULE_IDS[RULED[index]])
		var ids: PackedStringArray = rows[index].get_effect_text().get_keyword_ids()
		if ids != expected:
			wrong.append("row %d: %s, not %s" % [index, ids, expected])
	_check.call("rule keywords (key): each rule row marks its name and the rule's keywords", (
			rows.size() == 4 and wrong.is_empty()
	), "; ".join(wrong))
	var stops: Array[Control] = key.get_focus_stops()
	var expected_stops: Array[Control] = []
	for index: int in mini(RULED.size(), rows.size()):
		expected_stops.append(rows[index])
	expected_stops.append(key.get_back_button())
	_check.call("rule keywords (key): its focus stops are the rule rows, then Back", (
			stops == expected_stops and _focus_stops(key) == expected_stops
	), "stops %s; focusable %s" % [stops, _focus_stops(key)])
	key.free()


# By keys or pad: up from Back steps the rule rows bottom to top, each showing its own keywords;
# the top stops; left and right stay; down returns to Back with none; accept on a row goes back.
func _test_key_focus(is_pad: bool) -> void:
	var tag: String = "rule keywords (key, %s)" % ["pad" if is_pad else "keyboard"]
	var menu: CanvasLayer = _menu(KEY_SCENE)
	menu.call(&"open")
	menu.call(&"open_board_key")
	var viewport: Viewport = _root.get_viewport()
	var key: BoardKey = menu.call(&"get_board_key")
	var back: Button = key.get_back_button()
	var rows: Array[BoardKeyRow] = key.get_rows()
	var problems: PackedStringArray = []
	for step: int in RULED.size():
		_press(&"ui_up", is_pad)
		var row: BoardKeyRow = rows[RULED.size() - 1 - step]
		var focused: Control = viewport.gui_get_focus_owner()
		if focused != row:
			problems.append("up %d focused %s" % [step + 1, focused])
			continue
		var shown: PackedStringArray = _shown_ids(row.get_effect_text())
		if shown != row.get_effect_text().get_keyword_ids() or shown.is_empty():
			problems.append("%d shows %s" % [step, shown])
		var others: PackedStringArray = _rows_showing(rows, row)
		if not others.is_empty():
			problems.append("with row %d focused, %s show" % [step, others])
	_check.call(tag + ": up from Back focuses each rule row, showing its own keywords", (
			problems.is_empty()
	), "; ".join(problems))
	var stayed: PackedStringArray = []
	for move: StringName in [&"ui_up", &"ui_left", &"ui_right"]:
		_press(move, is_pad)
		if viewport.gui_get_focus_owner() != rows[0]:
			stayed.append("%s to %s" % [move, viewport.gui_get_focus_owner()])
			rows[0].grab_focus()
	_check.call(tag + ": up at the top row, left and right keep focus there", (
			stayed.is_empty()
	), "; ".join(stayed))
	for _step: int in RULED.size():
		_press(&"ui_down", is_pad)
	var at_back: bool = viewport.gui_get_focus_owner() == back
	_press(&"ui_down", is_pad)
	_check.call(tag + ": down steps back to Back, none showing, and stops there", (
			at_back and viewport.gui_get_focus_owner() == back
			and _rows_showing(rows, null).is_empty()
	), "focus %s; showing %s" % [viewport.gui_get_focus_owner(), _rows_showing(rows, null)])
	_press(&"ui_up", is_pad)
	var on_row: bool = viewport.gui_get_focus_owner() == rows[RULED.size() - 1]
	_press(&"ui_accept", is_pad)
	var button: Button = menu.get_node(^"%BoardKeyButton") as Button
	_check.call(tag + ": accept on a row goes back as Back does, its keywords hidden", (
			on_row and not menu.call(&"is_board_key_open")
			and viewport.gui_get_focus_owner() == button
			and _rows_showing(rows, null).is_empty()
	), "on a row %s; focus %s" % [on_row, viewport.gui_get_focus_owner()])
	menu.call(&"close")
	menu.free()


# Mouse focus (hidden) on a rule row shows none; hovering a keyword shows its own.
func _test_key_mouse() -> void:
	var menu: CanvasLayer = _menu(KEY_SCENE)
	menu.call(&"open")
	menu.call(&"open_board_key")
	var key: BoardKey = menu.call(&"get_board_key")
	var row: BoardKeyRow = key.get_rows()[0]
	var text: EffectText = row.get_effect_text()
	row.grab_focus(true)
	var on_focus: PackedStringArray = _shown_ids(text)
	var hovered: PackedStringArray = []
	for id: String in text.get_keyword_ids():
		text.meta_hover_started.emit(id)
		hovered.append(",".join(_shown_ids(text)))
		text.meta_hover_ended.emit(id)
	_check.call("rule keywords (key, mouse): mouse focus shows none; each hover shows its own", (
			on_focus.is_empty()
			and hovered == text.get_keyword_ids()
			and _shown_ids(text).is_empty()
	), "on focus %s, hovers %s" % [on_focus, hovered])
	menu.call(&"close")
	menu.free()


# At 1280x720 the menu's panel with the key fits the screen, and each rule row's keyword column
# fits beside the key.
func _test_key_fit() -> void:
	var menu: CanvasLayer = _menu(KEY_SCENE)
	menu.call(&"open")
	menu.call(&"open_board_key")
	var key: BoardKey = menu.call(&"get_board_key")
	var panel: Vector2 = (menu.get_node(^"%Panel") as Control).get_combined_minimum_size()
	var widest_column: Vector2 = Vector2.ZERO
	for row: BoardKeyRow in key.get_rows():
		if row.focus_mode == Control.FOCUS_NONE:
			continue
		var text: EffectText = row.get_effect_text()
		text.show_all_keywords()
		var column: Vector2 = text.get_tooltip_column().get_combined_minimum_size()
		widest_column = Vector2(
				maxf(widest_column.x, column.x), maxf(widest_column.y, column.y)
		)
		text.hide_tooltips()
	_check.call("rule keywords (key, fit): the panel and a column beside it fit 1280x720", (
			panel.y <= SCREEN.y and panel.x + widest_column.x <= SCREEN.x
			and widest_column.y <= SCREEN.y and widest_column.x > 0.0
	), "panel %s, column %s" % [panel, widest_column])
	menu.call(&"close")
	menu.free()


# A mark's tooltip marks its rule's keywords and shows their tooltips beside it; None, which has
# no icon, has no tooltip.
func _test_mark_tooltip() -> void:
	var layer: UnitInfoLayer = LAYER_SCENE.instantiate()
	_root.add_child(layer)
	var mark: ProfileMark = MARK_SCENE.instantiate()
	layer.add_child(mark)
	var wrong: PackedStringArray = []
	var tallest: float = 0.0
	for profile: WeaponProfile.Profile in RULED:
		mark.show_mark(CombatFact.CombatSide.ENEMY, profile)
		layer.point_at_mark(mark)
		var body: EffectText = layer.get_tip().get_body()
		var expected: PackedStringArray = PackedStringArray(RULE_IDS[profile].slice(1))
		if body.marked_text != ProfileMark.marked_rule_text(profile):
			wrong.append("%d marks '%s'" % [profile, body.marked_text])
		if _shown_ids(body) != expected:
			wrong.append("%d shows %s, not %s" % [profile, _shown_ids(body), expected])
		tallest = maxf(tallest, body.get_tooltip_column().get_combined_minimum_size().y)
	mark.show_mark(CombatFact.CombatSide.ENEMY, WeaponProfile.Profile.NONE)
	layer.point_at_mark(mark)
	var is_none_hidden: bool = not layer.get_tip().visible
	_check.call("rule keywords (mark tooltip): the rule's keywords marked, their tooltips beside", (
			wrong.is_empty() and is_none_hidden
	), "%s; None's tip shown %s" % ["; ".join(wrong), not is_none_hidden])
	_check.call("rule keywords (mark tooltip, fit): the keyword column fits 720 tall", (
			tallest > 0.0 and tallest <= SCREEN.y
	), "tallest %.1f" % [tallest])
	layer.point_at_mark(null)
	layer.free()


# The keywords text writes outside its tags: each found as keywords.md counts it.
static func _unmarked_keywords(text: String) -> PackedStringArray:
	var outside: PackedStringArray = []
	for piece: PackedStringArray in EffectTerms.split_marked(text):
		if piece[0].is_empty():
			outside.append(piece[1])
	var rest: String = " | ".join(outside)
	var found: PackedStringArray = []
	for keyword: String in EffectTerms.KEYWORDS:
		var pattern: String = LOOSE_PATTERNS.get(keyword, "\\b%s\\b" % [keyword])
		if RegEx.create_from_string(pattern).search(rest) != null:
			found.append(keyword)
	return found


# The indices of rows (but skip) whose text shows any tooltip.
static func _rows_showing(rows: Array[BoardKeyRow], skip: BoardKeyRow) -> PackedStringArray:
	var showing: PackedStringArray = []
	for index: int in rows.size():
		var shown: Array[KeywordTooltip] = rows[index].get_effect_text().get_shown_tooltips()
		if rows[index] != skip and not shown.is_empty():
			showing.append(str(index))
	return showing


static func _shown_ids(text: EffectText) -> PackedStringArray:
	var ids: PackedStringArray = []
	for tooltip: KeywordTooltip in text.get_shown_tooltips():
		ids.append(tooltip.keyword_id)
	return ids
