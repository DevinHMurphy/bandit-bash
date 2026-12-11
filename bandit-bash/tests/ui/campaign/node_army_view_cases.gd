# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     node_army_view_cases.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## The army view on the event screen, Treasure and a combat's results (RF-098), for
## tests/ui/campaign/run_all.gd, on a real solo run through the real SaveService and
## CampaignService, at 1280×720: U, Army and L3 open it to view, Esc, Close and B close it, the
## screen's hints come back, and the screen reads none of its own keys while it shows. The event
## offers it only where its Army button shows (not in a chooser); the results only on Rewards, a
## press during the play ending the play and still opening it, the overlay dropping under the unit
## detail's layer while it shows so Details open over it. Writes save files, so it runs only with
## a test user folder; it deletes user://saves/ before and after. Names no autoload or EventPanel
## as a type: they are reached as nodes and calls.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const Fixture = preload("res://tests/campaign/node_fixture.gd")
const EventScreenFixture = preload("res://tests/ui/events/event_screen_fixture.gd")

const EVENT_SCENE: String = "res://ui/campaign/events/event_screen.tscn"
const TREASURE_SCENE: String = "res://ui/campaign/treasure_screen.tscn"
const RESULTS_SCENE: String = "res://ui/campaign/combat_results_screen.tscn"

# The save file the cases write, in the test user folder only; army_access_cases.gd uses it too,
# each deleting the saves before and after.
const SAVE_NUMBER: int = 2
const RUN_SEED: int = 0x0E33

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

# The level-up unit's XP award on the results, a level's worth.
const LEVEL_UP_XP: int = 100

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
	_check.call("node army: a new solo run starts", (
			err == OK and session != null
	), error_string(err))
	if session != null:
		session.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
		_test_event()
		_test_treasure()
		_test_results()
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# The event's cards, then its chooser, where Army hides and U does nothing.
func _test_event() -> void:
	var pool: EventPool = EventPool.new([EventScreenFixture.trials()])
	if not _open_event(pool):
		return
	var screen: Control = _add(EVENT_SCENE)
	screen.call(&"reopen", pool, _catalog)
	var panel: Control = screen.call(&"get_panel")
	# The event fixture's lay-out fits the cards and their wrapped labels, as a frame's end would.
	EventScreenFixture.new(_root).lay_out(panel)
	panel.call(&"focus_first")
	var army_button: Button = panel.call(&"get_army_button")
	_check.call("event: Army shows beside the cards, solo", (
			army_button.is_visible_in_tree() and army_button.focus_mode == Control.FOCUS_NONE
	), str(army_button.visible))
	var focused: Control = _root.gui_get_focus_owner()
	_test_access("event", screen, army_button)
	_check.call("event: focus is back on the card it left", (
			focused != null and focused.has_focus()
	), str(focused))
	var cards: Array = panel.call(&"get_cards")
	(cards[EventScreenFixture.STEADY_HAND] as Button).grab_focus()
	_press_key(KEY_ENTER)
	var army: ArmyView = screen.call(&"get_army_view")
	var in_chooser: bool = not army_button.is_visible_in_tree()
	_press_key(KEY_U)
	_check.call("event: in a chooser Army hides and U opens nothing", (
			in_chooser and not army.visible
	), "%s, %s" % [in_chooser, army.visible])
	_remove(screen)
	_session().run.flow.unknown = ""


func _test_treasure() -> void:
	if not Fixture.enter(_session().run, CampaignGraph.NodeType.TREASURE):
		_check.call("treasure: the map has a Treasure node", false)
		return
	var screen: Control = _add(TREASURE_SCENE)
	var open_button: Button = screen.call(&"get_open_button")
	open_button.grab_focus()
	var army_button: Button = screen.call(&"get_army_button")
	_check.call("treasure: Army shows in the chest's buttons, out of the focus order", (
			army_button.is_visible_in_tree() and army_button.focus_mode == Control.FOCUS_NONE
	))
	_test_access("treasure", screen, army_button)
	_check.call("treasure: focus is back on Open, the chest still shut", (
			open_button.has_focus() and open_button.text == "Open the chest"
	), open_button.text)
	_remove(screen)


# The results over a resumed run: Army out of reach in the play; U during it ends the play and
# opens the view; the overlay under the detail's layer while it shows; then the access cases.
func _test_results() -> void:
	_stage_results()
	var screen: Control = _open_results()
	var overlay: VictoryOverlay = screen.call(&"get_overlay")
	var army: ArmyView = overlay.get_army_view()
	var army_button: Button = overlay.get_army_button()
	var layer_before: int = overlay.layer
	_check.call("results: the play runs, Army out of reach", (
			overlay.is_playing() and army_button.disabled
			and army_button.focus_mode == Control.FOCUS_NONE
	), str(overlay.get_stage()))
	_press_key(KEY_U)
	_check.call("results: U during the play ends it and still opens the army view", (
			overlay.get_stage() == VictoryOverlay.Stage.REWARDS and army.visible
			and overlay.get_hint_context() == &"ARMY" and not army_button.disabled
	), "%s, %s" % [overlay.get_stage(), army.visible])
	_check.call("results: the overlay sits under the unit detail's layer while the view shows", (
			overlay.layer == VictoryOverlay.ARMY_LAYER
	), str(overlay.layer))
	army.get_rows()[0].get_slot_button(Loadout.Slot.WEAPON).grab_focus()
	_press_key(KEY_CTRL)
	var detail: UnitDetailPanel = army.get_unit_detail()
	var modal: CanvasLayer = null if detail == null else detail.get_node(^"%Modal") as CanvasLayer
	_check.call("results: Details open over the view, above the overlay", (
			detail != null and detail.visible and modal != null and modal.layer > overlay.layer
	), "" if modal == null else "%d over %d" % [modal.layer, overlay.layer])
	_press_key(KEY_ESCAPE)
	_press_key(KEY_ESCAPE)
	_check.call("results: closed, the overlay's layer and the Rewards hints come back", (
			not army.visible and overlay.layer == layer_before
			and overlay.get_hint_context() == &"REWARDS"
	), "%d, %s" % [overlay.layer, overlay.get_hint_context()])
	_test_access("results", overlay, army_button)
	_press_key(KEY_U)
	_press_key(KEY_U)
	_press_key(KEY_F)
	_check.call("results: while the view shows, the overlay's keys (U, F) do nothing", (
			army.visible and overlay.get_stage() == VictoryOverlay.Stage.REWARDS
			and overlay.get_picker() == null and overlay.get_hint_context() == &"ARMY"
	), str(overlay.get_stage()))
	_press_key(KEY_ESCAPE)
	_root.remove_child(screen)
	screen.free()


# U, Army and L3 open the view over screen (or the overlay); H, a key the screen reads, does
# nothing while it shows; Esc, Close and B close it, its hints back and no pause menu.
func _test_access(where: String, screen: Node, army_button: Button) -> void:
	var army: ArmyView = screen.call(&"get_army_view")
	var hints: ScreenHints = screen.get_node(^"%ScreenHints")
	var before: StringName = hints.context
	_press_key(KEY_U)
	var opened: bool = (
			army.visible and army.get_mode() == ArmyView.Mode.VIEW and hints.context == &"ARMY"
	)
	_press_key(KEY_H)
	var kept: bool = army.visible and hints.context == &"ARMY"
	_press_key(KEY_ESCAPE)
	_check.call("%s (keys): U opens the army view; H is ignored; Esc closes it" % [where], (
			opened and kept and not army.visible and hints.context == before
			and not _root.get_tree().paused
	), "%s, %s; %s -> %s" % [opened, kept, before, hints.context])
	_click(army_button)
	var clicked: bool = army.visible
	var at: Rect2 = army_button.get_global_rect()
	_click(army.get_close_button())
	_check.call("%s (mouse): Army opens the view; Close closes it" % [where], (
			clicked and not army.visible and hints.context == before
	), "%s; Army at %s" % [clicked, at])
	_press_pad(JOY_BUTTON_LEFT_STICK)
	var padded: bool = army.visible
	_press_pad(JOY_BUTTON_B)
	_check.call("%s (pad): L3 opens the view; B closes it, no pause menu" % [where], (
			padded and not army.visible and not _root.get_tree().paused
			and hints.context == before
	), str(padded))


# Enters a floor-1 node made Unknown and opens pool's event there, as the node does.
func _open_event(pool: EventPool) -> bool:
	var session: CampaignSession = _session()
	var node_id: int = session.run.graph.nodes_on_floor(1)[0]
	session.run.graph.set_node_type(node_id, CampaignGraph.NodeType.UNKNOWN)
	var entered: CampaignBatch = _service.call(
			&"submit_command", ChooseNodeCommand.new(0, node_id)
	)
	var command: OpenEventCommand = EventNode.open(
			session, pool, _catalog, CombatRewardRules.load_default()
	)
	var opened: CampaignBatch = _service.call(&"submit_command", command)
	var is_open: bool = (
			entered != null and not entered.is_rejected()
			and opened != null and not opened.is_rejected()
	)
	_check.call("setup: the event opens at an Unknown node", is_open)
	return is_open


# The run at a combat's results with one unit's level-up and the item pick open.
func _stage_results() -> void:
	var session: CampaignSession = _session()
	var seat_run: SeatRun = session.run.seat_run(0)
	session.run.flow.stage = RunFlow.Stage.RESULTS
	var leveled: UnitInstance = seat_run.army[0]
	leveled.level = 2
	var award: XpAward = XpAward.new()
	award.unit_id = leveled.instance_id
	award.total = LEVEL_UP_XP
	award.personal = LEVEL_UP_XP
	var reached: LevelUp = LevelUp.new()
	reached.unit_id = leveled.instance_id
	reached.level = 2
	reached.gains = {CombatValue.Stat.HP: 1}
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(),
		"xp": [award.capture()],
		"level_ups": [reached.capture()],
		"stats": {},
	}
	var pick: ItemPick = ItemPick.new()
	for item: ItemDefinition in ItemPick.items_for(ItemPick.Slot.WEAPON, _catalog).slice(0, 3):
		pick.offers.append(ItemPick.Offer.new(item.id, session.ids.next_item_id(item.display_name)))
	pick.store(seat_run)


# The Results screen over the saved run, which opens the sequence as a resumed run's.
func _open_results() -> Control:
	var scene: PackedScene = load(RESULTS_SCENE)
	var screen: Control = scene.instantiate()
	_root.add_child(screen)
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	screen.size = SCREEN_SIZE
	return screen


func _session() -> CampaignSession:
	return _service.get(&"session") as CampaignSession


# scene in a ScreenHost in the root at SCREEN_SIZE, laid out.
func _add(path: String) -> Control:
	var screen: Control = HostedScreen.add(_root, path, SCREEN_SIZE)
	_lay_out(HostedScreen.host_of(screen))
	return screen


func _remove(screen: Control) -> void:
	HostedScreen.remove(screen)


# Sorts the screen's containers twice, parents first, as a frame's deferred sort would.
func _lay_out(screen: Node) -> void:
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
