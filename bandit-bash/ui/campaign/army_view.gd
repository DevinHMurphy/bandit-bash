# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     army_view.gd
# Author:
# Created:  November 19, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name ArmyView
extends Control
## The army and its convoy, over the screen that opened it: the army's size against its max
## ([method RunOperations.max_army_size], so Muster Roll shows), a [UnitGearRow] per unit and the
## [ConvoyPanel]. Gear changes only where it is gained and when re-gearing at a Camp; elsewhere
## the army can only be viewed and items scrapped (game-vision.md, Inventory): [enum Mode].
##
## Re-gearing is pick up, then put down: a filled slot or convoy item, then a living unit's slot
## or the convoy ([RegearCommand]); a move [Regear] refuses says why, as does picking up a default
## (a weapon put on it covers it). Scrapping is one press. It only asks: [signal command_ready]
## goes to the screen, which sends it and calls [method refresh] or [method show_problem]. In
## co-op its Team button ([member offers_team]) asks for the [TeamPanel], its Swaps button
## ([member offers_swaps]) for the [SwapPanel]; accepted swaps show on their units' rows and in a
## line naming both units ([SwapText]), redrawn in place when a Steam name arrives late.

# ============================================================
# INPUT MAP SETUP:
#   "ui_cancel" -> Esc; pad B [Circle], Menu [Options]   (read in _input while shown: drops the
#                  item being moved, else closes; taken first, so the pause menu doesn't open.
#                  A team panel over it, later in the tree, takes it before the view)
#   "ui_left" / "ui_right" / "ui_up" / "ui_down" / "ui_accept"  (not read here: the GUI moves
#                  focus between the slots, convoy items, Scrap buttons, Team and Swaps by their
#                  layout, and presses the focused one)
#   Mouse: clicks on the slots, convoy items, Scrap buttons, Team, Swaps and Close.
# ============================================================

## The player chose a change; the screen sends it.
signal command_ready(command: CampaignCommand)

## The view closed.
signal closed()

## The player pressed Team: the screen opens its [TeamPanel] over the view.
signal team_requested()

## The player pressed Swaps: the screen opens its [SwapPanel] over the view.
signal swaps_requested()

## What the view allows.
enum Mode {
	## View the army and scrap convoy items: anywhere on the campaign map.
	VIEW,
	## Also move items between units and the convoy: at a Camp only.
	REGEAR,
}

const ROW_SCENE: PackedScene = preload("res://ui/campaign/unit_gear_row.tscn")

## How dark the backdrop over the screen is.[br]
## [b]0.0:[/b] no dimming; [b]1.0:[/b] the screen hidden. 0.6 matches the [PlacementPanel]'s.
@export_range(0.0, 1.0, 0.05) var backdrop_alpha: float = 0.6

## Whether the view shows a Team button in a co-op run, for a screen with no Team button of its
## own (the campaign map, whose focus stays on its nodes).[br]
## [b]Off:[/b] never shown; solo never shows it either way.
@export var offers_team: bool = false

## Whether the view shows a Swaps button in a co-op run: only where swaps are agreed, the
## campaign map.[br]
## [b]Off:[/b] never shown; solo never shows it either way.
@export var offers_swaps: bool = false

var _mode: Mode = Mode.VIEW
var _session: CampaignSession = null
var _seat: int = 0
# The item picked up to move; empty while none is.
var _carrying: String = ""

@onready var _backdrop: ColorRect = %Backdrop
@onready var _title_label: Label = %Title
@onready var _size_label: Label = %ArmySize
@onready var _note_label: Label = %Note
@onready var _rows: VBoxContainer = %Rows
@onready var _convoy: ConvoyPanel = %ConvoyPanel
@onready var _status_label: Label = %Status
@onready var _close_button: Button = %CloseButton
@onready var _team_button: Button = %TeamButton
@onready var _swaps_button: Button = %SwapsButton
@onready var _team_buttons: HBoxContainer = %TeamButtons
@onready var _swap_note_label: Label = %SwapNote


# Follows late Steam names while in the tree, so a view taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	visible = false
	_team_button.visible = false
	_swaps_button.visible = false
	_team_buttons.visible = false
	_swap_note_label.visible = false
	_backdrop.color = UiTokens.with_alpha(UiTokens.BG, backdrop_alpha)
	_convoy.item_pressed.connect(_on_convoy_item_pressed)
	_convoy.scrap_pressed.connect(_on_convoy_scrap_pressed)
	_convoy.to_convoy_pressed.connect(_on_convoy_to_convoy_pressed)
	_close_button.pressed.connect(close)
	_team_button.pressed.connect(_on_team_button_pressed)
	_swaps_button.pressed.connect(_on_swaps_button_pressed)


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if not _carrying.is_empty():
		_carrying = ""
		refresh()
		return
	close()


## Opens over the screen for seat [param seat] of [param session]'s run, in [param mode].
func open(session: CampaignSession, seat: int, mode: Mode) -> void:
	_session = session
	_seat = seat
	_mode = mode
	_carrying = ""
	_status_label.text = ""
	_title_label.text = "Re-gear the army" if mode == Mode.REGEAR else "Army"
	_note_label.text = (
			"Pick an item up, then choose where it goes. Scrap convoy items for gold."
			if mode == Mode.REGEAR
			else "Gear changes at a Camp. Convoy items can be scrapped here for gold."
	)
	var is_coop: bool = session != null and session.seats.size() > 1
	_team_button.visible = offers_team and is_coop
	_swaps_button.visible = offers_swaps and is_coop
	_team_buttons.visible = _team_button.visible or _swaps_button.visible
	visible = true
	refresh()


## Shows the run as saved again, dropping any item being moved, and focuses the first choice. A
## unit in an accepted swap says where it goes, and a line names both units.
func refresh() -> void:
	if _session == null or _session.run == null:
		return
	_carrying = ""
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
	_convoy.show_convoy(seat_run, catalog, can_move, not _carrying.is_empty())
	_focus_first()


## Hides the view and reports [signal closed].
func close() -> void:
	if not visible:
		return
	visible = false
	_carrying = ""
	closed.emit()


## Shows [param problem] on the status line, such as a rejection's reason.
func show_problem(problem: String) -> void:
	_status_label.text = problem


## The mode it opened in.
func get_mode() -> Mode:
	return _mode


## The item being moved; empty when none is.
func get_carrying() -> String:
	return _carrying


## Each unit's row, living then (re-gearing) fallen, for tests.
func get_rows() -> Array[UnitGearRow]:
	var found: Array[UnitGearRow] = []
	for child: Node in _rows.get_children():
		if child is UnitGearRow and not child.is_queued_for_deletion():
			found.append(child as UnitGearRow)
	return found


## The convoy panel, for tests.
func get_convoy_panel() -> ConvoyPanel:
	return _convoy


## The Close button, for tests.
func get_close_button() -> Button:
	return _close_button


## The Team button, shown in co-op with [member offers_team], for tests.
func get_team_button() -> Button:
	return _team_button


## The Swaps button, shown in co-op with [member offers_swaps], for tests.
func get_swaps_button() -> Button:
	return _swaps_button


## The accepted swaps' line, empty with none, for tests.
func get_swap_note_text() -> String:
	return _swap_note_label.text


## The status line's text, for tests.
func get_status_text() -> String:
	return _status_label.text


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
	_swap_note_label.visible = not swap_lines.is_empty()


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
	var item: ItemInstance = seat_run.items[item_id]
	_convoy.show_convoy(seat_run, EffectCatalog.index(), true, true)
	_status_label.text = "Moving %s: choose a unit's slot or the convoy (Back to cancel)." % [
		CombatResultsModel.item_name(EffectCatalog.index().item(item.definition_id), item_id),
	]


# Sends moving the carried item to unit_id's slot (empty: the convoy), or says why not.
func _put_down(unit_id: String, slot: Loadout.Slot) -> void:
	var problem: String = Regear.move_problem(
			_session.run, _seat, _carrying, unit_id, slot, EffectCatalog.index()
	)
	if not problem.is_empty():
		_status_label.text = "Can't move it there: %s." % [problem]
		return
	command_ready.emit(RegearCommand.new(_seat, _carrying, unit_id, slot))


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
		_carrying = ""
		refresh()
		return
	_put_down(unit_id, slot)


func _on_convoy_item_pressed(item_id: String) -> void:
	if _mode != Mode.REGEAR:
		return
	if _carrying == item_id:
		_carrying = ""
		refresh()
		return
	_pick_up(item_id)


func _on_convoy_to_convoy_pressed() -> void:
	if not _carrying.is_empty():
		_put_down("", Loadout.Slot.WEAPON)


func _on_convoy_scrap_pressed(item_id: String) -> void:
	command_ready.emit(ScrapItemCommand.new(_seat, item_id))


func _on_team_button_pressed() -> void:
	team_requested.emit()


func _on_swaps_button_pressed() -> void:
	swaps_requested.emit()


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
	_show_swap_lines(catalog)
