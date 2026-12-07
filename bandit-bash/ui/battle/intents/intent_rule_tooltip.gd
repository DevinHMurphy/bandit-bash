# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     intent_rule_tooltip.gd
# Author:
# Created:  November 5, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name IntentRuleTooltip
extends Node2D
## An enemy's intent description (CIntentIcons, "Tooltip anatomy"): its name as the heading, its
## action on a tinted row led by the intent's icon (a Use object's by the object's glyph), then
## its song, its signature move and who it could defeat, each a row of its own, and its target
## rule last, muted, with the rule's glyph. No turn order, Block or pin line.[br]
## Drawn at the HUD's size whatever the camera's zoom; its origin is the enemy's tile centre, and
## it sits centred above it. It stays inside the board's [member BattleView.map_area] (its
## [BattleView] ancestor's), or the viewport's visible rect without one: where the top would leave
## it (an enemy in the top row) it sits below instead, [member lift] under the centre, and it
## slides sideways at the left and right edges. [IntentDisplay] shows and hides it.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

# The glyph of each target rule (CIntentIcons, "Target rules"), by ContentIds.TARGET_RULES id.
const RULE_GLYPHS: Dictionary[String, Texture2D] = {
	ContentIds.TARGET_NEAREST_FOE: preload("res://assets/icons/intents/rule/rule_nearest.svg"),
	ContentIds.TARGET_LOWEST_DEFENSE: preload("res://assets/icons/intents/rule/rule_lowdef.svg"),
	ContentIds.TARGET_MOST_WOUNDED_ALLY: preload(
			"res://assets/icons/intents/rule/rule_wounded.svg"
	),
	ContentIds.TARGET_EXPOSED_THEN_LOWEST_HP: preload(
			"res://assets/icons/intents/rule/rule_exposed.svg"
	),
	ContentIds.TARGET_HOLDS_GROUND: preload("res://assets/icons/intents/rule/rule_hold.svg"),
	ContentIds.TARGET_BACK_LINE_ALLY: preload("res://assets/icons/intents/rule/rule_pack.svg"),
	ContentIds.TARGET_MOST_CURSED: preload("res://assets/icons/intents/rule/rule_curse.svg"),
	ContentIds.TARGET_MOST_ALLIES_NEAR: preload("res://assets/icons/intents/rule/rule_allies.svg"),
	ContentIds.TARGET_BACK_LINE_FOES: preload("res://assets/icons/intents/rule/rule_defeat.svg"),
	ContentIds.TARGET_PACK_LOWEST_HP: preload("res://assets/icons/intents/rule/rule_lowhp.svg"),
	ContentIds.TARGET_OBJECTS_FIRST: preload("res://assets/icons/intents/rule/rule_objects.svg"),
}

# A post holder's rule (the Powder Baron, "Guards the throne"), whatever its rule id.
const THRONE_GLYPH: Texture2D = preload("res://assets/icons/intents/rule/rule_throne.svg")

# Both kinds of debris share one glyph.
const DEBRIS_GLYPH: Texture2D = preload("res://assets/icons/intents/object/object_debris.svg")

# The glyph leading a Use object's action line, by MapLayout.ObjectKind; any other object takes
# OBJECT_GLYPH.
const OBJECT_GLYPHS: Dictionary[int, Texture2D] = {
	MapLayout.ObjectKind.CHEST: preload("res://assets/icons/intents/object/object_chest.svg"),
	MapLayout.ObjectKind.HOUSE: preload("res://assets/icons/intents/object/object_house.svg"),
	MapLayout.ObjectKind.FOOD_SHELF: preload("res://assets/icons/intents/object/object_food.svg"),
	MapLayout.ObjectKind.BOOK_SHELF: preload("res://assets/icons/intents/object/object_books.svg"),
	MapLayout.ObjectKind.WEAPON_RACK: preload("res://assets/icons/intents/object/object_rack.svg"),
	MapLayout.ObjectKind.LEVER: preload("res://assets/icons/intents/object/object_lever.svg"),
	MapLayout.ObjectKind.BRAZIER: preload("res://assets/icons/intents/object/object_brazier.svg"),
	MapLayout.ObjectKind.POWDER_KEG: preload("res://assets/icons/intents/object/object_keg.svg"),
	MapLayout.ObjectKind.PASSAGE: preload("res://assets/icons/intents/object/object_passage.svg"),
	MapLayout.ObjectKind.WOODEN_DEBRIS: DEBRIS_GLYPH,
	MapLayout.ObjectKind.STONE_DEBRIS: DEBRIS_GLYPH,
}
const OBJECT_GLYPH: Texture2D = preload("res://assets/icons/intents/object/object_generic.svg")

## How far above the enemy's tile centre the tooltip's bottom edge sits, clear of its token; below
## it instead, the top edge sits as far under the centre.[br]
## [b]Units:[/b] pixels on the board.
@export_range(0.0, 128.0, 1.0) var lift: float = 32.0

## The enemy whose description shows; empty while hidden.
var enemy_id: String = ""

# The canvas transform and bounds the tip was last placed for: the camera moving while it shows
# (a pan, a zoom on a resize) or the map area resizing places it again.
var _placed_for: Transform2D = Transform2D()
var _placed_in: Rect2 = Rect2()
# Whether the panel's refit to its rows is queued for the end of the frame.
var _is_refit_queued: bool = false

@onready var _tip: PanelContainer = %Tip
@onready var _name_label: Label = %NameLabel
@onready var _action_icon: TextureRect = %ActionIcon
@onready var _action_label: Label = %ActionLabel
@onready var _song_row: Control = %SongRow
@onready var _song_label: Label = %SongLabel
@onready var _signature_row: Control = %SignatureRow
@onready var _signature_label: Label = %SignatureLabel
@onready var _defeat_row: Control = %DefeatRow
@onready var _defeat_label: Label = %DefeatLabel
@onready var _rule_row: Control = %RuleRow
@onready var _rule_icon: TextureRect = %RuleIcon
@onready var _rule_label: Label = %RuleLabel


func _ready() -> void:
	_tip.resized.connect(_on_tip_resized)
	_tip.minimum_size_changed.connect(_on_tip_minimum_size_changed)
	hide_rule()


func _process(_delta: float) -> void:
	if not is_inside_tree():
		return
	if get_viewport().get_canvas_transform() != _placed_for or _bounds() != _placed_in:
		_place_tip()


## Shows [param entry]'s description at [param board_position], the enemy's tile centre in the
## board's space; [param kind_icon], its chip's icon, leads the action row unless a map object's
## glyph does.
func show_entry(
		entry: IntentViewModel.Entry, board_position: Vector2, kind_icon: Texture2D = null
) -> void:
	enemy_id = entry.enemy_id
	# ASSUMPTION: (P24 262) the name heads it with no "Acts Nth" tag; the number stays on the line.
	_name_label.text = entry.enemy_name
	_action_icon.texture = action_glyph(entry, kind_icon)
	_action_label.text = entry.action_line
	_show_row(_song_row, _song_label, entry.song_line)
	_show_row(_signature_row, _signature_label, entry.signature_line)
	_show_row(_defeat_row, _defeat_label, entry.defeat_line)
	_show_row(_rule_row, _rule_label, entry.rule_text)
	_rule_icon.texture = rule_glyph(entry)
	# ASSUMPTION: (P24 263) the darkness's "Nearest foe" reads in the darkness's text colour.
	_rule_label.theme_type_variation = (
			&"IntentRuleDarkText" if entry.is_darkness_rule else &"IntentRuleText"
	)
	position = board_position
	visible = true
	set_process(true)
	_place_tip()


## Hides the tooltip.
func hide_rule() -> void:
	enemy_id = ""
	visible = false
	set_process(false)


## The lines shown, top to bottom, one per line: the name, the action, the song, signature and
## defeat lines that show, then the rule; empty while hidden.
func get_text() -> String:
	if not visible:
		return ""
	var lines: PackedStringArray = [_name_label.text, get_action_text()]
	if _rule_row.visible:
		lines.append(_rule_label.text)
	return "\n".join(lines)


## What the enemy will do, one shown row per line: the action, then the song, signature and defeat
## rows that show ([method IntentViewModel.action_lines]); empty while hidden.
func get_action_text() -> String:
	if not visible:
		return ""
	var lines: PackedStringArray = [_action_label.text]
	for row: Array in [
		[_song_row, _song_label], [_signature_row, _signature_label],
		[_defeat_row, _defeat_label],
	]:
		if (row[0] as Control).visible:
			lines.append((row[1] as Label).text)
	return "\n".join(lines)


## The panel, for tests that read its rect.
func get_tip() -> Control:
	return _tip


## The rule glyph shown, for tests.
func get_rule_icon() -> Texture2D:
	return _rule_icon.texture if _rule_row.visible else null


## The icon leading the action row, for tests.
func get_action_icon() -> Texture2D:
	return _action_icon.texture


## The glyph of [param entry]'s target rule: a post holder's throne, else its rule id's; null for
## an id with none.
static func rule_glyph(entry: IntentViewModel.Entry) -> Texture2D:
	if entry.holds_post and not entry.is_darkness_rule:
		return THRONE_GLYPH
	return RULE_GLYPHS.get(entry.rule_id, null)


## The glyph leading [param entry]'s action row: a Use object's object glyph, else
## [param kind_icon].
static func action_glyph(entry: IntentViewModel.Entry, kind_icon: Texture2D) -> Texture2D:
	if entry.object_kind != IntentViewModel.NO_OBJECT:
		return OBJECT_GLYPHS.get(entry.object_kind, OBJECT_GLYPH)
	return kind_icon


func _show_row(row: Control, label: Label, text: String) -> void:
	label.text = text
	row.visible = not text.is_empty()


# ASSUMPTION: (P24 265) centred above the tile, not beside the chip as CIntents draws it.
# The tooltip sits centred above its anchor, however tall its rows make it, or below it where the
# top would leave its bounds ([method _bounds]), then is clamped inside them. It lives on the
# board, so it undoes the camera's zoom to draw at the HUD's size; the bounds are judged in the
# viewport's canvas space, where the tip is as large as its own size.
func _place_tip() -> void:
	if not is_inside_tree():
		_tip.scale = Vector2.ONE
		_tip.position = Vector2(-_tip.size.x * 0.5, -lift - _tip.size.y)
		return
	var canvas: Transform2D = get_viewport().get_canvas_transform()
	_placed_for = canvas
	var zoom: Vector2 = canvas.get_scale()
	zoom = Vector2(maxf(zoom.x, 0.01), maxf(zoom.y, 0.01))
	_tip.scale = Vector2(1.0 / zoom.x, 1.0 / zoom.y)
	var tip_size: Vector2 = _tip.size
	var bounds: Rect2 = _bounds()
	_placed_in = bounds
	var anchor: Vector2 = get_global_transform_with_canvas().origin
	var top_left: Vector2 = Vector2(
			anchor.x - tip_size.x * 0.5, anchor.y - lift * zoom.y - tip_size.y
	)
	if top_left.y < bounds.position.y:
		top_left.y = anchor.y + lift * zoom.y
	# A tip larger than the bounds keeps its top-left corner inside.
	var far_corner: Vector2 = bounds.end - tip_size
	top_left.x = maxf(minf(top_left.x, far_corner.x), bounds.position.x)
	top_left.y = maxf(minf(top_left.y, far_corner.y), bounds.position.y)
	_tip.position = (top_left - anchor) / zoom


func _bounds() -> Rect2:
	return IntentDisplay.map_bounds(self)


func _refit_tip() -> void:
	_is_refit_queued = false
	_tip.reset_size()


# A wrapped row refits a frame later; the tip is placed again for its new size.
func _on_tip_resized() -> void:
	_place_tip()


# A panel never shrinks by itself: rows wrapped while hidden measure one glyph wide and stretch it
# tall, so each change of the rows' height resets it to them, once a frame.
func _on_tip_minimum_size_changed() -> void:
	if _is_refit_queued:
		return
	_is_refit_queued = true
	_refit_tip.call_deferred()
