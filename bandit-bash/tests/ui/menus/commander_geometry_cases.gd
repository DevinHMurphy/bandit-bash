# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_geometry_cases.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## The commander select's geometry against NewRun and LobbyCommander, for the ui/menus suite, on
## New Run and the lobby's picker alike at 1280 by 720: the hero column 400 by 420 at (96, 110),
## its content at the bottom; the details 672 wide at x 560, 64 after it, at y 83 on both screens,
## its rows 12 apart; the arrows and cards 12 apart; the card names 16 and marks 14 at weight 600;
## the name's line 40 tall; the chooser chip 10 under the faction line, taking no room while
## hidden. Laid out by hand. Saves nothing.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/menus"

const NEW_RUN_SCENE: String = "res://ui/screens/new_run_screen.tscn"
const LOBBY_SCENE: String = "res://ui/screens/lobby_screen.tscn"
const FACTION: String = "mercenary"
const SERJEANT: String = "serjeant"

const BASE_SIZE: Vector2 = Vector2(1280.0, 720.0)

# The boards' geometry. Units: base units.
const HERO_RECT: Rect2 = Rect2(96.0, 110.0, 400.0, 420.0)
const DETAILS_X: float = 560.0
const DETAILS_WIDTH: float = 672.0
# The details' top: the board's 84, a unit higher on both screens (P24 645).
const DETAILS_TOP: float = 83.0
const DETAILS_GAP: float = 12.0
const CAROUSEL_GAP: float = 12.0
const CHIP_GAP: float = 10.0
const NAME_LINE: float = 40.0
const CARD_NAME_SIZE: int = 16
const MARK_SIZE: int = 14
const SEMIBOLD: int = 600

# Rounding allowed on laid-out positions. Units: base units.
const NEAR: float = 0.5

var _check: Callable
var _root: Window = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the screens are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	var new_run: Control = _add(NEW_RUN_SCENE)
	var picker: CommanderPicker = new_run.call(&"get_picker")
	_test_columns("new run", picker)
	_test_carousel(picker)
	_test_name(picker)
	_test_chip_hidden(picker)
	_remove(new_run)
	var lobby: Control = _add(LOBBY_SCENE)
	(lobby.get_node(^"CommanderOverlay") as Control).visible = true
	var lobby_picker: CommanderPicker = lobby.get_node(^"%CommanderPicker") as CommanderPicker
	lobby_picker.show_model(CommanderSelectModel.build(FACTION), SERJEANT)
	_lay_out_screen(lobby)
	_test_columns("lobby", lobby_picker)
	_test_chip_shown(lobby, lobby_picker)
	_remove(lobby)


func _test_columns(screen_name: String, picker: CommanderPicker) -> void:
	var detail: CommanderDetail = picker.get_detail()
	var hero: Rect2 = (detail.get_node(^"HeroFrame/Hero") as Control).get_global_rect()
	var faction: Rect2 = (detail.get_node(^"%Weapons") as Control).get_global_rect()
	_check.call("commander geometry (%s): the hero column 400 by 420 at (96, 110)" % [
		screen_name,
	], (
			hero.position.distance_to(HERO_RECT.position) < NEAR
			and hero.size.distance_to(HERO_RECT.size) < NEAR
			and absf(faction.end.y - HERO_RECT.end.y) < NEAR
	), "column %s, faction line %s" % [hero, faction])
	var info: VBoxContainer = detail.get_node(^"Info") as VBoxContainer
	var details: Rect2 = info.get_global_rect()
	_check.call("commander geometry (%s): the details 672 wide at x 560, y 83" % [screen_name], (
			absf(details.position.x - DETAILS_X) < NEAR
			and absf(details.size.x - DETAILS_WIDTH) < NEAR
			and absf(details.position.y - DETAILS_TOP) < NEAR
			and absf(details.position.x - hero.end.x - (DETAILS_X - HERO_RECT.end.x)) < NEAR
	), str(details))
	var rows: Array[Control] = _shown(info)
	_check.call("commander geometry (%s): the details' rows 12 apart" % [screen_name], (
			rows.size() > 1 and _gaps_equal(rows, DETAILS_GAP)
	), ", ".join(_gaps(rows)))


func _test_carousel(picker: CommanderPicker) -> void:
	var carousel: CommanderCarousel = picker.get_carousel()
	var row: Array[Control] = [carousel.get_previous_button()]
	for card: CommanderCard in carousel.get_cards():
		row.append(card)
	row.append(carousel.get_next_button())
	_check.call("commander geometry: the arrows and cards 12 apart", (
			row.size() == 5 and _gaps_equal(row, CAROUSEL_GAP, true)
	), ", ".join(_gaps(row, true)))
	var wrong: PackedStringArray = []
	for card: CommanderCard in carousel.get_cards():
		var card_name: Label = card.get_node(^"%NameLabel") as Label
		var mark: Label = card.get_node(^"%MarkLabel") as Label
		if (
				card_name.get_theme_font_size(&"font_size") != CARD_NAME_SIZE
				or not _is_weight(card_name, SEMIBOLD)
				or mark.get_theme_font_size(&"font_size") != MARK_SIZE
				or not _is_weight(mark, SEMIBOLD)
		):
			wrong.append(card.get_type_id())
	_check.call("commander geometry: card names 16 and marks 14 at weight 600", (
			wrong.is_empty()
	), ", ".join(wrong))


func _test_name(picker: CommanderPicker) -> void:
	var name_label: Label = picker.get_detail().get_node(^"%NameLabel") as Label
	_check.call("commander geometry: the name's line 40 tall, at line height 1", (
			absf(name_label.size.y - NAME_LINE) < NEAR
			and name_label.get_theme_font_size(&"font_size") == int(NAME_LINE)
	), str(name_label.size))


# With nobody else on the commander, the chip and its spot are hidden and take no room.
func _test_chip_hidden(picker: CommanderPicker) -> void:
	var spot: Control = picker.get_detail().get_chip_spot()
	_check.call("commander geometry: no chooser chip, no room taken under the faction line", (
			not picker.get_chosen_by_chip().visible and not spot.visible
	))


func _test_chip_shown(screen: Control, picker: CommanderPicker) -> void:
	var choosers: CommanderChoosers = CommanderChoosers.new()
	choosers.own_seat = 1
	choosers.add(SERJEANT, 2, "Player 2")
	picker.show_choosers(choosers)
	_lay_out_screen(screen)
	var chip: ChosenByChip = picker.get_chosen_by_chip()
	var detail: CommanderDetail = picker.get_detail()
	var faction: Rect2 = (detail.get_node(^"%Weapons") as Control).get_global_rect()
	var hero: Rect2 = (detail.get_node(^"HeroFrame/Hero") as Control).get_global_rect()
	_check.call("commander geometry (lobby): the chip 10 under the faction line, at the bottom", (
			chip.is_visible_in_tree()
			and absf(chip.get_global_rect().position.y - faction.end.y - CHIP_GAP) < NEAR
			and absf(chip.get_global_rect().end.y - hero.end.y) < NEAR
	), "chip %s, faction line %s" % [chip.get_global_rect(), faction])
	picker.show_choosers(null)


# The gaps between controls in a column (or, across, a row), as text.
func _gaps(controls: Array[Control], is_across: bool = false) -> PackedStringArray:
	var found: PackedStringArray = []
	for i: int in range(1, controls.size()):
		found.append("%.1f" % [_gap(controls[i - 1], controls[i], is_across)])
	return found


func _gaps_equal(controls: Array[Control], gap: float, is_across: bool = false) -> bool:
	for i: int in range(1, controls.size()):
		if absf(_gap(controls[i - 1], controls[i], is_across) - gap) >= NEAR:
			return false
	return true


func _gap(first: Control, second: Control, is_across: bool) -> float:
	if is_across:
		return second.get_global_rect().position.x - first.get_global_rect().end.x
	return second.get_global_rect().position.y - first.get_global_rect().end.y


func _shown(column: Container) -> Array[Control]:
	var found: Array[Control] = []
	for child: Node in column.get_children():
		if child is Control and (child as Control).visible:
			found.append(child as Control)
	return found


func _is_weight(label: Label, weight: int) -> bool:
	var font: FontVariation = label.get_theme_font(&"font") as FontVariation
	var wght: int = TextServerManager.get_primary_interface().name_to_tag("wght")
	return font != null and font.variation_opentype.get(wght, 0) == weight


func _add(path: String) -> Control:
	var screen: Control = (load(path) as PackedScene).instantiate() as Control
	_root.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	screen.size = BASE_SIZE
	_lay_out_screen(screen)
	return screen


func _remove(node: Node) -> void:
	_root.gui_release_focus()
	_root.remove_child(node)
	node.free()


# Lays out the screen at its size: a pass measures the labels at their widths, then each margin,
# which the first pass's zero-width measures grew, takes its rect again.
func _lay_out_screen(screen: Control) -> void:
	_lay_out(screen)
	for margin: Node in screen.find_children("Margin", "MarginContainer", true, false):
		(margin as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lay_out(screen)


# Sorts the containers under node three times, parents first, as a frame's deferred sort would;
# each pass first measures every label, as drawing would, so wrapped text fits its new width.
func _lay_out(node: Node) -> void:
	for _pass: int in 3:
		for label: Node in node.find_children("*", "Label", true, false):
			(label as Label).get_minimum_size()
		for found: Node in node.find_children("*", "Container", true, false):
			found.notification(Container.NOTIFICATION_SORT_CHILDREN)
