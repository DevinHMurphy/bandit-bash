# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     keg_tier_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends RefCounted
## The powder keg tier display's cases for the ui/board suite (RF-065): each tier's token shows
## its numeral on the [KegTierMark] and its tint, a unit shows neither, and the range-tracked tint
## gives the keg's back; the [UnitPanel] names the tier beside "Powder Keg" and its splash for the
## weapon line; the unit detail names both. No autoload is named or needed.
##
## The board is tests/map/object_cases.gd's [code]ObjectWorld[/code]: three kegs, tiers 1 to 3,
## and one player unit, read through the view models a battle uses.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

# A preloaded script used as a type (gdscript.md, Naming): the world has no class name.
const ObjectCases = preload("res://tests/map/object_cases.gd")

const TOKEN_SCENE: PackedScene = preload("res://ui/battle/unit/unit_token.tscn")
const INFO_SCENE: PackedScene = preload("res://ui/battle/unit/unit_info.tscn")
const PANEL_SCENE: PackedScene = preload("res://ui/battle/unit/unit_panel.tscn")
const MARK_SCENE: PackedScene = preload("res://ui/battle/unit/keg_tier_mark.tscn")

const PLAIN_ROWS: Array[String] = [
	"plain plain plain plain plain plain",
	"plain plain plain plain plain plain",
	"plain plain plain plain plain plain",
]

# Each tier's keg on the board, by tier.
const KEG_IDS: Dictionary[int, String] = {1: "object:0", 2: "object:1", 3: "object:2"}

var _check: Callable
var _root: Node = null
var _world: ObjectCases.ObjectWorld = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where tokens and panels are added, so their nodes are in the tree.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_world = ObjectCases.ObjectWorld.new(PLAIN_ROWS, [
		[Vector2i(0, 0), MapLayout.ObjectKind.POWDER_KEG, -1, -1, 1],
		[Vector2i(2, 0), MapLayout.ObjectKind.POWDER_KEG, -1, -1, 2],
		[Vector2i(4, 0), MapLayout.ObjectKind.POWDER_KEG, -1, -1, 3],
	])
	_world.add_unit("p1", CombatFact.CombatSide.PLAYER, Vector2i(2, 2))
	_world.open()
	_test_mark()
	_test_tokens()
	_test_panel()
	_test_detail()


# The mark alone: I, II, III for tiers 1 to 3, hidden for 0; numeral_of() agrees.
func _test_mark() -> void:
	var mark: KegTierMark = MARK_SCENE.instantiate()
	_root.add_child(mark)
	var shown: PackedStringArray = []
	for tier: int in [0, 1, 2, 3]:
		mark.show_tier(tier)
		shown.append("%d:%s/%s/%s" % [
			tier, mark.get_text(), mark.is_visible(), KegTierMark.numeral_of(tier),
		])
	mark.free()
	_check.call("tier mark: I, II, III by tier, hidden with none", ", ".join(shown) == (
		"0:/false/, 1:I/true/I, 2:II/true/II, 3:III/true/III"
	), ", ".join(shown))


# Each keg's token shows its tier's numeral on its info and its tier's tint; the unit shows
# neither; a range-tracked tint replaces a keg's while tracked and gives it back after.
func _test_tokens() -> void:
	var wrong: PackedStringArray = []
	for tier: int in KEG_IDS:
		var token: UnitToken = _token(KEG_IDS[tier])
		var mark: KegTierMark = token.info.get_keg_tier_mark()
		if (
				token.keg_tier != tier
				or mark.get_text() != KegTierMark.TIER_NUMERALS[tier - 1]
				or token.keg_tint() != token.keg_tier_tints[tier - 1]
		):
			wrong.append("tier %d: shown %d, mark \"%s\", tint %s" % [
				tier, token.keg_tier, mark.get_text(), token.keg_tint(),
			])
		_free_token(token)
	var unit: UnitToken = _token("p1")
	if unit.keg_tier != 0 or unit.info.get_keg_tier_mark().is_visible():
		wrong.append("p1: shown %d" % [unit.keg_tier])
	_free_token(unit)
	_check.call("token: each keg's mark and tint by tier; a unit has neither", (
			wrong.is_empty()
	), "; ".join(wrong))
	var tiers_differ: bool = (
			_token_tint(1) != _token_tint(2) and _token_tint(2) != _token_tint(3)
			and _token_tint(1) != _token_tint(3)
	)
	_check.call("token: the three tiers' tints differ", tiers_differ)
	var keg: UnitToken = _token(KEG_IDS[3])
	keg.show_range_tracked(true)
	var tracked: Color = keg.get_sprite_tint()
	keg.show_range_tracked(false)
	var after: Color = keg.get_sprite_tint()
	_check.call("token: the range-tracked tint stands in for a keg's, then gives it back", (
			tracked == keg.range_tracked_tint and after == keg.keg_tier_tints[2]
	), "tracked %s, after %s" % [tracked, after])
	_free_token(keg)


# The hover panel names each keg "Powder Keg · Tier <numeral>" and gives its splash for the
# weapon line; a unit's panel is unchanged.
func _test_panel() -> void:
	var panel: UnitPanel = PANEL_SCENE.instantiate()
	_root.add_child(panel)
	var lines: PackedStringArray = []
	for tier: int in KEG_IDS:
		panel.show_unit(HudViewModel.unit_view(_world.session, KEG_IDS[tier]))
		var texts: PackedStringArray = panel.get_texts()
		lines.append("%s | %s" % [texts[0], texts[5]])
	panel.show_unit(HudViewModel.unit_view(_world.session, "p1"))
	var unit_name: String = panel.get_texts()[0]
	panel.free()
	var expected: PackedStringArray = []
	for tier: int in KEG_IDS:
		expected.append("Powder Keg · Tier %s | %s" % [
			KegTierMark.TIER_NUMERALS[tier - 1],
			UnitDetailViewModel.KEG_BLAST_FORMAT % [MapObjects.keg_splash(tier)],
		])
	_check.call("hover: names each keg's tier and its splash", lines == expected, (
		"\n      ".join(lines)
	))
	_check.call("hover: the blast line names 10, 20 and 30", (
			lines[0].contains("dealing 10 ")
			and lines[1].contains("dealing 20 ")
			and lines[2].contains("dealing 30 ")
	), "\n      ".join(lines))
	_check.call("hover: a unit's name has no tier", not unit_name.contains("Tier"), unit_name)


# The unit detail names the tier beside "Powder Keg" and lists the blast as its trait line,
# keyword marked; its type stays "Powder Keg", which its sprite keys by.
func _test_detail() -> void:
	var wrong: PackedStringArray = []
	for tier: int in KEG_IDS:
		var view: UnitDetailViewModel = UnitDetailViewModel.build(_world.session, KEG_IDS[tier])
		var numeral: String = KegTierMark.TIER_NUMERALS[tier - 1]
		var splash: int = MapObjects.keg_splash(tier)
		var line: UnitDetailViewModel.EffectLine = (
				view.traits[0] if view != null and view.traits.size() == 1 else null
		)
		if (
				view == null
				or line == null
				or view.name != "Powder Keg · Tier %s" % [numeral]
				or view.type_id != "Powder Keg"
				or line.label != "Tier %s" % [numeral]
				or line.text != UnitDetailViewModel.KEG_BLAST_FORMAT % [splash]
				or not line.marked_text.contains("[kw=damage]")
		):
			wrong.append("tier %d: %s, %s" % [
				tier,
				"none" if view == null else view.name,
				"no line" if line == null else "%s: %s" % [line.label, line.text],
			])
	_check.call("detail: names each keg's tier and its splash", wrong.is_empty(), (
		"; ".join(wrong)
	))


# A token for unit_id with its info, drawn from its board view.
func _token(unit_id: String) -> UnitToken:
	var token: UnitToken = TOKEN_SCENE.instantiate()
	_root.add_child(token)
	var info: UnitInfo = INFO_SCENE.instantiate()
	_root.add_child(info)
	token.info = info
	token.show_unit(BoardViewModel.unit_view(_world.session, unit_id))
	return token


# The sprite tint of tier's keg token.
func _token_tint(tier: int) -> Color:
	var token: UnitToken = _token(KEG_IDS[tier])
	var tint: Color = token.get_sprite_tint()
	_free_token(token)
	return tint


func _free_token(token: UnitToken) -> void:
	if is_instance_valid(token.info):
		token.info.free()
	token.free()
