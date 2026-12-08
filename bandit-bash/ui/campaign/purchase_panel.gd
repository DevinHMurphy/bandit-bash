# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     purchase_panel.gd
# Author:
# Created:  November 20, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name PurchasePanel
extends VBoxContainer
## The Armory's item pane: the entry a card shows ([method show_entry]), its art in its rarity's
## frame, its effects, the units it can be compared on ([CompareUnitChip]s, one per unit that can
## use it), the comparison on the chosen one ([WeaponCompare] for a weapon, [ItemComparison] for
## anything else) and the deals on it, each with its gold; one [Armory] refuses is greyed out and
## says why. An heirloom shows its price alone. Buying ([method open]) moves focus onto the deals.
##
## It emits [signal purchase_chosen] once a deal is pressed; the screen sends the command, which
## checks it again, and a rejection shows here ([method show_problem]). While a deal holds key or
## pad focus, the effects' and comparison's keywords show as one column of tooltips beside the
## pane, each once; with mouse focus, hovering a keyword shows its own.

# ============================================================
# INPUT MAP SETUP:
#   "ui_cancel" -> Esc; pad B [Circle] (read in _input while buying: back to the card, taken
#                  first, so the pause menu doesn't open)
#   "ui_up" / "ui_down" / "ui_accept"                     (not read here: the GUI moves focus
#                  within the deals and presses the focused one); left and right stay put
#   "compare_item" -> C; pad X [Square]  (not read here: the screen calls cycle_unit())
#   Mouse: a click on a chip compares that unit; a click on a deal presses it, buying or not.
# ============================================================

## The player settled the deal: onto [param unit_id] (empty for an heirloom), the replaced item
## traded in when [param is_traded_in].
signal purchase_chosen(unit_id: String, is_traded_in: bool)

## The player backed out of buying: nothing is bought; the pane still shows the entry.
signal cancelled()

# --- Pane step (after show_entry) ---------------------------------------------------------
# PREVIEW:   the entry shown, its deals pressable by mouse only; focus stays on the card.
# DEAL:      an item being bought: focus on its deals. Back (ui_cancel) returns to PREVIEW.
# HEIRLOOM:  an heirloom being bought: focus on its price. Back returns to PREVIEW.
# open() enters DEAL or HEIRLOOM; step_back() and close() return to PREVIEW. A deal ends by
# emitting purchase_chosen; the step stays until the screen closes it, so a rejection shows here.
## What the pane is doing with the entry it shows.
enum Step {
	## Showing it; focus is on its card.
	PREVIEW = 0,
	## Buying an item: focus on its deals.
	DEAL = 1,
	## Buying an heirloom: focus on its price.
	HEIRLOOM = 2,
}

const _CHIP_SCENE: PackedScene = preload("res://ui/campaign/compare_unit_chip.tscn")

## The eyebrow over an heirloom's name, where an item's names its rarity and kind.
@export var heirloom_eyebrow: String = "Heirloom"

## The label before the units that can use a weapon.
@export var wield_title: String = "Can wield it"

## The label before the units that can use any other item.
@export var use_title: String = "Can use it"

## What the pane says where none of the seat's units can use the item, in place of deals.
@export var no_user_text: String = "None of your units can use it."

var _run: CampaignRunState = null
var _seat: int = 0
var _index: int = -1
var _catalog: EffectCatalog.Index = null
var _ids: InstanceIdAllocator = null
var _entry: ArmoryStock.Entry = null
var _definition: ItemDefinition = null
var _unit_id: String = ""
var _step: Step = Step.PREVIEW

# The keyword ids of the column shown on the effects for key or pad focus; empty while none.
var _column_ids: PackedStringArray = []

@onready var _eyebrow_label: Label = %Eyebrow
@onready var _art_slot: ItemArtSlot = %ArtSlot
@onready var _title_label: Label = %Title
@onready var _details_text: EffectText = %Details
@onready var _compare_row: HBoxContainer = %CompareRow
@onready var _chips: HFlowContainer = %Chips
@onready var _weapon_compare: WeaponCompare = %WeaponCompare
@onready var _comparison: ItemComparison = %ItemComparison
@onready var _usable_row: HBoxContainer = %UsableRow
@onready var _usable_title: Label = %UsableTitle
@onready var _usable_by: ItemUsableBy = %UsableBy
@onready var _question_label: Label = %Question
@onready var _choices: VBoxContainer = %Choices
@onready var _problem_label: Label = %Problem


func _ready() -> void:
	get_viewport().gui_focus_changed.connect(_on_viewport_gui_focus_changed)
	visibility_changed.connect(_refresh_keywords)
	# The column sits beside the pane; it follows as a step resizes it.
	item_rect_changed.connect(_details_text.place_tooltips)
	_watch_hover(_details_text)
	_show_nothing()


func _input(event: InputEvent) -> void:
	if not is_buying() or not is_visible_in_tree():
		return
	if not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	step_back()


## Shows stock entry [param index] of [param run]'s Armory as seat [param seat] would buy it,
## from [param catalog], its units named through [param ids], without taking focus. The unit
## compared stays the same while it can use the entry; else the first that can.
func show_entry(
		run: CampaignRunState,
		seat: int,
		index: int,
		catalog: EffectCatalog.Index,
		ids: InstanceIdAllocator
) -> void:
	_run = run
	_seat = seat
	_index = index
	_catalog = catalog
	_ids = ids
	_entry = ArmoryStock.pending(run).entries[index]
	_definition = null if _entry.is_heirloom() else catalog.item(_entry.definition_id)
	_step = Step.PREVIEW
	_problem_label.text = ""
	_title_label.text = ArmoryModel.entry_name(_entry, catalog)
	_art_slot.show_art(ArmoryModel.entry_icon(_entry, catalog))
	_art_slot.frame_token = (
			UiTokens.BORDER if _definition == null
			else ItemArtSlot.rarity_token(_definition.rarity)
	)
	_eyebrow_label.text = _eyebrow()
	_details_text.marked_text = _effects_text()
	_details_text.visible = not _details_text.marked_text.is_empty()
	_show_users()
	_show_chips()
	_show_deals()


## Shows stock entry [param index] as [method show_entry] does and starts buying it: focus moves
## onto its first deal that can be taken. With none, it stays a preview.
func open(
		run: CampaignRunState,
		seat: int,
		index: int,
		catalog: EffectCatalog.Index,
		ids: InstanceIdAllocator
) -> void:
	show_entry(run, seat, index, catalog, ids)
	if _deal_buttons().is_empty():
		return
	_step = Step.HEIRLOOM if _entry.is_heirloom() else Step.DEAL
	_link_deals()


## Stops buying: the pane shows the entry, its deals out of the focus order and the keyword
## column hidden.
func close() -> void:
	_step = Step.PREVIEW
	_link_deals()
	_refresh_keywords()


## Shows [param problem] under the deals, such as the reason a command was rejected.
func show_problem(problem: String) -> void:
	_problem_label.text = problem


## What the pane is doing.
func get_step() -> Step:
	return _step


## Whether an entry is being bought (focus on its deals).
func is_buying() -> bool:
	return _step != Step.PREVIEW


## The index of the stock entry shown; -1 before [method show_entry].
func get_entry_index() -> int:
	return _index


## The weapon comparison, shown for a weapon.
func get_weapon_compare() -> WeaponCompare:
	return _weapon_compare


## The item comparison, shown for an item that isn't a weapon.
func get_comparison() -> ItemComparison:
	return _comparison


## The art slot, framed in the entry's rarity.
func get_art_slot() -> ItemArtSlot:
	return _art_slot


## Who can use the item shown.
func get_usable_by() -> ItemUsableBy:
	return _usable_by


## The units the item can be compared on, in roster order.
func get_chips() -> Array[CompareUnitChip]:
	var chips: Array[CompareUnitChip] = []
	for child: Node in _chips.get_children():
		if child is CompareUnitChip and not child.is_queued_for_deletion():
			chips.append(child as CompareUnitChip)
	return chips


## The unit the item is compared on and bought onto; empty for an heirloom or when none can use
## it.
func get_compared_unit() -> String:
	return _unit_id


## The deals, in order.
func get_choice_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	for child: Node in _choices.get_children():
		if child is Button and not child.is_queued_for_deletion():
			buttons.append(child as Button)
	return buttons


## Stops buying and says so ([signal cancelled]); nothing while previewing.
func step_back() -> void:
	if not is_buying():
		return
	close()
	cancelled.emit()


## Compares the item on [param unit_id], one of [method get_chips]' units, and shows its deals.
## Buying, focus moves onto the first deal again.
func choose_unit(unit_id: String) -> void:
	if _entry == null or _entry.is_heirloom():
		return
	_unit_id = unit_id
	for chip: CompareUnitChip in get_chips():
		chip.set_chosen(chip.unit_id == unit_id)
	_show_deals()


## Compares the item on the next unit that can use it, after the last back to the first.
func cycle_unit() -> void:
	var chips: Array[CompareUnitChip] = get_chips()
	if chips.size() < 2:
		return
	var at: int = 0
	for i: int in chips.size():
		if chips[i].unit_id == _unit_id:
			at = i
	choose_unit(chips[(at + 1) % chips.size()].unit_id)


# Before any entry: an empty art slot and no words.
func _show_nothing() -> void:
	# ASSUMPTION: (P24 388) the Armory's empty slot is the pane's art slot with nothing to show.
	_art_slot.show_empty()
	_eyebrow_label.text = ""
	_title_label.text = ""
	_details_text.visible = false
	_compare_row.visible = false
	_weapon_compare.visible = false
	_comparison.visible = false
	_usable_row.visible = false
	_question_label.visible = false


# The line over the name: an item's rarity and kind, without a weapon's numbers.
func _eyebrow() -> String:
	if _entry.is_heirloom():
		return heirloom_eyebrow
	return ArmoryModel.entry_details(_entry, _catalog).get_slice("\n", 0)


# An heirloom's effect text, or an item's effect lines (a weapon's numbers are its comparison's).
func _effects_text() -> String:
	if _entry.is_heirloom():
		return ArmoryModel.entry_details(_entry, _catalog)
	if _definition == null:
		return ""
	return "\n".join(_definition.describe_marked())


func _show_users() -> void:
	_usable_row.visible = _definition != null
	if _definition == null:
		return
	_usable_title.text = wield_title if _definition is WeaponDefinition else use_title
	_usable_by.show_users(_definition, _run.seat_run(_seat), _catalog, _ids)


# One chip per living unit that can use the item, the compared one chosen.
func _show_chips() -> void:
	for child: Node in _chips.get_children():
		_chips.remove_child(child)
		child.queue_free()
	var seat_run: SeatRun = _run.seat_run(_seat)
	var usable: PackedStringArray = []
	if _definition != null:
		# ASSUMPTION: (P24 384) a chip for each living unit the rules let equip it, none for others.
		for unit: UnitInstance in seat_run.army:
			if not ItemPlacement.equip_problem(
					seat_run, unit.instance_id, _definition, _catalog
			).is_empty():
				continue
			var chip: CompareUnitChip = _CHIP_SCENE.instantiate()
			_chips.add_child(chip)
			chip.show_unit(unit.instance_id, unit.unit_type_id, _unit_name(unit.instance_id))
			chip.pressed.connect(choose_unit.bind(unit.instance_id))
			usable.append(unit.instance_id)
	if not usable.has(_unit_id):
		_unit_id = "" if usable.is_empty() else usable[0]
	for chip: CompareUnitChip in get_chips():
		chip.set_chosen(chip.unit_id == _unit_id)
	_compare_row.visible = not usable.is_empty()


# The comparison and the deals on the compared unit, or an heirloom's price.
func _show_deals() -> void:
	_clear_deals()
	_weapon_compare.visible = false
	_comparison.visible = false
	if _entry.is_heirloom():
		_question_label.text = "It joins your heirlooms."
		_question_label.visible = true
		_add_deal(
				"Buy for %s" % [_gold(Armory.price(_run.seat_run(_seat), _entry, _catalog))], false
		)
		_link_deals()
		return
	_question_label.text = no_user_text
	_question_label.visible = _unit_id.is_empty()
	if _unit_id.is_empty():
		return
	var seat_run: SeatRun = _run.seat_run(_seat)
	var held: ItemInstance = Armory.replaced_item(seat_run, _unit_id, _definition)
	var covered: WeaponDefinition = ArmoryModel.covered_default(
			seat_run, _unit_id, _definition, _catalog
	)
	_show_comparison(held, covered)
	var price: int = Armory.price(seat_run, _entry, _catalog)
	# ASSUMPTION: (P24 395) the game's deal lines and prices, word for word, over the board's.
	if held == null:
		_add_deal("Buy for %d gold" % [price], false)
	else:
		var held_name: String = ArmoryModel.held_name(held, _catalog)
		var value: int = Armory.trade_in_value(seat_run, _unit_id, _definition, _catalog)
		var traded: int = Armory.cost(seat_run, _entry, _unit_id, true, _catalog)
		_add_deal("Trade in %s: %d - %d = %s" % [held_name, price, value, _gold(traded)], true)
		_add_deal("Send %s to the convoy (%d / %d): %s" % [
			held_name, seat_run.convoy.size(), ItemPlacement.convoy_capacity(seat_run, _catalog),
			_gold(price),
		], false)
	_link_deals()


# A weapon against the weapon it replaces (or the default it covers); anything else by kind and
# effects.
func _show_comparison(held: ItemInstance, covered: WeaponDefinition) -> void:
	var before: String = ArmoryModel.before_name(held, covered, _catalog)
	var after: String = ArmoryModel.entry_name(_entry, _catalog)
	# ASSUMPTION: (P24 381) WeaponCompare takes weapons; ItemComparison stays for everything else.
	if _definition is WeaponDefinition:
		var held_weapon: WeaponDefinition = covered
		if held != null:
			held_weapon = _catalog.item(held.definition_id) as WeaponDefinition
		_weapon_compare.visible = true
		_weapon_compare.show_rows(
				WeaponCompareModel.NONE if before == ArmoryModel.NONE else before,
				after,
				WeaponCompareModel.rows(held_weapon, held, _definition as WeaponDefinition)
		)
		return
	_comparison.visible = true
	_comparison.show_comparison(
			before, after, ArmoryModel.comparison_rows(held, _definition, _catalog, covered)
	)
	for text: EffectText in _comparison.get_effect_texts():
		_watch_hover(text)


# A deal, greyed out with the rules' reason when Armory refuses it.
func _add_deal(text: String, is_traded_in: bool) -> void:
	var problem: String = Armory.purchase_problem(
			_run, _seat, _index, _unit_id, is_traded_in, _catalog
	)
	if not problem.is_empty():
		text += " - can't: %s" % [problem]
	var button: Button = Button.new()
	button.text = text
	button.disabled = not problem.is_empty()
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(_on_deal_chosen.bind(is_traded_in))
	_choices.add_child(button)


func _clear_deals() -> void:
	for child: Node in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()


func _deal_buttons() -> Array[Button]:
	var enabled: Array[Button] = []
	for button: Button in get_choice_buttons():
		if not button.disabled:
			enabled.append(button)
	return enabled


# Previewing, the deals take clicks but never focus. Buying, the enabled ones form one column that
# stops at its ends, and the first takes focus.
func _link_deals() -> void:
	var column: Array[Button] = _deal_buttons()
	for button: Button in get_choice_buttons():
		# ASSUMPTION: (P24 385) focus on a card previews; A or Enter moves focus onto the deals.
		button.focus_mode = (
				Control.FOCUS_ALL if is_buying() and not button.disabled else Control.FOCUS_NONE
		)
	if not is_buying() or column.is_empty():
		return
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


func _unit_name(unit_id: String) -> String:
	return CombatResultsModel.unit_name(_ids, _run.seat_run(_seat), unit_id, _catalog)


# Gold as a deal shows it: "52 gold", or "8 gold back" when the trade-in is worth more.
func _gold(amount: int) -> String:
	if amount < 0:
		return "%d gold back" % [-amount]
	return "%d gold" % [amount]


# Shows the keyword column on the effects, beside the pane, while key or pad focus is in the pane,
# and hides it once focus isn't. Meanwhile a hovered keyword, already in the column, shows no
# tooltip of its own. Rebuilds only when the column changed, or when a hover replaced it.
func _refresh_keywords() -> void:
	if not _has_key_focus():
		# Only the column is this pane's to hide: a hovered keyword keeps its tooltip.
		if not _column_ids.is_empty():
			_column_ids = PackedStringArray()
			_details_text.hide_tooltips()
		return
	for text: EffectText in _comparison.get_effect_texts():
		text.hide_tooltips()
	var ids: PackedStringArray = _keyword_ids()
	if ids == _column_ids and _details_text.get_shown_tooltips().size() == ids.size():
		return
	_column_ids = ids
	_details_text.show_tooltips(ids)


# Whether a control in the shown pane holds focus a key or pad gave (not a click's hidden focus).
func _has_key_focus() -> bool:
	if not is_visible_in_tree():
		return false
	var focused: Control = get_viewport().gui_get_focus_owner()
	return focused != null and is_ancestor_of(focused) and focused.has_focus(true)


# The effects' keywords, then the shown item comparison's, each once, in reading order.
func _keyword_ids() -> PackedStringArray:
	var ids: PackedStringArray = (
			_details_text.get_keyword_ids() if _details_text.visible else PackedStringArray()
	)
	if not _comparison.visible:
		return ids
	for text: EffectText in _comparison.get_effect_texts():
		for id: String in text.get_keyword_ids():
			if not ids.has(id):
				ids.append(id)
	return ids


# Connected after text's own handlers, so the column is set again after each hover change.
func _watch_hover(text: EffectText) -> void:
	text.meta_hover_started.connect(_on_effect_text_meta_hover_changed)
	text.meta_hover_ended.connect(_on_effect_text_meta_hover_changed)
	text.mouse_exited.connect(_refresh_keywords)


func _on_deal_chosen(is_traded_in: bool) -> void:
	purchase_chosen.emit(_unit_id, is_traded_in)


func _on_viewport_gui_focus_changed(_control: Control) -> void:
	_refresh_keywords()


func _on_effect_text_meta_hover_changed(_meta: Variant) -> void:
	_refresh_keywords()
