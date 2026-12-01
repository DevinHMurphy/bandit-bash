# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     net_relay.gd
# Author:
# Created:  November 22, 2026
# Modified: December 1, 2026
# ==============================================================================

extends Node
## Every run message between host and clients: commands up, batches down, settles, notices, seat
## settings, the ready gate, and the seats' drops, rejoins and leaving. Autoload
## [code]NetRelay[/code], after [code]CampaignService[/code]; it reads its own node's
## [code]multiplayer[/code] ([NetGate]) and [member seats], never Steam but to seat a lobby's run,
## so a test puts one under each branch. [b]Host:[/b] a client's command takes its seat from the
## connection, is refused while paused, is filled ([HostFill]) and resolves as the host's own; its
## sender alone hears how it settled. A forfeit sends the leaver its archive record, lets the seat
## go and soon cuts its connection; [method end_match] tells every client the host's Save & Quit.
## Batches go to every seated client in order on one channel. A dropped seat pauses the run until
## it rejoins or is removed. A co-op hand-off waits at the host's [ReadyGate] ([method open_gate]),
## each machine sending its own Loaded ([method set_shown_screen]). [b]Clients[/b] pass it on and
## send settings. Syncs and campaign batches travel packed, under Steam's limit; each is logged.
##
## @tutorial(Net transport plan): docs/plans/2026-11-19-net-transport.md
## @tutorial(Co-op ready checks): docs/plans/2026-11-24-coop-ready-checks.md

## The host settled the command this client sent with [param token]: [param reason] is empty when
## it resolved, else why it was refused or rejected. Clients only, after the command's batch.
signal command_settled(token: int, reason: String)

## A map's batch arrived from the host ([method CombatSession.FactBatch.to_wire]). Clients only.
signal combat_batch_received(wire: Array)

## An encounter batch arrived from the host ([signal CombatEncounter.batch_resolved]). Clients only.
signal encounter_batch_received(wire: Array)

## A campaign batch arrived: [param facts] is its [method CampaignBatch.to_wire]; at a battle's end
## a batch of no seat holding what the end recorded, or empty when it recorded nothing. [param run]
## is the run's capture: each shared section's data by key, the [code]events[/code] section's, the
## open swap proposals under [code]"swap_proposals"[/code], the run's last fact seq under
## [code]"seq"[/code], and, under [code]"seats"[/code], each seat's sections by seat, then by key.
## Clients only.
signal campaign_batch_received(facts: Array, run: Dictionary)

## [param seat] sent a notice of [enum NoticeKind] [param kind] with [param data]. Presentation
## only. Never emitted for this machine's own notices.
signal notice_received(seat: int, kind: int, data: Array)

## State from the host (an answer to [method request_sync], a battle's opening, a rejoin): the
## run's capture; the encounter's [method CombatEncounter.snapshot] or empty; each map's missed
## facts as [method CombatSession.FactBatch.to_wire]s; [param screen] is
## [code]SceneRouter.Screen.GAMEPLAY[/code] while a battle is open, else -1. Clients only.
signal sync_received(run: Dictionary, battle: Dictionary, facts: Array, screen: int)

## [param seat] lost its connection during the run, which is paused until it is back or removed.
## Every peer, the host included, on the host's word.
signal seat_dropped(seat: int)

## The dropped [param seat] is connected again, with the run from a fresh snapshot. Every peer that
## was waiting for it.
signal seat_rejoined(seat: int)

## [param seat] left the run for good: the host removed it after its wait ([method remove_seat]),
## or it forfeited. It never comes back. Every peer but a forfeiting seat's own, which hears
## [signal left_run].
signal seat_removed(seat: int)

## The host let this client's seat go after its forfeit settled: [param record] is its archive
## record, null when the host had none or it didn't load. A lobby's client then archives it and
## goes to the main menu. Clients only.
signal left_run(record: ArchiveRecord)

## The host ended the match for everyone ([method end_match], its Save & Quit): the run resumes
## from the host's save through the lobby later. A lobby's client then goes to the main menu,
## which leaves the lobby. Clients only.
signal match_ended()

## The ready gate [param key] changed, in [code]TeamReadyStatus.set_state()[/code]'s types: the
## seats Ready and Loaded, ascending, each seat's load (0.0 to 1.0) and each seat waited for by
## name. No names: the gate closed. Every peer: the host on its own gate, a client on the host's.
signal gate_changed(
		key: Vector2i,
		ready_seats: PackedInt32Array,
		loaded_seats: PackedInt32Array,
		progress_by_seat: Dictionary[int, float],
		names: Dictionary[int, String],
)

## Host only: every seat of the open gate [param key] has loaded its step, once per gate. The
## step may take input; a battle may begin its first Phase Start.
signal gate_loaded(key: Vector2i)

## Host only: every seat of the gate [param key] is Ready and Loaded and the run isn't paused; the
## gate has closed, so this comes once. The host performs the step's transition and routes.
signal gate_released(key: Vector2i)

## What a notice says. Sent as an int: [b]append only[/b], with explicit values; the build
## fingerprint covers it ([NetContract]).
enum NoticeKind {
	## The sender's selected unit on a map, for teammates' markers: data
	## [code][session id, unit id][/code], the id empty for none.
	SELECTION = 0,
	## Retired: only the host routes, so no peer sends it ([method send_notice] refuses it). Kept
	## so no value is reused; a host that receives one logs it and drops it. Data empty.
	ROUTE = 1,
	## The sender's fast-forward hold changed: data [code][session id, held][/code], the map it
	## holds on and whether it holds. A map other players have units on plays fast only while
	## every one of them holds ([BattleController]).
	FAST_FORWARD = 2,
}

## The token [method send_combat] and [method send_campaign] return when nothing was sent. Real
## tokens start at 1.
const NO_TOKEN: int = 0

## Seconds a seat must have been dropped before [method remove_seat] may remove it (the vision's
## first pass).
const REMOVE_WAIT: float = 120.0

# ASSUMPTION: the pause SteamNetwork gives a refused join before cutting it
# (_REFUSAL_DISCONNECT_SECONDS), itself without a basis; NT8 checks it live.
## Seconds the host keeps a forfeiter's connection after letting its seat go, so its archive
## record arrives before the cut; counted in [method Node._process]. A leaver whose main menu
## leaves the lobby first needs no cut.
const LET_GO_WAIT: float = 1.0

## Milliseconds between two of this machine's load progress messages
## ([method send_load_progress]); one sooner is skipped. 10 Hz, the low end of the multiplayer
## standards' 10-20 Hz: the longest screen load, the battle's (about 0.9 s), sends about nine.
const PROGRESS_INTERVAL_MSEC: int = 100

## [method set_shown_screen]'s screen while none takes input: one loading, or waiting for its run.
const NO_SCREEN: int = -1

## [method hold_seq]'s seq while a client's mirror holds no run.
const NO_SEQ: int = -1

# The NetLog autoload's script, for its Category type.
const NetLogScript = preload("res://scripts/autoload/net_log.gd")

# The wait overlay, loaded at the first wait, so a run nobody drops from never loads UI here.
const _OVERLAY_PATH: String = "res://ui/net/seat_wait_overlay.tscn"

# The host's peer id, on every peer of a Godot session.
const _HOST_PEER: int = 1

# Why a client's command settled without resolving, before any rule looked at it.
const _NOT_SEATED: String = "not seated"
const _PAUSED: String = "paused"
const _MALFORMED: String = "malformed"
const _NO_RUN: String = "no run"
const _NO_BATTLE: String = "no battle"
const _NO_MAP: String = "no such map"

# The key the run capture keeps its seats' sections under.
const _RUN_SEATS_KEY: String = "seats"

# The key the run capture keeps the open swap proposals under, each a UnitSwap.capture(), in the
# order made: they live only in the host's memory, so no section holds them.
const _RUN_PROPOSALS_KEY: String = "swap_proposals"

# The key the run capture keeps the run's last fact seq under (_last_seq()): a mirror holds the
# run up to it once the capture is restored, which its Loaded at a gate waits for.
const _RUN_SEQ_KEY: String = "seq"

# The label of the batch that carries what a battle's end recorded, for the client's log.
const _BATTLE_END_LABEL: String = "battle end"

# Slots of a SELECTION notice's data: the map's session id, the unit id.
const _SELECTION_FIELDS: int = 2

# Slots of a FAST_FORWARD notice's data: the map's session id, whether the sender holds.
const _FAST_FORWARD_FIELDS: int = 2

# The settings a client sends the host (seat_settings()), each a SettingsData key.
# NOTE: the fingerprint covers RPCs and notice kinds, not these keys: a key added here is a wire
# change it misses, so an older host drops the newer client's settings as malformed (logged) and
# uses each setting's default.
const _SEAT_SETTING_KEYS: PackedStringArray = [SettingsData.OPENING_SWAP_KEY]

# A sync request's keys (ClientMirror's): the battle held as [floor, node] or empty, each map's
# last seq by session id, and whether only a fresh snapshot will do.
const _HAVE_BATTLE: String = "battle"
const _HAVE_SEQS: String = "seqs"
const _HAVE_FRESH: String = "fresh"

# _sync()'s screen when no battle is open.
const _NO_SCREEN: int = -1

# A catch-up batch's label, for the client's log.
const _CATCH_UP_LABEL: String = "catch-up"

# Steam's limit on one message (k_cbMaxSteamNetworkingSocketsMessageSizeSend, Valve's
# steamnetworkingtypes.h); a larger send fails. ENet's and the loopback's are far larger.
const _STEAM_MESSAGE_LIMIT: int = 512 * 1024
# ASSUMPTION: room for Godot's RPC header and GodotSteam's own packet header, which couldn't be
# read; NT8 checks it live.
const _SEND_MARGIN: int = 1024
# The most a message's measured size may be: _size_of() of its arguments.
const _SEND_BUDGET: int = _STEAM_MESSAGE_LIMIT - _SEND_MARGIN

# The packed form of _sync's and _campaign_batch's arguments: this format byte, their encoded
# size (u32), their MD5 (16 bytes), then their var_to_bytes() compressed with _PACK_MODE. The
# fingerprint covers the format (NetContract); change it with the layout or the mode.
const _PACK_FORMAT: int = 1
const _PACK_MODE: FileAccess.CompressionMode = FileAccess.COMPRESSION_ZSTD
const _PACK_SIZE_AT: int = 1
const _PACK_DIGEST_AT: int = 5
const _PACK_HEADER: int = 21
# ASSUMPTION: Godot's own default limit on one Variant decoded from a packet peer
# (PacketPeer.encode_buffer_max_size, 8 MiB); the largest message measured is about 350 KB.
const _UNPACK_LIMIT: int = 8 * 1024 * 1024

## Which connection holds which seat. On the host it decides every client's seat; on a client it
## gives this machine's own. [b]Null:[/b] none is known, so every client's command settles "not
## seated" and no client hears the run. Built by [method seat_members] for a lobby's run.
var seats: SeatDirectory = null

var _next_token: int = NO_TOKEN + 1

# The run session and battle whose batches the host sends; null when there is none.
var _session: CampaignSession = null
var _encounter: CombatEncounter = null

# The API whose connection signals are connected: the one this node had when it entered the tree.
var _api: MultiplayerAPI = null

# The battle's snapshot is due on the next frame.
var _push_pending: bool = false

# The run's fact count when the open battle opened: what its end records comes after it.
var _battle_from: int = 0

# Seconds each seat this machine waits for has waited, from the host's _seat_changed(); on a
# client that lost the host, the host's seat alone.
var _waits: Dictionary[int, float] = {}
var _host_lost: bool = false

# Each seat's Steam id, as seat_members() last gave them; empty when seats was set from outside.
var _players: Dictionary[int, int] = {}

var _overlay: SeatWaitOverlay = null

# Host: each client seat's settings as it last sent them this run, by seat. Never saved: settings
# belong to each player's save file, not the run.
var _settings_by_seat: Dictionary[int, Dictionary] = {}

# Client: the settings object last sent to the host; SaveService replaces it on every Apply, so a
# new one is sent. Null until the first send of a run, and again once the host is lost.
var _sent_settings: SettingsData = null

# Host: each let-go forfeiter's peer and the seconds before its connection is cut (_let_go()).
# Kept past the run's end: a leaver is cut off whatever the run does next.
var _letting_go: Dictionary[int, float] = {}

# Host: the ready gate, open while a hand-off waits, and whether its every-seat-loaded was told.
# Never saved: a resumed run opens its gates afresh.
var _gate: ReadyGate = ReadyGate.new()
var _is_gate_loaded_told: bool = false

# Client: the gate state the host last sent; closed before any.
var _heard_gate: ReadyGate.GateState = ReadyGate.GateState.new()

# This machine's last load progress message: its gate, its fraction and when (msec).
var _progress_key: Vector2i = ReadyGate.NO_KEY
var _progress_sent: float = -1.0
var _progress_msec: int = 0

# The screen this machine shows taking input (set_shown_screen()), the run seq a client's mirror
# holds (hold_seq()), and the gate this machine sent Loaded for since that screen showed.
var _shown_screen: int = NO_SCREEN
var _held_seq: int = NO_SEQ
var _loaded_key: Vector2i = ReadyGate.NO_KEY


func _ready() -> void:
	CampaignService.session_started.connect(_on_campaign_service_session_started)
	CampaignService.session_ended.connect(_on_campaign_service_session_ended)
	SteamNetwork.lobby_state_changed.connect(_on_steam_network_lobby_state_changed)
	_api = multiplayer
	_api.peer_disconnected.connect(_on_multiplayer_peer_disconnected)
	_api.server_disconnected.connect(_on_multiplayer_server_disconnected)
	# A relay that joins the tree after the session was built (one under a test branch) follows it
	# from now.
	_follow(CampaignService.session)


func _exit_tree() -> void:
	_follow(null)
	CampaignService.session_started.disconnect(_on_campaign_service_session_started)
	CampaignService.session_ended.disconnect(_on_campaign_service_session_ended)
	SteamNetwork.lobby_state_changed.disconnect(_on_steam_network_lobby_state_changed)
	if is_instance_valid(_api):
		_api.peer_disconnected.disconnect(_on_multiplayer_peer_disconnected)
		_api.server_disconnected.disconnect(_on_multiplayer_server_disconnected)
	_api = null


# Pushes a battle's snapshot on the idle frame after it opened, counts every wait on, cuts off a
# let-go forfeiter once its time is up, and on a client in a run sends its settings when they
# are new to the host.
func _process(delta: float) -> void:
	if _push_pending:
		_push_pending = false
		_push_battle()
	for seat: int in _waits.keys():
		_waits[seat] += delta
	for peer: int in _letting_go.keys():
		_letting_go[peer] -= delta
		if _letting_go[peer] <= 0.0:
			_letting_go.erase(peer)
			_cut_off(peer)
	if _session != null and SaveService.settings != _sent_settings and _is_client():
		_send_settings()


## Asks the host for the state [param have] describes as missing ([ClientMirror]'s request) and
## returns whether it was sent; the answer is [signal sync_received]. False, sending nothing, on
## the host and in solo.
func request_sync(have: Dictionary) -> bool:
	if not _is_client():
		push_error("NetRelay: only a client asks the host for state.")
		return false
	return _send([_HOST_PEER], &"_request_sync", [have])


## Sends [param command], for the map [param session_id], from this client to the host and
## returns its token for [signal command_settled]. Nothing changes here until batches arrive.
## [constant NO_TOKEN], sending nothing, on the host, in solo, for null, for a command with no
## wire form, or when it can't be sent (over the message limit).
func send_combat(command: Command, session_id: int) -> int:
	if command == null or not _is_client():
		push_error("NetRelay: only a client sends a combat command to the host.")
		return NO_TOKEN
	var wire: Array = command.to_wire()
	if wire.is_empty():
		return NO_TOKEN
	var token: int = _take_token()
	if not _send([_HOST_PEER], &"_submit_combat", [wire, session_id, token]):
		return NO_TOKEN
	return token


## As [method send_combat], for a campaign command.
func send_campaign(command: CampaignCommand) -> int:
	if command == null or not _is_client():
		push_error("NetRelay: only a client sends a campaign command to the host.")
		return NO_TOKEN
	var wire: Array = command.to_wire()
	if wire.is_empty():
		return NO_TOKEN
	var token: int = _take_token()
	if not _send([_HOST_PEER], &"_submit_campaign", [wire, token]):
		return NO_TOKEN
	return token


## Tells every other seated peer this machine's notice of [enum NoticeKind] [param kind] with
## [param data]: a client's goes through the host, which forwards it, the host's straight to every
## client. Does nothing in solo. Refused, with an error, for data its kind doesn't allow, a
## [constant NoticeKind.ROUTE] from anyone, or a host that holds no seat in [member seats].
func send_notice(kind: int, data: Array) -> void:
	if not NetGate.has_session(multiplayer):
		return
	if not _is_notice_valid(kind, data):
		push_error("NetRelay: notice %d with data %s isn't allowed." % [kind, data])
		return
	if kind == NoticeKind.ROUTE:
		push_error("NetRelay: only the host routes, and it needs no notice to; none is sent.")
		return
	if not multiplayer.is_server():
		_send([_HOST_PEER], &"_notice", [SeatDirectory.NO_SEAT, kind, data])
		return
	var seat: int = _seat_of(multiplayer.get_unique_id())
	if seat == SeatDirectory.NO_SEAT:
		push_error("NetRelay: the host holds no seat to send a notice for.")
		return
	_send(_seated_peers(), &"_notice", [seat, kind, data])


## Seats the run: [param steam_ids_by_seat] is each seat's Steam id (the campaign's players),
## [param peers_by_steam_id] each admitted member's peer. The first call builds [member seats]
## ([method SeatDirectory.build]); later ones bring it up to date, a seat whose member left
## dropped, one whose Steam id is back under a peer reconnected. On the host a drop pauses the run
## for everyone, and a return is the rejoin, sent a fresh snapshot. A removed seat stays removed.
func seat_members(
		steam_ids_by_seat: Dictionary[int, int], peers_by_steam_id: Dictionary[int, int]
) -> void:
	_players = steam_ids_by_seat.duplicate()
	if seats == null:
		seats = SeatDirectory.build(steam_ids_by_seat, peers_by_steam_id)
		_admit_campaign()
		for seat: int in seats.dropped_seats():
			_announce_drop(seat)
		return
	for seat: int in seats.seats():
		if seats.state_of(seat) == SeatDirectory.State.REMOVED:
			continue
		var steam_id: int = seats.steam_id_of_seat(seat)
		var peer: int = peers_by_steam_id.get(steam_id, SeatDirectory.NO_PEER)
		var held: int = seats.peer_of_seat(seat)
		if peer == held:
			continue
		if held != SeatDirectory.NO_PEER:
			seats.drop_peer(held)
			_announce_drop(seat)
		if peer > SeatDirectory.NO_PEER and seats.reconnect(steam_id, peer) == seat:
			_announce_rejoin(seat, peer)


## Host only: tells every seated client the match is over ([signal match_ended]) before the host
## leaves on its Save & Quit, so each goes to its main menu rather than waiting to reconnect.
## Returns whether every message went; false, sending nothing, off the host. A client the message
## doesn't reach still loses the host and ends up at its main menu as before (SteamNetwork).
func end_match() -> bool:
	if not _is_host():
		push_error("NetRelay: only the host ends the match.")
		return false
	NetLog.info(NetLog.Category.LOBBY, "NetRelay: the host ends the match for everyone.")
	return _send(_seated_peers(), &"_match_ended", [])


## Host only: removes the dropped [param seat] for good once it has waited [constant REMOVE_WAIT]
## seconds, telling every peer ([signal seat_removed]); its Steam id is no longer admitted. The run
## is the caller's: [SeatWaitOverlay]'s Remove runs [code]CampaignService.forfeit_seat()[/code]
## first. Returns false, changing nothing, off the host, for a seat that isn't dropped, or before
## the wait.
func remove_seat(seat: int) -> bool:
	if not _is_host() or seats == null:
		push_error("NetRelay: only the host removes a seat.")
		return false
	var waited_for: float = waited(seat)
	if seats.state_of(seat) != SeatDirectory.State.DROPPED or waited_for < REMOVE_WAIT:
		return false
	seats.remove_seat(seat)
	_admit_campaign()
	_send_seat_changed(seat, SeatDirectory.State.REMOVED, waited_for)
	return true


## The settings [param seat]'s player last sent the host this run, by [SettingsData] key
## ([code]"opening_swap"[/code]: bool); a copy. Empty for a seat that sent none, the host's own
## seat (its settings are this machine's) and off the host. Kept until the run ends or the seat
## is removed, never saved.
func seat_settings(seat: int) -> Dictionary:
	var kept: Dictionary = _settings_by_seat.get(seat, {})
	return kept.duplicate()


## Whether this machine waits for a seat: a dropped one, or, on a client, the host it lost.
## Nothing resolves meanwhile; batches already sent still play.
func is_paused() -> bool:
	return not _waits.is_empty()


## The seats this machine waits for, in ascending order: the dropped ones, or the host's alone on
## a client that lost it ([method is_host_lost]).
func waiting_seats() -> PackedInt32Array:
	var waiting: PackedInt32Array = PackedInt32Array(_waits.keys())
	waiting.sort()
	return waiting


## Seconds [param seat] has been waited for, counted on this machine from the host's word; 0 when
## it isn't.
func waited(seat: int) -> float:
	return _waits.get(seat, 0.0)


## Whether this client lost the host during the run and waits to be back.
func is_host_lost() -> bool:
	return _host_lost


## Host only: opens the ready gate of [param screen], keyed by it and the run's last fact seq, for
## every seat still in the run (a dropped one too: the gate waits for it); a gate open before
## closes. Every seated client hears it ([signal gate_changed]); the host's own seat sends Loaded
## before this returns when it shows [param screen] already. Returns the key;
## [constant ReadyGate.NO_KEY] in solo, where a press acts at once, with no run or seats, and,
## with an error, on a client.
func open_gate(screen: SceneRouter.Screen) -> Vector2i:
	if not NetGate.has_session(multiplayer):
		return ReadyGate.NO_KEY
	if not multiplayer.is_server():
		push_error("NetRelay: only the host opens a ready gate.")
		return ReadyGate.NO_KEY
	if seats == null or _session == null or _session.run == null:
		return ReadyGate.NO_KEY
	var key: Vector2i = ReadyGate.key_of(_last_seq(), screen)
	if _gate.is_open():
		NetLog.info(NetLog.Category.SCENE, "NetRelay: gate %s gives way to gate %s." % [
			_describe_gate(_gate.get_key()), _describe_gate(key),
		])
	if not _gate.open(key, _gate_names()):
		push_error("NetRelay: gate %s has no seat to wait for." % [_describe_gate(key)])
		return ReadyGate.NO_KEY
	_is_gate_loaded_told = false
	_loaded_key = ReadyGate.NO_KEY
	NetLog.info(NetLog.Category.SCENE, "NetRelay: opened gate %s for seats %s." % [
		_describe_gate(key), _gate.state().names.keys(),
	])
	_announce_gate(_gate.state())
	_acknowledge()
	return key


## Host only: closes the open gate without letting the team through; every seated client hears
## it closed (no seats). Nothing when none is open.
func close_gate() -> void:
	if not _is_host() or not _gate.is_open():
		return
	var key: Vector2i = _gate.get_key()
	_gate.close()
	_loaded_key = ReadyGate.NO_KEY
	NetLog.info(NetLog.Category.SCENE, "NetRelay: closed gate %s." % [_describe_gate(key)])
	_announce_gate(ReadyGate.GateState.closed(key))


## The ready gate as this machine knows it: on the host its own, on a client the state the host
## last sent; closed ([method ReadyGate.GateState.is_open]) when there is none. A copy.
func gate_state() -> ReadyGate.GateState:
	if _is_client():
		return _heard_gate.copy()
	return _gate.state()


## This machine's seat presses Ready ([param is_ready]) or takes it back at the gate [param key]:
## a client's goes to the host, the host's applies at once. Returns whether it was sent, or on
## the host taken; false in solo (no gate) and for a key that isn't the open gate's on the host.
func send_seat_ready(key: Vector2i, is_ready: bool) -> bool:
	if not NetGate.has_session(multiplayer):
		return false
	if multiplayer.is_server():
		return _take_ready(multiplayer.get_unique_id(), key, is_ready)
	return _send([_HOST_PEER], &"_seat_ready", [key, is_ready])


## As [method send_seat_ready], this machine's load of the step of [param key] so far,
## [param fraction] 0.0 to 1.0. Sent only when it changed, at most every
## [constant PROGRESS_INTERVAL_MSEC] for one gate; false when skipped, and, with an error, for a
## fraction that isn't one ([method ReadyGate.is_fraction]).
func send_load_progress(key: Vector2i, fraction: float) -> bool:
	if not NetGate.has_session(multiplayer):
		return false
	if not ReadyGate.is_fraction(fraction):
		push_error("NetRelay: a load progress of %s isn't 0 to 1." % [fraction])
		return false
	var now: int = Time.get_ticks_msec()
	if key == _progress_key and (
			fraction == _progress_sent or now - _progress_msec < PROGRESS_INTERVAL_MSEC
	):
		return false
	_progress_key = key
	_progress_sent = fraction
	_progress_msec = now
	if multiplayer.is_server():
		return _take_progress(multiplayer.get_unique_id(), key, fraction)
	return _send([_HOST_PEER], &"_seat_load_progress", [key, fraction])


## As [method send_seat_ready]: this machine has applied the run up to the gate [param key]'s seq
## and shown its screen. Final for the gate. Every machine sends it on its own once both hold
## ([method set_shown_screen], [method hold_seq]).
func send_loaded(key: Vector2i) -> bool:
	if not NetGate.has_session(multiplayer):
		return false
	if multiplayer.is_server():
		return _take_loaded(multiplayer.get_unique_id(), key)
	return _send([_HOST_PEER], &"_seat_loaded", [key])


## This machine now shows [param screen] (a [code]SceneRouter.Screen[/code]) taking input, or
## [constant NO_SCREEN] while one loads or waits for its run; [code]SceneRouter[/code] calls it,
## tests call it on a branch's relay. Showing the screen of the gate this machine knows, with its
## seq held, sends Loaded ([method send_loaded]); a new showing sends it again (a rejoin's reload).
func set_shown_screen(screen: int) -> void:
	if screen == _shown_screen:
		return
	_shown_screen = screen
	_loaded_key = ReadyGate.NO_KEY
	_acknowledge()


## A route's threaded load of [param screen] has reached [param fraction] (0.0 to 1.0, clamped);
## [code]SceneRouter[/code] calls it each frame of the load. Sent as this machine's load progress
## ([method send_load_progress], throttled) while the gate it knows is that screen's and waits for
## this seat's Loaded; nothing otherwise.
func report_load(screen: int, fraction: float) -> void:
	var key: Vector2i = _gate_to_load()
	if key == ReadyGate.NO_KEY or key.y != screen:
		return
	send_load_progress(key, clampf(fraction, 0.0, 1.0))


## Client: its mirror holds the run's facts up to [param seq] ([ClientMirror], after each restore),
## [constant NO_SEQ] for none. Loaded waits for it to reach the gate's seq; the host reads its own
## run instead.
func hold_seq(seq: int) -> void:
	_held_seq = seq
	_acknowledge()


# A client's combat command, on the host: the sender's seat, the pause, the wire form and the map
# are checked first, then it resolves as the host's own would. The sender is told how it settled.
@rpc("any_peer", "call_remote", "reliable")
func _submit_combat(wire: Array, session_id: int, token: int) -> void:
	_log_received(&"_submit_combat", [wire, session_id, token])
	if not _is_host():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if token <= NO_TOKEN:
		_log_dropped(sender, "a combat command with token %d" % [token])
		return
	var seat: int = _seat_of(sender)
	var reason: String = _seat_reason(seat)
	if reason.is_empty():
		var command: Command = Command.from_wire(wire)
		if command == null:
			reason = _MALFORMED
		else:
			command.seat = seat
			reason = _route_combat(command, session_id)
	_settle(sender, token, reason, NetLog.Category.COMBAT)


# As _submit_combat(), for a campaign command, filled by HostFill before it resolves. A forfeit
# that resolved lets its seat go once settled (_let_go()).
@rpc("any_peer", "call_remote", "reliable")
func _submit_campaign(wire: Array, token: int) -> void:
	_log_received(&"_submit_campaign", [wire, token])
	if not _is_host():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if token <= NO_TOKEN:
		_log_dropped(sender, "a campaign command with token %d" % [token])
		return
	var seat: int = _seat_of(sender)
	var reason: String = _seat_reason(seat)
	var is_forfeit: bool = false
	if reason.is_empty():
		var command: CampaignCommand = CampaignCommand.from_wire(wire)
		if command == null:
			reason = _MALFORMED
		else:
			command.seat = seat
			is_forfeit = command is ForfeitCommand
			reason = _route_campaign(command)
	_settle(sender, token, reason, NetLog.Category.CAMPAIGN)
	if is_forfeit and reason.is_empty():
		_let_go(seat, sender)


@rpc("authority", "call_remote", "reliable")
func _command_settled(token: int, reason: String) -> void:
	_log_received(&"_command_settled", [token, reason])
	if multiplayer.is_server():
		return
	command_settled.emit(token, reason)


@rpc("authority", "call_remote", "reliable")
func _combat_batch(wire: Array) -> void:
	_log_received(&"_combat_batch", [wire])
	if multiplayer.is_server():
		return
	combat_batch_received.emit(wire)


@rpc("authority", "call_remote", "reliable")
func _encounter_batch(wire: Array) -> void:
	_log_received(&"_encounter_batch", [wire])
	if multiplayer.is_server():
		return
	encounter_batch_received.emit(wire)


# A campaign batch's facts and the run's capture, packed (_pack()); one that doesn't unpack to
# that shape is dropped, and the next batch or sync brings the run again.
@rpc("authority", "call_remote", "reliable")
func _campaign_batch(packed: PackedByteArray) -> void:
	_log_received(&"_campaign_batch", [packed])
	if multiplayer.is_server():
		return
	var args: Array = _unpack(packed)
	if not _is_campaign_batch_shape(args):
		_log_dropped(multiplayer.get_remote_sender_id(), "a campaign batch that doesn't unpack")
		return
	campaign_batch_received.emit(args[0] as Array, args[1] as Dictionary)


# A seated client's request for state, on the host: answered to it alone, the same way however
# often it asks, so a retry's duplicate is harmless. An unseated or malformed one is dropped.
@rpc("any_peer", "call_remote", "reliable")
func _request_sync(have: Dictionary) -> void:
	_log_received(&"_request_sync", [have])
	if not _is_host():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if _seat_of(sender) == SeatDirectory.NO_SEAT:
		_log_dropped(sender, "a request for state from no seat")
		return
	if not _is_have_valid(have):
		_log_dropped(sender, "a malformed request for state %s" % [have])
		return
	var battle: Dictionary = {}
	var facts: Array = []
	var screen: int = _NO_SCREEN
	if _is_battle_open():
		screen = SceneRouter.Screen.GAMEPLAY
		var caught_up: Variant = _catch_up(have)
		if caught_up == null:
			battle = _encounter.snapshot()
		else:
			facts = caught_up
	_send_sync([sender], _capture_run(), battle, facts, screen)


# The run, the battle, missed facts and the screen, packed (_pack()); one that doesn't unpack to
# that shape is dropped, and the client's request clock asks again. A client back from losing the
# host has its state here, after the seats' news: the wait is over.
@rpc("authority", "call_remote", "reliable")
func _sync(packed: PackedByteArray) -> void:
	_log_received(&"_sync", [packed])
	if multiplayer.is_server():
		return
	var args: Array = _unpack(packed)
	if not _is_sync_shape(args):
		_log_dropped(multiplayer.get_remote_sender_id(), "a sync that doesn't unpack")
		return
	if _host_lost:
		_host_lost = false
		_waits.erase(CampaignData.HOST_SEAT)
	sync_received.emit(
			args[0] as Dictionary, args[1] as Dictionary, args[2] as Array, args[3] as int
	)


# A seat's connection changed, on every peer, the host's own call included: the waits, the
# signals, the host's gate (_gate_follow_seat()) and, on a client, its directory's drop or removal
# (a return comes with the member list, which carries the new peer). state is a
# SeatDirectory.State.
@rpc("authority", "call_local", "reliable")
func _seat_changed(seat: int, state: int, waited_for: float) -> void:
	# The host calls it directly too, at times inside another peer's RPC: that is no message.
	if not multiplayer.is_server():
		_log_received(&"_seat_changed", [seat, state, waited_for])
	if seat < 0 or waited_for < 0.0 or not SeatDirectory.State.values().has(state):
		_log_dropped(
				multiplayer.get_remote_sender_id(),
				"a seat change %d to %d after %.1f s" % [seat, state, waited_for]
		)
		return
	var is_client_directory: bool = seats != null and not multiplayer.is_server()
	match state:
		SeatDirectory.State.DROPPED:
			if is_client_directory:
				seats.drop_peer(seats.peer_of_seat(seat))
			var is_new: bool = not _waits.has(seat)
			_waits[seat] = waited_for
			if is_new:
				seat_dropped.emit(seat)
		SeatDirectory.State.CONNECTED:
			if _waits.erase(seat):
				seat_rejoined.emit(seat)
		SeatDirectory.State.REMOVED:
			if is_client_directory:
				seats.drop_peer(seats.peer_of_seat(seat))
				seats.remove_seat(seat)
			_waits.erase(seat)
			_settings_by_seat.erase(seat)
			seat_removed.emit(seat)
	_gate_follow_seat(seat, state)
	_show_overlay()


# A notice. Up: any client to the host, which takes the seat from the connection and forwards it
# to every other seated client. A route notice is retired (only the host routes): heard on the
# host it is logged and dropped. Down: only the host's forward is heard, so a client's direct call
# to another client is ignored.
@rpc("any_peer", "call_remote", "reliable")
func _notice(seat: int, kind: int, data: Array) -> void:
	_log_received(&"_notice", [seat, kind, data])
	var sender: int = multiplayer.get_remote_sender_id()
	if not _is_notice_valid(kind, data):
		_log_dropped(sender, "notice %d with data %s" % [kind, data])
		return
	if not multiplayer.is_server():
		if sender == _HOST_PEER and seat > SeatDirectory.NO_SEAT and kind != NoticeKind.ROUTE:
			notice_received.emit(seat, kind, data)
		return
	var from_seat: int = _seat_of(sender)
	if from_seat == SeatDirectory.NO_SEAT:
		_log_dropped(sender, "a notice from no seat")
		return
	if kind == NoticeKind.ROUTE:
		_log_dropped(sender, "a route notice: only the host routes")
		return
	notice_received.emit(from_seat, kind, data)
	var others: Array[int] = _seated_peers()
	others.erase(sender)
	_send(others, &"_notice", [from_seat, kind, data])


# A client's settings, on the host: kept for the seat the connection holds, replacing what it
# sent before. One from no seat, or not exactly the settings _SEAT_SETTING_KEYS names, is dropped.
@rpc("any_peer", "call_remote", "reliable")
func _seat_settings(settings: Dictionary) -> void:
	_log_received(&"_seat_settings", [settings])
	if not _is_host():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var seat: int = _seat_of(sender)
	if seat == SeatDirectory.NO_SEAT:
		_log_dropped(sender, "settings from no seat")
		return
	if not _keep_settings(seat, settings):
		_log_dropped(sender, "malformed settings %s" % [settings])


# This client's archive record, from the host, after its forfeit settled: its seat is gone from
# then on. An envelope that doesn't load is dropped, and the client leaves without a record; an
# empty one means the host had none.
@rpc("authority", "call_remote", "reliable")
func _forfeit_record(envelope: Dictionary) -> void:
	_log_received(&"_forfeit_record", [envelope])
	if multiplayer.is_server():
		return
	var record: ArchiveRecord = null
	if not envelope.is_empty():
		record = ArchiveRecord.new()
		if record.load_envelope(envelope.duplicate(true)) != OK:
			_log_dropped(multiplayer.get_remote_sender_id(), "an archive record that doesn't load")
			record = null
	left_run.emit(record)
	if _is_lobby_relay():
		_leave_run(record)


# The host's Save & Quit: the match is over. A lobby's client goes to the main menu, which leaves
# the lobby and drops its replica, so it never tries to reconnect to the host it hears leave.
@rpc("authority", "call_remote", "reliable")
func _match_ended() -> void:
	_log_received(&"_match_ended", [])
	if multiplayer.is_server():
		return
	match_ended.emit()
	if _is_lobby_relay():
		SceneRouter.goto_screen(SceneRouter.Screen.MAIN_MENU)


# A client's Ready press or take-back, on the host, for the seat its connection holds. One from no
# seat, or for a gate that isn't open or doesn't wait for that seat, is dropped (_gate_seat()).
@rpc("any_peer", "call_remote", "reliable")
func _seat_ready(key: Vector2i, is_ready: bool) -> void:
	_log_received(&"_seat_ready", [key, is_ready])
	if _is_host():
		_take_ready(multiplayer.get_remote_sender_id(), key, is_ready)


# A client's load progress, on the host, as _seat_ready(); one that isn't a fraction is dropped.
# Reliable, so it never arrives after the same client's _seat_loaded; the sender throttles it.
@rpc("any_peer", "call_remote", "reliable")
func _seat_load_progress(key: Vector2i, fraction: float) -> void:
	_log_received(&"_seat_load_progress", [key, fraction])
	if not _is_host():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not ReadyGate.is_fraction(fraction):
		_log_dropped(sender, "a load progress of %s" % [fraction])
		return
	_take_progress(sender, key, fraction)


# A client has loaded its step, on the host, as _seat_ready().
@rpc("any_peer", "call_remote", "reliable")
func _seat_loaded(key: Vector2i) -> void:
	_log_received(&"_seat_loaded", [key])
	if _is_host():
		_take_loaded(multiplayer.get_remote_sender_id(), key)


# The host's gate state, on a client: kept for gate_state() and passed on, then this machine's
# Loaded once it is due (a client that arrived first, a rejoin, a gate opened again). A state of
# the gate this seat was shown Loaded in that no longer lists it means the host forgot it (the
# same key opened again, no fact since), so it is sent again; one that never listed it waits for
# the Loaded in flight. One that doesn't read as a state (ReadyGate.GateState.read()) is dropped.
@rpc("authority", "call_remote", "reliable")
func _gate_state(
		key: Vector2i,
		ready_seats: PackedInt32Array,
		loaded_seats: PackedInt32Array,
		progress_by_seat: Dictionary,
		names: Dictionary,
) -> void:
	_log_received(&"_gate_state", [key, ready_seats, loaded_seats, progress_by_seat, names])
	if multiplayer.is_server():
		return
	var heard: ReadyGate.GateState = ReadyGate.GateState.read(
			key, ready_seats, loaded_seats, progress_by_seat, names
	)
	if heard == null:
		_log_dropped(multiplayer.get_remote_sender_id(), "a malformed state of gate %s" % [
			_describe_gate(key),
		])
		return
	var seat: int = _seat_of(multiplayer.get_unique_id())
	var was_loaded: bool = (
			_heard_gate.key == heard.key and _heard_gate.loaded_seats.has(seat)
	)
	_heard_gate = heard
	if not heard.is_open() or (was_loaded and not heard.loaded_seats.has(seat)):
		_loaded_key = ReadyGate.NO_KEY
	_emit_gate_changed(heard)
	_acknowledge()


func _is_host() -> bool:
	return NetGate.has_session(multiplayer) and multiplayer.is_server()


func _is_client() -> bool:
	return NetGate.has_session(multiplayer) and not multiplayer.is_server()


# Whether this is the relay on SteamNetwork's API in a lobby: the one that seats a real run.
func _is_lobby_relay() -> bool:
	return SteamNetwork.has_active_session() and multiplayer == SteamNetwork.multiplayer


func _is_battle_open() -> bool:
	return _encounter != null and not _encounter.is_closed


func _take_token() -> int:
	var token: int = _next_token
	_next_token += 1
	return token


# The seat peer_id holds in seats; NO_SEAT without a directory.
func _seat_of(peer_id: int) -> int:
	return SeatDirectory.NO_SEAT if seats == null else seats.seat_of_peer(peer_id)


# The peer to tell about seat's own rejection; NO_PEER for this machine, a dropped seat or none.
func _peer_of(seat: int) -> int:
	if seats == null:
		return SeatDirectory.NO_PEER
	var peer: int = seats.peer_of_seat(seat)
	return SeatDirectory.NO_PEER if peer == multiplayer.get_unique_id() else peer


# The connected peers that hold a seat: the only ones the run's traffic goes to. Empty with no
# directory, so a connection the host hasn't admitted (or is refusing) hears nothing.
func _seated_peers() -> Array[int]:
	var peers: Array[int] = []
	if seats == null:
		return peers
	for peer: int in multiplayer.get_peers():
		if seats.seat_of_peer(peer) != SeatDirectory.NO_SEAT:
			peers.append(peer)
	return peers


# Why a command from seat can't be taken now: no seat, or the run paused by a dropped seat.
func _seat_reason(seat: int) -> String:
	if seat == SeatDirectory.NO_SEAT:
		return _NOT_SEATED
	if not seats.dropped_seats().is_empty():
		return _PAUSED
	return ""


# Resolves command on the map session_id of the open battle; returns its rejection, empty when it
# resolved.
func _route_combat(command: Command, session_id: int) -> String:
	var run_session: CampaignSession = CampaignService.session
	if run_session == null or run_session.encounter == null:
		return _NO_BATTLE
	if run_session.encounter.get_session(session_id) == null:
		return _NO_MAP
	for batch: CombatSession.FactBatch in CampaignService.submit_combat(command, session_id):
		if batch.arrival == command.arrival and batch.is_rejected():
			return batch.rejected_reason
	return ""


# Fills and resolves command on the run; returns its rejection, empty when it resolved. A forfeit
# runs as the host's own does (CampaignService.forfeit_seat()), so its record is built and its
# seat leaves the campaign. A route vote takes the map gate's Ready seats as locked.
func _route_campaign(command: CampaignCommand) -> String:
	var run_session: CampaignSession = CampaignService.session
	if run_session == null or run_session.run == null:
		return _NO_RUN
	if command is ForfeitCommand:
		var left: CampaignBatch = CampaignService.forfeit_seat(command.seat)
		return _NO_RUN if left == null else left.rejected_reason
	var filled: CampaignCommand = HostFill.complete(command, run_session)
	if filled == null:
		return _MALFORMED
	if filled is RouteVoteCommand:
		(filled as RouteVoteCommand).locked_seats = _locked_votes()
	var batch: CampaignBatch = CampaignService.submit_command(filled)
	return _NO_RUN if batch == null else batch.rejected_reason


func _settle(sender: int, token: int, reason: String, category: NetLogScript.Category) -> void:
	if not reason.is_empty():
		NetLog.warn(
				category,
				"NetRelay: peer %d's command %d settled - %s" % [sender, token, reason]
		)
	_send([sender], &"_command_settled", [token, reason])


# Keeps settings as seat's when they are exactly _SEAT_SETTING_KEYS, each a bool; returns whether
# they were kept.
func _keep_settings(seat: int, settings: Dictionary) -> bool:
	if settings.size() != _SEAT_SETTING_KEYS.size():
		return false
	for key: String in _SEAT_SETTING_KEYS:
		if not settings.get(key, null) is bool:
			return false
	_settings_by_seat[seat] = settings.duplicate()
	return true


# Client: this machine's settings to the host, the one SaveService holds now.
func _send_settings() -> void:
	_sent_settings = SaveService.settings
	var settings: Dictionary = {SettingsData.OPENING_SWAP_KEY: _sent_settings.is_opening_swap_on}
	_send([_HOST_PEER], &"_seat_settings", [settings])


func _log_dropped(sender: int, what: String) -> void:
	NetLog.warn(NetLog.Category.LOBBY, "NetRelay: dropped %s from peer %d." % [what, sender])


# Sends the RPC method with args to each of peers, one message each, and logs each; returns
# whether every one went. Measured once: over _SEND_BUDGET it goes to nobody, with an error, since
# Steam would refuse it; a batch lost so is repaired as any gap is (a client's sync request).
func _send(peers: Array[int], method: StringName, args: Array) -> bool:
	if peers.is_empty():
		return true
	var size: int = _size_of(args)
	var category: NetLogScript.Category = _category_of(method)
	if size > _SEND_BUDGET:
		NetLog.error(category, "NetRelay: %s is %d B, over the %d B a message may be; not sent." % [
			_kind_of(method), size, _SEND_BUDGET,
		])
		return false
	var is_logged: bool = NetLog.would_log(NetLog.Level.INFO, category)
	var sent: bool = true
	for peer: int in peers:
		var err: Error = callv(&"rpc_id", [peer, method] + args)
		if err != OK:
			push_error("NetRelay: %s to peer %d wasn't sent - %s" % [
				_kind_of(method), peer, error_string(err),
			])
			sent = false
		elif is_logged:
			NetLog.info(category, "NetRelay: sent %s, %d B, to peer %d." % [
				_kind_of(method), size, peer,
			])
	return sent


# _sync's arguments, packed once for every peer.
func _send_sync(
		peers: Array[int], run: Dictionary, battle: Dictionary, facts: Array, screen: int
) -> void:
	if not peers.is_empty():
		_send(peers, &"_sync", [_pack([run, battle, facts, screen])])


# A campaign batch's facts with the run's capture as it stands, packed once for every peer.
func _send_campaign_batch(peers: Array[int], facts: Array) -> void:
	if not peers.is_empty():
		_send(peers, &"_campaign_batch", [_pack([facts, _capture_run()])])


# The line for a relay message that arrived, before anything checks it; the host's own call of a
# call_local RPC has no sender and isn't a message.
func _log_received(method: StringName, args: Array) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	var category: NetLogScript.Category = _category_of(method)
	if sender == 0 or not NetLog.would_log(NetLog.Level.INFO, category):
		return
	NetLog.info(category, "NetRelay: received %s, %d B, from peer %d." % [
		_kind_of(method), _size_of(args), sender,
	])


# The open battle's snapshot to every seated client, as it stands between commands.
func _push_battle() -> void:
	if not _is_host() or not _is_battle_open():
		return
	var battle: Dictionary = _encounter.snapshot()
	if battle.is_empty():
		return
	_send_sync(_seated_peers(), _capture_run(), battle, [], SceneRouter.Screen.GAMEPLAY)


# Host: tells every seated peer, and this one, that seat's connection is now state.
func _send_seat_changed(seat: int, state: SeatDirectory.State, waited_for: float) -> void:
	_send(_seated_peers(), &"_seat_changed", [seat, state, waited_for])
	_seat_changed(seat, state, waited_for)


# Host: seat dropped, so the run pauses for everyone.
func _announce_drop(seat: int) -> void:
	if not _is_host():
		return
	NetLog.warn(NetLog.Category.LOBBY, "NetRelay: seat %d dropped; the run is paused." % [seat])
	_send_seat_changed(seat, SeatDirectory.State.DROPPED, 0.0)


# Host: seat is back as peer. Everyone hears it; the peer also hears every seat still dropped or
# removed, gets the run's replica on a lobby's run (a crashed client holds none), a fresh
# snapshot of the run and the open battle, never a catch-up across the reconnect, and the open
# gate's state.
func _announce_rejoin(seat: int, peer: int) -> void:
	if not _is_host():
		return
	NetLog.info(NetLog.Category.LOBBY, "NetRelay: seat %d rejoined as peer %d." % [seat, peer])
	_send_seat_changed(seat, SeatDirectory.State.CONNECTED, waited(seat))
	for other: int in seats.seats():
		var state: int = seats.state_of(other)
		if state == SeatDirectory.State.DROPPED or state == SeatDirectory.State.REMOVED:
			_send([peer], &"_seat_changed", [other, state, waited(other)])
	if _is_lobby_relay():
		SaveService.send_run_to(peer)
	var battle: Dictionary = {}
	var screen: int = _NO_SCREEN
	if _is_battle_open():
		battle = _encounter.snapshot()
		screen = SceneRouter.Screen.GAMEPLAY
	_send_sync([peer], _capture_run(), battle, [], screen)
	if _gate.is_open():
		_send([peer], &"_gate_state", _gate.state().to_args())


# Host: the forfeiting seat, connected as peer, gets its archive record first (an empty envelope
# without one), then leaves the directory for good, as a removal does: nobody waits for it, its
# account is no longer admitted, and every other seated peer hears it removed. Seatless, it hears
# no more run traffic; its connection is cut LET_GO_WAIT later unless it left first.
func _let_go(seat: int, peer: int) -> void:
	var record: ArchiveRecord = SaveService.take_forfeit_record(seat)
	var envelope: Dictionary = {}
	if record != null:
		envelope = record.to_envelope()
	_send([peer], &"_forfeit_record", [envelope])
	seats.drop_peer(peer)
	seats.remove_seat(seat)
	_admit_campaign()
	NetLog.info(NetLog.Category.LOBBY, "NetRelay: seat %d forfeited and was let go." % [seat])
	_send_seat_changed(seat, SeatDirectory.State.REMOVED, 0.0)
	_letting_go[peer] = LET_GO_WAIT


# Host: cuts the let-go forfeiter's connection, if it is still there. Its member entry goes with
# it (SteamNetwork); its seat left the directory already, so nobody waits for it.
func _cut_off(peer: int) -> void:
	if not _is_host() or not multiplayer.get_peers().has(peer):
		return
	NetLog.info(NetLog.Category.LOBBY, "NetRelay: cutting off peer %d, which forfeited." % [peer])
	multiplayer.multiplayer_peer.disconnect_peer(peer)


# A lobby's client whose seat left: its record into this machine's archive, then the main menu,
# which leaves the lobby (SceneRouter).
func _leave_run(record: ArchiveRecord) -> void:
	if record != null:
		var err: Error = SaveService.archive_forfeit_record(record)
		if err != OK:
			push_warning("NetRelay: the forfeit record wasn't archived - %s" % [error_string(err)])
	SceneRouter.goto_screen(SceneRouter.Screen.MAIN_MENU)


# Host of a lobby's run: only the run's seats that aren't removed may join, so a dropped seat's
# account gets back in and nobody else does (LobbyAdmission refuses a connected one's repeat).
func _admit_campaign() -> void:
	if not _is_lobby_relay() or not multiplayer.is_server():
		return
	var steam_ids: PackedInt64Array = []
	for seat: int in seats.seats():
		if seats.state_of(seat) != SeatDirectory.State.REMOVED:
			steam_ids.append(seats.steam_id_of_seat(seat))
	SteamNetwork.set_required_steam_ids(steam_ids)


# A lobby's run, seated from its campaign (the host's, or a client's replica of it) and the
# admitted members. Nothing elsewhere.
func _seat_lobby() -> void:
	if not _is_lobby_relay():
		return
	var campaign: CampaignData = SaveService.campaign
	if not multiplayer.is_server():
		campaign = SaveService.multiplayer_replica
	if campaign == null or campaign.mode != CampaignData.Mode.MULTIPLAYER:
		return
	var steam_ids: Dictionary[int, int] = {}
	for player: CampaignData.PlayerRun in campaign.players:
		steam_ids[player.seat] = player.steam_id.to_int()
	var peers: Dictionary[int, int] = {}
	for member: SteamNetwork.LobbyMember in SteamNetwork.get_members():
		peers[member.steam_id] = member.peer_id
	seat_members(steam_ids, peers)


# The wait overlay, made at the first wait; it shows itself while this relay waits.
func _show_overlay() -> void:
	if _overlay != null:
		return
	var scene: PackedScene = load(_OVERLAY_PATH) as PackedScene
	if scene == null:
		push_error("NetRelay: no wait overlay at %s" % [_OVERLAY_PATH])
		return
	_overlay = scene.instantiate() as SeatWaitOverlay
	if _overlay == null:
		push_error("NetRelay: %s isn't a SeatWaitOverlay" % [_OVERLAY_PATH])
		return
	add_child(_overlay)
	_overlay.follow(self)


# A run's end: no waits, settings or gate, and the seats seat_members() built go with it.
func _end_run() -> void:
	_waits.clear()
	_host_lost = false
	_push_pending = false
	_settings_by_seat.clear()
	_sent_settings = null
	_gate.close()
	_is_gate_loaded_told = false
	_heard_gate = ReadyGate.GateState.new()
	_progress_key = ReadyGate.NO_KEY
	_held_seq = NO_SEQ
	_loaded_key = ReadyGate.NO_KEY
	if not _players.is_empty():
		seats = null
		_players.clear()


# Host: sender's seat presses Ready or takes it back at the gate key; returns whether the gate
# took it (an unchanged press counts).
func _take_ready(sender: int, key: Vector2i, is_ready: bool) -> bool:
	var seat: int = _gate_seat(sender, key, "a Ready" if is_ready else "a Ready taken back")
	if seat == SeatDirectory.NO_SEAT:
		return false
	if _gate.set_ready(seat, is_ready):
		_after_gate_change()
	return true


# Host: as _take_ready(), sender's seat's load progress; one after its Loaded changes nothing.
func _take_progress(sender: int, key: Vector2i, fraction: float) -> bool:
	var seat: int = _gate_seat(sender, key, "a load progress")
	if seat == SeatDirectory.NO_SEAT:
		return false
	if _gate.set_progress(seat, fraction):
		_after_gate_change()
	return true


# Host: as _take_ready(), sender's seat has loaded the step.
func _take_loaded(sender: int, key: Vector2i) -> bool:
	var seat: int = _gate_seat(sender, key, "a Loaded")
	if seat == SeatDirectory.NO_SEAT:
		return false
	if _gate.set_loaded(seat):
		_after_gate_change()
	return true


# Host: the seat sender holds, when its message about what is for the open gate key and the gate
# waits for that seat; NO_SEAT otherwise, the message logged as dropped.
func _gate_seat(sender: int, key: Vector2i, what: String) -> int:
	var seat: int = _seat_of(sender)
	if seat == SeatDirectory.NO_SEAT:
		_log_dropped(sender, "%s from no seat" % [what])
		return SeatDirectory.NO_SEAT
	if not _gate.is_open() or _gate.get_key() != key:
		_log_dropped(sender, "%s for gate %s, which isn't open," % [what, _describe_gate(key)])
		return SeatDirectory.NO_SEAT
	if not _gate.has_seat(seat):
		_log_dropped(sender, "%s from seat %d, which gate %s doesn't wait for," % [
			what, seat, _describe_gate(key),
		])
		return SeatDirectory.NO_SEAT
	return seat


# Host: the gate changed. Everyone hears it; every seat loaded is told once; and every seat Ready
# and Loaded lets the team through, unless the run is paused (a dropped seat starts over anyway).
func _after_gate_change() -> void:
	_announce_gate(_gate.state())
	if not _is_gate_loaded_told and _gate.is_all_loaded():
		_is_gate_loaded_told = true
		gate_loaded.emit(_gate.get_key())
	if _gate.is_through() and not is_paused():
		var key: Vector2i = _gate.get_key()
		NetLog.info(NetLog.Category.SCENE, "NetRelay: every seat is through gate %s." % [
			_describe_gate(key),
		])
		# Closed before the signal, so a handler opening the next gate keeps it.
		_gate.close()
		gate_released.emit(key)


# Host: state to every seated client, and to this machine's listeners.
func _announce_gate(state: ReadyGate.GateState) -> void:
	_send(_seated_peers(), &"_gate_state", state.to_args())
	_emit_gate_changed(state)


func _emit_gate_changed(state: ReadyGate.GateState) -> void:
	gate_changed.emit(
			state.key, state.ready_seats, state.loaded_seats, state.progress_by_seat, state.names
	)


# Host: a seat's connection changed to state (a SeatDirectory.State). A dropped seat starts over
# at the gate, since its rejoin opens the screen again; a removed one (a removal or a forfeit)
# leaves it, which may let the team through.
func _gate_follow_seat(seat: int, state: int) -> void:
	if not _is_host() or not _gate.is_open():
		return
	match state:
		SeatDirectory.State.DROPPED:
			if _gate.reset_seat(seat):
				_announce_gate(_gate.state())
		SeatDirectory.State.REMOVED:
			if _gate.remove_seat(seat):
				NetLog.info(NetLog.Category.SCENE, "NetRelay: seat %d left gate %s." % [
					seat, _describe_gate(_gate.get_key()),
				])
				_after_gate_change()


# Host: the seats Ready at the open campaign map gate, whose route votes are locked; empty with no
# such gate.
func _locked_votes() -> PackedInt32Array:
	if not _gate.is_open() or _gate.get_key().y != SceneRouter.Screen.CAMPAIGN_MAP:
		return PackedInt32Array()
	return _gate.state().ready_seats


# Host: the name of each seat still in the run (the session's, not removed), by seat.
func _gate_names() -> Dictionary[int, String]:
	var names: Dictionary[int, String] = {}
	for seat: int in _session.seats:
		var state: int = seats.state_of(seat)
		if state == SeatDirectory.State.CONNECTED or state == SeatDirectory.State.DROPPED:
			# The name every co-op line shows ("Player 2"), so a seat reads the same everywhere;
			# CampaignLink is the one place a Steam name would come from.
			names[seat] = CampaignLink.seat_name(seat)
	return names


# The key of the gate this machine knows (the host's own, a client's heard) while it waits for
# this machine's seat to load; NO_KEY otherwise, in solo and for a machine with no seat.
func _gate_to_load() -> Vector2i:
	if not NetGate.has_session(multiplayer):
		return ReadyGate.NO_KEY
	var state: ReadyGate.GateState = _heard_gate if _is_client() else _gate.state()
	var seat: int = _seat_of(multiplayer.get_unique_id())
	if not state.is_open() or not state.names.has(seat) or state.loaded_seats.has(seat):
		return ReadyGate.NO_KEY
	return state.key


# Sends Loaded for the gate this machine knows once it shows the gate's screen and holds its seq:
# a client's is its mirror's (hold_seq()), the host's its own run's. Once a showing: a new one
# (set_shown_screen()), a closed gate, a gate that forgot it (_gate_state()) or a lost host clears
# it.
func _acknowledge() -> void:
	var key: Vector2i = _gate_to_load()
	if key == ReadyGate.NO_KEY or key == _loaded_key or key.y != _shown_screen:
		return
	var held: int = _held_seq
	if not _is_client():
		held = NO_SEQ if _session == null or _session.run == null else _last_seq()
	if held < key.x:
		return
	_loaded_key = key
	send_loaded(key)


# Host: the seq of the run's last fact, 0 before any; a mirror's run holds the same.
func _last_seq() -> int:
	var recorded: Array[CampaignFact] = _session.run.fact_log
	return 0 if recorded.is_empty() else recorded[recorded.size() - 1].seq


# A gate key as a log line names it: its screen, then its seq.
func _describe_gate(key: Vector2i) -> String:
	return "%s at #%d" % [SceneRouter.Screen.find_key(key.y), key.x]


# Follows followed's campaign batches and battles, letting go of the session followed before.
func _follow(followed: CampaignSession) -> void:
	if _session == followed:
		return
	_follow_battle(null)
	if _session != null:
		_session.campaign_batch_resolved.disconnect(_on_session_campaign_batch_resolved)
		_session.combat_encounter_opened.disconnect(_on_session_combat_encounter_opened)
		_session.combat_encounter_closed.disconnect(_on_session_combat_encounter_closed)
	_session = followed
	if _session == null:
		return
	_session.campaign_batch_resolved.connect(_on_session_campaign_batch_resolved)
	_session.combat_encounter_opened.connect(_on_session_combat_encounter_opened)
	_session.combat_encounter_closed.connect(_on_session_combat_encounter_closed)
	_follow_battle(_session.encounter)


# Follows battle's encounter batches and every map's, letting go of the battle followed before.
func _follow_battle(battle: CombatEncounter) -> void:
	if _encounter == battle:
		return
	if _encounter != null:
		_encounter.session_opened.disconnect(_on_encounter_session_opened)
		_encounter.batch_resolved.disconnect(_on_encounter_batch_resolved)
		for map: CombatSession in _encounter.get_sessions():
			if map.batch_resolved.is_connected(_on_map_batch_resolved):
				map.batch_resolved.disconnect(_on_map_batch_resolved)
	_encounter = battle
	if _encounter == null:
		return
	_encounter.session_opened.connect(_on_encounter_session_opened)
	_encounter.batch_resolved.connect(_on_encounter_batch_resolved)
	for map: CombatSession in _encounter.get_sessions():
		_on_encounter_session_opened(map)


# The run as it is now: its six sections, the events section, the open swap proposals and its
# last fact seq. Fresh sections hold nothing, so attaching them reads the session's run without
# changing it (the run sections' attach() returns ERR_DOES_NOT_EXIST then). ClientMirror reads
# every key back.
func _capture_run() -> Dictionary:
	var captured: Dictionary = {}
	if _session == null or _session.run == null:
		return captured
	var sections: RunSaveSections = RunSaveSections.new()
	var events: EventSaveSection = EventSaveSection.new()
	if sections.attach(_session) != ERR_DOES_NOT_EXIST or events.attach(_session) != OK:
		push_error("NetRelay: the run couldn't be captured.")
		return captured
	captured[sections.map.get_key()] = sections.map.capture()
	captured[sections.flow.get_key()] = sections.flow.capture()
	captured[events.get_key()] = events.capture()
	events.detach()
	# ASSUMPTION: open proposals travel in the capture, as the run does, rather than a mirror
	# rebuilding them from the swap facts, which a mirror built mid-run never heard.
	var proposals: Array = []
	for proposal: UnitSwap in _session.run.swap_proposals:
		proposals.append(proposal.capture())
	captured[_RUN_PROPOSALS_KEY] = proposals
	captured[_RUN_SEQ_KEY] = _last_seq()
	var by_seat: Dictionary = {}
	for seat: int in _session.seats:
		var parts: Dictionary = {}
		for section: RunSaveSections.SeatSection in sections.seat_sections:
			parts[section.get_key()] = section.capture(seat)
		by_seat[seat] = parts
	captured[_RUN_SEATS_KEY] = by_seat
	sections.detach()
	return captured


# The open battle's facts a client holding have missed, a catch-up batch per map that has any;
# null when only a snapshot will do: another battle or none held, a fresh one asked for, a map
# behind its last checkpoint, or a missed spawn, whose unit no catch-up carries.
func _catch_up(have: Dictionary) -> Variant:
	var held: Array = have[_HAVE_BATTLE]
	var seqs: Array = have[_HAVE_SEQS]
	var maps: Array[CombatSession] = _encounter.get_sessions()
	if (
			have[_HAVE_FRESH]
			or held != [_encounter.floor_number, _encounter.node]
			or seqs.size() != maps.size()
	):
		return null
	var wires: Array = []
	for index: int in maps.size():
		var map: CombatSession = maps[index]
		var seq: int = seqs[index]
		if seq == map.last_seq():
			continue
		if not map.can_catch_up(seq):
			return null
		var batch: CombatSession.FactBatch = CombatSession.FactBatch.new()
		batch.session_id = map.session_id
		batch.label = _CATCH_UP_LABEL
		batch.facts = map.facts_since(seq)
		for fact: CombatFact in batch.facts:
			if fact.kind == CombatFact.Kind.UNIT_SPAWNED:
				return null
		wires.append(batch.to_wire())
	return wires


func _on_campaign_service_session_started(started: CampaignSession) -> void:
	_follow(started)
	if started.mode == CampaignData.Mode.MULTIPLAYER:
		_seat_lobby()


func _on_campaign_service_session_ended(ended: CampaignSession) -> void:
	if ended == _session:
		_follow(null)
		_end_run()


# The admitted members changed: a lobby's run follows them (a drop, a rejoin, a client's own new
# peer after it reconnected).
func _on_steam_network_lobby_state_changed() -> void:
	if seats != null and not _players.is_empty():
		_seat_lobby()


# Host: a seated peer's connection is gone; its seat is kept, dropped. A let-go forfeiter that
# left before its cut needs none.
func _on_multiplayer_peer_disconnected(peer_id: int) -> void:
	_letting_go.erase(peer_id)
	if not _is_host() or seats == null:
		return
	var seat: int = seats.drop_peer(peer_id)
	if seat != SeatDirectory.NO_SEAT:
		_announce_drop(seat)


# Client: the host is gone mid-run; this machine waits for it (SteamNetwork tries to get back)
# and sends its settings again once it is, in case the host came back without them, and its
# Loaded too: the host's gate starts its seat over.
func _on_multiplayer_server_disconnected() -> void:
	if seats == null:
		return
	NetLog.warn(NetLog.Category.LOBBY, "NetRelay: lost the host; waiting to be back.")
	_host_lost = true
	_sent_settings = null
	_loaded_key = ReadyGate.NO_KEY
	_waits.clear()
	_waits[CampaignData.HOST_SEAT] = 0.0
	_show_overlay()


func _on_session_campaign_batch_resolved(batch: CampaignBatch) -> void:
	if not _is_host():
		return
	var wire: Array = batch.to_wire()
	if not batch.is_rejected():
		_send_campaign_batch(_seated_peers(), wire)
		return
	var sender: int = _peer_of(batch.seat)
	if sender != SeatDirectory.NO_PEER:
		_send_campaign_batch([sender], wire)


# Begin and a resume are still setting the battle up here; its snapshot goes out once they are done.
func _on_session_combat_encounter_opened(encounter: CombatEncounter) -> void:
	_follow_battle(encounter)
	if _is_host():
		_push_pending = true
		_mark_battle_facts()


# The battle's end has applied to the run by now (CampaignService.end_battle()), so the run goes
# out with what the end recorded; a battle dropped without applying sends the run as it stands,
# still the truth, with no facts.
func _on_session_combat_encounter_closed(encounter: CombatEncounter) -> void:
	if encounter == _encounter:
		_follow_battle(null)
	if _is_host():
		_send_campaign_batch(_seated_peers(), _battle_end_facts())


# Host: notes where the run's facts stand as a battle opens, for _battle_end_facts().
func _mark_battle_facts() -> void:
	_battle_from = 0 if _session == null or _session.run == null else _session.run.fact_log.size()


# Host: what the run recorded since the battle opened (its end's COMBAT_ENDED and LEVELED_UP
# facts, which no command's batch carries), as the wire of a batch of no seat; empty when it
# recorded nothing. A fact a batch already carried (a forfeit mid-battle) is sent again, and the
# client keeps it once, by its seq (ClientMirror).
func _battle_end_facts() -> Array:
	if _session == null or _session.run == null:
		return []
	var recorded: Array[CampaignFact] = _session.run.fact_log
	if recorded.size() <= _battle_from:
		return []
	var ended: CampaignBatch = CampaignBatch.new()
	# ASSUMPTION: the battle end's message carries its facts as a batch of no seat, which a mirror
	# keeps without announcing, rather than a new capture key or a new message.
	ended.seat = CampaignFact.NO_SEAT
	ended.label = _BATTLE_END_LABEL
	ended.facts = recorded.slice(_battle_from)
	return ended.to_wire()


func _on_encounter_session_opened(map: CombatSession) -> void:
	if not map.batch_resolved.is_connected(_on_map_batch_resolved):
		map.batch_resolved.connect(_on_map_batch_resolved)


func _on_encounter_batch_resolved(batch: CombatSession.FactBatch) -> void:
	if not _is_host():
		return
	_send(_seated_peers(), &"_encounter_batch", [batch.to_wire()])


func _on_map_batch_resolved(batch: CombatSession.FactBatch) -> void:
	if not _is_host():
		return
	var wire: Array = batch.to_wire()
	if not batch.is_rejected():
		_send(_seated_peers(), &"_combat_batch", [wire])
		return
	var sender: int = _peer_of(batch.seat)
	if sender != SeatDirectory.NO_PEER:
		_send([sender], &"_combat_batch", [wire])


# Whether have is a sync request: exactly its three keys, a battle of two whole numbers or none,
# each map's seq a whole number of at least 0, and a flag.
static func _is_have_valid(have: Dictionary) -> bool:
	var held: Variant = have.get(_HAVE_BATTLE, null)
	var seqs: Variant = have.get(_HAVE_SEQS, null)
	if (
			have.size() != 3
			or not held is Array
			or not seqs is Array
			or not have.get(_HAVE_FRESH, null) is bool
			or not ((held as Array).is_empty() or (held as Array).size() == 2)
	):
		return false
	for number: Variant in (held as Array) + (seqs as Array):
		if not number is int or (number as int) < 0:
			return false
	return true


# Whether args are _sync's: the run, the battle, the missed facts and the screen.
static func _is_sync_shape(args: Array) -> bool:
	return (
			args.size() == 4
			and args[0] is Dictionary
			and args[1] is Dictionary
			and args[2] is Array
			and args[3] is int
	)


# Whether args are _campaign_batch's: the facts and the run.
static func _is_campaign_batch_shape(args: Array) -> bool:
	return args.size() == 2 and args[0] is Array and args[1] is Dictionary


# Whether data is what a notice of kind carries.
static func _is_notice_valid(kind: int, data: Array) -> bool:
	match kind:
		NoticeKind.SELECTION:
			return (
					data.size() == _SELECTION_FIELDS
					and data[0] is int
					and (data[0] as int) >= 0
					and data[1] is String
			)
		NoticeKind.ROUTE:
			return data.is_empty()
		NoticeKind.FAST_FORWARD:
			return (
					data.size() == _FAST_FORWARD_FIELDS
					and data[0] is int
					and (data[0] as int) >= 0
					and data[1] is bool
			)
	return false


# args encoded as one Variant: at least what Godot's RPC encoding of them carries, so the measure
# the send guard and the log lines use.
static func _size_of(args: Array) -> int:
	return var_to_bytes(args).size()


# A message's kind as its log line names it: the RPC method without its underscore.
static func _kind_of(method: StringName) -> String:
	return String(method).trim_prefix("_")


# Which NetLog category a relay message's lines go under: a map's traffic Combat, the run's
# Campaign, the ready gate's Scene, the rest (settles, syncs, seats, notices) Lobby.
static func _category_of(method: StringName) -> NetLogScript.Category:
	match method:
		&"_submit_combat", &"_combat_batch", &"_encounter_batch":
			return NetLogScript.Category.COMBAT
		&"_submit_campaign", &"_campaign_batch":
			return NetLogScript.Category.CAMPAIGN
		&"_seat_ready", &"_seat_load_progress", &"_seat_loaded", &"_gate_state":
			return NetLogScript.Category.SCENE
	return NetLogScript.Category.LOBBY


# args as one packed message (see _PACK_FORMAT): the format byte, the encoded size, its MD5, then
# the encoded args compressed.
static func _pack(args: Array) -> PackedByteArray:
	var raw: PackedByteArray = var_to_bytes(args)
	var packed: PackedByteArray = PackedByteArray()
	packed.resize(_PACK_DIGEST_AT)
	packed.encode_u8(0, _PACK_FORMAT)
	packed.encode_u32(_PACK_SIZE_AT, raw.size())
	packed.append_array(_md5(raw))
	packed.append_array(raw.compress(_PACK_MODE))
	return packed


# The args _pack() packed; empty when packed is another format, says a size over _UNPACK_LIMIT,
# doesn't decompress to that size, fails its MD5 or isn't an Array. Never decodes objects.
static func _unpack(packed: PackedByteArray) -> Array:
	var refused: Array = []
	if packed.size() <= _PACK_HEADER or packed.decode_u8(0) != _PACK_FORMAT:
		return refused
	var raw_size: int = packed.decode_u32(_PACK_SIZE_AT)
	if raw_size <= 0 or raw_size > _UNPACK_LIMIT:
		return refused
	var raw: PackedByteArray = packed.slice(_PACK_HEADER).decompress(raw_size, _PACK_MODE)
	if raw.size() != raw_size or _md5(raw) != packed.slice(_PACK_DIGEST_AT, _PACK_HEADER):
		return refused
	var args: Variant = bytes_to_var(raw)
	if not args is Array:
		return refused
	return args as Array


static func _md5(bytes: PackedByteArray) -> PackedByteArray:
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_MD5)
	context.update(bytes)
	return context.finish()
