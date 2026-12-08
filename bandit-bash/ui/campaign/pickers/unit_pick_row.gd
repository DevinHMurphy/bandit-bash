# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_pick_row.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name UnitPickRow
extends Button
## One unit in a [UnitPicker]: its sprite, its name over a detail line and its [HpBar] (when the
## entry carries HP), and at the right the
## entry's preview of what picking it does, shown only while the row holds focus or the pointer.
## A unit that can't be picked is greyed, says why under its name, and leaves the focus order.
## Pressing it (click, or accept while focused) is the pick; the picker passes it on. Reads no
## input action.

## The unit sprites by unit type.
@export var sprites: UnitSpriteTable = null

## The sprite's width and height.[br]
## [b]Units:[/b] base units. [b]0:[/b] no sprite.
@export_range(0.0, 64.0, 4.0) var sprite_size: float = 40.0:
	set(value):
		sprite_size = value
		if not is_node_ready():
			return
		_sprite.custom_minimum_size = Vector2(sprite_size, sprite_size)

## The entry shown; null before [method show_entry].
var entry: UnitPickEntry = null

@onready var _content: MarginContainer = %Content
@onready var _sprite: TextureRect = %Sprite
@onready var _title_label: Label = %Title
@onready var _detail_label: Label = %Detail
@onready var _hp_bar: HpBar = %HpBar
@onready var _reason_label: Label = %Reason
@onready var _preview_label: Label = %Preview


func _ready() -> void:
	_sprite.custom_minimum_size = Vector2(sprite_size, sprite_size)
	# The refusal reads in the danger text token and the preview in the accent, as the boards
	# draw them; no label type carries either at 14.
	_reason_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.DANGER_TEXT))
	_preview_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.ACCENT))
	_content.minimum_size_changed.connect(fit_content)
	focus_entered.connect(_refresh_preview)
	focus_exited.connect(_refresh_preview)
	mouse_entered.connect(_refresh_preview)
	mouse_exited.connect(_refresh_preview)
	fit_content()


## Shows [param shown]: greyed and out of the focus order when it can't be picked.
func show_entry(shown: UnitPickEntry) -> void:
	entry = shown
	if not is_node_ready():
		push_error("UnitPickRow: show_entry before the row is in the tree - %s" % [shown.id])
		return
	var sprite: Texture2D = null
	if sprites != null and not shown.unit_type_id.is_empty():
		sprite = sprites.sprite_for(shown.unit_type_id)
	_sprite.texture = sprite
	_sprite.visible = sprite_size > 0.0
	_title_label.text = shown.title
	_detail_label.text = shown.detail
	_detail_label.visible = not shown.detail.is_empty()
	_hp_bar.visible = shown.has_hp()
	if shown.has_hp():
		_hp_bar.show_hp(shown.hp, shown.max_hp)
	_reason_label.text = shown.reason
	_reason_label.visible = not shown.reason.is_empty()
	_preview_label.text = shown.preview
	disabled = not shown.is_available()
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	_title_label.theme_type_variation = &"MutedLabel" if disabled else &"BodyLabel"
	_refresh_preview()
	fit_content()


## The row's words as shown, one line each: name, detail, reason, then the preview.
func get_row_text() -> String:
	var lines: PackedStringArray = [_title_label.text]
	for label: Label in [_detail_label, _reason_label]:
		if label.visible:
			lines.append(label.text)
	if not _preview_label.text.is_empty():
		lines.append(_preview_label.text)
	return "\n".join(lines)


## The row's HP bar, for tests; hidden when the entry carries no HP.
func get_hp_bar() -> HpBar:
	return _hp_bar


## Whether the preview shows now, for tests.
func is_preview_shown() -> bool:
	return _preview_label.visible


## Sets the row's least height to its content's now. The button doesn't lay its content out
## itself, so a change to the content's least size calls this a frame later; a layout read in the
## same frame (as tests do) calls it.
func fit_content() -> void:
	custom_minimum_size.y = _content.get_combined_minimum_size().y


# The preview shows while the row holds focus or the pointer, so only the unit being weighed says
# what it would gain.
func _refresh_preview() -> void:
	var is_weighed: bool = has_focus() or is_hovered()
	_preview_label.visible = is_weighed and not _preview_label.text.is_empty() and not disabled
