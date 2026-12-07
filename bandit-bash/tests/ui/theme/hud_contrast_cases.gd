# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     hud_contrast_cases.gd
# Author:
# Created:  December 4, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The battle HUD frame's text against what it is drawn on, for the ui/theme suite, as drawn: the
## [TurnTrack] in each state (lines, the allies' lines, the phase chips, the purple and a teammate's
## frame), the [UnitPanel] for each seat and an enemy (acted, under the ban), End Turn ([TurnBar])
## able and not, with its hold fill and darkness chip, the [SavedChip] saved and failed, the co-op
## bar and the battle's hint bar. Each scene sits under the battle theme; every shown text is
## checked at 4.5:1 against the nearest filled box behind it (a see-through box laid over the one
## below), the Block badge's count against its shield, and a text inside End Turn also against the
## hold fill that passes under it. With no box behind it a text is on the battle screen.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/theme"

const ThemeCases = preload("res://tests/ui/theme/theme_cases.gd")

const BATTLE_THEME: String = "res://ui/theme/battle_theme.tres"
const TRACK_SCENE: PackedScene = preload("res://ui/battle/hud/turn_track.tscn")
const UNIT_PANEL_SCENE: PackedScene = preload("res://ui/battle/unit/unit_panel.tscn")
const TURN_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/turn_bar.tscn")
const SAVED_SCENE: PackedScene = preload("res://ui/battle/hud/saved_chip.tscn")
const COOP_BAR_SCENE: PackedScene = preload("res://ui/battle/coop/coop_bar.tscn")
const HINT_BAR_SCENE: PackedScene = preload("res://ui/battle/hud/control_hint_bar.tscn")

const MIN_CONTRAST: float = 4.5

# The battle's hint bar look, as gameplay.tscn sets it.
const HINT_BAR_TYPE: StringName = &"BattleHintBar"

# A failed save's line, as the save indicator words it.
const FAILED_LINE: String = "Save failed (can't write). Your last save is kept."

# The Button boxes a text inside a button is drawn on, by state; focus draws over them, not under.
const BUTTON_BOXES: Array[StringName] = [&"normal", &"hover", &"pressed"]

# How far up from a text the search for its box goes.
const MAX_DEPTH: int = 16

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const LAST_SEAT: int = 3

var _check: Callable
var _root: Node = null
var _holder: Control = null
var _screen: Color = Color.BLACK
# Each low pair, "where: type 'text' on box = ratio"; and each pair seen, "text type on box".
var _low: PackedStringArray = []
var _pairs: Dictionary[String, bool] = {}


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the scenes are added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	var theme: Theme = load(BATTLE_THEME) as Theme
	if theme == null:
		_check.call("hud contrast: the battle theme loads", false, BATTLE_THEME)
		return
	_screen = UiTokens.combat_color(UiTokens.COMBAT_SCREEN)
	_holder = Control.new()
	_holder.theme = theme
	_holder.size = Vector2(1280.0, 720.0)
	_root.add_child(_holder)
	_test_track()
	_test_unit_panel()
	_test_turn_bar()
	_test_saved_chip()
	_test_bottom_row()
	_holder.free()


# The track in every state and on every frame it takes.
func _test_track() -> void:
	_low.clear()
	_pairs.clear()
	var track: TurnTrack = TRACK_SCENE.instantiate()
	_holder.add_child(track)
	var views: Array[HudViewModel.TrackView] = [
		_track_view(0, 4, 3, false), _track_view(2, 4, 2, false), _track_view(4, 4, 1, false),
		_track_view(6, 4, 0, false), _track_view(5, 8, 2, true), _track_view(3, 14, 0, false),
		_track_view(7, 0, 2, false),
	]
	var no_darkness: HudViewModel.TrackView = _track_view(2, 4, 0, false)
	no_darkness.darkness.is_coming = false
	views.append(no_darkness)
	var hold: HudViewModel.TrackView = _track_view(3, 5, 0, false)
	hold.darkness.is_coming = false
	hold.hold_turns = 6
	hold.turns_to_hold = 4
	views.append(hold)
	var support: HudViewModel.TrackView = _track_view(5, 8, 2, true)
	support.support_seats = PackedInt32Array([1, 2])
	support.support_turns = PackedInt32Array([6, 8])
	views.append(support)
	var phases: Array[TurnTrack.Phase] = [
		TurnTrack.Phase.PLAYER, TurnTrack.Phase.ENEMY, TurnTrack.Phase.DARKNESS,
	]
	for owner: int in range(-1, LAST_SEAT + 1):
		track.show_owner(owner)
		for i: int in views.size():
			track.show_phase(phases[i % phases.size()])
			track.show_track(views[i])
			_scan(track, "track turn %d, seat %d" % [views[i].turn, owner])
	track.free()
	_report("turn track: lines, the allies' lines and phase chips in every state")


# The unit panel for each seat and an enemy, acted and under the ban, and with no weapon.
func _test_unit_panel() -> void:
	_low.clear()
	_pairs.clear()
	var panel: UnitPanel = UNIT_PANEL_SCENE.instantiate()
	_holder.add_child(panel)
	for seat: int in range(-1, LAST_SEAT + 1):
		var side: CombatFact.CombatSide = ENEMY if seat < 0 else PLAYER
		var view: HudViewModel.UnitView = _unit_view(side, seat)
		panel.show_unit(view)
		_scan(panel, "unit seat %d" % [seat])
		view.has_acted = true
		view.can_gain_block = false
		view.weapon_name = ""
		panel.show_unit(view)
		_scan(panel, "unit seat %d, acted" % [seat])
	panel.free()
	_report("unit panel: every text for each seat and an enemy, acted, banned, unarmed")


# End Turn able with a count, with the status, unable, and in the darkness's phase.
func _test_turn_bar() -> void:
	_low.clear()
	_pairs.clear()
	var bar: TurnBar = TURN_BAR_SCENE.instantiate()
	_holder.add_child(bar)
	var button: Button = bar.get_end_turn_button()
	var fill: StyleBoxFlat = (bar.get_node(^"%HoldFill") as Control).get_theme_stylebox(
			&"fill"
	) as StyleBoxFlat
	bar.show_status("Turn 2 · Player phase")
	bar.set_can_end_turn(true)
	bar.show_units_left(3)
	_scan(bar, "end turn, 3 left")
	_scan_on(button, fill, "end turn, held")
	bar.show_units_left(0)
	bar.show_darkness(true)
	_scan(bar, "end turn, darkness")
	bar.show_darkness(false)
	bar.set_can_end_turn(false)
	_scan(bar, "end turn, unable")
	bar.free()
	_report("end turn: title, count, status and key chip on the button and its hold fill")


# The Saved chip saved, then failed.
func _test_saved_chip() -> void:
	_low.clear()
	_pairs.clear()
	var chip: SavedChip = SAVED_SCENE.instantiate()
	_holder.add_child(chip)
	var line: Label = chip.get_node(^"%SaveIndicator") as Label
	line.text = "Saved"
	chip.call(&"_process", 0.0)
	_scan(chip, "saved")
	line.text = FAILED_LINE
	chip.call(&"_process", 0.0)
	_scan(chip, "save failed")
	chip.free()
	_report("saved chip: 'Saved' and the failed line on their chips")


# The co-op bar's buttons and the battle's hint bar.
func _test_bottom_row() -> void:
	_low.clear()
	_pairs.clear()
	var coop: Control = COOP_BAR_SCENE.instantiate()
	_holder.add_child(coop)
	_scan(coop, "co-op bar")
	coop.free()
	var hints: ControlHintBar = HINT_BAR_SCENE.instantiate()
	hints.theme_type_variation = HINT_BAR_TYPE
	_holder.add_child(hints)
	var text: RichTextLabel = hints.get_text_label()
	if text.text.is_empty():
		text.text = "Hold: End turn  ·  Danger"
	_scan(hints, "hint bar")
	hints.free()
	_report("co-op bar and hint bar: their texts on their boxes")


# Checks every shown text under node against its box.
func _scan(node: Control, where: String) -> void:
	for found: Node in node.find_children("*", "Control", true, false):
		var control: Control = found as Control
		if not control.is_visible_in_tree() or _text_of(control).is_empty():
			continue
		var colour: Color = _colour_of(control)
		# The Block badge's count sits on its shield, a texture tinted the Block colour, not a box.
		if control.get_parent() is BlockBadge:
			var shield: Color = UiTokens.combat_color(UiTokens.COMBAT_BLOCK)
			_note(control, colour, shield, "the Block shield", where)
			continue
		for state: StringName in _box_states(control):
			var behind: Array = _box_behind(control, state)
			_note(control, colour, behind[0] as Color, "%s %s" % [behind[1], state], where)


# Checks every shown text under node against one more fill, drawn under all of it.
func _scan_on(node: Control, box: StyleBoxFlat, where: String) -> void:
	if box == null or not box.draw_center:
		return
	var fill: Color = _over(box.bg_color, _screen)
	for found: Node in node.find_children("*", "Control", true, false):
		var control: Control = found as Control
		if control.is_visible_in_tree() and not _text_of(control).is_empty():
			var behind: Array = _box_behind(control, &"normal")
			var box_name: String = behind[1]
			if box_name.begins_with("EndTurnButton"):
				_note(control, _colour_of(control), fill, "hold fill", where)


func _note(control: Control, colour: Color, fill: Color, box: String, where: String) -> void:
	var ratio: float = ThemeCases.contrast(colour, fill)
	var type: String = _type_of(control)
	_pairs["%s on %s" % [type, box]] = true
	if ratio < MIN_CONTRAST:
		_low.append("%s: %s '%s' on %s %.2f" % [where, type, _text_of(control), box, ratio])


func _report(case_name: String) -> void:
	_check.call("%s at %.1f:1 or more (%d pairs)" % [case_name, MIN_CONTRAST, _pairs.size()], (
			_low.is_empty() and not _pairs.is_empty()
	), "; ".join(_low.slice(0, 4)))


# The Button states whose box a text is drawn on: the enabled ones, or disabled.
func _box_states(control: Control) -> Array[StringName]:
	var states: Array[StringName] = [&"normal"]
	var button: Button = _button_of(control)
	if button == null:
		return states
	if button.disabled:
		states.assign([&"disabled"])
		return states
	states.assign(BUTTON_BOXES)
	return states


# The colour behind control in state, and the box's name: the nearest filled box, see-through boxes
# laid over the boxes below them and the screen.
func _box_behind(control: Control, state: StringName) -> Array:
	var layers: Array[Color] = []
	var name: String = ""
	var current: Node = control
	for _step: int in MAX_DEPTH:
		if current == null or current == _holder:
			break
		var box: StyleBoxFlat = _box_of(current as Control, state)
		if box != null and box.draw_center and box.bg_color.a > 0.0:
			layers.append(box.bg_color)
			if name.is_empty():
				name = _type_of(current as Control)
			if box.bg_color.a >= 1.0:
				break
		current = current.get_parent()
	var colour: Color = _screen
	for i: int in range(layers.size() - 1, -1, -1):
		colour = _over(layers[i], colour)
	return [colour, "screen" if name.is_empty() else name]


# The filled box a control draws behind its children: a panel's, or a button's in state.
func _box_of(control: Control, state: StringName) -> StyleBoxFlat:
	if control == null:
		return null
	if control is Button:
		var box_state: StringName = state if control.has_theme_stylebox(state) else &"normal"
		return control.get_theme_stylebox(box_state) as StyleBoxFlat
	if control is PanelContainer or control is Panel:
		return control.get_theme_stylebox(&"panel") as StyleBoxFlat
	return null


func _button_of(control: Control) -> Button:
	var current: Node = control
	for _step: int in MAX_DEPTH:
		if current == null or current == _holder:
			return null
		if current is Button:
			return current as Button
		current = current.get_parent()
	return null


func _colour_of(control: Control) -> Color:
	if control is RichTextLabel:
		return control.get_theme_color(&"default_color")
	if control is Button and (control as Button).disabled:
		return control.get_theme_color(&"font_disabled_color")
	return control.get_theme_color(&"font_color")


func _text_of(control: Control) -> String:
	if control is Label:
		return (control as Label).text
	if control is RichTextLabel:
		return (control as RichTextLabel).get_parsed_text().strip_edges()
	if control is Button:
		return (control as Button).text
	return ""


static func _type_of(control: Control) -> String:
	if control.theme_type_variation != &"":
		return String(control.theme_type_variation)
	return control.get_class()


static func _over(top: Color, below: Color) -> Color:
	return Color(below.lerp(top, top.a), 1.0)


static func _track_view(
		turn: int, par: int, darkness_turns: int, has_arrived: bool
) -> HudViewModel.TrackView:
	var view: HudViewModel.TrackView = HudViewModel.TrackView.new()
	view.turn = turn
	view.par = par
	view.darkness.is_coming = true
	view.darkness.turns = darkness_turns
	view.darkness.has_arrived = has_arrived
	return view


static func _unit_view(side: CombatFact.CombatSide, seat: int) -> HudViewModel.UnitView:
	var view: HudViewModel.UnitView = HudViewModel.UnitView.new()
	view.unit_id = "u1"
	view.name = "Serjeant" if side == PLAYER else "Brute"
	view.side = side
	view.seat = seat
	view.hp = 12
	view.max_hp = 40
	view.block = 3
	view.stance = 2
	view.stance_max = 3
	for row: Array in HudViewModel.STAT_ROWS:
		view.stat_names.append(row[0] as String)
		view.stat_values.append(5)
	view.effective_values = PackedInt32Array([10, 80, 25, 6, 5, 4, 3])
	view.can_strike = true
	view.weapon_name = "Simple Lance"
	view.weapon_damage = 7
	view.weapon_hit = 80
	view.range_min = 1
	view.range_max = 1
	return view
