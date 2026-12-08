# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     weapon_compare_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The shared [WeaponCompare] for the ui/campaign suite, on two catalog weapons (the new one more
## Damage, less Hit): a better value in the better colour and a worse one in the worse, a same
## value plain; three columns and no +/− cell, the change the value's tooltip; the Crit row the
## weapon's own number with no "%", its tooltip the crit chance, and the Crit × row; the Profile
## row's two marks. Then its compact form under the battle theme: the 12 and 14 sizes and the
## combat colours. Built from the scene on the root viewport; no run is needed.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const COMPARE_SCENE: PackedScene = preload("res://ui/common/compare/weapon_compare.tscn")
const BATTLE_THEME: String = "res://ui/theme/battle_theme.tres"

# The compact form's sizes in the battle theme: labels and names, then values. Units: base units.
const COMPACT_LABEL_SIZE: int = 12
const COMPACT_VALUE_SIZE: int = 14

var _check: Callable
var _root: Window = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the tables are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	var pair: Array[WeaponDefinition] = _pair()
	if pair.is_empty():
		_check.call("weapon compare: the catalog has a weapon pair to compare", false, "")
		return
	_test_full(pair[0], pair[1])
	_test_compact(pair[0], pair[1])


func _test_full(held: WeaponDefinition, offered: WeaponDefinition) -> void:
	var compare: WeaponCompare = COMPARE_SCENE.instantiate()
	_root.add_child(compare)
	compare.show_rows(held.display_name, offered.display_name, WeaponCompareModel.rows(
			held, null, offered
	))
	var damage: Label = compare.get_after_label(WeaponCompareModel.DAMAGE)
	var hit: Label = compare.get_after_label(WeaponCompareModel.HIT)
	_check.call("weapon compare: a better value is the better colour, a worse one the worse", (
			damage != null and hit != null
			and damage.theme_type_variation == &"WeaponCompareBetter"
			and hit.theme_type_variation == &"WeaponCompareWorse"
			and _colour(damage).is_equal_approx(UiTokens.color(UiTokens.HEAL_TEXT))
			and _colour(hit).is_equal_approx(UiTokens.color(UiTokens.DANGER_TEXT))
	), "%s, %s" % [
		damage.theme_type_variation if damage != null else &"none",
		hit.theme_type_variation if hit != null else &"none",
	])
	var attacks: Label = compare.get_after_label(WeaponCompareModel.ATTACKS)
	_check.call("weapon compare: a value that doesn't change stays plain", (
			attacks != null and held.atk_x == offered.atk_x
			and attacks.theme_type_variation == &"WeaponCompareValue"
	), str(attacks.theme_type_variation) if attacks != null else "no Attacks row")
	var shown: Array[PackedStringArray] = compare.get_shown()
	var signed: PackedStringArray = []
	for line: PackedStringArray in shown:
		for cell: String in line:
			if cell.begins_with("+") or cell.begins_with("−") or cell.begins_with("-"):
				signed.append(cell)
	_check.call("weapon compare: three columns, no +/− cell; the change is the tooltip", (
			compare.columns == 3 and signed.is_empty()
			and damage != null
			and damage.tooltip_text == "Damage %+d" % [offered.damage - held.damage]
	), "%s; %s" % [", ".join(signed), damage.tooltip_text if damage != null else ""])
	var crit: Label = compare.get_after_label(WeaponCompareModel.CRIT)
	var crit_x: Label = compare.get_after_label(WeaponCompareModel.CRIT_X)
	_check.call("weapon compare: Crit is the weapon's own number, no %; its tooltip the chance", (
			crit != null and crit.text == str(offered.crit) and not crit.text.contains("%")
			and crit.tooltip_text.contains(WeaponCompareModel.chance_text(offered.crit))
	), "%s / %s" % [crit.text, crit.tooltip_text] if crit != null else "no Crit row")
	_check.call("weapon compare: Crit × shows the type's multiplier", (
			crit_x != null and crit_x.text == "×%s" % [
				EffectTerms.format_number(DamagePipeline.crit_base(offered.weapon_type))
			]
	), crit_x.text if crit_x != null else "no Crit × row")
	_check.call("weapon compare: the heading names both weapons; the Profile row has two marks", (
			shown.size() > 1 and shown[0][1] == held.display_name
			and shown[0][2] == offered.display_name and compare.get_marks().size() == 2
	), str(shown[0]) if not shown.is_empty() else "nothing shown")
	compare.free()


func _test_compact(held: WeaponDefinition, offered: WeaponDefinition) -> void:
	var holder: Control = Control.new()
	holder.theme = load(BATTLE_THEME)
	_root.add_child(holder)
	var compare: WeaponCompare = COMPARE_SCENE.instantiate()
	compare.compact = true
	holder.add_child(compare)
	compare.show_rows(held.display_name, offered.display_name, WeaponCompareModel.rows(
			held, null, offered
	))
	var damage: Label = compare.get_after_label(WeaponCompareModel.DAMAGE)
	var labels: Array[Label] = []
	for child: Node in compare.get_children():
		if child is Label:
			labels.append(child as Label)
	var label_size: int = 0
	if not labels.is_empty():
		label_size = labels[0].get_theme_font_size(&"font_size")
	_check.call("weapon compare (compact): the battle theme's small sizes", (
			damage != null and damage.theme_type_variation == &"WeaponCompareCompactBetter"
			and damage.get_theme_font_size(&"font_size") == COMPACT_VALUE_SIZE
			and label_size == COMPACT_LABEL_SIZE
	), "%d, %d" % [
		damage.get_theme_font_size(&"font_size") if damage != null else 0, label_size,
	])
	var hit: Label = compare.get_after_label(WeaponCompareModel.HIT)
	_check.call("weapon compare (compact): the combat colours, gold marks", (
			damage != null and hit != null
			and _colour(damage).is_equal_approx(UiTokens.combat_color(UiTokens.COMBAT_HEAL))
			and _colour(hit).is_equal_approx(UiTokens.combat_color(UiTokens.COMBAT_LOSS_TEXT))
			and not compare.get_marks().is_empty()
			and compare.get_marks()[0].drawn_color().is_equal_approx(
					UiTokens.combat_color(UiTokens.COMBAT_GOLD)
			)
	))
	holder.free()


# Two catalog weapons of one type, the second more Damage and less Hit than the first, with the
# same Attacks and both with a profile; empty for none.
func _pair() -> Array[WeaponDefinition]:
	var pair: Array[WeaponDefinition] = []
	var kinds: Array[EffectCatalog.Kind] = [EffectCatalog.Kind.WEAPON]
	var weapons: Array[WeaponDefinition] = []
	for definition: ItemDefinition in ItemPools.items_of(_catalog, kinds):
		var weapon: WeaponDefinition = definition as WeaponDefinition
		if weapon != null and weapon.profile != WeaponCompareModel.NO_PROFILE:
			weapons.append(weapon)
	for held: WeaponDefinition in weapons:
		for offered: WeaponDefinition in weapons:
			if (
					offered.damage > held.damage and offered.hit < held.hit
					and offered.atk_x == held.atk_x
			):
				pair.append_array([held, offered])
				return pair
	return pair


func _colour(label: Label) -> Color:
	return label.get_theme_color(&"font_color")
