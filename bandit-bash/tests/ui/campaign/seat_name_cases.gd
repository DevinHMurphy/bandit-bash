# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     seat_name_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends RefCounted
## Seat names and seat colours, for the ui/campaign suite: [method CampaignLink.shown_name] gives
## a known Steam name, "Player N" for an unknown one, Steam's "[unknown]" and the ENet dev
## transport's stand-in ids, and cuts a long name to [constant CampaignLink.NAME_MAX_LENGTH];
## [method CampaignLink.seat_name] reads "Player N" with no lobby and from the dev transport's
## directory, and a staged Steam name (cut alike) when one is given, also through
## [method CampaignLink.name_seats]; the four seat colours differ and wrap; a [SeatSwatch] and its
## icon draw their seat's token; the [TeamReadyStatus] keeps "You" for this machine's seat, names
## each teammate by its Steam name and shows each row's seat colour beside a name. Autoloads are
## reached as nodes; the relay's directory and the service's run are put back after each case.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const STATUS_SCENE: String = "res://ui/common/team_ready_status.tscn"
const SWATCH_SCENE: String = "res://ui/common/seat_swatch.tscn"

const RUN_SEED: int = 3031

# A Steam account's id, as SteamNetwork gives one: any SteamID64 of an individual account.
const STEAM_ID: int = 76561198000000101

# A Steam name longer than the cut (Steam allows 32 characters).
const LONG_NAME: String = "The Bandit Queen of the Northern Marches"

var _check: Callable
var _root: Window = null
var _service: Node = null
var _relay: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the status is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_service = root.get_node(^"CampaignService")
	_relay = root.get_node(^"NetRelay")


## Runs every case.
func run() -> void:
	_test_shown_name()
	_test_seat_name()
	_test_seat_colours()
	_test_ready_status()
	CampaignLink.staged_names.clear()


# A known name shows; unknown, "[unknown]" and dev stand-in ids fall back; long names are cut.
func _test_shown_name() -> void:
	var tag: String = "seat names"
	var known: String = CampaignLink.shown_name(1, STEAM_ID, "  Rook  ")
	var empty: String = CampaignLink.shown_name(1, STEAM_ID, "")
	var unknown: String = CampaignLink.shown_name(2, STEAM_ID, "[unknown]")
	var no_id: String = CampaignLink.shown_name(3, SeatDirectory.NO_STEAM_ID, "Rook")
	var dev: String = CampaignLink.shown_name(1, 1837462, "Player 1837462")
	_check.call("%s: a known Steam name shows; unknown, empty and dev ids show Player N" % [tag], (
			known == "Rook"
			and empty == "Player 2"
			and unknown == "Player 3"
			and no_id == "Player 4"
			and dev == "Player 2"
	), "%s, %s, %s, %s, %s" % [known, empty, unknown, no_id, dev])
	var cut: String = CampaignLink.shown_name(0, STEAM_ID, LONG_NAME)
	var fits: String = CampaignLink.shown_name(0, STEAM_ID, LONG_NAME.left(16))
	_check.call("%s: a long name is cut to %d characters, ending in an ellipsis" % [
		tag, CampaignLink.NAME_MAX_LENGTH,
	], (
			cut.length() == CampaignLink.NAME_MAX_LENGTH
			and cut.ends_with("…")
			and LONG_NAME.begins_with(cut.trim_suffix("…"))
			and fits == LONG_NAME.left(16)
	), "'%s', '%s'" % [cut, fits])


# With no lobby every seat is "Player N"; the dev transport's directory keeps it so; a staged
# Steam name shows, cut, in seat_name and name_seats.
func _test_seat_name() -> void:
	var tag: String = "seat names"
	CampaignLink.staged_names.clear()
	var kept: SeatDirectory = _relay.get(&"seats")
	_relay.set(&"seats", null)
	var bare: String = CampaignLink.seat_name(2)
	var peers: Dictionary[int, int] = {1: 1, 1837462: 1837462}
	var stand_ins: Dictionary[int, int] = {0: 1, 1: 1837462}
	_relay.set(&"seats", SeatDirectory.build(stand_ins, peers))
	var dev: String = CampaignLink.seat_name(1)
	_relay.set(&"seats", kept)
	_check.call("%s: no lobby and the dev transport name seats Player N" % [tag], (
			bare == "Player 3" and dev == "Player 2"
	), "%s, %s" % [bare, dev])
	CampaignLink.staged_names = {1: "Rook", 2: LONG_NAME}
	var staged: String = CampaignLink.seat_name(1)
	var long: String = CampaignLink.seat_name(2)
	var unstaged: String = CampaignLink.seat_name(3)
	var reason: String = CampaignLink.name_seats("seat 1 can't afford it; ask seat 3")
	CampaignLink.staged_names.clear()
	_check.call("%s: a Steam name shows wherever seat_name and name_seats name the seat" % [tag], (
			staged == "Rook"
			and long.length() == CampaignLink.NAME_MAX_LENGTH
			and unstaged == "Player 4"
			and reason == "Rook can't afford it; ask Player 4"
	), "%s, %s, %s, '%s'" % [staged, long, unstaged, reason])


# Four colours, apart from each other, wrapping past the fourth; text tints for blue and purple;
# a swatch and its icon draw their seat's token.
func _test_seat_colours() -> void:
	var tag: String = "seat colours"
	var colours: Array[Color] = []
	var distinct: bool = true
	for seat: int in UiTokens.SEATS.size():
		var colour: Color = UiTokens.seat_color(seat)
		for other: Color in colours:
			distinct = distinct and not other.is_equal_approx(colour)
		colours.append(colour)
	_check.call("%s: four seat colours, each its own, wrapping past the fourth" % [tag], (
			colours.size() == 4
			and distinct
			and UiTokens.seat_color(4).is_equal_approx(colours[0])
			and UiTokens.seat_text_color(1).is_equal_approx(colours[1])
			and not UiTokens.seat_text_color(0).is_equal_approx(colours[0])
	), str(colours))
	var swatch: SeatSwatch = (load(SWATCH_SCENE) as PackedScene).instantiate() as SeatSwatch
	_root.add_child(swatch)
	var hidden: bool = not swatch.visible
	swatch.seat = 2
	var shown: bool = swatch.visible
	_root.remove_child(swatch)
	swatch.free()
	var icon: Texture2D = SeatSwatch.icon_for(3)
	var pixel: Color = icon.get_image().get_pixel(0, 0) if icon != null else Color.BLACK
	_check.call("%s: a swatch shows only for a seat; its icon is the seat's colour" % [tag], (
			hidden
			and shown
			and pixel.is_equal_approx(UiTokens.seat_color(3))
			and SeatSwatch.icon_for(-1) == null
			and SeatSwatch.icon_for(3) == icon
			and SeatSwatch.seat_of_icon(icon) == 3
	), "hidden %s, shown %s, pixel %s" % [hidden, shown, pixel])


# This machine's seat stays "You"; teammates show their Steam names; every row's swatch is its
# seat's and has a name beside it.
func _test_ready_status() -> void:
	var tag: String = "seat names: ready status"
	var seats: PackedInt32Array = [0, 1, 2, 3]
	var before: CampaignSession = _service.get(&"session")
	var run: CampaignSession = CampaignSession.new(CampaignData.Mode.MULTIPLAYER, RUN_SEED, seats)
	_service.set(&"session", run)
	_service.call(&"set_local_seat", 2)
	CampaignLink.staged_names = {0: "Rook", 1: LONG_NAME}
	var names: Dictionary[int, String] = {}
	for seat: int in seats:
		names[seat] = CampaignLink.seat_name(seat)
	var status: TeamReadyStatus = (
			load(STATUS_SCENE) as PackedScene
	).instantiate() as TeamReadyStatus
	_root.add_child(status)
	var progress: Dictionary[int, float] = {}
	status.set_state(PackedInt32Array([0]), seats, progress, names)
	var lines: PackedStringArray = status.get_lines()
	var coloured: bool = true
	var named: bool = true
	for seat: int in seats:
		var row: TeamReadyRow = status.get_row(seat)
		coloured = coloured and row != null and row.get_swatch_seat() == seat
		named = named and row != null and not row.get_name_text().is_empty()
	_root.remove_child(status)
	status.free()
	CampaignLink.staged_names.clear()
	_service.call(&"set_local_seat", CampaignData.HOST_SEAT)
	_service.set(&"session", before)
	run.close()
	_check.call("%s: You for this machine, Steam names for teammates, Player N unknown" % [tag], (
			lines == PackedStringArray([
				"Rook · Ready",
				"%s · Choosing" % [CampaignLink.shown_name(1, STEAM_ID, LONG_NAME)],
				"You · Choosing",
				"Player 4 · Choosing",
			])
	), str(lines))
	_check.call("%s: every row shows its seat's colour beside a name" % [tag], (
			coloured and named
	))
