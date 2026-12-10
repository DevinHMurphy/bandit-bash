# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     placement_panel.gd
# Author:
# Created:  November 14, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name PlacementPanel
extends Control
## Where a newly gained item goes, asked over the screen ([enum Step]): equip it on a living unit
## that can use it, send it to the convoy, or scrap it; then, as needed, what happens to the item
## it displaces, and which convoy item to scrap to make room (unit-roster.md's hand-over: gear a
## unit can't use is greyed out). A weapon equipped onto a default covers it, displacing nothing.
##
## It builds one [ItemPlacement] by [ItemPlacement]'s own rules and emits
## [signal placement_chosen]; the screen sends the command, which checks it again. Each step lists
## its choices as one column of buttons, so a pad moves up and down within it; as a modal, its
## dimmed backdrop takes every click outside it ([member is_inline]). Each choice shows the unit's
## item in that slot and the scrap gold, with the icon of any held item it names. With
## [member shows_rows] the first step's choices are picker rows ([UnitPickRow]): each unit's sprite
## and slot, then the convoy and scrap, in that order; a weapon's unit row previews at its right
## the numbers equipping it changes, as [WeaponCompareModel] computes them.

# ============================================================
# INPUT MAP SETUP:
#   "ui_cancel" -> Esc; pad B [Circle] (read in _input while shown: steps back
#                  one step, or closes from the first; taken first, so the pause menu doesn't
#                  open over the panel)
#   "ui_up" / "ui_down" / "ui_accept"                     (not read here: the GUI moves focus
#                  within the column and presses the focused choice, by key, d-pad, stick or A
#                  [Cross]); left and right stay put
#   Mouse: a click on a choice presses it; Back steps back as ui_cancel does.
# ============================================================

## The player settled where the item goes.
signal placement_chosen(placement: ItemPlacement)

## The player backed out of the first step: nothing is taken.
signal cancelled()

# --- Placement step (meaningful only while the panel is shown, after open()) ---------------
# DESTINATION:  equip on a unit (greyed out when it can't use the item), the convoy, or scrap.
#               Back closes the panel (cancelled).
# DISPLACED:    only after equipping into a full slot (never onto a default): the item there goes
#               to the convoy or is scrapped. Back returns to DESTINATION.
# CONVOY_SCRAP: only when an item must enter a full convoy (the new one, or a displaced one kept):
#               one convoy item to scrap. Back returns to the step that led here.
# Any step ends by emitting placement_chosen once nothing more is needed; the panel stays shown
# until the screen closes it, so a rejection can be shown on it (show_problem). ui_cancel acts as
# Back in every step.
## Which question the panel asks.
enum Step {
	## Where the item goes.
	DESTINATION = 0,
	## What happens to the item the new one displaces.
	DISPLACED = 1,
	## Which convoy item is scrapped to make room.
	CONVOY_SCRAP = 2,
}

## The picker row each choice is with [member shows_rows].
const ROW_SCENE: PackedScene = preload("res://ui/campaign/pickers/unit_pick_row.tscn")

## A row's least width, so a unit's name, slot line and preview fit on one line.[br]
## [b]Units:[/b] base units.
const ROW_WIDTH: float = 460.0

## Why a unit can't take the item: under its name on a row, in brackets on a line.
const CANT_USE: String = "can't use it"

# ASSUMPTION: (P24 288) the rows' words, from the EventPlace board where it has them.
## A unit row's line: its slot ("Pouch"), then what it holds or [constant EMPTY_SLOT].
const SLOT_LINE: String = "%s: %s"

## What an empty slot holds on a unit row.
const EMPTY_SLOT: String = "empty"

## A unit's showing default weapon on its row's line.
const DEFAULT_SLOT: String = "%s (default)"

## A unit row's preview of what equipping replaces, shown while it holds focus.
const REPLACES_PREVIEW: String = "Replaces %s"

## A unit row's preview when the item covers its default, shown while it holds focus.
const COVERS_PREVIEW: String = "Covers its default %s"

# ASSUMPTION: (P24 630) a weapon's preview words: each changed row as "Damage 7 → 9", joined.
## One changed number on a unit row's weapon preview: the [WeaponCompare] row's label, before, after.
## No-break spaces keep a change on one line, so a long preview wraps only between changes.
const STAT_CHANGE: String = "%s %s → %s"

## Between the changed numbers of a unit row's weapon preview.
const STAT_SEPARATOR: String = " · "

## A unit row's weapon preview when no number changes.
const NO_STAT_CHANGE: String = "No stat change"

## The convoy row's name.
const CONVOY_ROW: String = "Convoy"

## The convoy row's line with room left: count, capacity, room.
const CONVOY_ROOM: String = "%d / %d · room for %d more"

## The convoy row's line when full: count, capacity.
const CONVOY_FULL: String = "%d / %d · full"

## The scrap row's name.
const SCRAP_ROW: String = "Scrap it"

## The scrap row's line: the gold it pays.
const SCRAP_DETAIL: String = "For %d gold"

## Whether the panel sits in its parent's layout, as the event's right column places it: no
## backdrop, drawn at its least size from its top left corner, which a container lays out.
## [b]Off:[/b] a modal over the screen, its backdrop taking every click outside it.
@export var is_inline: bool = false:
	set(value):
		is_inline = value
		if not is_node_ready():
			return
		_apply_inline()

## Whether the first step lists its choices as picker rows (the EventPlace board): each unit's
## sprite, name and what its slot holds, the convoy's room, the scrap gold. [b]Off:[/b] one line
## of text each, as the victory screens' item picker shows them. Read at each [method open].
@export var shows_rows: bool = false

var _step: Step = Step.DESTINATION
var _seat_run: SeatRun = null
var _definition: ItemDefinition = null
var _catalog: EffectCatalog.Index = null
var _ids: InstanceIdAllocator = null
var _placement: ItemPlacement = null

@onready var _icon: RewardIcon = %Icon
@onready var _title_label: Label = %Title
@onready var _details_label: Label = %Details
@onready var _question_label: Label = %Question
@onready var _choices: VBoxContainer = %Choices
@onready var _problem_label: Label = %Problem
@onready var _backdrop: ColorRect = $Backdrop
@onready var _center: CenterContainer = $Center


func _ready() -> void:
	visible = false
	_center.minimum_size_changed.connect(update_minimum_size)
	_apply_inline()


# Inline, the panel's least size is its column's, so a container lays it out; as a modal, none.
func _get_minimum_size() -> Vector2:
	if not is_inline or not is_node_ready():
		return Vector2.ZERO
	return _center.get_combined_minimum_size()


func _input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	step_back()


## Opens the panel for the item of [param definition] (content id [param definition_id]) gained
## by [param seat_run]; [param ids] names its units, [param catalog] is their content.
func open(
		seat_run: SeatRun,
		definition: ItemDefinition,
		definition_id: String,
		catalog: EffectCatalog.Index,
		ids: InstanceIdAllocator
) -> void:
	_seat_run = seat_run
	_definition = definition
	_catalog = catalog
	_ids = ids
	_placement = null
	_icon.texture = null if definition == null else definition.icon
	# Trinkets and Pouch items draw the missing-art placeholder until the art pass gives them
	# their own.
	if definition is TrinketDefinition or definition is ConsumableDefinition:
		_icon.texture = null
	_title_label.text = "Place %s" % [CombatResultsModel.item_name(definition, definition_id)]
	_details_label.text = CombatResultsModel.item_details(definition)
	visible = true
	_show_destination()


## Hides the panel.
func close() -> void:
	visible = false
	_placement = null


## Shows [param problem] under the choices, such as the reason a command was rejected; an empty
## one hides the line, so it takes no room.
func show_problem(problem: String) -> void:
	_problem_label.text = problem
	_problem_label.visible = not problem.is_empty()


## The step shown.
func get_step() -> Step:
	return _step


## The words of [param choice], one of [method get_choice_buttons]: a plain choice's text, or a
## row's lines ([method UnitPickRow.get_row_text]) joined by " · ".
static func choice_text(choice: Button) -> String:
	var row: UnitPickRow = choice as UnitPickRow
	if row == null:
		return choice.text
	return " · ".join(row.get_row_text().split("\n"))


## The choices of the step shown, in order, Back last.
func get_choice_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	for child: Node in _choices.get_children():
		if child is Button and not child.is_queued_for_deletion():
			buttons.append(child as Button)
	return buttons


## Goes back one step, or closes the panel from the first ([signal cancelled]).
func step_back() -> void:
	match _step:
		Step.DESTINATION:
			close()
			cancelled.emit()
		Step.DISPLACED:
			_show_destination()
		Step.CONVOY_SCRAP:
			if _placement != null and _placement.destination == ItemPlacement.Destination.EQUIP:
				_show_displaced()
			else:
				_show_destination()


func _show_destination() -> void:
	_step = Step.DESTINATION
	_placement = null
	_question_label.text = "Where does it go?"
	_clear_choices()
	var slot: Loadout.Slot = ItemPlacement.slot_for(_definition)
	for unit: UnitInstance in _seat_run.army:
		var unit_name: String = CombatResultsModel.unit_name(
				_ids, _seat_run, unit.instance_id, _catalog
		)
		var problem: String = ItemPlacement.equip_problem(
				_seat_run, unit.instance_id, _definition, _catalog
		)
		var held: String = ItemPlacement.item_in(unit, slot)
		var covered: WeaponDefinition = ArmoryModel.covered_default(
				_seat_run, unit.instance_id, _definition, _catalog
		)
		var slot_name: String = (Loadout.Slot.find_key(slot) as String).to_lower()
		if shows_rows:
			var row: UnitPickEntry = UnitPickEntry.new(
					unit.instance_id, unit.unit_type_id, unit_name,
					_slot_line(slot_name, held, covered), CANT_USE if not problem.is_empty() else ""
			)
			if problem.is_empty() and _definition is WeaponDefinition:
				row.preview = _stat_preview(held, covered)
			elif problem.is_empty() and covered != null and held.is_empty():
				row.preview = COVERS_PREVIEW % [covered.display_name]
			elif problem.is_empty() and not held.is_empty():
				row.preview = REPLACES_PREVIEW % [_held_name(held)]
			_add_row(row, _on_equip_chosen.bind(unit.instance_id))
			continue
		var text: String = "Equip on %s" % [unit_name]
		if not problem.is_empty():
			text += " (%s)" % [CANT_USE]
		elif held.is_empty() and covered != null:
			text += ", covering its default %s" % [covered.display_name]
		elif held.is_empty():
			text += " (%s slot empty)" % [slot_name]
		else:
			text += ", replacing %s" % [_held_name(held)]
		_add_choice(text, problem.is_empty(), _on_equip_chosen.bind(unit.instance_id))
	var scrap_gold: int = ItemPlacement.scrap_value(_definition, _seat_run, _catalog)
	if shows_rows:
		_add_row(UnitPickEntry.new("", "", CONVOY_ROW, _convoy_room_text()), _on_convoy_chosen)
		_add_row(
				UnitPickEntry.new("", "", SCRAP_ROW, SCRAP_DETAIL % [scrap_gold]), _on_scrap_chosen
		)
		_finish_column()
		return
	_add_choice(
			"Send it to the convoy (%s)" % [_convoy_text()], true, _on_convoy_chosen
	)
	_add_choice("Scrap it for %d gold" % [scrap_gold], true, _on_scrap_chosen)
	_finish_column()


func _show_displaced() -> void:
	_step = Step.DISPLACED
	_placement.is_displaced_scrapped = false
	_placement.convoy_scrap_id = ""
	var unit: UnitInstance = _seat_run.unit(_placement.unit_id)
	var held: String = ItemPlacement.item_in(unit, ItemPlacement.slot_for(_definition))
	var held_name: String = _held_name(held)
	_question_label.text = "What happens to %s?" % [held_name]
	_clear_choices()
	var held_icon: Texture2D = _held_icon(held)
	_add_choice(
			"Send %s to the convoy (%s)" % [held_name, _convoy_text()], true,
			_on_displaced_chosen.bind(false), held_icon
	)
	_add_choice(
			"Scrap %s for %d gold" % [held_name, _scrap_gold(held)], true,
			_on_displaced_chosen.bind(true), held_icon
	)
	_finish_column()


func _show_convoy_scrap() -> void:
	_step = Step.CONVOY_SCRAP
	_placement.convoy_scrap_id = ""
	_question_label.text = "The convoy is full (%d / %d). Scrap one of its items to make room:" % [
		_seat_run.convoy.size(), ItemPlacement.convoy_capacity(_seat_run, _catalog),
	]
	_clear_choices()
	for item_id: String in _seat_run.convoy:
		_add_choice(
				"Scrap %s for %d gold" % [_held_name(item_id), _scrap_gold(item_id)], true,
				_on_convoy_scrap_chosen.bind(item_id), _held_icon(item_id)
		)
	_finish_column()


# Emits the placement once it needs nothing more, else asks for the convoy item to scrap.
func _settle() -> void:
	if (
			_placement.needs_convoy_room(_seat_run, _definition)
			and ItemPlacement.is_convoy_full(_seat_run, _catalog)
	):
		_show_convoy_scrap()
		return
	placement_chosen.emit(_placement)


func _clear_choices() -> void:
	show_problem("")
	for child: Node in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()


# A choice naming a held item shows that item's icon; null shows none.
func _add_choice(
		text: String, is_enabled: bool, chosen: Callable, item_icon: Texture2D = null
) -> void:
	var button: Button = Button.new()
	button.text = text
	button.icon = item_icon
	button.disabled = not is_enabled
	button.focus_mode = Control.FOCUS_ALL if is_enabled else Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(chosen)
	_choices.add_child(button)


# A picker row for entry, pressed to choose it; greyed with its reason when it can't be.
func _add_row(entry: UnitPickEntry, chosen: Callable) -> void:
	var row: UnitPickRow = ROW_SCENE.instantiate()
	row.custom_minimum_size.x = ROW_WIDTH
	row.pressed.connect(chosen)
	_choices.add_child(row)
	row.show_entry(entry)


# A unit row's line: what its slot holds, as the EventPlace board words it.
func _slot_line(slot_name: String, held: String, covered: WeaponDefinition) -> String:
	var shown: String = EMPTY_SLOT
	if not held.is_empty():
		shown = _held_name(held)
	elif covered != null:
		shown = DEFAULT_SLOT % [covered.display_name]
	return SLOT_LINE % [slot_name.capitalize(), shown]


# What equipping the new weapon changes on a unit holding held (an item id; empty: none) or
# showing the default covered: each row WeaponCompareModel.rows() changes, as WeaponCompare shows
# it, the held side the item's own changes included.
func _stat_preview(held: String, covered: WeaponDefinition) -> String:
	var held_item: ItemInstance = _seat_run.items.get(held, null) if not held.is_empty() else null
	var held_weapon: WeaponDefinition = covered
	if held_item != null:
		held_weapon = _catalog.item(held_item.definition_id) as WeaponDefinition
	var changes: PackedStringArray = []
	for row: WeaponCompareModel.Row in WeaponCompareModel.rows(
			held_weapon, held_item, _definition as WeaponDefinition
	):
		if row.before != row.after:
			changes.append(STAT_CHANGE % [row.label, row.before, row.after])
	return NO_STAT_CHANGE if changes.is_empty() else STAT_SEPARATOR.join(changes)


# The convoy row's line: its count and the room left, or full.
func _convoy_room_text() -> String:
	var capacity: int = ItemPlacement.convoy_capacity(_seat_run, _catalog)
	var count: int = _seat_run.convoy.size()
	if ItemPlacement.is_convoy_full(_seat_run, _catalog):
		return CONVOY_FULL % [count, capacity]
	return CONVOY_ROOM % [count, capacity, capacity - count]


# Adds Back, links the enabled choices as one column that stops at its ends, and focuses the
# first.
func _finish_column() -> void:
	_add_choice("Back", true, step_back)
	var column: Array[Button] = []
	for button: Button in get_choice_buttons():
		if not button.disabled:
			column.append(button)
	for i: int in column.size():
		var button: Button = column[i]
		var self_path: NodePath = button.get_path_to(button)
		button.focus_neighbor_top = button.get_path_to(column[maxi(i - 1, 0)])
		button.focus_neighbor_bottom = button.get_path_to(column[mini(i + 1, column.size() - 1)])
		button.focus_neighbor_left = self_path
		button.focus_neighbor_right = self_path
		button.focus_previous = button.focus_neighbor_top
		button.focus_next = button.focus_neighbor_bottom
	column[0].grab_focus()


func _apply_inline() -> void:
	_backdrop.visible = not is_inline
	# Inline, the panel is its content's size at the column's left, so the centred content sits at
	# its top left. CenterContainer's use_top_left would instead report no least size and centre
	# the content on that corner, half outside the panel.
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if is_inline else Control.SIZE_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE if is_inline else Control.MOUSE_FILTER_STOP
	update_minimum_size()


func _convoy_text() -> String:
	var capacity: int = ItemPlacement.convoy_capacity(_seat_run, _catalog)
	var text: String = "%d / %d" % [_seat_run.convoy.size(), capacity]
	return text + ", full" if ItemPlacement.is_convoy_full(_seat_run, _catalog) else text


func _held_definition(item_id: String) -> ItemDefinition:
	var item: ItemInstance = _seat_run.items.get(item_id, null)
	return null if item == null else _catalog.item(item.definition_id)


func _held_icon(item_id: String) -> Texture2D:
	var definition: ItemDefinition = _held_definition(item_id)
	return null if definition == null else definition.icon


func _held_name(item_id: String) -> String:
	return CombatResultsModel.item_name(_held_definition(item_id), item_id)


# The gold scrapping the held item item_id pays at the seat's rate: its own value, so a modified
# item pays more.
func _scrap_gold(item_id: String) -> int:
	var item: ItemInstance = _seat_run.items.get(item_id, null)
	return ItemPlacement.held_scrap_value(item, _catalog, _seat_run)


func _on_equip_chosen(unit_id: String) -> void:
	_placement = ItemPlacement.new(ItemPlacement.Destination.EQUIP, unit_id)
	var unit: UnitInstance = _seat_run.unit(unit_id)
	if not ItemPlacement.item_in(unit, ItemPlacement.slot_for(_definition)).is_empty():
		_show_displaced()
		return
	_settle()


func _on_convoy_chosen() -> void:
	_placement = ItemPlacement.new(ItemPlacement.Destination.CONVOY)
	_settle()


func _on_scrap_chosen() -> void:
	_placement = ItemPlacement.new(ItemPlacement.Destination.SCRAP)
	_settle()


func _on_displaced_chosen(is_scrapped: bool) -> void:
	_placement.is_displaced_scrapped = is_scrapped
	_settle()


func _on_convoy_scrap_chosen(item_id: String) -> void:
	_placement.convoy_scrap_id = item_id
	placement_chosen.emit(_placement)
