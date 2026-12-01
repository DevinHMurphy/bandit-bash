# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     seat_colour_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: December 1, 2026
# ==============================================================================

extends RefCounted
## Co-op seat colours on the battle screen, for the ui/input suite, on real 2- and 4-seat host
## battles: every player unit's outline is its owner's seat colour on every map, a swapped unit's
## and a unit sent onto a teammate's map included, and enemies keep theirs; the unit panel and the
## unit detail name a unit's owner; a teammate's map gives the left column's panels and headings
## its owner's theme types and shows "Viewing <name>'s map", and the player's own map takes them
## back; the Maps panel's rows, the co-op bar and the send panel show each seat's colour; the
## colour-blind check: every element that shows a seat's colour names that seat; and a Steam name
## arriving late (staged, then [code]SteamNetwork[/code]'s member_name_changed) redraws the Maps
## rows, the co-op bar, the chip, the unit panel's owner line and the unit detail's. Autoloads are
## reached as nodes. Runs only with a test user folder, as it writes save files.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/input"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

# Preloaded scripts used as types (gdscript.md, Naming).
const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")

const GAMEPLAY_SCENE: String = "res://ui/battle/gameplay.tscn"
const HEADER_SCENE: String = "res://ui/battle/unit/detail/unit_detail_header.tscn"

# Any Steam ids: the first is the host's, one per seat.
const STEAM_BASE: int = 76561198000000001

# A hold longer than any case, so the battle's end never routes inside one.
const LONG_HOLD: float = 600.0

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null
var _screen: BattleScreen = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the screen is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")
	_service = root.get_node(^"CampaignService")


## Runs every case, each on its own run. Call only with a test user folder.
func run() -> void:
	_test_outlines_and_owners()
	_test_viewing_a_teammate()
	_test_sent_unit()
	_test_rows_named()
	_test_late_names()
	CampaignLink.staged_names.clear()


# Four seats, seat 0's and seat 1's first units swapped: on every map each player unit is outlined
# in its seat's colour, the visitors too, enemies in dark red; the unit panel and the detail name
# the owner, "Your unit" for this player's.
func _test_outlines_and_owners() -> void:
	var tag: String = "seat colours: outlines"
	var run: CampaignSession = _start(4, true)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	var wrong: PackedStringArray = []
	var visitors: int = 0
	for seat: int in run.seats:
		var map: CombatSession = battle.session_of_seat(seat)
		if seat != 0:
			_screen.view_map(map.session_id)
			BattleViewCases.settle(_screen.get_view())
		for unit_id: String in map.state.unit_ids():
			var token: UnitToken = _screen.get_view().token_of(unit_id)
			if token == null:
				continue
			var side: CombatFact.CombatSide = map.state.side_of(unit_id)
			var owner: int = map.state.seat_of(unit_id)
			var expected: Color = token.enemy_outline
			if side == PLAYER:
				expected = UiTokens.seat_color(owner)
				if owner != seat:
					visitors += 1
			elif side != ENEMY:
				continue
			if not token.get_outline().is_equal_approx(expected):
				wrong.append("seat %d's map, %s (seat %d): %s" % [
					seat, unit_id, owner, token.get_outline(),
				])
	_check.call("%s: each player unit in its owner's colour on every map, visitors too" % [tag], (
			wrong.is_empty() and visitors == 2
	), "visitors %d; %s" % [visitors, "; ".join(wrong)])
	var own: CombatSession = battle.session_of_seat(0)
	_screen.view_map(own.session_id)
	BattleViewCases.settle(_screen.get_view())
	var panel: UnitPanel = _screen.get_hud().get_unit_panel()
	var mine: String = _unit_of_seat(own, 0)
	var theirs: String = _unit_of_seat(own, 1)
	var enemy: String = own.state.units_of(ENEMY)[0]
	panel.show_unit(HudViewModel.unit_view(own, mine))
	var mine_text: String = panel.get_owner_text()
	panel.show_unit(HudViewModel.unit_view(own, theirs))
	var theirs_text: String = panel.get_owner_text()
	var theirs_swatch: int = panel.get_owner_swatch().seat
	panel.show_unit(HudViewModel.unit_view(own, enemy))
	var enemy_text: String = panel.get_owner_text()
	_check.call("%s: the unit panel names the owner beside its colour, none for an enemy" % [tag], (
			mine_text == "Your unit"
			and theirs_text == "Player 2's unit"
			and theirs_swatch == 1
			and enemy_text.is_empty()
	), "'%s', '%s' (%d), '%s'" % [mine_text, theirs_text, theirs_swatch, enemy_text])
	var header: UnitDetailHeader = (
			load(HEADER_SCENE) as PackedScene
	).instantiate() as UnitDetailHeader
	_root.add_child(header)
	header.show_header(UnitDetailViewModel.build(own, theirs))
	var summary: String = header.get_texts()[1]
	_root.remove_child(header)
	header.free()
	_check.call("%s: the unit detail names a teammate's unit's owner" % [tag], (
			summary.contains("Player 2's unit")
	), summary)
	_finish()


# A teammate's map: the left column's panels and headings take its owner's types and the chip
# names it, a Steam name too; the own map gives them back.
func _test_viewing_a_teammate() -> void:
	var tag: String = "seat colours: viewing a teammate"
	var run: CampaignSession = _start(2, false)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	var hud: BattleHud = _screen.get_hud()
	var own_look: String = _look(hud)
	_screen.view_map(battle.session_of_seat(1).session_id)
	BattleViewCases.settle(_screen.get_view())
	hud.refresh()
	var mate_look: String = _look(hud)
	var chip: String = hud.get_viewing_label().get_text()
	_check.call("%s: borders and headings in the owner's colour, the chip names them" % [tag], (
			own_look == "-1||HudHeading|HudHeading"
			and mate_look == "1|HudPanelSeat1|HudHeadingSeat1|HudHeadingSeat1"
			and chip == "Viewing Player 2's map"
			and hud.get_viewing_label().theme_type_variation == &"ViewingChipSeat1"
	), "own %s, mate %s, '%s'" % [own_look, mate_look, chip])
	CampaignLink.staged_names = {1: "Rook"}
	_screen.view_map(battle.session_of_seat(0).session_id)
	_screen.view_map(battle.session_of_seat(1).session_id)
	var named: String = hud.get_viewing_label().get_text()
	CampaignLink.staged_names.clear()
	_screen.view_map(battle.session_of_seat(0).session_id)
	BattleViewCases.settle(_screen.get_view())
	var back_look: String = _look(hud)
	_check.call("%s: a Steam name shows; the own map takes the HUD's look back" % [tag], (
			named == "Viewing Rook's map"
			and back_look == own_look
			and not hud.get_viewing_label().visible
	), "'%s', back %s" % [named, back_look])
	_finish()


# A unit seat 0 sends onto seat 1's frozen map keeps seat 0's colour there.
func _test_sent_unit() -> void:
	var tag: String = "seat colours: a sent unit"
	var run: CampaignSession = _start(2, false)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	var coop: CoopBattle = _screen.get_coop()
	var own: CombatSession = battle.session_of_seat(0)
	var frozen: CombatSession = battle.session_of_seat(1)
	_freeze(frozen)
	_win(own, PLAYER)
	BattleViewCases.settle(_screen.get_view())
	coop.refresh()
	var panel: SendPanel = coop.get_send_panel()
	var unit_id: String = ""
	if panel.visible and not panel.get_unit_rows().is_empty():
		unit_id = panel.get_unit_rows()[0].unit_id
	var heading: String = panel.get_units_heading().text
	var heading_seat: int = panel.get_units_swatch().seat
	var row_seats: PackedInt32Array = []
	for row: SendUnitRow in panel.get_unit_rows():
		row_seats.append(SeatSwatch.seat_of_icon(row.icon))
	_check.call("%s: the send panel's units show the seat's colour under Your units" % [tag], (
			panel.visible
			and heading == "Your units"
			and heading_seat == 0
			and not row_seats.is_empty()
			and not row_seats.has(-1)
			and not row_seats.has(1)
	), "'%s' (%d), rows %s" % [heading, heading_seat, row_seats])
	coop.send(PackedStringArray([unit_id]), own.session_id, frozen.session_id)
	coop.refresh()
	_screen.view_map(frozen.session_id)
	BattleViewCases.settle(_screen.get_view())
	var token: UnitToken = _screen.get_view().token_of(unit_id)
	var outline: Color = token.get_outline() if token != null else Color.BLACK
	_check.call("%s: on the teammate's map it keeps its owner's colour" % [tag], (
			not unit_id.is_empty()
			and frozen.state.has_unit(unit_id)
			and outline.is_equal_approx(UiTokens.seat_color(0))
	), "%s on it %s, %s" % [unit_id, frozen.state.has_unit(unit_id), outline])
	_finish()


# The Maps panel's rows and the co-op bar show each map's owner in its colour beside the owner's
# name ("Your map" for this player's): the colour-blind check.
func _test_rows_named() -> void:
	var tag: String = "seat colours: rows"
	var run: CampaignSession = _start(4, false)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	var coop: CoopBattle = _screen.get_coop()
	CampaignLink.staged_names = {2: "Rook"}
	coop.open_maps()
	var unnamed: PackedStringArray = []
	var seats_shown: PackedInt32Array = []
	for row: MapStatusRow in coop.get_maps_panel().get_rows():
		var seat: int = SeatSwatch.seat_of_icon(row.get_button().icon)
		seats_shown.append(seat)
		var map: CombatSession = battle.get_session(row.session_id)
		var name: String = "Your map" if map.seats.has(0) else CampaignLink.seat_name(seat)
		if seat != CoopViewModel.owner_of(map) or not row.get_button().text.contains(name):
			unnamed.append("%d: %s (%d)" % [row.session_id, row.get_button().text, seat])
	coop.close_panels()
	_screen.view_map(battle.session_of_seat(2).session_id)
	coop.refresh()
	var bar: Button = coop.get_bar().get_maps_button()
	var bar_seat: int = SeatSwatch.seat_of_icon(bar.icon)
	var chip: String = _screen.get_hud().get_viewing_label().get_text()
	CampaignLink.staged_names.clear()
	seats_shown.sort()
	_check.call("%s: each Maps row shows its owner's colour beside its name" % [tag], (
			unnamed.is_empty() and seats_shown == PackedInt32Array([0, 1, 2, 3])
	), "seats %s; %s" % [seats_shown, "; ".join(unnamed)])
	_check.call("%s: the co-op bar and the chip name the viewed map's owner by colour and name" % [
		tag,
	], (
			bar_seat == 2
			and bar.text.contains("Rook")
			and chip == "Viewing Rook's map"
	), "'%s' (%d), '%s'" % [bar.text, bar_seat, chip])
	_finish()


# Seat 2's map viewed, the Maps panel open, a seat-2 unit in the unit panel and the detail: each
# reads "Player 3" until Steam reports the name (staged, then the autoload's signal, as Steam's
# persona change makes it), then the name, the next refresh() standing for a frame.
func _test_late_names() -> void:
	var tag: String = "seat names: late, in battle"
	var run: CampaignSession = _start(4, false)
	if run == null:
		_check.call("%s: the battle begins" % [tag], false)
		_finish()
		return
	var battle: CombatEncounter = run.encounter
	var coop: CoopBattle = _screen.get_coop()
	var hud: BattleHud = _screen.get_hud()
	var mate: CombatSession = battle.session_of_seat(2)
	CampaignLink.staged_names.clear()
	_screen.view_map(mate.session_id)
	BattleViewCases.settle(_screen.get_view())
	coop.refresh()
	var is_open: bool = coop.open_maps()
	var unit_id: String = _unit_of_seat(mate, 2)
	hud.get_unit_panel().show_unit(HudViewModel.unit_view(mate, unit_id))
	var header: UnitDetailHeader = (
			load(HEADER_SCENE) as PackedScene
	).instantiate() as UnitDetailHeader
	_root.add_child(header)
	header.show_header(UnitDetailViewModel.build(mate, unit_id))
	var first: PackedStringArray = _named_texts(coop, hud, header, mate)
	CampaignLink.staged_names = {2: "Rook"}
	_root.get_node(^"SteamNetwork").emit_signal(&"member_name_changed", STEAM_BASE + 2)
	coop.refresh()
	var late: PackedStringArray = _named_texts(coop, hud, header, mate)
	CampaignLink.staged_names.clear()
	_root.remove_child(header)
	header.free()
	_check.call("%s: each reads Player 3 before Steam names the seat" % [tag], (
			is_open
			and not unit_id.is_empty()
			and first == PackedStringArray([
				"Player 3's map", "Maps · Player 3", "Viewing Player 3's map",
				"Player 3's unit", "Player 3's unit",
			])
	), "open %s; %s" % [is_open, first])
	_check.call("%s: a late name redraws the Maps row, bar, chip, panel and detail" % [tag], (
			late == PackedStringArray([
				"Rook's map", "Maps · Rook", "Viewing Rook's map", "Rook's unit", "Rook's unit",
			])
	), str(late))
	_finish()


# What names seat 2 for the cases: the start of its map's Maps row (its title), the co-op bar, the
# chip, the unit panel's owner line and the owner in the detail's summary ("?" for one missing).
func _named_texts(
		coop: CoopBattle, hud: BattleHud, header: UnitDetailHeader, mate: CombatSession
) -> PackedStringArray:
	var row_title: String = "?"
	for row: MapStatusRow in coop.get_maps_panel().get_rows():
		if row.session_id == mate.session_id:
			row_title = row.get_button().text.get_slice(" · ", 0)
	var summary: String = header.get_texts()[1]
	var owner: String = "?"
	for part: String in summary.split(" · "):
		if part.ends_with("'s unit"):
			owner = part
	return PackedStringArray([
		row_title,
		coop.get_bar().get_maps_button().text,
		hud.get_viewing_label().get_text(),
		hud.get_unit_panel().get_owner_text(),
		owner,
	])


# The HUD's look: the owner seat, the unit panel's type, the turn counter's and tile info's
# heading types, joined by "|".
func _look(hud: BattleHud) -> String:
	var turn_heading: Label = hud.get_turn_counter().find_child("Text", true, false) as Label
	var tile_heading: Label = hud.get_tile_info().find_child("Terrain", true, false) as Label
	return "%d|%s|%s|%s" % [
		hud.get_owner_seat(),
		hud.get_unit_panel().theme_type_variation,
		turn_heading.theme_type_variation if turn_heading != null else "?",
		tile_heading.theme_type_variation if tile_heading != null else "?",
	]


# The first unit of seat on map; empty for none.
func _unit_of_seat(map: CombatSession, seat: int) -> String:
	for unit_id: String in map.state.units_of(PLAYER):
		if map.state.seat_of(unit_id) == seat:
			return unit_id
	return ""


# Ends map's combat with winner, as the objectives check would, sent as its own batch.
func _win(map: CombatSession, winner: CombatFact.CombatSide) -> void:
	var ended: CombatFact = CombatFact.new(CombatFact.Kind.COMBAT_ENDED)
	ended.side = winner
	map.engine.record(ended)
	map.flush("test end")


# Freezes map as a co-op map with no player unit left freezes: every player unit defeated, held
# after its enemy phase (CombatEncounter.is_frozen).
func _freeze(map: CombatSession) -> void:
	for unit_id: String in map.state.units_of(PLAYER):
		map.state.defeat(map.engine, unit_id, "")
	map.state.phase_side = ENEMY
	map.state.is_phase_ended = true


# A multiplayer run of seat_count seats past its starting offers, inside its first floor-1
# Standard combat, its battle begun and the gameplay screen open on it; with a swap, seat 0's
# first unit trades places with seat 1's. Null when any step failed.
func _start(seat_count: int, with_swap: bool) -> CampaignSession:
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", 1)
	var steam_ids: PackedInt64Array = []
	for seat: int in seat_count:
		steam_ids.append(STEAM_BASE + seat)
	_saves.call(&"start_new_multiplayer_run", steam_ids)
	var run: CampaignSession = _service.get(&"session")
	if run == null or run.run == null:
		return null
	for seat: int in run.seats:
		run.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	if with_swap:
		var mine: String = _army_unit(run.run, 0)
		var theirs: String = _army_unit(run.run, 1)
		_service.call(&"submit_command", ProposeSwapCommand.new(0, mine, 1, theirs))
		_service.call(&"submit_command", AnswerSwapCommand.new(1, 0, true, mine, theirs))
	for node: int in run.run.next_nodes():
		if run.run.graph.type_of(node) != CampaignGraph.NodeType.STANDARD:
			continue
		for seat: int in run.seats:
			_service.call(&"submit_command", RouteVoteCommand.for_session(run, seat, node))
		_service.call(&"submit_command", RouteDrawCommand.for_session(run))
		break
	if run.run.flow.stage != RunFlow.Stage.NODE:
		return null
	var request: CampaignSession.BattleRequest = run.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	if request == null:
		return null
	for seat: int in run.seats:
		request.opening_swap[seat] = false
	if _service.call(&"begin_battle", request) != OK:
		return null
	_screen = (load(GAMEPLAY_SCENE) as PackedScene).instantiate() as BattleScreen
	_screen.end_banner_time = LONG_HOLD
	_root.add_child(_screen)
	_screen.get_coop().send_offer_delay = 0.0
	BattleViewCases.settle(_screen.get_view())
	return run


# Closes the screen and the save file and deletes the test saves; a run still on is abandoned.
func _finish() -> void:
	if is_instance_valid(_screen):
		_screen.free()
	_screen = null
	if _saves.call(&"has_multiplayer_campaign"):
		_saves.call(&"abandon_run", CampaignData.Mode.MULTIPLAYER)
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# The first unit of seat's army that isn't its commander; empty when there is none.
func _army_unit(run: CampaignRunState, seat: int) -> String:
	var seat_run: SeatRun = run.seat_run(seat)
	for unit: UnitInstance in seat_run.army:
		if unit.instance_id != seat_run.commander_id:
			return unit.instance_id
	return ""
