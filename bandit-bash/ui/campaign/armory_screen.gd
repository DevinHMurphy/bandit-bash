# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     armory_screen.gd
# Author:
# Created:  November 20, 2026
# Modified: December 10, 2026
# ==============================================================================

extends Control
## An Armory node in the [ScreenHost] ([RunScreenChrome]: the host's run bar, its heirlooms and
## hint bar): the shared stock ([StockView]) priced for the local seat with Leave, and the item
## pane beside it ([PurchasePanel]). Focus on a card shows its entry in the pane; pressing it
## buys, focus moving onto the deals; the compare action changes the unit compared. In co-op the
## pane has tabs, Item and Team ([PaneTabBar], [TeamList]), as the compare action has the pad's X.
##
## On entry, a stock not yet rolled is rolled and saved first ([OpenArmoryCommand]). A deal sends
## [ArmoryPurchaseCommand]. Leave ([ReadyToggle], Ready in co-op) is the seat's Ready at the ready
## gate ([ScreenGate]); once every seat is through [LeaveNodeCommand] goes. Every command goes
## through a [CampaignLink], which saves; a refusal shakes the card and shows its reason, a
## teammate's purchase first as "bought by" them. A purchase pulses its card, flies its icon to the
## run bar and ticks the gold (motion.md); a press ends it. Every batch rebuilds the stock and
## plays its facts ([CampaignPlayback]). Opened at another stage, it sends the run on.
## @tutorial(Campaign and run flow): docs/plans/2026-10-24-campaign-run-flow.md

# ============================================================
# INPUT MAP SETUP (project.godot [input]; ui_* through the GUI; the pane and the team rows read
# their own ui_cancel first):
#   "ui_left" / "ui_right" / "ui_up" / "ui_down"
#                          -> arrows; d-pad, left stick      (between the stock's cards and Leave;
#                             the deals' column; the team rows)
#   "ui_accept"            -> Enter, Space; pad A [Cross]    (press the focused card or deal)
#   "ui_cancel"            -> Esc; pad B [Circle] (the pause menu reads it; buying, the pane takes
#                             it: back to the card; on the Team tab, read here in _input: back to
#                             the Item tab; while the heirlooms have focus, back to the stock)
#   "open_menu"            -> no key; pad Menu    (the pause menu, which reads it)
#   "compare_item"         -> C; pad X [Square]   (read in _unhandled_input on the Item tab: the
#                             next unit compared)
#   "target_prev" / "target_next"
#                          -> Q / E; pad LB / RB  (co-op, read in _unhandled_input: the pane's
#                             Item and Team tabs)
#   "open_heirlooms"       -> H; pad R3           (read in _unhandled_input: focus onto the run
#                             bar's heirlooms; again, or ui_cancel, back to the stock)
#   "ready_toggle"         -> R; pad Y            (co-op, read in _unhandled_input: presses Leave,
#                             the seat's Ready, or takes Ready back)
#   "open_army"            -> U; pad L3           (read in _unhandled_input while not buying: the
#                             army view, to view and scrap; it reads its own keys while shown, and
#                             the screen reads none of its own)
#   Mouse: clicks on the cards, chips, deals, tabs, Army and Leave; the wheel scrolls the stock
#   and the pane; hovering an heirloom shows its tooltip.
#   Any key, pad button or mouse button press first ends a purchase's or refusal's motion
#   (_input), then acts as it would.
# ============================================================

## The pane's tabs, in [PaneTabBar] order.
enum Tab {
	## The item pane.
	ITEM = 0,
	## The teammates (co-op).
	TEAM = 1,
}

## The hint context while the stock shows.
const HINT_STOCK: StringName = &"STOCK"

## The stock's hint context in co-op, where Ready and the pane's tabs have their keys.
const HINT_STOCK_COOP: StringName = &"STOCK_COOP"

## The hint context while the pane's deals have focus.
const HINT_BUY: StringName = &"BUY"

## The hint context on the Team tab.
const HINT_TEAM: StringName = &"TEAM"

## The hint context while a teammate's heirlooms have focus.
const HINT_TEAM_HEIRLOOMS: StringName = &"TEAM_HEIRLOOMS"

## The run bar's title.
const RUN_BAR_TITLE: String = "Armory"

# ASSUMPTION: (P24 389) a new action, C and the pad's X; Team leaves X for the bumpers here.
## The input action that changes the unit an item is compared on.
const COMPARE_ACTION: StringName = &"compare_item"

## The input action that moves to the pane's other tab, in co-op.
const TAB_PREV_ACTION: StringName = &"target_prev"

## The input action that moves to the pane's other tab, as [constant TAB_PREV_ACTION] does.
const TAB_NEXT_ACTION: StringName = &"target_next"

## The input action that moves focus onto the run bar's heirlooms.
const HEIRLOOMS_ACTION: StringName = &"open_heirlooms"

## The input action that presses Leave, the seat's Ready, in co-op.
const READY_ACTION: StringName = &"ready_toggle"

## The input action that opens the army view.
const ARMY_ACTION: StringName = &"open_army"

## How far a bought card swells as it pulses (motion.md, Armory: buy: 1 → 1.04 → 1).
## [b]Units:[/b] times its size.
const BUY_PULSE: float = 1.04

## What the host's hint bar calls each action, by action or [code]CONTEXT/action[/code], as
## [member ControlHintBar.labels] reads them ([method get_hint_labels]).
@export var hint_labels: Dictionary[String, String] = {}

var _is_leaving: bool = false
var _seat: int = 0
var _context: StringName = HINT_STOCK
var _buying: int = -1
var _shown: int = -1
var _tab: Tab = Tab.ITEM
var _is_team_shown: bool = false
# The seat's gold as the purchase under way was sent; what the run bar ticks down from.
var _gold_before: int = 0
var _link: CampaignLink = null
var _gate: ScreenGate = null
var _chrome: RunScreenChrome = null
var _army: ArmyViewLink = null

@onready var _stock_view: StockView = %StockView
@onready var _status_label: Label = %Status
@onready var _leave_button: ReadyToggle = %LeaveButton
@onready var _army_button: Button = %ArmyButton
@onready var _army_view: ArmyView = %ArmyView
@onready var _ready_status: TeamReadyStatus = %TeamReadyStatus
@onready var _tab_bar: PaneTabBar = %PaneTabBar
@onready var _item_page: ScrollContainer = %ItemPage
@onready var _purchase_panel: PurchasePanel = %PurchasePanel
@onready var _team_page: ScrollContainer = %TeamPage
@onready var _team_list: TeamList = %TeamList
@onready var _hints: ScreenHints = %ScreenHints
@onready var _pause_menu: PauseMenu = %PauseMenu


func _ready() -> void:
	var session: CampaignSession = CampaignService.session
	if RunScreen.of(session) != SceneRouter.Screen.ARMORY:
		_is_leaving = true
		RunScreen.go()
		return
	_seat = CampaignService.local_seat()
	_link = CampaignLink.new(session, _seat, CampaignService.submit_command)
	_link.batch_resolved.connect(_on_link_batch_resolved)
	_link.refused.connect(_on_link_refused)
	# ASSUMPTION: (P24 284) hosted: the host's run bar and hint bar, the heirlooms on its bar.
	_chrome = RunScreenChrome.new(self)
	_chrome.heirlooms_opened.connect(_on_chrome_heirlooms_opened)
	_chrome.heirlooms_closed.connect(_on_chrome_heirlooms_closed)
	_stock_view.entry_pressed.connect(_on_stock_view_entry_pressed)
	_gate = ScreenGate.new(SceneRouter.Screen.ARMORY, _ready_status)
	_gate.released.connect(_on_gate_released)
	_leave_button.is_coop = _link.is_coop()
	_leave_button.hint_bar = _chrome.get_hint_bar()
	_leave_button.pressed.connect(_on_leave_button_pressed)
	_leave_button.ready_changed.connect(_on_leave_button_ready_changed)
	# ASSUMPTION: (P24 382) Team is a tab of the pane, as the pad's X is Compare here.
	_tab_bar.visible = _link.is_coop()
	_tab_bar.tab_chosen.connect(_on_pane_tab_bar_tab_chosen)
	_team_list.heirlooms_opened.connect(_on_team_list_heirlooms_opened)
	_team_list.heirlooms_closed.connect(_on_team_list_heirlooms_closed)
	_purchase_panel.purchase_chosen.connect(_on_purchase_panel_purchase_chosen)
	_purchase_panel.cancelled.connect(_on_purchase_panel_cancelled)
	_army = ArmyViewLink.new(_army_view, _link, _leave_button)
	_army.closed.connect(_on_army_closed)
	_army_button.pressed.connect(_open_army)
	# The host rolls the shared stock, so the roll goes out as the host's, not through the link;
	# a client waits for the host's, which comes as any batch does.
	if _gate.routes_here() and ArmoryStock.pending(session.run) == null:
		CampaignService.submit_command(OpenArmoryCommand.for_session(session))
	_refresh()
	_show_tab(Tab.ITEM, false)
	_set_context(HINT_STOCK)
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
	if _tab == Tab.TEAM and event.is_action_pressed(&"ui_cancel") and not _pause_menu.is_open():
		get_viewport().set_input_as_handled()
		_show_tab(Tab.ITEM, true)


func _unhandled_input(event: InputEvent) -> void:
	if _is_leaving or _link == null or event.is_echo() or _pause_menu.is_open():
		return
	if _army.is_open():
		return
	if event.is_action_pressed(ARMY_ACTION) and not _purchase_panel.is_buying():
		get_viewport().set_input_as_handled()
		_open_army()
	elif event.is_action_pressed(HEIRLOOMS_ACTION):
		get_viewport().set_input_as_handled()
		_chrome.toggle_heirlooms()
	elif event.is_action_pressed(COMPARE_ACTION) and _tab == Tab.ITEM:
		get_viewport().set_input_as_handled()
		_purchase_panel.cycle_unit()
	elif _link.is_coop() and (
			event.is_action_pressed(TAB_PREV_ACTION) or event.is_action_pressed(TAB_NEXT_ACTION)
	):
		get_viewport().set_input_as_handled()
		_show_tab(Tab.TEAM if _tab == Tab.ITEM else Tab.ITEM, true)
	elif event.is_action_pressed(READY_ACTION) and _link.is_coop():
		get_viewport().set_input_as_handled()
		_leave_button.press()


## The run bar's title ([ScreenHost]).
func get_run_bar_title() -> String:
	return RUN_BAR_TITLE


## The hints the host's hint bar draws ([ScreenHost]).
func get_hint_source() -> HintSource:
	return _hints


## What the host's hint bar calls each action ([member hint_labels]).
func get_hint_labels() -> Dictionary[String, String]:
	return hint_labels


## The stock shown, for tests and captures.
func get_stock_view() -> StockView:
	return _stock_view


## The item pane, for tests and captures.
func get_purchase_panel() -> PurchasePanel:
	return _purchase_panel


## The Leave button, for tests.
func get_leave_button() -> Button:
	return _leave_button


## The army view, for tests and captures.
func get_army_view() -> ArmyView:
	return _army_view


## Army, the button, for tests.
func get_army_button() -> Button:
	return _army_button


## The pane's tabs, shown in co-op, for tests.
func get_tab_bar() -> PaneTabBar:
	return _tab_bar


## The pane's tab shown, for tests.
func get_tab() -> Tab:
	return _tab


## The teammates on the Team tab, for tests and captures.
func get_team_list() -> TeamList:
	return _team_list


## Who the team waits for, from the ready gate's state, shown in a session; for tests and
## captures.
func get_ready_status() -> TeamReadyStatus:
	return _ready_status


## The run bar's heirlooms the screen moves focus onto, for tests; null outside a [ScreenHost].
func get_heirloom_bar() -> HeirloomBar:
	return _chrome.get_heirlooms() if _chrome != null else null


## The status line's text, for tests.
func get_status_text() -> String:
	return _status_label.text


## The hint context shown, for tests.
func get_hint_context() -> StringName:
	return _hints.context


# Shows the run as saved: the stock priced for the seat, each card showing its entry in the pane
# on focus, and the pane's entry again. A card that had focus has it again.
func _refresh() -> void:
	var run: CampaignRunState = CampaignService.session.run
	var focused: Control = get_viewport().gui_get_focus_owner()
	var had_focus: bool = focused != null and _stock_view.is_ancestor_of(focused)
	_stock_view.show_stock(run, _seat, EffectCatalog.index(), CampaignService.session.ids)
	for card: StockCard in _stock_view.get_cards():
		card.focus_entered.connect(_on_stock_card_focus_entered.bind(card.entry_index))
	var stock: ArmoryStock = ArmoryStock.pending(run)
	if stock != null and _shown >= 0 and _shown < stock.entries.size():
		_show_entry(_shown)
	if had_focus:
		_focus_card(_shown)


func _show_entry(index: int) -> void:
	_shown = index
	var session: CampaignSession = CampaignService.session
	if _purchase_panel.is_buying():
		return
	_purchase_panel.show_entry(session.run, _seat, index, EffectCatalog.index(), session.ids)


# The first card that can be bought, else Leave. Deferred, so the screen may be gone.
func _focus_default() -> void:
	if not is_inside_tree() or _is_leaving:
		return
	var card: StockCard = _stock_view.first_enabled()
	if card != null:
		card.grab_focus()
	else:
		_leave_button.grab_focus()


# The card of entry index while it can be pressed, else the first that can, else Leave.
func _focus_card(index: int) -> void:
	var card: StockCard = _stock_view.card_for(index)
	if card != null and not card.disabled:
		card.grab_focus()
	else:
		_focus_default()


# Shows the pane's tab; with take_focus, focus follows (the team rows, or back to the stock).
# Leaving the Item tab stops a purchase.
func _show_tab(tab: Tab, take_focus: bool) -> void:
	if tab == Tab.TEAM and not _link.is_coop():
		return
	if tab == Tab.TEAM and _purchase_panel.is_buying():
		_purchase_panel.close()
	_tab = tab
	_tab_bar.set_current(tab)
	_item_page.visible = tab == Tab.ITEM
	_team_page.visible = tab == Tab.TEAM
	if tab == Tab.TEAM:
		if not _is_team_shown:
			_team_list.show_team(_link.session, _seat)
			_is_team_shown = true
		else:
			_team_list.refresh()
		_team_list.link_column(null)
		_hints.context = HINT_TEAM
		var rows: Array[TeammateRow] = _team_list.get_rows()
		if take_focus and not rows.is_empty():
			rows[0].get_name_button().grab_focus()
		return
	_hints.context = _context
	if take_focus:
		_focus_card(_shown)


func _set_context(context: StringName) -> void:
	_context = context
	if context == HINT_STOCK and _link != null and _link.is_coop():
		_context = HINT_STOCK_COOP
	if not _chrome.is_on_heirlooms() and _tab == Tab.ITEM:
		_hints.context = _context


# What the purchase just made did, for the status line, from its ITEM_BOUGHT fact.
func _bought_note(batch_facts: Array[CampaignFact]) -> String:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	for fact: CampaignFact in batch_facts:
		if fact.kind != CampaignFact.Kind.ITEM_BOUGHT:
			continue
		var heirloom: HeirloomDefinition = catalog.heirloom(fact.definition_id)
		var item: ItemDefinition = catalog.item(fact.definition_id)
		var bought_name: String = (
				heirloom.display_name if heirloom != null
				else CombatResultsModel.item_name(item, fact.definition_id)
		)
		if fact.amount < 0:
			return "Bought %s and got %d gold back." % [bought_name, -fact.amount]
		return "Bought %s for %d gold." % [bought_name, fact.amount]
	return ""


func _on_stock_card_focus_entered(index: int) -> void:
	if _is_leaving or (index == _shown and not _purchase_panel.is_buying()):
		return
	if _purchase_panel.is_buying():
		_purchase_panel.close()
		_set_context(HINT_STOCK)
	_show_entry(index)


func _on_stock_view_entry_pressed(index: int) -> void:
	if _is_leaving:
		return
	var session: CampaignSession = CampaignService.session
	if _tab != Tab.ITEM:
		_show_tab(Tab.ITEM, false)
	_buying = index
	_shown = index
	_status_label.text = ""
	_purchase_panel.open(session.run, _seat, index, EffectCatalog.index(), session.ids)
	if _purchase_panel.is_buying():
		_set_context(HINT_BUY)


func _on_purchase_panel_purchase_chosen(unit_id: String, is_traded_in: bool) -> void:
	var session: CampaignSession = CampaignService.session
	_buying = _purchase_panel.get_entry_index()
	var command: ArmoryPurchaseCommand = ArmoryPurchaseCommand.for_session(
			session, _seat, _buying, unit_id, is_traded_in
	)
	var seat_run: SeatRun = session.run.seat_run(_seat)
	_gold_before = seat_run.gold if seat_run != null else 0
	_link.send(command, _on_purchase_resolved.bind(unit_id))


# After the seat's purchase: back to the stock, saying what it bought, its motion played.
func _on_purchase_resolved(batch: CampaignBatch, unit_id: String) -> void:
	if _is_leaving:
		return
	_purchase_panel.close()
	_set_context(HINT_STOCK)
	_status_label.text = _bought_note(batch.facts)
	_focus_default()
	_play_purchase(unit_id)


# A purchase's motion (motion.md, Armory: buy): the bought card pulses, its icon flies to the run
# bar (Army for an item put on a unit, the heirlooms for an heirloom) and the gold ticks down.
func _play_purchase(unit_id: String) -> void:
	var seat_run: SeatRun = _link.session.run.seat_run(_seat)
	if seat_run != null:
		Motion.track(self, RunMotion.count_gold(self, _gold_before, seat_run.gold))
	var card: StockCard = _stock_view.card_for(_buying)
	if card == null:
		return
	Motion.track(self, Motion.pulse(card, BUY_PULSE))
	var bar: RunBar = RunMotion.run_bar_of(self)
	if bar == null:
		return
	# ASSUMPTION: (P24 509) the run bar's Army stands for "the unit", its heirlooms for an heirloom.
	var target: Control = (
			bar.get_heirloom_bar() if unit_id.is_empty() else bar.get_value(RunBar.Value.ARMY)
	)
	Motion.track(self, RunMotion.fly_icon(card.get_art_slot(), card.get_entry_icon(), target))


func _on_purchase_panel_cancelled() -> void:
	_set_context(HINT_STOCK)
	_focus_card(_buying)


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


func _on_pane_tab_bar_tab_chosen(index: int) -> void:
	_show_tab(Tab.TEAM if index == Tab.TEAM else Tab.ITEM, true)


# Any seat's batch: one the screen follows plays its facts and, once the run left the Armory,
# moves the team on (the host and solo; a client waits for the route); while the run is still
# here the stock shows again, a teammate's purchase included.
func _on_link_batch_resolved(batch: CampaignBatch, is_answer: bool) -> void:
	if _is_leaving:
		return
	var follows: bool = _link.moves_with(batch, is_answer)
	if follows:
		CampaignPlayback.play_pending(_link.session)
	if RunScreen.of(_link.session) != SceneRouter.Screen.ARMORY:
		if follows:
			_is_leaving = true
			if _gate.routes_here():
				RunScreen.go()
		return
	_refresh()
	if _is_team_shown:
		_team_list.refresh()


# A refusal says why where the player is looking; an entry a teammate bought first says who, and
# one before the stock was rolled is the roll's. Ready goes back; a refused Leave after the gate
# let the team through opens it again (host).
func _on_link_refused(reason: String) -> void:
	_leave_button.set_ready(false)
	if not _gate.hand_off_refused() and _gate.is_ready():
		_gate.set_ready(false)
	var run: CampaignRunState = _link.session.run
	if ArmoryStock.pending(run) == null:
		_status_label.text = "The Armory couldn't open: %s." % [reason]
		return
	var buyer: String = ArmoryModel.bought_by(run, _seat, _buying)
	var shown: String = "Can't do that: %s." % [reason if buyer.is_empty() else buyer]
	if _purchase_panel.is_buying():
		_purchase_panel.show_problem(shown)
	else:
		_status_label.text = shown
	# A refused purchase shakes its card (motion.md); focus stays where it is.
	var card: StockCard = _stock_view.card_for(_buying) if _buying >= 0 else null
	if card != null:
		Motion.track(self, Motion.shake(card))


func _on_team_list_heirlooms_opened() -> void:
	_hints.context = HINT_TEAM_HEIRLOOMS


func _on_team_list_heirlooms_closed() -> void:
	_hints.context = HINT_TEAM


func _on_chrome_heirlooms_opened() -> void:
	_hints.context = HeirloomBar.HINT_CONTEXT


func _on_chrome_heirlooms_closed() -> void:
	_hints.context = _context if _tab == Tab.ITEM else HINT_TEAM


# The army view over the stock, to view and scrap; not while a purchase is being placed.
func _open_army() -> void:
	if _is_leaving or _purchase_panel.is_buying():
		return
	_chrome.close_heirlooms()
	_army.open()


func _on_army_closed() -> void:
	_hints.context = _context if _tab == Tab.ITEM else HINT_TEAM
