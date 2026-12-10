# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     army_access_cases.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## The army view on the run screens that host it, for tests/ui/campaign/run_all.gd, on a real solo
## run through the real SaveService and CampaignService, at 1280×720: the starting heirloom offer,
## the Guildhall, the Armory and the node placeholder open it to view by U, Army and L3, the
## screen reading none of its own keys while it shows, and the Camp to re-gear by U, fallen units
## left out. From the view, Compare (C, pad X, the footer button) and the unit's detail (Ctrl, pad
## L3, Details) open for the focused slot, convoy item or unit, Q and E step the detail, and in
## re-gear Compare weighs the item being moved against what the unit holds. Writes save files, so
## it runs only with a test user folder; it deletes user://saves/ before and after.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const Fixture = preload("res://tests/campaign/node_fixture.gd")

const START_SCENE: String = "res://ui/campaign/starting_heirloom_screen.tscn"
const GUILDHALL_SCENE: String = "res://ui/campaign/guildhall_screen.tscn"
const ARMORY_SCENE: String = "res://ui/campaign/armory_screen.tscn"
const PLACEHOLDER_SCENE: String = "res://ui/campaign/node_placeholder_screen.tscn"
const CAMP_SCENE: String = "res://ui/campaign/camp_screen.tscn"

# The save file the cases write, in the test user folder only; the walk uses 1.
const SAVE_NUMBER: int = 2
const RUN_SEED: int = 0x6A2D

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

const LUCKY_COIN: String = "lucky_coin"

# The run HP the detail's unit is left at, below any unit's max.
const HURT_HP: int = 3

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
	var session: CampaignSession = _session()
	_check.call("army access: a new solo run starts", (
			err == OK and session != null
	), error_string(err))
	if session != null:
		_test_starting_offer()
		session.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
		_test_node(GUILDHALL_SCENE, CampaignGraph.NodeType.GUILDHALL, "guildhall")
		_test_node(ARMORY_SCENE, CampaignGraph.NodeType.ARMORY, "armory")
		_test_placeholder()
		_test_camp()
		_test_view_compare()
		_test_view_detail()
		_test_regear_compare()
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


func _test_starting_offer() -> void:
	var screen: Control = _add(START_SCENE)
	var view: StartingOfferView = screen.call(&"get_view")
	var cards: Array[Button] = view.get_cards()
	if not cards.is_empty():
		cards[0].grab_focus()
	_test_access("starting offer", screen, ArmyView.Mode.VIEW)
	_check.call("starting offer: focus is back on the card it left", (
			not cards.is_empty() and cards[0].has_focus()
	))
	_remove(screen)


func _test_node(path: String, type: CampaignGraph.NodeType, where: String) -> void:
	if not Fixture.enter(_session().run, type):
		_check.call("%s: the map has one" % [where], false)
		return
	var screen: Control = _add(path)
	_test_access(where, screen, ArmyView.Mode.VIEW)
	_remove(screen)


func _test_placeholder() -> void:
	var session: CampaignSession = _session()
	if not Fixture.enter(session.run, CampaignGraph.NodeType.UNKNOWN):
		_check.call("placeholder: the map has an Unknown node", false)
		return
	session.run.events = EventRunState.new()
	session.run.flow.unknown = UnknownResolution.EVENT
	var screen: Control = _add(PLACEHOLDER_SCENE)
	_test_access("placeholder", screen, ArmyView.Mode.VIEW)
	session.run.flow.unknown = ""
	_remove(screen)


func _test_camp() -> void:
	var session: CampaignSession = _session()
	if not Fixture.enter(session.run, CampaignGraph.NodeType.CAMP):
		_check.call("camp: the map has a Camp", false)
		return
	var seat_run: SeatRun = session.run.seat_run(0)
	var lost: UnitInstance = seat_run.army.pop_back()
	lost.hp = 0
	seat_run.fallen.append(lost)
	var screen: Control = _add(CAMP_SCENE)
	_test_access("camp", screen, ArmyView.Mode.REGEAR)
	var army: ArmyView = screen.call(&"get_army_view")
	_press_key(KEY_U)
	var shown: PackedStringArray = []
	for row: UnitGearRow in army.get_rows():
		shown.append(row.unit_id)
	_check.call("camp: re-gear shows the living army only, no fallen unit", (
			shown.size() == seat_run.army.size() and not shown.has(lost.instance_id)
	), str(shown))
	_press_key(KEY_ESCAPE)
	_remove(screen)
	seat_run.fallen.erase(lost)
	lost.hp = UnitInstance.FULL_HP
	seat_run.army.append(lost)


# U, Army and L3 open the view in mode over screen; Esc, Close and B close it; H, the screen's
# own key, does nothing while it shows; the hints go back to the screen's.
func _test_access(where: String, screen: Control, mode: ArmyView.Mode) -> void:
	var army: ArmyView = screen.call(&"get_army_view")
	var hints: ScreenHints = screen.get_node(^"%ScreenHints")
	var before: StringName = hints.context
	_press_key(KEY_U)
	var opened: bool = army.visible and army.get_mode() == mode and hints.context == &"ARMY"
	_press_key(KEY_H)
	var kept: bool = army.visible and hints.context == &"ARMY"
	_press_key(KEY_ESCAPE)
	_check.call("%s (keys): U opens the army view; H is ignored; Esc closes it" % [where], (
			opened and kept and not army.visible and hints.context == before
			and not _root.get_tree().paused
	), "%s, %s; %s -> %s" % [opened, kept, before, hints.context])
	_click(screen.call(&"get_army_button") as Button)
	var clicked: bool = army.visible
	_click(army.get_close_button())
	_check.call("%s (mouse): Army opens the view; Close closes it" % [where], (
			clicked and not army.visible and hints.context == before
	), str(clicked))
	_press_pad(JOY_BUTTON_LEFT_STICK)
	var padded: bool = army.visible
	_press_pad(JOY_BUTTON_B)
	_check.call("%s (pad): L3 opens the view; B closes it, no pause menu" % [where], (
			padded and not army.visible and not _root.get_tree().paused
			and hints.context == before
	), str(padded))


func _test_view_compare() -> void:
	var session: CampaignSession = _session()
	Fixture.enter(session.run, CampaignGraph.NodeType.GUILDHALL)
	var seat_run: SeatRun = session.run.seat_run(0)
	var unit: UnitInstance = seat_run.army[1]
	var weapon: WeaponDefinition = unit.default_weapon(_catalog)
	var weapon_id: String = Fixture.give_weapon(seat_run, unit, weapon.id, session.ids)
	var coin: String = Fixture.add_to_convoy(seat_run, LUCKY_COIN, session.ids)
	var screen: Control = _add(GUILDHALL_SCENE)
	var army: ArmyView = screen.call(&"get_army_view")
	var hints: ScreenHints = screen.get_node(^"%ScreenHints")
	var compare: GearCompare = army.get_gear_compare()
	_press_key(KEY_U)
	var slot: GearSlotButton = _row_of(army, unit.instance_id).get_slot_button(Loadout.Slot.WEAPON)
	slot.grab_focus()
	_press_key(KEY_C)
	var title: String = CombatResultsModel.item_name(weapon, weapon_id)
	var opened: bool = (
			compare.visible and compare.get_title() == title
			and compare.get_weapon_compare().visible and not compare.get_comparison().visible
			and compare.get_note().is_empty() and hints.context == &"ARMY_COMPARE"
			and compare.get_close_button().has_focus()
	)
	_press_key(KEY_C)
	_check.call("view compare (keys): C on a held weapon compares it; C again closes, focus back", (
			opened and not compare.visible and army.visible and slot.has_focus()
			and hints.context == &"ARMY"
	), compare.get_title())
	_convoy_row(army, coin).get_scrap_button().grab_focus()
	_press_pad(JOY_BUTTON_X)
	var trinket: bool = (
			compare.visible and compare.get_comparison().visible
			and not compare.get_weapon_compare().visible
	)
	_press_pad(JOY_BUTTON_B)
	_check.call("view compare (pad): X on a convoy trinket shows its effects; B closes Compare", (
			trinket and not compare.visible and army.visible
	), compare.get_title())
	_click(slot)
	_click(army.get_compare_button())
	var clicked: bool = compare.visible and compare.get_title() == title
	_click(compare.get_close_button())
	_check.call("view compare (mouse): Compare compares the slot clicked; Close closes it", (
			clicked and not compare.visible and army.visible
	), compare.get_title())
	_press_key(KEY_ESCAPE)
	_remove(screen)
	ItemPlacement.put_item(unit, Loadout.Slot.WEAPON, "")
	seat_run.items.erase(weapon_id)


func _test_view_detail() -> void:
	var session: CampaignSession = _session()
	Fixture.enter(session.run, CampaignGraph.NodeType.GUILDHALL)
	var seat_run: SeatRun = session.run.seat_run(0)
	var unit: UnitInstance = seat_run.army[1]
	var next: UnitInstance = seat_run.army[2]
	unit.hp = HURT_HP
	var screen: Control = _add(GUILDHALL_SCENE)
	var army: ArmyView = screen.call(&"get_army_view")
	var hints: ScreenHints = screen.get_node(^"%ScreenHints")
	_press_key(KEY_U)
	var slot: GearSlotButton = _row_of(army, unit.instance_id).get_slot_button(Loadout.Slot.WEAPON)
	slot.grab_focus()
	_press_key(KEY_CTRL)
	var detail: UnitDetailPanel = army.get_unit_detail()
	var view: UnitDetailViewModel = null if detail == null else detail.get_view()
	_check.call("view detail (keys): Ctrl opens the focused unit's detail at its run HP", (
			detail != null and detail.visible and view != null
			and view.unit_id == unit.instance_id and view.hp == HURT_HP
			and army.get_detail_unit() == unit.instance_id
			and hints.context == &"ARMY_DETAIL"
	), "" if view == null else "%s %d" % [view.unit_id, view.hp])
	_press_key(KEY_E)
	var stepped: String = army.get_detail_unit()
	_press_key(KEY_Q)
	var back: String = army.get_detail_unit()
	_press_key(KEY_CTRL)
	_check.call("view detail (keys): E and Q step the units; Ctrl again closes, focus back", (
			stepped == next.instance_id and back == unit.instance_id
			and army.get_unit_detail() == null and army.get_detail_unit().is_empty()
			and army.visible and slot.has_focus() and hints.context == &"ARMY"
	), "%s, %s" % [stepped, back])
	_press_pad(JOY_BUTTON_LEFT_STICK)
	var padded: bool = army.get_detail_unit() == unit.instance_id
	_press_pad(JOY_BUTTON_B)
	_check.call("view detail (pad): L3 opens it; B closes it, the view still open", (
			padded and army.get_unit_detail() == null and army.visible
			and not _root.get_tree().paused
	))
	_click(army.get_details_button())
	detail = army.get_unit_detail()
	var clicked: bool = detail != null and army.get_detail_unit() == unit.instance_id
	if detail != null:
		_click(detail.get_close_button())
	_check.call("view detail (mouse): Details opens the focused unit's; its Close closes it", (
			clicked and army.get_detail_unit().is_empty() and army.visible
	))
	_press_key(KEY_ESCAPE)
	_remove(screen)
	unit.hp = UnitInstance.FULL_HP


func _test_regear_compare() -> void:
	var session: CampaignSession = _session()
	Fixture.enter(session.run, CampaignGraph.NodeType.CAMP)
	var seat_run: SeatRun = session.run.seat_run(0)
	var unit: UnitInstance = seat_run.army[1]
	var weapon: WeaponDefinition = unit.default_weapon(_catalog)
	var held_id: String = Fixture.give_weapon(seat_run, unit, weapon.id, session.ids)
	var moved_id: String = Fixture.add_to_convoy(seat_run, weapon.id, session.ids)
	var screen: Control = _add(CAMP_SCENE)
	var army: ArmyView = screen.call(&"get_army_view")
	var compare: GearCompare = army.get_gear_compare()
	_press_key(KEY_U)
	_convoy_row(army, moved_id).get_item_button().grab_focus()
	_press_key(KEY_ENTER)
	var carrying: bool = army.get_carrying() == moved_id
	_row_of(army, unit.instance_id).get_slot_button(Loadout.Slot.WEAPON).grab_focus()
	_press_key(KEY_C)
	var unit_name: String = CombatResultsModel.unit_name(
			session.ids, seat_run, unit.instance_id, _catalog
	)
	_check.call("re-gear compare: C weighs the item being moved against what the unit holds", (
			carrying and compare.visible
			and compare.get_title() == CombatResultsModel.item_name(weapon, moved_id)
			and compare.get_note() == "On %s" % [unit_name]
			and compare.get_weapon_compare().visible
	), "%s | %s" % [compare.get_title(), compare.get_note()])
	_press_key(KEY_ESCAPE)
	_check.call("re-gear compare: Esc closes Compare, the item still carried", (
			not compare.visible and army.visible and army.get_carrying() == moved_id
	))
	_press_key(KEY_ESCAPE)
	_press_key(KEY_ESCAPE)
	_remove(screen)
	ItemPlacement.put_item(unit, Loadout.Slot.WEAPON, "")
	seat_run.items.erase(held_id)
	seat_run.convoy.erase(moved_id)
	seat_run.items.erase(moved_id)


func _session() -> CampaignSession:
	return _service.get(&"session") as CampaignSession


# scene in a ScreenHost in the root at SCREEN_SIZE, laid out.
func _add(path: String) -> Control:
	var screen: Control = HostedScreen.add(_root, path, SCREEN_SIZE)
	_lay_out(HostedScreen.host_of(screen))
	return screen


func _remove(screen: Control) -> void:
	HostedScreen.remove(screen)


func _row_of(army: ArmyView, unit_id: String) -> UnitGearRow:
	for row: UnitGearRow in army.get_rows():
		if row.unit_id == unit_id:
			return row
	return null


func _convoy_row(army: ArmyView, item_id: String) -> ConvoyItemRow:
	for row: ConvoyItemRow in army.get_convoy_panel().get_rows():
		if row.item_id == item_id:
			return row
	return null


# Sorts the screen's containers twice, parents first, as a frame's deferred sort would.
func _lay_out(screen: Control) -> void:
	for _pass: int in 2:
		for node: Node in screen.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)


# A left click at the middle of control, its screen laid out first.
func _click(control: Control) -> void:
	if control == null:
		_check.call("click: the control exists", false, "")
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
