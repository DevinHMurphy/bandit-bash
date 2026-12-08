# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     reward_card.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name RewardCard
extends Button
## One reward on offer, as the reward boards draw it (270 × 360): an item ([method show_item]), an
## heirloom ([method show_heirloom]) or a recruit ([method show_recruit]). The art slot and name,
## the line under the name, then by kind: a weapon's slot pill and numbers, a recruit's stat block
## and its weapon and trait rows, and the game's effect lines ([EffectText]); at the foot, who can
## wield a weapon, the slot an item goes in, or the army a recruit joins. Heirlooms have no foot.
## Items and Pouch items with no art show the placeholder mark ([ItemArtSlot]). Its rarity look
## is the shared one ([RarityStyle]: the band, frame and line); heirlooms take their tier's.[br]
## Pressing it (click, or accept while focused) asks to take the reward; its panel passes that on.
## Focus lists a weapon's wielders ([method ItemUsableBy.show_names_tip]). Reads no input action.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

## What the card shows.
enum Kind {
	## An item: a weapon, equipment, a trinket or a consumable.
	ITEM = 0,
	## An heirloom.
	HEIRLOOM = 1,
	## A unit to recruit.
	RECRUIT = 2,
}

## A recruit's stat block, in Unit detail's order, two rows of four, each with its short name.
const RECRUIT_STATS: Dictionary[int, String] = {
	CombatValue.Key.HP: "HP",
	CombatValue.Key.STANCE_MAX: "Stance",
	CombatValue.Key.MGT: "MGT",
	CombatValue.Key.SPD: "SPD",
	CombatValue.Key.DEF: "DEF",
	CombatValue.Key.RES: "RES",
	CombatValue.Key.CON: "CON",
	CombatValue.Key.MOVEMENT: "MOV",
}

## How many of [constant RECRUIT_STATS] share a row.
const RECRUIT_COLUMNS: int = 4

## A weapon's numbers, as its details line names them.
const WEAPON_LABELS: PackedStringArray = ["Dmg", "Hit", "Crit", "Rng"]

## The foot's heading over a weapon's wielders.
const WIELD_TITLE: String = "Can wield it"

## The foot of an item that goes in the Equipment slot.
const EQUIPMENT_SLOT_TEXT: String = "Equipment"

## The foot of a trinket or consumable, which go in the Pouch.
const POUCH_SLOT_TEXT: String = "Pouch"

# ASSUMPTION: (P24 444) the board's recruit footers; the game has no per-card line.
## A recruit's foot while the army has room: [code]%d[/code] its size, then its max.
const ARMY_ROOM_FORMAT: String = "Army %d / %d · joins now"

## A recruit's foot while the army is full.
const ARMY_FULL_TEXT: String = "Army full · then choose who leaves"

## A recruit's line under its name: [code]%d[/code] its level.
const RECRUIT_LINE_FORMAT: String = "Unit · level %d"

## An heirloom's line under its name: [code]%s[/code] its tier ("Rare · heirloom").
const HEIRLOOM_LINE_FORMAT: String = "%s · heirloom"

## The card's size, as the boards draw it; the content grows it only if it can't fit.[br]
## [b]Units:[/b] base units. [b]0:[/b] sized by its content alone.
@export var card_size: Vector2 = Vector2(270.0, 360.0):
	set(value):
		card_size = value
		if not is_node_ready():
			return
		fit_content()

## The unit sprites by unit type, for a recruit's art and its weapon row's owner.[br]
## [b]Unset:[/b] a recruit shows the placeholder mark.
@export var sprites: UnitSpriteTable = null

## The name shown, by the last show call; empty before it.
var card_name: String = ""

var _kind: Kind = Kind.ITEM
var _definition: ItemDefinition = null
var _heirloom: HeirloomDefinition = null

@onready var _content: MarginContainer = %Content
@onready var _frame: RarityCardFrame = %Frame
@onready var _art_slot: RarityArtFrame = %ArtSlot
@onready var _name_label: Label = %Name
@onready var _line_label: Label = %Line
@onready var _slot_pill: PanelContainer = %SlotPill
@onready var _numbers: PanelContainer = %Numbers
@onready var _numbers_grid: GridContainer = %NumbersGrid
@onready var _gear_rows: VBoxContainer = %GearRows
@onready var _weapon_row: Label = %WeaponRow
@onready var _trait_row: Label = %TraitRow
@onready var _effects_text: EffectText = %Effects
@onready var _foot: VBoxContainer = %Foot
@onready var _foot_title: Label = %FootTitle
@onready var _foot_value: Label = %FootValue
@onready var _usable_by: ItemUsableBy = %UsableBy


func _ready() -> void:
	_content.minimum_size_changed.connect(fit_content)
	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)
	fit_content()


## Shows the item of [param definition], content id [param definition_id] (its name when the
## catalog lacks it), and who of [param seat_run]'s living units can wield a weapon, read from
## [param catalog] and named through [param ids]. [param seat_run] null: no one is named. Call it
## once the card is in the tree.
func show_item(
		definition: ItemDefinition,
		definition_id: String,
		seat_run: SeatRun = null,
		catalog: EffectCatalog.Index = null,
		ids: InstanceIdAllocator = null,
) -> void:
	if not _is_ready_for(definition_id):
		return
	_kind = Kind.ITEM
	_definition = definition
	_heirloom = null
	card_name = CombatResultsModel.item_name(definition, definition_id)
	_name_label.text = card_name
	var weapon: WeaponDefinition = definition as WeaponDefinition
	var look: RarityStyle.Look = RarityStyle.Look.NONE
	if definition != null:
		look = RarityStyle.look_of(definition.rarity)
		_line_label.text = RarityStyle.line_text(definition.rarity, kind_of(definition))
	else:
		_line_label.text = CombatResultsModel.item_details(definition)
	_show_look(look, weapon == null, item_art(definition))
	_art_slot.show_art(item_art(definition))
	_slot_pill.visible = weapon != null
	_show_numbers(weapon)
	_gear_rows.visible = false
	_show_effects(PackedStringArray() if definition == null else definition.describe_marked())
	_show_item_foot(definition, seat_run, catalog, ids)
	if has_focus():
		_usable_by.show_names_tip()


## Shows the heirloom of [param definition], content id [param heirloom_id] (its name when the
## catalog lacks it): its icon, name, tier and effects; no foot. Call it once the card is in the
## tree.
func show_heirloom(definition: HeirloomDefinition, heirloom_id: String) -> void:
	if not _is_ready_for(heirloom_id):
		return
	_kind = Kind.HEIRLOOM
	_definition = null
	_heirloom = definition
	card_name = heirloom_id if definition == null else definition.display_name
	_name_label.text = card_name
	# ASSUMPTION: (P24 445) the tier names the line, as P24 364 has it, for every tier.
	_line_label.text = HEIRLOOM_LINE_FORMAT % [
		"Heirloom" if definition == null else definition.tier.capitalize(),
	]
	_show_look(
			RarityStyle.Look.NEUTRAL if definition == null
			else RarityStyle.heirloom_look(definition.tier),
			true, null
	)
	_art_slot.show_art(null if definition == null else definition.icon)
	_slot_pill.visible = false
	_numbers.visible = false
	_gear_rows.visible = false
	_show_effects(PackedStringArray() if definition == null else definition.describe_marked())
	_foot.visible = false
	_usable_by.visible = false


## Shows [param offer]'s unit for [param seat_run]'s army, read from [param catalog]: its name as
## the roster shows it ([method RecruitOfferCard.title_of]), level, stat block, the weapon it
## brings and its trait (the trait's text on hover), and whether the army has room. Call it once
## the card is in the tree.
func show_recruit(offer: RecruitOffer, seat_run: SeatRun, catalog: EffectCatalog.Index) -> void:
	if not _is_ready_for(offer.unit.unit_type_id):
		return
	_kind = Kind.RECRUIT
	_definition = null
	_heirloom = null
	var unit: UnitInstance = offer.unit
	card_name = RecruitOfferCard.title_of(unit, catalog)
	_name_label.text = card_name
	# ASSUMPTION: (P24 443) units have no rarity: the line gives the level alone.
	_line_label.text = RECRUIT_LINE_FORMAT % [unit.level]
	_show_look(RarityStyle.Look.NONE, false, null)
	_art_slot.show_art(null if sprites == null else sprites.sprite_for(unit.unit_type_id))
	_slot_pill.visible = false
	_show_stats(unit.stats(catalog))
	_gear_rows.visible = true
	_weapon_row.text = GuildhallModel.brought_weapon(offer, catalog)
	_show_trait(unit, unit.definition(catalog))
	_show_effects(PackedStringArray())
	_usable_by.visible = false
	_foot.visible = seat_run != null
	if seat_run == null:
		return
	var limit: int = RunOperations.max_army_size(seat_run, catalog)
	_foot_title.visible = false
	_foot_value.text = (
			ARMY_ROOM_FORMAT % [seat_run.army.size(), limit] if seat_run.army.size() < limit
			else ARMY_FULL_TEXT
	)


## What the card shows.
func get_kind() -> Kind:
	return _kind


## The item shown; null for an heirloom or a recruit.
func get_definition() -> ItemDefinition:
	return _definition


## The heirloom shown; null for an item or a recruit.
func get_heirloom() -> HeirloomDefinition:
	return _heirloom


## The rarity look shown: the item's, the heirloom's tier's, none for a recruit.
func get_look() -> RarityStyle.Look:
	return _frame.look


## The band, hairline and glow around the card.
func get_card_frame() -> RarityCardFrame:
	return _frame


## Its lines as shown, for tests: name, the line under it, the numbers or stats as "label value",
## the weapon and trait rows, each effect, then the foot.
func get_lines() -> PackedStringArray:
	var lines: PackedStringArray = [_name_label.text, _line_label.text]
	if _slot_pill.visible:
		lines.append(get_slot_pill_text())
	if _numbers.visible:
		lines.append_array(get_number_cells())
	if _gear_rows.visible:
		lines.append_array([_weapon_row.text, _trait_row.text])
	if _effects_text.visible:
		lines.append_array(_effects_text.get_plain_text().split("\n"))
	if _foot.visible:
		lines.append(get_foot_text())
	return lines


## The line under the name, for tests and the rarity styling.
func get_line_text() -> String:
	return _line_label.text


## The weapon slot pill's text; empty while hidden.
func get_slot_pill_text() -> String:
	if not _slot_pill.visible:
		return ""
	var label: Label = _slot_pill.get_child(0) as Label
	return "" if label == null else label.text


## The numbers or stats as "label value", in order; empty while hidden.
func get_number_cells() -> PackedStringArray:
	var cells: PackedStringArray = []
	if not _numbers.visible:
		return cells
	var labels: Array[Node] = _numbers_grid.get_children()
	var columns: int = _numbers_grid.columns
	for row_start: int in range(0, labels.size(), columns * 2):
		for column: int in columns:
			var name_at: int = row_start + column
			var value_at: int = name_at + columns
			if value_at >= labels.size():
				break
			var label: Label = labels[name_at] as Label
			var value: Label = labels[value_at] as Label
			cells.append("%s %s" % [label.text, value.text])
	return cells


## The foot as one line, its heading and value joined by a colon; empty while hidden.
func get_foot_text() -> String:
	if not _foot.visible:
		return ""
	if not _foot_title.visible:
		return _foot_value.text
	return "%s: %s" % [_foot_title.text, _foot_value.text]


## The art slot, framed in the card's look.
func get_art_slot() -> RarityArtFrame:
	return _art_slot


## Who can wield a weapon, at the foot's right; hidden for anything else.
func get_usable_by() -> ItemUsableBy:
	return _usable_by


## The trait row's hover text; empty for anything but a recruit with a trait.
func get_trait_tip() -> String:
	return _trait_row.tooltip_text if _gear_rows.visible else ""


## Sizes the card to [member card_size], or taller while its content needs it. The button doesn't
## lay its content out itself, so a change to the content's least size calls this.
func fit_content() -> void:
	custom_minimum_size = Vector2(
			card_size.x, maxf(card_size.y, _content.get_combined_minimum_size().y)
	)


func _is_ready_for(shown_id: String) -> bool:
	if is_node_ready():
		return true
	push_error("RewardCard: shown before the card is in the tree - %s" % [shown_id])
	return false


# The card's look: look's band, frame and line colour, the art's corners rounded for anything but
# a weapon or a unit, and glyph faint behind the card (P24 409: the item's own icon).
func _show_look(look: RarityStyle.Look, is_rounded: bool, glyph: Texture2D) -> void:
	_frame.look = look
	_frame.glyph = glyph
	_art_slot.look = look
	_art_slot.is_rounded = is_rounded
	# The plain looks keep the out-of-battle muted line; the four rarities write in their colour.
	# ASSUMPTION: (P24 448) out of battle the line is the muted line's 14, not the gear cards' 12.
	var plain: bool = look == RarityStyle.Look.NONE or look == RarityStyle.Look.NEUTRAL
	_line_label.theme_type_variation = &"MutedLabel" if plain else RarityStyle.line_type(look)


# The weapon's numbers in the well; hidden for anything else.
func _show_numbers(weapon: WeaponDefinition) -> void:
	_clear_grid()
	_numbers.visible = weapon != null
	if weapon == null:
		return
	_numbers_grid.columns = WEAPON_LABELS.size()
	var reach: String = (
			str(weapon.range_min) if weapon.range_min >= weapon.range_max
			else "%d–%d" % [weapon.range_min, weapon.range_max]
	)
	var values: PackedStringArray = [
		str(weapon.damage), str(weapon.hit), str(weapon.crit), reach,
	]
	for label: String in WEAPON_LABELS:
		_add_cell(label, &"MutedLabel")
	for value: String in values:
		_add_cell(value, &"StatValueLabel")


# The recruit's stat block: two rows of four, each a row of names over a row of values.
func _show_stats(sheet: StatSheet) -> void:
	_clear_grid()
	_numbers.visible = true
	var keys: Array[int] = []
	keys.assign(RECRUIT_STATS.keys())
	var columns: int = RECRUIT_COLUMNS
	_numbers_grid.columns = columns
	for row_start: int in range(0, keys.size(), columns):
		var row: Array[int] = keys.slice(row_start, row_start + columns)
		for key: int in row:
			_add_cell(RECRUIT_STATS[key], &"MutedLabel")
		for key: int in row:
			_add_cell(str(sheet.get_int(key)), &"StatValueLabel")


func _clear_grid() -> void:
	for child: Node in _numbers_grid.get_children():
		_numbers_grid.remove_child(child)
		child.queue_free()


func _add_cell(text: String, look: StringName) -> void:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = look
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_numbers_grid.add_child(label)


# The trait row's name, and its effect lines as its hover text.
func _show_trait(unit: UnitInstance, unit_type: UnitTypeDefinition) -> void:
	_trait_row.tooltip_text = ""
	if unit_type == null:
		_trait_row.text = "Trait: —"
		return
	if unit_type.trait_name.is_empty():
		_trait_row.text = RecruitOfferCard.NO_TRAIT_TEXT
		return
	_trait_row.text = "Trait: %s" % [unit_type.trait_label(unit.is_upgraded)]
	var lines: PackedStringArray = []
	for effect: EffectDefinition in unit.trait_effects(unit_type):
		if effect != null:
			lines.append(effect.describe())
	_trait_row.tooltip_text = "\n".join(lines)


func _show_effects(lines: PackedStringArray) -> void:
	_effects_text.marked_text = "\n".join(lines)
	_effects_text.visible = not lines.is_empty()


# A weapon's wielders, or the slot any other item goes in.
func _show_item_foot(
		definition: ItemDefinition,
		seat_run: SeatRun,
		catalog: EffectCatalog.Index,
		ids: InstanceIdAllocator,
) -> void:
	_foot.visible = definition != null
	_usable_by.visible = false
	if definition == null:
		return
	if not definition is WeaponDefinition:
		_foot_title.visible = false
		_foot_value.text = (
				EQUIPMENT_SLOT_TEXT if definition is EquipmentDefinition else POUCH_SLOT_TEXT
		)
		return
	_foot_title.visible = true
	_foot_title.text = WIELD_TITLE
	_foot_value.text = ""
	_foot.visible = seat_run != null and catalog != null
	if not _foot.visible:
		return
	var names: PackedStringArray = []
	for unit: UnitInstance in ItemUsableBy.wielders(definition, seat_run, catalog):
		names.append(CombatResultsModel.unit_name(ids, seat_run, unit.instance_id, catalog))
	_foot_value.text = _usable_by.no_unit_text if names.is_empty() else ", ".join(names)
	_usable_by.show_users(definition, seat_run, catalog, ids)
	_usable_by.visible = not names.is_empty()


func _on_focus_entered() -> void:
	_usable_by.show_names_tip()


func _on_focus_exited() -> void:
	_usable_by.hide_tip()


## The kind [RarityStyle] writes after the rarity, as Unit detail's gear cards write it: a
## weapon's type ("lance") or "staff", equipment's category or "equipment", "trinket" or
## "consumable".
static func kind_of(definition: ItemDefinition) -> String:
	var weapon: WeaponDefinition = definition as WeaponDefinition
	if weapon != null:
		return "staff" if weapon is StaffDefinition else weapon.weapon_type.to_lower()
	var equipment: EquipmentDefinition = definition as EquipmentDefinition
	if equipment != null:
		return "equipment" if equipment.category.is_empty() else equipment.category
	return "consumable" if definition is ConsumableDefinition else "trinket"


## The art an item's card draws: its icon, or null (the placeholder mark) for a trinket or a
## consumable, whose sprites are stand-ins until the art pass gives them their own.
static func item_art(definition: ItemDefinition) -> Texture2D:
	if definition == null or definition is TrinketDefinition or definition is ConsumableDefinition:
		return null
	return definition.icon
