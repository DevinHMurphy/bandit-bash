# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     key_recruit_screen_cases.gd
# Author:
# Created:  December 2, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## A Key combat's recruit pick on the Results screen ([KeyRecruitPicker]) for the ui/campaign
## suite, on real runs through the real SaveService and CampaignService at 1280×720, each pick
## staged by hand: its Rewards row (icon the first recruit's sprite) beside the heirloom, none on
## a Standard combat's; Leave refused on screen until the pick is resolved, then allowed; a take
## by keys through the row (the unit to replace, the commander greyed out); the hand-over by pad
## (opened at Best fit, B stepping back to the cards and out, Confirm placing the items); Skip by
## keys along the row's ends; one card by mouse, Back from the unit column; a take into room
## left; a quit and Continue showing the same pick. Co-op (local seat 1): the seat's own pick, its
## own Leave refused, then the teammate's open pick refusing it by name. A client's mirror shows
## its seat's own pick. No press here moves the run to another screen, so nothing changes scene.
## Writes save files, so it runs only with a test user folder; it deletes user://saves/ before
## and after. It never names an autoload: they are reached as nodes.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const Fixture = preload("res://tests/campaign/node_fixture.gd")
const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")

const RESULTS_SCENE: String = "res://ui/campaign/combat_results_screen.tscn"
const PICKER_SCENE: String = "res://ui/campaign/victory/key_recruit_picker.tscn"
const PANEL_SCENE: String = "res://ui/campaign/victory/recruit_pick_panel.tscn"

# The save file the cases write, in the test user folder only.
const SAVE_NUMBER: int = 3
const RUN_SEED: int = 0x5A3
# Two made-up Steam ids: the host's, then the teammate's.
const STEAM_IDS: Array[int] = [0x1111, 0x2222]

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

# SceneRouter.Screen.COMBAT_RESULTS: a case file can't name the autoload.
const SCREEN_COMBAT_RESULTS: int = 10

# Presses that may step focus along a column before it counts as stuck.
const MAX_STEPS: int = 8

# The recruits staged: the Sellsword wields the staged sword, the Archer can't.
const SELLSWORD: String = "sellsword"
const ARCHER: String = "archer"
const WARD: String = "ward"
const LANCER: String = "lancer"
const CHOPPER: String = "chopper"
const MILITIA: String = "militia"
const ARMING_SWORD: String = "arming_sword"
const LUCKY_COIN: String = "lucky_coin"

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null
var _catalog: EffectCatalog.Index = null

# The last note a picker settled with, by its resolved signal.
var _note: String = ""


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
	if _new_solo_run():
		_test_rows_and_leave()
		_test_take_by_key()
		_test_hand_over_by_pad()
		_test_skip_by_key()
		_test_one_card_by_mouse()
		_test_room()
		_test_resume()
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	if _new_coop_run():
		_test_coop()
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	_test_client_mirror()


# The pick's row beside the heirloom, its icon the first recruit's sprite; Leave refused on the
# screen while it is open, giving nothing up; a Standard combat's Results lists no pick.
func _test_rows_and_leave() -> void:
	var session: CampaignSession = _session()
	var seat_run: SeatRun = session.run.seat_run(0)
	_stage_heirloom(seat_run)
	_stage_pick(session, 0, PackedStringArray([SELLSWORD, ARCHER, WARD]))
	var screen: Control = _add(RESULTS_SCENE)
	var overlay: VictoryOverlay = screen.call(&"get_overlay")
	_to_rewards(overlay)
	var titles: PackedStringArray = _row_titles(overlay)
	var reward: KeyRecruitReward = _recruit_row(overlay).get_reward() as KeyRecruitReward
	var sprites: UnitSpriteTable = load(VictoryRewards.UNIT_SPRITES_PATH) as UnitSpriteTable
	_check.call("recruit pick: a Key combat's Rewards list it after the heirloom", (
			titles == PackedStringArray(["Heirloom", KeyRecruitReward.TITLE])
			and reward != null and reward.detail == KeyRecruitReward.DETAIL
			and sprites != null and reward.icon == sprites.sprite_for(SELLSWORD)
	), ", ".join(titles))
	overlay.get_primary_button().grab_focus()
	_press_key(KEY_ENTER)
	_check.call("recruit pick: Leave is refused on screen while it is open; nothing is given up", (
			overlay.get_stage() == VictoryOverlay.Stage.REWARDS
			and overlay.get_status_text()
			== "Can't do that: %s." % [KeyRecruitReward.LEAVE_PROBLEM]
			and not overlay.get_confirm_dialog().visible
			and KeyRecruit.is_open(seat_run) and KeyHeirloom.is_open(seat_run)
	), overlay.get_status_text())
	_remove(screen)
	seat_run.pending_offers.erase(KeyRecruit.OFFER_KEY)
	seat_run.pending_offers.erase(KeyHeirloom.OFFER_KEY)
	var plain: Control = _add(RESULTS_SCENE)
	var plain_overlay: VictoryOverlay = plain.call(&"get_overlay")
	_to_rewards(plain_overlay)
	_check.call("recruit pick: a Standard combat's Results list no recruit pick", (
			plain_overlay.get_stage() == VictoryOverlay.Stage.REWARDS
			and not _row_titles(plain_overlay).has(KeyRecruitReward.TITLE)
	), ", ".join(_row_titles(plain_overlay)))
	_remove(plain)


# By keys through the row: a card into a full army asks which unit leaves (the commander greyed
# out, the hints a column); a basic on its default leaves at once. Leave then asks about the
# heirloom alone.
func _test_take_by_key() -> void:
	var session: CampaignSession = _session()
	var seat_run: SeatRun = session.run.seat_run(0)
	_stage_heirloom(seat_run)
	var pick: KeyRecruit = _stage_pick(session, 0, PackedStringArray([SELLSWORD, ARCHER, WARD]))
	var militia: UnitInstance = _unit_of_type(seat_run, MILITIA)
	var screen: Control = _add(RESULTS_SCENE)
	var overlay: VictoryOverlay = screen.call(&"get_overlay")
	_to_rewards(overlay)
	_recruit_row(overlay).grab_focus()
	_press_key(KEY_ENTER)
	var picker: KeyRecruitPicker = overlay.get_picker() as KeyRecruitPicker
	if picker == null or militia == null:
		_check.call("recruit pick (keys): Enter on its row opens the picker", false)
		_remove(screen)
		return
	var cards: Array[RecruitOfferCard] = picker.get_pick_panel().get_cards()
	_check.call("recruit pick (keys): Enter on its row opens the cards, the first focused", (
			picker.get_step() == KeyRecruitPicker.Step.CARDS
			and _card_titles(cards) == PackedStringArray(["Sellsword", "Archer", "Ward"])
			and cards[0].has_focus() and overlay.get_hint_context() == &"PICK"
			and picker.get_pick_panel().get_question() == RecruitPickPanel.FULL_FORMAT % [
				seat_run.army.size(), RunOperations.max_army_size(seat_run, _catalog),
			]
	), ", ".join(_card_titles(cards)))
	_press_key(KEY_ENTER)
	var buttons: Array[Button] = picker.get_chooser().get_choice_buttons()
	var commander: Button = _starting(buttons, "Serjeant")
	_check.call("recruit pick (keys): a card asks which unit leaves; the commander greyed", (
			picker.get_step() == KeyRecruitPicker.Step.REPLACE
			and overlay.get_hint_context() == &"HEIRLOOM"
			and commander != null and commander.disabled
			and EventChooser.text_of(commander).contains("the commander never leaves the army")
	), EventChooser.text_of(commander) if commander != null else "no Serjeant")
	_step_to(buttons, "Militia", false)
	_press_key(KEY_ENTER)
	var joined: UnitInstance = seat_run.unit(pick.recruits[0].unit.instance_id)
	var after: KeyRecruit = KeyRecruit.pending(seat_run)
	_check.call("recruit pick (keys): a basic with no items leaves at once; the Sellsword joins", (
			after.is_resolved and after.taken == 0 and joined != null
			and seat_run.unit(militia.instance_id) == null
			and overlay.get_picker() == null
			and overlay.get_stage() == VictoryOverlay.Stage.REWARDS
			and overlay.get_status_text() == KeyRecruitPicker.TAKEN_FORMAT % ["Sellsword"]
			and _row_titles(overlay) == PackedStringArray(["Heirloom"])
	), overlay.get_status_text())
	overlay.get_primary_button().grab_focus()
	_press_key(KEY_ENTER)
	var dialog: LeaveConfirmDialog = overlay.get_confirm_dialog()
	_check.call("recruit pick: once it is resolved, Leave goes on (asking about the heirloom)", (
			overlay.get_stage() == VictoryOverlay.Stage.CONFIRM_LEAVE and dialog.visible
			and not LeaveNodeCommand.new(0).validate(session.run).contains("recruit")
	), overlay.get_status_text())
	dialog.get_stay_button().pressed.emit()
	_remove(screen)
	seat_run.pending_offers.erase(KeyHeirloom.OFFER_KEY)


# By pad: a card, then the Chopper holding a sword and a coin: the hand-over opens at Best fit;
# B steps back to the units, the cards and out, the pick still open. Again, Confirm places them.
func _test_hand_over_by_pad() -> void:
	var session: CampaignSession = _session()
	var seat_run: SeatRun = session.run.seat_run(0)
	var pick: KeyRecruit = _stage_pick(session, 0, PackedStringArray([SELLSWORD, ARCHER]))
	var chopper: UnitInstance = _unit_of_type(seat_run, CHOPPER)
	if chopper == null:
		_check.call("recruit pick (pad): the army holds a Chopper", false)
		return
	var sword: String = _give(session, chopper, ARMING_SWORD)
	var coin: String = _give(session, chopper, LUCKY_COIN)
	var picker: KeyRecruitPicker = _open_picker(0)
	_press_pad(JOY_BUTTON_A)
	_step_to(picker.get_chooser().get_choice_buttons(), "Chopper", true)
	_press_pad(JOY_BUTTON_A)
	var panel: EventHandOverPanel = picker.get_hand_over_panel()
	var best: Dictionary[String, int] = EventHandOver.best_fit(
			seat_run, chopper, pick.recruits[0], _catalog
	)
	var shown: Dictionary[String, int] = panel.get_hand_over()
	var at_best: bool = shown.size() == 2
	for item_id: String in shown:
		at_best = at_best and shown[item_id] == EventHandOver.place_of(best, item_id)
	_check.call("recruit pick (pad): the Chopper's items open at Best fit, the sword onto it", (
			picker.get_step() == KeyRecruitPicker.Step.HAND_OVER and at_best
			and panel.get_rows().size() == 2
			and shown.get(sword, -1) == Guildhall.HandOver.RECRUIT
			and picker.get_hint_context() == &"PICK"
	), str(shown))
	_press_pad(JOY_BUTTON_B)
	var first_back: KeyRecruitPicker.Step = picker.get_step()
	_press_pad(JOY_BUTTON_B)
	var second_back: KeyRecruitPicker.Step = picker.get_step()
	_press_pad(JOY_BUTTON_B)
	_check.call("recruit pick (pad): B steps back to the units, the cards, then out; still open", (
			first_back == KeyRecruitPicker.Step.REPLACE
			and second_back == KeyRecruitPicker.Step.CARDS
			and not picker.visible and KeyRecruit.is_open(seat_run)
			and seat_run.unit(chopper.instance_id) != null
			and not _root.get_tree().paused
	), "%d, %d" % [first_back, second_back])
	picker.open(null, 0)
	_press_pad(JOY_BUTTON_A)
	_step_to(picker.get_chooser().get_choice_buttons(), "Chopper", true)
	_press_pad(JOY_BUTTON_A)
	var choices: Array[Button] = panel.get_choice_buttons()
	choices[1].grab_focus()
	_press_pad(JOY_BUTTON_A)
	var joined: UnitInstance = seat_run.unit(pick.recruits[0].unit.instance_id)
	var coin_placed: bool = joined != null and joined.item_ids().has(coin)
	if EventHandOver.place_of(best, coin) == Guildhall.HandOver.CONVOY:
		coin_placed = seat_run.convoy.has(coin)
	_check.call("recruit pick (pad): Confirm sends it; the Sellsword holds the sword", (
			KeyRecruit.pending(seat_run).is_resolved and joined != null
			and joined.weapon_id == sword and coin_placed
			and seat_run.unit(chopper.instance_id) == null and not picker.visible
	), "%s; %s" % [choices[1].text, picker.get_status_text()])
	_remove(picker)


# By keys: the row's ends stop, down reaches Back and up returns; Skip resolves it, nobody joining.
func _test_skip_by_key() -> void:
	var session: CampaignSession = _session()
	var seat_run: SeatRun = session.run.seat_run(0)
	_stage_pick(session, 0, PackedStringArray([WARD, LANCER, ARCHER]))
	var army: PackedStringArray = _army_ids(seat_run)
	var picker: KeyRecruitPicker = _open_picker(0)
	var skip: Button = picker.get_pick_panel().get_skip_button()
	var first: RecruitOfferCard = picker.get_pick_panel().get_cards()[0]
	for _press: int in 4:
		_press_key(KEY_RIGHT)
	var at_end: bool = skip.has_focus()
	_press_key(KEY_DOWN)
	var at_back: bool = picker.get_back_button().has_focus()
	_press_key(KEY_UP)
	var at_first: bool = first.has_focus()
	_press_key(KEY_LEFT)
	_check.call("recruit pick (keys): right stops at Skip, down reaches Back, up the first card", (
			at_end and at_back and at_first and first.has_focus()
	), "end %s, back %s, first %s" % [at_end, at_back, at_first])
	skip.grab_focus()
	_press_key(KEY_ENTER)
	var after: KeyRecruit = KeyRecruit.pending(seat_run)
	_check.call("recruit pick (keys): Skip resolves it with nobody joining", (
			after.is_resolved and after.taken == KeyRecruit.NOT_TAKEN
			and _army_ids(seat_run) == army and not picker.visible
			and _note == KeyRecruitPicker.SKIPPED_TEXT
	), _note)
	_remove(picker)


# By mouse with one recruit: one card and Skip; Back from the unit column returns to the card, the
# picker's Back closes it; then a unit with no items is clicked and the recruit joins.
func _test_one_card_by_mouse() -> void:
	var session: CampaignSession = _session()
	var seat_run: SeatRun = session.run.seat_run(0)
	var pick: KeyRecruit = _stage_pick(session, 0, PackedStringArray([ARCHER]))
	var picker: KeyRecruitPicker = _open_picker(0)
	var cards: Array[RecruitOfferCard] = picker.get_pick_panel().get_cards()
	_check.call("recruit pick (mouse): a pick of one shows one card and Skip", (
			cards.size() == 1 and picker.get_pick_panel().get_skip_button().visible
	), str(cards.size()))
	_click(cards[0])
	var buttons: Array[Button] = picker.get_chooser().get_choice_buttons()
	_click(buttons[buttons.size() - 1])
	var back_to_cards: bool = picker.get_step() == KeyRecruitPicker.Step.CARDS
	_click(picker.get_back_button())
	_check.call("recruit pick (mouse): Back returns from the units to the card, then closes", (
			back_to_cards and not picker.visible and KeyRecruit.is_open(seat_run)
	))
	picker.open(null, 0)
	_click(picker.get_pick_panel().get_cards()[0])
	var leaving: UnitInstance = null
	for unit: UnitInstance in seat_run.army:
		if unit.instance_id != seat_run.commander_id and unit.item_ids().is_empty():
			leaving = unit
			break
	if leaving == null:
		_check.call("recruit pick (mouse): a unit holds no item", false)
		_remove(picker)
		return
	var title: String = RecruitOfferCard.title_of(leaving, _catalog)
	_click(_starting(picker.get_chooser().get_choice_buttons(), title))
	_check.call("recruit pick (mouse): a click on a unit with no items takes the recruit", (
			KeyRecruit.pending(seat_run).is_resolved
			and seat_run.unit(pick.recruits[0].unit.instance_id) != null
			and seat_run.unit(leaving.instance_id) == null
	), title)
	_remove(picker)


# With room left, a card takes the recruit at once: no unit leaves.
func _test_room() -> void:
	var session: CampaignSession = _session()
	var seat_run: SeatRun = session.run.seat_run(0)
	var leaving: UnitInstance = seat_run.army[seat_run.army.size() - 1]
	seat_run.army.erase(leaving)
	var size_before: int = seat_run.army.size()
	var pick: KeyRecruit = _stage_pick(session, 0, PackedStringArray([WARD]))
	var picker: KeyRecruitPicker = _open_picker(0)
	var question: String = picker.get_pick_panel().get_question()
	_press_key(KEY_ENTER)
	_check.call("recruit pick: with room left, a card takes the recruit at once", (
			question == RecruitPickPanel.ROOM_TEXT
			and KeyRecruit.pending(seat_run).is_resolved
			and seat_run.army.size() == size_before + 1
			and seat_run.unit(pick.recruits[0].unit.instance_id) != null
			and _note == KeyRecruitPicker.TAKEN_FORMAT % ["Ward"]
	), "%s; %s" % [question, _note])
	_remove(picker)


# Saved with the pick open, quit and continued: the same recruits, its row and its cards again.
func _test_resume() -> void:
	var session: CampaignSession = _session()
	var pick: KeyRecruit = _stage_pick(session, 0, PackedStringArray([SELLSWORD, WARD]))
	var ids: PackedStringArray = _recruit_ids(pick)
	_saves.call(&"save_checkpoint")
	_saves.call(&"close_save_file")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	var err: Error = _saves.call(&"continue_solo_run")
	var resumed: CampaignSession = _session()
	var again: KeyRecruit = (
			null if resumed == null or resumed.run == null
			else KeyRecruit.pending(resumed.run.seat_run(0))
	)
	if err != OK or again == null:
		_check.call("recruit pick (resume): the run continues with its pick", false, (
				error_string(err)
		))
		return
	var screen: Control = _add(RESULTS_SCENE)
	var overlay: VictoryOverlay = screen.call(&"get_overlay")
	_to_rewards(overlay)
	_recruit_row(overlay).grab_focus()
	_press_key(KEY_ENTER)
	var picker: KeyRecruitPicker = overlay.get_picker() as KeyRecruitPicker
	var titles: PackedStringArray = (
			PackedStringArray() if picker == null
			else _card_titles(picker.get_pick_panel().get_cards())
	)
	_check.call("recruit pick (resume): a quit and Continue shows the same pick again", (
			_recruit_ids(again) == ids and not again.is_resolved
			and titles == PackedStringArray(["Sellsword", "Ward"])
	), ", ".join(titles))
	_remove(screen)


# Co-op, local seat 1: its own pick and cards, its Leave refused on screen; once it skips, its
# Leave goes and the teammate's open pick refuses it by name.
func _test_coop() -> void:
	var session: CampaignSession = _session()
	var host: SeatRun = session.run.seat_run(0)
	var own: SeatRun = session.run.seat_run(1)
	_stage_pick(session, 0, PackedStringArray([WARD]))
	_stage_pick(session, 1, PackedStringArray([ARCHER, SELLSWORD]))
	var screen: Control = _add(RESULTS_SCENE)
	var overlay: VictoryOverlay = screen.call(&"get_overlay")
	_to_rewards(overlay)
	overlay.get_primary_button().pressed.emit()
	var refused_own: String = overlay.get_status_text()
	_recruit_row(overlay).grab_focus()
	_press_key(KEY_ENTER)
	var picker: KeyRecruitPicker = overlay.get_picker() as KeyRecruitPicker
	var titles: PackedStringArray = (
			PackedStringArray() if picker == null
			else _card_titles(picker.get_pick_panel().get_cards())
	)
	_check.call("co-op recruit pick: seat 1 sees its own cards; its open pick refuses its Leave", (
			titles == PackedStringArray(["Archer", "Sellsword"])
			and refused_own == "Can't do that: %s." % [KeyRecruitReward.LEAVE_PROBLEM]
	), "%s; %s" % [", ".join(titles), refused_own])
	if picker == null:
		_remove(screen)
		return
	picker.get_pick_panel().get_skip_button().grab_focus()
	_press_key(KEY_ENTER)
	_check.call("co-op recruit pick: seat 1's Skip settles its own pick, not the host's", (
			KeyRecruit.pending(own).is_resolved and KeyRecruit.is_open(host)
	))
	overlay.get_primary_button().pressed.emit()
	_check.call("co-op recruit pick: then its Leave goes; the teammate's open pick refuses it", (
			overlay.get_stage() == VictoryOverlay.Stage.REWARDS
			and overlay.get_status_text()
			== "Can't do that: Player 1 hasn't taken or skipped its recruit pick."
	), overlay.get_status_text())
	_remove(screen)


# A client's mirror of a host run at a Key combat's Results holds seat 1's own pick, and its
# rewards and cards show that one, never the host's.
func _test_client_mirror() -> void:
	var host: CampaignSession = Fixture.session(RUN_SEED, 2)
	if host.run == null or not Fixture.enter(host.run, CampaignGraph.NodeType.KEY):
		_check.call("client recruit pick: a 2-seat run inside a Key combat", false)
		host.close()
		return
	host.run.flow.stage = RunFlow.Stage.RESULTS
	for seat: int in host.seats:
		_stage_report(host.run.seat_run(seat))
	_stage_pick(host, 0, PackedStringArray([WARD]))
	var own: KeyRecruit = _stage_pick(host, 1, PackedStringArray([ARCHER, SELLSWORD]))
	var relay: NetRelayScript = NetRelayScript.new()
	var mirror: ClientMirror = ClientMirror.new(relay, host.rng.run_seed)
	var host_relay: NetRelayScript = NetRelayScript.new()
	host_relay._follow(host)
	var run_capture: Dictionary = host_relay._capture_run()
	host_relay._follow(null)
	host_relay.free()
	relay.sync_received.emit(run_capture, {}, [], SCREEN_COMBAT_RESULTS)
	var model: CombatResultsModel = (
			null if mirror.session == null else CombatResultsModel.build(mirror.session, 1)
	)
	var titles: PackedStringArray = []
	var has_row: bool = false
	if model != null and model.key_recruit != null:
		var panel: RecruitPickPanel = (load(PANEL_SCENE) as PackedScene).instantiate()
		_root.add_child(panel)
		panel.show_pick(model.key_recruit, mirror.session.run.seat_run(1), _catalog)
		titles = _card_titles(panel.get_cards())
		_root.remove_child(panel)
		panel.free()
		for reward: VictoryReward in VictoryRewards.build(model):
			has_row = has_row or reward is KeyRecruitReward
	_check.call("client recruit pick: the mirror shows seat 1 its own pick, row and cards", (
			model != null and model.key_recruit != null and has_row
			and _recruit_ids(model.key_recruit) == _recruit_ids(own)
			and titles == PackedStringArray(["Archer", "Sellsword"])
	), ", ".join(titles))
	mirror.close()
	relay.free()
	host.close()


# --- Runs and staging --------------------------------------------------------------------------


# A new solo run through SaveService on its default army, past its starting offer, inside a won
# Key combat's Results; false, checked, if none starts.
func _new_solo_run() -> bool:
	var err: Error = _saves.call(&"start_new_solo_run", RUN_SEED)
	var session: CampaignSession = _session()
	var ok: bool = err == OK and session != null and _enter_results(session)
	_check.call("recruit pick: a new solo run at a Key combat's Results", ok, error_string(err))
	return ok


# A new 2-seat host run, the local seat set to 1, inside a won Key combat's Results.
func _new_coop_run() -> bool:
	var ids: PackedInt64Array = []
	for steam_id: int in STEAM_IDS:
		ids.append(steam_id)
	var err: Error = _saves.call(&"start_new_multiplayer_run", ids)
	var session: CampaignSession = _session()
	var ok: bool = (
			err == OK and session != null and _service.call(&"set_local_seat", 1)
			and _enter_results(session)
	)
	_check.call("co-op recruit pick: a 2-seat host run at a Key combat's Results, seat 1 local", (
			ok
	), error_string(err))
	return ok


# Puts session inside a Key combat at its results, each seat's starting offer put aside and a
# won combat's report staged.
func _enter_results(session: CampaignSession) -> bool:
	if not Fixture.enter(session.run, CampaignGraph.NodeType.KEY):
		return false
	session.run.flow.stage = RunFlow.Stage.RESULTS
	for seat: int in session.seats:
		var seat_run: SeatRun = session.run.seat_run(seat)
		seat_run.pending_offers.erase(StartingOffer.OFFER_KEY)
		_stage_report(seat_run)
	return true


func _stage_report(seat_run: SeatRun) -> void:
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(), "xp": [], "level_ups": [],
	}


# A Key combat's heirloom offer for seat_run: the first it can draw.
func _stage_heirloom(seat_run: SeatRun) -> void:
	var offer: KeyHeirloom = KeyHeirloom.new()
	offer.heirloom_id = HeirloomDraw.candidates(seat_run, _catalog, HeirloomDraw.TIERS, false)[0]
	offer.store(seat_run)


# An open pick for seat of session, a recruit of each of types in order, at the army's level with
# no prefix, ids minted from the session.
func _stage_pick(session: CampaignSession, seat: int, types: PackedStringArray) -> KeyRecruit:
	var seat_run: SeatRun = session.run.seat_run(seat)
	var pick: KeyRecruit = KeyRecruit.new()
	for type_id: String in types:
		pick.recruits.append(RecruitOffer.make(
				_catalog, type_id, "", RecruitOffer.level_for(seat_run), session.ids
		))
	pick.store(seat_run)
	return pick


# A new item of content item_id in unit's slot for it, owned by its seat; its instance id.
func _give(session: CampaignSession, unit: UnitInstance, item_id: String) -> String:
	var seat_run: SeatRun = session.run.seat_run(0)
	var item: ItemInstance = ItemInstance.new(session.ids.next_item_id(item_id), item_id)
	seat_run.items[item.instance_id] = item
	ItemPlacement.put_item(unit, ItemPlacement.slot_for(_catalog.item(item_id)), item.instance_id)
	return item.instance_id


func _unit_of_type(seat_run: SeatRun, type_id: String) -> UnitInstance:
	for unit: UnitInstance in seat_run.army:
		if unit.unit_type_id == type_id:
			return unit
	return null


func _army_ids(seat_run: SeatRun) -> PackedStringArray:
	var ids: PackedStringArray = []
	for unit: UnitInstance in seat_run.army:
		ids.append(unit.instance_id)
	return ids


func _recruit_ids(pick: KeyRecruit) -> PackedStringArray:
	var ids: PackedStringArray = []
	for recruit: RecruitOffer in pick.recruits:
		ids.append(recruit.unit.instance_id)
	return ids


func _session() -> CampaignSession:
	return _service.get(&"session") as CampaignSession


# --- Screens -----------------------------------------------------------------------------------


# Grade, then the recap (no XP to fill), then Rewards.
func _to_rewards(overlay: VictoryOverlay) -> void:
	for _press: int in 2:
		overlay.get_primary_button().pressed.emit()


func _row_titles(overlay: VictoryOverlay) -> PackedStringArray:
	var titles: PackedStringArray = []
	for row: RewardRow in overlay.get_rewards_stage().get_rows():
		titles.append(row.get_title())
	return titles


# The recruit pick's row; null when none shows.
func _recruit_row(overlay: VictoryOverlay) -> RewardRow:
	for row: RewardRow in overlay.get_rewards_stage().get_rows():
		if row.get_reward() is KeyRecruitReward:
			return row
	return null


func _card_titles(cards: Array[RecruitOfferCard]) -> PackedStringArray:
	var titles: PackedStringArray = []
	for card: RecruitOfferCard in cards:
		titles.append(card.unit_title)
	return titles


# The picker on its own over the window, opened for seat, its settle note kept in _note.
func _open_picker(seat: int) -> KeyRecruitPicker:
	_note = ""
	var picker: KeyRecruitPicker = _add(PICKER_SCENE) as KeyRecruitPicker
	picker.resolved.connect(_on_picker_resolved)
	picker.open(null, seat)
	_lay_out(picker)
	return picker


# Presses down (the d-pad's with by_pad, else the arrow key) until the button of buttons starting
# with prefix has focus, or MAX_STEPS presses.
func _step_to(buttons: Array[Button], prefix: String, by_pad: bool) -> void:
	var target: Button = _starting(buttons, prefix)
	for _press: int in MAX_STEPS:
		if target == null or target.has_focus():
			return
		if by_pad:
			_press_pad(JOY_BUTTON_DPAD_DOWN)
		else:
			_press_key(KEY_DOWN)


func _starting(buttons: Array[Button], prefix: String) -> Button:
	for button: Button in buttons:
		if EventChooser.text_of(button).begins_with(prefix):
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


# Sorts the screen's containers twice, parents first, as a frame's deferred sort would. Before
# each pass every wrapping label is shaped again at its width and each picker row fits its
# content, as drawing and the frame's end would (a label laid out narrow keeps that wrap until
# drawn, which tests never do).
func _lay_out(screen: Control) -> void:
	for _pass: int in 2:
		for node: Node in screen.find_children("*", "Label", true, false):
			var label: Label = node as Label
			if label.autowrap_mode == TextServer.AUTOWRAP_OFF or label.text.is_empty():
				continue
			var text: String = label.text
			label.text = ""
			label.text = text
		for node: Node in screen.find_children("*", "Button", true, false):
			if node is UnitPickRow:
				(node as UnitPickRow).fit_content()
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


func _on_picker_resolved(note: String) -> void:
	_note = note
