# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     terrain_card.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name TerrainCard
extends PanelContainer
## The tile under the cursor (TerrainCards): the terrain's name with the objective's or a Use
## object's icon after it and who stands there at the right; while tile hints are on, one hint
## line led by the same icon in the mark's colours (Combat options' Tile hints, followed each
## time Apply replaces the settings); the terrain's capsules (Avoid, Armor,
## vs Magic, zeros hidden); and on a door a Sapper's lever could move, its warning. A container
## already opened or searched greys. Terrain gives Avoid and armor, never DEF or RES
## (profiles-and-defense.md, Terrain), so the capsules name armor.[br]
## Draws a [HudViewModel.TileView] [BattleHud] builds as the cursor moves or the board settles;
## holds no rules. Off the map it hides.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## How a hint line is drawn: its box's and text's theme types.
enum HintStyle {
	## A seize tile's gold.
	SEIZE = 0,
	## A defend tile's teal.
	DEFEND = 1,
	## A defend tile an enemy stands on: red.
	DANGER = 2,
	## An open reinforcement point's orange.
	REINFORCE = 3,
	## A closed point, or a container already used: grey.
	CLOSED = 4,
	## A Use object's soft blue.
	USE = 5,
}

# Each objective mark's hint style.
const _MARK_STYLES: Dictionary[ObjectiveTileMark.Kind, HintStyle] = {
	ObjectiveTileMark.Kind.SEIZE: HintStyle.SEIZE,
	ObjectiveTileMark.Kind.DEFEND: HintStyle.DEFEND,
	ObjectiveTileMark.Kind.DEFEND_TAKEN: HintStyle.DANGER,
	ObjectiveTileMark.Kind.POINT_OPEN: HintStyle.REINFORCE,
	ObjectiveTileMark.Kind.POINT_CLOSED: HintStyle.CLOSED,
}

# Each hint style's box and text types, in battle_theme.tres.
const _STYLE_TYPES: Dictionary[HintStyle, Array] = {
	HintStyle.SEIZE: [&"TerrainHintSeize", &"TerrainHintTextSeize"],
	HintStyle.DEFEND: [&"TerrainHintDefend", &"TerrainHintTextDefend"],
	HintStyle.DANGER: [&"TerrainHintDanger", &"TerrainHintTextDanger"],
	HintStyle.REINFORCE: [&"TerrainHintReinforce", &"TerrainHintTextReinforce"],
	HintStyle.CLOSED: [&"TerrainHintClosed", &"TerrainHintTextClosed"],
	HintStyle.USE: [&"TerrainHintUse", &"TerrainHintTextUse"],
}

# Each Use object's icon: the soft-blue lever and chest, else the object glyphs, drawn light grey
# (#D4D9E0) and tinted.
const _USE_ICONS: Dictionary[MapLayout.ObjectKind, Texture2D] = {
	MapLayout.ObjectKind.CHEST: preload("res://assets/icons/battle/tile_use_chest.svg"),
	MapLayout.ObjectKind.LEVER: preload("res://assets/icons/battle/tile_use_lever.svg"),
	MapLayout.ObjectKind.HOUSE: preload("res://assets/icons/intents/object/object_house.svg"),
	MapLayout.ObjectKind.FOOD_SHELF: preload("res://assets/icons/intents/object/object_food.svg"),
	MapLayout.ObjectKind.BOOK_SHELF: preload("res://assets/icons/intents/object/object_books.svg"),
	MapLayout.ObjectKind.WEAPON_RACK: preload("res://assets/icons/intents/object/object_rack.svg"),
	MapLayout.ObjectKind.PASSAGE: preload("res://assets/icons/intents/object/object_passage.svg"),
	MapLayout.ObjectKind.BRAZIER: preload("res://assets/icons/intents/object/object_brazier.svg"),
	# ASSUMPTION: a door has no glyph of its own, so it takes the generic object's (P24 229).
	MapLayout.ObjectKind.DOOR: preload("res://assets/icons/intents/object/object_generic.svg"),
}

# The colour each icon is drawn in: the lever and chest in the Use blue, the glyphs light grey.
const _ICON_SOURCE_BLUE: Color = Color("8fb8ff")
const _ICON_SOURCE_GREY: Color = Color("d4d9e0")

const _SAVE_SERVICE_PATH: NodePath = ^"/root/SaveService"

@export_group("Hints")

## Each Use object's hint: what Using it does and from where (decisions.md 83). [code]%s[/code],
## where present, is a lever's or door's group letter. Drafts for TX2.
@export var use_hints: Dictionary[MapLayout.ObjectKind, String] = {
	MapLayout.ObjectKind.CHEST: "Use it standing here, with a lockpick: an item. Once only.",
	MapLayout.ObjectKind.LEVER: "Use it standing here: opens and closes doors %s.",
	MapLayout.ObjectKind.HOUSE: "Use it standing here: gold or an item. Once only.",
	MapLayout.ObjectKind.FOOD_SHELF: "Use it standing here: an ingredient. Once only.",
	MapLayout.ObjectKind.BOOK_SHELF: "Use it standing here: a rune. Once only.",
	MapLayout.ObjectKind.WEAPON_RACK: "Use it standing here: a weapon. Once only.",
	MapLayout.ObjectKind.PASSAGE: "Use it standing here: go to its other end.",
	MapLayout.ObjectKind.BRAZIER: "Use it from next to it: light or douse it.",
	MapLayout.ObjectKind.DOOR: "Use it from next to it, with a key: open it.",
}

## A lever's hint when it has no group letter.
@export var lever_hint: String = "Use it standing here: opens and closes its doors."

## A door's hint when a lever moves it: [code]%s[/code] the lever's group letter. No key opens it.
@export var lever_door_hint: String = "Lever %s opens and closes it."

## A chest's hint once opened; it greys.
@export var opened_hint: String = "Opened: already used."

## A searched container's hint (house, shelves, weapon rack); it greys.
@export var searched_hint: String = "Searched: already used."

@export_group("Lines")

## The Avoid capsule's label. A 0 Avoid hides the capsule.
@export var avoid_label: String = "Avoid"

## The armor capsule's label: armor against Physical, the terrain's DEF bonus. 0 hides it.
@export var armor_label: String = "Armor"

## The Magic capsule's label: armor against Magic, the terrain's RES bonus. 0 hides it.
@export var magic_label: String = "vs Magic"

## Each capsule's value: [code]%+d[/code] the bonus, signed (a pit's Avoid reads -5).
@export var bonus_format: String = "%+d"

## The occupant at the heading's right with no unit.
@export var empty_text: String = "Empty"

@export_group("")

## Whether the hint line shows: the settings' Tile hints, taken again each time Apply replaces
## them. Off, the icon by the terrain's name still says what the tile is. Tests and captures set
## it once the card is ready.
var are_hints_shown: bool = SettingsData.DEFAULT_TILE_HINTS:
	set(value):
		are_hints_shown = value
		if not is_node_ready():
			return
		show_tile(_view)

var _view: HudViewModel.TileView = null

# The SaveService autoload, reached as a node so this script compiles in --script runs, and the
# settings object last followed: Apply replaces it, so a new one is a change.
var _save_service: Node = null
var _settings_seen: SettingsData = null

@onready var _terrain: Label = %Terrain
@onready var _mark_glyph: BadgeGlyph = %MarkGlyph
@onready var _mark_icon: TextureRect = %MarkIcon
@onready var _occupant: Label = %Occupant
@onready var _hint_box: PanelContainer = %HintBox
@onready var _hint_glyph: BadgeGlyph = %HintGlyph
@onready var _hint_icon: TextureRect = %HintIcon
@onready var _hint: Label = %Hint
@onready var _capsules: Control = %Capsules
@onready var _avoid: Control = %AvoidCapsule
@onready var _armor: Control = %ArmorCapsule
@onready var _magic: Control = %MagicCapsule
@onready var _warning: Label = %Warning


func _ready() -> void:
	_save_service = get_node_or_null(_SAVE_SERVICE_PATH)
	_follow_settings()
	show_tile(_view)


# One reference compared a frame, as Motion does: the settings in effect are only ever replaced.
func _process(_delta: float) -> void:
	_follow_settings()


## Shows [param view]; hides on a tile off the map or a null view. Before the card is ready it
## keeps the view for [method _ready] to draw.
func show_tile(view: HudViewModel.TileView) -> void:
	_view = view
	visible = view != null and view.is_on_map
	if not visible or not is_node_ready():
		return
	_terrain.text = view.terrain_name
	_occupant.text = view.occupant_name if not view.occupant_name.is_empty() else empty_text
	_show_capsule(_avoid, avoid_label, view.avoid)
	_show_capsule(_armor, armor_label, view.defense)
	_show_capsule(_magic, magic_label, view.resistance)
	_capsules.visible = _avoid.visible or _armor.visible or _magic.visible
	_warning.text = view.door_warning
	_warning.visible = not view.door_warning.is_empty()
	if view.objective_mark != null:
		_show_mark(view.objective_mark)
	elif view.use_kind != MapLayout.ObjectKind.NONE:
		_show_use(view)
	else:
		_mark_glyph.visible = false
		_mark_icon.visible = false
		_hint_box.visible = false


## The view shown; null before [method show_tile].
func get_view() -> HudViewModel.TileView:
	return _view


## The heading's two texts, for tests: the terrain's name and the occupant.
func get_texts() -> PackedStringArray:
	return PackedStringArray([_terrain.text, _occupant.text])


## The capsules shown, for tests, such as [code]["Avoid +15", "Armor +1"][/code].
func get_capsule_texts() -> PackedStringArray:
	var shown: PackedStringArray = []
	for capsule: Control in [_avoid, _armor, _magic]:
		if capsule.visible:
			shown.append("%s %s" % [
				(capsule.get_child(0).get_child(0) as Label).text,
				(capsule.get_child(0).get_child(1) as Label).text,
			])
	return shown


## The hint line shown, for tests; empty while hidden.
func get_hint_text() -> String:
	return _hint.text if visible and _hint_box.visible else ""


## The hint box's theme type, for tests; empty while hidden.
func get_hint_type() -> StringName:
	return _hint_box.theme_type_variation if _hint_box.visible else &""


## Whether an icon shows after the terrain's name, for tests.
func is_mark_shown() -> bool:
	return _mark_glyph.visible or _mark_icon.visible


## The door's warning shown, for tests; empty when hidden.
func get_warning_text() -> String:
	return _warning.text if visible and _warning.visible else ""


## The heading label, which [BattleHud] gives a teammate's seat colour.
func get_heading_label() -> Label:
	return _terrain


func _show_capsule(capsule: Control, label: String, value: int) -> void:
	capsule.visible = value != 0
	(capsule.get_child(0).get_child(0) as Label).text = label
	(capsule.get_child(0).get_child(1) as Label).text = bonus_format % [value]


# An objective mark: its glyph in its colour by the name and leading the hint.
func _show_mark(mark: ObjectiveTileMark) -> void:
	var glyph: String = ObjectiveTileMark.GLYPHS[mark.kind]
	var token: StringName = ObjectiveTileMark.COLOR_TOKENS[mark.kind]
	for badge: BadgeGlyph in [_mark_glyph, _hint_glyph]:
		badge.show_glyph(glyph, token)
		badge.is_struck = mark.is_struck()
		badge.visible = true
	_mark_icon.visible = false
	_hint_icon.visible = false
	_show_hint(_MARK_STYLES[mark.kind], mark.hint())


# A Use object: its icon in the Use blue, grey once a container is used, by the name and leading
# the hint.
func _show_use(view: HudViewModel.TileView) -> void:
	var texture: Texture2D = _USE_ICONS.get(view.use_kind, null) as Texture2D
	var target: Color = UiTokens.combat_color(
			UiTokens.TILE_REINFORCE_CLOSED if view.is_use_spent else UiTokens.TILE_USE
	)
	var is_blue: bool = (
			view.use_kind == MapLayout.ObjectKind.CHEST
			or view.use_kind == MapLayout.ObjectKind.LEVER
	)
	var tint: Color = _tint(_ICON_SOURCE_BLUE if is_blue else _ICON_SOURCE_GREY, target)
	for icon: TextureRect in [_mark_icon, _hint_icon]:
		icon.texture = texture
		icon.self_modulate = tint
		icon.visible = texture != null
	_mark_glyph.visible = false
	_hint_glyph.visible = false
	_show_hint(HintStyle.CLOSED if view.is_use_spent else HintStyle.USE, _use_text(view))


func _show_hint(style: HintStyle, text: String) -> void:
	var types: Array = _STYLE_TYPES[style]
	_hint_box.theme_type_variation = types[0]
	_hint.theme_type_variation = types[1]
	_hint.text = text
	_hint_box.visible = are_hints_shown and not text.is_empty()


func _use_text(view: HudViewModel.TileView) -> String:
	if view.is_use_spent:
		return opened_hint if view.use_kind == MapLayout.ObjectKind.CHEST else searched_hint
	var text: String = use_hints.get(view.use_kind, "")
	match view.use_kind:
		MapLayout.ObjectKind.LEVER:
			return lever_hint if view.use_tag.is_empty() else text % [view.use_tag]
		MapLayout.ObjectKind.DOOR:
			if not view.use_tag.is_empty():
				return lever_door_hint % [view.use_tag]
	return text


# Takes Tile hints from the settings in effect when Apply replaced them since the last look; with
# no SaveService (a bare rig) the card keeps its value.
func _follow_settings() -> void:
	if not is_instance_valid(_save_service):
		return
	var settings: SettingsData = _save_service.get(&"settings") as SettingsData
	if settings == null or settings == _settings_seen:
		return
	_settings_seen = settings
	are_hints_shown = settings.are_tile_hints_shown


# The modulate that turns an icon drawn in source into target exactly: per channel, target over
# source, since a single-colour SVG times its modulate gives their product.
static func _tint(source: Color, target: Color) -> Color:
	return Color(target.r / source.r, target.g / source.g, target.b / source.b, target.a)
