# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     shared_bar_cases.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The shared [HpBar] and [StanceBar] (BarsReference, P24 201 and 202), for the ui/board suite: a
## divider every 10 HP at 40 and at 23 HP; 12 HP and 45 Block on a 40 HP unit drawn on one 57-HP
## scale, Block after HP, never wrapping; each forecast state's pulse (loss, defeat, heal, Block
## taken, the darkness) in its colour, from 1.0 down to 0.25, held at 0.55 under reduced motion;
## the Stance's may-break segments still at 55% under reduced motion; and the Defeated, Blocked and
## Broken chips centred on a bar in the forecast's 18-unit slot. Reduced motion is set back as it
## was. Reduced motion is reached as the Motion node: a suite can't name the autoload.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const HP_BAR_SCENE: PackedScene = preload("res://ui/common/bars/hp_bar.tscn")
const STANCE_BAR_SCENE: PackedScene = preload("res://ui/common/bars/stance_bar.tscn")

# The forecast's chip slot (P24 201): the chip is 17 tall, centred in it.
const SLOT: Vector2 = Vector2(180.0, 18.0)

var _check: Callable
var _root: Node = null
var _holder: Control = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where the bars are added, so their nodes are in the tree.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_holder = Control.new()
	_root.add_child(_holder)
	var was_reduced: bool = _is_reduced()
	_set_reduced(false)
	_test_dividers()
	_test_block_past_maximum()
	_test_pulses()
	_test_reduced_motion()
	_test_stance_maybe()
	_test_chips()
	_set_reduced(was_reduced)
	_holder.free()


# A divider every 10 HP: three on a 40 HP bar, two on a 23 HP one.
func _test_dividers() -> void:
	var bar: HpBar = _hp_bar(Vector2(160.0, 8.0))
	bar.show_hp(40, 40)
	var at_forty: PackedFloat32Array = bar.divider_positions()
	bar.show_hp(23, 23)
	var at_twenty_three: PackedFloat32Array = bar.divider_positions()
	var expected: float = 160.0 * 10.0 / 23.0
	_check.call("bars: a divider every 10 HP, three at 40 HP and two at 23", (
			at_forty.size() == 3
			and is_equal_approx(at_forty[0], 40.0)
			and at_twenty_three.size() == 2
			and is_equal_approx(at_twenty_three[0], expected)
	), "%s / %s" % [at_forty, at_twenty_three])
	bar.free()


# 12 HP and 45 Block on a 40 HP unit: one 57-HP scale, Block from 12 to the bar's end, no wrap.
func _test_block_past_maximum() -> void:
	var bar: HpBar = _hp_bar(Vector2(171.0, 8.0))
	bar.show_hp(12, 40)
	bar.show_block(45)
	var block: Rect2 = bar.block_rect()
	var hp_end: float = bar.span_rect(0, 12).end.x
	_check.call("bars: 12 HP and 45 Block read on a 57 scale, Block after HP, never wrapping", (
			bar.scale_total() == 57
			and is_equal_approx(block.position.x, hp_end)
			and is_equal_approx(block.end.x, bar.bar_rect().end.x)
			and is_equal_approx(block.position.y, bar.bar_rect().position.y)
			and bar.divider_positions().size() == 5
	), "scale %d, block %s, HP ends at %.1f" % [bar.scale_total(), block, hp_end])
	bar.free()


# Each forecast state pulses its change in its colour, from full down to 0.25 and back, with the
# number in its gain or loss type: a loss in the fill, a defeat in the defeat's red, a heal green,
# Block taken with no HP lost, and the darkness's purple.
func _test_pulses() -> void:
	var bar: HpBar = _hp_bar(Vector2(160.0, 8.0))
	bar.is_number_shown = true
	bar.show_fill(UiTokens.combat_color(UiTokens.COMBAT_ALLY))
	var problems: PackedStringArray = []
	var states: Array[Array] = [
		["loss", 20, -1, UiTokens.COMBAT_ALLY, &"HpBarLabelLoss"],
		["defeat", 0, -1, UiTokens.BAR_DEFEAT, &"HpBarLabelLoss"],
		["heal", 36, -1, UiTokens.COMBAT_HEAL, &"HpBarLabelGain"],
		["blocked", 30, 2, UiTokens.COMBAT_ALLY, &"HpBarLabel"],
	]
	for state: Array in states:
		bar.show_hp(30, 40)
		bar.show_block(6)
		var after: int = state[1]
		var after_block: int = state[2]
		bar.show_preview(after, after_block)
		var token: StringName = state[3]
		var problem: String = _pulse_problem(bar, UiTokens.combat_color(token))
		if bar.get_number_type() != state[4]:
			problem += " number %s" % [bar.get_number_type()]
		if not problem.is_empty():
			problems.append("%s:%s" % [state[0], problem])
		bar.clear_preview()
	bar.show_darkness(22)
	var dark: String = _pulse_problem(bar, UiTokens.combat_color(UiTokens.COMBAT_DARK))
	if not dark.is_empty():
		problems.append("darkness:" + dark)
	bar.clear_darkness()
	_check.call("bars: each forecast state pulses 1.0 to 0.25 in its colour, number flashing", (
			problems.is_empty() and bar.get_flash_tween() == null
	), "; ".join(problems))
	bar.free()


# Under reduced motion a change holds at 0.55 with no tween, and the number shows full.
func _test_reduced_motion() -> void:
	var bar: HpBar = _hp_bar(Vector2(160.0, 8.0))
	bar.is_number_shown = true
	bar.show_hp(30, 40)
	_set_reduced(true)
	bar.show_preview(10)
	var level: float = bar.get_flash_level()
	var tween: Tween = bar.get_flash_tween()
	_set_reduced(false)
	_check.call("bars: under reduced motion the change holds at 0.55, nothing pulsing", (
			is_equal_approx(level, 0.55) and tween == null
	), "level %.2f, tween %s" % [level, tween])
	bar.free()


# The Stance bar's may-break segments sit at 55% and pulse; under reduced motion they still read
# at 55%, the lost ones held too.
func _test_stance_maybe() -> void:
	var bar: StanceBar = STANCE_BAR_SCENE.instantiate()
	_holder.add_child(bar)
	bar.size = Vector2(60.0, 8.0)
	bar.show_stance(3, 3)
	bar.show_preview(2, 1)
	var pulsing: float = bar.segment_alpha(1)
	_set_reduced(true)
	bar.show_preview(2, 1)
	var held: float = bar.segment_alpha(1)
	var lost_held: float = bar.segment_alpha(2)
	_set_reduced(false)
	_check.call("bars: Stance's may-break segment at 55%, still 55% under reduced motion", (
			pulsing <= 0.55 + 0.001
			and is_equal_approx(held, 0.55)
			and is_equal_approx(lost_held, 0.55)
			and is_equal_approx(bar.segment_alpha(0), 1.0)
	), "pulsing %.2f, held %.2f, lost %.2f" % [pulsing, held, lost_held])
	bar.free()


# Defeated, Blocked and Broken chips, 17 tall, centred on a bar in the 18-unit slot.
func _test_chips() -> void:
	var bar: HpBar = _hp_bar(SLOT)
	bar.are_chips_shown = true
	bar.show_hp(12, 40)
	bar.show_block(4)
	var problems: PackedStringArray = []
	bar.show_preview(0, -1, "62%")
	_chip_problem(bar, bar.get_chip_panel(), "Defeated", problems)
	bar.show_preview(12, 0)
	_chip_problem(bar, bar.get_chip_panel(), "Blocked", problems)
	var stance: StanceBar = STANCE_BAR_SCENE.instantiate()
	_holder.add_child(stance)
	stance.size = SLOT
	stance.are_chips_shown = true
	stance.show_stance(2, 3)
	stance.show_preview(0)
	_chip_problem(stance, stance.get_chip_panel(), "Broken", problems)
	_check.call("bars: the Defeated, Blocked and Broken chips sit centred in the 18-unit slot", (
			problems.is_empty()
			and bar.get_chip_text().begins_with("BLOCKED")
			and stance.get_chip_text().begins_with("BROKEN")
	), "; ".join(problems))
	stance.free()
	bar.free()


# The Motion autoload, reached as a node: the suite compiles before autoloads are registered.
func _motion() -> Node:
	return _root.get_node_or_null(^"/root/Motion")


func _is_reduced() -> bool:
	var motion: Node = _motion()
	if motion == null:
		return false
	var is_on: bool = motion.get(&"reduced")
	return is_on


# Sets reduced motion; reduced_changed fires, as from the settings.
func _set_reduced(is_on: bool) -> void:
	var motion: Node = _motion()
	if motion != null:
		motion.set(&"reduced", is_on)


func _hp_bar(at_size: Vector2) -> HpBar:
	var bar: HpBar = HP_BAR_SCENE.instantiate()
	_holder.add_child(bar)
	bar.size = at_size
	return bar


# Why bar's change doesn't pulse as it should in colour; empty when it does.
func _pulse_problem(bar: HpBar, colour: Color) -> String:
	var problem: String = ""
	if not bar.change_rect().has_area() and not bar.is_blocked():
		problem += " no change drawn"
	if not bar.is_blocked() and not bar.change_color().is_equal_approx(colour):
		problem += " colour %s" % [bar.change_color()]
	var tween: Tween = bar.get_flash_tween()
	if tween == null:
		return problem + " no pulse"
	var start: float = bar.get_flash_level()
	tween.custom_step(bar.flash_period * 0.5)
	var low: float = bar.get_flash_level()
	tween.custom_step(bar.flash_period * 0.5)
	var back: float = bar.get_flash_level()
	if not is_equal_approx(start, 1.0) or absf(low - 0.25) > 0.02 or absf(back - 1.0) > 0.02:
		problem += " levels %.2f %.2f %.2f" % [start, low, back]
	return problem


# Appends why owner's chip isn't shown centred in its slot, reading name; nothing when it is.
func _chip_problem(
		owner: Control, chip: Control, chip_name: String, problems: PackedStringArray
) -> void:
	owner.notification(Container.NOTIFICATION_SORT_CHILDREN)
	chip.notification(Container.NOTIFICATION_SORT_CHILDREN)
	if not chip.visible:
		problems.append("%s: hidden" % [chip_name])
		return
	var slot: Rect2 = owner.get_global_rect()
	var at: Rect2 = chip.get_global_rect()
	if (
			absf(at.get_center().x - slot.get_center().x) > 0.5
			or absf(at.get_center().y - slot.get_center().y) > 0.5
			or at.size.y > SLOT.y
	):
		problems.append("%s at %s in %s" % [chip_name, at, slot])
