# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     weapon_pick_row.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name WeaponPickRow
extends Button
## One weapon in a [WeaponPicker]: its icon (a [RewardIcon]: the placeholder mark while it has no
## art), its name over its profile line, and at the right the [DefaultTag] for a showing default,
## then who holds it with their sprite. A default's name is greyed and tagged, yet it can be picked;
## a weapon that can't be picked is greyed, says why under its name, and leaves the focus order.
## While it holds key or pad focus or the pointer, an entry with tip text shows it in a
## [GameTooltip] under the row. Pressing it is the pick; the picker passes it on. Reads no input
## action.

# The holder's sprite beside the icon, as a share of the icon's side: the board's 32 beside 40.
const _HOLDER_SHARE: float = 0.8

## The space between the row and its tooltip, as [DefaultWeaponEntry]'s.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] the tooltip touches the row.
@export_range(0.0, 32.0, 1.0) var tooltip_gap: float = 4.0

## The unit sprites by unit type, for the holder.
@export var sprites: UnitSpriteTable = null

## The icon's width and height; the holder's sprite is four fifths of it.[br]
## [b]Units:[/b] base units. [b]0:[/b] no icon or sprite.
@export_range(0.0, 64.0, 4.0) var icon_size: float = 40.0:
	set(value):
		icon_size = value
		if not is_node_ready():
			return
		_apply_sizes()

## The entry shown; null before [method show_entry].
var entry: WeaponPickEntry = null

# Whether the mouse is over the row: Button.is_hovered() still reads true while its mouse_exited
# is emitted, so the row keeps its own.
var _is_pointed: bool = false

@onready var _content: MarginContainer = %Content
@onready var _tooltip: GameTooltip = %Tooltip
@onready var _icon: RewardIcon = %Icon
@onready var _title_label: Label = %Title
@onready var _detail_label: Label = %Detail
@onready var _reason_label: Label = %Reason
@onready var _tag: DefaultTag = %DefaultTag
@onready var _holder_sprite: TextureRect = %HolderSprite
@onready var _holder_label: Label = %Holder


func _ready() -> void:
	_apply_sizes()
	# The refusal reads in the danger text token, as the boards draw it; no label type carries it.
	_reason_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.DANGER_TEXT))
	_content.minimum_size_changed.connect(fit_content)
	_tooltip.visible = false
	mouse_entered.connect(_on_pointed.bind(true))
	mouse_exited.connect(_on_pointed.bind(false))
	focus_entered.connect(_refresh_tip)
	focus_exited.connect(_refresh_tip)
	visibility_changed.connect(_refresh_tip)
	fit_content()


## Shows [param shown]: a default greyed and tagged; greyed and out of the focus order when it
## can't be picked.
func show_entry(shown: WeaponPickEntry) -> void:
	entry = shown
	if not is_node_ready():
		push_error("WeaponPickRow: show_entry before the row is in the tree - %s" % [shown.id])
		return
	_icon.texture = shown.icon
	_title_label.text = shown.title
	_detail_label.text = shown.detail
	_detail_label.visible = not shown.detail.is_empty()
	_reason_label.text = shown.reason
	_reason_label.visible = not shown.reason.is_empty()
	_tag.visible = shown.is_default
	var sprite: Texture2D = null
	if sprites != null and not shown.holder_type_id.is_empty():
		sprite = sprites.sprite_for(shown.holder_type_id)
	_holder_sprite.texture = sprite
	_holder_sprite.visible = sprite != null and icon_size > 0.0
	_holder_label.text = shown.holder_text
	_holder_label.visible = not shown.holder_text.is_empty()
	disabled = not shown.is_available()
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	var is_greyed: bool = disabled or shown.is_default
	_title_label.theme_type_variation = &"MutedLabel" if is_greyed else &"BodyLabel"
	fit_content()
	_refresh_tip()


## The row's words as shown, one line each: name, the Default tag, profile, reason, holder.
func get_row_text() -> String:
	var lines: PackedStringArray = [_title_label.text]
	if _tag.visible:
		lines.append(_tag.text)
	for label: Label in [_detail_label, _reason_label, _holder_label]:
		if label.visible:
			lines.append(label.text)
	return "\n".join(lines)


## Whether the [DefaultTag] shows, for tests.
func is_tagged() -> bool:
	return _tag.visible


## The tooltip, for tests.
func get_tip() -> GameTooltip:
	return _tooltip


## Sets the row's least height to its content's now. The button doesn't lay its content out
## itself, so a change to the content's least size calls this a frame later; a layout read in the
## same frame (as tests do) calls it.
func fit_content() -> void:
	custom_minimum_size.y = _content.get_combined_minimum_size().y


func _apply_sizes() -> void:
	_icon.custom_minimum_size = Vector2(icon_size, icon_size)
	_icon.visible = icon_size > 0.0
	_holder_sprite.custom_minimum_size = Vector2(icon_size, icon_size) * _HOLDER_SHARE


# Shows the entry's tooltip while the row is pointed at or holds key or pad focus.
func _refresh_tip() -> void:
	var is_wanted: bool = (
			entry != null and not entry.tip_text.is_empty() and is_visible_in_tree()
			and (_is_pointed or has_focus(true))
	)
	if not is_wanted:
		_tooltip.visible = false
		return
	_tooltip.show_tip(entry.title, entry.tip_text, entry.tip_footer, entry.is_default)
	_tooltip.visible = true
	_place_tip()
	# The tooltip refits a frame later when its text wraps; place it again then.
	_place_tip.call_deferred()


# Under the row, or over it when there is no room under, kept on screen.
func _place_tip() -> void:
	if not is_instance_valid(_tooltip) or not _tooltip.visible or not is_inside_tree():
		return
	var screen: Vector2 = get_viewport_rect().size
	var rect: Rect2 = get_global_rect()
	var at: Vector2 = Vector2(rect.position.x, rect.end.y + tooltip_gap)
	if at.y + _tooltip.size.y > screen.y:
		at.y = rect.position.y - _tooltip.size.y - tooltip_gap
	at.x = clampf(at.x, 0.0, maxf(screen.x - _tooltip.size.x, 0.0))
	at.y = clampf(at.y, 0.0, maxf(screen.y - _tooltip.size.y, 0.0))
	_tooltip.global_position = at


func _on_pointed(is_pointed: bool) -> void:
	_is_pointed = is_pointed
	_refresh_tip()
