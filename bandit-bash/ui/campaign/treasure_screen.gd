# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     treasure_screen.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

extends Control
## A Treasure node: the local seat's chest ([ChestView]) in a [ScreenHost], under its run bar and
## over its hint bar, with Open, Army (or U: the [ArmyView], to view and scrap, [ArmyViewLink]) and
## Leave in the chest's panel and in co-op Team ([TeamPanel]).[br]
## On entry the chests not yet rolled are rolled and saved ([OpenTreasureCommand]), so Continue
## shows the same chest, shut (RF-097). Open (or a click on the chest) only reveals what's inside,
## on this seat and unsaved; then Take (or a click) takes it whole ([TreasureCommand]), a
## Legendary item asking where it goes ([PlacementPanel]) first. Leave ([ReadyToggle], Ready in
## co-op) on an unsettled chest asks first ([LeaveConfirmDialog]) and gives it up; then it is the
## seat's Ready at the [ScreenGate] ([TeamReadyStatus]); once every seat is through (solo: at once)
## [LeaveNodeCommand] goes. A refusal or Stay takes Ready back. Commands go through a
## [CampaignLink], which saves; a refusal shows its reason. Each batch rebuilds the screen and plays
## its facts ([CampaignPlayback]); the resolved Leave returns to the map. Elsewhere it moves on.
##
## @tutorial(Campaign and run flow): docs/plans/2026-10-24-campaign-run-flow.md

# ============================================================
# INPUT MAP SETUP (project.godot [input]; ui_* through the GUI; the panel, dialog and team panel
# read their own ui_cancel first):
#   "ui_left" / "ui_right" -> arrows; d-pad, left stick      (between Open, Leave and, in co-op,
#                             Team; the dialog's Stay and Leave)
#   "ui_up" / "ui_down"    -> arrows; d-pad, left stick      (the placement panel's rows; the
#                             team panel's rows)
#   "ui_accept"            -> Enter, Space; pad A [Cross]    (press the focused button)
#   "ui_cancel"            -> Esc; pad B [Circle] (the pause menu reads it; in the placement
#                             panel, back a step; in the dialog, Stay; while the heirlooms have
#                             focus, read here in _input: back to the chest)
#   "open_menu"            -> no key; pad Menu    (the pause menu, which reads it)
#   "open_heirlooms"       -> H; pad R3           (read in _unhandled_input: focus onto the run
#                             bar's heirlooms; again, or ui_cancel, back to the chest)
#   "ready_toggle"         -> R; pad Y            (co-op, read in _unhandled_input: presses Leave,
#                             the seat's Ready, or takes Ready back)
#   "team_panel"           -> Tab; pad X          (co-op, read in _input before the GUI, which
#                             takes Tab for focus: opens the team panel; again closes it. Not
#                             while the army view or the pause menu is open)
#   "open_army"            -> U; pad L3           (read in _unhandled_input while nothing is
#                             open over the chest: the army view, to view and scrap; it reads its
#                             own keys while shown, and the screen reads none of its own)
#   Any press first ends the motion playing (Motion.skip_sequence), then acts.
#   Mouse: clicks on the buttons (Army among them) and choices; a click on the chest opens it, a
#   second takes it; hovering an heirloom shows its tooltip; while Take has focus, the chest names
#   its weapon's wielders.
# ============================================================

## The hint context while the chest shows.
const HINT_CHEST: StringName = &"CHEST"

## The chest's hint context in co-op, where Ready and Team have their own buttons.
const HINT_CHEST_COOP: StringName = &"CHEST_COOP"

## The hint context while the placement panel asks where the Legendary item goes.
const HINT_PLACE: StringName = &"PLACE"

## The hint context while the leave dialog asks.
const HINT_CONFIRM: StringName = &"CONFIRM"

## The run bar's title while the chest shows.
const RUN_BAR_TITLE: String = "Treasure"

## The open button's words while the chest is shut, as the Treasure board has them.
const OPEN_TEXT: String = "Open the chest"

# ASSUMPTION: (P24 657) "Take"; RF-097 says "click to take" and no board draws the step.
## The open button's words once the chest is open, before it is taken.
const TAKE_TEXT: String = "Take"

# ASSUMPTION: (P24 658) the Armory's buy pulse (1 → 1.04 → 1); no board times the chest's open.
## How far the chest swells as it opens.[br]
## [b]Units:[/b] times its size.
const OPEN_PULSE: float = 1.04

## The input action that moves focus onto the run bar's heirlooms.
const HEIRLOOMS_ACTION: StringName = &"open_heirlooms"

## The input action that presses Leave, the seat's Ready, in co-op.
const READY_ACTION: StringName = &"ready_toggle"

## The input action that opens and closes the team panel, in co-op.
const TEAM_ACTION: StringName = &"team_panel"

## The input action that opens the army view.
const ARMY_ACTION: StringName = &"open_army"

## What the host's hint bar calls each action, by action or [code]CONTEXT/action[/code], as
## [member ControlHintBar.labels] reads them ([method get_hint_labels]).
@export var hint_labels: Dictionary[String, String] = {}

var _is_leaving: bool = false
# Whether this seat opened its chest: what's inside shows. Local and unsaved, so a resumed run
# shows it shut again.
var _is_revealed: bool = false
var _seat: int = 0
var _context: StringName = HINT_CHEST
var _link: CampaignLink = null
var _gate: ScreenGate = null
var _chrome: RunScreenChrome = null
var _army: ArmyViewLink = null

@onready var _chest_view: ChestView = %ChestView
@onready var _status_label: Label = %Status
@onready var _open_button: Button = %OpenButton
@onready var _leave_button: ReadyToggle = %LeaveButton
@onready var _team_button: Button = %TeamButton
# ASSUMPTION: (P24 691) Army in the chest's button row, out of the focus order; no board draws it.
@onready var _army_button: Button = %ArmyButton
@onready var _ready_status: TeamReadyStatus = %TeamReadyStatus
@onready var _placement_panel: PlacementPanel = %PlacementPanel
@onready var _confirm: LeaveConfirmDialog = %LeaveConfirmDialog
@onready var _team_panel: TeamPanel = %TeamPanel
@onready var _army_view: ArmyView = %ArmyView
@onready var _hints: ScreenHints = %ScreenHints
@onready var _pause_menu: PauseMenu = %PauseMenu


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
	# Hosted: the host's run bar and hint bar, the heirlooms on its bar (P24 284).
	_chrome = RunScreenChrome.new(self)
	_chrome.heirlooms_opened.connect(_on_chrome_heirlooms_opened)
	_chrome.heirlooms_closed.connect(_on_chrome_heirlooms_closed)
	_open_button.pressed.connect(_on_open_button_pressed)
	_chest_view.chest_pressed.connect(_on_open_button_pressed)
	_open_button.focus_entered.connect(_chest_view.show_names_tip)
	_open_button.focus_exited.connect(_chest_view.hide_names_tip)
	_gate = ScreenGate.new(SceneRouter.Screen.TREASURE, _ready_status)
	_gate.released.connect(_on_gate_released)
	_leave_button.is_coop = _link.is_coop()
	_leave_button.hint_bar = _chrome.get_hint_bar()
	_leave_button.pressed.connect(_on_leave_button_pressed)
	_leave_button.ready_changed.connect(_on_leave_button_ready_changed)
	_team_button.visible = _link.is_coop()
	_team_button.pressed.connect(_on_team_button_pressed)
	_team_panel.closed.connect(_on_team_panel_closed)
	_placement_panel.placement_chosen.connect(_on_placement_panel_placement_chosen)
	_placement_panel.cancelled.connect(_on_placement_panel_cancelled)
	_confirm.confirmed.connect(_on_confirm_confirmed)
	_confirm.cancelled.connect(_on_confirm_cancelled)
	# After the screen's own link handlers, so the view redraws last.
	_army = ArmyViewLink.new(_army_view, _link, _leave_button)
	_army.closed.connect(_on_army_closed)
	_army_button.pressed.connect(_open_army)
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
	if _chrome != null:
		_chrome.release()
	if _link != null:
		_link.close()
	if _gate != null:
		_gate.close()


func _input(event: InputEvent) -> void:
	if Motion.is_press(event):
		Motion.skip_sequence(self)
	if _is_leaving or _link == null or not event.is_pressed() or event.is_echo():
		return
	if _army.is_open():
		return
	if _chrome.is_on_heirlooms():
		if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(HEIRLOOMS_ACTION):
			get_viewport().set_input_as_handled()
			_chrome.close_heirlooms()
		return
	if not event.is_action_pressed(TEAM_ACTION) or not _link.is_coop() or _pause_menu.is_open():
		return
	if _team_panel.visible:
		get_viewport().set_input_as_handled()
		_team_panel.close()
	elif _team_button.is_visible_in_tree() and not _is_modal_open():
		get_viewport().set_input_as_handled()
		_on_team_button_pressed()


func _unhandled_input(event: InputEvent) -> void:
	if _is_leaving or _link == null or _team_panel.visible or event.is_echo():
		return
	if _is_modal_open() or _army.is_open():
		return
	if event.is_action_pressed(ARMY_ACTION) and not _chrome.is_on_heirlooms():
		get_viewport().set_input_as_handled()
		_open_army()
		return
	if event.is_action_pressed(HEIRLOOMS_ACTION):
		get_viewport().set_input_as_handled()
		_chrome.toggle_heirlooms()
		return
	if event.is_action_pressed(READY_ACTION) and _link.is_coop():
		get_viewport().set_input_as_handled()
		_leave_button.press()


## The run bar's title while the chest shows ([ScreenHost]).
func get_run_bar_title() -> String:
	return RUN_BAR_TITLE


## The hints the host's hint bar draws ([ScreenHost]).
func get_hint_source() -> HintSource:
	return _hints


## What the host's hint bar calls each action ([member hint_labels]).
func get_hint_labels() -> Dictionary[String, String]:
	return hint_labels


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


## The army view, for tests and captures.
func get_army_view() -> ArmyView:
	return _army_view


## Army, the button, for tests.
func get_army_button() -> Button:
	return _army_button


## The run bar's heirlooms the screen moves focus onto, for tests; null outside a [ScreenHost].
func get_heirloom_bar() -> HeirloomBar:
	return _chrome.get_heirlooms() if _chrome != null else null


## The status line's text, for tests.
func get_status_text() -> String:
	return _status_label.text


## The hint context shown, for tests.
func get_hint_context() -> StringName:
	return _hints.context


func _chest() -> TreasureChest:
	return TreasureChest.pending(CampaignService.session.run.seat_run(_seat))


# Shows the run as saved: the chest (shut until this seat opens it), Open then Take while it is
# unsettled, Leave styled as the way on once it is settled.
func _refresh() -> void:
	var run: CampaignRunState = CampaignService.session.run
	var chest: TreasureChest = _chest()
	_chest_view.show_chest(
			chest, EffectCatalog.index(), run.seat_run(_seat), CampaignService.session.ids,
			_is_revealed
	)
	var is_open: bool = chest != null and not chest.is_resolved
	_open_button.visible = is_open
	_open_button.text = TAKE_TEXT if _is_revealed else OPEN_TEXT
	_leave_button.solo_text = "Leave" if is_open else "Continue"
	_leave_button.theme_type_variation = &"" if is_open else &"PrimaryButton"
	_status_label.visible = not _status_label.text.is_empty()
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


# Open (or Take) while the chest is unsettled, else Leave. Deferred from _ready, so the screen may
# be gone.
func _focus_default() -> void:
	if not is_inside_tree() or _is_leaving:
		return
	(_open_button if _open_button.visible else _leave_button).grab_focus()


func _set_context(context: StringName) -> void:
	_context = context
	if context == HINT_CHEST and _link != null and _link.is_coop():
		_context = HINT_CHEST_COOP
	if not _chrome.is_on_heirlooms() and not _team_panel.visible:
		_hints.context = _context


# Whether the placement panel or the leave dialog holds the screen.
func _is_modal_open() -> bool:
	return _placement_panel.visible or _confirm.visible or _pause_menu.is_open()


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
	_show_status(_taken_note(chest))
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
	# The game's line on what was taken, not the board's note line (P24 282).
	return "The chest was empty." if parts.is_empty() else "Took %s." % [", ".join(parts)]


func _show_status(text: String) -> void:
	_status_label.text = text
	_status_label.visible = not text.is_empty()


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
# screen shows it again. The run bar follows the session itself.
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
		_show_status("The chest couldn't be opened: %s." % [reason])
	elif _placement_panel.visible:
		_placement_panel.show_problem("Can't do that: %s." % [reason])
	else:
		_show_status("Can't do that: %s." % [reason])


# Reveals what's inside on the seat's first open (RF-097): the chest swells through its opening
# look to the open one as its contents rise in, one after another. Nothing is sent or saved.
func _reveal() -> void:
	_is_revealed = true
	_refresh()
	_chest_view.show_look(ChestView.Look.OPENING)
	var opening: Tween = Motion.pulse(_chest_view.get_emblem(), OPEN_PULSE)
	opening.tween_callback(_chest_view.show_look.bind(ChestView.Look.OPEN))
	Motion.track(self, opening)
	Motion.track(self, Motion.stagger(_chest_view.get_contents(), Motion.Stagger.ROWS))
	if _open_button.has_focus():
		# Deferred past the containers' sort, so the names open beside the card's laid-out place.
		_chest_view.show_names_tip.call_deferred()


# The open button or a click on the chest: the first reveals it, the next takes it.
func _on_open_button_pressed() -> void:
	if _is_leaving:
		return
	var chest: TreasureChest = _chest()
	if chest == null or chest.is_resolved:
		return
	if not _is_revealed:
		_reveal()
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


func _on_team_panel_closed() -> void:
	_hints.context = _context


# The army view over the chest, to view and scrap; not while a panel or dialog asks.
func _open_army() -> void:
	if _is_leaving or _is_modal_open() or _team_panel.visible:
		return
	_chrome.close_heirlooms()
	_army.open()


func _on_army_closed() -> void:
	_hints.context = _context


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


func _on_chrome_heirlooms_opened() -> void:
	_hints.context = HeirloomBar.HINT_CONTEXT


func _on_chrome_heirlooms_closed() -> void:
	_hints.context = _context
