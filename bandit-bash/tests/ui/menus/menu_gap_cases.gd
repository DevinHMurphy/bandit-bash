# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     menu_gap_cases.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The menus' last gaps to the boards, for tests/ui/menus/run_all.gd: the [DashedBorder]'s colour,
## dashes and gaps, and its line on its parent's edge as the parent resizes, in a container too;
## Save Select's cards at radius 6; the empty card's dashed edge and 18-unit "Empty"; the
## [MenuAlert] showing and hiding with its text, on Main as its error line; the eyebrows' letter
## spacing; [StatTile]'s value and suffix on New Run's stat line and Main's run card; every colour
## readable on its fill; the battle theme mirroring the new types. Builds what it checks; saves
## nothing.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/menus"

# For its static contrast(): the WCAG ratio the theme suite measures with.
const ThemeCases = preload("res://tests/ui/theme/theme_cases.gd")

const DASHED_BORDER_SCENE: String = "res://ui/common/dashed_border.tscn"
const SAVE_CARD_SCENE: String = "res://ui/screens/save_card.tscn"
const ALERT_SCENE: String = "res://ui/screens/menu_alert.tscn"
const MAIN_MENU_SCENE: String = "res://ui/screens/main_menu.tscn"
const RUN_CARD_SCENE: String = "res://ui/screens/run_card.tscn"
const STAT_LINE_SCENE: String = "res://ui/run_setup/commander_stat_line.tscn"
const COMMANDER_DETAIL_SCENE: String = "res://ui/run_setup/commander_detail.tscn"
const GAME_THEME: String = "res://ui/theme/game_theme.tres"
const BATTLE_THEME: String = "res://ui/theme/battle_theme.tres"

# The theme types this step adds, mirrored in the battle theme.
const NEW_TYPES: Array[StringName] = [
	&"MenuCardButton", &"EmptyCardPanel", &"EmptyCardLabel", &"AlertPanel", &"AlertGlyphLabel",
	&"MutedEyebrowLabel", &"StatValueLabel", &"BigNumberAccentLabel", &"StatSuffixLabel",
]

# The button styles a card draws.
const CARD_STYLES: Array[StringName] = [
	&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled",
]

# The boards' measures, in base units: the save cards' radius (SaveSelect), the dashes
# (SaveSelect's empty card), "Empty" (18), the alert's edge (MainLoadError), the eyebrows' spacing
# (0.14em at 14), the stat values and suffix (NewRun 24; Main 28 and 16).
const CARD_RADIUS: int = 6
const DASH: float = 3.0
const GAP: float = 2.0
const LINE_WIDTH: float = 1.0
const EMPTY_SIZE: int = 18
const ALERT_EDGE: int = 3
const ALERT_FILL_ALPHA: float = 0.12
const EYEBROW_SPACING: int = 2
const EYEBROW_SIZE: int = 14
const STAT_VALUE_SIZE: int = 24
const BIG_VALUE_SIZE: int = 28
const SUFFIX_SIZE: int = 16
const BODY_SIZE: int = 16
const BOLD_WEIGHT: int = 700

# A parent for the border, then that parent grown; and a container's margin around it.
const PARENT_SIZE: Vector2 = Vector2(200.0, 100.0)
const GROWN_SIZE: Vector2 = Vector2(304.0, 330.0)
const PANEL_MARGIN: float = 20.0

# WCAG AA for body text.
const MIN_CONTRAST: float = 4.5

const FLOORS_CLIMBED: int = 2
const FLOOR_COUNT: int = 10
const BERSERKER: String = "berserker"
const ARCHER: String = "archer"

var _check: Callable
var _root: Window = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the controls are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_test_border_settings()
	_test_border_follows_parent()
	_test_card_radius()
	_test_empty_card()
	_test_alert()
	_test_eyebrows()
	_test_stat_tiles()
	_test_mirror()


# The border's defaults are the board's (border colour, 3 on, 2 off, 1 wide, radius 6), and its
# dashes keep them: each side starts on a dash, every dash is 3 but a side's last, every next one
# 5 on.
func _test_border_settings() -> void:
	var parent: Control = _plain_parent(PARENT_SIZE)
	var border: DashedBorder = _border_in(parent)
	var defaults: bool = (
			border.color_token == UiTokens.BORDER
			and is_equal_approx(border.dash, DASH)
			and is_equal_approx(border.gap, GAP)
			and is_equal_approx(border.line_width, LINE_WIDTH)
			and border.corner_radius == CARD_RADIUS
			and border.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and border.focus_mode == Control.FOCUS_NONE
	)
	_check.call("dashed border: the board's colour, 3 on and 2 off, 1 wide, radius 6, no input", (
			defaults
	), "%s %.1f %.1f %.1f %d" % [
		border.color_token, border.dash, border.gap, border.line_width, border.corner_radius,
	])
	var segments: PackedVector2Array = border.get_dash_segments()
	var wrong: PackedStringArray = []
	var top_y: float = segments[0].y if not segments.is_empty() else -1.0
	var top_starts: Array[float] = []
	for i: int in range(0, segments.size(), 2):
		var length: float = segments[i].distance_to(segments[i + 1])
		if length > DASH + 0.001:
			wrong.append("a dash %.2f long" % [length])
		if is_equal_approx(segments[i].y, top_y) and is_equal_approx(segments[i + 1].y, top_y):
			top_starts.append(segments[i].x)
	for i: int in range(1, top_starts.size()):
		if not is_equal_approx(top_starts[i] - top_starts[i - 1], DASH + GAP):
			wrong.append("top dashes %.2f apart" % [top_starts[i] - top_starts[i - 1]])
	var line_edge: float = LINE_WIDTH * 0.5
	_check.call("dashed border: no dash past 3, the top's every 5, on the half-unit line", (
			wrong.is_empty()
			and top_starts.size() > 10
			and is_equal_approx(top_y, line_edge)
			and is_equal_approx(top_starts[0], float(CARD_RADIUS))
	), "; ".join(wrong))
	border.dash = 0.0
	_check.call("dashed border: a 0 dash draws nothing", border.get_dash_segments().is_empty())
	_remove(parent)


# The line runs on its parent's edge, the parent resized, under a plain parent (anchored) and a
# PanelContainer (which fits the border inside its margins).
func _test_border_follows_parent() -> void:
	var parent: Control = _plain_parent(PARENT_SIZE)
	var border: DashedBorder = _border_in(parent)
	var first: Rect2 = _outline_in_parent(border)
	parent.size = GROWN_SIZE
	var grown: Rect2 = _outline_in_parent(border)
	_check.call("dashed border: on a plain parent it fills it, and follows it as it grows", (
			first.is_equal_approx(Rect2(Vector2.ZERO, PARENT_SIZE))
			and grown.is_equal_approx(Rect2(Vector2.ZERO, GROWN_SIZE))
			and border.size.is_equal_approx(GROWN_SIZE)
	), "%s; %s" % [first, grown])
	_remove(parent)
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"EmptyCardPanel"
	_root.add_child(panel)
	var in_panel: DashedBorder = _border_in(panel)
	panel.size = GROWN_SIZE
	panel.notification(Container.NOTIFICATION_SORT_CHILDREN)
	var outline: Rect2 = _outline_in_parent(in_panel)
	_check.call("dashed border: in a container it still runs on the parent's edge, not inside", (
			outline.is_equal_approx(Rect2(Vector2.ZERO, GROWN_SIZE))
			and is_equal_approx(in_panel.position.x, PANEL_MARGIN)
	), "%s at %s" % [outline, in_panel.position])
	_remove(panel)


# The card's own button is drawn at radius 6 through its theme type, in every state.
func _test_card_radius() -> void:
	var card: SaveCard = _add(SAVE_CARD_SCENE) as SaveCard
	var button: Button = card.get_node(^"%CardButton")
	var wrong: PackedStringArray = []
	for style: StringName in CARD_STYLES:
		var box: StyleBoxFlat = button.get_theme_stylebox(style) as StyleBoxFlat
		if box == null:
			wrong.append("%s none" % [style])
			continue
		for corner: Corner in [
			CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT, CORNER_BOTTOM_LEFT,
		]:
			if box.get_corner_radius(corner) != CARD_RADIUS:
				wrong.append("%s %d" % [style, box.get_corner_radius(corner)])
				break
	var normal: StyleBoxFlat = button.get_theme_stylebox(&"normal") as StyleBoxFlat
	_check.call("save card: the card is MenuCardButton, radius 6 in all %d styles" % [
		CARD_STYLES.size(),
	], (
			button.theme_type_variation == &"MenuCardButton"
			and not button.has_theme_stylebox_override(&"normal")
			and wrong.is_empty()
			and normal != null
			and normal.bg_color == UiTokens.color(UiTokens.PANEL)
			and normal.border_color == UiTokens.color(UiTokens.BORDER)
	), "; ".join(wrong))
	_remove(card)


# Empty: a borderless panel inside the dashed edge, "Empty" 18 in text_muted; unreadable: the
# solid card, no dashes.
func _test_empty_card() -> void:
	var card: SaveCard = _add(SAVE_CARD_SCENE) as SaveCard
	var panel: PanelContainer = card.get_node(^"%InfoPanel")
	var dashes: DashedBorder = card.get_node(^"%Dashes")
	var line: Label = card.get_node(^"%InfoText")
	card.show_summary(_unopenable(SaveFileSummary.State.EMPTY), FLOOR_COUNT)
	var box: StyleBoxFlat = panel.get_theme_stylebox(&"panel") as StyleBoxFlat
	var muted: Color = UiTokens.color(UiTokens.TEXT_MUTED)
	var fill: Color = UiTokens.color(UiTokens.PANEL)
	var colour: Color = line.get_theme_color(&"font_color")
	var ratio: float = ThemeCases.contrast(colour, fill)
	_check.call("empty card: a dashed edge round a borderless panel, radius 6, as drawn", (
			dashes.is_visible_in_tree()
			and box != null
			and box.border_width_left == 0 and box.border_width_top == 0
			and box.bg_color == fill
			and box.get_corner_radius(CORNER_TOP_LEFT) == CARD_RADIUS
			and dashes.corner_radius == CARD_RADIUS
	))
	_check.call("empty card: \"Empty\" is 18 in text_muted, %.2f:1 on the card" % [ratio], (
			line.text == "Empty"
			and line.get_theme_font_size(&"font_size") == EMPTY_SIZE
			and colour == muted
			and ratio >= MIN_CONTRAST
	), "%s %d #%s" % [line.text, line.get_theme_font_size(&"font_size"), colour.to_html(false)])
	card.show_summary(_unopenable(SaveFileSummary.State.UNREADABLE), FLOOR_COUNT)
	var solid: StyleBoxFlat = panel.get_theme_stylebox(&"panel") as StyleBoxFlat
	_check.call("empty card: an unreadable card is solid, its line in body text, no dashes", (
			not dashes.is_visible_in_tree()
			and solid != null and solid.border_width_left == 1
			and line.get_theme_font_size(&"font_size") == BODY_SIZE
	))
	_remove(card)


# The alert: hidden until it has text; a 3-unit danger left edge on danger at 12%; a danger_text
# "!" and text, both readable on the fill over bg. Main's error line is one.
func _test_alert() -> void:
	var alert: MenuAlert = _add(ALERT_SCENE) as MenuAlert
	var shown_empty: bool = alert.visible
	alert.text = "Couldn't load the run (File corrupt). You can abandon it."
	var shown: bool = alert.visible
	alert.text = ""
	_check.call("alert: hidden while empty, shown with its text, hidden again when cleared", (
			not shown_empty and shown and not alert.visible
	))
	var box: StyleBoxFlat = alert.get_theme_stylebox(&"panel") as StyleBoxFlat
	var danger: Color = UiTokens.color(UiTokens.DANGER)
	var under: Color = UiTokens.color(UiTokens.BG).blend(box.bg_color) if box != null else Color()
	var glyph: Label = alert.get_node(^"Row/Glyph")
	var text: Label = alert.get_node(^"%Text")
	var glyph_colour: Color = glyph.get_theme_color(&"font_color")
	var text_colour: Color = text.get_theme_color(&"font_color")
	var glyph_ratio: float = ThemeCases.contrast(glyph_colour, under)
	var text_ratio: float = ThemeCases.contrast(text_colour, under)
	_check.call("alert: a 3-unit danger edge on danger at 12%, from the tokens", (
			box != null
			and box.border_width_left == ALERT_EDGE
			and box.border_width_top == 0 and box.border_width_right == 0
			and Color(box.border_color, 1.0) == danger
			and Color(box.bg_color, 1.0) == danger
			and is_equal_approx(box.bg_color.a, ALERT_FILL_ALPHA)
	))
	_check.call("alert: \"!\" in danger_text (%.2f:1), the line in text (%.2f:1), 16 each" % [
		glyph_ratio, text_ratio,
	], (
			glyph.text == "!"
			and glyph_colour == UiTokens.color(UiTokens.DANGER_TEXT)
			and text_colour == UiTokens.color(UiTokens.TEXT)
			and glyph.get_theme_font_size(&"font_size") == BODY_SIZE
			and text.get_theme_font_size(&"font_size") == BODY_SIZE
			and glyph_ratio >= MIN_CONTRAST and text_ratio >= MIN_CONTRAST
	))
	_remove(alert)
	var main: Node = (load(MAIN_MENU_SCENE) as PackedScene).instantiate()
	var error: Node = main.get_node(^"%Error")
	_check.call("alert: Main's error line is the alert, hidden until an error", (
			error is MenuAlert and not (error as MenuAlert).visible
	), error.get_class())
	main.free()


# Main's eyebrow is muted and the save cards' gold, both on the one spaced eyebrow font (2 units,
# 0.14em at 14), at 14, readable on bg.
func _test_eyebrows() -> void:
	var main: Node = (load(MAIN_MENU_SCENE) as PackedScene).instantiate()
	var main_type: StringName = (main.get_node(^"%Eyebrow") as Label).theme_type_variation
	main.free()
	var muted: Label = Label.new()
	muted.theme_type_variation = &"MutedEyebrowLabel"
	_root.add_child(muted)
	var gold: Label = Label.new()
	gold.theme_type_variation = &"EyebrowLabel"
	_root.add_child(gold)
	var muted_font: FontVariation = muted.get_theme_font(&"font") as FontVariation
	var gold_font: FontVariation = gold.get_theme_font(&"font") as FontVariation
	var colour: Color = muted.get_theme_color(&"font_color")
	var ratio: float = ThemeCases.contrast(colour, UiTokens.color(UiTokens.BG))
	_check.call("eyebrows: Main's is MutedEyebrowLabel, text_muted 14 at %.2f:1 on bg" % [ratio], (
			main_type == &"MutedEyebrowLabel"
			and colour == UiTokens.color(UiTokens.TEXT_MUTED)
			and muted.get_theme_font_size(&"font_size") == EYEBROW_SIZE
			and ratio >= MIN_CONTRAST
	), str(main_type))
	_check.call("eyebrows: both on one font spaced 2 units a glyph (0.14em at 14)", (
			muted_font != null
			and muted_font == gold_font
			and muted_font.get_spacing(TextServer.SPACING_GLYPH) == EYEBROW_SPACING
	))
	_remove(muted)
	_remove(gold)


# New Run's stat line: each value 24 bold in text, on the bordered panel, no suffix. Main's run
# card: Floor and Army 28 in text, Gold 28 in the accent, the suffix 16 in text_muted, on bg wells.
func _test_stat_tiles() -> void:
	var detail_text: String = FileAccess.get_file_as_string(COMMANDER_DETAIL_SCENE)
	var line: CommanderStatLine = _add(STAT_LINE_SCENE) as CommanderStatLine
	line.show_stats(PackedStringArray(["HP", "MGT"]), PackedInt32Array([40, 5]))
	var wrong: PackedStringArray = []
	var panel_fill: Color = UiTokens.color(UiTokens.PANEL)
	for child: Node in line.get_children():
		var tile: StatTile = child as StatTile
		if tile == null or tile.is_queued_for_deletion():
			continue
		wrong.append_array(_value_problems(
				tile, STAT_VALUE_SIZE, UiTokens.TEXT, panel_fill, "New Run %s" % [tile.label_text]
		))
		var box: StyleBoxFlat = tile.get_theme_stylebox(&"panel") as StyleBoxFlat
		if box == null or box.border_width_top != 1 or box.bg_color != panel_fill:
			wrong.append("New Run %s not a bordered panel" % [tile.label_text])
		if (tile.get_node(^"%Suffix") as Label).visible:
			wrong.append("New Run %s has a suffix" % [tile.label_text])
	_check.call("stat tiles, New Run: values 24 bold in text on the bordered panel, no suffix", (
			wrong.is_empty()
			and line.get_child_count() == 2
			and detail_text.contains(STAT_LINE_SCENE)
	), "; ".join(wrong))
	_remove(line)
	var card: RunCard = _add(RUN_CARD_SCENE) as RunCard
	card.show_run(_filled(), FLOORS_CLIMBED, FLOOR_COUNT)
	var well: Color = UiTokens.color(UiTokens.BG)
	var expected: Dictionary[StringName, StringName] = {
		&"FloorTile": UiTokens.TEXT, &"GoldTile": UiTokens.ACCENT, &"ArmyTile": UiTokens.TEXT,
	}
	wrong.clear()
	for tile_name: StringName in expected:
		var tile: StatTile = card.get_node(NodePath("%" + String(tile_name)))
		wrong.append_array(_value_problems(
				tile, BIG_VALUE_SIZE, expected[tile_name], well, "Main %s" % [tile_name]
		))
		var suffix: Label = tile.get_node(^"%Suffix")
		if tile_name == &"GoldTile":
			if suffix.visible:
				wrong.append("Main gold has a suffix")
			continue
		var suffix_colour: Color = suffix.get_theme_color(&"font_color")
		if (
				not suffix.visible
				or suffix.get_theme_font_size(&"font_size") != SUFFIX_SIZE
				or suffix_colour != UiTokens.color(UiTokens.TEXT_MUTED)
				or ThemeCases.contrast(suffix_colour, well) < MIN_CONTRAST
		):
			wrong.append("Main %s suffix %d #%s" % [
				tile_name, suffix.get_theme_font_size(&"font_size"),
				suffix_colour.to_html(false),
			])
	_check.call("stat tiles, Main: Floor and Army 28 in text, Gold in the accent, suffix 16 muted", (
			wrong.is_empty()
	), "; ".join(wrong))
	_remove(card)


# Every colour, style box and font the new types declare in the project theme, the battle theme
# declares too.
func _test_mirror() -> void:
	var game: Theme = load(GAME_THEME) as Theme
	var battle: Theme = load(BATTLE_THEME) as Theme
	var missing: PackedStringArray = []
	for type: StringName in NEW_TYPES:
		if not game.get_type_list().has(type):
			missing.append("%s not in the game theme" % [type])
			continue
		for name: StringName in game.get_color_list(type):
			if not battle.has_color(name, type):
				missing.append("%s/colors/%s" % [type, name])
		for name: StringName in game.get_stylebox_list(type):
			if not battle.has_stylebox(name, type):
				missing.append("%s/styles/%s" % [type, name])
		for name: StringName in game.get_font_list(type):
			if not battle.has_font(name, type):
				missing.append("%s/fonts/%s" % [type, name])
		if battle.get_type_variation_base(type) != game.get_type_variation_base(type):
			missing.append("%s base" % [type])
	_check.call("mirror: the battle theme declares all %d new types' looks" % [NEW_TYPES.size()], (
			missing.is_empty()
	), "; ".join(missing))


# What's wrong with a tile's value: its size, colour, bold font or contrast on fill.
func _value_problems(
		tile: StatTile, size: int, token: StringName, fill: Color, where: String
) -> PackedStringArray:
	var problems: PackedStringArray = []
	var value: Label = tile.get_node(^"%Value")
	var colour: Color = value.get_theme_color(&"font_color")
	var font: FontVariation = value.get_theme_font(&"font") as FontVariation
	var wght: int = TextServerManager.get_primary_interface().name_to_tag("wght")
	if (
			value.get_theme_font_size(&"font_size") != size
			or colour != UiTokens.color(token)
			or font == null or font.variation_opentype.get(wght, 0) != BOLD_WEIGHT
			or ThemeCases.contrast(colour, fill) < MIN_CONTRAST
	):
		problems.append("%s value %d #%s" % [
			where, value.get_theme_font_size(&"font_size"), colour.to_html(false),
		])
	return problems


# A plain Control of size under the root, for a border anchored to it.
func _plain_parent(size: Vector2) -> Control:
	var parent: Control = Control.new()
	_root.add_child(parent)
	parent.size = size
	return parent


func _border_in(parent: Control) -> DashedBorder:
	var border: DashedBorder = (load(DASHED_BORDER_SCENE) as PackedScene).instantiate()
	parent.add_child(border)
	return border


# The border's outline in its parent's space.
func _outline_in_parent(border: DashedBorder) -> Rect2:
	var outline: Rect2 = border.get_outline_rect()
	return Rect2(outline.position + border.position, outline.size)


# Save 1 in a state no card opens with a summary: empty, unreadable or too new.
func _unopenable(state: SaveFileSummary.State) -> SaveFileSummary:
	var summary: SaveFileSummary = SaveFileSummary.new()
	summary.save_number = 1
	summary.state = state
	return summary


func _filled() -> CampaignData.RunSummary:
	var summary: CampaignData.RunSummary = CampaignData.RunSummary.new()
	summary.commander_type_id = BERSERKER
	summary.level = 3
	summary.gold = 138
	summary.army_type_ids = PackedStringArray([BERSERKER, ARCHER])
	summary.army_size = 6
	summary.stop = "armory"
	return summary


func _add(path: String) -> Control:
	var scene: PackedScene = load(path) as PackedScene
	var node: Control = scene.instantiate() as Control
	_root.add_child(node)
	return node


func _remove(node: Node) -> void:
	_root.remove_child(node)
	node.free()
