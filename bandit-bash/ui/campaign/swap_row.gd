# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     swap_row.gd
# Author:
# Created:  November 23, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name SwapRow
extends PanelContainer
## One teammate's card in the [SwapPanel], edged in their seat's colour: their name and a
## [SwapStateChip], the two units between them as [SwapUnitChip]s named by owner ("Your Militia",
## "Player 3's Fighter"), a line, and the buttons that state allows. No swap: Propose, under the
## game's line ([method SwapText.row_summary]). Declined (the viewer's last offer, remembered by
## the panel): "‹Player› declined your offer." and Propose another. The viewer's open proposal, or
## an accepted swap: Withdraw. The teammate's proposal to the viewer: Accept and Decline. A
## refusal of the viewer's last command shows on the line in the danger colour. Only asks: the
## panel builds and sends the commands. Reads no input action; the panel links the buttons.

## The viewer pressed Propose (or Propose another) for a swap with [param partner].
signal propose_pressed(partner: int)

## The viewer answered [param partner]'s proposal as shown: [param accepts] true accepts it;
## [param partner_unit] and [param own_unit] are the units the row showed, which the answer names.
signal answer_pressed(partner: int, accepts: bool, partner_unit: String, own_unit: String)

## The viewer pressed Withdraw on the proposal or swap with [param partner].
signal withdraw_pressed(partner: int)

## The line of a declined card: [code]%s[/code] the teammate's name.
const DECLINED_FORMAT: String = "%s declined your offer."

## Where the viewer's unit goes once agreed, after its name on its chip.
const GOES_THEIRS: String = " → their map"

## Where the teammate's unit goes once agreed, after its name on its chip.
const GOES_YOURS: String = " → yours"

## The seat edge's width at the card's left.[br]
## [b]Units:[/b] base units. [b]0:[/b] no edge.
@export_range(0, 8, 1) var edge_width: int = 4

## The teammate shown; -1 before [method show_swap].
var partner: int = -1

var _status: SwapText.PairStatus = SwapText.PairStatus.NONE
var _is_declined: bool = false
# The proposal's units as shown, the teammate's then the viewer's; empty with none to answer.
var _shown_units: PackedStringArray = []

@onready var _name_label: Label = %SeatName
@onready var _state_chip: SwapStateChip = %StateChip
@onready var _units: HBoxContainer = %Units
@onready var _own_chip: SwapUnitChip = %OwnChip
@onready var _partner_chip: SwapUnitChip = %PartnerChip
@onready var _summary_label: Label = %Summary
@onready var _propose_button: Button = %ProposeButton
@onready var _accept_button: Button = %AcceptButton
@onready var _decline_button: Button = %DeclineButton
@onready var _withdraw_button: Button = %WithdrawButton


func _ready() -> void:
	_propose_button.pressed.connect(_on_propose_button_pressed)
	_accept_button.pressed.connect(_on_answer.bind(true))
	_decline_button.pressed.connect(_on_answer.bind(false))
	_withdraw_button.pressed.connect(_on_withdraw_button_pressed)


## Shows what [param viewer] and [param teammate] have between them on [param run], its units
## named through [param catalog]. [param declined]: the viewer's last offer to the teammate, which
## they declined; shown while nothing else is between them. Null: none.
func show_swap(
		run: CampaignRunState,
		viewer: int,
		teammate: int,
		catalog: EffectCatalog.Index,
		declined: UnitSwap = null
) -> void:
	partner = teammate
	_status = SwapText.status_of(run, viewer, teammate)
	_is_declined = _status == SwapText.PairStatus.NONE and declined != null
	_shown_units = []
	var seat_name: String = CampaignLink.seat_name(teammate)
	_name_label.text = seat_name
	_apply_look(teammate)
	var swap: UnitSwap = UnitSwap.between(run, viewer, teammate)
	if _status == SwapText.PairStatus.PROPOSED_TO_VIEWER:
		_shown_units = [swap.unit_a, swap.unit_b]
	if _is_declined:
		swap = declined
	_show_units(run, viewer, teammate, swap, catalog)
	_summary_label.theme_type_variation = &"MutedLabel"
	_summary_label.remove_theme_color_override(&"font_color")
	_summary_label.text = (
			DECLINED_FORMAT % [seat_name] if _is_declined
			else SwapText.row_summary(run, viewer, teammate, catalog)  # ASSUMPTION: (P24 327)
	)
	_state_chip.show_state(_chip_state())
	_propose_button.text = "Propose another" if _is_declined else "Propose"
	_propose_button.visible = _status == SwapText.PairStatus.NONE
	_accept_button.visible = _status == SwapText.PairStatus.PROPOSED_TO_VIEWER
	_decline_button.visible = _accept_button.visible
	_withdraw_button.visible = (
			_status == SwapText.PairStatus.PROPOSED_BY_VIEWER
			or _status == SwapText.PairStatus.ACCEPTED
	)


## Shows [param problem] (a refusal of the viewer's last command with this teammate) on the line,
## in the danger colour, until the card is shown again.
func show_problem(problem: String) -> void:
	# ASSUMPTION: (P24 331) on the card that was acted on, in the danger colour.
	_summary_label.text = problem
	_summary_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.DANGER_TEXT))


## What the row shows.
func get_status() -> SwapText.PairStatus:
	return _status


## Whether the card shows the viewer's last offer, declined.
func is_declined() -> bool:
	return _is_declined


## The state chip's state.
func get_chip_state() -> SwapStateChip.State:
	return _state_chip.get_state()


## The unit chips' words, the viewer's then the teammate's; empty while no units show.
func get_unit_words() -> PackedStringArray:
	if not _units.visible:
		return PackedStringArray()
	return PackedStringArray([_own_chip.get_words(), _partner_chip.get_words()])


## The buttons shown, left to right, for the panel's focus and for tests.
func get_buttons() -> Array[Button]:
	var shown: Array[Button] = []
	for button: Button in [_propose_button, _accept_button, _decline_button, _withdraw_button]:
		if button.visible:
			shown.append(button)
	return shown


## The line's text: the game's summary, the decline, or a refusal, for tests.
func get_summary() -> String:
	return _summary_label.text


## The Propose button (Propose another once declined), for tests.
func get_propose_button() -> Button:
	return _propose_button


## The Accept button, for tests.
func get_accept_button() -> Button:
	return _accept_button


## The Decline button, for tests.
func get_decline_button() -> Button:
	return _decline_button


## The Withdraw button, for tests.
func get_withdraw_button() -> Button:
	return _withdraw_button


# The chip the shown state takes.
func _chip_state() -> SwapStateChip.State:
	if _is_declined:
		return SwapStateChip.State.DECLINED
	match _status:
		SwapText.PairStatus.PROPOSED_BY_VIEWER:
			return SwapStateChip.State.SENT
		SwapText.PairStatus.PROPOSED_TO_VIEWER:
			return SwapStateChip.State.OFFERED
		SwapText.PairStatus.ACCEPTED:
			return SwapStateChip.State.SWAPPED
	return SwapStateChip.State.NONE


# The two units of swap (null: none, the chips hide), the viewer's first, named by owner: "Your
# Militia", "Player 3's Fighter"; agreed, each with where it goes.
func _show_units(
		run: CampaignRunState,
		viewer: int,
		teammate: int,
		swap: UnitSwap,
		catalog: EffectCatalog.Index
) -> void:
	_units.visible = swap != null
	if swap == null:
		return
	var own_id: String = swap.unit_a if swap.seat_a == viewer else swap.unit_b
	var their_id: String = swap.unit_b if swap.seat_a == viewer else swap.unit_a
	var own_words: String = "Your %s" % [SwapText.unit_title(run, viewer, own_id, catalog)]
	var their_words: String = SwapText.unit_label(run, teammate, their_id, viewer, catalog)
	if _status == SwapText.PairStatus.ACCEPTED:
		own_words += GOES_THEIRS
		their_words += GOES_YOURS
	_own_chip.show_unit(_type_of(run, viewer, own_id), own_words, viewer)
	_partner_chip.show_unit(_type_of(run, teammate, their_id), their_words, teammate)


# The card's panel edged in seat's colour, its name in the seat's text colour.
func _apply_look(seat: int) -> void:
	var box: StyleBoxFlat = SeatEdge.box(
			get_theme_stylebox(&"panel", &"RowPanel"), UiTokens.color(UiTokens.PANEL),
			UiTokens.seat_color(seat), edge_width
	)
	add_theme_stylebox_override(&"panel", box)
	_name_label.add_theme_color_override(&"font_color", UiTokens.seat_text_color(seat))


func _on_propose_button_pressed() -> void:
	propose_pressed.emit(partner)


func _on_answer(accepts: bool) -> void:
	if _shown_units.size() != 2:
		return
	answer_pressed.emit(partner, accepts, _shown_units[0], _shown_units[1])


func _on_withdraw_button_pressed() -> void:
	withdraw_pressed.emit(partner)


# The unit type of seat's unit unit_id, for its sprite; empty when the seat no longer holds it.
static func _type_of(run: CampaignRunState, seat: int, unit_id: String) -> String:
	var seat_run: SeatRun = run.seat_run(seat)
	var unit: UnitInstance = null if seat_run == null else seat_run.unit(unit_id)
	return "" if unit == null else unit.unit_type_id
