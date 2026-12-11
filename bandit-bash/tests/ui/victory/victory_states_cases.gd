# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     victory_states_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## The victory sequence's states on real runs through the real SaveService and CampaignService, at
## 1280×720: one pick (the play from Grade, skipped by one press to Rewards with one row, the
## level-up as its card's chip, a fallen unit's card); each card's HP on the shared HpBar, never a
## Block; a Key combat's three rows, its
## heirloom and recruits on RewardCards; a resumed run on Rewards once a reward is taken, else on
## Grade; co-op, its Leave a Ready, and a seat whose map was lost. Then the overlay's and the
## picker's enter and exit under normal, reduced and instant motion, every tween stepped by hand.
## Leaving is entered directly (the stage the run's Leave enters), so no route is queued.[br]
## Writes save files, so it runs only with a test user folder; it deletes user://saves/ before
## and after. It never names an autoload: they are reached as nodes.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/victory"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const MotionScript = preload("res://scripts/autoload/motion.gd")

const OVERLAY_SCENE: String = "res://ui/campaign/victory/victory_overlay.tscn"
const RESULTS_SCENE: String = "res://ui/campaign/combat_results_screen.tscn"

const SAVE_NUMBER: int = 3
const RUN_SEED: int = 0x5A7E
# Two made-up Steam ids: the host's, then the teammate's.
const STEAM_IDS: Array[int] = [0x1111, 0x2222]

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

# The hurt unit's HP after the combat: under any unit's maximum.
const HURT_HP: int = 3

# The level-up unit's XP award, taking it from level 1 at 0 to level 2 at 50.
const LEVEL_UP_XP: int = 150

# The motion modes the enter and exit run under.
const MODES: PackedStringArray = ["normal", "reduced", "instant"]

# The steps every tween is moved by: a first frame, then past a reduced fade but short of any
# PANEL or STAGE one. Units: seconds.
const FIRST_FRAME: float = 0.001
const PAST_REDUCED: float = 0.11

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null
var _motion: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the overlay is added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")
	_service = root.get_node(^"CampaignService")
	_motion = root.get_node(^"Motion")


## Runs every case. Call only with a test user folder.
func run() -> void:
	_catalog = EffectCatalog.index()
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	var err: Error = _saves.call(&"start_new_solo_run", RUN_SEED)
	var session: CampaignSession = _session()
	_check.call("victory states: a new solo run starts", (
			err == OK and session != null and session.run.seat_run(0).army.size() >= 3
	), error_string(err))
	if session != null and session.run.seat_run(0).army.size() >= 3:
		_test_one_pick(session)
		_test_key_combat(session)
		_test_resumed(session)
		for mode: String in MODES:
			_test_motion(session, mode)
		_set_mode("normal")
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	_test_coop()
	SaveFile.delete_folder("user://saves/")


# The play from Grade, skipped at once to Rewards with the one item pick: the level-up unit's
# chip, every standing unit's HP on its HpBar with no Block, the fallen unit's card with no HP.
func _test_one_pick(session: CampaignSession) -> void:
	var seat_run: SeatRun = session.run.seat_run(0)
	_stage(session, 0, true)
	var hurt: UnitInstance = seat_run.army[1]
	var hurt_max: int = hurt.stats(_catalog).get_int(CombatValue.Key.HP)
	var overlay: VictoryOverlay = _open_overlay(0)
	var primary: Button = overlay.get_primary_button()
	_check.call("one pick: Grade plays first on one screen; rewards clear, Leave out of reach", (
			overlay.get_stage() == VictoryOverlay.Stage.GRADE and overlay.is_playing()
			and overlay.get_title() == "Victory"
			and overlay.get_grade_stage().visible and overlay.get_recap_stage().visible
			and is_zero_approx(overlay.get_rewards_panel().modulate.a)
			and primary.text == "Leave" and primary.disabled
			and primary.focus_mode == Control.FOCUS_NONE
			and overlay.get_hint_context() == &"PLAY"
	), "%s / %d / %s" % [overlay.get_title(), overlay.get_stage(), primary.text])
	var rows: Array[UnitRecapRow] = overlay.get_recap_stage().get_rows()
	var by_id: Dictionary[String, UnitRecapRow] = {}
	for row: UnitRecapRow in rows:
		by_id[row.get_line().unit_id] = row
	var leveled_row: UnitRecapRow = by_id.get(seat_run.army[0].instance_id, null)
	var before: bool = leveled_row != null and not leveled_row.is_level_reached()
	overlay.skip()
	_check.call("level-up: one press ends the play; the unit's card shows the Level 2 chip", (
			before and overlay.get_stage() == VictoryOverlay.Stage.REWARDS
			and leveled_row.is_level_reached() and leveled_row.get_level_text() == "Level 2"
			and leveled_row.get_gains_text().begins_with("Level 2: HP +1")
	), "" if leveled_row == null else leveled_row.get_level_text())
	var hurt_row: UnitRecapRow = by_id.get(hurt.instance_id, null)
	var hurt_bar: HpBar = null if hurt_row == null else hurt_row.get_hp_bar()
	_check.call("hp: a hurt unit's row shows its HP after the combat on the HpBar, no Block", (
			hurt_bar != null and hurt_bar.is_visible_in_tree()
			and hurt_bar.hp == HURT_HP and hurt_bar.max_hp == hurt_max
			and hurt_bar.block == 0 and not hurt_bar.is_blocked()
			and hurt_row.get_hp_text() == UnitRecapRow.hp_text(HURT_HP, hurt_max)
	), "" if hurt_row == null else hurt_row.get_hp_text())
	var full_row: UnitRecapRow = by_id.get(seat_run.army[0].instance_id, null)
	var full_max: int = seat_run.army[0].stats(_catalog).get_int(CombatValue.Key.HP)
	_check.call("hp: an unhurt unit's bar is full; no row shows a Block", (
			full_row != null and full_row.get_hp_bar().hp == full_max
			and full_row.get_hp_bar().max_hp == full_max
			and rows.all(func(row: UnitRecapRow) -> bool: return row.get_hp_bar().block == 0)
	), "" if full_row == null else full_row.get_hp_text())
	var fallen_row: UnitRecapRow = by_id.get(seat_run.fallen[0].instance_id, null)
	_check.call("fallen: the fallen unit has its own row, tagged Fallen, with no HP or XP bar", (
			fallen_row != null and fallen_row.get_tag_text() == "Fallen"
			and not fallen_row.get_hp_bar().is_visible_in_tree()
			and not fallen_row.is_xp_shown()
	))
	var titles: PackedStringArray = _row_titles(overlay)
	_check.call("one pick: Rewards lists the item pick alone, Leave below, the lost-picks note", (
			overlay.get_stage() == VictoryOverlay.Stage.REWARDS
			and overlay.get_title() == "Victory" and titles == PackedStringArray(["Item pick"])
			and primary.text == "Leave" and not primary.disabled
			and overlay.is_lost_note_shown() and overlay.get_hint_context() == &"REWARDS"
	), ", ".join(titles))
	_free(overlay)
	_unstage_fallen(seat_run)


# A Key combat's rewards: the item pick, the heirloom and the recruit, its pickers on RewardCards.
func _test_key_combat(session: CampaignSession) -> void:
	var seat_run: SeatRun = session.run.seat_run(0)
	_stage(session, 0, false)
	var key: KeyHeirloom = KeyHeirloom.new()
	key.heirloom_id = HeirloomDraw.candidates(seat_run, _catalog, HeirloomDraw.TIERS, false)[0]
	key.store(seat_run)
	var recruit: KeyRecruit = KeyRecruit.roll(
			RngStream.new(RUN_SEED), seat_run, _catalog, session.ids
	)
	recruit.store(seat_run)
	var overlay: VictoryOverlay = _open_overlay(0)
	_to_rewards(overlay)
	var titles: PackedStringArray = _row_titles(overlay)
	titles.sort()
	_check.call("key combat: Rewards lists the item pick, the heirloom and the recruit", (
			titles == PackedStringArray(["Heirloom", "Item pick", "Recruit"])
	), ", ".join(titles))
	if titles.size() == 3:
		_row(overlay, "Heirloom").pressed.emit()
		var heirloom: KeyHeirloomPicker = overlay.get_picker() as KeyHeirloomPicker
		_check.call("key combat: the heirloom shows on a RewardCard, the heirloom's own", (
				heirloom != null and heirloom.get_card().get_kind() == RewardCard.Kind.HEIRLOOM
				and heirloom.get_card().get_heirloom() != null
				and heirloom.get_card().get_heirloom().id == key.heirloom_id
		))
		_press_key(KEY_ESCAPE)
		_row(overlay, "Recruit").pressed.emit()
		var recruits: KeyRecruitPicker = overlay.get_picker() as KeyRecruitPicker
		var cards: Array[RewardCard] = []
		if recruits != null:
			cards = recruits.get_pick_panel().get_cards()
		_check.call("key combat: each recruit shows on a RewardCard", (
				cards.size() == recruit.recruits.size()
				and cards.all(func(card: RewardCard) -> bool:
					return card.get_kind() == RewardCard.Kind.RECRUIT)
		), "%d cards" % [cards.size()])
		_press_key(KEY_ESCAPE)
	_free(overlay)
	seat_run.pending_offers.erase(KeyHeirloom.OFFER_KEY)
	seat_run.pending_offers.erase(KeyRecruit.OFFER_KEY)


# The Results screen reopens the sequence from the save: on Grade while nothing is taken, on
# Rewards once a reward is.
func _test_resumed(session: CampaignSession) -> void:
	var seat_run: SeatRun = session.run.seat_run(0)
	_stage(session, 0, false)
	var fresh: Control = _open_results()
	var fresh_overlay: VictoryOverlay = fresh.call(&"get_overlay")
	_check.call("resumed: nothing taken, it opens on Grade", (
			fresh_overlay != null and fresh_overlay.get_stage() == VictoryOverlay.Stage.GRADE
	))
	_free_screen(fresh)
	var pick: ItemPick = ItemPick.pending(seat_run)
	pick.is_resolved = true
	pick.taken = ItemPick.NOT_TAKEN
	pick.store(seat_run)
	var screen: Control = _open_results()
	var resumed: VictoryOverlay = screen.call(&"get_overlay")
	_check.call("resumed: once the pick is settled, it opens on Rewards, the row gone", (
			resumed != null and resumed.get_stage() == VictoryOverlay.Stage.REWARDS
			and _row_titles(resumed).is_empty()
			and resumed.get_primary_button().text == "Leave"
	))
	_free_screen(screen)


# The overlay fades in on open; the item picker rises in and fades out on Back; leaving fades the
# overlay out: each over its token under normal motion, a 100 ms fade with no move under
# reduced, and at once under instant.
func _test_motion(session: CampaignSession, mode: String) -> void:
	_set_mode(mode)
	_stage(session, 0, false)
	var overlay: VictoryOverlay = _open_overlay(0)
	var layer: Control = overlay.get_node(^"%Root")
	var at_open: float = layer.modulate.a
	_step_tweens(FIRST_FRAME)
	var first: float = layer.modulate.a
	_step_tweens(PAST_REDUCED)
	var later: float = layer.modulate.a
	_check.call("motion (%s): the overlay fades in from clear%s" % [mode, _expect(mode)], (
			is_zero_approx(at_open) and _matches(mode, first, later, 1.0)
	), "%.3f, %.3f, %.3f" % [at_open, first, later])
	_to_rewards(overlay)
	_finish_tweens()
	var rows: Array[RewardRow] = overlay.get_rewards_stage().get_rows()
	if rows.is_empty():
		_check.call("motion (%s): Rewards has the item pick's row" % [mode], false)
		_free(overlay)
		return
	rows[0].pressed.emit()
	var picker: RewardPicker = overlay.get_picker()
	var panel: Control = picker.get_node(RewardPicker.PANEL_PATH)
	var offset: float = panel.offset_transform_position.y
	_step_tweens(FIRST_FRAME)
	var picker_first: float = picker.modulate.a
	var offset_first: float = panel.offset_transform_position.y
	_step_tweens(PAST_REDUCED)
	var rises: bool = (
			is_equal_approx(offset, MotionScript.RISE_DISTANCE) and offset_first > 0.0
			and panel.offset_transform_position.y > 0.0
	)
	if mode == "reduced":
		rises = is_zero_approx(offset) and is_zero_approx(offset_first)
	elif mode == "instant":
		rises = is_zero_approx(offset_first)
	_check.call("motion (%s): the picker's panel rises in as it fades%s" % [mode, _expect(mode)], (
			rises and _matches(mode, picker_first, picker.modulate.a, 1.0)
	), "offset %.2f, %.2f; alpha %.3f, %.3f" % [
		offset, offset_first, picker_first, picker.modulate.a,
	])
	_press_key(KEY_ESCAPE)
	var shown: bool = picker.visible and picker.is_closing() and overlay.get_picker() == null
	var exit_from: float = picker.modulate.a
	_step_tweens(FIRST_FRAME)
	var exit_first: float = picker.modulate.a
	_step_tweens(PAST_REDUCED)
	var gone: bool = picker.is_queued_for_deletion()
	_check.call("motion (%s): Back fades the picker out, then frees it%s" % [mode, _expect(mode)], (
			shown and overlay.get_stage() == VictoryOverlay.Stage.REWARDS
			and _matches_exit(mode, exit_first, picker.modulate.a, exit_from)
			and gone == (mode != "normal")
	), "alpha %.3f, %.3f, %.3f; freed %s" % [exit_from, exit_first, picker.modulate.a, gone])
	_finish_tweens()
	overlay.call(&"_enter", VictoryOverlay.Stage.LEAVING)
	_step_tweens(FIRST_FRAME)
	var leave_first: float = layer.modulate.a
	_step_tweens(PAST_REDUCED)
	_check.call("motion (%s): leaving fades the overlay out%s" % [mode, _expect(mode)], (
			_matches_exit(mode, leave_first, layer.modulate.a, 1.0)
	), "%.3f, %.3f" % [leave_first, layer.modulate.a])
	_free(overlay)


# A 2-seat host run: seat 0's Rewards Leave is its Ready; seat 1, whose map was lost, opens on
# the loss and Leave alone.
func _test_coop() -> void:
	_saves.call(&"open_save_file", SAVE_NUMBER)
	var ids: PackedInt64Array = []
	for steam_id: int in STEAM_IDS:
		ids.append(steam_id)
	var err: Error = _saves.call(&"start_new_multiplayer_run", ids)
	var session: CampaignSession = _session()
	_check.call("co-op: a new 2-seat host run starts", (
			err == OK and session != null and session.seats == PackedInt32Array([0, 1])
	), error_string(err))
	if session == null:
		_saves.call(&"close_save_file")
		return
	session.run.seat_run(1).pending_offers.erase(StartingOffer.OFFER_KEY)
	_stage(session, 0, false)
	var host: VictoryOverlay = _open_overlay(0)
	_to_rewards(host)
	var primary: ReadyToggle = host.get_primary_button() as ReadyToggle
	_check.call("co-op: Rewards lists the seat's pick; Leave is its Ready, not yet pressed", (
			_row_titles(host) == PackedStringArray(["Item pick"])
			and primary.text == "Ready" and primary.solo_text == "Leave"
			and primary.toggle_mode and not primary.is_ready()
	), primary.text)
	_free(host)
	var lost: VictoryOverlay = _open_overlay(1)
	_check.call("co-op: a seat whose map was lost opens on the loss and Leave alone", (
			lost.get_stage() == VictoryOverlay.Stage.REWARDS
			and lost.get_title() == VictoryOverlay.LOST_TITLE
			and lost.get_status_text() == VictoryOverlay.LOST_TEXT
			and not lost.get_rewards_stage().visible and not lost.get_recap_stage().visible
	), lost.get_title())
	_free(lost)
	_saves.call(&"close_save_file")


# Seat seat's run put at a won combat's Results: a weapon pick, and a report. With level_up, the
# first unit levels up, the second is hurt and the third fell; every unit fought.
func _stage(session: CampaignSession, seat: int, level_up: bool) -> void:
	var seat_run: SeatRun = session.run.seat_run(seat)
	seat_run.pending_offers.erase(StartingOffer.OFFER_KEY)
	session.run.flow.stage = RunFlow.Stage.RESULTS
	var xp: Array = []
	var level_ups: Array = []
	var stats: Dictionary = {}
	if level_up:
		var leveled: UnitInstance = seat_run.army[0]
		leveled.level = 2
		leveled.xp = LEVEL_UP_XP - 100
		var award: XpAward = XpAward.new()
		award.unit_id = leveled.instance_id
		award.total = LEVEL_UP_XP
		award.personal = LEVEL_UP_XP
		xp.append(award.capture())
		var reached: LevelUp = LevelUp.new()
		reached.unit_id = leveled.instance_id
		reached.level = 2
		reached.gains = {CombatValue.Stat.HP: 1}
		level_ups.append(reached.capture())
		var hurt: UnitInstance = seat_run.army[1]
		hurt.hp = HURT_HP
		var steady: XpAward = XpAward.new()
		steady.unit_id = hurt.instance_id
		steady.total = 10
		steady.personal = 10
		xp.append(steady.capture())
		var fallen: UnitInstance = seat_run.army[2]
		seat_run.army.erase(fallen)
		seat_run.fallen.append(fallen)
		for unit: UnitInstance in [leveled, hurt, fallen]:
			stats[unit.instance_id] = {
				"kills": 1, "damage_dealt": 5, "damage_taken": 4, "healed": 0,
			}
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(), "xp": xp, "level_ups": level_ups, "stats": stats,
	}
	var pick: ItemPick = ItemPick.new()
	for item: ItemDefinition in ItemPick.items_for(ItemPick.Slot.WEAPON, _catalog).slice(0, 3):
		pick.offers.append(ItemPick.Offer.new(item.id, session.ids.next_item_id(item.display_name)))
	pick.store(seat_run)


# Puts the fallen unit back in the army at full HP, for the cases after the one-pick one.
func _unstage_fallen(seat_run: SeatRun) -> void:
	for unit: UnitInstance in seat_run.fallen.duplicate():
		seat_run.fallen.erase(unit)
		seat_run.army.append(unit)
	for unit: UnitInstance in seat_run.army:
		unit.hp = UnitInstance.FULL_HP


func _open_overlay(seat: int) -> VictoryOverlay:
	var scene: PackedScene = load(OVERLAY_SCENE)
	var overlay: VictoryOverlay = scene.instantiate()
	_root.add_child(overlay)
	overlay.open(seat, false)
	return overlay


# The Results screen over the saved run, which opens the sequence as a resumed run's.
func _open_results() -> Control:
	var scene: PackedScene = load(RESULTS_SCENE)
	var screen: Control = scene.instantiate()
	_root.add_child(screen)
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	screen.size = SCREEN_SIZE
	return screen


func _free_screen(screen: Control) -> void:
	_root.remove_child(screen)
	screen.free()


func _free(overlay: VictoryOverlay) -> void:
	_root.remove_child(overlay)
	overlay.free()


# The Rewards row titled title; a failed check and a fresh row when none is.
func _row(overlay: VictoryOverlay, title: String) -> RewardRow:
	for row: RewardRow in overlay.get_rewards_stage().get_rows():
		if row.get_title() == title:
			return row
	_check.call("rewards: a row titled %s" % [title], false)
	return RewardRow.new()


# From the play's start to Rewards, as one press does.
func _to_rewards(overlay: VictoryOverlay) -> void:
	overlay.skip()


func _row_titles(overlay: VictoryOverlay) -> PackedStringArray:
	var titles: PackedStringArray = []
	for row: RewardRow in overlay.get_rewards_stage().get_rows():
		titles.append(row.get_title())
	return titles


func _set_mode(mode: String) -> void:
	_motion.set(&"reduced", mode == "reduced")
	_motion.set(&"instant", mode == "instant")


# Moves every running tween on by seconds, as frames would.
func _step_tweens(seconds: float) -> void:
	for made: Tween in _root.get_tree().get_processed_tweens():
		if made.is_valid() and made.is_running():
			made.custom_step(seconds)


func _finish_tweens() -> void:
	for made: Tween in _root.get_tree().get_processed_tweens():
		if made.is_valid() and made.get_loops_left() >= 0:
			made.custom_step(999.0)


func _expect(mode: String) -> String:
	match mode:
		"reduced":
			return ", a 100 ms fade"
		"instant":
			return ", at once"
	return ", over its token"


# A fade in, read after the first frame and after PAST_REDUCED: normal still under way at both;
# reduced under way, then done; instant done at the first.
func _matches(mode: String, first: float, later: float, target: float) -> bool:
	match mode:
		"instant":
			return is_equal_approx(first, target)
		"reduced":
			return first < target and is_equal_approx(later, target)
	return first < 0.1 and later > first and later < target


# A fade out from start to 0: normal still under way at both reads; reduced done by the second;
# instant done at the first.
func _matches_exit(mode: String, first: float, later: float, start: float) -> bool:
	match mode:
		"instant":
			return is_zero_approx(first)
		"reduced":
			return first > 0.0 and is_zero_approx(later)
	return first > start - 0.1 and later < first and later > 0.0


func _session() -> CampaignSession:
	return _service.get(&"session") as CampaignSession


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)
