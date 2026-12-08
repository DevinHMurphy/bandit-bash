# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     late_name_widget_cases.gd
# Author:
# Created:  December 2, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## Late Steam names on the campaign's smaller surfaces, for the ui/campaign suite: the map vote
## badge's tooltip, the map's swap status, the army view's swap lines and unit notes, the Armory's
## and Guildhall's "bought by" cards and the event cards' refusals each show a teammate whose name
## Steam lacks as "Player N" and redraw only that text when the name arrives late, the army view,
## stock and event cards keeping their nodes and focus. Each stops following when it leaves the
## tree, and a late name after it is freed logs no error; a badge put back follows again.
## [method CampaignLink.unfollow_names] is a no-op when not following. A staged name
## ([member CampaignLink.staged_names]) and the autoload's signal, emitted here, stand in for
## Steam's. Autoloads are reached as nodes. Saves nothing.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const NetCaseBase = preload("res://tests/net/net_case_base.gd")
const EventScreenFixture = preload("res://tests/ui/events/event_screen_fixture.gd")
const EventFixture = preload("res://tests/events/event_fixture.gd")
const NodeFixture = preload("res://tests/campaign/node_fixture.gd")

const BADGE_SCENE: String = "res://ui/campaign/map_vote_badge.tscn"
const SWAP_STATUS_SCENE: String = "res://ui/campaign/swap_status.tscn"
const ARMY_SCENE: String = "res://ui/campaign/army_view.tscn"
const STOCK_SCENE: String = "res://ui/campaign/stock_view.tscn"
const GUILDHALL_STOCK_SCENE: String = "res://ui/campaign/guildhall_stock_view.tscn"

const RUN_SEED: int = 3035
const SEAT_COUNT: int = 3

# Gold enough for any stock entry, so seat 0's own cards stay enabled and focusable.
const RICH: int = 9000

# A Steam account's id, as Steam's persona change carries one.
const STEAM_ID: int = 76561198000000205

# What Steam answers for seat 1's player before it has the name, and the name that arrives.
const UNKNOWN_NAME: String = "[unknown]"
const LATE_NAME: String = "Wren"
# A second late name, for a badge put back in the tree.
const OTHER_NAME: String = "Kestrel"

const HANDLER: StringName = &"_on_steam_network_member_name_changed"

var _check: Callable
var _root: Window = null
var _steam: Node = null
var _catalog: EffectCatalog.Index = null
# How many times _on_probe_name_changed ran.
var _probe_calls: int = 0


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where each surface is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_steam = root.get_node(^"SteamNetwork")


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_unfollow()
	var made: CampaignSession = _map_session()
	_test_badge()
	_test_swap_status(made.run)
	_test_army(made)
	made.close()
	_test_armory_stock()
	_test_guildhall_stock()
	_test_event_cards()
	CampaignLink.staged_names.clear()


# unfollow_names when not following changes nothing and logs nothing; following twice connects
# once, and one unfollow lets it go.
func _test_unfollow() -> void:
	var probe: Callable = _on_probe_name_changed
	var before: int = _followers()
	var catcher: NetCaseBase.ErrorCatcher = NetCaseBase.ErrorCatcher.new()
	OS.add_logger(catcher)
	CampaignLink.unfollow_names(probe)
	var after_stray: int = _followers()
	CampaignLink.follow_names(probe)
	CampaignLink.follow_names(probe)
	var following: int = _followers()
	_probe_calls = 0
	_steam.emit_signal(&"member_name_changed", STEAM_ID)
	var calls: int = _probe_calls
	CampaignLink.unfollow_names(probe)
	_steam.emit_signal(&"member_name_changed", STEAM_ID)
	OS.remove_logger(catcher)
	_check.call("late names: unfollow_names when not following is a no-op", (
			after_stray == before and catcher.get_errors().is_empty()
	), "connections %d of %d, errors %s" % [after_stray, before, catcher.get_errors()])
	_check.call("late names: follow_names twice connects once; unfollow_names lets it go", (
			following == before + 1 and calls == 1 and _probe_calls == 1
			and _followers() == before
	), "connections %d then %d of %d, calls %d" % [following, _followers(), before, _probe_calls])


# The tooltip names every voter; a late name redraws it, the pips kept. Out of the tree it stops,
# and put back it follows again.
func _test_badge() -> void:
	var tag: String = "late names: map vote badge"
	var followers: int = _begin()
	var badge: MapVoteBadge = _instantiate(BADGE_SCENE) as MapVoteBadge
	_root.add_child(badge)
	badge.show_seats(PackedInt32Array([0, 1, 2]), 0, PackedInt32Array([1]))
	var first: String = badge.tooltip_text
	_arrive()
	_check.call("%s: the tooltip names Player N, then the name, the pips kept" % [tag], (
			first == "Voted for it: Player 1 (you), Player 2, Ready, Player 3"
			and badge.tooltip_text == "Voted for it: Player 1 (you), Wren, Ready, Player 3"
			and badge.get_seats() == PackedInt32Array([0, 1, 2]) and badge.is_locked(1)
	), "%s -> %s" % [first, badge.tooltip_text])
	_root.remove_child(badge)
	CampaignLink.staged_names = {1: OTHER_NAME}
	_steam.emit_signal(&"member_name_changed", STEAM_ID)
	var while_out: String = badge.tooltip_text
	_root.add_child(badge)
	_steam.emit_signal(&"member_name_changed", STEAM_ID)
	_check.call("%s: out of the tree it keeps its text; put back, it follows again" % [tag], (
			while_out.contains(LATE_NAME) and badge.tooltip_text.contains(OTHER_NAME)
	), "%s -> %s" % [while_out, badge.tooltip_text])
	_leave(tag, badge, followers)


# Seat 1 proposes a swap to seat 0: the line names seat 1's player, then the late name.
func _test_swap_status(run: CampaignRunState) -> void:
	var tag: String = "late names: map swap status"
	var proposal: UnitSwap = UnitSwap.new(
			1, run.seat_run(1).army[0].instance_id, 0, run.seat_run(0).army[0].instance_id
	)
	run.swap_proposals.append(proposal)
	var followers: int = _begin()
	var status: SwapStatus = _instantiate(SWAP_STATUS_SCENE) as SwapStatus
	_root.add_child(status)
	status.show_swaps(run, 0)
	var first: PackedStringArray = status.get_lines()
	_arrive()
	_check.call("%s: Player N until Steam has the name, then the name" % [tag], (
			first == PackedStringArray(["Player 2 proposes a swap.", SwapStatus.ANSWER_HINT])
			and status.get_lines() == PackedStringArray([
				"Wren proposes a swap.", SwapStatus.ANSWER_HINT,
			])
			and status.visible
	), "%s -> %s" % [first, status.get_lines()])
	_leave(tag, status, followers)
	run.swap_proposals.clear()


# Seats 0 and 1 agreed a swap: the army view's line and the unit's note name seat 1's player, then
# the late name, in place: the same rows, the focus kept.
func _test_army(made: CampaignSession) -> void:
	var tag: String = "late names: army view"
	var run: CampaignRunState = made.run
	var own_unit: String = run.seat_run(0).army[0].instance_id
	var swap: UnitSwap = UnitSwap.new(0, own_unit, 1, run.seat_run(1).army[0].instance_id)
	run.swap_proposals.append(swap)
	run.flow.swaps.append(swap)
	var followers: int = _begin()
	var army: ArmyView = _instantiate(ARMY_SCENE) as ArmyView
	_root.add_child(army)
	army.open(made, 0, ArmyView.Mode.REGEAR)
	var rows: Array[UnitGearRow] = army.get_rows()
	var swapped: UnitGearRow = _row_of(rows, own_unit)
	var focused: Button = rows[rows.size() - 1].get_slot_button(Loadout.Slot.POUCH)
	focused.grab_focus()
	var first_line: String = army.get_swap_note_text()
	var first_note: String = swapped.get_name_text() if swapped != null else ""
	_arrive()
	var late_note: String = swapped.get_name_text() if swapped != null else ""
	_check.call("%s: the swap line and the unit's note name Player N, then the name" % [tag], (
			first_line.contains("goes to Player 2's map")
			and army.get_swap_note_text() == first_line.replace("Player 2", LATE_NAME)
			and first_note.ends_with("\nSwap: to Player 2's map")
			and late_note == first_note.replace("Player 2", LATE_NAME)
	), "%s -> %s | %s -> %s" % [first_line, army.get_swap_note_text(), first_note, late_note])
	_check.call("%s: redrawn in place, the rows and the focus kept" % [tag], (
			army.get_rows() == rows and focused.has_focus() and army.visible
	), "rows %d, focus %s" % [army.get_rows().size(), _root.gui_get_focus_owner()])
	_leave(tag, army, followers)
	run.swap_proposals.clear()
	run.flow.swaps.clear()


# Seat 1 bought the first entry of a rolled Armory stock: its card reads "bought by" seat 1's
# player, then the late name, in place; seat 0's focused card keeps focus.
func _test_armory_stock() -> void:
	var tag: String = "late names: Armory stock"
	var made: CampaignSession = _map_session()
	if not NodeFixture.enter(made.run, CampaignGraph.NodeType.ARMORY):
		_check.call("%s: the map has an Armory" % [tag], false)
		made.close()
		return
	made.run.seat_run(0).gold = RICH
	var stock: ArmoryStock = ArmoryStock.roll(
			RngStream.new(RUN_SEED), made.run, _catalog, made.ids
	)
	stock.entries[0].buyer = 1
	stock.store(made.run)
	var followers: int = _begin()
	var view: StockView = _instantiate(STOCK_SCENE) as StockView
	_root.add_child(view)
	view.show_stock(made.run, 0, _catalog, made.ids)
	var sold: StockCard = view.card_for(0)
	var cards: Array[StockCard] = view.get_cards()
	var focused: StockCard = view.first_enabled()
	if sold == null or focused == null:
		_check.call("%s: a sold card and an enabled one show" % [tag], false)
		_leave(tag, view, followers)
		made.close()
		return
	focused.grab_focus()
	var first: String = sold.problem
	_arrive()
	_check.call("%s: the sold card reads bought by Player N, then the name, in place" % [tag], (
			first == "bought by Player 2" and sold.problem == "bought by Wren"
			and "\n".join(sold.get_lines()).contains("Can't buy: bought by Wren.")
			and view.get_cards() == cards and focused.has_focus()
	), "%s -> %s" % [first, sold.problem])
	_leave(tag, view, followers)
	made.close()


# Seat 1 bought a recruit and a rune of a rolled Guildhall stock: both cards read "bought by" seat
# 1's player, then the late name, in place.
func _test_guildhall_stock() -> void:
	var tag: String = "late names: Guildhall stock"
	var made: CampaignSession = _map_session()
	made.run.seat_run(0).gold = RICH
	var stock: GuildhallStock = GuildhallStock.roll(
			RngStream.new(RUN_SEED), made.run, _catalog, made.ids
	)
	var recruits: PackedInt32Array = stock.indexes_of(GuildhallStock.CATEGORY_RECRUIT)
	var runes: PackedInt32Array = stock.indexes_of(GuildhallStock.CATEGORY_RUNE)
	if recruits.is_empty() or runes.is_empty():
		_check.call("%s: the stock has a recruit and a rune" % [tag], false)
		made.close()
		return
	stock.entries[recruits[0]].buyer = 1
	stock.entries[runes[0]].buyer = 1
	stock.store(made.run)
	var followers: int = _begin()
	var view: GuildhallStockView = _instantiate(GUILDHALL_STOCK_SCENE) as GuildhallStockView
	_root.add_child(view)
	view.show_stock(made.run, 0, _catalog)
	var recruit: GuildhallRecruitCard = view.card_for(recruits[0]) as GuildhallRecruitCard
	var rune: StockCard = view.card_for(runes[0]) as StockCard
	var cards: Array[Button] = view.get_cards()
	if recruit == null or rune == null:
		_check.call("%s: the sold recruit and rune show" % [tag], false)
		_leave(tag, view, followers)
		made.close()
		return
	var first: PackedStringArray = [recruit.problem, rune.problem]
	_arrive()
	_check.call("%s: the sold cards read bought by Player N, then the name, in place" % [tag], (
			first == PackedStringArray(["bought by Player 2", "bought by Player 2"])
			and recruit.problem == "bought by Wren" and rune.problem == "bought by Wren"
			and recruit.get_lines()[-1] == "Can't buy: bought by Wren."
			and view.get_cards() == cards
	), "%s -> %s, %s" % [first, recruit.problem, rune.problem])
	_leave(tag, view, followers)
	made.close()


# A team vote on the toll, seat 1 too poor to pay: seat 0's Pay card is refused for seat 1 by
# name, then by the late name, redrawn in place, the focused card keeping focus.
func _test_event_cards() -> void:
	var tag: String = "late names: event cards"
	var fixture: EventScreenFixture = EventScreenFixture.new(_root)
	var made: CampaignSession = fixture.session_with(EventScreenFixture.toll(), SEAT_COUNT)
	made.run.seat_run(1).gold = 0
	var followers: int = _begin()
	var panel: EventPanel = fixture.open_panel(made, 0)
	var cards: Array[EventOptionCard] = panel.get_cards()
	if cards.size() <= EventScreenFixture.FIGHT:
		_check.call("%s: the toll's cards show" % [tag], false, str(cards.size()))
		_leave(tag, panel, followers)
		made.close()
		return
	var pay: EventOptionCard = cards[EventScreenFixture.PAY]
	var focused: EventOptionCard = cards[EventScreenFixture.FIGHT]
	focused.grab_focus()
	var first: String = pay.get_card_text()
	_arrive()
	var late: String = pay.get_card_text()
	_check.call("%s: Pay's refusal names Player N, then the name" % [tag], (
			panel.get_step() == EventPanel.Step.VOTE
			and pay.disabled and first.contains("Can't choose: Player 2 ")
			and late == first.replace("Player 2", LATE_NAME)
	), "%s -> %s" % [first, late])
	_check.call("%s: redrawn in place, the focused card keeps focus" % [tag], (
			panel.get_cards() == cards and focused.has_focus()
	), "focus %s" % [_root.gui_get_focus_owner()])
	_leave(tag, panel, followers)
	made.close()


# Starts a case: Steam doesn't have seat 1's name yet (staged as it answers then). Returns how many
# listeners follow names before the case adds any.
func _begin() -> int:
	CampaignLink.staged_names = {1: UNKNOWN_NAME}
	return _followers()


# Steam has seat 1's name at last: staged, and announced as Steam's persona change would be.
func _arrive() -> void:
	CampaignLink.staged_names = {1: LATE_NAME}
	_steam.emit_signal(&"member_name_changed", STEAM_ID)


# Removes node from the tree, checks it no longer follows names, then frees it between two more
# late names, checking neither logs an error and no connection is left beyond followers.
func _leave(tag: String, node: Node, followers: int) -> void:
	_root.remove_child(node)
	var is_following: bool = _steam.is_connected(&"member_name_changed", Callable(node, HANDLER))
	var catcher: NetCaseBase.ErrorCatcher = NetCaseBase.ErrorCatcher.new()
	OS.add_logger(catcher)
	_steam.emit_signal(&"member_name_changed", STEAM_ID)
	node.free()
	_steam.emit_signal(&"member_name_changed", STEAM_ID)
	OS.remove_logger(catcher)
	CampaignLink.staged_names.clear()
	var errors: PackedStringArray = catcher.get_errors()
	_check.call("%s: stops following out of the tree; freed, a late name logs no error" % [tag], (
			not is_following and errors.is_empty() and _followers() == followers
	), "following %s, connections %d of %d, errors %s" % [
		is_following, _followers(), followers, errors,
	])


# How many listeners follow late names now.
func _followers() -> int:
	return _steam.get_signal_connection_list(&"member_name_changed").size()


func _instantiate(path: String) -> Node:
	return (load(path) as PackedScene).instantiate()


# A new Mercenary run of SEAT_COUNT seats on its map, built as the event fixture builds one.
func _map_session() -> CampaignSession:
	var base: EventFixture = EventFixture.new()
	var seats: PackedInt32Array = []
	var factions: Dictionary[int, String] = {}
	for seat: int in SEAT_COUNT:
		seats.append(seat)
		factions[seat] = EventFixture.MERCENARY
	var made: CampaignSession = CampaignSession.new(
			CampaignData.Mode.MULTIPLAYER, RUN_SEED, seats
	)
	var start: RunStart = RunStart.build(
			base.map_rules,
			made.rng.stream(RngKey.new(RngKey.RngPurpose.MAP_GENERATION)),
			base.catalog,
			factions,
			made.ids
	)
	made.run = start.run
	return made


# Stands in for a node's late-name handler in the unfollow cases.
func _on_probe_name_changed(_steam_id: int) -> void:
	_probe_calls += 1


# The row of unit_id among rows; null when none shows it.
static func _row_of(rows: Array[UnitGearRow], unit_id: String) -> UnitGearRow:
	for row: UnitGearRow in rows:
		if row.unit_id == unit_id:
			return row
	return null
