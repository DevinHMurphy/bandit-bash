# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     train_preview_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: December 2, 2026
# ==============================================================================

extends RefCounted
## The Camp's Train preview for the ui/campaign suite (RF-064): [UpgradePreviewModel]'s line for
## the Archer and the Fighter from their data, for big upgrades (Lancer+, Sellsword+), none for a
## commander; a test copy of the Archer whose upgrade_stance_gain changes changing its line; then
## the Camp on a real solo run at 1280×720: Train lists each unit that can be upgraded with its
## line under its button, an upgraded unit greyed with none, the column inside the screen; the
## pad's d-pad stepping focus button to button past the lines, the focused unit's line highlighted
## and the others muted; B backing out; and the panel given no previews (the starting offer's use)
## showing none. The Train card keeps its fixed "+1 Stance" line.[br]
## Writes save files, so it runs only with a test user folder; it deletes user://saves/ before
## and after. It never names an autoload: they are reached as nodes.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const Fixture = preload("res://tests/campaign/node_fixture.gd")
# Turns a fresh army's three units into a Hakkapel, an Archer and a Battle Medic.
const M1Army = preload("res://tests/m1_army.gd")

const CAMP_SCENE: String = "res://ui/campaign/camp_screen.tscn"
const PANEL_SCENE: PackedScene = preload("res://ui/campaign/unit_choice_panel.tscn")

# The save file the cases write, in the test user folder only (node_screen_cases.gd uses 2).
const SAVE_NUMBER: int = 3
const RUN_SEED: int = 0x7E57

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

# The lines transcribed from unit-roster.md, Upgrades, never read from the data.
const ARCHER_LINE: String = "Archer+: Volley+, +2 MGT, +1 SPD, +1 Stance"
const FIGHTER_LINE: String = "Fighter+: Momentum+, +2 HP, +2 MGT, +1 Stance"
const LANCER_LINE: String = "Lancer+: Phalanx+, +1 DEF, +1 MOV, +1 Stance, Mounted"
const SELLSWORD_LINE: String = "Sellsword+: Professional+, +1 MGT, +1 Stance, +Axe, Sidearm"

# The Train card's fixed line (P03: kept while every type's gain is 1).
const TRAIN_CARD_LINE: String = "Upgrade one unit: its \"+\" trait, stat gains and +1 Stance."

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the screens are added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")
	_service = root.get_node(^"CampaignService")


## Runs every case. Call only with a test user folder.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_lines()
	_test_stance_gain_copy()
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	if _new_run() != null:
		_test_camp()
		_test_without_previews()
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# The lines for four types, read from their upgrade data; none for the commander.
func _test_lines() -> void:
	var got: PackedStringArray = []
	for type_id: String in ["archer", "fighter"]:
		got.append(UpgradePreviewModel.line_of(_catalog.unit_type(type_id)))
	_check.call("train preview: the Archer's and Fighter's lines from their upgrade data", (
			got == PackedStringArray([ARCHER_LINE, FIGHTER_LINE])
	), " / ".join(got))
	var big: PackedStringArray = []
	for type_id: String in ["lancer", "sellsword"]:
		big.append(UpgradePreviewModel.line_of(_catalog.unit_type(type_id)))
	_check.call("train preview: a big upgrade lists its movement or weapon type and Sidearm", (
			big == PackedStringArray([LANCER_LINE, SELLSWORD_LINE])
	), " / ".join(big))
	var commander: String = UpgradePreviewModel.line_of(_catalog.unit_type("drengr"))
	_check.call("train preview: a commander, never upgraded, has no line", (
			commander.is_empty() and UpgradePreviewModel.line_of(null).is_empty()
	), commander)


# A copy of the Archer with its upgrade_stance_gain at 2, then 0: the line follows it.
func _test_stance_gain_copy() -> void:
	var archer: UnitTypeDefinition = _catalog.unit_type("archer")
	var copy: UnitTypeDefinition = null if archer == null else archer.duplicate() as UnitTypeDefinition
	if copy == null:
		_check.call("train preview: the Archer copies", false, "")
		return
	copy.upgrade_stance_gain = 2
	var two: String = UpgradePreviewModel.line_of(copy)
	copy.upgrade_stance_gain = 0
	var none: String = UpgradePreviewModel.line_of(copy)
	_check.call("train preview: a copy's upgrade_stance_gain changes its line", (
			two == "Archer+: Volley+, +2 MGT, +1 SPD, +2 Stance"
			and none == "Archer+: Volley+, +2 MGT, +1 SPD"
			and archer.upgrade_stance_gain == 1
	), "%s / %s" % [two, none])


# Train on the Camp: a line under each unit that can be upgraded, matching the model; the
# upgraded Archer greyed with none; the pad steps the buttons, the focused unit's line
# highlighted; B backs out.
func _test_camp() -> void:
	var session: CampaignSession = _session()
	if not Fixture.enter(session.run, CampaignGraph.NodeType.CAMP):
		_check.call("train preview: the run reaches a Camp", false, "")
		return
	var seat_run: SeatRun = session.run.seat_run(0)
	seat_run.pending_offers.erase(Camp.OFFER_KEY)
	var upgraded: UnitInstance = _first_of_type(seat_run, "archer")
	if upgraded != null:
		upgraded.is_upgraded = true
	var screen: Control = _add(CAMP_SCENE)
	var card: CampChoiceCard = screen.call(&"get_train_card")
	_check.call("train preview: the Train card keeps its fixed +1 Stance line", (
			card.text.contains(TRAIN_CARD_LINE)
	), card.text)
	card.grab_focus()
	_press_pad(JOY_BUTTON_A)
	_lay_out(screen)
	var panel: UnitChoicePanel = screen.call(&"get_unit_choice")
	var eligible: PackedStringArray = Camp.trainable_units(session.run, 0, _catalog)
	var expected: Dictionary[String, String] = UpgradePreviewModel.lines_for(
			seat_run, _catalog, eligible
	)
	var problems: PackedStringArray = _line_problems(panel, seat_run, expected)
	if upgraded == null or eligible.has(upgraded.instance_id) or expected.has(upgraded.instance_id):
		problems.append("the upgraded Archer is offered or previewed")
	if expected.size() < 2:
		problems.append("%d units to preview" % [expected.size()])
	var frame: Rect2 = Rect2(Vector2.ZERO, SCREEN_SIZE)
	for line: UpgradePreviewLine in panel.get_preview_lines():
		if not frame.encloses(line.get_global_rect()):
			problems.append("%s's line leaves the screen" % [line.unit_id])
	_check.call("train preview (camp): each unit to upgrade shows its line under its button", (
			screen.call(&"is_unit_choice_shown") and problems.is_empty()
	), "; ".join(problems))
	_test_pad_focus(panel)
	_press_pad(JOY_BUTTON_B)
	_check.call("train preview (pad): B backs out of the unit choice", (
			not screen.call(&"is_unit_choice_shown")
	))
	_remove(screen)
	if upgraded != null:
		upgraded.is_upgraded = false


# Down from the first unit steps each enabled button in turn, never a line; the focused unit's
# line alone is highlighted; Back, last, highlights none.
func _test_pad_focus(panel: UnitChoicePanel) -> void:
	var enabled: Array[Button] = []
	for button: Button in panel.get_choice_buttons():
		if not button.disabled:
			enabled.append(button)
	var lines: Array[UpgradePreviewLine] = panel.get_preview_lines()
	var problems: PackedStringArray = []
	for i: int in enabled.size():
		if i > 0:
			_press_pad(JOY_BUTTON_DPAD_DOWN)
		var focused: Control = _root.gui_get_focus_owner()
		if focused != enabled[i]:
			problems.append("step %d focused %s" % [i, focused])
			continue
		var lit: PackedStringArray = []
		for line: UpgradePreviewLine in lines:
			if line.is_highlighted():
				lit.append(line.unit_id)
		var own: UpgradePreviewLine = _line_after(panel, enabled[i])
		var want: PackedStringArray = [] if own == null else PackedStringArray([own.unit_id])
		if lit != want:
			problems.append("on '%s' lit %s" % [enabled[i].text, lit])
	_press_pad(JOY_BUTTON_DPAD_DOWN)
	var stays: bool = _root.gui_get_focus_owner() == enabled[-1]
	_check.call("train preview (pad): down steps the buttons, the focused unit's line lit", (
			problems.is_empty() and stays and not lines.is_empty()
	), "; ".join(problems))


# The starting offer's use: show_units with no previews shows no line.
func _test_without_previews() -> void:
	var seat_run: SeatRun = _session().run.seat_run(0)
	var panel: UnitChoicePanel = PANEL_SCENE.instantiate()
	_root.add_child(panel)
	var eligible: PackedStringArray = []
	for unit: UnitInstance in seat_run.army:
		eligible.append(unit.instance_id)
	panel.show_units("Upgrade which unit?", seat_run, _catalog, eligible, "Upgrade", "no")
	var buttons: int = panel.get_choice_buttons().size()
	var lines: int = panel.get_preview_lines().size()
	_root.remove_child(panel)
	panel.free()
	_check.call("train preview: without previews (the starting offer) the panel shows none", (
			lines == 0 and buttons == seat_run.army.size() + 1
	), "%d lines, %d buttons" % [lines, buttons])


# What's wrong with panel's lines against expected: each previewed unit's line follows its button
# with the model's text; no other unit has one.
func _line_problems(
		panel: UnitChoicePanel, seat_run: SeatRun, expected: Dictionary[String, String]
) -> PackedStringArray:
	var problems: PackedStringArray = []
	var shown: Dictionary[String, String] = {}
	for line: UpgradePreviewLine in panel.get_preview_lines():
		shown[line.unit_id] = line.text
		var before: Node = line.get_parent().get_child(line.get_index() - 1)
		var title: String = RecruitOfferCard.title_of(_unit(seat_run, line.unit_id), _catalog)
		if not (before is Button and (before as Button).text.ends_with(title)):
			problems.append("%s's line isn't under its button" % [line.unit_id])
	if shown != expected:
		problems.append("shown %s, expected %s" % [shown, expected])
	return problems


# The preview line right after button in its column; null for none.
func _line_after(panel: UnitChoicePanel, button: Button) -> UpgradePreviewLine:
	for line: UpgradePreviewLine in panel.get_preview_lines():
		if line.get_index() == button.get_index() + 1:
			return line
	return null


func _first_of_type(seat_run: SeatRun, type_id: String) -> UnitInstance:
	for unit: UnitInstance in seat_run.army:
		if unit.unit_type_id == type_id:
			return unit
	return null


func _unit(seat_run: SeatRun, unit_id: String) -> UnitInstance:
	for unit: UnitInstance in seat_run.army:
		if unit.instance_id == unit_id:
			return unit
	return null


# A new solo run on the M1 army, whose three units can each be trained, past its starting offer.
func _new_run() -> CampaignSession:
	var err: Error = _saves.call(&"start_new_solo_run", RUN_SEED)
	var session: CampaignSession = _session()
	_check.call("train preview: a new solo run starts", err == OK and session != null, (
			error_string(err)
	))
	if session == null:
		return null
	var problem: String = M1Army.swap_in_run(session)
	_check.call("train preview: the run takes the M1 army", problem.is_empty(), problem)
	session.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	return session


func _session() -> CampaignSession:
	return _service.get(&"session") as CampaignSession


# scene instanced into the root at SCREEN_SIZE, anchored top-left, laid out.
func _add(path: String) -> Control:
	var scene: PackedScene = load(path)
	var screen: Control = scene.instantiate()
	_root.add_child(screen)
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	screen.size = SCREEN_SIZE
	_lay_out(screen)
	return screen


func _remove(screen: Control) -> void:
	_root.remove_child(screen)
	screen.free()


# Sorts the screen's containers twice, parents first, as a frame's deferred sort would.
func _lay_out(screen: Control) -> void:
	for _pass: int in 2:
		for node: Node in screen.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)


func _press_pad(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = is_down
		_root.push_input(event, true)
