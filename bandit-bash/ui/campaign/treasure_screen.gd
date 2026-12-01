# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     treasure_screen.gd
# Author:
# Created:  November 19, 2026
# Modified: December 1, 2026
# ==============================================================================

extends Control
## A Treasure node: the local seat's chest ([ChestView]) under the run's header and
## [HeirloomBar], with Open and Leave, and in co-op Team ([TeamPanel]).
##
## On entry, the chests not yet rolled are rolled and saved first ([OpenTreasureCommand]), so a
## quit and Continue shows the same chest. Open takes it whole ([TreasureCommand]); a Legendary
## item asks where it goes in the [PlacementPanel] first. Leave ([ReadyToggle], Ready in co-op)
## with the chest unopened asks first ([LeaveConfirmDialog]) and gives it up; then it is the
## seat's Ready at the ready gate ([ScreenGate], its state in the [TeamReadyStatus]), and once
## every seat is through (solo: at once) [LeaveNodeCommand] goes. A refusal or Stay takes Ready
## back. Commands go through a [CampaignLink], which saves; a refusal shows its reason. Every batch
## rebuilds the screen; once the Leave resolves the run returns to the map. Facts play
## ([CampaignPlayback]) after each batch. While Open has focus, the chest names its weapon's
## wielders. Opened at another stage, it moves on.
##
## @tutorial(Campaign and run flow): docs/plans/2026-10-24-campaign-run-flow.md

# ============================================================
# INPUT MAP SETUP (built-in ui_* actions, read through the GUI; the panel, dialog and team panel
# read their own ui_cancel first):
#   "ui_left" / "ui_right" -> arrows; d-pad, left stick      (between Open, Leave and, in co-op,
#                             Team; the dialog's Stay and Leave)
#   "ui_up" / "ui_down"    -> arrows; d-pad, left stick      (the placement panel's column; the
#                             team panel's rows)
#   "ui_accept"            -> Enter, Space; pad A [Cross]    (press the focused button)
#   "ui_cancel"            -> Esc; pad B [Circle], Menu [Options] (the pause menu reads it; in the
#                             placement panel, back a step; in the dialog, Stay)
#   "heirloom_bar_focus"   -> H; RS pushed left [R stick]    (read by the HeirloomBar: focuses
#                             it, then back; hints HEIRLOOMS meanwhile)
#   Mouse: clicks on the buttons and choices; hovering an heirloom shows its tooltip.
# ============================================================

## The hint context while the chest shows.
const HINT_CHEST: StringName = &"CHEST"

## The hint context while the placement panel asks where the Legendary item goes.
const HINT_PLACE: StringName = &"PLACE"

## The hint context while the leave dialog asks.
const HINT_CONFIRM: StringName = &"CONFIRM"

var _is_leaving: bool = false
var _seat: int = 0
var _context: StringName = HINT_CHEST
var _link: CampaignLink = null
var _gate: ScreenGate = null

@onready var _header: RunHeader = %RunHeader
@onready var _heirlooms: HeirloomBar = %HeirloomBar
@onready var _chest_view: ChestView = %ChestView
@onready var _status_label: Label = %Status
@onready var _open_button: Button = %OpenButton
@onready var _leave_button: ReadyToggle = %LeaveButton
@onready var _team_button: Button = %TeamButton
@onready var _ready_status: TeamReadyStatus = %TeamReadyStatus
@onready var _placement_panel: PlacementPanel = %PlacementPanel
@onready var _confirm: LeaveConfirmDialog = %LeaveConfirmDialog
@onready var _team_panel: TeamPanel = %TeamPanel
@onready var _hints: ScreenHints = %ScreenHints
@onready var _hint_bar: ControlHintBar = %ControlHintBar


func _ready() -> void:
	var session: CampaignSession = CampaignService.session
	if RunScreen.of(session) != SceneRouter.Screen.TREASURE:
		_is_leaving = true
		RunScreen.go()
		return
	_seat = CampaignService.local_seat()
	_link = CampaignLink.new(session, _seat, CampaignService.submit_command)
	_link.batch_resolved.connect(_on_link_batch_resolved)
	_link.refused.connect(_on_link_refused)
	_header.title = "Treasure"
	_heirlooms.navigation_started.connect(_on_heirloom_bar_navigation_started)
	_heirlooms.navigation_ended.connect(_on_heirloom_bar_navigation_ended)
	_open_button.pressed.connect(_on_open_button_pressed)
	_open_button.focus_entered.connect(_chest_view.show_names_tip)
	_open_button.focus_exited.connect(_chest_view.hide_names_tip)
	_gate = ScreenGate.new(SceneRouter.Screen.TREASURE, _ready_status)
	_gate.released.connect(_on_gate_released)
	_leave_button.is_coop = _link.is_coop()
	_leave_button.hint_bar = _hint_bar
	_leave_button.pressed.connect(_on_leave_button_pressed)
	_leave_button.ready_changed.connect(_on_leave_button_ready_changed)
	_team_button.visible = _link.is_coop()
	_team_button.pressed.connect(_on_team_button_pressed)
	_placement_panel.placement_chosen.connect(_on_placement_panel_placement_chosen)
	_placement_panel.cancelled.connect(_on_placement_panel_cancelled)
	_confirm.confirmed.connect(_on_confirm_confirmed)
	_confirm.cancelled.connect(_on_confirm_cancelled)
	_link_buttons()
	# The host rolls every seat's chest, so the roll goes out as the host's, not through the link;
	# a client waits for the host's, which comes as any batch does.
	if _gate.routes_here() and TreasureChest.pending(session.run.seat_run(_seat)) == null:
		CampaignService.submit_command(OpenTreasureCommand.for_session(session))
	_refresh()
	_set_context(HINT_CHEST)
	CampaignPlayback.play_pending(session)
	_focus_default.call_deferred()


func _exit_tree() -> void:
	if _link != null:
		_link.close()
	if _gate != null:
		_gate.close()


## The chest shown, for tests and captures.
func get_chest_view() -> ChestView:
	return _chest_view


## The Open button, for tests.
func get_open_button() -> Button:
	return _open_button


## The Leave button, a [ReadyToggle], for tests.
func get_leave_button() -> Button:
	return _leave_button


## Who the team waits for, from the ready gate's state, shown in a session; for tests and
## captures.
func get_ready_status() -> TeamReadyStatus:
	return _ready_status


## The Team button, shown in co-op, for tests.
func get_team_button() -> Button:
	return _team_button


## The placement panel, for tests.
func get_placement_panel() -> PlacementPanel:
	return _placement_panel


## The leave dialog, for tests.
func get_confirm_dialog() -> LeaveConfirmDialog:
	return _confirm


## The team panel, for tests and captures.
func get_team_panel() -> TeamPanel:
	return _team_panel


## The status line's text, for tests.
func get_status_text() -> String:
	return _status_label.text


func _chest() -> TreasureChest:
	return TreasureChest.pending(CampaignService.session.run.seat_run(_seat))


# Shows the run as saved: the header, the bar and the chest; Open while it is open, Leave styled
# as the way on once it is settled.
func _refresh() -> void:
	var run: CampaignRunState = CampaignService.session.run
	_header.show_run(run, _seat)
	_heirlooms.show_views(HeirloomViewModel.for_run(run.seat_run(_seat)))
	var chest: TreasureChest = _chest()
	_chest_view.show_chest(
			chest, EffectCatalog.index(), run.seat_run(_seat), CampaignService.session.ids
	)
	var is_open: bool = chest != null and not chest.is_resolved
	_open_button.visible = is_open
	_open_button.text = "Open the chest"
	_leave_button.solo_text = "Leave" if is_open else "Continue"
	_leave_button.theme_type_variation = &"" if is_open else &"PrimaryButton"
	_link_buttons()


# Open, Leave and Team as one row: left and right between them, the ends stop, up and down stay.
func _link_buttons() -> void:
	var row: Array[Button] = []
	for button: Button in [_open_button, _leave_button, _team_button]:
		if button.visible:
			row.append(button)
	for i: int in row.size():
		var button: Button = row[i]
		var self_path: NodePath = button.get_path_to(button)
		button.focus_neighbor_left = button.get_path_to(row[maxi(i - 1, 0)])
		button.focus_neighbor_right = button.get_path_to(row[mini(i + 1, row.size() - 1)])
		button.focus_neighbor_top = self_path
		button.focus_neighbor_bottom = self_path


# Open while the chest is open, else Leave. Deferred from _ready, so the screen may be gone.
func _focus_default() -> void:
	if not is_inside_tree() or _is_leaving:
		return
	(_open_button if _open_button.visible else _leave_button).grab_focus()


func _set_context(context: StringName) -> void:
	_context = context
	_hints.context = context


# Takes the chest as shown: the take names its heirloom, so a teammate's first claim of a unique
# one refuses it by name instead of taking the replacement unseen.
func _take(placement: ItemPlacement) -> void:
	var chest: TreasureChest = _chest()
	var shown: String = chest.heirloom_id if chest != null else ""
	_link.send(
			TreasureCommand.new(_seat, true, placement, shown),
			func(_batch: CampaignBatch) -> void: _after_take(chest)
	)


# After the seat's chest was taken: back to the chest, saying what it gave.
func _after_take(chest: TreasureChest) -> void:
	if _is_leaving:
		return
	_placement_panel.close()
	_set_context(HINT_CHEST)
	_status_label.text = _taken_note(chest)
	_leave_button.grab_focus()


# What taking chest gave, for the status line.
func _taken_note(chest: TreasureChest) -> String:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var parts: PackedStringArray = []
	if chest.gold > 0:
		parts.append("%d gold" % [chest.gold])
	if not chest.heirloom_id.is_empty():
		var heirloom: HeirloomDefinition = catalog.heirloom(chest.heirloom_id)
		parts.append(heirloom.display_name if heirloom != null else chest.heirloom_id)
	if chest.item != null:
		parts.append(CombatResultsModel.item_name(
				catalog.item(chest.item.definition_id), chest.item.definition_id
		))
	return "The chest was empty." if parts.is_empty() else "Took %s." % [", ".join(parts)]


# The seat's chest is settled: it is Ready, and the team leaves once every seat is.
func _ready_to_leave(_resolved: CampaignBatch = null) -> void:
	if _is_leaving:
		return
	_gate.set_ready(true)


# Every seat is through (solo: the press): the host's or solo's Leave.
func _on_gate_released() -> void:
	if _is_leaving:
		return
	_link.send(LeaveNodeCommand.new(_seat))


# Any seat's batch: one the screen follows plays its facts and, once the run left the node, moves
# the team on (the host and solo; a client waits for the route); while the run is still here the
# screen shows it again.
func _on_link_batch_resolved(batch: CampaignBatch, is_answer: bool) -> void:
	if _is_leaving:
		return
	var follows: bool = _link.moves_with(batch, is_answer)
	if follows:
		CampaignPlayback.play_pending(_link.session)
	if RunScreen.of(_link.session) != SceneRouter.Screen.TREASURE:
		if follows:
			_is_leaving = true
			if _gate.routes_here():
				RunScreen.go()
		return
	_refresh()
	_team_panel.refresh()


# A refusal says why where the player is looking; one before the chests were rolled is the roll's.
# Ready goes back; a refused Leave after the gate let the team through opens it again (host).
func _on_link_refused(reason: String) -> void:
	_leave_button.set_ready(false)
	if not _gate.hand_off_refused() and _gate.is_ready():
		_gate.set_ready(false)
	if _chest() == null:
		_status_label.text = "The chest couldn't be opened: %s." % [reason]
	elif _placement_panel.visible:
		_placement_panel.show_problem("Can't do that: %s." % [reason])
	else:
		_status_label.text = "Can't do that: %s." % [reason]


func _on_open_button_pressed() -> void:
	if _is_leaving:
		return
	var chest: TreasureChest = _chest()
	if chest == null or chest.is_resolved:
		return
	if chest.item == null:
		_take(null)
		return
	var session: CampaignSession = CampaignService.session
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	_placement_panel.open(
			session.run.seat_run(_seat), catalog.item(chest.item.definition_id),
			chest.item.definition_id, catalog, session.ids
	)
	_set_context(HINT_PLACE)


# A press that takes Ready back tells the gate.
func _on_leave_button_ready_changed(is_ready: bool) -> void:
	if not _is_leaving and not is_ready:
		_gate.set_ready(false)


# The press into Ready asks first while the chest is open (in co-op: skip it and ready), then
# readies.
func _on_leave_button_pressed() -> void:
	if _is_leaving or _leave_button.is_taking_back():
		return
	var chest: TreasureChest = _chest()
	if chest != null and not chest.is_resolved:
		var titles: PackedStringArray = ["the %s chest" % [chest.size_name().to_lower()]]
		if _gate.is_gated():
			_confirm.open_for_ready(titles)
		else:
			_confirm.open(titles)
		_set_context(HINT_CONFIRM)
		return
	_ready_to_leave()


func _on_team_button_pressed() -> void:
	_team_panel.open(_link.session, _seat)


func _on_placement_panel_placement_chosen(placement: ItemPlacement) -> void:
	_take(placement)


func _on_placement_panel_cancelled() -> void:
	_set_context(HINT_CHEST)
	_open_button.grab_focus()


func _on_confirm_confirmed() -> void:
	_confirm.visible = false
	_set_context(HINT_CHEST)
	_link.send(TreasureCommand.new(_seat, false), _ready_to_leave)


func _on_confirm_cancelled() -> void:
	_confirm.visible = false
	_leave_button.set_ready(false)
	_set_context(HINT_CHEST)
	_leave_button.grab_focus()


func _on_heirloom_bar_navigation_started() -> void:
	_hints.context = HeirloomBar.HINT_CONTEXT


func _on_heirloom_bar_navigation_ended() -> void:
	_hints.context = _context
