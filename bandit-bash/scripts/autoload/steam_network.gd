# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     steam_network.gd
# Author:
# Created:  October 9, 2026
# Modified: December 1, 2026
# ==============================================================================

extends Node
## Steam lobby host and join, and the bridge from a Steam lobby to Godot's MultiplayerAPI. Autoload
## [code]SteamNetwork[/code], after [code]SteamManager[/code]. [method has_active_session],
## [method is_authoritative] and [method local_peer_id] answer for solo and hosting alike
## ([NetGate]); no "am I host" flag, which could disagree with [code]is_server()[/code].[br]
## [b]Admission:[/b] the host checks a client's version, build fingerprint ([NetContract]) and
## connection's Steam id ([LobbyAdmission]); only admitted machines are members, a list it
## broadcasts with each one's Ready flag and commander pick (kit P15; [method set_commander]).
## [b]Invites[/b] wait in [member pending_invite_lobby_id] for SceneRouter.
## [b]A lost host mid-run:[/b] a client holding its replica keeps it and its screen, and rejoins
## the lobby every [constant RECONNECT_INTERVAL] s until it is gone, has another owner or refuses.
## [b]ENet dev transport[/b] (debug builds): with [code]-- --enet-host=<port>[/code] or
## [code]-- --enet-join=<address>:<port>[/code], entering the lobby hosts or joins on ENet instead;
## each peer's id stands in for its Steam id, and a lost host ends the session.
##
## @tutorial(Save system design): docs/design/save-system.md

## Steam confirmed or refused the lobby this machine asked to create.
## [param success]: false on any Steam-side failure; details are logged.
signal lobby_created(success: bool)

## Steam answered this machine's request to join someone else's lobby.
## [param success]: false if Steam refused the join; details are logged.
signal lobby_joined(success: bool)

## The Steam-side member list changed (join, leave, disconnect).
##
## Fires before the MultiplayerAPI peer is RPC-ready; use [signal peer_connected] for gameplay.
signal lobby_members_changed()

## A MultiplayerAPI peer is connected and RPC-ready. [param peer_id]: Godot peer id.
signal peer_connected(peer_id: int)

## A MultiplayerAPI peer left. [param peer_id]: Godot peer id.
signal peer_disconnected(peer_id: int)

## This machine lost its connection to the host and the session has already been torn down.
signal session_ended()

## This machine left its lobby, by choice or because the session ended. Fires once per lobby.
signal lobby_left()

## The admitted members, their Ready flags or their commander picks changed. Built on the host,
## broadcast to clients.
signal lobby_state_changed()

## The host refused this machine's join; the lobby was already left.
## [param refusal]: a [enum LobbyAdmission.Refusal] value, or an unknown int from a newer host.
signal join_refused(refusal: int)

## A Steam invite or "Join Game" was accepted for [param lobby_id], while running or at launch.
signal invite_received(lobby_id: int)

## Steam delivered lobby data (such as the game version) for [param lobby_id].
signal lobby_data_updated(lobby_id: int)

## Steam reported a persona change for [param steam_id], a member of this machine's lobby (in
## Steam's list or admitted): [method get_member_name] may read differently, so a node showing a
## seat's name redraws ([method CampaignLink.follow_names]). Names a join's first moments lacked
## arrive so. Never on the ENet dev transport, whose names are fixed.
signal member_name_changed(steam_id: int)

# What a reconnecting client does with Steam's answer to a rejoin attempt (_rejoin_verdict()).
# Never sent, so not append-only.
enum _Rejoin {
	RETRY,
	ENTER,
	END,
}

# What the debug command line asks of the ENet dev transport (_DevLink). Never sent.
enum _DevRole {
	NONE,
	HOST,
	JOIN,
}

## Steam lobby visibility. Friends-only suits "play with friends"; a public lobby plus lobby data
## and search is needed for matchmaking.
const LOBBY_TYPE: int = Steam.LOBBY_TYPE_FRIENDS_ONLY

## SteamMultiplayerPeer virtual port. Host and client must use the same value.
const VIRTUAL_PORT: int = 0

## Lobby capacity used when [method host_lobby] is given no value.
const DEFAULT_MAX_PLAYERS: int = 4

## Lobby data key holding the host's game version, readable before joining.
const LOBBY_DATA_VERSION_KEY: String = "game_version"

## Launch argument Steam passes when an invite is accepted while the game isn't running.
const LAUNCH_INVITE_ARG: String = "+connect_lobby"

## Seconds between two attempts to rejoin a lost host's lobby (the kit's retry interval), counted
## from Steam's answer to the last.
const RECONNECT_INTERVAL: float = 1.0

# How long the host waits after telling a refused client why before cutting the connection, so the
# reason arrives first. The client also leaves by itself on receiving it.
# ASSUMPTION: no basis for this value; long enough for one reliable message on a normal link.
const _REFUSAL_DISCONNECT_SECONDS: float = 1.0

# Debug builds only: user arguments (after --) putting the lobby on ENet instead of Steam, so two
# instances play on one machine (kit testing guide §6). One --name=value token each, as
# SaveService's --run-seed=; a host's port 0 takes any free port, which its log line gives.
const _ENET_HOST_ARG: String = "--enet-host="
const _ENET_JOIN_ARG: String = "--enet-join="
# The dev host listens on this machine's loopback only: the transport is for one machine.
const _ENET_BIND_ADDRESS: String = "127.0.0.1"
const _MAX_PORT: int = 65535
# The lobby id an ENet session reports, so has_active_session() holds (kit §6). No Steam lobby.
const _DEV_LOBBY_ID: int = 1

## Steam lobby id this machine is in, or 0 when not in a lobby.
##
## Identical on every member, so it also serves as the lobby code players type to join.
var current_lobby_id: int = 0

## Lobby id of an accepted invite not yet acted on, or 0. Read with [method take_pending_invite].
var pending_invite_lobby_id: int = 0

## The reason of the last refusal this machine received, or -1.
var last_join_refusal: int = -1

var _peer: MultiplayerPeer = null

# Admitted members, in admission order (the host first), as parallel arrays so the whole list goes
# out in one RPC. Built on the host; a copy on clients. A commander pick is a unit type id, empty
# for none.
var _member_peer_ids: PackedInt64Array = []
var _member_steam_ids: PackedInt64Array = []
var _member_ready: PackedByteArray = []
var _member_commanders: PackedStringArray = []

# Host only: each Steam id's last commander pick in this lobby, kept after its member leaves, so
# a member who drops and is admitted again keeps it. Forgotten on leaving the lobby. On the ENet
# dev transport a rejoin has a new peer id, so a new stand-in id, and starts with no pick.
var _picks_by_steam_id: Dictionary[int, String] = {}

# Host only: Steam ids allowed in when resuming a campaign. Empty admits anyone.
var _required_steam_ids: PackedInt64Array = []

# Client: the Steam account hosting the lobby this machine joined; 0 when none.
var _host_steam_id: int = 0

# Client reconnecting to a lost host: its lobby (0 when not reconnecting), the host's account,
# seconds since Steam answered the last attempt, and whether an attempt waits for its answer.
var _rejoin_lobby_id: int = 0
var _rejoin_host_id: int = 0
var _rejoin_clock: float = 0.0
var _is_rejoin_asked: bool = false

# What the command line asks of the ENet dev transport, and whether the session is on it now.
var _dev_link: _DevLink = null
var _is_dev_session: bool = false


func _ready() -> void:
	Steam.lobby_created.connect(_on_steam_lobby_created)
	Steam.lobby_joined.connect(_on_steam_lobby_joined)
	Steam.lobby_chat_update.connect(_on_steam_lobby_chat_update)
	Steam.join_requested.connect(_on_steam_join_requested)
	Steam.lobby_data_update.connect(_on_steam_lobby_data_update)
	Steam.persona_state_change.connect(_on_steam_persona_state_change)

	multiplayer.peer_connected.connect(_on_multiplayer_peer_connected)
	multiplayer.peer_disconnected.connect(_on_multiplayer_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_multiplayer_connected_to_server)
	multiplayer.connection_failed.connect(_on_multiplayer_connection_failed)
	multiplayer.server_disconnected.connect(_on_multiplayer_server_disconnected)

	# The fingerprint hashes every content file, so it is paid once here, not during a join.
	var contract: int = NetContract.fingerprint()
	NetLog.info(
			NetLog.Category.LOBBY,
			"Build fingerprint %d, computed in %.1f ms."
			% [contract, NetContract.build_usec() / 1000.0]
	)
	# Each part on its own, so two machines' logs show which part a mismatch is in.
	var parts: Dictionary[String, String] = NetContract.fingerprint_parts()
	NetLog.info(
			NetLog.Category.LOBBY,
			"Build fingerprint parts: version %s, format %s, content %s."
			% [parts["version"], parts["format"], parts["content"]]
	)

	_dev_link = _dev_link_of(OS.get_cmdline_user_args(), OS.is_debug_build())
	if not _dev_link.problem.is_empty():
		NetLog.warn(NetLog.Category.LOBBY, "ENet dev transport: %s." % [_dev_link.problem])
	if _dev_link.role != _DevRole.NONE:
		# SceneRouter is registered after this autoload.
		_follow_router.call_deferred()


# A reconnecting client tries the lost host's lobby again once an interval has passed since Steam
# answered the last attempt.
func _process(delta: float) -> void:
	if not is_reconnecting() or current_lobby_id != 0 or _is_rejoin_asked:
		return
	_rejoin_clock += delta
	if _rejoin_clock < RECONNECT_INTERVAL or not SteamManager.is_available:
		return
	_rejoin_clock = 0.0
	_is_rejoin_asked = true
	Steam.joinLobby(_rejoin_lobby_id)


## True only with a real lobby and an attached peer.
##
## Guard every [code].rpc()[/code] and every [code]multiplayer.multiplayer_peer[/code] touch
## behind this.
func has_active_session() -> bool:
	return current_lobby_id != 0 and NetGate.has_session(multiplayer)


## True on the host, and always true in solo play.
##
## The single gate for "may this machine decide shared state?": spawning, validation, scoring and
## round flow. [method NetGate.is_authoritative] on the scene tree's API, inside a lobby.
func is_authoritative() -> bool:
	return not has_active_session() or NetGate.is_authoritative(multiplayer)


## This machine's Godot peer id: 1 on the host and in solo play, a large random int on clients.
##
## With no peer at all ([method leave_lobby] clears it) this machine is alone, so 1, with no
## engine error: [code]get_unique_id()[/code] would raise one and return 0.
func local_peer_id() -> int:
	if multiplayer.multiplayer_peer == null:
		return MultiplayerPeer.TARGET_PEER_SERVER
	return multiplayer.get_unique_id()


## True on a client that lost its host mid-run and is trying to rejoin its lobby, until it is
## admitted again or gives up. There is no session meanwhile ([method has_active_session]).
func is_reconnecting() -> bool:
	return _rejoin_lobby_id != 0


## Creates a Steam lobby; [signal lobby_created] reports the result.
##
## Ignored with a warning when Steam is unavailable or this machine is already in a lobby.
## [param max_players]: lobby capacity, host included.
func host_lobby(max_players: int = DEFAULT_MAX_PLAYERS) -> void:
	if not SteamManager.is_available:
		NetLog.warn(NetLog.Category.LOBBY, "Cannot host, Steam is not available.")
		return
	if current_lobby_id != 0:
		NetLog.warn(
				NetLog.Category.LOBBY, "Cannot host, already in lobby %d." % [current_lobby_id]
		)
		return

	NetLog.info(NetLog.Category.LOBBY, "Creating a lobby (max %d players)..." % [max_players])
	Steam.createLobby(LOBBY_TYPE, max_players)


## Joins the lobby with Steam id [param lobby_id]; [signal lobby_joined] reports the result.
##
## Ignored with a warning when Steam is unavailable or this machine is already in a lobby.
func join_lobby(lobby_id: int) -> void:
	if not SteamManager.is_available:
		NetLog.warn(NetLog.Category.LOBBY, "Cannot join, Steam is not available.")
		return
	if current_lobby_id != 0 or is_reconnecting():
		NetLog.warn(
				NetLog.Category.LOBBY,
				"Cannot join, already in lobby %d." % [maxi(current_lobby_id, _rejoin_lobby_id)]
		)
		return

	last_join_refusal = -1
	NetLog.info(NetLog.Category.LOBBY, "Joining lobby %d..." % [lobby_id])
	Steam.joinLobby(lobby_id)


## Leaves the lobby and drops the peer, and stops a reconnect. Safe whether hosting, joined,
## reconnecting or not in a lobby.
func leave_lobby() -> void:
	var was_in_lobby: bool = current_lobby_id != 0 or is_reconnecting()
	if was_in_lobby:
		NetLog.info(
				NetLog.Category.LOBBY,
				"Leaving lobby %d." % [maxi(current_lobby_id, _rejoin_lobby_id)]
		)
	_drop_connection()
	_required_steam_ids = PackedInt64Array()
	_picks_by_steam_id.clear()
	_host_steam_id = 0
	_rejoin_lobby_id = 0
	_rejoin_host_id = 0
	_rejoin_clock = 0.0
	_is_rejoin_asked = false
	if was_in_lobby:
		lobby_left.emit()


## Steam ids of every lobby member, this machine included, in Steam's order.
##
## Empty when not in a lobby. Steam ids are not Godot peer ids. Includes machines the host hasn't
## admitted yet; use [method get_members] for the admitted list. On the ENet dev transport, with
## no Steam lobby, the admitted members' stand-in ids.
func get_lobby_members() -> Array[int]:
	var members: Array[int] = []
	if current_lobby_id == 0:
		return members
	if _is_dev_session:
		for steam_id: int in _member_steam_ids:
			members.append(steam_id)
		return members

	var count: int = Steam.getNumLobbyMembers(current_lobby_id)
	for i: int in count:
		members.append(Steam.getLobbyMemberByIndex(current_lobby_id, i))
	return members


## Steam id of the current lobby's host, or 0 when not in a lobby; on the ENet dev transport, the
## host's stand-in, its peer id.
func get_lobby_owner() -> int:
	if current_lobby_id == 0:
		return 0
	if _is_dev_session:
		return MultiplayerPeer.TARGET_PEER_SERVER
	return Steam.getLobbyOwner(current_lobby_id)


## Display name for [param steam_id]: "Player <id>" on the ENet dev transport, which has no
## Steam names. Remote names come from Steam's cache and may lag a join briefly ("" or
## "[unknown]" meanwhile); [signal member_name_changed] reports when one arrives.
func get_member_name(steam_id: int) -> String:
	if _is_dev_session:
		return "Player %d" % [steam_id]
	if steam_id == Steam.getSteamID():
		return Steam.getPersonaName()
	return Steam.getFriendPersonaName(steam_id)


## Steam id of the machine behind Godot peer [param peer_id], or 0 when unknown.
##
## Comes from the Steam connection, so a client can't fake it. This machine's own id is answered
## directly. On the ENet dev transport, with no Steam accounts, the peer id itself stands in.
func get_peer_steam_id(peer_id: int) -> int:
	if _is_dev_session:
		return peer_id
	if not SteamManager.is_available:
		return 0
	if peer_id == local_peer_id():
		return Steam.getSteamID()
	var steam_peer: SteamMultiplayerPeer = _peer as SteamMultiplayerPeer
	if steam_peer == null:
		return 0
	return steam_peer.get_steam_id_for_peer_id(peer_id)


## Admitted lobby members in admission order, the host first. Empty outside a session.
func get_members() -> Array[LobbyMember]:
	var members: Array[LobbyMember] = []
	for i: int in _member_peer_ids.size():
		var member: LobbyMember = LobbyMember.new()
		member.peer_id = _member_peer_ids[i]
		member.steam_id = _member_steam_ids[i]
		member.is_ready = _member_ready[i] == 1
		member.commander_type_id = _member_commanders[i]
		members.append(member)
	return members


## True when there is at least one admitted member and every one is Ready.
func are_all_members_ready() -> bool:
	if _member_ready.is_empty():
		return false
	return not _member_ready.has(0)


## Sets this machine's Ready flag. The host applies it directly; a client asks the host, and the
## change shows once the host broadcasts it.
func set_local_ready(is_ready: bool) -> void:
	if not has_active_session():
		return
	if multiplayer.is_server():
		_set_member_ready(local_peer_id(), is_ready)
	else:
		_request_ready.rpc_id(1, is_ready)


## Picks [param type_id] as this machine's commander for the run the lobby starts: the host
## applies it as it applies a client's request, a client asks the host, and the change shows on
## every machine once the host broadcasts it ([signal lobby_state_changed]). Locked while this
## member is Ready; taking Ready back unlocks it. Returns false when it can't be made: not an
## admitted member of a lobby, Ready, or a commander the faction doesn't list (and, on the host, a
## resume lobby); true when applied, unchanged or sent, though the host may refuse a sent pick.
func set_commander(type_id: String) -> bool:
	if not has_active_session():
		return false
	var index: int = _member_peer_ids.find(local_peer_id())
	if index == -1 or _member_ready[index] == 1:
		return false
	if not CampaignService.is_commander_listed(type_id):
		return false
	if multiplayer.is_server():
		return _set_member_commander(local_peer_id(), type_id)
	_request_commander.rpc_id(1, type_id)
	return true


## The commander the admitted member [param steam_id] picked, a unit type id; the faction's first
## when it picked none, or isn't a member.
func member_commander(steam_id: int) -> String:
	var index: int = _member_steam_ids.find(steam_id)
	if index != -1 and not _member_commanders[index].is_empty():
		return _member_commanders[index]
	return CampaignService.default_commander_type_id()


## Host only: limits admission to [param steam_ids] (resuming a campaign). Empty admits anyone.
func set_required_steam_ids(steam_ids: PackedInt64Array) -> void:
	_required_steam_ids = steam_ids.duplicate()


## Opens the Steam overlay's invite dialog for the current lobby. Needs Steam and a lobby.
func invite_friends() -> void:
	if not SteamManager.is_available or current_lobby_id == 0 or _is_dev_session:
		NetLog.warn(NetLog.Category.LOBBY, "Cannot invite, no Steam lobby.")
		return
	Steam.activateGameOverlayInviteDialog(current_lobby_id)


## Returns the pending invite's lobby id and forgets it, or 0 when there is none.
func take_pending_invite() -> int:
	var lobby_id: int = pending_invite_lobby_id
	pending_invite_lobby_id = 0
	return lobby_id


## Checks the launch arguments for an invite accepted while the game wasn't running
## ([constant LAUNCH_INVITE_ARG]) and announces it. [code]boot.gd[/code] calls this once.
func check_launch_invite() -> void:
	var args: PackedStringArray = OS.get_cmdline_args()
	var index: int = args.find(LAUNCH_INVITE_ARG)
	if index == -1 or index + 1 >= args.size():
		return
	var lobby_text: String = args[index + 1]
	if not lobby_text.is_valid_int() or lobby_text.to_int() <= 0:
		NetLog.warn(NetLog.Category.LOBBY, "Ignoring launch invite '%s'." % [lobby_text])
		return
	_receive_invite(lobby_text.to_int())


## The game version a lobby advertises, or "" when Steam hasn't delivered its data yet (see
## [method request_lobby_data]).
func get_lobby_version(lobby_id: int) -> String:
	if not SteamManager.is_available or lobby_id == 0 or _is_dev_lobby(lobby_id):
		return ""
	return Steam.getLobbyData(lobby_id, LOBBY_DATA_VERSION_KEY)


## Asks Steam for a lobby's data without joining; [signal lobby_data_updated] reports arrival.
func request_lobby_data(lobby_id: int) -> void:
	if SteamManager.is_available and lobby_id != 0 and not _is_dev_lobby(lobby_id):
		Steam.requestLobbyData(lobby_id)


## Friends currently in a Bandit Bash lobby, for the lobby screen's list. Empty without Steam.
##
## Lobbies are friends-only, which Steam's lobby search doesn't return, so this walks the friends
## list instead.
func get_friend_lobbies() -> Array[FriendLobby]:
	var lobbies: Array[FriendLobby] = []
	if not SteamManager.is_available:
		return lobbies

	var app_id: int = Steam.getAppID()
	var count: int = Steam.getFriendCount(Steam.FRIEND_FLAG_IMMEDIATE)
	for i: int in count:
		var friend_id: int = Steam.getFriendByIndex(i, Steam.FRIEND_FLAG_IMMEDIATE)
		var game: Dictionary = Steam.getFriendGamePlayed(friend_id)
		# ASSUMPTION: GodotSteam reports the app as "id" and the lobby as "lobby"; unverified live.
		var lobby_id: int = game.get("lobby", 0) as int
		if (game.get("id", 0) as int) != app_id or lobby_id == 0:
			continue
		var entry: FriendLobby = FriendLobby.new()
		entry.friend_steam_id = friend_id
		entry.friend_name = Steam.getFriendPersonaName(friend_id)
		entry.lobby_id = lobby_id
		lobbies.append(entry)
	return lobbies


func _receive_invite(lobby_id: int) -> void:
	pending_invite_lobby_id = lobby_id
	NetLog.info(NetLog.Category.LOBBY, "Invite accepted for lobby %d." % [lobby_id])
	invite_received.emit(lobby_id)


# Leaves the Steam lobby and drops the peer and the member list, announcing nothing but the list.
# An ENet dev peer is closed too, so the other end hears it at once.
func _drop_connection() -> void:
	if _is_dev_session:
		_peer.close()
	elif current_lobby_id != 0:
		Steam.leaveLobby(current_lobby_id)
	_is_dev_session = false
	current_lobby_id = 0
	_peer = null
	multiplayer.multiplayer_peer = null
	_clear_members()


# The host went away mid-run: this client keeps the replica (no lobby_left) and tries its lobby
# again from _process().
func _begin_reconnect() -> void:
	NetLog.warn(
			NetLog.Category.LOBBY,
			"Lost the host mid-run; rejoining lobby %d every %.1f s."
			% [current_lobby_id, RECONNECT_INTERVAL]
	)
	_rejoin_lobby_id = current_lobby_id
	_rejoin_host_id = _host_steam_id
	_rejoin_clock = 0.0
	_is_rejoin_asked = false
	_drop_connection()


# The host ended the wait, or can't be reached in its lobby any more: the session ends as for any
# lost host.
func _end_reconnect(why: String) -> void:
	NetLog.warn(NetLog.Category.LOBBY, "Giving up on the host: %s." % [why])
	leave_lobby()
	session_ended.emit()


# Hosts on ENet at port (0: any free one) on this machine's loopback, as host_lobby() does on
# Steam: this machine is the only member until clients are admitted.
func _start_dev_host(port: int) -> void:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	peer.set_bind_ip(_ENET_BIND_ADDRESS)
	var err: Error = peer.create_server(port, DEFAULT_MAX_PLAYERS - 1)
	if err != OK:
		NetLog.error(
				NetLog.Category.LOBBY,
				"Cannot host on ENet port %d - %s" % [port, error_string(err)]
		)
		lobby_created.emit(false)
		return
	_is_dev_session = true
	current_lobby_id = _DEV_LOBBY_ID
	_peer = peer
	multiplayer.multiplayer_peer = _peer
	_seat_host_member(get_peer_steam_id(local_peer_id()))
	NetLog.info(
			NetLog.Category.LOBBY,
			"Hosting on ENet %s:%d (dev transport), unique_id=%d is_server=%s"
			% [
				_ENET_BIND_ADDRESS, peer.host.get_local_port(), multiplayer.get_unique_id(),
				multiplayer.is_server(),
			]
	)
	lobby_created.emit(true)
	lobby_members_changed.emit()
	lobby_state_changed.emit()


# Joins an ENet host at address:port, as join_lobby() does on Steam; admission follows once the
# connection is up.
func _start_dev_join(address: String, port: int) -> void:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(address, port)
	if err != OK:
		NetLog.error(
				NetLog.Category.LOBBY,
				"Cannot join ENet %s:%d - %s" % [address, port, error_string(err)]
		)
		lobby_joined.emit(false)
		return
	_is_dev_session = true
	current_lobby_id = _DEV_LOBBY_ID
	_host_steam_id = MultiplayerPeer.TARGET_PEER_SERVER
	_peer = peer
	multiplayer.multiplayer_peer = _peer
	NetLog.info(
			NetLog.Category.LOBBY, "Joining ENet %s:%d (dev transport)..." % [address, port]
	)
	lobby_joined.emit(true)
	lobby_members_changed.emit()


func _follow_router() -> void:
	SceneRouter.screen_changed.connect(_on_scene_router_screen_changed)


func _is_dev_lobby(lobby_id: int) -> bool:
	return _is_dev_session and lobby_id == _DEV_LOBBY_ID


func _clear_members() -> void:
	_member_peer_ids = PackedInt64Array()
	_member_steam_ids = PackedInt64Array()
	_member_ready = PackedByteArray()
	_member_commanders = PackedStringArray()
	lobby_state_changed.emit()


# Host only: the member list as it starts, this machine its only member, Ready unset and its
# commander as it last picked in this lobby.
func _seat_host_member(steam_id: int) -> void:
	_member_peer_ids = PackedInt64Array([local_peer_id()])
	_member_steam_ids = PackedInt64Array([steam_id])
	_member_ready = PackedByteArray([0])
	var pick: String = _picks_by_steam_id.get(steam_id, "")
	_member_commanders = PackedStringArray([pick])


func _set_member_ready(peer_id: int, is_ready: bool) -> void:
	var index: int = _member_peer_ids.find(peer_id)
	if index == -1:
		return
	_member_ready[index] = 1 if is_ready else 0
	_broadcast_members()


# Host only: the member peer_id picks type_id, for itself or from its request, and the list goes
# out when that changed it. False, logged, when refused: not a member, Ready (a Ready seat's pick
# is locked), a commander the faction doesn't list, or a resume lobby.
func _set_member_commander(peer_id: int, type_id: String) -> bool:
	var index: int = _member_peer_ids.find(peer_id)
	var refusal: String = ""
	if index == -1:
		refusal = "not a member"
	elif _member_ready[index] == 1:
		refusal = "Ready"
	elif not CampaignService.is_commander_listed(type_id):
		refusal = "not a listed commander"
	elif not _required_steam_ids.is_empty():
		# A resume lobby, or a run under way, takes no picks: the run already has its
		# commanders, and only a new lobby's Start reads the picks.
		refusal = "the run already has its commanders"
	if not refusal.is_empty():
		# The pick isn't echoed: it is untrusted and may be of any length.
		NetLog.warn(
				NetLog.Category.LOBBY, "Refusing peer %d's commander pick: %s." % [peer_id, refusal]
		)
		return false
	_picks_by_steam_id[_member_steam_ids[index]] = type_id
	if _member_commanders[index] != type_id:
		_member_commanders[index] = type_id
		_broadcast_members()
	return true


# Host only. Sends the whole admitted list; clients replace theirs (kit P15).
func _broadcast_members() -> void:
	if has_active_session():
		_sync_members.rpc(_member_peer_ids, _member_steam_ids, _member_ready, _member_commanders)
	else:
		lobby_state_changed.emit()


func _refuse(peer_id: int, refusal: int) -> void:
	NetLog.info(
			NetLog.Category.LOBBY,
			"Refusing peer %d: %s" % [peer_id, LobbyAdmission.Refusal.find_key(refusal)]
	)
	_join_refused.rpc_id(peer_id, refusal)
	get_tree().create_timer(_REFUSAL_DISCONNECT_SECONDS).timeout.connect(
			_disconnect_refused_peer.bind(peer_id)
	)


func _disconnect_refused_peer(peer_id: int) -> void:
	if not has_active_session() or not multiplayer.get_peers().has(peer_id):
		return
	multiplayer.multiplayer_peer.disconnect_peer(peer_id)


# A client asks to be admitted with its game version and NetContract fingerprint. Every argument
# is untrusted; any int is a valid fingerprint to compare.
@rpc("any_peer", "reliable", "call_remote")
func _request_admission(game_version: String, contract: int) -> void:
	if not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if _member_peer_ids.has(sender):
		return

	var steam_id: int = get_peer_steam_id(sender)
	var decision: int = LobbyAdmission.decide(
			SaveFile.get_running_version(),
			game_version,
			NetContract.fingerprint(),
			contract,
			steam_id,
			_required_steam_ids,
			_member_steam_ids
	)
	if decision != LobbyAdmission.ADMIT:
		_refuse(sender, decision)
		return

	_member_peer_ids.append(sender)
	_member_steam_ids.append(steam_id)
	_member_ready.append(0)
	var pick: String = _picks_by_steam_id.get(steam_id, "")
	_member_commanders.append(pick)
	NetLog.info(NetLog.Category.LOBBY, "Admitted peer %d (Steam %d)." % [sender, steam_id])
	_broadcast_members()


@rpc("any_peer", "reliable", "call_remote")
func _request_ready(is_ready: bool) -> void:
	if not multiplayer.is_server():
		return
	_set_member_ready(multiplayer.get_remote_sender_id(), is_ready)


# A client asks to pick type_id as its commander. Untrusted: the host checks the sender and the
# pick as it checks its own (_set_member_commander()).
@rpc("any_peer", "reliable", "call_remote")
func _request_commander(type_id: String) -> void:
	if not multiplayer.is_server():
		return
	_set_member_commander(multiplayer.get_remote_sender_id(), type_id)


# Every member with its Ready flag and commander pick (empty for none), in one message so the list
# is never half updated.
@rpc("authority", "reliable", "call_local")
func _sync_members(
		peer_ids: PackedInt64Array,
		steam_ids: PackedInt64Array,
		ready_flags: PackedByteArray,
		commanders: PackedStringArray
) -> void:
	var count: int = peer_ids.size()
	if steam_ids.size() != count or ready_flags.size() != count or commanders.size() != count:
		NetLog.warn(NetLog.Category.LOBBY, "Ignoring a malformed member list.")
		return
	_member_peer_ids = peer_ids
	_member_steam_ids = steam_ids
	_member_ready = ready_flags
	_member_commanders = commanders
	if is_reconnecting() and peer_ids.has(multiplayer.get_unique_id()):
		NetLog.info(NetLog.Category.LOBBY, "Back in lobby %d." % [current_lobby_id])
		_rejoin_lobby_id = 0
		_rejoin_host_id = 0
	lobby_state_changed.emit()


@rpc("authority", "reliable", "call_remote")
func _join_refused(refusal: int) -> void:
	last_join_refusal = refusal
	NetLog.warn(NetLog.Category.LOBBY, "The host refused the join (%d)." % [refusal])
	var was_reconnecting: bool = is_reconnecting()
	leave_lobby()
	join_refused.emit(refusal)
	if was_reconnecting:
		session_ended.emit()


func _on_steam_lobby_created(connect_result: int, lobby_id: int) -> void:
	if connect_result != Steam.RESULT_OK:
		NetLog.warn(
				NetLog.Category.LOBBY, "Lobby creation failed (result %d)." % [connect_result]
		)
		lobby_created.emit(false)
		return

	current_lobby_id = lobby_id
	var peer: SteamMultiplayerPeer = SteamMultiplayerPeer.new()
	peer.create_host(VIRTUAL_PORT)
	_peer = peer
	multiplayer.multiplayer_peer = _peer
	Steam.setLobbyData(lobby_id, LOBBY_DATA_VERSION_KEY, SaveFile.get_running_version())
	_seat_host_member(Steam.getSteamID())

	NetLog.info(
			NetLog.Category.LOBBY,
			"Hosting lobby %d, unique_id=%d is_server=%s"
			% [lobby_id, multiplayer.get_unique_id(), multiplayer.is_server()]
	)
	lobby_created.emit(true)
	lobby_members_changed.emit()
	lobby_state_changed.emit()


# Steam fires this for every lobby entry, including the creator's own automatic entry right after
# lobby_created. The owner check is load-bearing: without it the host replaces its own server peer
# with a client peer pointed at itself and loses authority.
func _on_steam_lobby_joined(
		lobby_id: int, _permissions: int, _locked: bool, response: int
) -> void:
	if is_reconnecting():
		_is_rejoin_asked = false
		var owner_id: int = 0
		if response == Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
			owner_id = Steam.getLobbyOwner(lobby_id)
		match _rejoin_verdict(response, owner_id, _rejoin_host_id, Steam.getSteamID()):
			_Rejoin.RETRY:
				NetLog.info(
						NetLog.Category.LOBBY,
						"Rejoining lobby %d failed (response %d); trying again."
						% [lobby_id, response]
				)
				return
			_Rejoin.END:
				if response == Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
					Steam.leaveLobby(lobby_id)
				_end_reconnect("lobby %d is gone or has another host" % [lobby_id])
				return
	if response != Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
		NetLog.warn(
				NetLog.Category.LOBBY,
				"Joining lobby %d failed (response %d)." % [lobby_id, response]
		)
		lobby_joined.emit(false)
		return

	var host_steam_id: int = Steam.getLobbyOwner(lobby_id)
	if host_steam_id == Steam.getSteamID():
		return

	current_lobby_id = lobby_id
	_host_steam_id = host_steam_id
	var peer: SteamMultiplayerPeer = SteamMultiplayerPeer.new()
	peer.create_client(host_steam_id, VIRTUAL_PORT)
	_peer = peer
	multiplayer.multiplayer_peer = _peer

	NetLog.info(
			NetLog.Category.LOBBY,
			"Joined lobby %d (host %d), unique_id=%d is_server=%s"
			% [lobby_id, host_steam_id, multiplayer.get_unique_id(), multiplayer.is_server()]
	)
	lobby_joined.emit(true)
	lobby_members_changed.emit()


func _on_steam_lobby_chat_update(
		_lobby_id: int, _changed_id: int, _making_change_id: int, _chat_state: int
) -> void:
	lobby_members_changed.emit()


func _on_steam_join_requested(lobby_id: int, _friend_steam_id: int) -> void:
	_receive_invite(lobby_id)


func _on_steam_lobby_data_update(_success: int, lobby_id: int, _member_id: int) -> void:
	lobby_data_updated.emit(lobby_id)


# Steam fires this for every friend and lobby member it learns anything of (on startup, for every
# friend). Only a member's matters. Its flags don't decide, as Valve doesn't say which a name
# learned for the first time carries and a redraw is a few labels; the log keeps them.
func _on_steam_persona_state_change(steam_id: int, flags: int) -> void:
	# ASSUMPTION: any persona change of a lobby or admitted member redraws (P11 question 210).
	if _is_dev_session or current_lobby_id == 0:
		return
	if not _member_steam_ids.has(steam_id) and not get_lobby_members().has(steam_id):
		return
	NetLog.info(
			NetLog.Category.LOBBY,
			"Steam persona change for member %d (flags %d); seat names redraw." % [steam_id, flags]
	)
	member_name_changed.emit(steam_id)


# The command line's ENet dev transport opens with the lobby, where a player hosts or joins, since
# the menus before it leave any session (SceneRouter.goto_screen()).
func _on_scene_router_screen_changed(screen: SceneRouter.Screen) -> void:
	if screen != SceneRouter.Screen.LOBBY or current_lobby_id != 0 or is_reconnecting():
		return
	match _dev_link.role:
		_DevRole.HOST:
			_start_dev_host(_dev_link.port)
		_DevRole.JOIN:
			_start_dev_join(_dev_link.address, _dev_link.port)


func _on_multiplayer_peer_connected(peer_id: int) -> void:
	NetLog.info(
			NetLog.Category.LOBBY,
			"Peer %d connected (my unique_id=%d, is_server=%s)"
			% [peer_id, multiplayer.get_unique_id(), multiplayer.is_server()]
	)
	peer_connected.emit(peer_id)


func _on_multiplayer_peer_disconnected(peer_id: int) -> void:
	NetLog.info(NetLog.Category.LOBBY, "Peer %d disconnected." % [peer_id])
	if multiplayer.is_server():
		var index: int = _member_peer_ids.find(peer_id)
		if index != -1:
			_member_peer_ids.remove_at(index)
			_member_steam_ids.remove_at(index)
			_member_ready.remove_at(index)
			_member_commanders.remove_at(index)
			_broadcast_members()
	peer_disconnected.emit(peer_id)


# The connection is up but this machine isn't a member until the host admits it. Autoloads exist
# at the same path on every peer from boot, so this can't race a scene load (no retry needed).
func _on_multiplayer_connected_to_server() -> void:
	NetLog.info(
			NetLog.Category.LOBBY,
			"Connected to host (my unique_id=%d)." % [multiplayer.get_unique_id()]
	)
	_request_admission.rpc_id(1, SaveFile.get_running_version(), NetContract.fingerprint())


# A reconnecting client's failed connection is one more failed attempt: it tries again. An ENet
# dev join that can't reach its host leaves, so the lobby screen offers its buttons again.
func _on_multiplayer_connection_failed() -> void:
	NetLog.error(NetLog.Category.LOBBY, "Connection to host failed.")
	if is_reconnecting():
		_drop_connection()
	elif _is_dev_session:
		leave_lobby()


# A client in a run (it holds the host's replica) tries to get back; any other ends the session,
# as does any on the ENet dev transport, which has no lobby to rejoin.
func _on_multiplayer_server_disconnected() -> void:
	NetLog.warn(NetLog.Category.LOBBY, "Disconnected from host.")
	var is_in_run: bool = (
			SaveService.multiplayer_replica != null
			and current_lobby_id != 0
			and _host_steam_id != 0
	)
	if is_in_run and not _is_dev_session:
		_begin_reconnect()
		return
	leave_lobby()
	session_ended.emit()


# What a reconnecting client does with Steam's answer to joining the lost host's lobby: enter when
# it holds the same host; end when the lobby no longer exists, or its owner is another account
# (the host left and Steam handed the lobby on) or this one; else try again.
static func _rejoin_verdict(response: int, owner_id: int, host_id: int, own_id: int) -> _Rejoin:
	if response != Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
		if response == Steam.CHAT_ROOM_ENTER_RESPONSE_DOESNT_EXIST:
			return _Rejoin.END
		return _Rejoin.RETRY
	if owner_id == own_id or owner_id != host_id:
		return _Rejoin.END
	return _Rejoin.ENTER


# What the user arguments args ask of the ENet dev transport: one host or one join, else nothing,
# with why in its problem when they asked for something it won't do (any of it outside a debug
# build, both or a repeat, a port outside 0-65535 for a host or 1-65535 for a join, no address).
static func _dev_link_of(args: PackedStringArray, is_debug: bool) -> _DevLink:
	var link: _DevLink = _DevLink.new()
	var asked: PackedStringArray = []
	for arg: String in args:
		if arg.begins_with(_ENET_HOST_ARG) or arg.begins_with(_ENET_JOIN_ARG):
			asked.append(arg)
	if asked.is_empty():
		return link
	if not is_debug:
		link.problem = "%s ignored outside a debug build" % [" ".join(asked)]
		return link
	if asked.size() > 1:
		link.problem = "give one of %s and %s, once" % [_ENET_HOST_ARG, _ENET_JOIN_ARG]
		return link
	var is_host: bool = asked[0].begins_with(_ENET_HOST_ARG)
	var value: String = asked[0].trim_prefix(_ENET_HOST_ARG if is_host else _ENET_JOIN_ARG)
	var address: String = ""
	var port_text: String = value
	if not is_host:
		var colon: int = value.rfind(":")
		address = value.left(maxi(colon, 0))
		port_text = value.substr(colon + 1) if colon >= 0 else ""
	var lowest_port: int = 0 if is_host else 1
	if (
			not port_text.is_valid_int()
			or port_text.to_int() < lowest_port
			or port_text.to_int() > _MAX_PORT
			or (not is_host and address.is_empty())
	):
		link.problem = "%s isn't a %s" % [
			asked[0], "port" if is_host else "<address>:<port>",
		]
		return link
	link.role = _DevRole.HOST if is_host else _DevRole.JOIN
	link.address = address
	link.port = port_text.to_int()
	return link


## One admitted lobby member.
class LobbyMember:
	extends RefCounted

	## Godot peer id; 1 is the host.
	var peer_id: int = 0
	## Steam id, from the host's view of the connection.
	var steam_id: int = 0
	## The member pressed Ready.
	var is_ready: bool = false
	## The commander the member picked, a unit type id. [b]Empty:[/b] none, so the faction's first
	## ([method SteamNetwork.member_commander] answers with it).
	var commander_type_id: String = ""


## A friend currently in a Bandit Bash lobby.
class FriendLobby:
	extends RefCounted

	## The friend's Steam id.
	var friend_steam_id: int = 0
	## The friend's display name.
	var friend_name: String = ""
	## The lobby to join.
	var lobby_id: int = 0


# The ENet dev transport the debug command line asks for (_dev_link_of()).
class _DevLink:
	extends RefCounted

	var role: _DevRole = _DevRole.NONE
	var address: String = ""
	var port: int = 0
	# Why the arguments asked for something the transport won't do; empty when they didn't.
	var problem: String = ""
