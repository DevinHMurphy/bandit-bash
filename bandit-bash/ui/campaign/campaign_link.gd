# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     campaign_link.gd
# Author:
# Created:  November 21, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name CampaignLink
extends RefCounted
## A campaign screen's tie to the run's [CampaignSession] for the seat it acts for: it sends that
## seat's commands and reports what settled, from the session's signals alone, so a screen works
## the same whether its answer comes back at once (solo, the host) or later (a client's mirror).
##
## [method send] submits through the submit function it was made with
## ([method CampaignService.submit_command], which saves) and ignores its return. Every batch that
## changed the run, any seat's, comes back as [signal batch_resolved], so a teammate's purchase or
## Leave rebuilds the screen too; then the seat's own batches answer its sends in order, calling
## each one's callback. A refusal of the seat's own command comes back as [signal refused].
## [b]Order:[/b] what settles while a send is under way is held until the submit returns, so the
## save comes first and a follow-up send never runs inside the session's own submit. Also names
## seats for display by their Steam names ([method seat_name]), reaching the NetRelay, SteamManager,
## SteamNetwork and CampaignService autoloads as nodes, so the script names none. Close it when the
## screen leaves the tree ([method close]).
##
## @tutorial(Co-op combat plan, Screens): docs/plans/2026-11-20-coop-combat.md

## A batch resolved and changed the run, sent by any seat: rebuild from the run as it is now.
## [param is_answer]: it answers one of this link's sends ([method moves_with]).
signal batch_resolved(batch: CampaignBatch, is_answer: bool)

## A command of [member seat] was refused and changed nothing. [param reason] names seats as
## players in co-op ([method name_seats]); solo shows the rules' words unchanged.
signal refused(reason: String)

# A seat as rules text names it, for name_seats().
const _SEAT_PATTERN: String = "\\bseat (\\d+)\\b"

## The most characters of a Steam name [method seat_name] shows; a longer name is cut to one less
## and ends in "…", so a shown name is never longer than this.
const NAME_MAX_LENGTH: int = 16

## The lowest SteamID64 of an individual Steam account. A seat's id below it is the ENet dev
## transport's stand-in (a Godot peer id), which has no Steam name: the seat shows as "Player N".
const STEAM_ACCOUNT_ID_MIN: int = 76561197960265728

# What Steam answers for an account whose name it hasn't fetched yet (a join's first moments).
const _UNKNOWN_STEAM_NAME: String = "[unknown]"

# Ends a cut name.
const _CUT_MARK: String = "…"

## Steam names staged by tests and captures, by seat, read as if Steam gave them (cut alike); a
## seat not listed asks Steam. Empty in play: clear it after staging.
static var staged_names: Dictionary[int, String] = {}

## The session followed; null after [method close].
var session: CampaignSession = null

## The seat the screen acts for ([method CampaignService.local_seat]).
var seat: int = CampaignData.HOST_SEAT

# The callbacks of this seat's commands sent and not yet settled, oldest first: a seat's commands
# settle in the order it sent them. An empty Callable for a send with no follow-up.
var _waiting: Array[Callable] = []

# Called as submit(command) to send a command; its return is ignored.
var _submit: Callable = Callable()

# Whether a send's submit is under way; what settles meanwhile waits in _held.
var _is_sending: bool = false

# What settled during a send, oldest first, each to report once the submit returns.
var _held: Array[Callable] = []


## Follows [param followed] for seat [param local], sending through [param submit], called as
## [code]submit(command)[/code] ([method CampaignService.submit_command] on every screen).
func _init(followed: CampaignSession, local: int, submit: Callable) -> void:
	session = followed
	seat = local
	_submit = submit
	if session == null:
		return
	session.campaign_batch_resolved.connect(_on_session_campaign_batch_resolved)
	session.command_rejected.connect(_on_session_command_rejected)


## Sends [param command], which must be [member seat]'s, and calls [param on_resolved] with its
## batch once it resolves, after [signal batch_resolved]; a refusal calls nothing and emits
## [signal refused]. Both come after the submit returns. Does nothing after [method close].
func send(command: CampaignCommand, on_resolved: Callable = Callable()) -> void:
	if session == null or command == null or not _submit.is_valid():
		return
	if command.seat != seat:
		push_error("CampaignLink: a command of seat %d sent for seat %d" % [command.seat, seat])
		return
	_waiting.append(on_resolved)
	var was_sending: bool = _is_sending
	_is_sending = true
	_submit.call(command)
	_is_sending = was_sending
	if not was_sending:
		_report_held()


## Whether the run has more than one seat.
func is_coop() -> bool:
	return session != null and session.seats.size() > 1


## Every seat of the run but [member seat], ascending.
func teammates() -> PackedInt32Array:
	var others: PackedInt32Array = []
	if session == null:
		return others
	for other: int in session.seats:
		if other != seat:
			others.append(other)
	return others


## Whether the screen follows the run when [param batch] moves it elsewhere: an answer to one of
## its own sends ([param is_answer]), or a teammate's batch. The seat's own commands sent
## elsewhere (the host's rolls, a tool staging the run) never move it, as no screen ever did.
func moves_with(batch: CampaignBatch, is_answer: bool) -> bool:
	return is_answer or batch.seat != seat


## Whether [param batch] changed [member seat]'s part: sent by it, or a fact of it records the
## seat (a teammate's Feast heals every seat's units).
func touches_seat(batch: CampaignBatch) -> bool:
	if batch.seat == seat:
		return true
	for fact: CampaignFact in batch.facts:
		if fact.seat == seat:
			return true
	return false


## [param reason] as the screen shows it: in co-op each "seat N" named as its player.
func shown_reason(reason: String) -> String:
	return name_seats(reason) if is_coop() else reason


## Stops following the session and drops the sends still waiting.
func close() -> void:
	if session != null:
		if session.campaign_batch_resolved.is_connected(_on_session_campaign_batch_resolved):
			session.campaign_batch_resolved.disconnect(_on_session_campaign_batch_resolved)
		if session.command_rejected.is_connected(_on_session_command_rejected):
			session.command_rejected.disconnect(_on_session_command_rejected)
	session = null
	_waiting.clear()
	_held.clear()


# Reports what settled during the send just finished, in order; a follow-up send's own reports
# join the same queue behind them.
func _report_held() -> void:
	while not _held.is_empty() and session != null:
		var report: Callable = _held.pop_front()
		report.call()


func _report_resolved(batch: CampaignBatch) -> void:
	if session == null:
		return
	# Taken off before the screen hears of it, so a command the screen sends or causes meanwhile
	# (RunScreen.go() rolling an Unknown) is never read as this one's answer.
	var is_answer: bool = batch.seat == seat and not _waiting.is_empty()
	var on_resolved: Callable = Callable()
	if is_answer:
		on_resolved = _waiting.pop_front()
	batch_resolved.emit(batch, is_answer)
	if on_resolved.is_valid() and session != null:
		on_resolved.call(batch)


func _report_refused(reason: String) -> void:
	if session == null:
		return
	if not _waiting.is_empty():
		_waiting.pop_front()
	refused.emit(shown_reason(reason))


func _on_session_campaign_batch_resolved(batch: CampaignBatch) -> void:
	if batch == null or batch.is_rejected():
		return
	if _is_sending:
		_held.append(_report_resolved.bind(batch))
		return
	_report_resolved(batch)


func _on_session_command_rejected(rejected_seat: int, _arrival: int, reason: String) -> void:
	if rejected_seat != seat:
		return
	if _is_sending:
		_held.append(_report_refused.bind(reason))
		return
	_report_refused(reason)


## The name [param shown_seat] is shown by: its player's Steam name, cut to
## [constant NAME_MAX_LENGTH]; "Player 1" for the host seat, counting up, wherever no Steam name is
## known (the ENet dev transport, a solo run, a name Steam hasn't fetched yet). The seat's Steam id
## is the relay's ([member NetRelay.seats], from the campaign's players); the name, this machine's
## Steam ([method SteamNetwork.get_member_name]). Plain text, for a Label: a caller putting it in
## marked text escapes it ([method EffectTerms.escape]). "You" for this machine is the screen's.
static func seat_name(shown_seat: int) -> String:
	if staged_names.has(shown_seat):
		return shown_name(shown_seat, STEAM_ACCOUNT_ID_MIN, staged_names[shown_seat])
	var steam_id: int = SeatDirectory.NO_STEAM_ID
	var steam_name: String = ""
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root: Window = tree.root if tree != null else null
	if root != null:
		var relay: Node = root.get_node_or_null(^"NetRelay")
		var directory: SeatDirectory = null
		if relay != null:
			directory = relay.get(&"seats") as SeatDirectory
		if directory != null:
			steam_id = directory.steam_id_of_seat(shown_seat)
		var manager: Node = root.get_node_or_null(^"SteamManager")
		var steam: Node = root.get_node_or_null(^"SteamNetwork")
		var has_steam: bool = manager != null and manager.get(&"is_available") == true
		if is_steam_account(steam_id) and has_steam and steam != null:
			steam_name = steam.call(&"get_member_name", steam_id)
	return shown_name(shown_seat, steam_id, steam_name)


## [param text] with every "seat N" the rules write replaced by [method seat_name] of N.
static func name_seats(text: String) -> String:
	var pattern: RegEx = RegEx.create_from_string(_SEAT_PATTERN)
	var named: String = text
	var hits: Array[RegExMatch] = pattern.search_all(text)
	hits.reverse()
	for hit: RegExMatch in hits:
		var number: int = hit.get_string(1).to_int()
		named = named.left(hit.get_start()) + seat_name(number) + named.substr(hit.get_end())
	return named


## How [param shown_seat] is named given its [param steam_id] and the [param steam_name] Steam gave
## for it: the name, its edges' spaces dropped and cut to [constant NAME_MAX_LENGTH]; "Player N"
## (N the seat plus 1) when the id is no Steam account's ([method is_steam_account]) or the name is
## empty or Steam's "[unknown]".
static func shown_name(shown_seat: int, steam_id: int, steam_name: String) -> String:
	var fallback: String = "Player %d" % [shown_seat + 1]
	var shown: String = steam_name.strip_edges()
	if not is_steam_account(steam_id) or shown.is_empty() or shown == _UNKNOWN_STEAM_NAME:
		return fallback
	if shown.length() > NAME_MAX_LENGTH:
		shown = shown.left(NAME_MAX_LENGTH - _CUT_MARK.length()).strip_edges() + _CUT_MARK
	return shown


## Whether [param steam_id] is an individual Steam account's SteamID64, not the ENet dev
## transport's stand-in or [constant SeatDirectory.NO_STEAM_ID].
static func is_steam_account(steam_id: int) -> bool:
	return steam_id >= STEAM_ACCOUNT_ID_MIN


## Calls [param on_changed] as [code]on_changed(steam_id: int)[/code] whenever Steam reports a
## lobby member's name late ([signal SteamNetwork.member_name_changed]), so a node showing
## [method seat_name] redraws it. A node follows from [code]_enter_tree[/code] and stops in
## [code]_exit_tree[/code] ([method unfollow_names]), so one put back follows again. Following
## twice connects once. Does nothing outside a scene tree or without the autoload (a node).
static func follow_names(on_changed: Callable) -> void:
	var steam: Node = _name_source()
	if steam != null and not steam.is_connected(&"member_name_changed", on_changed):
		steam.connect(&"member_name_changed", on_changed)


## Stops calling [param on_changed] for late names, undoing [method follow_names]. Does nothing
## when it isn't following, outside a scene tree or without the autoload.
static func unfollow_names(on_changed: Callable) -> void:
	var steam: Node = _name_source()
	if steam != null and steam.is_connected(&"member_name_changed", on_changed):
		steam.disconnect(&"member_name_changed", on_changed)


## This machine's seat in a co-op run ([method CampaignService.local_seat]); -1 in a solo run, with
## no run, or outside a scene tree. Reaches CampaignService as a node.
static func local_coop_seat() -> int:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var service: Node = tree.root.get_node_or_null(^"CampaignService") if tree != null else null
	if service == null:
		return -1
	var run: CampaignSession = service.get(&"session") as CampaignSession
	if run == null or run.seats.size() <= 1:
		return -1
	var local: int = service.call(&"local_seat")
	return local


# The SteamNetwork autoload as a node, when it reports late names; null outside a scene tree.
static func _name_source() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var steam: Node = tree.root.get_node_or_null(^"SteamNetwork") if tree != null else null
	if steam == null or not steam.has_signal(&"member_name_changed"):
		return null
	return steam
