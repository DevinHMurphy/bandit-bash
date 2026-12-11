# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     victory_screen_cases.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## The victory screen as one layout, as the Victory board draws it, on a real solo run through the
## real SaveService and CampaignService at 1280×720: with 4 and with 8 units, the Grades, Battle
## report and Rewards panels side by side, tops lined up, inside the screen and none over another;
## the report's cards two to a line, every one shown or reached by its scroll; one press ending the
## play with each level-up as its card's chip; then the reward pick on the same screen (its row
## and the lost-picks note, its picker over the panels, which stay; Back returning to the row;
## Leave asking first, Stay keeping it). Containers are sorted by hand, as no frame passes.[br]
## Writes save files, so it runs only with a test user folder; it deletes user://saves/ before
## and after. It never names an autoload: they are reached as nodes.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/victory"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const OVERLAY_SCENE: String = "res://ui/campaign/victory/victory_overlay.tscn"

# The states cases' file too: each deletes the saves before and after it runs.
const SAVE_NUMBER: int = 3
const RUN_SEED: int = 0x0E5C

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

# The army sizes laid out: a starting army, and one grown past what fits without a scroll.
const ARMY_SIZES: Array[int] = [4, 8]

# How many units level up, from the first: each from level 1 to 2 on LEVEL_UP_XP.
const LEVELED: int = 2
const LEVEL_UP_XP: int = 150

# Every other unit's award: under a level.
const STEADY_XP: int = 10

# The report's cards per line, as the board draws them.
const COLUMNS: int = 2

# Layout passes over the containers: nested ones need one per level settled.
const LAYOUT_PASSES: int = 4

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the overlay is added and input is pushed.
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
	_check.call("victory screen: a new solo run starts", (
			err == OK and session != null and session.run.seat_run(0).army.size() >= LEVELED
	), error_string(err))
	if session != null and session.run.seat_run(0).army.size() >= LEVELED:
		for units: int in ARMY_SIZES:
			_test_layout(session, units)
		_test_reward_pick(session)
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# The three panels side by side and the report's cards two to a line, with units units; one
# press ends the play, each level-up on its card's chip.
func _test_layout(session: CampaignSession, units: int) -> void:
	_set_army(session, units)
	_stage(session)
	var overlay: VictoryOverlay = _open_overlay()
	overlay.skip()
	_lay_out(overlay)
	var panels: Array[Control] = [
		overlay.get_grade_stage(), overlay.get_recap_stage(), overlay.get_rewards_panel(),
	]
	var rects: Array[Rect2] = []
	for panel: Control in panels:
		rects.append(panel.get_global_rect())
	var screen: Rect2 = Rect2(Vector2.ZERO, SCREEN_SIZE).grow(1.0)
	var is_inside: bool = rects.all(func(rect: Rect2) -> bool: return screen.encloses(rect))
	var is_side_by_side: bool = (
			rects[0].end.x <= rects[1].position.x and rects[1].end.x <= rects[2].position.x
			and is_equal_approx(rects[0].position.y, rects[1].position.y)
			and is_equal_approx(rects[1].position.y, rects[2].position.y)
	)
	_check.call("one screen (%d units): Grades, report and Rewards side by side, on screen" % [
		units,
	], (
			panels.all(func(panel: Control) -> bool: return panel.is_visible_in_tree())
			and is_inside and is_side_by_side
	), "%s" % [rects])
	var cards: Array[UnitRecapRow] = overlay.get_recap_stage().get_rows()
	var lined_up: bool = cards.size() == units
	for i: int in cards.size():
		var place: Vector2 = cards[i].get_global_rect().position
		var first: Vector2 = cards[i - i % COLUMNS].get_global_rect().position
		lined_up = lined_up and is_equal_approx(place.y, first.y)
		if i % COLUMNS > 0:
			lined_up = lined_up and place.x > first.x
		if i >= COLUMNS:
			lined_up = lined_up and place.y > cards[i - COLUMNS].get_global_rect().position.y
	_check.call("one screen (%d units): the report's cards two to a line, in roster order" % [
		units,
	], lined_up, "%d cards" % [cards.size()])
	var scroll: ScrollContainer = overlay.get_recap_stage().get_scroll()
	var last: Rect2 = Rect2()
	if not cards.is_empty():
		last = cards[cards.size() - 1].get_global_rect()
	var shown: bool = scroll.get_global_rect().grow(1.0).encloses(last)
	var scrolls: bool = scroll.get_v_scroll_bar().max_value > scroll.size.y + 1.0
	_check.call("one screen (%d units): every card shows, or the report scrolls to it" % [units], (
			not cards.is_empty() and (shown or scrolls)
			and screen.encloses(scroll.get_global_rect())
	), "list %s, last %s, scrolls %s" % [scroll.get_global_rect(), last, scrolls])
	var chips: PackedStringArray = []
	for card: UnitRecapRow in cards:
		if card.is_level_reached():
			chips.append(card.get_level_text())
	_check.call("one screen (%d units): one press ends the play, each level-up a chip" % [units], (
			overlay.get_stage() == VictoryOverlay.Stage.REWARDS
			and chips == PackedStringArray(["Level 2", "Level 2"])
			and cards[0].get_gains_text().begins_with("Level 2: HP +1")
			and not cards[LEVELED].is_level_reached()
	), ", ".join(chips))
	_free(overlay)


# The item pick on the same screen: its row and the note, the picker over the panels, Back, and
# Leave asking first.
func _test_reward_pick(session: CampaignSession) -> void:
	_set_army(session, ARMY_SIZES[0])
	_stage(session)
	var overlay: VictoryOverlay = _open_overlay()
	overlay.skip()
	var rows: Array[RewardRow] = overlay.get_rewards_stage().get_rows()
	_check.call("reward pick: Rewards lists the item pick, the lost-picks note under it", (
			rows.size() == 1 and rows[0].get_title() == "Item pick"
			and overlay.is_lost_note_shown()
			and is_equal_approx(overlay.get_rewards_panel().modulate.a, 1.0)
	), "%d rows" % [rows.size()])
	if rows.size() != 1:
		_free(overlay)
		return
	rows[0].pressed.emit()
	var picker: RewardPicker = overlay.get_picker()
	_check.call("reward pick: its row opens the picker over the screen, the panels still there", (
			picker != null and overlay.get_stage() == VictoryOverlay.Stage.PICKING
			and overlay.get_grade_stage().is_visible_in_tree()
			and overlay.get_recap_stage().is_visible_in_tree()
	))
	_press_key(KEY_ESCAPE)
	_check.call("reward pick: Back closes the picker; the row stays open", (
			overlay.get_picker() == null and overlay.get_stage() == VictoryOverlay.Stage.REWARDS
			and overlay.get_rewards_stage().get_rows().size() == 1
	))
	overlay.get_primary_button().pressed.emit()
	var dialog: LeaveConfirmDialog = overlay.get_confirm_dialog()
	var asked: bool = (
			overlay.get_stage() == VictoryOverlay.Stage.CONFIRM_LEAVE and dialog.visible
			and dialog.get_question().contains("Item pick")
	)
	dialog.get_stay_button().pressed.emit()
	_check.call("reward pick: Leave with the pick open asks first; Stay keeps it", (
			asked and overlay.get_stage() == VictoryOverlay.Stage.REWARDS
			and not ItemPick.pending(session.run.seat_run(0)).is_resolved
	), dialog.get_question())
	_free(overlay)


# The seat's army made units long: extra units of the second unit's type join, or the last leave.
func _set_army(session: CampaignSession, units: int) -> void:
	var seat_run: SeatRun = session.run.seat_run(0)
	var type_id: String = seat_run.army[mini(1, seat_run.army.size() - 1)].unit_type_id
	while seat_run.army.size() < units:
		seat_run.army.append(UnitInstance.new(session.ids.next_unit_id(type_id), type_id))
	while seat_run.army.size() > units:
		seat_run.army.pop_back()


# The run put at a won combat's Results: every unit fought and earned XP, the first LEVELED of
# them reaching level 2; a weapon pick open.
func _stage(session: CampaignSession) -> void:
	var seat_run: SeatRun = session.run.seat_run(0)
	seat_run.pending_offers.erase(StartingOffer.OFFER_KEY)
	session.run.flow.stage = RunFlow.Stage.RESULTS
	var xp: Array = []
	var level_ups: Array = []
	var stats: Dictionary = {}
	for i: int in seat_run.army.size():
		var unit: UnitInstance = seat_run.army[i]
		var award: XpAward = XpAward.new()
		award.unit_id = unit.instance_id
		award.total = LEVEL_UP_XP if i < LEVELED else STEADY_XP
		award.personal = award.total
		unit.level = 2 if i < LEVELED else 1
		unit.xp = LEVEL_UP_XP - 100 if i < LEVELED else STEADY_XP
		xp.append(award.capture())
		if i < LEVELED:
			var reached: LevelUp = LevelUp.new()
			reached.unit_id = unit.instance_id
			reached.level = 2
			reached.gains = {CombatValue.Stat.HP: 1}
			level_ups.append(reached.capture())
		stats[unit.instance_id] = {"kills": 1, "damage_dealt": 5, "damage_taken": 4, "healed": 0}
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(), "xp": xp, "level_ups": level_ups, "stats": stats,
	}
	var pick: ItemPick = ItemPick.new()
	for item: ItemDefinition in ItemPick.items_for(ItemPick.Slot.WEAPON, _catalog).slice(0, 3):
		var item_id: String = session.ids.next_item_id(item.display_name)
		pick.offers.append(ItemPick.Offer.new(item.id, item_id))
	pick.store(seat_run)


func _open_overlay() -> VictoryOverlay:
	var scene: PackedScene = load(OVERLAY_SCENE)
	var overlay: VictoryOverlay = scene.instantiate()
	_root.add_child(overlay)
	overlay.open(0, false)
	return overlay


# Sorts the overlay's containers as frames would, fitting the report's list to its room between
# passes (deferred in play). Each pass first drops the cached minimum sizes, which a resize keeps
# (a wrapping label's height follows the width the last pass gave it), and tells of each change,
# deepest first, as frames would: the rows size themselves to their content on that signal.
func _lay_out(overlay: VictoryOverlay) -> void:
	var top: Control = overlay.get_node(^"%Root")
	var controls: Array[Node] = top.find_children("*", "Control", true, false)
	controls.reverse()
	for _pass: int in LAYOUT_PASSES:
		for node: Node in controls:
			var control: Control = node as Control
			control.update_minimum_size()
			control.minimum_size_changed.emit()
		for node: Node in top.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)
		overlay.get_recap_stage().call(&"_fit_list")


func _free(overlay: VictoryOverlay) -> void:
	_root.remove_child(overlay)
	overlay.free()


func _session() -> CampaignSession:
	return _service.get(&"session") as CampaignSession


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)
