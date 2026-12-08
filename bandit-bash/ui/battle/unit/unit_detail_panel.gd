# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_detail_panel.gd
# Author:
# Created:  November 7, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name UnitDetailPanel
extends BattlePanel
## One unit's detail, player or enemy, as a centred pop-up over the dimmed board (CUnitDetail6 and
## its states): the [UnitDetailHeader], then three columns: the base stats ([DetailStatRow]), the
## effective grid ([DetailGridCell]) with the box A fills with a cell's sum, and the unit's
## facts; the gear cards ([DetailGearRow]) and active modifiers ([DetailModifierRow]); an enemy's
## intent and signature move ([DetailEnemySection]), and the prefix, trait, heirloom and curse
## cards ([DetailEffectRow]). [member detail_level] adds the cards' Extended rows.[br]
## Opened on [PanelHost] by [BattleController] with a [UnitDetailViewModel], on its own canvas
## layer so it centres over the screen; it holds no rules. Up and down step focus from Close
## through the grid and the cards ([method get_focus_rows]), each card showing its keywords on key
## or pad focus ([EffectText]); left and right step along the grid. Previous and Next ask for the
## side's other units ([signal step_requested]).
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md
# ============================================================
# INPUT MAP SETUP (read in _input while shown, before the GUI moves focus):
#   "ui_up" / "ui_down" -> arrow keys; d-pad, left stick   (step focus from Close to the grid, then
#                          through the cards and back, a held one repeating; up from the grid puts
#                          the body at its top. Past the last card down, and at Close up, scroll
#                          the body by scroll_step instead; up on the last card first scrolls back
#                          what down scrolled there, so each undoes the other)
#   "ui_left" / "ui_right" -> arrow keys; d-pad, left stick   (on the grid: the cell before or
#                          after, stopping at either end)
#   "ui_accept"         -> Enter, Space; A [Cross]   (on a grid cell: its sum in the explanation
#                          box. On a card: close, as Close does. On Close the button takes it)
#   Mouse: the wheel scrolls the body; a click on a grid cell explains it; cards never take a
#   click's focus. Previous, Next and Close are buttons ([UnitDetailHeader]).
# ============================================================

## Whether the body can scroll may have changed: its content or its size changed.
signal scroll_range_changed()

## Previous ([param forward] false) or Next (true) was clicked: show the side's other unit.
signal step_requested(forward: bool)

const _SAVE_SERVICE_PATH: NodePath = ^"/root/SaveService"

## How far up and down scroll the body per press: about two lines of HUD text.[br]
## [b]Units:[/b] pixels.
@export_range(4.0, 400.0, 1.0) var scroll_step: float = 48.0

## How much each card shows (P24 209): Short, its text; Extended, its label and value rows too.
## While [member follows_setting] is on, each [method show_detail] reads it from the player's
## Item and trait details setting ([member SettingsData.detail_level]).
@export var detail_level: SettingsData.DetailLevel = SettingsData.DetailLevel.SHORT:
	set(value):
		detail_level = value
		if not is_node_ready() or _view == null:
			return
		_draw_view(_view)

## Whether [member detail_level] follows the Item and trait details setting. Off, it keeps the
## value set here (tests and captures).
@export var follows_setting: bool = true

## The line under the name: [code]%s[/code] the unit type, then its side.
@export var summary_format: String = "%s · %s"

## Added to the summary for its army's commander.[br]
## [b]Empty:[/b] commanders aren't called out.
@export var commander_text: String = "Commander"

## The vitals line of [method get_texts]: [code]%d[/code] HP and its maximum, Stance and its
## maximum, then Block. The header draws the vitals on its bars.
@export var vitals_format: String = "HP %d/%d · Stance %d/%d · Block %d"

## The weapon line: name, type, profile, then damage, damage type, AtkX, Hit, Crit, the crit
## multiplier its type gives in this unit's hand, range and weight ([code]%s[/code],
## [code]%d[/code] and [code]%.1f[/code] in that order).
@export var weapon_format: String = (
		"%s (%s, %s): Dmg %d %s · AtkX %d · Hit %d · Crit %d ×%.1f · Rng %s · Wt %d"
)

## A staff's line: name, its kind, the amount before Might, range and weight.
@export var staff_format: String = "%s (staff, %s): %d + Might · Rng %s · Wt %d"

## A weapon's profile under its name on its card: type, profile, then damage, damage type, AtkX,
## Hit, Crit, CritX, range and weight, as [member weapon_format] without the name.
@export var weapon_profile_format: String = (
		"%s, %s · Dmg %d %s · AtkX %d · Hit %d · Crit %d ×%.1f · Rng %s · Wt %d"
)

## A staff's profile under its name on its card: its kind, the amount before Might, range and
## weight.
@export var staff_profile_format: String = "Staff, %s · %d + Might · Rng %s · Wt %d"

## A weapon's profile rule under its profile line: [code]%s[/code] the rule's name, then the rule
## ([method ProfileMark.rule_text]); on the card both have their keywords marked. A weapon with
## no rule (None, a staff) shows no line.
@export var rule_format: String = "%s: %s"

## The line when a slot holds nothing, in [method get_texts].
@export var empty_slot_text: String = "—"

## The line above the cards when the unit's type has no trait, such as a basic unit.[br]
## [b]Empty:[/b] no line shows.
@export var no_trait_text: String = "No trait"

## One effect line: [code]%s[/code] the carrier's name, then its text.
@export var effect_format: String = "%s: %s"

## Added to an effect line with limited charges: [code]%d[/code] the charges left.
@export var charges_format: String = " (%d left)"

# ASSUMPTION: (P24 413) the prompt's words; the boards show a cell already explained.
## The explanation box's text before A explains a cell.[br]
## [b]Empty:[/b] the box hides until then.
@export var explain_prompt_text: String = "Choose a value to see how it is made."

# ASSUMPTION: (P24 403) Avoid and AtkX, which the board's facts line lacks, stay with it.
## The facts line under the grid: [code]%d[/code] Avoid, attacks per turn, Shove, carried weight
## and CON.
@export var facts_format: String = "Avoid %d · AtkX %d · Shove %d · Carried weight %d of CON %d"

## The row placed for each base stat: a [DetailStatRow] scene.[br]
## [b]Unset:[/b] no value rows show and an error is reported.
@export var stat_row_scene: PackedScene = null

## The cell placed for each value of the effective grid: a [DetailGridCell] scene.[br]
## [b]Unset:[/b] no grid shows and an error is reported.
@export var grid_cell_scene: PackedScene = null

## The card placed for each prefix, trait, heirloom and curse: a [DetailEffectRow] scene.[br]
## [b]Unset:[/b] no effect cards show and an error is reported.
@export var effect_row_scene: PackedScene = null

## The card placed for each active modifier: a [DetailModifierRow] scene.[br]
## [b]Unset:[/b] no modifier cards show and an error is reported for a unit with any.
@export var modifier_row_scene: PackedScene = null

var _view: UnitDetailViewModel = null

# The lines get_texts() reports, in its order, as the panel last drew them.
var _texts: PackedStringArray = []

# The body's scroll when focus last stepped onto the last focus row, which up scrolls back to
# before leaving it. Units: pixels.
var _last_row_scroll: int = 0

# The grid cell up and down return to: the last one focused.
var _grid_index: int = 0

# The cell whose sum the explanation box shows; -1 for none.
var _explained: int = -1

var _hints: ControlHintBar = null

@onready var _modal: CanvasLayer = %Modal
@onready var _header: UnitDetailHeader = %Header
@onready var _body: ScrollContainer = %Body
@onready var _stat_rows: VBoxContainer = %StatRows
@onready var _grid: GridContainer = %Grid
@onready var _explain: Control = %Explain
@onready var _explain_text: Label = %ExplainText
@onready var _facts: Label = %Facts
@onready var _weapon: DetailGearRow = %WeaponRow
@onready var _equipment: DetailGearRow = %EquipmentRow
@onready var _pouch: DetailGearRow = %PouchRow
@onready var _enemy: DetailEnemySection = %EnemySection
@onready var _modifiers: VBoxContainer = %Modifiers
@onready var _modifier_rows: VBoxContainer = %ModifierRows
@onready var _effect_rows: VBoxContainer = %EffectRows
@onready var _no_effects: Label = %NoEffects
@onready var _tags: Label = %Tags


func _ready() -> void:
	_header.summary_format = summary_format
	_header.commander_text = commander_text
	_header.close_pressed.connect(_on_header_close_pressed)
	_header.step_pressed.connect(_on_header_step_pressed)
	_body.get_v_scroll_bar().changed.connect(_on_body_scroll_changed)
	BattlePanel.chain_focus([_header.get_close_button()])


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var cell: int = _focused_cell()
	if event.is_action_pressed(&"ui_up", true):
		if _unscroll_last_row() or _step_focus(-1) or scroll_by(-scroll_step):
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_down", true):
		if _step_focus(1) or scroll_by(scroll_step):
			get_viewport().set_input_as_handled()
	elif cell >= 0 and event.is_action_pressed(&"ui_left", true):
		get_viewport().set_input_as_handled()
		_focus_cell(cell - 1)
	elif cell >= 0 and event.is_action_pressed(&"ui_right", true):
		get_viewport().set_input_as_handled()
		_focus_cell(cell + 1)
	elif event.is_action_pressed(&"ui_accept") and cell >= 0:
		get_viewport().set_input_as_handled()
		explain_cell(cell)
	elif event.is_action_pressed(&"ui_accept") and _focused_row() != null:
		get_viewport().set_input_as_handled()
		cancelled.emit()


# Its canvas layer is no CanvasItem, so it follows the panel's visibility by hand: a panel the host
# covers or hides takes its pop-up with it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_node_ready():
		_modal.visible = is_visible_in_tree()


## Draws [param payload], a [UnitDetailViewModel]; anything else shows nothing.
func open_with(payload: Variant) -> void:
	show_detail(payload as UnitDetailViewModel)


func focus_first() -> void:
	_header.get_close_button().grab_focus()


## Draws [param view] from the top of the body; the controller calls it again to step to another
## unit without closing, and focus in the body goes back to Close, as the body starts at the top.
func show_detail(view: UnitDetailViewModel) -> void:
	# Read before _view is set, so the setting's setter doesn't draw the old view first.
	_follow_setting()
	_view = view
	if view == null:
		return
	var had_body_focus: bool = _focused_row() != null or _focused_cell() >= 0
	_find_hints()
	_explained = -1
	_grid_index = 0
	_draw_view(view)
	_body.scroll_vertical = 0
	if had_body_focus:
		_header.get_close_button().grab_focus()


## Shows the sum of the grid cell at [param index] in the explanation box; out of range does
## nothing.
func explain_cell(index: int) -> void:
	if _view == null or index < 0 or index >= _view.grid.size():
		return
	_explained = index
	_show_explanation()


## The explanation box's text, for tests; the prompt before A explains a cell.
func get_explanation() -> String:
	return _explain_text.text if _explain.visible else ""


## The view shown; null before [method show_detail].
func get_view() -> UnitDetailViewModel:
	return _view


## Whether the body is taller than the panel, so up and down scroll it.
func can_scroll() -> bool:
	var bar: VScrollBar = _body.get_v_scroll_bar()
	return bar.max_value - bar.page > 0.5


## Scrolls the body by [param pixels], down when positive. Returns whether it moved.
func scroll_by(pixels: float) -> bool:
	var before: int = _body.scroll_vertical
	_body.scroll_vertical = before + roundi(pixels)
	return _body.scroll_vertical != before


## How far the body is scrolled, for tests. [b]Units:[/b] pixels.
func get_scroll() -> int:
	return _body.scroll_vertical


## The Close button, for tests and the mouse.
func get_close_button() -> Button:
	return _header.get_close_button()


## The header, for tests: its texts, bars and its Previous and Next buttons.
func get_header() -> UnitDetailHeader:
	return _header


## The base stat rows shown, for tests.
func get_value_rows() -> Array[DetailStatRow]:
	var rows: Array[DetailStatRow] = []
	for child: Node in _stat_rows.get_children():
		var row: DetailStatRow = child as DetailStatRow
		if row != null and row.visible:
			rows.append(row)
	return rows


## The effective grid's cells shown, in [constant HudViewModel.EFFECTIVE_NAMES] order, for tests.
func get_grid_cells() -> Array[DetailGridCell]:
	var cells: Array[DetailGridCell] = []
	for child: Node in _grid.get_children():
		var cell: DetailGridCell = child as DetailGridCell
		if cell != null and cell.visible:
			cells.append(cell)
	return cells


## The gear cards, Weapon, Equipment and Pouch, for tests.
func get_gear_rows() -> Array[DetailGearRow]:
	return [_weapon, _equipment, _pouch]


## The prefix, trait, heirloom and curse cards shown, for tests.
func get_effect_rows() -> Array[DetailEffectRow]:
	var rows: Array[DetailEffectRow] = []
	for child: Node in _effect_rows.get_children():
		var row: DetailEffectRow = child as DetailEffectRow
		if row != null and row.visible:
			rows.append(row)
	return rows


## The enemy section, for tests.
func get_enemy_section() -> DetailEnemySection:
	return _enemy


## The modifier rows shown, for tests.
func get_modifier_rows() -> Array[DetailModifierRow]:
	var rows: Array[DetailModifierRow] = []
	for child: Node in _modifier_rows.get_children():
		var row: DetailModifierRow = child as DetailModifierRow
		if row != null and row.visible:
			rows.append(row)
	return rows


## The cards up and down step focus through after the grid, top to bottom and column by column:
## each gear card with text under its name, each active modifier, the enemy section while it shows
## a signature move's text, then each effect card. Empty before [method show_detail].
func get_focus_rows() -> Array[Control]:
	var rows: Array[Control] = []
	var candidates: Array[Control] = [_weapon, _equipment, _pouch]
	for child: Node in _modifier_rows.get_children():
		candidates.append(child as Control)
	candidates.append(_enemy)
	for child: Node in _effect_rows.get_children():
		candidates.append(child as Control)
	for row: Control in candidates:
		if row != null and row.is_visible_in_tree() and row.focus_mode != Control.FOCUS_NONE:
			rows.append(row)
	return rows


## The pop-up's frame on screen, for tests and the layout check.
func get_popup_rect() -> Rect2:
	return (%Popup as Control).get_global_rect()


## Every line shown, in order, for tests and the report: name, summary, vitals, stats, combat,
## weapon, stowed, equipment, pouch, traits, heirlooms, tags, active modifiers (a hidden one as
## empty).
func get_texts() -> PackedStringArray:
	return _texts.duplicate()


# Draws view at the detail level in force.
func _draw_view(view: UnitDetailViewModel) -> void:
	var is_extended: bool = detail_level == SettingsData.DetailLevel.EXTENDED
	_header.show_header(view, is_extended)
	var rows: Array[UnitDetailViewModel.ValueRow] = []
	# HP is the header's, with its growth; the rest are the table's, Stance with its sources.
	# ASSUMPTION: (P24 402) the table drops HP and keeps Stance.
	for row: UnitDetailViewModel.ValueRow in view.stat_rows:
		if row.key != CombatValue.Key.HP:
			rows.append(row)
	_show_values(rows)
	_show_grid(view)
	_show_explanation()
	_facts.text = facts_format % [
		_combat_value(view, CombatValue.Key.AVOID), _combat_value(view, CombatValue.Key.ATK_X),
		view.shove, view.carried_weight, view.con,
	]
	var gear: Array[DetailGearRow] = [_weapon, _equipment, _pouch]
	for i: int in gear.size():
		var card: UnitDetailViewModel.GearCard = view.gear[i] if i < view.gear.size() else null
		gear[i].visible = card != null
		if card != null:
			gear[i].show_card(card, _card_detail(card), _mark_side(view, card), is_extended)
	_enemy.show_enemy(view)
	_show_modifiers(view)
	_show_effects(view, is_extended)
	var tags: String = ", ".join(view.tags) if not view.tags.is_empty() else empty_slot_text
	_tags.text = "Movement: %s · Tags: %s" % [view.movement_name, tags]
	_texts = _report_texts(view)


# Reads the Item and trait details setting into detail_level, while it follows it.
func _follow_setting() -> void:
	if not follows_setting:
		return
	var service: Node = get_node_or_null(_SAVE_SERVICE_PATH)
	if service == null:
		return
	var settings: SettingsData = service.get(&"settings") as SettingsData
	if settings == null:
		return
	detail_level = settings.detail_level


# The battle's hint bar, a sibling of one of the panel's ancestors (the HUD's), handed to the
# header's key buttons for their glyphs; none outside a battle, where they show their fallbacks.
func _find_hints() -> void:
	if is_instance_valid(_hints):
		return
	var node: Node = get_parent()
	while node != null and _hints == null:
		for child: Node in node.get_children():
			if child is ControlHintBar:
				_hints = child as ControlHintBar
				break
		node = node.get_parent()
	_header.set_hints(_hints)


# Moves focus one stop down (step 1) or up (-1): Close, the grid, then each focus row; from the
# grid up goes back to Close with the body at its top. Returns false, moving nothing, past the
# last row or above Close, so the body scrolls.
func _step_focus(step: int) -> bool:
	var stops: Array[Control] = _focus_stops()
	var index: int = stops.find(_focused_stop())
	var target: int = index + step
	if (index < 0 and step < 0) or target >= stops.size():
		return false
	if target < 0:
		_header.get_close_button().grab_focus()
		_body.scroll_vertical = 0
		return true
	stops[target].grab_focus()
	if target == stops.size() - 1:
		_last_row_scroll = _body.scroll_vertical
	return true


# The stops up and down walk: the grid's remembered cell, then the focus rows.
# ASSUMPTION: (P24 405) the grid is one stop after Close; left and right move inside it.
func _focus_stops() -> Array[Control]:
	var stops: Array[Control] = []
	var cells: Array[DetailGridCell] = get_grid_cells()
	if not cells.is_empty():
		stops.append(cells[clampi(_grid_index, 0, cells.size() - 1)])
	stops.append_array(get_focus_rows())
	return stops


# The stop holding focus: a focus row, or the grid's stop while any cell has it; null otherwise.
func _focused_stop() -> Control:
	var cell: int = _focused_cell()
	if cell >= 0:
		return get_grid_cells()[cell]
	return _focused_row()


# Focuses the grid cell at index, clamped to the grid, and remembers it for up and down.
func _focus_cell(index: int) -> void:
	var cells: Array[DetailGridCell] = get_grid_cells()
	if cells.is_empty():
		return
	_grid_index = clampi(index, 0, cells.size() - 1)
	cells[_grid_index].grab_focus()


# On the last focus row with the body scrolled past where focus put it (down scrolled on), scrolls
# back up a step instead of leaving the row, so up undoes down. Returns whether it scrolled.
func _unscroll_last_row() -> bool:
	var stops: Array[Control] = _focus_stops()
	if stops.is_empty() or _focused_stop() != stops[-1]:
		return false
	if _body.scroll_vertical <= _last_row_scroll:
		return false
	_body.scroll_vertical = maxi(_body.scroll_vertical - roundi(scroll_step), _last_row_scroll)
	return true


# The focus row holding focus; null when Close, a grid cell, nothing or a control outside the
# rows has it.
func _focused_row() -> Control:
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused == null or not get_focus_rows().has(focused):
		return null
	return focused


# The index of the grid cell holding focus; -1 for none.
func _focused_cell() -> int:
	var focused: DetailGridCell = get_viewport().gui_get_focus_owner() as DetailGridCell
	if focused == null:
		return -1
	return get_grid_cells().find(focused)


# One reused row per value; extras are hidden.
func _show_values(values: Array[UnitDetailViewModel.ValueRow]) -> void:
	if stat_row_scene == null:
		push_error("UnitDetailPanel: no stat row scene set")
		return
	while _stat_rows.get_child_count() < values.size():
		_stat_rows.add_child(stat_row_scene.instantiate())
	for i: int in _stat_rows.get_child_count():
		var row: DetailStatRow = _stat_rows.get_child(i) as DetailStatRow
		if row == null:
			continue
		row.visible = i < values.size()
		if row.visible:
			row.show_row(values[i])


# One reused cell per grid value, each asking to be explained when clicked.
func _show_grid(view: UnitDetailViewModel) -> void:
	if grid_cell_scene == null:
		push_error("UnitDetailPanel: no grid cell scene set")
		return
	while _grid.get_child_count() < view.grid.size():
		var cell: DetailGridCell = grid_cell_scene.instantiate() as DetailGridCell
		_grid.add_child(cell)
		cell.pressed.connect(_on_cell_pressed.bind(_grid.get_child_count() - 1))
	for i: int in _grid.get_child_count():
		var cell: DetailGridCell = _grid.get_child(i) as DetailGridCell
		if cell == null:
			continue
		cell.visible = i < view.grid.size()
		if cell.visible:
			cell.show_cell(view.grid[i])


# The explanation box: the explained cell's sum, or the prompt before one.
func _show_explanation() -> void:
	var text: String = explain_prompt_text
	if _view != null and _explained >= 0 and _explained < _view.grid.size():
		text = _view.grid[_explained].explanation
	_explain_text.text = text
	_explain.visible = not text.is_empty()


# One reused card per active modifier; the section hides with none.
func _show_modifiers(view: UnitDetailViewModel) -> void:
	_modifiers.visible = not view.modifiers.is_empty()
	if modifier_row_scene == null:
		if not view.modifiers.is_empty():
			push_error("UnitDetailPanel: no modifier row scene set")
		return
	while _modifier_rows.get_child_count() < view.modifiers.size():
		_modifier_rows.add_child(modifier_row_scene.instantiate())
	for i: int in _modifier_rows.get_child_count():
		var row: DetailModifierRow = _modifier_rows.get_child(i) as DetailModifierRow
		if row == null:
			continue
		row.visible = i < view.modifiers.size()
		if row.visible:
			row.show_modifier(view.modifiers[i])


# One reused card for a player unit's prefix (an enemy's is in its section), then per trait, then
# per heirloom and curse; with no trait, no_trait_text above the traits.
func _show_effects(view: UnitDetailViewModel, is_extended: bool) -> void:
	if effect_row_scene == null:
		push_error("UnitDetailPanel: no effect row scene set")
		return
	var lines: Array[UnitDetailViewModel.EffectLine] = []
	if view.prefix != null and view.side != CombatFact.CombatSide.ENEMY:
		lines.append(view.prefix)
	var first_army: int = lines.size() + view.traits.size()
	lines.append_array(view.traits)
	lines.append_array(view.heirlooms)
	while _effect_rows.get_child_count() < lines.size():
		_effect_rows.add_child(effect_row_scene.instantiate())
	for i: int in _effect_rows.get_child_count():
		var row: DetailEffectRow = _effect_rows.get_child(i) as DetailEffectRow
		if row == null:
			continue
		row.visible = i < lines.size()
		if row.visible:
			row.show_effect(lines[i], i >= first_army, is_extended)
	# Every unit with no trait line reads no_trait_text, enemies too.
	_no_effects.visible = view.traits.is_empty() and not no_trait_text.is_empty()
	_no_effects.text = no_trait_text


# A combat row's value by its key; 0 when the view has none.
func _combat_value(view: UnitDetailViewModel, key: int) -> int:
	for row: UnitDetailViewModel.ValueRow in view.combat_rows:
		if row.key == key:
			return row.value
	return 0


# The lines get_texts() reports, as one string each.
func _report_texts(view: UnitDetailViewModel) -> PackedStringArray:
	var summary: String = summary_format % [
		view.type_name, (CombatFact.CombatSide.find_key(view.side) as String).capitalize(),
	]
	if view.is_commander and not commander_text.is_empty():
		summary += " · " + commander_text
	var combat: PackedStringArray = view.combat_pairs()
	combat.append("Crit %d ×%.1f" % [view.crit_chance, view.crit_x])
	var is_player: bool = view.side == CombatFact.CombatSide.PLAYER
	return PackedStringArray([
		view.name,
		summary,
		vitals_format % [view.hp, view.max_hp, view.stance, view.stance_max, view.block],
		"  ".join(view.stat_pairs()),
		"  ".join(combat),
		"Weapon: " + _weapon_text(view.weapon),
		"Stowed: " + _weapon_text(view.stowed) if view.stowed != null else "",
		_slot_text("Equipment", view.equipment_name, view.equipment_effects),
		_slot_text("Pouch", view.pouch_name, view.pouch_effects),
		_list_text("Traits", view.traits, no_trait_text),
		_list_text("Heirlooms", view.heirlooms) if is_player else "",
		_tags.text,
		_modifiers_text(view.modifiers),
	])


# The active modifiers as get_texts() reports them, one per line under a heading; empty for none,
# as the section hides.
func _modifiers_text(modifiers: Array[ModifierViewModel]) -> String:
	if modifiers.is_empty():
		return ""
	var lines: PackedStringArray = ["Active modifiers:"]
	for modifier: ModifierViewModel in modifiers:
		var line: String = "  %s: %s" % [modifier.name, modifier.text]
		if not modifier.change_text().is_empty():
			line += " (%s)" % [modifier.change_text()]
		lines.append(line)
	return "\n".join(lines)


# The side whose style a weapon card's profile mark takes: the unit's; none for another card.
func _mark_side(
		view: UnitDetailViewModel, card: UnitDetailViewModel.GearCard
) -> CombatFact.CombatSide:
	return CombatFact.CombatSide.NONE if card.weapon == null else view.side


# A card's text under its name: a weapon's profile, rule and effects, an item's effects, keywords
# marked.
func _card_detail(card: UnitDetailViewModel.GearCard) -> String:
	if card.weapon != null:
		return _weapon_detail(card.weapon)
	return _lines_text(card.effects)


# A weapon's profile, its profile's rule and its effects, keywords marked, without its name, for
# its card.
func _weapon_detail(line: UnitDetailViewModel.WeaponLine) -> String:
	if line == null:
		return ""
	var text: String = ""
	if line.is_staff:
		text = staff_profile_format % [
			line.staff_kind, line.staff_amount, line.range_text(), line.weight,
		]
	else:
		text = weapon_profile_format % [
			line.weapon_type, line.profile, line.damage, line.damage_type, line.atk_x, line.hit,
			line.crit, line.crit_x, line.range_text(), line.weight,
		]
	if not line.effective_against.is_empty():
		text += " · Effective vs %s" % [", ".join(line.effective_against)]
	if not line.is_staff and not line.rule_name.is_empty():
		text += "\n" + rule_format % [
			EffectTerms.mark(line.rule_name), ProfileMark.marked_rule_text(line.triangle_profile),
		]
	for effect: UnitDetailViewModel.EffectLine in line.effects:
		text += "\n" + _effect_text(effect, true)
	return text


func _weapon_text(line: UnitDetailViewModel.WeaponLine) -> String:
	if line == null:
		return empty_slot_text
	var text: String = ""
	if line.is_staff:
		text = staff_format % [
			line.name, line.staff_kind, line.staff_amount, line.range_text(), line.weight,
		]
	else:
		text = weapon_format % [
			line.name, line.weapon_type, line.profile, line.damage, line.damage_type, line.atk_x,
			line.hit, line.crit, line.crit_x, line.range_text(), line.weight,
		]
	if not line.effective_against.is_empty():
		text += " · Effective vs %s" % [", ".join(line.effective_against)]
	if not line.is_staff and not line.rule_name.is_empty():
		text += "\n  " + rule_format % [line.rule_name, line.rule_text]
	for effect: UnitDetailViewModel.EffectLine in line.effects:
		text += "\n  " + _effect_text(effect)
	return text


# An item's effect lines, one per line, keywords marked, for its card.
func _lines_text(effects: Array[UnitDetailViewModel.EffectLine]) -> String:
	var lines: PackedStringArray = []
	for effect: UnitDetailViewModel.EffectLine in effects:
		lines.append(_effect_text(effect, true))
	return "\n".join(lines)


func _slot_text(
		heading: String, item_name: String, effects: Array[UnitDetailViewModel.EffectLine]
) -> String:
	var shown: String = item_name if not item_name.is_empty() else empty_slot_text
	var text: String = "%s: %s" % [heading, shown]
	for effect: UnitDetailViewModel.EffectLine in effects:
		text += "\n  " + _effect_text(effect)
	return text


# heading and each of effects on its own line; heading and none_text (empty: empty_slot_text)
# with none.
func _list_text(
		heading: String, effects: Array[UnitDetailViewModel.EffectLine], none_text: String = ""
) -> String:
	if effects.is_empty():
		return "%s: %s" % [heading, empty_slot_text if none_text.is_empty() else none_text]
	var lines: PackedStringArray = [heading + ":"]
	for effect: UnitDetailViewModel.EffectLine in effects:
		lines.append("  " + _effect_text(effect))
	return "\n".join(lines)


# effect's line: its carrier's name and its text, with its keywords marked when is_marked (for a
# card's EffectText), else plain (for get_texts()).
func _effect_text(effect: UnitDetailViewModel.EffectLine, is_marked: bool = false) -> String:
	var shown: String = effect.marked_text if is_marked else effect.text
	var text: String = effect_format % [effect.label, shown]
	if effect.charges_left >= 0:
		text += charges_format % [effect.charges_left]
	return text


func _on_header_close_pressed() -> void:
	cancelled.emit()


func _on_header_step_pressed(forward: bool) -> void:
	step_requested.emit(forward)


func _on_body_scroll_changed() -> void:
	scroll_range_changed.emit()


func _on_cell_pressed(index: int) -> void:
	_grid_index = index
	explain_cell(index)
