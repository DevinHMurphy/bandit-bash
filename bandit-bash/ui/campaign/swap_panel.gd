# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     swap_panel.gd
# Author:
# Created:  November 23, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name SwapPanel
extends VBoxContainer
## The [ArmyView]'s Swaps tab: the viewer's co-op unit swaps, a [SwapRow] card per teammate side
## by side. Propose opens the [SwapPicker] in their place (the viewer's unit, then the
## teammate's); a proposal made to the viewer is accepted or declined; the viewer's own proposal,
## or an accepted swap, is withdrawn. A decline of the viewer's offer, read from the batches
## ([method note_batch]), stays on its card until either seat proposes again; it lives only as long
## as the panel. Only asks: [signal command_ready] goes to the screen, which sends it, calls
## [method refresh] after any batch and [method show_refusal] with a refused one's reason, shown
## on the teammate's card ([method SwapText.refusal]). A Steam name that arrives late redraws.
##
## @tutorial(Unit swaps): docs/design/coop-unit-swaps.md

## The viewer chose a swap command; the screen sends it.
signal command_ready(command: CampaignCommand)

## The picker showed ([param is_picking] true) or gave way to the cards again.
signal picking_changed(is_picking: bool)

const ROW_SCENE: PackedScene = preload("res://ui/campaign/swap_row.tscn")

var _session: CampaignSession = null
var _seat: int = CampaignData.HOST_SEAT
# The teammate of the last command chosen here, named by a refusal of it.
var _acting_partner: int = -1
# The reason of the refusal shown, and its words; both empty while none shows.
var _refusal_reason: String = ""
var _refusal_text: String = ""
# The viewer's offers each teammate declined, by teammate, until either seat proposes again.
var _declined: Dictionary[int, UnitSwap] = {}
# The control under the cards' buttons for keys and pads (the view's Close); null for none.
var _below: Control = null

@onready var _cards: HBoxContainer = %Cards
@onready var _picker: SwapPicker = %SwapPicker


# Follows late Steam names while in the tree, so a panel taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	_picker.visible = false
	_picker.picked.connect(_on_picker_picked)
	_picker.cancelled.connect(_on_picker_cancelled)


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


## Shows every teammate of seat [param seat] in [param session]'s run, the cards (not the picker),
## [param below] under their buttons for keys and pads. Doesn't move focus; [method focus_first]
## does.
func show_swaps(session: CampaignSession, seat: int, below: Control = null) -> void:
	_session = session
	_seat = seat
	_below = below
	_acting_partner = -1
	_clear_refusal()
	_show_cards()
	refresh()


## Shows the run as it is now, keeping focus on the same card. While the picker shows it stays as
## it is, so a choice made against what it showed is sent and refused with its reason.
func refresh() -> void:
	if _session == null or _session.run == null:
		return
	var focused: int = _focused_card()
	for child: Node in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	for partner: int in _session.run.seat_numbers():
		if partner == _seat:
			continue
		var row: SwapRow = ROW_SCENE.instantiate()
		_cards.add_child(row)
		row.show_swap(_session.run, _seat, partner, catalog, _declined_with(partner))
		row.propose_pressed.connect(_on_row_propose_pressed)
		row.answer_pressed.connect(_on_row_answer_pressed)
		row.withdraw_pressed.connect(_on_row_withdraw_pressed)
	_show_refusal_text()
	_link_buttons()
	if focused >= 0 and not _picker.visible:
		_focus_card(focused)


## Reads [param batch] for seat [param seat]: a teammate declining the seat's offer is remembered
## for its card; a proposal between the pair, either way, forgets it. Call with every batch, shown
## or not, so a decline that arrives while the view is closed still shows when it opens.
func note_batch(batch: CampaignBatch, seat: int) -> void:
	for fact: CampaignFact in batch.facts:
		if fact.kind == CampaignFact.Kind.SWAP_PROPOSED:
			if fact.seat == seat:
				_declined.erase(fact.amount)
			elif fact.amount == seat:
				_declined.erase(fact.seat)
		var is_declined: bool = (
				fact.kind == CampaignFact.Kind.SWAP_ENDED
				and fact.definition_id == UnitSwap.END_DECLINED and fact.seat == seat
		)
		if is_declined:
			_declined[fact.amount] = UnitSwap.new(
					fact.seat, fact.actor_id, fact.amount, fact.target_id
			)


## Shows the refusal of the last command chosen here, its [param reason] as [CampaignLink] names
## seats, on that teammate's card with the teammate and units named.
func show_refusal(reason: String) -> void:
	if _session == null or _session.run == null:
		return
	_refusal_reason = reason
	_refusal_text = SwapText.refusal(
			reason, _session.run, _seat, _acting_partner, EffectCatalog.index()
	)
	_show_refusal_text()


## Focuses the first card's first button, else [code]below[/code]; returns whether one took it.
func focus_first() -> bool:
	if _picker.visible:
		return _picker.get_unit_picker().focus_first()
	return _focus_card(0)


## Whether the picker shows in place of the cards.
func is_picking() -> bool:
	return _picker.visible


## Leaves the picker, back to the cards, as its Back does from the first step.
func cancel_picking() -> void:
	if _picker.visible:
		_on_picker_cancelled()


## Each teammate's card, in seat order, for tests.
func get_rows() -> Array[SwapRow]:
	var found: Array[SwapRow] = []
	for child: Node in _cards.get_children():
		if child is SwapRow and not child.is_queued_for_deletion():
			found.append(child as SwapRow)
	return found


## The card of teammate [param partner]; null when there is none.
func get_row(partner: int) -> SwapRow:
	for row: SwapRow in get_rows():
		if row.partner == partner:
			return row
	return null


## The picker, for the view and tests.
func get_picker() -> SwapPicker:
	return _picker


## The refusal shown, empty for none, for tests.
func get_status_text() -> String:
	return _refusal_text


# The viewer's offer partner declined, remembered; null for none.
func _declined_with(partner: int) -> UnitSwap:
	return _declined[partner] if _declined.has(partner) else null


# The refusal, if one shows, on the acting teammate's card.
func _show_refusal_text() -> void:
	var row: SwapRow = get_row(_acting_partner)
	if row != null and not _refusal_text.is_empty():
		row.show_problem(_refusal_text)


func _clear_refusal() -> void:
	_refusal_reason = ""
	_refusal_text = ""


# The cards, not the picker.
func _show_cards() -> void:
	var was_picking: bool = _picker.visible
	_picker.visible = false
	_cards.visible = true
	if was_picking:
		picking_changed.emit(false)


# Gives focus to card index's first button (the last card's when past the end), else below.
func _focus_card(index: int) -> bool:
	var rows: Array[SwapRow] = get_rows()
	if rows.is_empty():
		if is_instance_valid(_below) and _below.is_visible_in_tree():
			_below.grab_focus()
			return true
		return false
	rows[clampi(index, 0, rows.size() - 1)].get_buttons()[0].grab_focus()
	return true


# The index of the card holding the focus; -1 for none.
func _focused_card() -> int:
	var rows: Array[SwapRow] = get_rows()
	for i: int in rows.size():
		for button: Button in rows[i].get_buttons():
			if button.has_focus():
				return i
	return -1


# Every card's buttons as one line, left to right across the cards, the ends stopping; down from
# any goes below, up stays. Below's up comes back to the first card's first button.
func _link_buttons() -> void:
	var line: Array[Button] = []
	for row: SwapRow in get_rows():
		line.append_array(row.get_buttons())
	for i: int in line.size():
		var button: Button = line[i]
		var self_path: NodePath = button.get_path_to(button)
		button.focus_neighbor_left = button.get_path_to(line[maxi(i - 1, 0)])
		button.focus_neighbor_right = button.get_path_to(line[mini(i + 1, line.size() - 1)])
		button.focus_neighbor_top = self_path
		button.focus_neighbor_bottom = (
				button.get_path_to(_below) if is_instance_valid(_below) else self_path
		)
		button.focus_previous = button.focus_neighbor_left
		button.focus_next = button.focus_neighbor_right
	if is_instance_valid(_below) and not line.is_empty():
		_below.focus_neighbor_top = _below.get_path_to(line[0])


func _on_row_propose_pressed(partner: int) -> void:
	_acting_partner = partner
	_clear_refusal()
	_cards.visible = false
	_picker.visible = true
	_picker.start(_session.run, _seat, partner, EffectCatalog.index())
	picking_changed.emit(true)


func _on_row_answer_pressed(
		partner: int, accepts: bool, partner_unit: String, own_unit: String
) -> void:
	_acting_partner = partner
	_clear_refusal()
	command_ready.emit(AnswerSwapCommand.new(_seat, partner, accepts, partner_unit, own_unit))


func _on_row_withdraw_pressed(partner: int) -> void:
	_acting_partner = partner
	_clear_refusal()
	command_ready.emit(WithdrawSwapCommand.new(_seat, partner))


func _on_picker_picked(own_unit: String, partner_unit: String) -> void:
	var partner: int = _picker.get_partner()
	_show_cards()
	refresh()
	_focus_card(get_rows().find(get_row(partner)))
	command_ready.emit(ProposeSwapCommand.new(_seat, own_unit, partner, partner_unit))


func _on_picker_cancelled() -> void:
	var partner: int = _picker.get_partner()
	_show_cards()
	refresh()
	_focus_card(get_rows().find(get_row(partner)))


# Steam reported a name late: each card in place, from the run as last refreshed, so the cards,
# their buttons and the focus stay; and a refusal still shown.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if not is_visible_in_tree() or _session == null or _session.run == null:
		return
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	for row: SwapRow in get_rows():
		row.show_swap(_session.run, _seat, row.partner, catalog, _declined_with(row.partner))
	if not _refusal_reason.is_empty():
		_refusal_text = SwapText.refusal(
				_refusal_reason, _session.run, _seat, _acting_partner, catalog
		)
	_show_refusal_text()
