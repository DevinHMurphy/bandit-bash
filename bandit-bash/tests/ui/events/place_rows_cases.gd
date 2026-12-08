# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     place_rows_cases.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The event's placement step as the EventPlace board draws it, and the right column's kicker, on
## a new run in memory with its event open: a new weapon's choices are picker rows, each unit's
## sprite, name and Weapon slot (a unit that can't use it greyed, saying why), then the convoy's
## room and the scrap gold, Back last; a Pouch item's rows read each unit's Pouch, the full one
## naming what it holds and previewing the swap; the "Unknown · Event" kicker shows over the
## cards and hides once one is chosen.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/events"

const Fixture = preload("res://tests/ui/events/event_screen_fixture.gd")

# The Pouch item granted onto a full Pouch, and the unit type holding one (stage_pouches).
const POUCH_ITEM: String = "potion"
const POUCH_HOLDER: String = "hakkapel"

var _check: Callable
var _fx: Fixture = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the panels are added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_fx = Fixture.new(root)


func run() -> void:
	_ok("the fixture's catalog and rules load", _fx.base.is_ready())
	if not _fx.base.is_ready():
		return
	_test_weapon_rows()
	_test_pouch_rows()
	_test_kicker()


# Take the Prize: one row per living unit in army order, then Convoy, Scrap it and Back.
func _test_weapon_rows() -> void:
	var made: CampaignSession = _fx.session_with(Fixture.trials())
	var seat_run: SeatRun = made.run.seat_run(0)
	var panel: EventPanel = _fx.open_panel(made)
	panel.get_cards()[Fixture.PRIZE].pressed.emit()
	_fx.lay_out(panel)
	var placement: PlacementPanel = panel.get_placement_panel()
	var choices: Array[Button] = placement.get_choice_buttons()
	var problems: PackedStringArray = []
	var army: Array[UnitInstance] = seat_run.army
	if choices.size() != army.size() + 3:
		problems.append("%d choices for %d units" % [choices.size(), army.size()])
	var prize: ItemDefinition = _prize_definition(made, seat_run)
	for index: int in mini(army.size(), choices.size()):
		var unit: UnitInstance = army[index]
		var row: UnitPickRow = choices[index] as UnitPickRow
		var problem: String = "" if prize == null else ItemPlacement.equip_problem(
				seat_run, unit.instance_id, prize, _fx.base.catalog
		)
		var sprite: TextureRect = null if row == null else row.get_node(^"%Sprite") as TextureRect
		if row == null or row.entry == null:
			problems.append("choice %d isn't a unit row" % [index])
		elif (
				row.entry.id != unit.instance_id
				or row.entry.unit_type_id != unit.unit_type_id
				or row.entry.title != _name_of(made, seat_run, unit)
				or not row.entry.detail.begins_with("Weapon: ")
				or row.disabled == problem.is_empty()
				or row.entry.reason != ("" if problem.is_empty() else PlacementPanel.CANT_USE)
				or sprite == null or sprite.texture == null
		):
			problems.append("row %d: %s" % [index, row.get_row_text().replace("\n", " · ")])
	var tail: PackedStringArray = []
	for choice: Button in choices.slice(army.size()):
		tail.append(PlacementPanel.choice_text(choice))
	var capacity: int = ItemPlacement.convoy_capacity(seat_run, _fx.base.catalog)
	var room: String = PlacementPanel.CONVOY_ROOM % [
		seat_run.convoy.size(), capacity, capacity - seat_run.convoy.size(),
	]
	var gold: int = ItemPlacement.scrap_value(prize, seat_run, _fx.base.catalog)
	var expected: PackedStringArray = [
		"%s · %s" % [PlacementPanel.CONVOY_ROW, room],
		"%s · %s" % [PlacementPanel.SCRAP_ROW, PlacementPanel.SCRAP_DETAIL % [gold]],
		"Back",
	]
	if tail != expected:
		problems.append("then %s, expected %s" % [tail, expected])
	_ok("place: a weapon's rows: each unit's sprite and Weapon slot, the convoy, scrap, Back", (
			panel.get_step() == EventPanel.Step.PLACEMENT and problems.is_empty()
	), "; ".join(problems))
	_fx.close_panel(panel)


# A Potion gained while the Hakkapel's Pouch holds one: every row reads its Pouch; the holder's
# names what it holds and previews the swap, the others read empty.
func _test_pouch_rows() -> void:
	var grant: ItemGrantOutcome = ItemGrantOutcome.new()
	grant.item_id = POUCH_ITEM
	var made: CampaignSession = _fx.session_with(_fx.base.event_of([grant]))
	_fx.base.stage_pouches(made)
	var seat_run: SeatRun = made.run.seat_run(0)
	var holder: UnitInstance = _fx.base.unit_of_type(seat_run, POUCH_HOLDER)
	var panel: EventPanel = _fx.open_panel(made)
	panel.get_cards()[0].pressed.emit()
	_fx.lay_out(panel)
	var problems: PackedStringArray = []
	for choice: Button in panel.get_placement_panel().get_choice_buttons():
		var row: UnitPickRow = choice as UnitPickRow
		if row == null or row.entry == null or row.entry.unit_type_id.is_empty():
			continue
		var unit: UnitInstance = seat_run.unit(row.entry.id)
		var held: String = "" if unit == null else unit.pouch_id
		var want: String = PlacementPanel.SLOT_LINE % [
			"Pouch",
			PlacementPanel.EMPTY_SLOT if held.is_empty() else _item_name(seat_run, held),
		]
		var swaps: bool = row.entry.preview.begins_with("Replaces ")
		if row.entry.detail != want or swaps == held.is_empty():
			problems.append("%s: '%s', preview '%s'" % [
				row.entry.title, row.entry.detail, row.entry.preview,
			])
	_ok("place: a Pouch item's rows read each Pouch; the full one previews the swap", (
			holder != null and not holder.pouch_id.is_empty() and problems.is_empty()
	), "; ".join(problems))
	_fx.close_panel(panel)


# The kicker over the right column shows with the option cards and hides on the next step.
func _test_kicker() -> void:
	var made: CampaignSession = _fx.session_with(Fixture.trials())
	var panel: EventPanel = _fx.open_panel(made)
	var kicker: Label = panel.get_node(^"%Kicker") as Label
	var on_cards: bool = kicker.is_visible_in_tree()
	panel.get_cards()[Fixture.PRIZE].pressed.emit()
	var on_placement: bool = kicker.is_visible_in_tree()
	_ok("kicker: \"Unknown · Event\" shows over the cards, in capitals, and hides after", (
			on_cards and not on_placement and kicker.text == "Unknown · Event"
			and kicker.uppercase
	), "%s then %s; '%s'" % [on_cards, on_placement, kicker.text])
	_fx.close_panel(panel)


# The definition of the weapon Take the Prize grants seat_run, rolled with the event.
func _prize_definition(made: CampaignSession, seat_run: SeatRun) -> ItemDefinition:
	var rolls: EventRolls = made.run.events.seat_event(seat_run.seat).rolls_of(Fixture.PRIZE)
	return null if rolls == null else _fx.base.catalog.item(rolls.pick(0))


func _name_of(made: CampaignSession, seat_run: SeatRun, unit: UnitInstance) -> String:
	return CombatResultsModel.unit_name(made.ids, seat_run, unit.instance_id, _fx.base.catalog)


func _item_name(seat_run: SeatRun, item_id: String) -> String:
	var item: ItemInstance = seat_run.items.get(item_id, null)
	var definition: ItemDefinition = (
			null if item == null else _fx.base.catalog.item(item.definition_id)
	)
	return CombatResultsModel.item_name(definition, item_id)


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call("events %s" % [case_name], passed, detail)
