# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     team_ready_status.gd
# Author:
# Created:  November 24, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name TeamReadyStatus
extends VBoxContainer
## Who a co-op hand-off waits for: a [TeamReadyRow] per seat still in the run, in seat order, with
## the seat's colour, the player's name and Ready, Choosing, Loading or Done; on the loading screen
## each machine's load as a bar too ([member shows_bars]), and each seat's commander
## ([member shows_commanders]) from the run on this machine, a client's mirror included.
##
## [method set_state] takes the ready gate's state as the host announces it, so a screen feeds it
## unchanged. The names given are the seats shown: a seat left out (forfeited, removed) loses its
## row, and one in the other arguments with no name is ignored. This machine's seat
## ([method local_seat]) shows as [member local_name], as the route vote names it; teammates as
## this machine names them ([method CampaignLink.seat_name]), redrawn when Steam reports a name
## late. Hidden below [member min_seats] seats. Reading only; takes no input.
##
## @tutorial(Co-op ready checks): docs/plans/2026-11-24-coop-ready-checks.md

# ============================================================
# SEAT STATES (read afresh from each set_state; nothing is held between calls):
#   LOADING   the seat's machine hasn't reported the step loaded (its bar at its progress)
#   CHOOSING  loaded, not Ready, on a step with a choice     } which of the two is
#   DONE      loaded, not Ready, on a step without one       } loaded_state
#   READY     the seat pressed Ready (its bar full)
#   A Ready taken back shows loaded_state again.
# ============================================================

## What a seat shows ([method state_of]).
enum State {
	## The seat pressed Ready.
	READY = 0,
	## Loaded, and still making the step's choice.
	CHOOSING = 1,
	## Its machine is still loading the step.
	LOADING = 2,
	## Loaded, on a step that asks no choice (the loading screen).
	DONE = 3,
}

## Each state as a row shows it.
const STATE_NAMES: Dictionary[State, String] = {
	State.READY: "Ready",
	State.CHOOSING: "Choosing",
	State.LOADING: "Loading",
	State.DONE: "Done",
}

# Loaded when the first row is made, not preloaded: the row's script names this class's State, and
# a preload here would load the row's script while this one is still loading.
const ROW_SCENE_PATH: String = "res://ui/common/team_ready_row.tscn"

## What a seat that has loaded but isn't Ready shows: [constant State.CHOOSING] on a screen with
## a choice, [constant State.DONE] on the loading screen. Any other value reads as Choosing.
@export var loaded_state: State = State.CHOOSING

## Whether each row shows its machine's load as a bar, as the loading screen does.
## [b]Off:[/b] the name and state only.
@export var shows_bars: bool = false

## The fewest seats the status shows for. [b]2:[/b] hidden in solo. [b]1:[/b] solo shows its one
## row, as the loading screen does.
@export_range(1, 4, 1) var min_seats: int = 2

## The name this machine's seat shows by, in place of its player's ("Player 1").
## [b]Empty:[/b] every seat by its player's name ([method CampaignLink.seat_name]).
@export var local_name: String = "You"

## Whether each row names its seat's commander under the player and shows its sprite, read from
## the run in progress ([code]CampaignService.session[/code]). [b]Off:[/b] the player alone. A seat
## the run doesn't hold yet (a client before its mirror's first capture) shows none.
@export var shows_commanders: bool = false

## The unit sprites by unit type, for the commanders' sprites.[br]
## [b]Unset:[/b] commanders are named without a sprite.
@export var sprites: UnitSpriteTable = null

# The row of each seat shown, by seat.
var _rows: Dictionary[int, TeamReadyRow] = {}

var _row_scene: PackedScene = null

# The state and progress of each seat shown, as last set.
var _states: Dictionary[int, State] = {}
var _progress: Dictionary[int, float] = {}


# Follows late Steam names while in the tree, so a status taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	visible = false


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


## Shows the gate's state: a row per seat of [param seat_names], ascending, each beside its seat's
## colour and named on this machine ([method CampaignLink.seat_name]; this machine's seat as
## [member local_name]): the names given, the host's, aren't shown. [param ready_seats] pressed
## Ready; [param loaded_seats] have loaded the step; [param progress_by_seat] is each loading
## machine's load, 0.0 to 1.0 (missing: 0.0).
func set_state(
		ready_seats: PackedInt32Array,
		loaded_seats: PackedInt32Array,
		progress_by_seat: Dictionary[int, float],
		seat_names: Dictionary[int, String],
) -> void:
	var seats: Array[int] = []
	seats.assign(seat_names.keys())
	seats.sort()
	var own_seat: int = _own_seat()
	var shown_seats: Array[int] = []
	shown_seats.assign(_rows.keys())
	for seat: int in shown_seats:
		if not seat_names.has(seat):
			_drop_row(seat)
	_states.clear()
	_progress.clear()
	for i: int in seats.size():
		var seat: int = seats[i]
		var state: State = state_for(seat, ready_seats, loaded_seats, loaded_state)
		var shown: float = 1.0
		if state == State.LOADING:
			var reported: float = progress_by_seat.get(seat, 0.0)
			shown = clampf(reported, 0.0, 1.0)
		_states[seat] = state
		_progress[seat] = shown
		var row: TeamReadyRow = _row_for(seat)
		if row == null:
			continue
		move_child(row, i)
		row.shows_bar = shows_bars
		_show_row(row, seat, own_seat)
	visible = seats.size() >= min_seats


## Hides every row: the screen has no gate state to show.
func clear() -> void:
	var shown_seats: Array[int] = []
	shown_seats.assign(_rows.keys())
	for seat: int in shown_seats:
		_drop_row(seat)
	_states.clear()
	_progress.clear()
	visible = false


## The seats shown, ascending.
func get_seats() -> PackedInt32Array:
	var seats: PackedInt32Array = []
	for seat: int in _states:
		seats.append(seat)
	seats.sort()
	return seats


## What [param seat] shows; [constant State.LOADING] for a seat not shown.
func state_of(seat: int) -> State:
	var state: State = _states.get(seat, State.LOADING)
	return state


## The load [param seat]'s row shows, 0.0 to 1.0: full unless Loading. 0.0 for a seat not shown.
func progress_of(seat: int) -> float:
	var shown: float = _progress.get(seat, 0.0)
	return shown


## The row of [param seat], for tests and captures; null for a seat not shown.
func get_row(seat: int) -> TeamReadyRow:
	var row: TeamReadyRow = _rows.get(seat, null)
	return row


## This machine's seat: in a co-op session the one the relay holds for this peer, else the local
## seat of the run ([code]CampaignService[/code]); [constant SeatDirectory.NO_SEAT] outside the
## tree or with neither. Autoloads are reached as nodes, so the script names none.
func local_seat() -> int:
	if not is_inside_tree():
		return SeatDirectory.NO_SEAT
	var root: Window = get_tree().root
	var relay: Node = root.get_node_or_null(^"NetRelay")
	if relay != null and NetGate.has_session(relay.multiplayer):
		var directory: SeatDirectory = relay.get(&"seats") as SeatDirectory
		if directory != null:
			var seat: int = directory.seat_of_peer(relay.multiplayer.get_unique_id())
			if seat != SeatDirectory.NO_SEAT:
				return seat
	var service: Node = root.get_node_or_null(^"CampaignService")
	if service == null:
		return SeatDirectory.NO_SEAT
	var local: int = service.call(&"local_seat")
	return local


## Every row as text, in seat order ("Player 2 · Ready"), for tests.
func get_lines() -> PackedStringArray:
	var lines: PackedStringArray = []
	for seat: int in get_seats():
		var row: TeamReadyRow = get_row(seat)
		if row != null:
			lines.append(row.get_line())
	return lines


# The row of seat, made when it has none; null if the row scene won't load.
func _row_for(seat: int) -> TeamReadyRow:
	if _rows.has(seat):
		return _rows[seat]
	if _row_scene == null:
		_row_scene = load(ROW_SCENE_PATH) as PackedScene
	var row: TeamReadyRow = (
			_row_scene.instantiate() as TeamReadyRow if _row_scene != null else null
	)
	if row == null:
		push_error("TeamReadyStatus: no row scene - %s" % [ROW_SCENE_PATH])
		return null
	add_child(row)
	_rows[seat] = row
	return row


func _drop_row(seat: int) -> void:
	var row: TeamReadyRow = get_row(seat)
	_rows.erase(seat)
	if row == null:
		return
	remove_child(row)
	row.queue_free()


# The seat shown as local_name; NO_SEAT when local_name is empty.
func _own_seat() -> int:
	return local_seat() if not local_name.is_empty() else SeatDirectory.NO_SEAT


# The name seat's row shows: local_name for own_seat, else this machine's name for it. The gate's
# names are the host's and fixed when it opened, so a name the host lacked then would stay
# "Player N" through every later announce.
func _name_of(seat: int, own_seat: int) -> String:
	# Teammates are named by this machine's Steam, not the gate's names.
	return local_name if seat == own_seat else CampaignLink.seat_name(seat)


## Redraws every row's names and commanders, its state and load as last set: a screen calls it
## once the run it reads commanders from arrives.
func refresh_names() -> void:
	var own_seat: int = _own_seat()
	for seat: int in _states:
		var row: TeamReadyRow = get_row(seat)
		if row != null:
			_show_row(row, seat, own_seat)


# seat's row, as last set: its name, state and load, and its commander when shown.
func _show_row(row: TeamReadyRow, seat: int, own_seat: int) -> void:
	var commander_name: String = ""
	var sprite: Texture2D = null
	if shows_commanders:
		var type_id: String = commander_type_of(_run(), seat)
		var definition: UnitTypeDefinition = (
				EffectCatalog.index().unit_type(type_id) if not type_id.is_empty() else null
		)
		if definition != null:
			commander_name = definition.display_name
			sprite = sprites.sprite_for(type_id) if sprites != null else null
	row.show_seat(
			_name_of(seat, own_seat), _states[seat], _progress[seat], seat, commander_name, sprite
	)


# The run on this machine (a client's mirror included); null outside one or out of the tree.
# The service is reached as a node, as local_seat() reaches it.
func _run() -> CampaignRunState:
	if not is_inside_tree():
		return null
	var service: Node = get_tree().root.get_node_or_null(^"CampaignService")
	if service == null:
		return null
	var session: CampaignSession = service.get(&"session") as CampaignSession
	return session.run if session != null else null


# Steam reported a name late: every row's name again, its state and load as last set.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	refresh_names()


## The unit type of [param seat]'s commander in [param run], fallen or not; empty when the run or
## the seat has none.
static func commander_type_of(run: CampaignRunState, seat: int) -> String:
	if run == null or not run.seats.has(seat):
		return ""
	var seat_run: SeatRun = run.seats[seat]
	if seat_run.commander_id.is_empty():
		return ""
	for unit: UnitInstance in seat_run.army + seat_run.fallen:
		if unit.instance_id == seat_run.commander_id:
			return unit.unit_type_id
	return ""


## What [param seat] shows given the gate's [param ready_seats] and [param loaded_seats]: Ready
## once pressed, Loading until loaded, else [param loaded] (Choosing or Done; others read as
## Choosing).
static func state_for(
		seat: int,
		ready_seats: PackedInt32Array,
		loaded_seats: PackedInt32Array,
		loaded: State,
) -> State:
	if ready_seats.has(seat):
		return State.READY
	if not loaded_seats.has(seat):
		return State.LOADING
	return State.DONE if loaded == State.DONE else State.CHOOSING
