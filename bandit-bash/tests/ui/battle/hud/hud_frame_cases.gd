# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     hud_frame_cases.gd
# Author:
# Created:  December 4, 2026
# Modified: December 9, 2026
# ==============================================================================

extends RefCounted
## The battle HUD frame's own parts, for the ui/display suite, each on its own scene: the
## [UnitPanel] (hidden with no unit, the log below then taking its room; "Has acted" its only state
## word; its side as its frame's edge; Block, Stance and the ban row; Details' key chip; the weapon
## line's break beside the Default tag); End Turn
## ([TurnBar]: its fill following the End Turn hold and no other, the count line and its words,
## the status once none can act or End Turn can't be pressed); the [SavedChip] ("Saved", then a
## failed save's line in its own frame, kept until the next good save); and the hint bar's
## "Danger" and hold labels. hud_cases.gd plays the unit panel on hover and selection, and End
## Turn's count against its question, through a real battle. SaveService is reached as a node.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"

const HUD_SCENE: PackedScene = preload("res://ui/battle/hud/battle_hud.tscn")
const TURN_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/turn_bar.tscn")
const SAVED_SCENE: PackedScene = preload("res://ui/battle/hud/saved_chip.tscn")
const HINT_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/control_hint_bar.tscn")

# Sort-and-measure rounds that lay the right column out as frames would.
const LAYOUT_ROUNDS: int = 3

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

var _check: Callable
var _root: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where the scenes are added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_test_unit_panel()
	_test_weapon_line()
	_test_end_turn()
	_test_saved_chip()
	_test_hint_labels()


# The unit panel in the HUD: hidden with none, the log in the other column keeping its room; a
# player unit's seat edge, an enemy's red edge and chip; "Has acted" only once acted; Block and
# Stance on their own; the ban row only under the ban; the details key from the hint bar.
func _test_unit_panel() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	_root.add_child(layer)
	var hud: BattleHud = HUD_SCENE.instantiate()
	var hints: ControlHintBar = HINT_BAR_SCENE.instantiate()
	hud.hint_bar = hints
	layer.add_child(hints)
	layer.add_child(hud)
	var panel: UnitPanel = hud.get_unit_panel()
	var log_view: Control = hud.get_event_log()
	# Unbound, the HUD hides its widgets; the log shows as in a battle.
	log_view.visible = true
	var view: HudViewModel.UnitView = _unit_view(PLAYER, 1)
	panel.show_unit(view)
	_lay_out(hud)
	var log_with_unit: float = log_view.size.y
	var player_type: StringName = panel.theme_type_variation
	var texts: PackedStringArray = panel.get_texts()
	view.has_acted = true
	view.can_gain_block = false
	panel.show_unit(view)
	var acted: PackedStringArray = panel.get_texts()
	var ban_shown: bool = panel.is_ban_shown()
	panel.show_unit(_unit_view(ENEMY, -1))
	var enemy_type: StringName = panel.theme_type_variation
	var enemy_chip: bool = panel.is_enemy_chip_shown()
	panel.show_unit(null)
	_lay_out(hud)
	_check.call("unit panel: none shows with no unit; the log, in the left column, keeps its", (
			not panel.visible and is_equal_approx(log_view.size.y, log_with_unit)
	), "log %d with a unit, %d without" % [log_with_unit, log_view.size.y])
	_check.call("unit panel: a player unit's seat edge, an enemy's red edge and Enemy chip", (
			player_type == &"UnitPanelSeat1" and enemy_type == &"UnitPanelEnemy" and enemy_chip
	), "%s, %s, chip %s" % [player_type, enemy_type, enemy_chip])
	_check.call("unit panel: 'Has acted' only once acted; Block and Stance; the ban row", (
			texts[1].is_empty()
			and acted[1] == "Has acted"
			and texts[3] == "3"
			and texts[7] == "Stance 2 / 3"
			and texts[8].is_empty()
			and acted[8] == "Can't gain Block"
			and ban_shown
	), "%s / %s" % [texts, acted])
	panel.call(&"_process", 0.0)
	var key: String = (panel.get_node(^"%Key") as RichTextLabel).text
	var expected: String = hints.key_markup(&"unit_detail", panel.glyph_height)
	var chip: Control = panel.get_node(^"%KeyChip") as Control
	_check.call("unit panel: Details carries Unit detail's key from the hint bar", (
			not key.is_empty() and key == expected and chip.visible
	), "'%s', hint bar '%s'" % [key, expected])
	layer.free()


# The weapon line in the HUD's column, led by its profile's icon, beside the Default tag: it
# breaks where the board breaks it, after the weapon's name, with the stats whole on the next line;
# the icon and the tag sit at the line's top, beside the name; get_texts() reads plain spaces.
func _test_weapon_line() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	_root.add_child(layer)
	var hud: BattleHud = HUD_SCENE.instantiate()
	layer.add_child(hud)
	var panel: UnitPanel = hud.get_unit_panel()
	var view: HudViewModel.UnitView = _unit_view(PLAYER, 0)
	view.is_weapon_default = true
	view.weapon_profile = WeaponProfile.Profile.BALANCE
	panel.show_unit(view)
	_lay_out(hud)
	var label: Label = panel.get_node(^"%Weapon") as Label
	var mark: Control = panel.get_weapon_mark()
	var tag: Control = panel.get_node(^"%WeaponTag") as Control
	var text: String = label.text
	var stats_at: int = text.find("Dmg")
	var name_y: float = label.get_character_bounds(0).position.y
	var stats_y: float = label.get_character_bounds(stats_at).position.y
	var end_y: float = label.get_character_bounds(text.length() - 1).position.y
	var plain: String = panel.get_texts()[5]
	_check.call("unit panel: the weapon line breaks after the name, its stats whole, as drawn", (
			panel.is_weapon_tag_shown()
			and mark.visible
			and label.get_line_count() == 2
			and stats_y > name_y
			and is_equal_approx(stats_y, end_y)
			and is_zero_approx(mark.position.y)
			and is_zero_approx(tag.position.y)
			and plain == "Simple Lance · Dmg 7 · Hit 80 · Rng 1"
	), "%d lines, name y %d, stats y %d, end y %d, mark y %d, tag y %d, width %d, '%s'" % [
		label.get_line_count(), name_y, stats_y, end_y, mark.position.y, tag.position.y,
		label.size.x, plain,
	])
	layer.free()


# End Turn on its own: the fill follows the End Turn hold's progress and no other hold, and none
# while End Turn can't be pressed; the line counts the units that can act in End Turn's words,
# and shows the status at 0 or while End Turn can't be pressed; the title stays "End Turn".
func _test_end_turn() -> void:
	var bar: TurnBar = TURN_BAR_SCENE.instantiate()
	var source: HoldSource = HoldSource.new()
	_root.add_child(source)
	bar.hold_source = source
	_root.add_child(bar)
	source.action = &"open_menu"
	source.progress = 0.4
	var menu_fill: float = bar.get_hold_fill()
	source.action = &"end_turn"
	source.progress = 0.7
	var key_fill: float = bar.get_hold_fill()
	source.action = &"skip_playback"
	var other_fill: float = bar.get_hold_fill()
	source.action = &"open_menu"
	bar.set_can_end_turn(false)
	var off_fill: float = bar.get_hold_fill()
	bar.set_can_end_turn(true)
	bar.call(&"_process", 0.0)
	var drawn_fill: float = (bar.get_node(^"%HoldFill") as ProgressBar).value
	_check.call("end turn: the button fills with the End Turn hold, no other, only when it can", (
			is_equal_approx(menu_fill, 0.4)
			and is_equal_approx(key_fill, 0.7)
			and is_zero_approx(other_fill)
			and is_zero_approx(off_fill)
			and is_equal_approx(drawn_fill, 0.7)
	), "menu %.2f, key %.2f, other %.2f, off %.2f, drawn %.2f" % [
		menu_fill, key_fill, other_fill, off_fill, drawn_fill,
	])

	bar.show_status("Turn 2 · player phase")
	bar.show_units_left(2)
	var two: String = bar.get_line()
	bar.show_units_left(1)
	var one: String = bar.get_line()
	bar.set_can_end_turn(false)
	var disabled: String = bar.get_line()
	bar.set_can_end_turn(true)
	bar.show_units_left(0)
	var none: String = bar.get_line()
	var title: Label = bar.get_node(^"%Title") as Label
	_check.call("end turn: 'N units can still act' under it, else the status; titled End Turn", (
			two == "2 units can still act"
			and one == "1 unit can still act"
			and disabled == "Turn 2 · player phase"
			and none == "Turn 2 · player phase"
			and title.text == "End Turn"
	), "'%s' / '%s' / '%s' / '%s' / '%s'" % [two, one, disabled, none, title.text])
	bar.free()
	source.free()


# The Saved chip: hidden until a save, "Saved" in its quiet frame with the floppy, a failed save's
# line in the failed frame, wrapped, staying through what would hide "Saved", then "Saved" again.
func _test_saved_chip() -> void:
	var saves: Node = _root.get_tree().root.get_node_or_null(^"SaveService")
	if saves == null:
		_check.call("saved chip: the SaveService autoload is loaded", false)
		return
	var chip: SavedChip = SAVED_SCENE.instantiate()
	_root.add_child(chip)
	var hidden_first: bool = not chip.visible
	saves.emit_signal(&"checkpoint_saved", OK)
	chip.call(&"_process", 0.0)
	var saved_text: String = chip.get_text()
	var saved_type: StringName = chip.theme_type_variation
	var icon: Control = chip.get_node(^"%SavedIcon") as Control
	var icon_shown: bool = icon.visible
	saves.emit_signal(&"checkpoint_saved", ERR_FILE_CANT_WRITE)
	chip.call(&"_process", 0.0)
	var failed_text: String = chip.get_text()
	var line: Label = chip.get_node(^"%SaveIndicator") as Label
	var timer: Timer = line.get_node(^"%HideTimer") as Timer
	var kept: bool = timer.is_stopped()
	_check.call("saved chip: 'Saved' in its frame, then the failed line in the failed frame", (
			hidden_first
			and saved_text == "Saved"
			and saved_type == &"SavedChip"
			and icon_shown
			and failed_text.begins_with("Save failed (")
			and failed_text.ends_with("Your last save is kept.")
			and chip.is_failed()
			and chip.theme_type_variation == &"SaveFailedChip"
			and line.autowrap_mode != TextServer.AUTOWRAP_OFF
			and not icon.visible
			and kept
	), "'%s' %s icon %s; '%s' %s, kept %s" % [
		saved_text, saved_type, icon_shown, failed_text, chip.theme_type_variation, kept,
	])
	saves.emit_signal(&"checkpoint_saved", OK)
	chip.call(&"_process", 0.0)
	_check.call("saved chip: the next good save shows 'Saved' again", (
			chip.get_text() == "Saved" and not chip.is_failed()
	), chip.get_text())
	chip.free()


# Danger, not "Danger zone"; Menu's hold labels and B's Pause as P24 81 and 120 word them.
func _test_hint_labels() -> void:
	var bar: ControlHintBar = HINT_BAR_SCENE.instantiate()
	var shown: PackedStringArray = [
		bar.label_for(&"IDLE", &"toggle_danger_zone"),
		bar.label_for(&"IDLE", &"open_menu"),
		bar.label_for(&"SWAP", &"open_menu"),
		bar.label_for(&"IDLE", &"ui_cancel"),
	]
	bar.free()
	_check.call("hint labels: Danger, Hold: End turn, Hold: Start, Pause", (
			shown == PackedStringArray(["Danger", "Hold: End turn", "Hold: Start", "Pause"])
	), str(shown))


# Lays the HUD's right column out as frames would.
func _lay_out(hud: BattleHud) -> void:
	var right: Control = hud.get_node(^"RightColumn")
	for _round: int in LAYOUT_ROUNDS:
		right.notification(Container.NOTIFICATION_SORT_CHILDREN)
		for node: Node in right.find_children("*", "Control", true, false):
			var control: Control = node as Control
			if control is Container:
				control.notification(Container.NOTIFICATION_SORT_CHILDREN)
			control.update_minimum_size()


# A unit view of side and seat with Block 3, Stance 2 of 3, every stat and a weapon.
static func _unit_view(side: CombatFact.CombatSide, seat: int) -> HudViewModel.UnitView:
	var view: HudViewModel.UnitView = HudViewModel.UnitView.new()
	view.unit_id = "u1"
	view.name = "Serjeant" if side == PLAYER else "Brute"
	view.side = side
	view.seat = seat
	view.hp = 32
	view.max_hp = 40
	view.block = 3
	view.stance = 2
	view.stance_max = 3
	for row: Array in HudViewModel.STAT_ROWS:
		view.stat_names.append(row[0] as String)
		view.stat_values.append(5)
	view.weapon_name = "Simple Lance"
	view.weapon_damage = 7
	view.weapon_hit = 80
	view.range_min = 1
	view.range_max = 1
	return view


## A hint source whose hold is set by hand.
class HoldSource:
	extends HintSource

	## The action held.
	var action: StringName = &""
	## How far toward its hold, 0.0 to 1.0.
	var progress: float = 0.0

	func get_hold_action() -> StringName:
		return action

	func get_hold_progress() -> float:
		return progress
