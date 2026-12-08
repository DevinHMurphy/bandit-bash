# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     menu_look_cases.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The menus' look as the boards draw it, for tests/ui/menus/run_all.gd: the short date in this
## year and another; Save Select's army strip from the saved type ids, the commander first and
## larger, and eight units fitting the narrowest card; the Main Menu's run card with no heirlooms
## line; the danger menu items' text on every fill they show; the unreadable card's danger "!" and
## the too-new card's accent "⇡", each readable on the card. Builds what it checks; saves nothing.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/menus"

# For its static contrast(): the WCAG ratio the theme suite measures with.
const ThemeCases = preload("res://tests/ui/theme/theme_cases.gd")

const SAVE_CARD_SCENE: String = "res://ui/screens/save_card.tscn"
const RUN_CARD_SCENE: String = "res://ui/screens/run_card.tscn"
const ARMY_STRIP_SCENE: String = "res://ui/screens/army_strip.tscn"

# The theme type of Main's Abandon Run and Abandon Multiplayer Campaign.
const DANGER_TYPE: StringName = &"MenuItemDangerButton"

# Each button style a danger item draws its text on, with the font colour it uses there.
const DANGER_STATES: Dictionary[StringName, StringName] = {
	&"normal": &"font_color",
	&"hover": &"font_hover_color",
	&"pressed": &"font_pressed_color",
	&"hover_pressed": &"font_hover_pressed_color",
	&"focus": &"font_focus_color",
}

# WCAG AA for body text.
const MIN_CONTRAST: float = 4.5

# The unopenable cards' glyph size (SaveSelectFirst), in base units.
const GLYPH_SIZE: int = 28

# The narrowest Save Select card's inside: its least width, 304, less its 20-unit margins.
const CARD_INSIDE_WIDTH: float = 264.0

# The most units an army holds.
const MAX_ARMY: int = 8

const FLOORS_CLIMBED: int = 2
const FLOOR_COUNT: int = 10
const BERSERKER: String = "berserker"
const ARCHER: String = "archer"
const FIGHTER: String = "fighter"

var _check: Callable
var _root: Window = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the cards are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_test_short_date()
	_test_army_strip()
	_test_run_card_heirlooms()
	_test_danger_contrast()
	_test_card_glyphs()


# "Dec 2" in the year of now, "Dec 2, 2025" in another; each date at local noon, so it reads the
# same in every time zone.
func _test_short_date() -> void:
	var now: int = _local_noon(2026, 12, 7)
	var this_year: String = RunSummaryText.short_date(_local_noon(2026, 6, 15), now)
	_check.call("short date: a date this year reads month and day (\"Jun 15\")", (
			this_year == "Jun 15"
	), this_year)
	var other_year: String = RunSummaryText.short_date(_local_noon(2025, 12, 2), now)
	_check.call("short date: a date in another year adds the year (\"Dec 2, 2025\")", (
			other_year == "Dec 2, 2025"
	), other_year)
	var today: String = RunSummaryText.short_date(int(Time.get_unix_time_from_system()))
	_check.call("short date: with no now given, today reads without a year", (
			not today.is_empty() and not today.contains(",")
	), today)


# The card's strip shows the saved type ids, commander first and larger; eight units fit the
# narrowest card's inside.
func _test_army_strip() -> void:
	var card: SaveCard = _add(SAVE_CARD_SCENE) as SaveCard
	var army: PackedStringArray = PackedStringArray([BERSERKER, ARCHER, FIGHTER])
	card.show_summary(_with_army(army), FLOOR_COUNT)
	var strip: ArmyStrip = card.get_army_strip()
	var sides: PackedInt32Array = strip.get_sprite_sizes()
	_check.call("army strip: the card draws the saved type ids, the commander first and larger", (
			strip.is_visible_in_tree()
			and strip.get_type_ids() == army
			and strip.get_sprite_count() == army.size()
			and sides.size() == army.size()
			and sides[0] > sides[1]
			and sides[1] == sides[2]
	), "%s; %s" % [strip.get_type_ids(), sides])
	card.show_summary(_with_army(PackedStringArray()), FLOOR_COUNT)
	_check.call("army strip: an army with no type ids draws no sprites", (
			card.get_army_strip().get_sprite_count() == 0
	))
	_remove(card)
	var wide: ArmyStrip = _add(ARMY_STRIP_SCENE) as ArmyStrip
	var eight: PackedStringArray = PackedStringArray()
	for i: int in MAX_ARMY:
		eight.append(BERSERKER if i == 0 else ARCHER)
	wide.size = Vector2(CARD_INSIDE_WIDTH, wide.size.y)
	wide.show_army(eight)
	# Lays the holder out now, as the next frame would.
	wide.notification(Container.NOTIFICATION_SORT_CHILDREN)
	var holder: Control = wide.get_node(^"%Holder")
	var row: HBoxContainer = wide.get_node(^"%Row")
	var drawn: int = row.get_theme_constant(&"separation") * (MAX_ARMY - 1)
	for side: int in wide.get_sprite_sizes():
		drawn += side
	_check.call("army strip: eight units fit the narrowest card, shrunk together", (
			wide.get_sprite_count() == MAX_ARMY
			and holder.size.x > 0.0
			and drawn <= holder.size.x
	), "%d drawn in %.0f" % [drawn, holder.size.x])
	_remove(wide)


# Main's run card shows no heirlooms line, even for a run carrying heirlooms.
func _test_run_card_heirlooms() -> void:
	var card: RunCard = _add(RUN_CARD_SCENE) as RunCard
	var summary: CampaignData.RunSummary = _filled(PackedStringArray([BERSERKER, ARCHER]))
	summary.heirloom_ids = PackedStringArray(["any_heirloom"])
	card.show_run(summary, FLOORS_CLIMBED, FLOOR_COUNT)
	var lines: PackedStringArray = _shown_text(card)
	var heirloom_lines: PackedStringArray = []
	for line: String in lines:
		if line.begins_with("Heirlooms"):
			heirloom_lines.append(line)
	_check.call("run card: a run with heirlooms shows no heirlooms line", (
			not card.get_commander_name().is_empty() and heirloom_lines.is_empty()
	), " | ".join(lines))
	_remove(card)


# Main's danger items draw danger_text, at 4.5:1 or more on each fill they show: the screen's bg
# where the style draws nothing, else the style's own fill.
func _test_danger_contrast() -> void:
	var button: Button = Button.new()
	button.theme_type_variation = DANGER_TYPE
	_root.add_child(button)
	var wrong: PackedStringArray = []
	var lowest: float = INF
	for style: StringName in DANGER_STATES:
		var text: Color = button.get_theme_color(DANGER_STATES[style])
		var flat: StyleBoxFlat = button.get_theme_stylebox(style) as StyleBoxFlat
		var fill: Color = UiTokens.color(UiTokens.BG)
		if flat != null and flat.bg_color.a > 0.0:
			fill = flat.bg_color
		var ratio: float = ThemeCases.contrast(text, fill)
		lowest = minf(lowest, ratio)
		if not text.is_equal_approx(UiTokens.color(UiTokens.DANGER_TEXT)):
			wrong.append("%s text #%s" % [style, text.to_html(false)])
		if ratio < MIN_CONTRAST:
			wrong.append("%s %.2f:1 on #%s" % [style, ratio, fill.to_html(false)])
	_check.call("danger items: danger_text at %.1f:1 or more on every fill (lowest %.2f:1)" % [
		MIN_CONTRAST, lowest,
	], wrong.is_empty(), "; ".join(wrong))
	_root.remove_child(button)
	button.free()


# An unreadable card's line under a danger_text "!", a too-new card's under an accent "⇡", each
# at 4.5:1 or more on the card's fill; an empty card shows no glyph.
func _test_card_glyphs() -> void:
	var card: SaveCard = _add(SAVE_CARD_SCENE) as SaveCard
	var glyph: Label = card.get_node(^"%Glyph")
	var fill: Color = UiTokens.color(UiTokens.PANEL)
	var expected: Dictionary[SaveFileSummary.State, Array] = {
		SaveFileSummary.State.UNREADABLE: ["!", UiTokens.DANGER_TEXT],
		SaveFileSummary.State.TOO_NEW: ["⇡", UiTokens.ACCENT],
	}
	for state: SaveFileSummary.State in expected:
		card.show_summary(_unopenable(state), FLOOR_COUNT)
		var text: String = expected[state][0]
		var token: StringName = expected[state][1]
		var colour: Color = glyph.get_theme_color(&"font_color")
		var ratio: float = ThemeCases.contrast(colour, fill)
		_check.call("save card glyphs: %s reads \"%s\" in %s, %.2f:1 on the card" % [
			SaveFileSummary.State.keys()[state], text, token, ratio,
		], (
				glyph.is_visible_in_tree()
				and glyph.text == text
				and colour.is_equal_approx(UiTokens.color(token))
				and glyph.get_theme_font_size(&"font_size") == GLYPH_SIZE
				and ratio >= MIN_CONTRAST
		), "%s #%s %d" % [
			glyph.text, colour.to_html(false), glyph.get_theme_font_size(&"font_size"),
		])
	card.show_summary(_unopenable(SaveFileSummary.State.EMPTY), FLOOR_COUNT)
	_check.call("save card glyphs: an empty card shows none", not glyph.is_visible_in_tree())
	_remove(card)


# Noon on a date in the player's time zone, as UTC seconds.
func _local_noon(year: int, month: int, day: int) -> int:
	var bias_seconds: int = (Time.get_time_zone_from_system().get("bias", 0) as int) * 60
	var noon: int = Time.get_unix_time_from_datetime_dict({
		"year": year, "month": month, "day": day, "hour": 12, "minute": 0, "second": 0,
	})
	return noon - bias_seconds


# Save 1 in a state no card opens with a summary: empty, unreadable or too new.
func _unopenable(state: SaveFileSummary.State) -> SaveFileSummary:
	var summary: SaveFileSummary = SaveFileSummary.new()
	summary.save_number = 1
	summary.state = state
	return summary


# A readable save with a solo run whose summary holds army.
func _with_army(army: PackedStringArray) -> SaveFileSummary:
	var summary: SaveFileSummary = SaveFileSummary.new()
	summary.save_number = 1
	summary.state = SaveFileSummary.State.READY
	summary.player_name = "Wren"
	summary.solo_state = SaveFileSummary.State.READY
	summary.solo_floors_climbed = FLOORS_CLIMBED
	summary.solo_last_opened = _local_noon(2026, 6, 15)
	summary.solo_summary = _filled(army)
	return summary


func _filled(army: PackedStringArray) -> CampaignData.RunSummary:
	var summary: CampaignData.RunSummary = CampaignData.RunSummary.new()
	summary.commander_type_id = BERSERKER
	summary.level = 3
	summary.gold = 138
	summary.army_type_ids = army
	summary.army_size = 6
	summary.stop = "armory"
	return summary


# The text of every label shown under node, depth first.
func _shown_text(node: Node) -> PackedStringArray:
	var lines: PackedStringArray = []
	for child: Node in node.get_children():
		var label: Label = child as Label
		if label != null and label.is_visible_in_tree() and not label.text.is_empty():
			lines.append(label.text)
		lines.append_array(_shown_text(child))
	return lines


func _add(path: String) -> Control:
	var scene: PackedScene = load(path) as PackedScene
	var node: Control = scene.instantiate() as Control
	_root.add_child(node)
	return node


func _remove(node: Node) -> void:
	_root.remove_child(node)
	node.free()
