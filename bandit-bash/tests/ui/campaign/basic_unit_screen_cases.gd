# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     basic_unit_screen_cases.gd
# Author:
# Created:  December 2, 2026
# Modified: December 2, 2026
# ==============================================================================

extends RefCounted
## The basic units on the screens, for the ui/campaign suite. The Camp's Train on a real solo run
## of the default army (the Serjeant, a Fighter, the Militia and the Chopper) through the real
## SaveService and CampaignService at 1280×720: each unit that can't be upgraded says why in the
## rules' words, the basics "a basic unit is never trained", greyed out and out of the focus order;
## keys and the d-pad step past them, a click on one does nothing, B closes. "No trait" on a
## basic's recruit card and in its unit detail (above the army's heirlooms, and in the detail's
## text), while a type with a trait shows it. Writes save files, so it runs only with a test
## user folder; it deletes user://saves/ before and after. It never names an autoload: they are
## reached as nodes.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const Fixture = preload("res://tests/campaign/node_fixture.gd")
const PackCatalog = preload("res://tests/enemies/pack_catalog.gd")
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")

const CAMP_SCENE: String = "res://ui/campaign/camp_screen.tscn"
const CARD_SCENE: PackedScene = preload("res://ui/campaign/recruit_offer_card.tscn")
const DETAIL_SCENE: PackedScene = preload("res://ui/battle/unit/unit_detail_panel.tscn")
const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const M1_PACK: String = "m1_pack"

# The save file the cases write, in the test user folder only.
const SAVE_NUMBER: int = 3
const RUN_SEED: int = 0xBA51C

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

const BASIC_REASON: String = "a basic unit is never trained"
const COMMANDER_REASON: String = "a commander is never upgraded"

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
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	var err: Error = _saves.call(&"start_new_solo_run", RUN_SEED)
	var session: CampaignSession = _service.get(&"session") as CampaignSession
	var entered: bool = (
			err == OK and session != null
			and Fixture.enter(session.run, CampaignGraph.NodeType.CAMP)
	)
	_check.call("basics: a new solo run inside a Camp", entered, error_string(err))
	if entered:
		session.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
		_test_train(session)
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	_test_recruit_card()
	_test_unit_detail()


# Train's unit choice: every unit's own reason; keys, a click and the d-pad on the basics.
func _test_train(session: CampaignSession) -> void:
	var seat_run: SeatRun = session.run.seat_run(0)
	var screen: Control = _add(CAMP_SCENE)
	(screen.call(&"get_train_card") as Button).grab_focus()
	_press_key(KEY_ENTER)
	var choice: UnitChoicePanel = screen.call(&"get_unit_choice")
	var buttons: Array[Button] = choice.get_choice_buttons()
	var problems: PackedStringArray = []
	for unit: UnitInstance in seat_run.army:
		var button: Button = _starting(buttons, "Upgrade %s" % [
			RecruitOfferCard.title_of(unit, _catalog),
		])
		var unit_type: UnitTypeDefinition = unit.definition(_catalog)
		var reason: String = ""
		if unit_type.is_commander:
			reason = COMMANDER_REASON
		elif unit_type.is_basic:
			reason = BASIC_REASON
		var shows: bool = button != null and (
				button.disabled == not reason.is_empty()
				and (reason.is_empty() or button.text.ends_with("(%s)" % [reason]))
				and (reason.is_empty() or button.focus_mode == Control.FOCUS_NONE)
		)
		if not shows:
			problems.append(button.text if button != null else unit.unit_type_id)
	var fighter: Button = _starting(buttons, "Upgrade Fighter")
	var basics: int = 0
	for button: Button in buttons:
		if button.text.ends_with("(%s)" % [BASIC_REASON]):
			basics += 1
	_check.call("train: each unit that can't be upgraded says why; the basics are never trained", (
			problems.is_empty() and basics == 2 and fighter != null and fighter.has_focus()
	), "; ".join(problems))
	_press_key(KEY_DOWN)
	var back: Button = buttons[buttons.size() - 1]
	var keys_skip: bool = back.has_focus()
	_press_key(KEY_UP)
	_check.call("train (keys): down from the Fighter skips the basics to Back, up returns", (
			keys_skip and fighter.has_focus()
	))
	var militia: Button = _starting(buttons, "Upgrade Militia")
	_click(militia)
	_check.call("train (mouse): a click on a basic does nothing; the choice stays open", (
			Camp.choice_of(seat_run) == Camp.Choice.NONE
			and screen.call(&"is_unit_choice_shown")
	))
	_press_pad(JOY_BUTTON_DPAD_DOWN)
	var pad_skip: bool = back.has_focus()
	_press_pad(JOY_BUTTON_B)
	_check.call("train (pad): the d-pad goes past the basics; B closes the choice", (
			pad_skip and not screen.call(&"is_unit_choice_shown")
			and Camp.choice_of(seat_run) == Camp.Choice.NONE
			and not _root.get_tree().paused
	))
	_remove(screen)


# A basic's card reads "No trait"; a recruit with a trait names it.
func _test_recruit_card() -> void:
	var ids: InstanceIdAllocator = InstanceIdAllocator.new()
	var lines: Dictionary[String, PackedStringArray] = {}
	for type_id: String in ["militia", "archer"]:
		var card: RecruitOfferCard = CARD_SCENE.instantiate()
		_root.add_child(card)
		card.show_recruit(RecruitOffer.make(_catalog, type_id, "", 1, ids), _catalog)
		lines[type_id] = card.text.split("\n")
		_root.remove_child(card)
		card.free()
	var volley: String = _catalog.unit_type("archer").trait_name
	_check.call("no trait: a basic's recruit card reads \"No trait\"; an Archer's names Volley", (
			lines["militia"].size() > 1 and lines["militia"][1] == RecruitOfferCard.NO_TRAIT_TEXT
			and lines["archer"].size() > 1 and lines["archer"][1] == "Trait: %s" % [volley]
	), "%s / %s" % [lines["militia"], lines["archer"]])


# The default army in a battle on the M1 map: the Militia's detail reads "No trait" above the
# army's heirlooms and in its text; the Serjeant's shows its trait and no such line.
func _test_unit_detail() -> void:
	var run: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, RUN_SEED, PackedInt32Array([0])
	)
	var battle: CombatEncounter = _begin(run)
	if battle == null:
		_check.call("no trait: a battle on the M1 map with the default army", false)
		run.close()
		return
	var session: CombatSession = battle.get_session(0)
	var militia: String = _unit_of_type(session, "militia")
	var serjeant: String = _unit_of_type(session, "serjeant")
	var panel: UnitDetailPanel = DETAIL_SCENE.instantiate()
	_root.add_child(panel)
	panel.show_detail(UnitDetailViewModel.build(session, militia))
	var note: Label = panel.get_node(^"%NoEffects") as Label
	var rows: Node = panel.get_node(^"%EffectRows")
	var militia_shows: bool = (
			note.visible and note.text == panel.no_trait_text
			and note.get_index() < rows.get_index()
			and "\n".join(panel.get_texts()).contains("Traits: %s" % [panel.no_trait_text])
	)
	panel.show_detail(UnitDetailViewModel.build(session, serjeant))
	var serjeant_hides: bool = not note.visible
	_check.call("no trait: a basic's detail shows \"No trait\" first; the Serjeant's, its trait", (
			not militia.is_empty() and not serjeant.is_empty() and militia_shows and serjeant_hides
	), "\n".join(panel.get_texts()))
	_root.remove_child(panel)
	panel.free()
	run.close()


# A battle of the faction's default army against the M1 pack on the M1 map; null when it can't
# begin.
func _begin(run: CampaignSession) -> CombatEncounter:
	var map: CombatMapDefinition = load(M1_DEFINITION) as CombatMapDefinition
	if map == null:
		return null
	var mercenary: StartingArmy = StartingArmy.build(_catalog, "mercenary", "", run.ids)
	var army: CampaignSession.Army = CampaignSession.Army.new()
	army.unit_instances = mercenary.units
	army.item_instances = mercenary.items
	army.heirloom_ids = mercenary.heirloom_ids.duplicate()
	var request: CampaignSession.BattleRequest = CampaignSession.BattleRequest.new()
	request.floor_number = BattleViewCases.FLOOR
	request.node = BattleViewCases.NODE
	request.pool = [map]
	request.catalog = PackCatalog.with_only(_catalog, M1_PACK)
	request.armies[0] = army
	return run.begin_battle(request)


static func _unit_of_type(session: CombatSession, unit_type: String) -> String:
	for unit_id: String in session.state.units_of(CombatFact.CombatSide.PLAYER):
		if session.state.unit_type_of(unit_id) == unit_type:
			return unit_id
	return ""


func _starting(buttons: Array[Button], prefix: String) -> Button:
	for button: Button in buttons:
		if button.text.begins_with(prefix):
			return button
	return null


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


# A left click at the middle of control, its screen laid out first.
func _click(control: Control) -> void:
	if control == null:
		return
	var top: Control = control
	while top.get_parent_control() != null:
		top = top.get_parent_control()
	_lay_out(top)
	var point: Vector2 = control.get_global_rect().get_center()
	for is_down: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.position = point
		click.global_position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = is_down
		_root.push_input(click, true)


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
