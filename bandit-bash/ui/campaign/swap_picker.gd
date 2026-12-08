# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     swap_picker.gd
# Author:
# Created:  November 23, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name SwapPicker
extends VBoxContainer
## Picks the two units of a swap proposal in the [SwapPanel]: first one of the viewer's own, to go
## to the teammate's map, then one of the teammate's, to come to the viewer's
## ([signal picked]). Lists each seat's living army on the shared [UnitPicker] (sprite, name, HP
## bar); a unit the rules can't swap ([method UnitSwap.unit_problem]: the commander, a unit already
## in an accepted swap) is greyed with why and can't be picked. Back returns a step, then cancels
## ([method back]). Only asks: the panel sends the proposal. A Steam name that arrives late redraws
## the prompt, the list and focus kept. Reads no input action; the view maps Back.

# ============================================================
# STATE MACHINE:
#   OWN     -> PARTNER : a unit of the viewer's picked
#   PARTNER -> OWN     : back()
#   PARTNER -> (done)  : a unit of the teammate's picked; picked is emitted
#   OWN     -> (done)  : back(); cancelled is emitted
# ============================================================

## The viewer chose [param own_unit] to send and [param partner_unit] to receive.
signal picked(own_unit: String, partner_unit: String)

## The viewer backed out before choosing both units.
signal cancelled()

## Which seat's unit is being chosen.
enum Step {
	## One of the viewer's own units.
	OWN = 0,
	## One of the teammate's units.
	PARTNER = 1,
}

## A commander's reason, under its name: it never leaves its own map.
const COMMANDER_REASON: String = "(commander)"  # ASSUMPTION: (P24 329)

## The reason of a unit the rules refuse otherwise: it is in an accepted swap.
const IN_SWAP_REASON: String = "(in a swap)"

var _run: CampaignRunState = null
var _viewer: int = CampaignData.HOST_SEAT
var _partner: int = -1
var _catalog: EffectCatalog.Index = null
var _step: Step = Step.OWN
var _own_unit: String = ""

@onready var _prompt_label: Label = %Prompt
@onready var _picker: UnitPicker = %UnitPicker


# Follows late Steam names while in the tree, so a picker taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	_picker.unit_picked.connect(_on_picker_unit_picked)
	_picker.cancelled.connect(back)


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


## Starts choosing a swap between [param viewer] and [param partner] on [param run], the viewer's
## unit first, focusing the first that can be picked.
func start(
		run: CampaignRunState, viewer: int, partner: int, catalog: EffectCatalog.Index
) -> void:
	_run = run
	_viewer = viewer
	_partner = partner
	_catalog = catalog
	_own_unit = ""
	_show_step(Step.OWN)


## Back one step: from the teammate's units to the viewer's; from the viewer's, cancels.
func back() -> void:
	if _step == Step.PARTNER:
		_own_unit = ""
		_show_step(Step.OWN)
		return
	cancelled.emit()


## The step shown.
func get_step() -> Step:
	return _step


## The teammate the swap is with.
func get_partner() -> int:
	return _partner


## The prompt's text, for tests.
func get_prompt() -> String:
	return _prompt_label.text


## The [UnitPicker] the step lists its units on.
func get_unit_picker() -> UnitPicker:
	return _picker


## Each listed unit's row, in army order, greyed ones included, for tests.
func get_unit_buttons() -> Array[Button]:
	var found: Array[Button] = []
	found.assign(_picker.get_rows())
	return found


## The Back button, for tests.
func get_back_button() -> Button:
	return _picker.get_back_button()


func _show_step(step: Step) -> void:
	_step = step
	var seat: int = _viewer if step == Step.OWN else _partner
	_prompt_label.text = _prompt_text()
	var seat_run: SeatRun = _run.seat_run(seat)
	var entries: Array[UnitPickEntry] = []
	if seat_run != null:
		for unit: UnitInstance in seat_run.army:
			entries.append(_entry_of(unit, seat, seat_run))
	_picker.show_units(entries)
	_picker.focus_first()


# The step's prompt, naming the teammate.
func _prompt_text() -> String:
	var partner_name: String = CampaignLink.seat_name(_partner)
	if _step == Step.OWN:
		return "Choose your unit to send to %s's map." % [partner_name]
	return "Choose %s's unit to come to your map." % [partner_name]


# unit of seat as the picker lists it: its sprite, name, HP and bar, and why the rules refuse it.
func _entry_of(unit: UnitInstance, seat: int, seat_run: SeatRun) -> UnitPickEntry:
	var max_hp: int = unit.stats(_catalog).get_int(CombatValue.Key.HP)
	var hp: int = max_hp if unit.hp == UnitInstance.FULL_HP else unit.hp
	var reason: String = ""
	if unit.instance_id == seat_run.commander_id:
		reason = COMMANDER_REASON
	elif not UnitSwap.unit_problem(_run, seat, unit.instance_id).is_empty():
		reason = IN_SWAP_REASON
	var entry: UnitPickEntry = UnitPickEntry.new(
			unit.instance_id, unit.unit_type_id, RecruitOfferCard.title_of(unit, _catalog),
			"HP %d / %d" % [hp, max_hp], reason
	)
	entry.hp = hp
	entry.max_hp = max_hp
	return entry


func _on_picker_unit_picked(unit_id: String) -> void:
	if _step == Step.OWN:
		_own_unit = unit_id
		_show_step(Step.PARTNER)
		return
	picked.emit(_own_unit, unit_id)


# Steam reported a name late: the prompt only, so the list and its focus stay.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if _partner >= 0:
		_prompt_label.text = _prompt_text()
