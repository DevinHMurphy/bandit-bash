# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     hp_bar.gd
# Author:
# Created:  November 6, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name HpBar
extends Control
## The one HP bar, for every screen (BarsReference): HP, then Block right after it on one scale
## that is max HP long, or HP + Block when that is larger, so it never wraps; a divider every
## [constant SEGMENT_HP] HP of that scale over fill and track alike.[br]
## [b]Changes pulse, never stripe:[/b] a forecast's change ([method show_preview]) and the
## darkness's next hurt ([method show_darkness], which never touches Block) are drawn solid in
## their colour and pulse; reduced motion holds them at [member reduced_level]. A defeat turns the
## loss red and glows the bar; a hit that takes no HP is Blocked. With [member are_chips_shown]
## the Defeated (Destroyed), or Blocked chip sits centred on the bar.[br]
## [b]The number[/b] ([member is_number_shown]) sits before the bar: the HP now, or the HP a
## change leaves, green for a gain and red for a loss, flashing. It holds no rules.
##
## @tutorial(Bars): docs/design/ui-redesign/revision-5.md

## The chip a forecast puts on the bar.
enum Chip {
	## No chip.
	NONE = 0,
	## The forecast ends a unit at 0 HP.
	DEFEATED = 1,
	## The forecast ends an object at 0 HP ([member is_object]).
	DESTROYED = 2,
	## The forecast's hit takes Block but no HP.
	BLOCKED = 3,
}

## HP per segment: a divider sits at every multiple of it along the bar's scale.
const SEGMENT_HP: int = 10

# Each chip's icon and its theme types: the chip's panel, then its text.
const _CHIP_ICONS: Dictionary[Chip, Texture2D] = {
	Chip.DEFEATED: preload("res://assets/icons/battle/chip_defeated_skull.svg"),
	Chip.DESTROYED: preload("res://assets/icons/battle/chip_destroyed.svg"),
	Chip.BLOCKED: preload("res://assets/icons/battle/block_shield.svg"),
}
const _CHIP_TYPES: Dictionary[Chip, Array] = {
	Chip.DEFEATED: [&"BarChipDefeated", &"BarChipText"],
	Chip.DESTROYED: [&"BarChipDefeated", &"BarChipText"],
	Chip.BLOCKED: [&"BarChipBlocked", &"BarChipTextDark"],
}

# The glow around a defeat's bar: each ring's distance out, in units, and its alpha at full pulse.
const _GLOW_RINGS: Array[Vector2] = [Vector2(2.0, 1.0), Vector2(3.0, 0.45), Vector2(4.0, 0.2)]

## The HP fill's colour token ([method UiTokens.combat_color]); [method show_fill] overrides it
## with a seat's colour.
@export var fill_token: StringName = UiTokens.COMBAT_ALLY

## The dividers' width, drawn at the end of each segment in the screen colour.[br]
## [b]Units:[/b] pixels at the bar's scale: 2.0 on panels, 1.0 on map tokens. [b]0.0:[/b] none.
@export_range(0.0, 4.0, 0.5) var divider_width: float = 2.0:
	set(value):
		divider_width = value
		queue_redraw()

## The bar's height, centred in the control, so a forecast slot taller than the bar keeps its
## height whether or not a chip shows.[br]
## [b]Units:[/b] pixels at the bar's scale. [b]0.0:[/b] the control's full height.
@export_range(0.0, 32.0, 0.5) var bar_height: float = 0.0:
	set(value):
		bar_height = value
		queue_redraw()

## Whether a forecast's chip (Defeated, Destroyed, Blocked) shows on the bar, and a defeat's glow
## around it. Off on map tokens, too small for either; the token marks a defeat on its tile.
@export var are_chips_shown: bool = false

## Whether the bar is an object's, whose defeat reads Destroyed rather than Defeated.
@export var is_object: bool = false

@export_group("Number")

## Whether the HP number shows, right-aligned before the bar's left end, as on a unit's band.
## Applied at ready.
@export var is_number_shown: bool = false

## Whether the number also shows the maximum, as [code]14/22[/code].[br]
## [b]Off:[/b] only the HP, as [code]14[/code].
@export var is_maximum_shown: bool = true:
	set(is_shown):
		is_maximum_shown = is_shown
		if not is_node_ready():
			return
		_show_number()

## The number's width, ending [member number_gap] before the bar.[br]
## [b]Units:[/b] pixels at the bar's scale.
@export_range(8.0, 48.0, 1.0) var number_width: float = 16.0

## The gap between the number and the bar.[br]
## [b]Units:[/b] pixels at the bar's scale. [b]0.0:[/b] the number touches the bar.
@export_range(0.0, 8.0, 0.5) var number_gap: float = 1.0

@export_group("Pulse")

## One pulse: from full to [member flash_low] and back (BarsReference: 1 s).[br]
## [b]Units:[/b] seconds.
@export_range(0.1, 4.0, 0.05) var flash_period: float = 1.0

## The opacity a changed part fades to mid-pulse. [b]1.0:[/b] no visible pulse.
@export_range(0.0, 1.0, 0.05) var flash_low: float = 0.25

## The opacity a changed part holds at under reduced motion, where nothing pulses.
@export_range(0.0, 1.0, 0.05) var reduced_level: float = 0.55

@export_group("")

## HP now.
var hp: int = 0

## Maximum HP; never below 1.
var max_hp: int = 1

## Block now.
var block: int = 0

## The HP the open forecast leaves; -1 while none is open.
var preview_after: int = -1

## The Block the open forecast leaves; -1 while none is open or it leaves Block whole.
var block_after: int = -1

## The HP the darkness leaves the unit when it next hurts it; -1 while it won't.
var darkness_after: int = -1

## The defeat's odds the Defeated chip carries, such as [code]64%[/code]; empty for none.
var defeat_odds: String = ""

# The pulse: 1.0 full, flash_low mid-pulse; reduced_level under reduced motion.
var _flash_level: float = 1.0:
	set(level):
		_flash_level = level
		queue_redraw()
		_apply_number_flash()

var _flash_tween: Tween = null
var _fill_color: Color = Color.WHITE
var _is_fill_set: bool = false

@onready var _number: Label = %Number
@onready var _chip: PanelContainer = %Chip
@onready var _chip_icon: TextureRect = %ChipIcon
@onready var _chip_text: Label = %ChipText


func _ready() -> void:
	_number.visible = is_number_shown
	_number.offset_left = -number_width - number_gap
	_number.offset_right = -number_gap
	var motion: Node = _motion()
	if motion != null:
		motion.connect(&"reduced_changed", _on_motion_reduced_changed)
	_show_number()
	_show_chip()


func _draw() -> void:
	var bar: Rect2 = bar_rect()
	if not bar.has_area():
		return
	# ASSUMPTION: the empty track is combat_chip, nearest to the board's #2A3038 (P24 221).
	draw_rect(bar, UiTokens.combat_color(UiTokens.COMBAT_CHIP))
	var hp_end: int = maxi(hp, _hp_after())
	_draw_span(bar, 0, mini(hp, _hp_after()), _fill(), 1.0)
	_draw_span(bar, mini(hp, _hp_after()), hp_end, _change_color(), _flash_level)
	var block_color: Color = UiTokens.combat_color(UiTokens.COMBAT_BLOCK)
	var kept_block: int = mini(block, _block_after())
	_draw_span(bar, hp_end, hp_end + kept_block, block_color, 1.0)
	_draw_span(bar, hp_end + kept_block, hp_end + maxi(block, _block_after()), block_color,
			_flash_level)
	_draw_dividers(bar)
	# A token marks a defeat on its tile instead of its bar.
	if is_defeat() and are_chips_shown:
		_draw_glow(bar, UiTokens.combat_color(UiTokens.BAR_DEFEAT))


## Shows [param current] HP of [param maximum]; HP is never shown below 0, and a maximum below 1
## is drawn as 1. An open forecast or darkness keeps pulsing toward its HP after.
func show_hp(current: int, maximum: int) -> void:
	max_hp = maxi(maximum, 1)
	hp = maxi(current, 0)
	if darkness_after >= 0:
		darkness_after = mini(darkness_after, hp)
	_refresh()


## Shows [param amount] Block after the HP.
func show_block(amount: int) -> void:
	block = maxi(amount, 0)
	_refresh()


## Fills the HP in [param color] (a seat's), in place of [member fill_token]'s.
func show_fill(color: Color) -> void:
	_fill_color = color
	_is_fill_set = true
	queue_redraw()


## While a forecast is open: pulses the HP from now to [param after] and the Block to
## [param after_block] (-1: Block stays whole); [param odds] goes on the Defeated chip. A
## forecast that changes neither shows nothing; every bar shown at once pulses together.
func show_preview(after: int, after_block: int = -1, odds: String = "") -> void:
	var clamped: int = maxi(after, 0)
	var new_block: int = -1 if after_block < 0 else maxi(after_block, 0)
	if clamped == hp and (new_block < 0 or new_block == block):
		clear_preview()
		return
	preview_after = clamped
	block_after = new_block
	defeat_odds = odds
	_refresh()


## Shows no forecast.
func clear_preview() -> void:
	preview_after = -1
	block_after = -1
	defeat_odds = ""
	_refresh()


## Whether a forecast's change shows.
func is_previewing() -> bool:
	return preview_after >= 0


## Pulses in the darkness's colour the HP from now down to [param after] (clamped to 0 and the HP
## now), what it takes when it next hurts the unit. Block stays whole: the darkness never takes it.
func show_darkness(after: int) -> void:
	# ASSUMPTION: Block stays whole, as the game rules, not taken as MapUnits7 draws (P24 223).
	var clamped: int = clampi(after, 0, hp)
	darkness_after = -1 if clamped == hp else clamped
	_refresh()


## Shows no darkness.
func clear_darkness() -> void:
	darkness_after = -1
	_refresh()


## Whether the darkness's next hurt shows.
func is_darkness_shown() -> bool:
	return darkness_after >= 0


## Whether the open forecast ends a living unit or object at 0 HP.
func is_defeat() -> bool:
	return is_previewing() and preview_after == 0 and hp > 0


## Whether the open forecast's hit takes Block but no HP.
func is_blocked() -> bool:
	return is_previewing() and preview_after == hp and hp > 0 and _block_after() < block


## The chip the open forecast earns, shown or not ([member are_chips_shown]).
func get_chip() -> Chip:
	if is_defeat():
		return Chip.DESTROYED if is_object else Chip.DEFEATED
	if is_blocked():
		return Chip.BLOCKED
	return Chip.NONE


## The chip shown on the bar; [constant Chip.NONE] while none shows.
func get_shown_chip() -> Chip:
	return get_chip() if _chip.visible else Chip.NONE


## The chip's text as drawn, capitals included; empty while none shows.
func get_chip_text() -> String:
	return _chip_text.text.to_upper() if _chip.visible else ""


## The chip panel, for tests that check where it sits.
func get_chip_panel() -> PanelContainer:
	return _chip


## The bar's scale in HP: max HP, or HP + Block when larger, either side of a forecast.
func scale_total() -> int:
	return maxi(max_hp, maxi(hp, _hp_after()) + maxi(block, _block_after()))


## Where the bar is drawn: the control's width, [member bar_height] tall and centred.
func bar_rect() -> Rect2:
	var height: float = size.y if bar_height <= 0.0 else minf(bar_height, size.y)
	return Rect2(0.0, (size.y - height) * 0.5, size.x, height)


## The x of each divider's right edge, left to right, in the bar's own units.
func divider_positions() -> PackedFloat32Array:
	var positions: PackedFloat32Array = []
	var total: int = scale_total()
	var bar: Rect2 = bar_rect()
	var mark: int = SEGMENT_HP
	while mark < total:
		positions.append(bar.position.x + bar.size.x * float(mark) / float(total))
		mark += SEGMENT_HP
	return positions


## Where [param from] HP to [param to] HP of the scale is drawn ([method scale_total]).
func span_rect(from: int, to: int) -> Rect2:
	var bar: Rect2 = bar_rect()
	var total: float = float(scale_total())
	var left: float = bar.position.x + bar.size.x * float(mini(from, to)) / total
	var right: float = bar.position.x + bar.size.x * float(maxi(from, to)) / total
	return Rect2(left, bar.position.y, right - left, bar.size.y)


## Where the Block is drawn, kept and changed together: right after the HP. Empty with none.
func block_rect() -> Rect2:
	var hp_end: int = maxi(hp, _hp_after())
	var most: int = maxi(block, _block_after())
	if most <= 0:
		return Rect2()
	return span_rect(hp_end, hp_end + most)


## Where the changed HP is drawn, the forecast's or the darkness's. Empty with no change.
func change_rect() -> Rect2:
	if _hp_after() == hp:
		return Rect2()
	return span_rect(hp, _hp_after())


## The colour the changed HP is drawn in: green for a gain, the defeat's red, the darkness's
## purple, else the fill's own.
func change_color() -> Color:
	return _change_color()


## How opaque the changed parts are now: 1.0 full, [member flash_low] mid-pulse,
## [member reduced_level] under reduced motion.
func get_flash_level() -> float:
	return _flash_level


## The pulse's tween while one loops; null otherwise. For tests that step it.
func get_flash_tween() -> Tween:
	return _flash_tween if is_instance_valid(_flash_tween) else null


## The number shown.
func get_text() -> String:
	return _number.text


## The number's theme type: [code]HpBarLabel[/code], or its Gain or Loss form while a change
## shows.
func get_number_type() -> StringName:
	return _number.theme_type_variation


## The number for [param current] HP of [param maximum], as [method show_hp] clamps them:
## [code]14/22[/code], or [code]14[/code] with [member is_maximum_shown] off.
func text_of(current: int, maximum: int) -> String:
	var shown: int = maxi(current, 0)
	return "%d/%d" % [shown, maxi(maximum, 1)] if is_maximum_shown else str(shown)


# The HP the shown change leaves: the forecast's, else the darkness's, else the HP now.
func _hp_after() -> int:
	if preview_after >= 0:
		return preview_after
	if darkness_after >= 0:
		return darkness_after
	return hp


func _block_after() -> int:
	return block_after if preview_after >= 0 and block_after >= 0 else block


func _fill() -> Color:
	return _fill_color if _is_fill_set else UiTokens.combat_color(fill_token)


func _change_color() -> Color:
	if preview_after < 0 and darkness_after >= 0:
		return UiTokens.combat_color(UiTokens.COMBAT_DARK)
	if _hp_after() > hp:
		return UiTokens.combat_color(UiTokens.COMBAT_HEAL)
	if is_defeat():
		return UiTokens.combat_color(UiTokens.BAR_DEFEAT)
	return _fill()


func _draw_span(bar: Rect2, from: int, to: int, color: Color, alpha: float) -> void:
	if to <= from:
		return
	var rect: Rect2 = span_rect(from, to)
	if rect.end.x > bar.end.x:
		rect.size.x = bar.end.x - rect.position.x
	draw_rect(rect, Color(color, color.a * alpha))


# Each divider fills the last divider_width units of its segment, cut to the bar.
func _draw_dividers(bar: Rect2) -> void:
	if divider_width <= 0.0:
		return
	var color: Color = UiTokens.combat_color(UiTokens.COMBAT_SCREEN)
	for x: float in divider_positions():
		var left: float = maxf(x - divider_width, bar.position.x)
		draw_rect(Rect2(left, bar.position.y, x - left, bar.size.y), color)


func _draw_glow(bar: Rect2, color: Color) -> void:
	for ring: Vector2 in _GLOW_RINGS:
		var outer: Rect2 = bar.grow(ring.x)
		draw_rect(outer, Color(color, ring.y * _flash_level), false, 1.0)


# The number, the chip and the pulse for the values now.
func _refresh() -> void:
	_show_number()
	_show_chip()
	if _hp_after() != hp or _block_after() != block:
		_start_flash()
	else:
		_stop_flash()
	queue_redraw()


func _show_number() -> void:
	if not is_node_ready():
		return
	var after: int = _hp_after()
	_number.text = text_of(after, max_hp)
	var type: StringName = &"HpBarLabel"
	if after > hp:
		type = &"HpBarLabelGain"
	elif after < hp:
		type = &"HpBarLabelLoss"
	_number.theme_type_variation = type
	_apply_number_flash()


# The number pulses with the bars while it shows a change, and holds full under reduced motion.
func _apply_number_flash() -> void:
	if not is_node_ready():
		return
	var is_flashing: bool = _hp_after() != hp and not _is_reduced()
	_number.modulate.a = _flash_level if is_flashing else 1.0


func _show_chip() -> void:
	if not is_node_ready():
		return
	var chip: Chip = get_chip()
	_chip.visible = are_chips_shown and chip != Chip.NONE
	if not _chip.visible:
		return
	var types: Array = _CHIP_TYPES[chip]
	_chip.theme_type_variation = types[0]
	_chip_text.theme_type_variation = types[1]
	_chip_icon.texture = _CHIP_ICONS[chip]
	# The shield is drawn white; the Blocked chip's ink is the screen colour.
	_chip_icon.self_modulate = (
			UiTokens.combat_color(UiTokens.COMBAT_SCREEN) if chip == Chip.BLOCKED
			else Color.WHITE
	)
	var label: String = "Blocked"
	if chip == Chip.DEFEATED:
		label = "Defeated"
	elif chip == Chip.DESTROYED:
		label = "Destroyed"
	if chip != Chip.BLOCKED and not defeat_odds.is_empty():
		label += " · " + defeat_odds
	_chip_text.text = label


# Full at once, then down to flash_low and back each flash_period; still under reduced motion.
func _start_flash() -> void:
	_stop_flash()
	if _is_reduced():
		_flash_level = reduced_level
		return
	_flash_level = 1.0
	var half: float = flash_period * 0.5
	_flash_tween = create_tween().set_loops()
	_flash_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_flash_tween.tween_property(self, ^"_flash_level", flash_low, half)
	_flash_tween.tween_property(self, ^"_flash_level", 1.0, half)


func _stop_flash() -> void:
	if is_instance_valid(_flash_tween):
		_flash_tween.kill()
	_flash_tween = null
	_flash_level = 1.0


# Whether reduced motion is on: off with no Motion autoload, as in a suite run before autoloads.
func _is_reduced() -> bool:
	var motion: Node = _motion()
	if motion == null:
		return false
	var is_on: bool = motion.get(&"reduced")
	return is_on


# The Motion autoload, reached as a node, as BattleController does: a script naming it can't
# compile in a suite run before autoloads (tests/case_files.gd). Null outside the tree.
func _motion() -> Node:
	return get_node_or_null(^"/root/Motion") if is_inside_tree() else null


func _on_motion_reduced_changed(_now_reduced: bool) -> void:
	_refresh()
