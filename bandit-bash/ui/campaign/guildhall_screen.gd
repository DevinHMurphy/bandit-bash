# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     guildhall_screen.gd
# Author:
# Created:  November 20, 2026
# Modified: December 1, 2026
# ==============================================================================

extends Control
## A Guildhall node: the shared stock ([GuildhallStockView]) under the run's header and
## [HeirloomBar], priced for the local seat, with Re-roll a prefix, Leave and, in co-op, Team
## ([TeamPanel]). The stock and its buttons scroll, following focus, when taller than the window.
##
## On entry, a stock not yet rolled is rolled and saved first ([OpenGuildhallCommand]), so a quit
## and Continue shows the same stock. A card opens the [GuildhallPanel]: a recruit's price (with a
## full army, the unit it replaces and the hand-over) or a rune's (with full slots, the rune it
## discards), sending [GuildhallPurchaseCommand]; Re-roll opens its unit list, sending
## [PrefixRerollCommand]. Leave ([ReadyToggle], Ready in co-op: done shopping) is the seat's Ready
## at the ready gate ([ScreenGate], its state in the [TeamReadyStatus]) at any time; once every
## seat is through (solo: at once) [LeaveNodeCommand] goes and the run returns to the map. Every
## command goes through a [CampaignLink], which saves; a refusal shows its reason, a teammate's
## purchase first as "bought by" them, and takes Ready back. Every batch rebuilds the stock; facts
## play ([CampaignPlayback]) after each. Opened elsewhere, it sends the run on.
##
## @tutorial(Campaign and run flow): docs/plans/2026-10-24-campaign-run-flow.md
# ============================================================
# INPUT MAP SETUP (built-in ui_* actions, read through the GUI; the panels read their own
# ui_cancel first):
#   "ui_left" / "ui_right" / "ui_up" / "ui_down"
#                          -> arrows; d-pad, left stick      (between the cards, Re-roll, Leave
#                             and Team; the panel's column and a hand-over row; the team panel's
#                             rows)
#   "ui_accept"            -> Enter, Space; pad A [Cross]    (press the focused card or choice)
#   "ui_cancel"            -> Esc; pad B [Circle], Menu [Options] (the pause menu reads it; in the
#                             panel, back a step)
#   "heirloom_bar_focus"   -> H; RS pushed left [R stick]    (read by the HeirloomBar: focuses
#                             it, then back; hints HEIRLOOMS meanwhile)
#   Mouse: clicks on the cards, choices, Re-roll, Leave and Team; hovering an heirloom shows its
#   tooltip.
# ============================================================

## The hint context while the stock shows.
const HINT_STOCK: StringName = &"STOCK"

## The hint context while the panel asks.
const HINT_BUY: StringName = &"BUY"

var _is_leaving: bool = false
var _seat: int = 0
var _context: StringName = HINT_STOCK
var _buying: int = -1
var _link: CampaignLink = null
var _gate: ScreenGate = null

@onready var _header: RunHeader = %RunHeader
@onready var _heirlooms: HeirloomBar = %HeirloomBar
@onready var _stock_view: GuildhallStockView = %GuildhallStockView
@onready var _status_label: Label = %Status
@onready var _reroll_button: Button = %RerollButton
@onready var _leave_button: ReadyToggle = %LeaveButton
@onready var _team_button: Button = %TeamButton
@onready var _ready_status: TeamReadyStatus = %TeamReadyStatus
@onready var _panel: GuildhallPanel = %GuildhallPanel
@onready var _team_panel: TeamPanel = %TeamPanel
@onready var _hints: ScreenHints = %ScreenHints
@onready var _hint_bar: ControlHintBar = %ControlHintBar


func _ready() -> void:
	var session: CampaignSession = CampaignService.session
	if RunScreen.of(session) != SceneRouter.Screen.GUILDHALL:
		_is_leaving = true
		RunScreen.go()
		return
	_seat = CampaignService.local_seat()
	_link = CampaignLink.new(session, _seat, CampaignService.submit_command)
	_link.batch_resolved.connect(_on_link_batch_resolved)
	_link.refused.connect(_on_link_refused)
	_header.title = "Guildhall"
	_heirlooms.navigation_started.connect(_on_heirloom_bar_navigation_started)
	_heirlooms.navigation_ended.connect(_on_heirloom_bar_navigation_ended)
	_stock_view.entry_pressed.connect(_on_stock_view_entry_pressed)
	_reroll_button.pressed.connect(_on_reroll_button_pressed)
	_gate = ScreenGate.new(SceneRouter.Screen.GUILDHALL, _ready_status)
	_gate.released.connect(_on_gate_released)
	_leave_button.is_coop = _link.is_coop()
	_leave_button.hint_bar = _hint_bar
	_leave_button.pressed.connect(_on_leave_button_pressed)
	_leave_button.ready_changed.connect(_on_leave_button_ready_changed)
	_team_button.visible = _link.is_coop()
	_team_button.pressed.connect(_on_team_button_pressed)
	_panel.recruit_chosen.connect(_on_panel_recruit_chosen)
	_panel.rune_chosen.connect(_on_panel_rune_chosen)
	_panel.reroll_chosen.connect(_on_panel_reroll_chosen)
	_panel.cancelled.connect(_on_panel_cancelled)
	# The host rolls the shared stock, so the roll goes out as the host's, not through the link;
	# a client waits for the host's, which comes as any batch does.
	if _gate.routes_here() and GuildhallStock.pending(session.run) == null:
		CampaignService.submit_command(OpenGuildhallCommand.for_session(session))
	_refresh()
	_set_context(HINT_STOCK)
	CampaignPlayback.play_pending(session)
	_focus_default.call_deferred()


func _exit_tree() -> void:
	if _link != null:
		_link.close()
	if _gate != null:
		_gate.close()


## The stock shown, for tests and captures.
func get_stock_view() -> GuildhallStockView:
	return _stock_view


## The purchase panel, for tests and captures.
func get_panel() -> GuildhallPanel:
	return _panel


## The Re-roll button, for tests.
func get_reroll_button() -> Button:
	return _reroll_button


## The Leave button, for tests.
func get_leave_button() -> Button:
	return _leave_button


## The Team button, shown in co-op, for tests.
func get_team_button() -> Button:
	return _team_button


## Who the team waits for, from the ready gate's state, shown in a session; for tests and
## captures.
func get_ready_status() -> TeamReadyStatus:
	return _ready_status


## The team panel, for tests and captures.
func get_team_panel() -> TeamPanel:
	return _team_panel


## The status line's text, for tests.
func get_status_text() -> String:
	return _status_label.text


# Shows the run as saved: the header (its gold), the bar and the stock priced for the seat.
func _refresh() -> void:
	var run: CampaignRunState = CampaignService.session.run
	_header.show_run(run, _seat)
	_heirlooms.show_views(HeirloomViewModel.for_run(run.seat_run(_seat)))
	_stock_view.show_stock(run, _seat, EffectCatalog.index())


# The first card that can be bought, else Leave. Deferred, so the screen may be gone.
func _focus_default() -> void:
	if not is_inside_tree() or _is_leaving:
		return
	var card: Button = _stock_view.first_enabled()
	if card != null:
		card.grab_focus()
	else:
		_leave_button.grab_focus()


func _set_context(context: StringName) -> void:
	_context = context
	_hints.context = context


# What the purchase just made did, for the status line, from its bought or re-rolled fact.
func _bought_note(facts: Array[CampaignFact]) -> String:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var session: CampaignSession = CampaignService.session
	for fact: CampaignFact in facts:
		match fact.kind:
			CampaignFact.Kind.UNIT_BOUGHT:
				var unit: UnitInstance = session.run.seat_run(_seat).unit(fact.actor_id)
				var title: String = (
						fact.definition_id if unit == null
						else RecruitOfferCard.title_of(unit, catalog)
				)
				return "Recruited %s for %d gold." % [title, fact.amount]
			CampaignFact.Kind.RUNE_BOUGHT:
				return "Bought %s for %d gold." % [
					GuildhallModel.rune_name(fact.definition_id, catalog), fact.amount,
				]
			CampaignFact.Kind.PREFIX_REROLLED:
				var unit: UnitInstance = session.run.seat_run(_seat).unit(fact.actor_id)
				var title: String = (
						fact.actor_id if unit == null else RecruitOfferCard.title_of(unit, catalog)
				)
				if fact.amount == 0:
					return "Re-rolled for free: now %s." % [title]
				return "Re-rolled for %d gold: now %s." % [fact.amount, title]
	return ""


# After the seat's purchase: the panel closed and the note on the status line.
func _on_purchase_resolved(batch: CampaignBatch) -> void:
	if _is_leaving:
		return
	_panel.close()
	_set_context(HINT_STOCK)
	_status_label.text = _bought_note(batch.facts)
	_focus_default()


# After the seat's re-roll: the panel shows the unit list again with the note.
func _on_reroll_resolved(batch: CampaignBatch) -> void:
	if _is_leaving:
		return
	_panel.refresh()
	_panel.show_problem(_bought_note(batch.facts))


func _on_stock_view_entry_pressed(index: int) -> void:
	if _is_leaving:
		return
	var session: CampaignSession = CampaignService.session
	_buying = index
	_status_label.text = ""
	_panel.open_entry(session.run, _seat, index, EffectCatalog.index(), session.ids)
	_set_context(HINT_BUY)


func _on_reroll_button_pressed() -> void:
	if _is_leaving:
		return
	var session: CampaignSession = CampaignService.session
	_buying = -1
	_status_label.text = ""
	_panel.open_reroll(session.run, _seat, EffectCatalog.index(), session.ids)
	_set_context(HINT_BUY)


func _on_panel_recruit_chosen(replaced_id: String, hand_over: Dictionary) -> void:
	var command: GuildhallPurchaseCommand = GuildhallPurchaseCommand.new(_seat, _buying)
	command.replaced_id = replaced_id
	command.hand_over.assign(hand_over)
	_link.send(command, _on_purchase_resolved)


func _on_panel_rune_chosen(discard_slot: int) -> void:
	var command: GuildhallPurchaseCommand = GuildhallPurchaseCommand.new(_seat, _buying)
	command.discard_slot = discard_slot
	_link.send(command, _on_purchase_resolved)


func _on_panel_reroll_chosen(unit_id: String) -> void:
	var session: CampaignSession = CampaignService.session
	_link.send(PrefixRerollCommand.for_session(session, _seat, unit_id), _on_reroll_resolved)


func _on_panel_cancelled() -> void:
	_set_context(HINT_STOCK)
	var card: Button = _stock_view.card_for(_buying)
	if _buying < 0:
		_reroll_button.grab_focus()
	elif card != null and not card.disabled:
		card.grab_focus()
	else:
		_focus_default()


# A second press takes the seat's Ready back.
func _on_leave_button_ready_changed(is_ready: bool) -> void:
	if not _is_leaving and not is_ready:
		_gate.set_ready(false)


# The press into Ready; a take-back comes as ready_changed.
func _on_leave_button_pressed() -> void:
	if not _is_leaving and not _leave_button.is_taking_back():
		_gate.set_ready(true)


# Every seat is through (solo: the press): the host's or solo's Leave.
func _on_gate_released() -> void:
	if _is_leaving:
		return
	_link.send(LeaveNodeCommand.new(_seat))


func _on_team_button_pressed() -> void:
	_team_panel.open(_link.session, _seat)


# Any seat's batch: one the screen follows plays its facts and, once the run left the Guildhall,
# moves the team on (the host and solo; a client waits for the route); while the run is still
# here the stock shows again, a teammate's purchase included.
func _on_link_batch_resolved(batch: CampaignBatch, is_answer: bool) -> void:
	if _is_leaving:
		return
	var follows: bool = _link.moves_with(batch, is_answer)
	if follows:
		CampaignPlayback.play_pending(_link.session)
	if RunScreen.of(_link.session) != SceneRouter.Screen.GUILDHALL:
		if follows:
			_is_leaving = true
			if _gate.routes_here():
				RunScreen.go()
		return
	_refresh()
	_team_panel.refresh()


# A refusal shows on the panel while it is open, else on the status line; an entry a teammate
# bought first says who, and one before the stock was rolled is the roll's. Ready goes back; a
# refused Leave after the gate let the team through opens it again (host).
func _on_link_refused(reason: String) -> void:
	_leave_button.set_ready(false)
	if not _gate.hand_off_refused() and _gate.is_ready():
		_gate.set_ready(false)
	var run: CampaignRunState = _link.session.run
	if GuildhallStock.pending(run) == null:
		_status_label.text = "The Guildhall couldn't open: %s." % [reason]
		return
	var buyer: String = GuildhallModel.bought_by(run, _seat, _buying)
	var shown: String = "Can't do that: %s." % [reason if buyer.is_empty() else buyer]
	if _panel.visible:
		_panel.show_problem(shown)
	else:
		_status_label.text = shown


func _on_heirloom_bar_navigation_started() -> void:
	_hints.context = HeirloomBar.HINT_CONTEXT


func _on_heirloom_bar_navigation_ended() -> void:
	_hints.context = _context
