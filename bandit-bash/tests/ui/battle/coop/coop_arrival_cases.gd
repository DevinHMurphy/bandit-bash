# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     coop_arrival_cases.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

extends RefCounted
## The co-op battle's follow-ups for the ui/input suite: the arrival banner alone (waiting behind
## a phase's banner, each motion mode, dropped under a result, each seat's tint readable) and the
## result banner's cover; a map's end never before turn 1, and its log line; the turn bar before
## turn 1 on a teammate's map; and, on real multiplayer battles through [code]SaveService[/code]
## and [code]CampaignService[/code], the arrival banner as a teammate's unit lands on the map
## viewed, for the host and a client's [ClientMirror], none on the sender's map or another map
## viewed, with the Victory banner hidden under the Send panel. Autoloads are reached as nodes.
## Runs only with a test user folder, as it writes save files.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

# Preloaded scripts used as types (gdscript.md, Naming).
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const NetHarness = preload("res://tests/net/harness/net_harness.gd")
const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")
const ThemeCases = preload("res://tests/ui/theme/theme_cases.gd")

const GAMEPLAY_SCENE: String = "res://ui/battle/gameplay.tscn"
const BANNER_SCENE: PackedScene = preload("res://ui/battle/hud/phase_banner.tscn")
const M1_PATH: String = "res://maps/standard/m1_greybox.tres"

# Any Steam ids: the first is the host's, one per seat.
const STEAM_BASE: int = 76561198000000001

# Any seed for the solo M1 run.
const SOLO_SEED: int = 0x5EED26

# A hold longer than any case, so the battle's end never routes inside one.
const LONG_HOLD: float = 600.0

# Settles of the board in a row before giving up on an enemy phase's playback.
const SETTLE_ROUNDS: int = 8

# Any words for the banner on its own; the HUD's come from CoopViewModel.arrival_texts().
const TITLE: String = "Player 2 sent help"
const NOTE: String = "Fighter arrives on your map"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null
var _screen: BattleScreen = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the screens are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")
	_service = root.get_node(^"CampaignService")


## Runs every case, each on its own run. Call only with a test user folder.
func run() -> void:
	var motion: Node = _root.get_node(^"Motion")
	var kept_reduced: bool = motion.get(&"reduced")
	var kept_instant: bool = motion.get(&"instant")
	motion.set(&"reduced", false)
	motion.set(&"instant", false)
	_test_banner_motion()
	_test_banner_result()
	_test_banner_tints()
	motion.set(&"reduced", kept_reduced)
	motion.set(&"instant", kept_instant)
	_test_turn_zero_end()
	_test_turn_bar_before_start()
	_test_host()
	_test_client()


# An arrival waits behind a phase's banner, then rises in its seat's tint as a phase's does: 250 ms
# rise of 16, 900 ms hold, 250 ms out; reduced: 100 ms fades, no rise; instant: ends at once.
func _test_banner_motion() -> void:
	var motion: Node = _root.get_node(^"Motion")
	var banner: PhaseBanner = BANNER_SCENE.instantiate()
	_root.add_child(banner)
	var tint: Control = banner.get_node(^"%Tint")
	var title: Label = banner.get_node(^"%Text")
	var icon: Label = banner.get_node(^"%Icon")
	banner.show_phase(PLAYER, 2)
	banner.show_arrival(1, TITLE, NOTE)
	var waits: bool = (
			banner.get_kind() == PhaseBanner.Kind.PLAYER and banner.get_queued_count() == 1
	)
	banner.skip()
	var normal: bool = (
			banner.get_kind() == PhaseBanner.Kind.ARRIVAL
			and banner.get_seat() == 1
			and banner.get_texts() == PackedStringArray([TITLE, NOTE])
			and tint.theme_type_variation == &"PhaseBannerKindArrival1"
			and title.theme_type_variation == &"PhaseBannerTitleArrival1"
			and icon.theme_type_variation == &"PhaseBannerIconArrival1"
			and icon.visible and icon.text == banner.icons[PhaseBanner.Kind.ARRIVAL]
			and banner.get_timing() == PackedFloat32Array([0.25, 0.9, 0.25])
			and is_equal_approx(banner.get_rise(), 16.0)
			and is_zero_approx(banner.modulate.a)
			and banner.is_moving()
			and not banner.is_instant()
			and banner.get_queued_count() == 0
	)
	banner.skip()
	var is_gone: bool = not banner.visible
	_check.call("arrival banner (normal): waits for the phase's, then rises in seat 1's tint", (
			waits and normal and is_gone
	), "waits %s, %s %s, %s, %s, rise %.0f, gone %s" % [
		waits, PhaseBanner.Kind.find_key(banner.get_kind()), banner.get_texts(),
		tint.theme_type_variation, banner.get_timing(), banner.get_rise(), is_gone,
	])
	motion.set(&"reduced", true)
	banner.show_arrival(2, TITLE, NOTE)
	var reduced: bool = (
			banner.get_kind() == PhaseBanner.Kind.ARRIVAL
			and banner.get_seat() == 2
			and banner.get_timing() == PackedFloat32Array([0.1, 0.9, 0.1])
			and is_zero_approx(banner.get_rise())
	)
	banner.skip()
	motion.set(&"reduced", false)
	_check.call("arrival banner (reduced): shown at once with nothing showing, 100 ms fades", (
			reduced and not banner.visible
	), "%s, rise %.0f" % [banner.get_timing(), banner.get_rise()])
	motion.set(&"instant", true)
	banner.show_arrival(3, TITLE, NOTE)
	var instant: bool = banner.is_instant() and banner.get_seat() == 3
	banner.skip()
	motion.set(&"instant", false)
	_check.call("arrival banner (instant): built to end in its first frame", (
			instant and not banner.visible
	), "instant %s, seat %d" % [banner.is_instant(), banner.get_seat()])
	banner.free()


# A result drops the arrivals waiting and any shown while it holds. The cover hides a result and
# gives it back fully shown; a result shown under it waits hidden; a phase's banner shows anyway.
func _test_banner_result() -> void:
	var banner: PhaseBanner = BANNER_SCENE.instantiate()
	_root.add_child(banner)
	banner.show_phase(PLAYER, 3)
	banner.show_arrival(0, TITLE, NOTE)
	var queued: int = banner.get_queued_count()
	banner.show_result(true)
	banner.show_arrival(0, TITLE, NOTE)
	_check.call("arrival banner: a result drops the arrivals waiting and those after it", (
			queued == 1
			and banner.get_queued_count() == 0
			and banner.get_kind() == PhaseBanner.Kind.VICTORY
			and banner.visible
	), "queued %d then %d, %s" % [
		queued, banner.get_queued_count(), PhaseBanner.Kind.find_key(banner.get_kind()),
	])
	banner.set_covered(true)
	var is_hidden: bool = not banner.visible and banner.is_covered()
	banner.set_covered(false)
	var is_back: bool = banner.visible and is_equal_approx(banner.modulate.a, 1.0)
	banner.set_covered(true)
	banner.clear()
	banner.show_result(true)
	var waits_hidden: bool = not banner.visible
	banner.show_phase(PLAYER, 4)
	var phase_shows: bool = banner.visible
	banner.show_result(false)
	banner.set_covered(false)
	var defeat_back: bool = (
			banner.visible
			and banner.get_kind() == PhaseBanner.Kind.DEFEAT
			and is_equal_approx(banner.modulate.a, 1.0)
	)
	_check.call("result banner: covered it hides, uncovered it shows fully; phases show anyway", (
			is_hidden and is_back and waits_hidden and phase_shows and defeat_back
	), "hidden %s, back %s, waits %s, phase %s, defeat back %s" % [
		is_hidden, is_back, waits_hidden, phase_shows, defeat_back,
	])
	banner.free()


# Each seat's arrival tint is its own, its word 4.5:1 or more on it over the banner's fill.
func _test_banner_tints() -> void:
	var banner: PhaseBanner = BANNER_SCENE.instantiate()
	_root.add_child(banner)
	var tint: Control = banner.get_node(^"%Tint")
	var title: Label = banner.get_node(^"%Text")
	var tints: Dictionary[StringName, bool] = {}
	var problems: PackedStringArray = []
	for seat: int in UiTokens.SEATS.size():
		banner.clear()
		banner.show_arrival(seat, TITLE, NOTE)
		var base: Color = (banner.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color
		var over: Color = (tint.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color
		var fill: Color = base.lerp(Color(over.r, over.g, over.b), over.a)
		var ratio: float = ThemeCases.contrast(title.get_theme_color(&"font_color"), fill)
		tints[tint.theme_type_variation] = true
		if ratio < ThemeCases.MIN_CONTRAST:
			problems.append("seat %d: %.2f:1" % [seat, ratio])
	banner.free()
	_check.call("arrival banner: each seat its own tint, its word readable on it", (
			problems.is_empty() and tints.size() == UiTokens.SEATS.size()
	), "; ".join(problems))


# BUG-117: no map ends before turn 1. M1 (Rout) in its opening swap, every enemy defeated: the
# objectives check ends nothing; Start runs turn 1's Phase Start, which ends it, logged on turn 1.
func _test_turn_zero_end() -> void:
	var tag: String = "a map's end before turn 1"
	var map: CombatMapDefinition = load(M1_PATH) as CombatMapDefinition
	var run: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, SOLO_SEED, PackedInt32Array([0])
	)
	var battle: CombatEncounter = null
	if map != null:
		battle = BattleViewCases.begin_m1(EffectCatalog.index(), map, run)
	if battle == null:
		_check.call("%s: M1 begins" % [tag], false)
		run.close()
		return
	var session: CombatSession = battle.get_session(0)
	var first_turn: int = session.state.turn
	for enemy_id: String in session.state.units_of(ENEMY):
		session.state.defeat(session.engine, enemy_id, "")
	Objectives.check(session)
	var is_held: bool = not session.is_finished and _ended_fact(session) == null
	battle.submit(StartCommand.new(0), session.session_id)
	battle.resolve_queued()
	var ended: CombatFact = _ended_fact(session)
	var line: String = ""
	if ended != null:
		var entries: Array[EventLogWriter.Entry] = EventLogWriter.new(session).write(ended)
		if not entries.is_empty():
			line = "".join(entries[0].pieces)
	_check.call("%s: none in the opening swap; the first is on turn 1, logged so" % [tag], (
			first_turn == 0
			and is_held
			and ended != null
			and ended.amount == 1
			and session.is_won
			and line == "Victory on turn 1"
	), "turn %d, held %s, ended %s, '%s'" % [
		first_turn, is_held, "on %d" % [ended.amount] if ended != null else "never", line,
	])
	run.close()


# BUG-116: before turn 1 the turn bar reads the opening swap on any map: the host's own while it
# swaps, and a teammate's still in its window once the host's has started.
func _test_turn_bar_before_start() -> void:
	var tag: String = "turn bar before turn 1"
	var run: CampaignSession = _start(2, true)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	var own: CombatSession = battle.session_of_seat(0)
	var mate: CombatSession = battle.session_of_seat(1)
	var bar: TurnBar = _screen.get_hud().get_turn_bar()
	var own_line: String = bar.get_status()
	_service.call(&"submit_combat", StartCommand.new(0), own.session_id)
	BattleViewCases.settle(_screen.get_view())
	_screen.view_map(mate.session_id)
	BattleViewCases.settle(_screen.get_view())
	var mate_line: String = bar.get_status()
	_check.call("%s: Opening swap on the host's map, then on a teammate's still swapping" % [tag], (
			own_line == "Opening swap"
			and own.state.turn == 1
			and mate.state.turn == 0
			and mate_line == "Opening swap"
	), "'%s', then turn %d / %d: '%s'" % [own_line, own.state.turn, mate.state.turn, mate_line])
	_finish()


# The host, 4 seats: its Victory banner hides under the Send panel and comes back as it closes.
# Its units land on frozen maps: none bannered on its own (the sender's) map, nor on another map
# viewed, nor once the receiving map is viewed after; on the receiving map viewed as they land,
# the Player Phase banner, then "You sent help" in seat 0's tint.
func _test_host() -> void:
	var tag: String = "coop arrival (host)"
	var run: CampaignSession = _start(4, false)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	var coop: CoopBattle = _screen.get_coop()
	var view: BattleView = _screen.get_view()
	var banner: PhaseBanner = _screen.get_hud().get_phase_banner()
	var own: CombatSession = battle.session_of_seat(0)
	_win(own, PLAYER)
	BattleViewCases.settle(view)
	coop.refresh()
	var panel: SendPanel = coop.get_send_panel()
	var is_under: bool = (
			panel.visible
			and banner.is_covered()
			and not banner.visible
			and banner.get_kind() == PhaseBanner.Kind.VICTORY
	)
	coop.close_panels()
	var is_back: bool = (
			not banner.is_covered() and banner.visible and is_equal_approx(banner.modulate.a, 1.0)
	)
	_check.call("%s: the Victory banner hides under the Send panel, back as it closes" % [tag], (
			is_under and is_back
	), "panel %s, under %s, back %s" % [panel.visible, is_under, is_back])

	var units: PackedStringArray = _units_of_seat(own, 0)
	if units.size() < 3:
		_check.call("%s: the host has 3 units to send" % [tag], false, str(units))
		_finish()
		return
	var first: CombatSession = battle.session_of_seat(1)
	var second: CombatSession = battle.session_of_seat(2)
	var third: CombatSession = battle.session_of_seat(3)
	for map: CombatSession in [first, second, third]:
		_freeze(map)
	var count: int = banner.get_shown_count()
	coop.send(PackedStringArray([units[0]]), own.session_id, first.session_id)
	BattleViewCases.settle(view)
	var on_sender: bool = (
			first.state.has_unit(units[0])
			and banner.get_shown_count() == count
			and banner.get_queued_count() == 0
	)
	_screen.view_map(third.session_id)
	BattleViewCases.settle(view)
	count = banner.get_shown_count()
	coop.send(PackedStringArray([units[1]]), own.session_id, second.session_id)
	BattleViewCases.settle(view)
	var on_other: bool = (
			second.state.has_unit(units[1])
			and banner.get_shown_count() == count
			and banner.get_queued_count() == 0
	)
	_screen.view_map(second.session_id)
	BattleViewCases.settle(view)
	var after_view: bool = (
			banner.get_shown_count() == count
			and banner.get_kind() != PhaseBanner.Kind.ARRIVAL
			and banner.get_queued_count() == 0
	)
	_check.call("%s: no banner on the sender's map, another map, or the map viewed after" % [tag], (
			on_sender and on_other and after_view
	), "sender's %s, another %s, after %s" % [on_sender, on_other, after_view])

	_screen.view_map(third.session_id)
	BattleViewCases.settle(view)
	coop.send(PackedStringArray([units[2]]), own.session_id, third.session_id)
	BattleViewCases.settle(view)
	var phase_first: bool = (
			banner.visible
			and banner.get_kind() == PhaseBanner.Kind.PLAYER
			and banner.get_queued_count() == 1
	)
	banner.skip()
	var expected: PackedStringArray = [
		"You sent help", "%s arrives" % [BattleText.name_of(third, units[2])],
	]
	var tint: Control = banner.get_node(^"%Tint")
	_check.call("%s: on the receiving map, the phase's banner, then the arrival's" % [tag], (
			third.state.has_unit(units[2])
			and phase_first
			and banner.visible
			and banner.get_kind() == PhaseBanner.Kind.ARRIVAL
			and banner.get_seat() == 0
			and banner.get_texts() == expected
			and tint.theme_type_variation == &"PhaseBannerKindArrival0"
	), "landed %s, phase first %s, %s %s seat %d" % [
		third.state.has_unit(units[2]), phase_first,
		PhaseBanner.Kind.find_key(banner.get_kind()), banner.get_texts(), banner.get_seat(),
	])
	_finish()


# The client (seat 1) on its mirror, viewing its own map: the host's unit, sent from its won map,
# lands at seat 1's next player Phase Start; the client's banner names the host and the unit.
func _test_client() -> void:
	var tag: String = "coop arrival (client)"
	_start_files()
	var steam_ids: PackedInt64Array = [STEAM_BASE, STEAM_BASE + 1]
	_saves.call(&"start_new_multiplayer_run", steam_ids)
	var host: CampaignSession = _service.get(&"session")
	if host == null or host.run == null:
		_check.call("%s: the run starts" % [tag], false)
		_finish()
		return
	for seat: int in host.seats:
		host.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	var harness: NetHarness = NetHarness.new(_root)
	var mirror: ClientMirror = null
	if harness.start(1):
		mirror = _rig(harness, host)
	var battle: CombatEncounter = null
	if mirror != null and _enter_battle(host, false) == OK:
		battle = host.encounter
		harness.step_until_idle()
		mirror.start()
		harness.step_until_idle()
	var copy: CampaignSession = null if mirror == null else mirror.session
	if battle == null or copy == null or copy.encounter == null:
		_check.call("%s: the mirror holds the battle" % [tag], false)
		_stop_rig(harness, mirror, host)
		return
	var own: CombatSession = battle.session_of_seat(0)
	var mate: CombatSession = battle.session_of_seat(1)
	_win(own, PLAYER)
	var units: PackedStringArray = _units_of_seat(own, 0)
	if units.is_empty():
		_check.call("%s: the host has a unit to send" % [tag], false)
		_stop_rig(harness, mirror, host)
		return
	var sent: String = units[0]
	battle.submit(
			SendUnitsCommand.new(0, PackedStringArray([sent]), mate.session_id), own.session_id
	)
	battle.resolve_queued()
	harness.step_until_idle()
	_service.set(&"session", copy)
	_service.call(&"set_local_seat", 1)
	_open_screen()
	var banner: PhaseBanner = _screen.get_hud().get_phase_banner()
	var mirrored: CombatSession = copy.encounter.get_session(mate.session_id)
	# The relays follow the host's session from setup, so its batches go out whatever the service
	# holds now.
	battle.submit(EndTurnCommand.new(1), mate.session_id)
	battle.resolve_queued()
	harness.step_until_idle()
	_settle_long(_screen.get_view())
	var phase_first: bool = (
			banner.get_kind() == PhaseBanner.Kind.PLAYER and banner.get_queued_count() == 1
	)
	banner.skip()
	var expected: PackedStringArray = [
		"Player 1 sent help", "%s arrives on your map" % [BattleText.name_of(mirrored, sent)],
	]
	_check.call("%s: the phase's banner, then the host's arrival on the client's own map" % [
		tag,
	], (
			mirrored.state.has_unit(sent)
			and phase_first
			and banner.visible
			and banner.get_kind() == PhaseBanner.Kind.ARRIVAL
			and banner.get_seat() == 0
			and banner.get_texts() == expected
	), "landed %s, phase first %s, %s %s seat %d" % [
		mirrored.state.has_unit(sent), phase_first,
		PhaseBanner.Kind.find_key(banner.get_kind()), banner.get_texts(), banner.get_seat(),
	])
	_stop_rig(harness, mirror, host)


# The COMBAT_ENDED session recorded; null when none.
func _ended_fact(session: CombatSession) -> CombatFact:
	for fact: CombatFact in session.engine.fact_log:
		if fact.kind == CombatFact.Kind.COMBAT_ENDED:
			return fact
	return null


# Settles view again and again while an enemy phase's playback outlasts one settle.
func _settle_long(view: BattleView) -> void:
	for _round: int in SETTLE_ROUNDS:
		if BattleViewCases.settle(view):
			return


# A new multiplayer run of seat_count seats, past its starting offers, inside its first floor-1
# Standard combat, its battle begun with every seat's opening swap as swap_window says, and the
# gameplay screen open on it. Null when any step failed.
func _start(seat_count: int, swap_window: bool) -> CampaignSession:
	_start_files()
	var steam_ids: PackedInt64Array = []
	for seat: int in seat_count:
		steam_ids.append(STEAM_BASE + seat)
	_saves.call(&"start_new_multiplayer_run", steam_ids)
	var run: CampaignSession = _service.get(&"session")
	if run == null or run.run == null:
		return null
	for seat: int in run.seats:
		run.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	if _enter_battle(run, swap_window) != OK:
		return null
	_open_screen()
	return run


# Votes run into its first floor-1 Standard combat and begins the battle, every seat's opening
# swap as swap_window says. Returns the begin's error.
func _enter_battle(run: CampaignSession, swap_window: bool) -> Error:
	for node: int in run.run.next_nodes():
		if run.run.graph.type_of(node) != CampaignGraph.NodeType.STANDARD:
			continue
		for seat: int in run.seats:
			_service.call(&"submit_command", RouteVoteCommand.for_session(run, seat, node))
		_service.call(&"submit_command", RouteDrawCommand.for_session(run))
		break
	if run.run.flow.stage != RunFlow.Stage.NODE:
		return ERR_UNCONFIGURED
	var request: CampaignSession.BattleRequest = run.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null:
		return ERR_CANT_CREATE
	for seat: int in run.seats:
		request.opening_swap[seat] = swap_window
	return _service.call(&"begin_battle", request)


# The gameplay screen on the run in progress, its end hold longer than any case.
func _open_screen() -> void:
	_screen = (load(GAMEPLAY_SCENE) as PackedScene).instantiate() as BattleScreen
	_screen.end_banner_time = LONG_HOLD
	_root.add_child(_screen)
	_screen.get_coop().send_offer_delay = 0.0
	BattleViewCases.settle(_screen.get_view())


func _close_screen() -> void:
	if is_instance_valid(_screen):
		_screen.free()
	_screen = null


func _start_files() -> void:
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", 1)


# Closes the screen and the save file and deletes the test saves; a run still on is abandoned.
func _finish() -> void:
	_close_screen()
	if _saves.call(&"has_multiplayer_campaign"):
		_saves.call(&"abandon_run", CampaignData.Mode.MULTIPLAYER)
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# A relay under each harness branch, seating the host and the client, and the client's mirror,
# not started; null when it can't be built.
func _rig(harness: NetHarness, host: CampaignSession) -> ClientMirror:
	var directory: SeatDirectory = SeatDirectory.new()
	directory.add_seat(CampaignData.HOST_SEAT, STEAM_BASE, harness.peer_id(0))
	directory.add_seat(1, STEAM_BASE + 1, harness.peer_id(1))
	var relays: Array[NetRelayScript] = []
	for index: int in harness.size():
		var relay: NetRelayScript = NetRelayScript.new()
		relay.name = &"NetRelay"
		harness.branch(index).add_child(relay)
		relay.seats = directory
		relays.append(relay)
	return ClientMirror.new(relays[1], host.rng.run_seed)


# Gives the service the host's session and seat back, then closes the rig and the run.
func _stop_rig(harness: NetHarness, mirror: ClientMirror, host: CampaignSession) -> void:
	_close_screen()
	if host != null:
		_service.set(&"session", host)
	_service.call(&"set_local_seat", CampaignData.HOST_SEAT)
	if mirror != null:
		mirror.close()
	harness.stop()
	_finish()


# Ends map's combat with winner on its turn now, as the objectives check would, sent as its own
# batch.
func _win(map: CombatSession, winner: CombatFact.CombatSide) -> void:
	var ended: CombatFact = CombatFact.new(CombatFact.Kind.COMBAT_ENDED)
	ended.side = winner
	ended.amount = map.state.turn
	map.engine.record(ended)
	map.flush("test end")


# Freezes map as a co-op map with no player unit left freezes: every player unit defeated, held
# after its enemy phase (CombatEncounter.is_frozen).
func _freeze(map: CombatSession) -> void:
	for unit_id: String in map.state.units_of(PLAYER):
		map.state.defeat(map.engine, unit_id, "")
	map.state.phase_side = ENEMY
	map.state.is_phase_ended = true


# The player units of seat on map, in state order.
func _units_of_seat(map: CombatSession, seat: int) -> PackedStringArray:
	var found: PackedStringArray = []
	for unit_id: String in map.state.units_of(PLAYER):
		if map.state.seat_of(unit_id) == seat:
			found.append(unit_id)
	return found
