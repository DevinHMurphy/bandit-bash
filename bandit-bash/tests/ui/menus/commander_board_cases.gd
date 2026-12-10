# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_board_cases.gd
# Author:
# Created:  December 9, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## The commander select against NewRun, NewRunError and LobbyCommander, for
## tests/ui/menus/run_all.gd: the hero column (portrait 240, name 40 in Alegreya 800, faction line
## 14 in capitals, spaced, in the accent, over the commander glow, inside the window); the weapon
## row (44-unit well, name 16 semibold over its muted line, the Default chip at the right, 75% on
## panel_sunken); Starting army over 120 by 96 wells; the round arrows, 64-unit cards with
## 52-unit sprites and the selected card raised with no border, by keys, pad and mouse; the error
## line, a MenuAlert 24 above the buttons at their right edge, its line up to 520, moving nothing;
## every commander fitting 1280 by 720 with the header at 32. Laid out by hand. Saves nothing.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/menus"

const NEW_RUN_SCENE: String = "res://ui/screens/new_run_screen.tscn"
const PICKER_SCENE: String = "res://ui/run_setup/commander_picker.tscn"
const ALEGREYA: String = "res://assets/fonts/alegreya/alegreya.ttf"
const SANS: String = "res://assets/fonts/source_sans_3/source_sans_3.ttf"

const FACTION: String = "mercenary"
const SERJEANT: String = "serjeant"
const IRON_VIPER: String = "iron_viper"
const BERSERKER: String = "berserker"
# The faction's commanders in its order (data/factions/mercenary.tres).
const ORDER: PackedStringArray = [SERJEANT, IRON_VIPER, BERSERKER]

# The base screen and New Run's margins above and below its column (new_run_screen.tscn).
const BASE_SIZE: Vector2 = Vector2(1280.0, 720.0)
const HEADER_TOP: int = 32
const BOTTOM_MARGIN: int = 56

# The boards' sizes. Units: base units.
const PORTRAIT_WIDTH: float = 240.0
const NAME_SIZE: int = 40
const FACTION_SIZE: int = 14
# 0.16em of the 14-unit line, as the eyebrow font's whole-unit spacing gives it.
const FACTION_SPACING: int = 2
const GLOW_SIZE: Vector2 = Vector2(520.0, 620.0)
const GLOW_ALPHA: float = 0.13
# How far the glow starts left of the hero column: the screens' 48 margin, to the window's edge.
const GLOW_LEAD: float = 48.0
const WELL_SIDE: float = 44.0
const ICON_SIDE: float = 32.0
const WEAPON_NAME_SIZE: int = 16
const LINE_SIZE: int = 14
const ROW_ALPHA: float = 0.75
const ROW_PADDING: float = 12.0
const ARMY_HEADING_SIZE: int = 16
const ARMY_WELL: Vector2 = Vector2(120.0, 96.0)
const ARROW_SIDE: float = 40.0
const ARROW_RADIUS: int = 20
const CARD_HEIGHT: float = 64.0
const CARD_SPRITE: float = 52.0
const ALERT_GAP: float = 24.0
const ALERT_LINE: float = 520.0

# Font weights: the title's Alegreya 800, headers' Alegreya 700, the weapon's name 600.
const TITLE_WEIGHT: int = 800
const HEADER_WEIGHT: int = 700
const SEMIBOLD_WEIGHT: int = 600

# WCAG AA for body text.
const MIN_CONTRAST: float = 4.5

# The error lines: NewRunError's, and one too long for a 520-unit line.
const SHORT_ERROR: String = "Couldn't start the run (Can't write file)."
const LONG_ERROR: String = (
		"Couldn't start the run (the save file could not be written, because the folder it"
		+ " lives in refused the write and the disk reported no free space left on it)."
)

# Rounding allowed on laid-out positions. Units: base units.
const NEAR: float = 0.5

var _check: Callable
var _root: Window = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the scenes are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	var screen: Control = _add_new_run()
	var picker: CommanderPicker = screen.call(&"get_picker")
	_test_hero(screen, picker)
	_test_weapon_row(picker)
	_test_army(picker)
	_test_carousel_look(screen, picker)
	_test_alert(screen, picker)
	_test_fit(screen, picker)
	_root.gui_release_focus()
	_remove(screen)
	_test_carousel_input()


func _test_hero(screen: Control, picker: CommanderPicker) -> void:
	var detail: CommanderDetail = picker.get_detail()
	var portrait: TextureRect = detail.get_portrait_rect()
	var name_label: Label = detail.get_node(^"%NameLabel") as Label
	var faction: Label = detail.get_node(^"%Weapons") as Label
	_check.call("commander board: the portrait 240 wide", (
			is_equal_approx(portrait.size.x, PORTRAIT_WIDTH)
			and is_equal_approx(portrait.custom_minimum_size.x, PORTRAIT_WIDTH)
	), str(portrait.size))
	var name_font: FontVariation = name_label.get_theme_font(&"font") as FontVariation
	_check.call("commander board: the name 40 in Alegreya 800, in text", (
			name_label.get_theme_font_size(&"font_size") == NAME_SIZE
			and _is_font(name_font, ALEGREYA, TITLE_WEIGHT)
			and name_label.get_theme_color(&"font_color") == UiTokens.color(UiTokens.TEXT)
	), "%d" % [name_label.get_theme_font_size(&"font_size")])
	var faction_font: FontVariation = faction.get_theme_font(&"font") as FontVariation
	_check.call("commander board: the faction line 14, in capitals, spaced, in the accent", (
			faction.get_theme_font_size(&"font_size") == FACTION_SIZE
			and faction.uppercase
			and faction_font != null
			and faction_font.spacing_glyph == FACTION_SPACING
			and faction.get_theme_color(&"font_color") == UiTokens.color(UiTokens.ACCENT)
			and faction.text.contains("Mercenary")
	), faction.text)
	var glow: BackgroundGlow = detail.get_glow()
	var frame: Rect2 = (detail.get_node(^"HeroFrame") as Control).get_global_rect()
	var drawn: Rect2 = glow.get_global_rect()
	_check.call("commander board: the accent glow at 13%, 520 by 620, behind the column", (
			glow.preset == BackgroundGlow.Preset.COMMANDER
			and glow.colour == UiTokens.color(UiTokens.ACCENT)
			and is_equal_approx(glow.alpha, GLOW_ALPHA)
			and glow.size.is_equal_approx(GLOW_SIZE)
			and absf(drawn.get_center().y - frame.get_center().y) < NEAR
			and absf(drawn.position.x - (frame.position.x - GLOW_LEAD)) < NEAR
			and portrait.is_greater_than(glow)
			and glow.mouse_filter == Control.MOUSE_FILTER_IGNORE
	), "%s; hero column %s" % [drawn, frame])
	_check.call("commander board: the glow inside the window", (
			Rect2(Vector2.ZERO, BASE_SIZE).grow(NEAR).encloses(drawn)
	), str(drawn))
	_check.call("commander board: New Run's header 32 from the top", (
			(screen.get_node(^"Margin") as MarginContainer).get_theme_constant(&"margin_top")
					== HEADER_TOP
	))


func _test_weapon_row(picker: CommanderPicker) -> void:
	var detail: CommanderDetail = picker.get_detail()
	var row: CommanderWeaponRow = detail.get_weapon_row()
	var weapon: WeaponDefinition = _catalog.weapon(
			_catalog.unit_type(picker.get_selected_type_id()).starting_weapon_id
	)
	var box: StyleBoxFlat = row.get_theme_stylebox(&"panel") as StyleBoxFlat
	_check.call("commander board: the weapon row at 75% on panel_sunken, a panel-coloured edge", (
			row.theme_type_variation == &"SunkenRowPanel"
			and box != null
			and box.bg_color == UiTokens.color(UiTokens.PANEL_SUNKEN)
			and box.border_width_top == 1
			and box.border_color == UiTokens.color(UiTokens.PANEL)
			and is_equal_approx(row.modulate.a, ROW_ALPHA)
	), str(row.modulate))
	var well: PanelContainer = row.get_node(^"Row/Well") as PanelContainer
	var icon: TextureRect = row.get_node(^"%Icon") as TextureRect
	var well_box: StyleBoxFlat = well.get_theme_stylebox(&"panel") as StyleBoxFlat
	_check.call("commander board: the weapon's 32-unit icon in a 44-unit bg well", (
			weapon != null
			and row.get_icon() == weapon.icon
			and well.size.is_equal_approx(Vector2(WELL_SIDE, WELL_SIDE))
			and icon.size.is_equal_approx(Vector2(ICON_SIDE, ICON_SIDE))
			and icon.get_global_rect().get_center().distance_to(
					well.get_global_rect().get_center()
			) < NEAR
			and well_box != null and well_box.bg_color == UiTokens.color(UiTokens.BG)
	), "well %s, icon %s" % [well.size, icon.size])
	var name_label: Label = row.get_node(^"%WeaponName") as Label
	var line: Label = row.get_node(^"%WeaponLine") as Label
	var name_font: FontVariation = name_label.get_theme_font(&"font") as FontVariation
	_check.call("commander board: the weapon's name 16 semibold over its line 14 muted", (
			row.get_weapon_name() == weapon.display_name
			and row.get_line() == detail.get_entry().weapon_line
			and name_label.get_theme_font_size(&"font_size") == WEAPON_NAME_SIZE
			and _is_font(name_font, SANS, SEMIBOLD_WEIGHT)
			and name_label.get_theme_color(&"font_color") == UiTokens.color(UiTokens.TEXT)
			and line.get_theme_font_size(&"font_size") == LINE_SIZE
			and line.get_theme_color(&"font_color") == UiTokens.color(UiTokens.TEXT_MUTED)
			and line.get_global_rect().position.y >= name_label.get_global_rect().end.y - NEAR
	), "'%s' / '%s'" % [row.get_weapon_name(), row.get_line()])
	var tag: Label = row.get_tag()
	var chip: StyleBoxFlat = tag.get_theme_stylebox(&"normal") as StyleBoxFlat
	_check.call("commander board: Default a chip at the row's right, its word in text", (
			tag.text == "Default"
			and tag.theme_type_variation == &"ChipLabel"
			and chip != null and chip.bg_color == UiTokens.color(UiTokens.PANEL)
			and tag.get_theme_color(&"font_color") == UiTokens.color(UiTokens.TEXT)
			and absf(tag.get_global_rect().end.x - (row.get_global_rect().end.x - ROW_PADDING))
					< NEAR
	), "%s in %s" % [tag.get_global_rect(), row.get_global_rect()])
	# The row's words at 75%: each draw blends at the row's alpha over what is under it.
	var back: Color = UiTokens.color(UiTokens.BG).lerp(UiTokens.color(UiTokens.PANEL_SUNKEN),
			ROW_ALPHA)
	var name_on: float = _contrast(back.lerp(UiTokens.color(UiTokens.TEXT), ROW_ALPHA), back)
	var line_on: float = _contrast(back.lerp(UiTokens.color(UiTokens.TEXT_MUTED), ROW_ALPHA),
			back)
	var fill: Color = back.lerp(UiTokens.color(UiTokens.PANEL), ROW_ALPHA)
	var chip_on: float = _contrast(fill.lerp(UiTokens.color(UiTokens.TEXT), ROW_ALPHA), fill)
	_check.call("commander board: the row's name, line and chip keep 4.5:1 at 75%", (
			name_on >= MIN_CONTRAST and line_on >= MIN_CONTRAST and chip_on >= MIN_CONTRAST
	), "name %.2f, line %.2f, chip %.2f" % [name_on, line_on, chip_on])


func _test_army(picker: CommanderPicker) -> void:
	var detail: CommanderDetail = picker.get_detail()
	var heading: Label = detail.get_node(^"%ArmyHeading") as Label
	var font: FontVariation = heading.get_theme_font(&"font") as FontVariation
	_check.call("commander board: Starting army 16 in Alegreya, in text_muted", (
			heading.text == "Starting army"
			and heading.get_theme_font_size(&"font_size") == ARMY_HEADING_SIZE
			and _is_font(font, ALEGREYA, HEADER_WEIGHT)
			and heading.get_theme_color(&"font_color") == UiTokens.color(UiTokens.TEXT_MUTED)
	), "%d" % [heading.get_theme_font_size(&"font_size")])
	var wrong: PackedStringArray = []
	var wells: Array[Node] = detail.get_army_row().get_children()
	for well: Node in wells:
		var panel: PanelContainer = well as PanelContainer
		var box: StyleBoxFlat = panel.get_theme_stylebox(&"panel") as StyleBoxFlat
		if (
				panel.theme_type_variation != &"UnitWellPanel"
				or not panel.size.is_equal_approx(ARMY_WELL)
				or box == null or box.bg_color != UiTokens.color(UiTokens.BG)
		):
			wrong.append("%s %s" % [panel.theme_type_variation, panel.size])
	_check.call("commander board: the army as 120 by 96 bg wells", (
			wells.size() == 3 and wrong.is_empty()
	), "; ".join(wrong))


func _test_carousel_look(screen: Control, picker: CommanderPicker) -> void:
	var carousel: CommanderCarousel = picker.get_carousel()
	var wrong: PackedStringArray = []
	for pair: Array in [[carousel.get_previous_button(), "‹"], [carousel.get_next_button(), "›"]]:
		var arrow: Button = pair[0]
		for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
			var box: StyleBoxFlat = arrow.get_theme_stylebox(state) as StyleBoxFlat
			if box == null or box.corner_radius_top_left != ARROW_RADIUS:
				wrong.append("%s %s" % [arrow.name, state])
		if (
				arrow.text != pair[1] or arrow.theme_type_variation != &"RoundButton"
				or not arrow.size.is_equal_approx(Vector2(ARROW_SIDE, ARROW_SIDE))
		):
			wrong.append("%s '%s' %s" % [arrow.name, arrow.text, arrow.size])
	_check.call("commander board: round arrows 40 across, ‹ and ›", wrong.is_empty(), (
			"; ".join(wrong)
	))
	var sizes: PackedStringArray = []
	for card: CommanderCard in carousel.get_cards():
		if (
				not is_equal_approx(card.size.y, CARD_HEIGHT)
				or not is_equal_approx(card.get_sprite_side(), CARD_SPRITE)
		):
			sizes.append("%s %s, sprite %.1f" % [card.get_type_id(), card.size,
				card.get_sprite_side()])
	_check.call("commander board: cards 64 tall with 52-unit sprites", (
			carousel.get_cards().size() == 3 and sizes.is_empty()
	), "; ".join(sizes))
	var selected: CommanderCard = carousel.get_focus_outline_control() as CommanderCard
	var side: CommanderCard = carousel.get_cards()[0]
	_check.call("commander board: the selected card raised with no border; others bordered", (
			selected != null and selected.is_selected() and not side.is_selected()
			and _is_raised_flat(selected.get_theme_stylebox(&"pressed"))
			and _is_raised_flat(selected.get_theme_stylebox(&"hover_pressed"))
			and (side.get_theme_stylebox(&"normal") as StyleBoxFlat).border_width_top == 1
	))
	_lay_out_screen(screen)


# Keys, pad and mouse step the selection; the raised card and the ring's card follow it.
func _test_carousel_input() -> void:
	var picker: CommanderPicker = (load(PICKER_SCENE) as PackedScene).instantiate()
	_root.add_child(picker)
	picker.show_model(CommanderSelectModel.build(FACTION), SERJEANT)
	picker.focus_carousel()
	_lay_out(picker)
	var carousel: CommanderCarousel = picker.get_carousel()
	_press_key(KEY_RIGHT)
	var by_key: bool = _selected_follows(carousel, IRON_VIPER)
	_press_pad(JOY_BUTTON_DPAD_LEFT)
	var by_pad: bool = _selected_follows(carousel, SERJEANT)
	_check.call("commander board (keys, pad): the raised card and the ring follow the selection", (
			by_key and by_pad and carousel.has_focus()
	), picker.get_selected_type_id())
	_click(picker, carousel.get_next_button())
	var by_arrow: bool = _selected_follows(carousel, IRON_VIPER)
	_click(picker, carousel.get_previous_button())
	var back_arrow: bool = _selected_follows(carousel, SERJEANT)
	_click(picker, carousel.get_cards()[0])
	var by_card: bool = _selected_follows(carousel, BERSERKER)
	_check.call("commander board (mouse): the arrows and a side card step; focus stays put", (
			by_arrow and back_arrow and by_card and carousel.has_focus()
	), picker.get_selected_type_id())
	_root.gui_release_focus()
	_remove(picker)


func _test_alert(screen: Control, picker: CommanderPicker) -> void:
	var alert: MenuAlert = picker.get_alert()
	var start: Button = picker.get_confirm_button()
	var bottom: Control = start.get_parent().get_parent().get_parent() as Control
	var detail_rect: Rect2 = picker.get_detail().get_global_rect()
	var bottom_rect: Rect2 = bottom.get_global_rect()
	_check.call("commander board: the error line a MenuAlert, hidden while empty", (
			alert is MenuAlert and not alert.visible and picker.get_status().is_empty()
			and is_equal_approx(alert.max_line_width, ALERT_LINE)
	))
	picker.show_status(SHORT_ERROR)
	_lay_out_screen(screen)
	var label: Label = alert.get_text_label()
	_check.call("commander board: the error 24 above the buttons, at their right edge", (
			alert.is_visible_in_tree()
			and absf(alert.get_global_rect().end.x - start.get_global_rect().end.x) < NEAR
			and absf(start.get_global_rect().position.y - alert.get_global_rect().end.y - ALERT_GAP)
					< NEAR
	), "alert %s, Start run %s" % [alert.get_global_rect(), start.get_global_rect()])
	_check.call("commander board: a short error is one snug line; nothing moves", (
			label.get_line_count() == 1
			and label.size.x < ALERT_LINE
			and bottom.get_global_rect().is_equal_approx(bottom_rect)
			and picker.get_detail().get_global_rect().is_equal_approx(detail_rect)
	), "%d lines, %.1f wide" % [label.get_line_count(), label.size.x])
	picker.show_status(LONG_ERROR)
	_lay_out_screen(screen)
	_check.call("commander board: a long error wraps at 520, still at the buttons' edge", (
			is_equal_approx(label.size.x, ALERT_LINE)
			and label.get_line_count() > 1
			and absf(alert.get_global_rect().end.x - start.get_global_rect().end.x) < NEAR
			and absf(start.get_global_rect().position.y - alert.get_global_rect().end.y - ALERT_GAP)
					< NEAR
	), "%d lines, %.1f wide, %s" % [label.get_line_count(), label.size.x,
		alert.get_global_rect()])
	picker.show_status("")
	_check.call("commander board: an empty error hides the alert", (
			not alert.visible and picker.get_status().is_empty()
	))


# Each commander's screen fits 1280 by 720: the column's least height inside the margins.
func _test_fit(screen: Control, picker: CommanderPicker) -> void:
	var column: Control = screen.get_node(^"Margin/Column") as Control
	var room: float = BASE_SIZE.y - float(HEADER_TOP) - float(BOTTOM_MARGIN)
	var over: PackedStringArray = []
	var slack: PackedStringArray = []
	for i: int in ORDER.size():
		picker.get_carousel().select(i)
		_lay_out_screen(screen)
		var needed: float = column.get_combined_minimum_size().y
		slack.append("%s %.0f" % [ORDER[i], room - needed])
		if needed > room or picker.get_global_rect().end.y > BASE_SIZE.y - BOTTOM_MARGIN + NEAR:
			over.append("%s needs %.0f of %.0f, ends at %.0f" % [ORDER[i], needed, room,
				picker.get_global_rect().end.y])
	_check.call("commander board: every commander fits 1280 by 720 with the header at 32", (
			over.is_empty()
	), "; ".join(over) if not over.is_empty() else "spare: " + ", ".join(slack))
	picker.get_carousel().select(0)


func _add_new_run() -> Control:
	var screen: Control = (load(NEW_RUN_SCENE) as PackedScene).instantiate() as Control
	_root.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	screen.size = BASE_SIZE
	_lay_out_screen(screen)
	return screen


func _remove(node: Node) -> void:
	_root.remove_child(node)
	node.free()


# Whether type_id is selected, its card the centre one, raised, focus-lit and the ring's.
func _selected_follows(carousel: CommanderCarousel, type_id: String) -> bool:
	var card: CommanderCard = carousel.get_focus_outline_control() as CommanderCard
	return (
			carousel.get_selected_type_id() == type_id
			and card != null and card.get_type_id() == type_id and card.is_selected()
			and card.has_focus_look() and card.button_pressed
			and _is_raised_flat(card.get_theme_stylebox(&"pressed"))
	)


# A flat box on panel_raised with no border: the selected card's look.
static func _is_raised_flat(style: StyleBox) -> bool:
	var box: StyleBoxFlat = style as StyleBoxFlat
	return (
			box != null
			and box.bg_color == UiTokens.color(UiTokens.PANEL_RAISED)
			and box.border_width_left + box.border_width_top + box.border_width_right
					+ box.border_width_bottom == 0
	)


static func _is_font(font: FontVariation, path: String, weight: int) -> bool:
	var wght: int = TextServerManager.get_primary_interface().name_to_tag("wght")
	return (
			font != null and font.base_font != null
			and font.base_font.resource_path == path
			and font.variation_opentype.get(wght, 0) == weight
	)


# WCAG contrast of two opaque colours.
static func _contrast(a: Color, b: Color) -> float:
	var lighter: float = maxf(_luminance(a), _luminance(b))
	var darker: float = minf(_luminance(a), _luminance(b))
	return (lighter + 0.05) / (darker + 0.05)


static func _luminance(colour: Color) -> float:
	var linear: Color = colour.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b


# Lays out the New Run screen at its size: a pass measures the labels at their widths, then the
# margin, which the first pass's zero-width measures grew, takes the screen's rect again.
func _lay_out_screen(screen: Control) -> void:
	_lay_out(screen)
	var margin: Control = screen.get_node(^"Margin") as Control
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lay_out(screen)


# Sorts the containers under node three times, parents first, as a frame's deferred sort would;
# each pass first measures every label, as drawing would, so wrapped text fits its new width.
func _lay_out(node: Node) -> void:
	for _pass: int in 3:
		for label: Node in node.find_children("*", "Label", true, false):
			(label as Label).get_minimum_size()
		for found: Node in node.find_children("*", "Container", true, false):
			found.notification(Container.NOTIFICATION_SORT_CHILDREN)


# A left click at the middle of control, laid out under top first.
func _click(top: Control, control: Control) -> void:
	_lay_out(top)
	var point: Vector2 = control.get_global_rect().get_center()
	for is_down: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.position = point
		click.global_position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = is_down
		_root.push_input(click, true)
	_lay_out(top)


# A press and release of key, by its physical position and keycode (tests/ui/ui_suite.gd).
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
