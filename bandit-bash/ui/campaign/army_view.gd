# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     army_view.gd
# Author:
# Created:  November 19, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name ArmyView
extends Control
## The army over the screen that opened it, as tabs ([ArmyTabBar]): Gear, the [UnitGearRow]s and
## the [ConvoyPanel], always; in a co-op run Team ([TeamList], with [member offers_team]) and
## Swaps ([SwapPanel], with [member offers_swaps]). Gear changes only where it is gained and when
## re-gearing at a Camp; elsewhere the army can only be viewed and items scrapped (game-vision.md,
## Inventory): [enum Mode]. Re-gearing is pick up, then put down: the [CarryingBanner] names the
## item and the slots it can go to are outlined ([method Regear.move_problem]); a move refused
## says why. Only asks: [signal command_ready] goes to the screen, which sends it and calls
## [method refresh], [method refresh_team], [method refresh_swaps] or a problem's method; every
## batch goes to [method note_batch]. Sets [member hints]' context per tab and gives it back.
##
## @tutorial(UI redesign plan, UR11): docs/plans/2026-12-03-ui-redesign.md

# ============================================================
# INPUT MAP SETUP (project.godot [input]; ui_* through the GUI unless named here):
#   "ui_cancel"     -> Esc; pad B [Circle]   (read in _input while shown: the swap picker steps
#                      back, else the item being moved drops, else the view closes; taken first,
#                      so the pause menu doesn't open. A teammate row reading its heirlooms, later
#                      in the tree, takes it before the view)
#   "target_prev" / "target_next" -> Q / E; pad LB / RB   (read in _input while shown with more
#                      than one tab: the previous / next tab, wrapping)
#   "ui_left" / "ui_right" / "ui_up" / "ui_down" / "ui_accept"  (not read here: the GUI moves
#                      focus by the pages' layout and links, and presses the focused control)
#   Mouse: clicks on the tabs, slots, convoy items, Scrap, the cards' buttons, the picker's rows,
#   Cancel move and Close; hovering a default or a heirloom shows its tooltip.
# ============================================================

## The player chose a change; the screen sends it.
signal command_ready(command: CampaignCommand)

## The view closed.
signal closed()

## What the view allows.
enum Mode {
	## View the army and scrap convoy items: anywhere on the campaign map.
	VIEW,
	## Also move items between units and the convoy: at a Camp only.
	REGEAR,
}

## The view's tabs, in the bar's order.
enum Tab {
	## The army's gear and the convoy.
	GEAR = 0,
	## The teammates (co-op, with [member offers_team]).
	TEAM = 1,
	## The unit swaps (co-op, with [member offers_swaps]).
	SWAPS = 2,
}

## The hint context on Gear with no other tab.
const HINT_GEAR: StringName = &"ARMY"

## The hint context on Gear beside other tabs.
const HINT_GEAR_TABS: StringName = &"ARMY_TABS"

## The hint context on Team.
const HINT_TEAM: StringName = &"TEAM"

## The hint context while a teammate's heirlooms have focus.
const HINT_TEAM_HEIRLOOMS: StringName = &"TEAM_HEIRLOOMS"

## The hint context on Swaps, with the cards.
const HINT_SWAPS: StringName = &"SWAPS"

## The hint context on Swaps while a proposal's units are picked.
const HINT_SWAP_PICK: StringName = &"SWAP_PICK"

const ROW_SCENE: PackedScene = preload("res://ui/campaign/unit_gear_row.tscn")

## How dark the backdrop over the screen is.[br]
## [b]0.0:[/b] no dimming; [b]1.0:[/b] the screen hidden, as the boards draw the view.
@export_range(0.0, 1.0, 0.05) var backdrop_alpha: float = 1.0  # ASSUMPTION: (P24 328)

## Whether the Team tab shows in a co-op run, for a screen with no Team of its own (the campaign
## map).[br]
## [b]Off:[/b] never shown; solo never shows it either way.
@export var offers_team: bool = false

## Whether the Swaps tab shows in a co-op run: only where swaps are agreed, the campaign map.[br]
## [b]Off:[/b] never shown; solo never shows it either way.
@export var offers_swaps: bool = false

## The screen's hints, whose context follows the tab. [b]Unset:[/b] the screen sets its own.
@export var hints: ScreenHints = null

var _mode: Mode = Mode.VIEW
var _session: CampaignSession = null
var _seat: int = 0
var _tab: Tab = Tab.GEAR
# The item picked up to move; empty while none is.
var _carrying: String = ""
var _team_notes: Dictionary[int, String] = {}
var _context_before: StringName = &""

@onready var _backdrop: ColorRect = %Backdrop
@onready var _tab_bar: ArmyTabBar = %ArmyTabBar
@onready var _gear_header: HBoxContainer = %GearHeader
@onready var _title_label: Label = %Title
@onready var _note_label: Label = %Note
@onready var _size_label: Label = %ArmySize
@onready var _banner: CarryingBanner = %CarryingBanner
@onready var _swap_note_label: Label = %SwapNote
@onready var _gear_page: HBoxContainer = %GearPage
@onready var _rows: VBoxContainer = %Rows
@onready var _convoy: ConvoyPanel = %ConvoyPanel
@onready var _team_page: ScrollContainer = %TeamPage
@onready var _team_list: TeamList = %TeamList
@onready var _swaps_page: ScrollContainer = %SwapsPage
@onready var _swaps: SwapPanel = %SwapPanel
@onready var _status_label: Label = %Status
@onready var _cancel_move_button: Button = %CancelMoveButton
@onready var _close_button: Button = %CloseButton


# Follows late Steam names while in the tree, so a view taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	visible = false
	_banner.visible = false
	_swap_note_label.visible = false
	_cancel_move_button.visible = false
	_backdrop.color = UiTokens.with_alpha(UiTokens.BG, backdrop_alpha)
	_tab_bar.tab_chosen.connect(_on_tab_bar_tab_chosen)
	_convoy.item_pressed.connect(_on_convoy_item_pressed)
	_convoy.scrap_pressed.connect(_on_convoy_scrap_pressed)
	_convoy.to_convoy_pressed.connect(_on_convoy_to_convoy_pressed)
	_team_list.heirlooms_opened.connect(_on_team_list_heirlooms_opened)
	_team_list.heirlooms_closed.connect(_on_team_list_heirlooms_closed)
	_swaps.command_ready.connect(_on_swaps_command_ready)
	_swaps.picking_changed.connect(_on_swaps_picking_changed)
	_cancel_move_button.pressed.connect(_drop_carried)
	_close_button.pressed.connect(close)


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event.is_echo():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
		return
	var step: int = 0
	if event.is_action_pressed(&"target_prev"):
		step = -1
	elif event.is_action_pressed(&"target_next"):
		step = 1
	var tabs: PackedInt32Array = _offered_tabs()
	if step == 0 or tabs.size() < 2:
		return
	get_viewport().set_input_as_handled()
	var at: int = maxi(tabs.find(_tab), 0)
	show_tab(tabs[posmod(at + step, tabs.size())] as Tab)  # ASSUMPTION: (P24 330) tabs wrap.


## Opens over the screen for seat [param seat] of [param session]'s run, in [param mode], on
## [param tab] (Gear when that tab isn't offered); [param team_notes] (by seat) go under the
## teammates' heirlooms on Team.
func open(
		session: CampaignSession,
		seat: int,
		mode: Mode,
		tab: Tab = Tab.GEAR,
		team_notes: Dictionary[int, String] = {}
) -> void:
	_session = session
	_seat = seat
	_mode = mode
	_carrying = ""
	_team_notes = team_notes.duplicate()
	_status_label.text = ""
	_title_label.text = "Re-gear the army" if mode == Mode.REGEAR else "Army"
	_note_label.text = (
			"Pick an item up, then choose where it goes. Scrap convoy items for gold."
			if mode == Mode.REGEAR
			else "Gear changes at a Camp. Convoy items can be scrapped here for gold."
	)
	var tabs: PackedInt32Array = _offered_tabs()
	_tab_bar.show_tabs(tabs)
	_tab_bar.visible = tabs.size() > 1
	if hints != null and not visible:
		_context_before = hints.context
	visible = true
	refresh()
	if tabs.has(Tab.TEAM):
		_team_list.show_team(session, seat, _team_notes)
	if tabs.has(Tab.SWAPS):
		_swaps.show_swaps(session, seat, _close_button)
	show_tab(tab if tabs.has(tab) else Tab.GEAR)


## Shows [param wanted] (Gear when it isn't offered) and focuses its first choice.
func show_tab(wanted: Tab) -> void:
	var tab: Tab = wanted if _offered_tabs().has(wanted) else Tab.GEAR
	_tab = tab
	_tab_bar.set_current(tab)
	if not _carrying.is_empty():
		_drop_carried()
	_status_label.text = ""
	var is_gear: bool = tab == Tab.GEAR
	_gear_header.visible = is_gear
	_gear_page.visible = is_gear
	_swap_note_label.visible = is_gear and not _swap_note_label.text.is_empty()
	_team_page.visible = tab == Tab.TEAM
	_swaps_page.visible = tab == Tab.SWAPS
	match tab:
		Tab.GEAR:
			_focus_first()
		Tab.TEAM:
			_team_list.link_column(_close_button)
			var rows: Array[TeammateRow] = _team_list.get_rows()
			(rows[0].get_name_button() if not rows.is_empty() else _close_button).grab_focus()
		Tab.SWAPS:
			if _swaps.is_picking():
				_swaps.cancel_picking()
			if not _swaps.focus_first():
				_close_button.grab_focus()
	_show_context()


## Shows the run as saved again on Gear, dropping any item being moved, and focuses its first
## choice while Gear shows. A unit in an accepted swap says where it goes, and a line names both.
func refresh() -> void:
	if _session == null or _session.run == null:
		return
	_carrying = ""
	_banner.visible = false
	_cancel_move_button.visible = false
	_status_label.text = ""
	var seat_run: SeatRun = _session.run.seat_run(_seat)
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	_size_label.text = "Army %d / %d" % [
		seat_run.army.size(), RunOperations.max_army_size(seat_run, catalog),
	]
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var can_move: bool = _mode == Mode.REGEAR
	var shown: Array[UnitInstance] = seat_run.army.duplicate()
	if can_move:
		shown.append_array(seat_run.fallen)
	for unit: UnitInstance in shown:
		var row: UnitGearRow = ROW_SCENE.instantiate()
		_rows.add_child(row)
		_show_row(row, unit, seat_run, catalog)
		row.slot_pressed.connect(_on_row_slot_pressed)
	_show_swap_lines(catalog)
	_convoy.show_convoy(seat_run, catalog, can_move, false)
	if _tab == Tab.GEAR:
		_focus_first()


## Shows the teammates again, [param notes] (by seat) replacing their notes when given.
func refresh_team(notes: Dictionary[int, String] = {}) -> void:
	if not notes.is_empty():
		_team_notes = notes.duplicate()
	if not visible or not _offered_tabs().has(Tab.TEAM):
		return
	_team_list.refresh(notes)
	_team_list.link_column(_close_button)


## Shows the swaps again.
func refresh_swaps() -> void:
	if visible and _offered_tabs().has(Tab.SWAPS):
		_swaps.refresh()


## Reads [param batch] for seat [param seat]'s swaps ([method SwapPanel.note_batch]). Call with
## every batch, the view shown or not.
func note_batch(batch: CampaignBatch, seat: int) -> void:
	_swaps.note_batch(batch, seat)


## Hides the view, gives back the hint context it found, and reports [signal closed].
func close() -> void:
	if not visible:
		return
	visible = false
	_carrying = ""
	if hints != null:
		hints.context = _context_before
	closed.emit()


## Shows [param problem] on the status line, such as a rejection's reason.
func show_problem(problem: String) -> void:
	_status_label.text = problem


## Shows the refusal of the last swap command, its [param reason], on the teammate's card.
func show_swap_refusal(reason: String) -> void:
	_swaps.show_refusal(reason)


## The mode it opened in.
func get_mode() -> Mode:
	return _mode


## The tab shown.
func get_current_tab() -> Tab:
	return _tab


## The item being moved; empty when none is.
func get_carrying() -> String:
	return _carrying


## Each unit's row on Gear, living then (re-gearing) fallen, for tests.
func get_rows() -> Array[UnitGearRow]:
	var found: Array[UnitGearRow] = []
	for child: Node in _rows.get_children():
		if child is UnitGearRow and not child.is_queued_for_deletion():
			found.append(child as UnitGearRow)
	return found


## The tab bar, for tests.
func get_tab_bar() -> ArmyTabBar:
	return _tab_bar


## The convoy panel, for tests.
func get_convoy_panel() -> ConvoyPanel:
	return _convoy


## The Team tab's list, for the screen and tests.
func get_team_list() -> TeamList:
	return _team_list


## The Swaps tab, for tests and captures.
func get_swap_panel() -> SwapPanel:
	return _swaps


## The banner naming the item being moved, for tests.
func get_carrying_banner() -> CarryingBanner:
	return _banner


## Cancel move, shown while an item is being moved, for tests.
func get_cancel_move_button() -> Button:
	return _cancel_move_button


## The Close button, for tests.
func get_close_button() -> Button:
	return _close_button


## The accepted swaps' line, empty with none, for tests.
func get_swap_note_text() -> String:
	return _swap_note_label.text


## The status line's text, for tests.
func get_status_text() -> String:
	return _status_label.text


# The tabs this view offers now: Gear, then Team and Swaps in a co-op run as offered.
func _offered_tabs() -> PackedInt32Array:
	var tabs: PackedInt32Array = [Tab.GEAR]
	var is_coop: bool = _session != null and _session.seats.size() > 1
	if is_coop and offers_team:
		tabs.append(Tab.TEAM)
	if is_coop and offers_swaps:
		tabs.append(Tab.SWAPS)
	return tabs


# The hint context of the tab shown, and of its step within it.
func _show_context() -> void:
	if hints == null or not visible:
		return
	match _tab:
		Tab.TEAM:
			hints.context = HINT_TEAM
		Tab.SWAPS:
			hints.context = HINT_SWAP_PICK if _swaps.is_picking() else HINT_SWAPS
		_:
			hints.context = HINT_GEAR_TABS if _offered_tabs().size() > 1 else HINT_GEAR


# Back: the swap picker a step, else the item being moved dropped, else the view closed.
func _back() -> void:
	if _tab == Tab.SWAPS and _swaps.is_picking():
		_swaps.get_picker().back()
		return
	if not _carrying.is_empty():
		_drop_carried()
		return
	close()


# Draws unit of seat_run on row: its name, HP and slots, then where an accepted swap sends it.
# Drawing a row again in place keeps its focus.
func _show_row(
		row: UnitGearRow, unit: UnitInstance, seat_run: SeatRun, catalog: EffectCatalog.Index
) -> void:
	row.show_unit(unit, seat_run, catalog, seat_run.fallen.has(unit), _mode == Mode.REGEAR)
	row.set_swap_note(SwapText.unit_note(_session.run, _seat, unit.instance_id))


# The line naming both units of each accepted swap of the seat; hidden with none.
func _show_swap_lines(catalog: EffectCatalog.Index) -> void:
	var swap_lines: PackedStringArray = SwapText.army_lines(_session.run, _seat, catalog)
	_swap_note_label.text = "\n".join(swap_lines)
	_swap_note_label.visible = not swap_lines.is_empty() and _tab == Tab.GEAR


# The first slot when re-gearing, else the first Scrap button, else Close.
func _focus_first() -> void:
	var rows: Array[UnitGearRow] = get_rows()
	if _mode == Mode.REGEAR and not rows.is_empty():
		rows[0].get_slot_button(Loadout.Slot.WEAPON).grab_focus()
		return
	var scraps: Array[Button] = _convoy.get_scrap_buttons()
	(scraps[0] if not scraps.is_empty() else _close_button).grab_focus()


func _pick_up(item_id: String) -> void:
	_carrying = item_id
	var seat_run: SeatRun = _session.run.seat_run(_seat)
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var definition: ItemDefinition = catalog.item(seat_run.items[item_id].definition_id)
	var item_name: String = CombatResultsModel.item_name(definition, item_id)
	var icon: Texture2D = null if definition == null else definition.icon
	# ASSUMPTION: (P24 333) trinkets and Pouch items draw the placeholder mark until art.
	if definition is TrinketDefinition or definition is ConsumableDefinition:
		icon = null
	_convoy.show_convoy(seat_run, catalog, true, true)
	_keep_focus_on(item_id)
	_banner.show_item(item_name, icon)
	_banner.visible = true
	_cancel_move_button.visible = true
	_mark_targets(seat_run, catalog)
	_status_label.text = "Moving %s: choose a unit's slot or the convoy (Back to cancel)." % [
		item_name,
	]


# Redrawing the convoy frees the button that had focus when the item came from there: focus goes
# to item_id's new button, so keys and the pad still have a place to move from.
func _keep_focus_on(item_id: String) -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and focused.is_visible_in_tree():
		return
	for row: ConvoyItemRow in _convoy.get_rows():
		if row.item_id == item_id:
			row.get_item_button().grab_focus()
			return
	_focus_first()


# Each slot marked for the carried item: where it came from ("Put it back"), and each it can go
# to ([method Regear.move_problem] empty) with what a press there does.
func _mark_targets(seat_run: SeatRun, catalog: EffectCatalog.Index) -> void:
	for row: UnitGearRow in get_rows():
		var unit: UnitInstance = seat_run.unit(row.unit_id)
		if unit == null:
			continue
		for slot: Loadout.Slot in UnitGearRow.SLOT_NAMES:
			var button: GearSlotButton = row.get_slot_button(slot)
			var held: String = ItemPlacement.item_in(unit, slot)
			if held == _carrying:
				button.set_target(GearSlotButton.Target.ORIGIN, "Put it back")
				continue
			var problem: String = Regear.move_problem(
					_session.run, _seat, _carrying, row.unit_id, slot, catalog
			)
			if not problem.is_empty():
				button.set_target(GearSlotButton.Target.NONE)
				continue
			button.set_target(GearSlotButton.Target.CAN_GO, _target_words(
					seat_run, held, slot == Loadout.Slot.WEAPON and row.is_showing_default(),
					catalog
			))


# What putting the carried item on a slot holding held does: swap, cover the default, or fill it.
# ASSUMPTION: (P24 325) "Put it here" for an empty slot is drafted; the others are the review's.
func _target_words(
		seat_run: SeatRun, held: String, covers_default: bool, catalog: EffectCatalog.Index
) -> String:
	if not held.is_empty():
		var item: ItemInstance = seat_run.items.get(held, null)
		var definition: ItemDefinition = null if item == null else catalog.item(item.definition_id)
		return "Swap with %s" % [CombatResultsModel.item_name(definition, held)]
	return "Put it here (covers default)" if covers_default else "Put it here"


# Drops the item being moved, unmarking every slot, focus kept where it is.
func _drop_carried() -> void:
	if _carrying.is_empty():
		return
	_carrying = ""
	_banner.visible = false
	_cancel_move_button.visible = false
	_status_label.text = ""
	var seat_run: SeatRun = _session.run.seat_run(_seat)
	_convoy.show_convoy(seat_run, EffectCatalog.index(), _mode == Mode.REGEAR, false)
	for row: UnitGearRow in get_rows():
		for slot: Loadout.Slot in UnitGearRow.SLOT_NAMES:
			row.get_slot_button(slot).set_target(GearSlotButton.Target.NONE)
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused == null or not focused.is_visible_in_tree():
		_focus_first()


# Sends moving the carried item to unit_id's slot (empty: the convoy), or says why not.
func _put_down(unit_id: String, slot: Loadout.Slot) -> void:
	var problem: String = Regear.move_problem(
			_session.run, _seat, _carrying, unit_id, slot, EffectCatalog.index()
	)
	if not problem.is_empty():
		_status_label.text = "Can't move it there: %s." % [problem]
		return
	command_ready.emit(RegearCommand.new(_seat, _carrying, unit_id, slot))


func _on_tab_bar_tab_chosen(tab: int) -> void:
	show_tab(tab as Tab)


func _on_row_slot_pressed(unit_id: String, slot: Loadout.Slot) -> void:
	if _mode != Mode.REGEAR:
		return
	var seat_run: SeatRun = _session.run.seat_run(_seat)
	var unit: UnitInstance = seat_run.unit(unit_id)
	var held: String = ItemPlacement.item_in(unit, slot)
	if _carrying.is_empty():
		var default_id: String = InstanceIdAllocator.default_weapon_id(unit_id)
		var is_default: bool = ItemPlacement.showing_default_of(seat_run, default_id) != null
		if slot == Loadout.Slot.WEAPON and is_default:
			_status_label.text = "Can't pick it up: %s." % [Regear.move_problem(
					_session.run, _seat, default_id, unit_id, slot, EffectCatalog.index()
			)]
			return
		if held.is_empty():
			_status_label.text = "That slot is empty: pick up an item to move first."
			return
		_pick_up(held)
		return
	if held == _carrying:
		_drop_carried()
		return
	_put_down(unit_id, slot)


func _on_convoy_item_pressed(item_id: String) -> void:
	if _mode != Mode.REGEAR:
		return
	if _carrying == item_id:
		_drop_carried()
		return
	_pick_up(item_id)


func _on_convoy_to_convoy_pressed() -> void:
	if not _carrying.is_empty():
		_put_down("", Loadout.Slot.WEAPON)


func _on_convoy_scrap_pressed(item_id: String) -> void:
	command_ready.emit(ScrapItemCommand.new(_seat, item_id))


func _on_swaps_command_ready(command: CampaignCommand) -> void:
	command_ready.emit(command)


func _on_swaps_picking_changed(_is_picking: bool) -> void:
	_show_context()


func _on_team_list_heirlooms_opened() -> void:
	if hints != null and visible:
		hints.context = HINT_TEAM_HEIRLOOMS


func _on_team_list_heirlooms_closed() -> void:
	_show_context()


# Steam reported a name late: each row and the swaps' line again, in place, so focus and an item
# being moved stay; refresh() would drop both. A hidden view draws afresh when it opens.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if not visible or _session == null or _session.run == null:
		return
	var seat_run: SeatRun = _session.run.seat_run(_seat)
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var units: Dictionary[String, UnitInstance] = {}
	for unit: UnitInstance in seat_run.army:
		units[unit.instance_id] = unit
	for unit: UnitInstance in seat_run.fallen:
		units[unit.instance_id] = unit
	for row: UnitGearRow in get_rows():
		if units.has(row.unit_id):
			_show_row(row, units[row.unit_id], seat_run, catalog)
	if not _carrying.is_empty():
		_mark_targets(seat_run, catalog)
	_show_swap_lines(catalog)
