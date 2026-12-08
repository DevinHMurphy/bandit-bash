# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     default_weapon_entry.gd
# Author:
# Created:  December 2, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name DefaultWeaponEntry
extends HBoxContainer
## A unit's default weapon as campaign screens show it ([method UnitInstance.default_weapon]): its
## icon and name greyed (the theme's disabled icon alpha, [code]MutedLabel[/code]) with the
## [DefaultTag], then any trailing words. A child of a [Button] lies over it, inside the button's
## margins, and grows it to fit; deeper inside a button's own content, that content lays it out.
## The nearest button above it gives it focus and presses. While the
## button is pointed at, or holds key or pad focus, its [GameTooltip] says what a default is. It
## never takes the mouse or focus itself and offers no item action: no price, no scrap.
##
## @tutorial(Default weapon plan): docs/plans/2026-12-02-default-weapon.md

## A default's name in words, where a line names it: "Simple Sword (default)".
const NAME_FORMAT: String = "%s (default)"

## The tooltip's first line: what a default is (the plan's wording).
const TIP_TEXT: String = (
		"Default weapon: in hand whenever the slot is empty. It can't be moved, scrapped or traded."
)

## The tooltip's footer: the slot it fills.
const TIP_FOOTER: String = "Weapon"

## The icon's side, so it fits a 36-unit slot inside the button's 8-unit top and bottom margins.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] no icon.
@export_range(0.0, 64.0, 1.0) var icon_size: float = 20.0:
	set(value):
		icon_size = value
		if not is_node_ready():
			return
		_icon.custom_minimum_size = Vector2(icon_size, icon_size)

## The space between the owning button and its tooltip, as [ItemUsableBy]'s.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] the tooltip touches the button.
@export_range(0.0, 32.0, 1.0) var tooltip_gap: float = 4.0

# The weapon shown; null before show_weapon().
var _weapon: WeaponDefinition = null
# Whether the mouse is over the owning button: Button.is_hovered() still reads true while its
# mouse_exited is emitted, so the entry keeps its own.
var _is_pointed: bool = false

@onready var _icon: TextureRect = %Icon
@onready var _name: Label = %WeaponName
@onready var _tag: DefaultTag = %Tag
@onready var _trail: Label = %Trail
@onready var _tooltip: GameTooltip = %Tooltip


func _ready() -> void:
	_icon.custom_minimum_size = Vector2(icon_size, icon_size)
	_icon.modulate = Color(1.0, 1.0, 1.0, UiTokens.DISABLED_ALPHA)
	_tooltip.visible = false
	minimum_size_changed.connect(_fit_owner)
	visibility_changed.connect(_on_visibility_changed)
	var button: Button = _owner_button()
	if button == null:
		return
	button.mouse_entered.connect(_on_button_pointed.bind(true))
	button.mouse_exited.connect(_on_button_pointed.bind(false))
	button.focus_entered.connect(_refresh_tip)
	button.focus_exited.connect(_refresh_tip)
	_fit_owner()


## Shows [param weapon], greyed, with the tag, then [param trail] (such as ", on Sellsword");
## empty shows none.
func show_weapon(weapon: WeaponDefinition, trail: String = "") -> void:
	_weapon = weapon
	_icon.texture = null if weapon == null else weapon.icon
	_icon.visible = icon_size > 0.0
	_name.text = "" if weapon == null else weapon.display_name
	_trail.text = trail
	_trail.visible = not trail.is_empty()
	_fit_owner()
	_refresh_tip()


## The weapon's name as shown, for tests.
func get_weapon_name() -> String:
	return _name.text


## The trailing words, empty for none, for tests.
func get_trail_text() -> String:
	return _trail.text if _trail.visible else ""


## Whether the icon and name are greyed, for tests.
func is_greyed() -> bool:
	return (
			_icon.modulate.a < 1.0 and _name.theme_type_variation == &"MutedLabel"
	)


## Whether the [DefaultTag] shows, for tests.
func is_tag_shown() -> bool:
	return _tag.is_visible_in_tree()


## The tooltip, for tests.
func get_tip() -> GameTooltip:
	return _tooltip


## Every word it shows, name then tag then trail, for tests and layout checks.
func get_text() -> String:
	var parts: PackedStringArray = [_name.text, _tag.text]
	if _trail.visible:
		parts.append(_trail.text)
	return " ".join(parts)


# The button that owns it: the nearest Button above it; null when none is.
func _owner_button() -> Button:
	var node: Node = get_parent()
	while node != null and not node is Button:
		node = node.get_parent()
	return node as Button


# Lies over the owning button inside its margins, the button's text cleared, and grows the button
# to hold it. Inside the button's own content (a GearSlotButton's), that content lays it out.
func _fit_owner() -> void:
	var button: Button = _owner_button()
	if button == null or button != get_parent() or not is_node_ready():
		return
	var box: StyleBox = button.get_theme_stylebox(&"normal")
	var left: float = box.get_margin(SIDE_LEFT)
	var top: float = box.get_margin(SIDE_TOP)
	var right: float = box.get_margin(SIDE_RIGHT)
	var bottom: float = box.get_margin(SIDE_BOTTOM)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = left
	offset_top = top
	offset_right = -right
	offset_bottom = -bottom
	if not visible:
		return
	var needed: Vector2 = get_combined_minimum_size() + Vector2(left + right, top + bottom)
	button.custom_minimum_size = Vector2(
			maxf(button.custom_minimum_size.x, needed.x),
			maxf(button.custom_minimum_size.y, needed.y)
	)


# Shows the tooltip while the shown entry's button is pointed at or holds key or pad focus.
func _refresh_tip() -> void:
	var button: Button = _owner_button()
	var is_wanted: bool = (
			button != null and _weapon != null and is_visible_in_tree()
			and (_is_pointed or button.has_focus(true))
	)
	if not is_wanted:
		_tooltip.visible = false
		return
	_tooltip.show_tip(
			_weapon.display_name,
			"%s\n%s" % [TIP_TEXT, CombatResultsModel.item_details(_weapon)],
			TIP_FOOTER,
			true
	)
	_tooltip.visible = true
	_place_tip()
	# The tooltip refits a frame later when its text wraps; place it again then.
	_place_tip.call_deferred()


# Under the button, or over it when there is no room under, kept on screen.
func _place_tip() -> void:
	var button: Button = _owner_button()
	if button == null or not is_instance_valid(_tooltip) or not _tooltip.visible:
		return
	var screen: Vector2 = get_viewport_rect().size
	var rect: Rect2 = button.get_global_rect()
	var at: Vector2 = Vector2(rect.position.x, rect.end.y + tooltip_gap)
	if at.y + _tooltip.size.y > screen.y:
		at.y = rect.position.y - _tooltip.size.y - tooltip_gap
	at.x = clampf(at.x, 0.0, maxf(screen.x - _tooltip.size.x, 0.0))
	at.y = clampf(at.y, 0.0, maxf(screen.y - _tooltip.size.y, 0.0))
	_tooltip.global_position = at


func _on_button_pointed(is_pointed: bool) -> void:
	_is_pointed = is_pointed
	_refresh_tip()


func _on_visibility_changed() -> void:
	_fit_owner()
	_refresh_tip()


## [param weapon]'s name as a line names a default: [constant NAME_FORMAT]. Empty for null.
static func named(weapon: WeaponDefinition) -> String:
	return "" if weapon == null else NAME_FORMAT % [weapon.display_name]
