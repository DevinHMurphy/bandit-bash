# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     new_run_board_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## New Run against its board (NewRun), for tests/ui/menus/run_all.gd: the title 28 in Alegreya 800
## in text, not the accent, the line beside it 16 muted; Start run gold-filled (the accent with no
## border, bg-coloured 18 bold text, 52 tall); and the carousel with no gold frame: the focus ring,
## placed as the host places it, outlines the selected card at its own radius, never the carousel,
## and stays on it as keyboard and pad step the commander and when the cards are rebuilt under it.
## The ring's frame is run by hand. Saves nothing.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/menus"

const NEW_RUN_SCENE: String = "res://ui/screens/new_run_screen.tscn"
const RING_SCENE: PackedScene = preload("res://ui/common/focus_ring.tscn")

# The board's sizes. Units: base units.
const TITLE_SIZE: int = 28
const SUBTITLE_SIZE: int = 16
const START_SIZE: int = 18
const START_HEIGHT: float = 52.0
const CARD_RADIUS: int = 4
# The title's weight, Alegreya 800, and the button's, Source Sans 3 700.
const TITLE_WEIGHT: int = 800
const START_WEIGHT: int = 700
const ALEGREYA: String = "res://assets/fonts/alegreya/alegreya.ttf"

var _check: Callable
var _root: Window = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the screen and the ring are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	var screen: Control = (load(NEW_RUN_SCENE) as PackedScene).instantiate() as Control
	_root.add_child(screen)
	_test_header(screen)
	_test_start(screen)
	_test_carousel_frame(screen)
	_root.gui_release_focus()
	screen.free()


func _test_header(screen: Control) -> void:
	var title: Label = screen.get_node(^"%Title") as Label
	var subtitle: Label = screen.get_node(^"%Subtitle") as Label
	var font: FontVariation = title.get_theme_font(&"font") as FontVariation
	var colour: Color = title.get_theme_color(&"font_color")
	_check.call("new run board: the title is 28 in Alegreya 800, in text, not gold", (
			title.get_theme_font_size(&"font_size") == TITLE_SIZE
			and _is_weight(font, TITLE_WEIGHT)
			and font.base_font.resource_path == ALEGREYA
			and colour == UiTokens.color(UiTokens.TEXT)
			and colour != UiTokens.color(UiTokens.ACCENT)
	), "%d, %s" % [title.get_theme_font_size(&"font_size"), colour])
	_check.call("new run board: the line beside it is 16 in text_muted", (
			subtitle.get_theme_font_size(&"font_size") == SUBTITLE_SIZE
			and subtitle.get_theme_color(&"font_color") == UiTokens.color(UiTokens.TEXT_MUTED)
	))


# Start run in every state but disabled: the accent fill, no border, corners 4, bg-coloured text.
func _test_start(screen: Control) -> void:
	var picker: CommanderPicker = screen.call(&"get_picker")
	var start: Button = picker.get_confirm_button()
	var wrong: PackedStringArray = []
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		var box: StyleBoxFlat = start.get_theme_stylebox(state) as StyleBoxFlat
		if box == null:
			wrong.append("%s not flat" % [state])
		elif (
				box.bg_color != UiTokens.color(UiTokens.ACCENT)
				or not box.draw_center
				or box.border_width_left + box.border_width_top + box.border_width_right
						+ box.border_width_bottom != 0
				or box.corner_radius_top_left != CARD_RADIUS
		):
			wrong.append("%s %s" % [state, box.bg_color])
	for colour: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
		if start.get_theme_color(colour) != UiTokens.color(UiTokens.BG):
			wrong.append(String(colour))
	var font: FontVariation = start.get_theme_font(&"font") as FontVariation
	_check.call("new run board: Start run gold-filled, bg-coloured 18 bold text, 52 tall", (
			wrong.is_empty()
			and start.theme_type_variation == &"AccentFillButton"
			and start.get_theme_font_size(&"font_size") == START_SIZE
			and _is_weight(font, START_WEIGHT)
			and start.get_combined_minimum_size().y >= START_HEIGHT
	), "; ".join(wrong))


# The ring on the selected card, at the card's radius, by keyboard and pad and through a rebuild.
func _test_carousel_frame(screen: Control) -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 100
	_root.add_child(layer)
	var ring: FocusRing = RING_SCENE.instantiate() as FocusRing
	layer.add_child(ring)
	var picker: CommanderPicker = screen.call(&"get_picker")
	var carousel: CommanderCarousel = picker.get_carousel()
	picker.focus_carousel()
	_ring_frame(ring)
	var opened: bool = _on_selected_card(ring, carousel)
	var box: StyleBoxFlat = ring.get(&"_box") as StyleBoxFlat
	var corners: bool = box != null and box.corner_radius_top_left == CARD_RADIUS
	_check.call("new run board: no gold frame on the carousel; the ring is on the selected card", (
			carousel.has_focus() and opened and corners
	), _where(ring, carousel))
	_press_key(KEY_RIGHT)
	_ring_frame(ring)
	var by_key: bool = _on_selected_card(ring, carousel)
	_press_pad(JOY_BUTTON_DPAD_LEFT)
	_ring_frame(ring)
	var by_pad: bool = _on_selected_card(ring, carousel)
	_check.call("new run board: keyboard and pad steps keep the ring on the selected card", (
			by_key and by_pad and carousel.has_focus()
	), _where(ring, carousel))
	var old_card: Control = carousel.get_focus_outline_control()
	var faction: String = CampaignService.DEFAULT_FACTION_ID
	picker.show_model(CommanderSelectModel.build(faction), picker.get_selected_type_id())
	_ring_frame(ring)
	_check.call("new run board: cards rebuilt under the ring move it to the new selected card", (
			_on_selected_card(ring, carousel) and carousel.get_focus_outline_control() != old_card
	), _where(ring, carousel))
	layer.free()


func _on_selected_card(ring: FocusRing, carousel: CommanderCarousel) -> bool:
	var card: Control = carousel.get_focus_outline_control()
	return (
			ring.visible
			and card is CommanderCard
			and (card as CommanderCard).is_selected()
			and ring.get_target() == card
			and ring.get_target() != carousel
	)


func _where(ring: FocusRing, carousel: CommanderCarousel) -> String:
	return "ring on %s, shown %s; selected card %s" % [
		ring.get_target(), ring.visible, carousel.get_focus_outline_control(),
	]


func _is_weight(font: FontVariation, weight: int) -> bool:
	var wght: int = TextServerManager.get_primary_interface().name_to_tag("wght")
	return font != null and font.variation_opentype.get(wght, 0) == weight


func _ring_frame(ring: FocusRing) -> void:
	ring.notification(Node.NOTIFICATION_PROCESS)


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
