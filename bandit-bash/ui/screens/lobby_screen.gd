# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     lobby_screen.gd
# Author:
# Created:  October 9, 2026
# Modified: December 2, 2026
# ==============================================================================

extends Control
## Steam lobby screen: host, join, Ready, invite, and start or resume a multiplayer campaign.
##
## [b]Modes:[/b] when the Main Menu loaded the save file's multiplayer campaign
## ([code]SaveService.campaign[/code]) this is a [i]resume[/i] lobby: only that campaign's players
## are admitted, missing ones are listed, and the host's Resume needs every one present and Ready.
## Otherwise it is a [i]new[/i] lobby: anyone may join, and Start locks the admitted members in as
## the campaign's players.[br]
## [b]Joining:[/b] by lobby code, from the friends' games list, or from an accepted invite waiting
## in [code]SteamNetwork.pending_invite_lobby_id[/code]. A lobby advertising another game version
## is left at once; the host's admission check is the real gate, and its refusal reason is shown.
## [br]
## [b]Visibility:[/b] [method _refresh] derives every widget's state from live session state, so
## the screen cannot drift into a half-updated combination. Without Steam the screen stays usable:
## the buttons are disabled and the status says why. Focus starts on the first enabled main
## action (Start, Host, Ready, Join), else Back or Leave, and returns there when a refresh hides
## or disables the focused control.[br]
## [b]Commanders:[/b] each member's row shows its pick ([LobbyCommanderChip]); the own row's
## Commander button opens the [CommanderPicker] over the screen, whose pick goes to
## [code]SteamNetwork.set_commander()[/code], and the chip changes when the host's broadcast
## comes back. The button is locked while Ready and in a resume lobby, with the reason beside it.

# ============================================================
# INPUT MAP SETUP (built-in ui_* actions; read through the GUI, not here):
#   "ui_up" / "ui_down"    -> arrows; d-pad, left stick   (move along the column)
#   "ui_left" / "ui_right" -> arrows; d-pad, left stick   (move along a row: code and Copy, the
#                             join field and Join, a friend's Join)
#   "ui_accept"            -> Enter, Space; pad A [Cross] (press the focused button; in the join
#                             field, Enter submits the code)
#   "ui_cancel"            -> Esc; pad B [Circle], Menu [Options] (Back's shortcut, to the Main
#                             Menu; inert in a lobby, where Back is hidden: Leave Lobby leaves)
#   Mouse: clicks on the buttons and fields.
# While the commander picker is open its carousel keeps focus and reads the keys (see
# CommanderCarousel's block): previous / next by ui_left / ui_right, carousel_prev /
# carousel_next and target_prev / target_next; ui_accept chooses; ui_cancel closes it.
# Hint contexts: MENU; COMMANDER while the picker is open.
# ============================================================

const _FRIEND_ROW_SCENE: PackedScene = preload("res://ui/screens/friend_lobby_row.tscn")
const _CHIP_SCENE: PackedScene = preload("res://ui/screens/lobby_commander_chip.tscn")

# The hint contexts: the lobby's, and the commander picker's while it is open.
const _MENU_HINTS: StringName = &"MENU"
const _COMMANDER_HINTS: StringName = &"COMMANDER"

# Why the own Commander button is locked: Ready locks a pick, and a resume lobby takes none.
const _READY_LOCK_TEXT: String = "Take back Ready to change your commander"
const _RESUME_LOCK_TEXT: String = "This run already has its commanders"
# The status when this machine's own pick couldn't be sent.
const _PICK_FAILED_TEXT: String = "Couldn't change your commander."

# The ENet dev transport's status line (debug builds only). The host's address is the loopback
# SteamNetwork binds its dev host to, which its ENet peer doesn't report: keep the two in step.
const _DEV_TRANSPORT_PREFIX: String = "ENet dev transport: "
const _DEV_HOST_ADDRESS: String = "127.0.0.1"
# Ends the line while a dev client still connects, when it stands alone as a pending request does.
const _DEV_JOINING_SUFFIX: String = "..."

# Text for a request that is in flight, or "" when idle. Non-empty disables Host and Join.
var _pending_text: String = ""
# Why the last request failed, or "" when there is nothing to report. Cleared on the next request.
var _error_text: String = ""
# This machine's chip in the member list; null when it isn't listed.
var _own_chip: LobbyCommanderChip = null

@onready var _title_label: Label = %Title
@onready var _status_label: Label = %Status
@onready var _version_label: Label = %VersionLabel
@onready var _code_row: HBoxContainer = %CodeRow
@onready var _code_field: LineEdit = %CodeField
@onready var _copy_button: Button = %CopyButton
@onready var _host_button: Button = %HostButton
@onready var _join_row: HBoxContainer = %JoinRow
@onready var _join_input: LineEdit = %JoinInput
@onready var _join_button: Button = %JoinButton
@onready var _friends_row: HBoxContainer = %FriendsRow
@onready var _refresh_friends_button: Button = %RefreshFriendsButton
@onready var _friends_list: VBoxContainer = %FriendsList
@onready var _members_list: VBoxContainer = %MembersList
@onready var _ready_toggle: CheckButton = %ReadyToggle
@onready var _invite_button: Button = %InviteButton
@onready var _start_button: Button = %StartButton
@onready var _leave_button: Button = %LeaveButton
@onready var _back_button: Button = %BackButton
@onready var _commander_overlay: Control = %CommanderOverlay
@onready var _commander_picker: CommanderPicker = %CommanderPicker
@onready var _screen_hints: ScreenHints = %ScreenHints


# Follows late Steam names while in the tree, not from _ready: a screen out of the tree shows
# nothing to redraw, and one put back follows again.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	_commander_picker.confirmed.connect(_on_commander_picker_confirmed)
	_commander_picker.back_requested.connect(_close_commander_picker)
	_host_button.pressed.connect(_on_host_button_pressed)
	_join_button.pressed.connect(_on_join_button_pressed)
	_join_input.text_submitted.connect(_on_join_input_text_submitted)
	_copy_button.pressed.connect(_on_copy_button_pressed)
	_refresh_friends_button.pressed.connect(_rebuild_friends_list)
	_ready_toggle.toggled.connect(_on_ready_toggle_toggled)
	_invite_button.pressed.connect(_on_invite_button_pressed)
	_start_button.pressed.connect(_on_start_button_pressed)
	_leave_button.pressed.connect(_on_leave_button_pressed)

	SteamNetwork.lobby_created.connect(_on_steam_network_lobby_created)
	SteamNetwork.lobby_joined.connect(_on_steam_network_lobby_joined)
	SteamNetwork.lobby_members_changed.connect(_refresh)
	SteamNetwork.lobby_state_changed.connect(_refresh)
	SteamNetwork.session_ended.connect(_on_steam_network_session_ended)
	SteamNetwork.join_refused.connect(_on_steam_network_join_refused)
	SteamNetwork.lobby_data_updated.connect(_on_steam_network_lobby_data_updated)

	_version_label.text = "Game version %s" % [SaveFile.get_running_version()]
	_rebuild_friends_list()
	_refresh()

	var invited_lobby: int = SteamNetwork.take_pending_invite()
	if invited_lobby != 0:
		_join(invited_lobby)


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


## The control a pad lands on first: the first shown and enabled of the main actions, else Back
## or Leave; null when none is.
func get_default_focus() -> Control:
	var candidates: Array[Control] = [
		_start_button, _host_button, _ready_toggle, _join_button, _back_button, _leave_button,
	]
	for candidate: Control in candidates:
		if not candidate.is_visible_in_tree():
			continue
		var button: BaseButton = candidate as BaseButton
		if button != null and button.disabled:
			continue
		return candidate
	return null


func _is_resume_mode() -> bool:
	var campaign: CampaignData = SaveService.campaign
	return campaign != null and campaign.mode == CampaignData.Mode.MULTIPLAYER


# Why this machine can't host right now, or "" when it can.
func _get_host_blocker() -> String:
	if _is_resume_mode():
		var host_id: int = SaveService.campaign.get_host_steam_id()
		# ASSUMPTION: only the Steam account that hosted the campaign may resume it.
		if SteamManager.is_available and Steam.getSteamID() != host_id:
			return "This campaign was hosted from another Steam account."
		return ""
	if SaveService.has_multiplayer_campaign():
		return "This save file already hosts a campaign. Resume or abandon it from the Main Menu."
	return ""


func _join(lobby_id: int) -> void:
	_error_text = ""
	_pending_text = "Joining lobby..."
	SteamNetwork.join_lobby(lobby_id)
	_refresh()


func _on_host_button_pressed() -> void:
	_error_text = ""
	_pending_text = "Creating lobby..."
	var max_players: int = SteamNetwork.DEFAULT_MAX_PLAYERS
	if _is_resume_mode():
		max_players = SaveService.campaign.players.size()
	SteamNetwork.host_lobby(max_players)
	_refresh()


func _on_join_button_pressed() -> void:
	# Enter in the join field reaches this too, so honor the button's disabled state.
	if _join_button.disabled:
		return

	var code: String = _join_input.text.strip_edges()
	if not code.is_valid_int() or code.to_int() <= 0:
		_error_text = "Enter a valid lobby code first."
		_refresh()
		return
	_join(code.to_int())


func _on_join_input_text_submitted(_text: String) -> void:
	_on_join_button_pressed()


func _on_copy_button_pressed() -> void:
	DisplayServer.clipboard_set(_code_field.text)


func _on_ready_toggle_toggled(is_ready: bool) -> void:
	SteamNetwork.set_local_ready(is_ready)


func _on_invite_button_pressed() -> void:
	SteamNetwork.invite_friends()


func _on_start_button_pressed() -> void:
	var err: Error = OK
	if _is_resume_mode():
		err = SaveService.resume_multiplayer_run()
	else:
		var steam_ids: PackedInt64Array = []
		var commanders: PackedStringArray = []
		for member: SteamNetwork.LobbyMember in SteamNetwork.get_members():
			steam_ids.append(member.steam_id)
			commanders.append(SteamNetwork.member_commander(member.steam_id))
		err = SaveService.start_new_multiplayer_run(steam_ids, commanders)
	if err != OK:
		_error_text = "Couldn't start the campaign (%s)." % [error_string(err)]
		_refresh()
		return
	# The loading screen's gate opens first, so every machine's load reports to it.
	RunScreen.open_arrival(SceneRouter.Screen.LOADING)
	SceneRouter.goto_screen_for_everyone(SceneRouter.Screen.LOADING)


func _on_leave_button_pressed() -> void:
	SteamNetwork.leave_lobby()
	_refresh()


# Opens the commander picker over the screen on this machine's pick; it keeps focus while open.
func _open_commander_picker() -> void:
	if not _get_commander_lock_text().is_empty() or _own_chip == null:
		return
	_commander_picker.show_model(
			CommanderSelectModel.build(CampaignService.DEFAULT_FACTION_ID),
			_own_chip.get_type_id()
	)
	_commander_overlay.visible = true
	_screen_hints.context = _COMMANDER_HINTS
	_commander_picker.focus_carousel()


# Closes the picker; focus returns to the own Commander button, else the screen's default.
func _close_commander_picker() -> void:
	_commander_overlay.visible = false
	_screen_hints.context = _MENU_HINTS
	if _can_focus_own_pick():
		_own_chip.get_pick_button().grab_focus()
	else:
		_keep_focus.call_deferred()


# Sends the pick; true means applied or sent, and the chip changes on the host's broadcast.
func _on_commander_picker_confirmed(type_id: String) -> void:
	var is_sent: bool = SteamNetwork.set_commander(type_id)
	_error_text = "" if is_sent else _PICK_FAILED_TEXT
	_close_commander_picker()
	_refresh()


# Why this machine's pick can't change now, or "" when it can: a resume lobby's run already has
# its commanders, and a Ready member's pick is locked until Ready is taken back.
func _get_commander_lock_text() -> String:
	if _is_resume_mode():
		return _RESUME_LOCK_TEXT
	if _is_local_member_ready():
		return _READY_LOCK_TEXT
	return ""


# The commander steam_id's row shows: in a resume lobby the campaign's own, as its run was built
# with it, since that lobby takes no picks; otherwise the lobby's pick.
func _get_member_commander(steam_id: int) -> String:
	if _is_resume_mode():
		# A resume lobby's chips show each player's saved commander, not the
		# lobby's default pick.
		for player: CampaignData.PlayerRun in SaveService.campaign.players:
			if player.steam_id == str(steam_id) and not player.commander_type_id.is_empty():
				return player.commander_type_id
		return CampaignService.default_commander_type_id()
	return SteamNetwork.member_commander(steam_id)


func _on_steam_network_lobby_created(success: bool) -> void:
	_pending_text = ""
	if not success:
		_error_text = "Could not create the lobby. See the log for details."
	elif _is_resume_mode():
		SteamNetwork.set_required_steam_ids(SaveService.campaign.get_required_steam_ids())
	_refresh()


func _on_steam_network_lobby_joined(success: bool) -> void:
	_pending_text = ""
	if not success:
		_error_text = "Could not join that lobby. Check the code and try again."
		_refresh()
		return

	# A friendly early check; the host's admission check is the one that counts.
	var lobby_version: String = SteamNetwork.get_lobby_version(SteamNetwork.current_lobby_id)
	if not lobby_version.is_empty() and lobby_version != SaveFile.get_running_version():
		SteamNetwork.leave_lobby()
		_error_text = (
				"That lobby runs game version %s; you have %s."
				% [lobby_version, SaveFile.get_running_version()]
		)
	_refresh()


func _on_steam_network_session_ended() -> void:
	_error_text = "The host closed the lobby."
	_refresh()


func _on_steam_network_join_refused(refusal: int) -> void:
	_pending_text = ""
	_error_text = LobbyAdmission.describe(refusal)
	_refresh()


func _on_steam_network_lobby_data_updated(_lobby_id: int) -> void:
	if SteamNetwork.current_lobby_id == 0:
		_rebuild_friends_list()


# Steam reported a member's name late: the title and rows again, as any lobby change redraws them.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if is_node_ready():
		_refresh()


func _refresh() -> void:
	var in_lobby: bool = SteamNetwork.current_lobby_id != 0
	var is_host: bool = in_lobby and SteamNetwork.is_authoritative()
	var can_request: bool = SteamManager.is_available and _pending_text.is_empty()
	var host_blocker: String = _get_host_blocker()

	_host_button.visible = not in_lobby
	_host_button.disabled = not can_request or not host_blocker.is_empty()
	_host_button.text = "Host Resume Lobby" if _is_resume_mode() else "Host Lobby"
	_join_row.visible = not in_lobby and not _is_resume_mode()
	_join_button.disabled = not can_request
	_friends_row.visible = not in_lobby and not _is_resume_mode() and SteamManager.is_available
	_friends_list.visible = _friends_row.visible
	_code_row.visible = in_lobby
	_ready_toggle.visible = in_lobby
	_ready_toggle.set_pressed_no_signal(_is_local_member_ready())
	_invite_button.visible = is_host
	_start_button.visible = is_host
	_start_button.text = "Resume Campaign" if _is_resume_mode() else "Start Campaign"
	_start_button.disabled = not _can_start()
	_leave_button.visible = in_lobby
	_back_button.visible = not in_lobby

	_status_label.text = _get_status_text(in_lobby, is_host, host_blocker)

	if in_lobby:
		var owner_name: String = _member_name(
				SteamNetwork.get_lobby_owner(), CampaignData.HOST_SEAT
		)
		_title_label.text = "%s's Lobby" % [owner_name]
		_code_field.text = str(SteamNetwork.current_lobby_id)
	else:
		_title_label.text = "Resume Campaign" if _is_resume_mode() else "Lobby"
		_code_field.text = ""

	_rebuild_member_list()
	if _commander_overlay.visible and not _get_commander_lock_text().is_empty():
		_close_commander_picker()
	_keep_focus.call_deferred()


# Moves focus to the default when nothing usable has it: on opening, and after a refresh hid or
# disabled the focused control.
func _keep_focus() -> void:
	if not is_inside_tree():
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var focused_button: BaseButton = focused as BaseButton
	var is_usable: bool = (
			focused != null
			and focused.is_visible_in_tree()
			and (focused_button == null or not focused_button.disabled)
	)
	if is_usable:
		return
	var target: Control = get_default_focus()
	if target != null:
		target.grab_focus()


func _can_start() -> bool:
	if not SteamNetwork.are_all_members_ready():
		return false
	if not _is_resume_mode():
		return _get_host_blocker().is_empty()
	return _get_missing_steam_ids().is_empty()


func _is_local_member_ready() -> bool:
	for member: SteamNetwork.LobbyMember in SteamNetwork.get_members():
		if member.peer_id == SteamNetwork.local_peer_id():
			return member.is_ready
	return false


# Resume mode only: the campaign's players who aren't admitted yet.
func _get_missing_steam_ids() -> PackedInt64Array:
	var missing: PackedInt64Array = []
	if not _is_resume_mode():
		return missing
	var present: PackedInt64Array = []
	for member: SteamNetwork.LobbyMember in SteamNetwork.get_members():
		present.append(member.steam_id)
	for steam_id: int in SaveService.campaign.get_required_steam_ids():
		if not present.has(steam_id):
			missing.append(steam_id)
	return missing


# The status line, under the ENet dev transport's own line when the lobby is on it: there Steam
# isn't needed, so its absence isn't news.
func _get_status_text(in_lobby: bool, is_host: bool, host_blocker: String) -> String:
	var dev_peer: ENetMultiplayerPeer = _get_dev_peer()
	if dev_peer == null:
		if not SteamManager.is_available:
			return "Steam is not available. Open Steam, then restart the game."
		return _get_lobby_status_text(in_lobby, is_host, host_blocker)
	var transport_text: String = _get_dev_transport_text(dev_peer)
	if dev_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return transport_text
	return "%s\n%s" % [transport_text, _get_lobby_status_text(in_lobby, is_host, host_blocker)]


# The lobby's ENet peer in a debug build, else null. Only SteamNetwork's debug flags put a lobby
# on ENet (a Steam lobby's peer is a SteamMultiplayerPeer), so the peer itself tells which.
func _get_dev_peer() -> ENetMultiplayerPeer:
	if not OS.is_debug_build() or not SteamNetwork.has_active_session():
		return null
	return SteamNetwork.multiplayer.multiplayer_peer as ENetMultiplayerPeer


# "ENet dev transport: hosting on <address>:<port>", "joined <address>:<port>", or "joining
# <address>:<port>..." while a client still connects.
func _get_dev_transport_text(peer: ENetMultiplayerPeer) -> String:
	if peer.get_unique_id() == MultiplayerPeer.TARGET_PEER_SERVER:
		return "%shosting on %s:%d" % [
			_DEV_TRANSPORT_PREFIX, _DEV_HOST_ADDRESS, peer.host.get_local_port(),
		]
	var host: ENetPacketPeer = peer.get_peer(MultiplayerPeer.TARGET_PEER_SERVER)
	if host == null:
		return "%sjoining%s" % [_DEV_TRANSPORT_PREFIX, _DEV_JOINING_SUFFIX]
	var address: String = "%s:%d" % [host.get_remote_address(), host.get_remote_port()]
	if peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return "%sjoining %s%s" % [_DEV_TRANSPORT_PREFIX, address, _DEV_JOINING_SUFFIX]
	return "%sjoined %s" % [_DEV_TRANSPORT_PREFIX, address]


func _get_lobby_status_text(in_lobby: bool, is_host: bool, host_blocker: String) -> String:
	if not _error_text.is_empty():
		return _error_text
	if not _pending_text.is_empty():
		return _pending_text
	if not in_lobby:
		if not host_blocker.is_empty():
			return host_blocker
		if _is_resume_mode():
			return "Host a lobby, then invite the campaign's players."
		return "Host a lobby, or join one with a lobby code or from a friend's game."
	if is_host:
		if _is_resume_mode() and not _get_missing_steam_ids().is_empty():
			return "Waiting for every player of the campaign to join."
		if not SteamNetwork.are_all_members_ready():
			return "Waiting for everyone to press Ready."
		return "Everyone is ready."
	return "Joined. Press Ready, then wait for the host."


# The name steam_id shows by, as the run names its seat (CampaignLink.shown_name): the Steam name,
# cut; "Player N" until Steam has it, without Steam, and on the ENet dev transport. N counts from
# the seat it holds in a resume lobby, else from place, its place in the list, which Start makes
# its seat. The run's fallback and cut, here too; Steam's "[unknown]" and dev ids never show.
func _member_name(steam_id: int, place: int) -> String:
	var seat: int = place
	if _is_resume_mode():
		for player: CampaignData.PlayerRun in SaveService.campaign.players:
			if player.steam_id == str(steam_id):
				seat = player.seat
	if CampaignLink.staged_names.has(seat):
		return CampaignLink.shown_name(
				seat, CampaignLink.STEAM_ACCOUNT_ID_MIN, CampaignLink.staged_names[seat]
		)
	# A missing player's row shows before any lobby, where Steam may not be running.
	var steam_name: String = ""
	if SteamManager.is_available:
		steam_name = SteamNetwork.get_member_name(steam_id)
	return CampaignLink.shown_name(seat, steam_id, steam_name)


# Each member's row: its name (_member_name), host and Ready, then its commander chip, the own
# row's a button; then, in a resume lobby, a "<name>  ·  missing" line per campaign player not
# admitted, named by its seat, like the label part of a member's row (no focus stop). The own
# button keeps focus across the rebuild, which every lobby_state_changed and late Steam name
# brings, and a joiner's row replaces its missing line there.
func _rebuild_member_list() -> void:
	var had_pick_focus: bool = (
			is_instance_valid(_own_chip) and _own_chip.get_pick_button().has_focus()
	)
	_own_chip = null
	for child: Node in _members_list.get_children():
		child.queue_free()

	var owner_id: int = SteamNetwork.get_lobby_owner()
	var lock_text: String = _get_commander_lock_text()
	var members: Array[SteamNetwork.LobbyMember] = SteamNetwork.get_members()
	for place: int in members.size():
		var member: SteamNetwork.LobbyMember = members[place]
		var row: HBoxContainer = HBoxContainer.new()
		_members_list.add_child(row)
		var label: Label = Label.new()
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		label.text = _member_name(member.steam_id, place)
		if member.steam_id == owner_id:
			label.text += " (host)"
		label.text += "  ·  %s  ·" % ["Ready" if member.is_ready else "Not ready"]
		row.add_child(label)
		var chip: LobbyCommanderChip = _CHIP_SCENE.instantiate() as LobbyCommanderChip
		row.add_child(chip)
		var is_own: bool = member.peer_id == SteamNetwork.local_peer_id()
		chip.show_commander(_get_member_commander(member.steam_id), is_own, lock_text)
		if is_own:
			_own_chip = chip
			chip.pick_pressed.connect(_open_commander_picker)
	var missing: PackedInt64Array = _get_missing_steam_ids()
	if not missing.is_empty():
		for player: CampaignData.PlayerRun in SaveService.campaign.players:
			var steam_id: int = player.steam_id.to_int()
			if not missing.has(steam_id):
				continue
			var missing_label: Label = Label.new()
			missing_label.text = "%s  ·  missing" % [_member_name(steam_id, player.seat)]
			_members_list.add_child(missing_label)
	if had_pick_focus and _can_focus_own_pick():
		_own_chip.get_pick_button().grab_focus()


# Whether the own Commander button may take focus: shown, enabled, and the screen in the tree
# (the router keeps screens out of it, where asking for focus is an error).
func _can_focus_own_pick() -> bool:
	return (
			is_inside_tree()
			and _own_chip != null
			and _get_commander_lock_text().is_empty()
	)


func _rebuild_friends_list() -> void:
	for child: Node in _friends_list.get_children():
		child.queue_free()

	var lobbies: Array[SteamNetwork.FriendLobby] = SteamNetwork.get_friend_lobbies()
	if lobbies.is_empty():
		var none_label: Label = Label.new()
		none_label.text = "No friends are in a lobby right now."
		_friends_list.add_child(none_label)
		return

	for entry: SteamNetwork.FriendLobby in lobbies:
		var text: String = entry.friend_name
		var lobby_version: String = SteamNetwork.get_lobby_version(entry.lobby_id)
		if lobby_version.is_empty():
			SteamNetwork.request_lobby_data(entry.lobby_id)
		elif lobby_version != SaveFile.get_running_version():
			text = "%s  ·  version %s (yours: %s)" % [
				entry.friend_name, lobby_version, SaveFile.get_running_version()
			]
		var version_differs: bool = lobby_version != SaveFile.get_running_version()
		var row: FriendLobbyRow = _FRIEND_ROW_SCENE.instantiate()
		_friends_list.add_child(row)
		row.show_lobby(entry.lobby_id, text, lobby_version.is_empty() or not version_differs)
		row.join_requested.connect(_join)
