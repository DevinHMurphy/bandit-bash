# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     coop_frame_cases.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

extends RefCounted
## The co-op battle frame's words and places for the ui/input suite, on real multiplayer battles
## through the real [code]SaveService[/code] and [code]CampaignService[/code], for the host (seat
## 0) and a client (seat 1, on a [ClientMirror] over [code]NetHarness[/code]): the co-op bar's
## states (Maps · Yours, Maps · Player 2, a teammate's Aid called, Lower the call in the raised
## look, Player 2's unit); each Maps card's captions inside that card; the Send panel's picked and
## away counts, its Already sent rows (where, in the map owner's colour) and its rule note; and
## viewing a teammate's map drawing that map's darkness, not the seat's own.
## Autoloads are reached as nodes. Runs only with a test user folder, as it writes save files.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

# Preloaded scripts used as types (gdscript.md, Naming).
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const NetHarness = preload("res://tests/net/harness/net_harness.gd")
const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")

const GAMEPLAY_SCENE: String = "res://ui/battle/gameplay.tscn"
const SEND_PANEL_SCENE: String = "res://ui/battle/coop/send_panel.tscn"

# Any Steam ids: the first is the host's, one per seat.
const STEAM_BASE: int = 76561198000000001

# A hold longer than any case, so the battle's end never routes inside one.
const LONG_HOLD: float = 600.0

# The send panel's rule notes, as it words them.
const RULE_OPEN: String = "Any map still being fought can take units. You send once."
const RULE_FROZEN: String = "While a map is frozen, only a frozen map can take units."

# Darkness put on the maps by hand: a teammate's map flooded, the seat's own dry.
const FLOODED: Dictionary[Vector2i, WhileLayerCondition.Layer] = {
	Vector2i(1, 1): WhileLayerCondition.Layer.DUSK,
	Vector2i(2, 1): WhileLayerCondition.Layer.GLOOM,
}

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER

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
	_test_host_bar()
	_test_host_captions()
	_test_host_sent()
	_test_host_darkness()
	_test_client()


# The host's bar: Maps · Yours on its own map; Maps · Player 2 beside seat 1's colour on the
# teammate's; the teammate's call adds Aid called; its own call raised reads Lower the call in the
# raised look; a seat-1 unit reads Player 2's unit.
func _test_host_bar() -> void:
	var tag: String = "coop frame (host): the bar"
	var run: CampaignSession = _start(2)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	var coop: CoopBattle = _screen.get_coop()
	var bar: CoopBar = coop.get_bar()
	var mate: CombatSession = battle.session_of_seat(1)
	coop.refresh()
	var own_text: String = bar.get_maps_text()
	var own_seat: int = bar.get_maps_seat()
	_screen.view_map(mate.session_id)
	coop.refresh()
	var mate_text: String = bar.get_maps_text()
	var mate_seat: int = bar.get_maps_seat()
	battle.submit(CallForAidCommand.new(1, true), mate.session_id)
	battle.resolve_queued()
	coop.refresh()
	var called_text: String = bar.get_maps_text()
	var is_marked: bool = bar.is_aid_mark_shown()
	var hud: BattleHud = _screen.get_hud()
	var unit_id: String = _unit_of_seat(mate, 1)
	hud.get_unit_panel().show_unit(HudViewModel.unit_view(mate, unit_id))
	var owner: String = hud.get_unit_panel().get_owner_text()
	_check.call("%s: Maps · Yours, Maps · Player 2 in its colour, Aid called, Player 2's unit" % [
		tag,
	], (
			own_text == "Maps · Yours"
			and own_seat == 0
			and mate_text == "Maps · Player 2"
			and mate_seat == 1
			and called_text == "Maps · Player 2 · Aid called"
			and is_marked
			and owner == "Player 2's unit"
	), "'%s' (%d), '%s' (%d), '%s', '%s'" % [
		own_text, own_seat, mate_text, mate_seat, called_text, owner,
	])
	_screen.view_map(battle.session_of_seat(0).session_id)
	coop.refresh()
	var aid: AidButton = bar.get_aid_button()
	var lowered_type: StringName = aid.theme_type_variation
	var lowered_text: String = aid.text
	coop.request_aid(true)
	coop.refresh()
	_check.call("%s: its own call raised reads Lower the call, in the raised look" % [tag], (
			battle.is_aid_called(battle.session_of_seat(0).session_id)
			and lowered_text == "Call for aid"
			and aid.text == "Lower the call"
			and aid.theme_type_variation == &"CoopAidRaised"
			and lowered_type != &"CoopAidRaised"
	), "'%s' (%s) to '%s' (%s)" % [
		lowered_text, lowered_type, aid.text, aid.theme_type_variation,
	])
	_finish()


# Each Maps card carries its own captions (viewing, aid, units there), inside its own rect, so
# none reads as the next card's heading.
func _test_host_captions() -> void:
	var tag: String = "coop frame (host): Maps captions"
	var run: CampaignSession = _start(4)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	var coop: CoopBattle = _screen.get_coop()
	var mate: CombatSession = battle.session_of_seat(2)
	battle.submit(CallForAidCommand.new(2, true), mate.session_id)
	battle.resolve_queued()
	coop.refresh()
	coop.open_maps()
	_lay_out(_screen)
	_check.call("%s: every caption sits inside its own card" % [tag], (
			_captions_inside(coop.get_maps_panel().get_rows(), mate.session_id)
	), _caption_detail(coop.get_maps_panel().get_rows()))
	coop.close_panels()
	_finish()


# After the win the host sends a unit onto a teammate's map; with a map frozen later it may send
# again, and the panel lists the first unit under Already sent, on its way to that map in its
# owner's colour, with the counts and the frozen rule; a unit landed on a frozen map then reads
# On Player 2's map.
func _test_host_sent() -> void:
	var tag: String = "coop frame (host): Send"
	var run: CampaignSession = _start(3)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	var coop: CoopBattle = _screen.get_coop()
	var own: CombatSession = battle.session_of_seat(0)
	_win(own, PLAYER)
	BattleViewCases.settle(_screen.get_view())
	coop.refresh()
	var panel: SendPanel = coop.get_send_panel()
	var first_heading: String = panel.get_units_heading().text
	var first_note: String = panel.get_rule_note()
	var no_sent: bool = panel.get_sent_rows().is_empty() and not panel.get_sent_heading().visible
	var rows: Array[SendUnitRow] = panel.get_unit_rows()
	if rows.size() < 2:
		_check.call("%s: the panel lists the seat's units" % [tag], false, str(rows.size()))
		_finish()
		return
	_click(rows[0])
	var picked_heading: String = panel.get_units_heading().text
	_check.call("%s: Your units counts picked and away; the open rule note" % [tag], (
			panel.visible
			and first_heading == "Your units · 0 picked · 0 away"
			and picked_heading == "Your units · 1 picked · 0 away"
			and first_note == RULE_OPEN
			and no_sent
	), "'%s', '%s', '%s'" % [first_heading, picked_heading, first_note])
	var travelling: String = rows[0].unit_id
	var far: CombatSession = battle.session_of_seat(2)
	coop.send(PackedStringArray([travelling]), own.session_id, far.session_id)
	coop.refresh()
	var frozen: CombatSession = battle.session_of_seat(1)
	_freeze(frozen)
	coop.refresh()
	var is_open: bool = coop.open_send()
	var sent: Array[SentUnitRow] = panel.get_sent_rows()
	var where: String = "" if sent.is_empty() else sent[0].get_where_text()
	var where_seat: int = -1 if sent.is_empty() else sent[0].get_where_seat()
	_check.call("%s: Already sent lists the unit on its way, in the map owner's colour" % [tag], (
			is_open
			and sent.size() == 1
			and panel.get_sent_heading().visible
			and panel.get_sent_heading().text == "Already sent"
			and where == "On its way to Player 3's map"
			and where_seat == 2
			and panel.get_units_heading().text == "Your units · 0 picked · 1 away"
			and panel.get_rule_note() == RULE_FROZEN
			and panel.get_rule().visible
	), "open %s, %d sent, '%s' (%d), '%s', '%s'" % [
		is_open, sent.size(), where, where_seat, panel.get_units_heading().text,
		panel.get_rule_note(),
	])
	var landing: String = ""
	if not panel.get_unit_rows().is_empty():
		landing = panel.get_unit_rows()[0].unit_id
	coop.send(PackedStringArray([landing]), own.session_id, frozen.session_id)
	coop.refresh()
	_freeze(far)
	coop.refresh()
	coop.open_send()
	var wheres: PackedStringArray = []
	for row: SentUnitRow in panel.get_sent_rows():
		wheres.append("%s (%d)" % [row.get_where_text(), row.get_where_seat()])
	_check.call("%s: a unit landed on a teammate's map reads On that map" % [tag], (
			not landing.is_empty()
			and frozen.state.has_unit(landing)
			and wheres.has("On Player 2's map (1)")
	), ", ".join(wheres))
	_finish()


# The host views a teammate's flooded map: the overlay draws that map's darkness; back on its own
# dry map it draws none (BUG-099).
func _test_host_darkness() -> void:
	var tag: String = "coop frame (host): darkness"
	var run: CampaignSession = _start(2)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	_check_darkness(tag, battle.session_of_seat(0), battle.session_of_seat(1))
	_finish()


# The client (seat 1) on its mirror: its bar, the host's call, the Maps captions, the Send panel's
# counts and Already sent row on the mirror's state, and the host's flooded map's darkness.
func _test_client() -> void:
	var tag: String = "coop frame (client)"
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
		_stop_rig(harness, mirror)
		return
	_service.call(&"submit_combat", CallForAidCommand.new(0, true), 0)
	harness.step_until_idle()
	_service.set(&"session", copy)
	_service.call(&"set_local_seat", 1)
	_open_screen()
	var coop: CoopBattle = _screen.get_coop()
	var bar: CoopBar = coop.get_bar()
	coop.refresh()
	var own_text: String = bar.get_maps_text()
	var own_seat: int = bar.get_maps_seat()
	var host_map: CombatSession = copy.encounter.session_of_seat(0)
	_screen.view_map(host_map.session_id)
	coop.refresh()
	var host_text: String = bar.get_maps_text()
	var host_seat: int = bar.get_maps_seat()
	_check.call("%s: Maps · Yours with the host's call, then Maps · Player 1" % [tag], (
			own_text == "Maps · Yours · Aid called"
			and own_seat == 1
			and host_text == "Maps · Player 1 · Aid called"
			and host_seat == 0
	), "'%s' (%d), '%s' (%d)" % [own_text, own_seat, host_text, host_seat])
	_screen.view_map(copy.encounter.session_of_seat(1).session_id)
	coop.refresh()
	coop.open_maps()
	_lay_out(_screen)
	_check.call("%s: every Maps caption sits inside its own card" % [tag], (
			_captions_inside(coop.get_maps_panel().get_rows(), host_map.session_id)
	), _caption_detail(coop.get_maps_panel().get_rows()))
	coop.close_panels()
	_check_darkness(tag, copy.encounter.session_of_seat(1), host_map)
	_close_screen()

	_service.set(&"session", host)
	_win(battle.session_of_seat(1), PLAYER)
	var ids: PackedStringArray = []
	for unit_id: String in battle.session_of_seat(1).state.units_of(PLAYER):
		if battle.session_of_seat(1).state.seat_of(unit_id) == 1 and ids.is_empty():
			ids.append(unit_id)
	battle.submit(
			SendUnitsCommand.new(1, ids, battle.session_of_seat(0).session_id),
			battle.session_of_seat(1).session_id
	)
	battle.resolve_queued()
	harness.step_until_idle()
	var panel: SendPanel = (load(SEND_PANEL_SCENE) as PackedScene).instantiate() as SendPanel
	_root.add_child(panel)
	panel.open(copy.encounter, 1)
	var sent: Array[SentUnitRow] = panel.get_sent_rows()
	var where: String = "" if sent.is_empty() else sent[0].get_where_text()
	var where_seat: int = -1 if sent.is_empty() else sent[0].get_where_seat()
	_check.call("%s: the mirror's Send panel lists the unit sent, on its way, 1 away" % [tag], (
			not ids.is_empty()
			and copy.encounter.units_in_transit().has(ids[0])
			and sent.size() == 1
			and where == "On its way to Player 1's map"
			and where_seat == 0
			and panel.get_units_heading().text.ends_with("· 0 picked · 1 away")
	), "%s in transit %s, '%s' (%d), '%s'" % [
		ids, copy.encounter.units_in_transit(), where, where_seat,
		panel.get_units_heading().text,
	])
	panel.free()
	_service.call(&"set_local_seat", CampaignData.HOST_SEAT)
	_stop_rig(harness, mirror)


# Floods mate's map and dries own's, then views each on the open screen: the overlay draws the
# viewed map's darkness each time.
func _check_darkness(tag: String, own: CombatSession, mate: CombatSession) -> void:
	own.state.map.darkness.layers.clear()
	mate.state.map.darkness.layers.clear()
	for tile: Vector2i in FLOODED:
		mate.state.map.darkness.layers[tile] = FLOODED[tile]
	_screen.view_map(mate.session_id)
	BattleViewCases.settle(_screen.get_view())
	var overlay: DarknessOverlay = _screen.get_view().get_darkness()
	var on_mate: Array[Vector2i] = overlay.drawn_tiles()
	on_mate.sort()
	var layers_match: bool = true
	for tile: Vector2i in FLOODED:
		layers_match = layers_match and overlay.layer_at(tile) == FLOODED[tile]
	_screen.view_map(own.session_id)
	BattleViewCases.settle(_screen.get_view())
	var on_own: Array[Vector2i] = overlay.drawn_tiles()
	var expected: Array[Vector2i] = []
	expected.assign(FLOODED.keys())
	expected.sort()
	_check.call("%s: a teammate's map shows its own darkness; the seat's own shows its own" % [
		tag,
	], (
			on_mate == expected and layers_match and on_own.is_empty()
	), "teammate's %s, own %s" % [on_mate, on_own])


# Whether every caption shown on each card lies inside that card, and the card of aid_session_id
# shows the call.
func _captions_inside(rows: Array[MapStatusRow], aid_session_id: int) -> bool:
	var has_aid: bool = false
	for row: MapStatusRow in rows:
		var card: Rect2 = row.get_button().get_global_rect().grow(0.5)
		for label: Label in row.get_caption_labels():
			if not card.encloses(label.get_global_rect()):
				return false
		if row.session_id == aid_session_id:
			has_aid = row.get_note().contains("Calls for aid")
	return not rows.is_empty() and has_aid


func _caption_detail(rows: Array[MapStatusRow]) -> String:
	var parts: PackedStringArray = []
	for row: MapStatusRow in rows:
		var labels: PackedStringArray = []
		for label: Label in row.get_caption_labels():
			labels.append("%s %s" % [label.text, label.get_global_rect()])
		parts.append("%s %s: %s" % [
			row.get_title(), row.get_button().get_global_rect(), ", ".join(labels),
		])
	return "; ".join(parts)


# A new multiplayer run of seat_count seats, past its starting offers, inside its first floor-1
# Standard combat, its battle begun, and the gameplay screen open on it. Null when any step failed.
func _start(seat_count: int) -> CampaignSession:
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
	if _enter_battle(run, false) != OK:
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


func _stop_rig(harness: NetHarness, mirror: ClientMirror) -> void:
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
	map.state.phase_side = CombatFact.CombatSide.ENEMY
	map.state.is_phase_ended = true


# The first player unit of seat on map; empty when there is none.
func _unit_of_seat(map: CombatSession, seat: int) -> String:
	for unit_id: String in map.state.units_of(PLAYER):
		if map.state.seat_of(unit_id) == seat:
			return unit_id
	return ""


# Sorts the containers under node three times, parents first, as a frame's deferred sort would;
# each pass first measures every label, as drawing would, so wrapped text fits its new width.
func _lay_out(node: Node) -> void:
	for _pass: int in 3:
		for label: Node in node.find_children("*", "Label", true, false):
			(label as Label).get_minimum_size()
		for found: Node in node.find_children("*", "Container", true, false):
			found.notification(Container.NOTIFICATION_SORT_CHILDREN)


# A left click at the middle of control, its screen laid out first.
func _click(control: Control) -> void:
	_lay_out(_screen)
	var point: Vector2 = control.get_global_rect().get_center()
	for is_down: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.position = point
		click.global_position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = is_down
		_root.push_input(click, true)
