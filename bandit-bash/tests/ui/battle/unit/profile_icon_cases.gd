# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     profile_icon_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The weapon profile icons (WeaponTypes) for the ui/board suite: each profile's icon and tab icon
## resolving to its file, None to none; the six SVGs imported white, mipmapped, lossless and large
## enough for the token's tab and the key's tiles at a 4K window; the token's tab circle in its
## seat's or side's colour (the band's edge, gray while dimmed) under the dark tab icon, and no tab
## for None; the icon before the weapon's name on the unit panel, the gear card and WeaponCompare's
## Profile row, in each place's colour, none for None; the key's 40-unit chip tiles with the
## 26-unit icon and names, None's dashed tile reading "none"; and each rule's words unchanged.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const BATTLE_THEME: String = "res://ui/theme/battle_theme.tres"
const MARK_SCENE: PackedScene = preload("res://ui/battle/unit/profile_mark.tscn")
const INFO_SCENE: PackedScene = preload("res://ui/battle/unit/unit_info.tscn")
const PANEL_SCENE: PackedScene = preload("res://ui/battle/unit/unit_panel.tscn")
const GEAR_SCENE: PackedScene = preload("res://ui/battle/unit/detail/detail_gear_row.tscn")
const COMPARE_SCENE: PackedScene = preload("res://ui/common/compare/weapon_compare.tscn")
const KEY_SCENE: PackedScene = preload("res://ui/battle/key/board_key.tscn")
const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")

# The other UI cases' seed: nothing here compares golden numbers.
const SEED: int = 0x0C0FFEE

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

const POWER: WeaponProfile.Profile = WeaponProfile.Profile.POWER
const BALANCE: WeaponProfile.Profile = WeaponProfile.Profile.BALANCE
const NIMBLE: WeaponProfile.Profile = WeaponProfile.Profile.NIMBLE
const NONE: WeaponProfile.Profile = WeaponProfile.Profile.NONE

const ICON_FOLDER: String = "res://assets/icons/profiles/"

# Each profile's file stem; None has no file.
const STEMS: Dictionary[WeaponProfile.Profile, String] = {
	POWER: "power", BALANCE: "balance", NIMBLE: "nimble",
}

# The largest window stretch the icons must stay sharp at: a 3840x2160 window over the
# 1280x720 base (canvas_items stretch).
const MAX_STRETCH: float = 3.0

# WeaponTypes' tile, its icon and its names. Units: base units.
const TILE_SIZE: float = 40.0
const TILE_ICON_SIZE: float = 26.0
const TILE_RADIUS: int = 8
const NAME_SIZE: int = 13

# The rules as profiles-and-defense.md's Weapon profiles table words them.
const RULE_WORDS: Dictionary[WeaponProfile.Profile, String] = {
	POWER: "Block and armor count half against this unit's hits.",
	BALANCE: "This unit loses at most 1 Stance per exchange.",
	NIMBLE: "This unit's hit costs the target 1 Stance even when it doesn't reach HP. Once per "
	+ "exchange.",
	NONE: "No rule.",
}

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where the scenes are added, so their nodes are in the tree.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_test_icons()
	_test_import()
	_test_tab()
	_test_board_tabs()
	_test_unit_panel()
	_test_gear_card()
	_test_compare()
	_test_key_tiles()
	_test_rule_words()


# Each profile's icon and tab icon are its own files; None has neither.
func _test_icons() -> void:
	var wrong: PackedStringArray = []
	for profile: WeaponProfile.Profile in [POWER, BALANCE, NIMBLE, NONE]:
		var stem: String = STEMS.get(profile, "")
		var icon: String = _path_of(ProfileMark.icon_of(profile))
		var tab: String = _path_of(ProfileMark.tab_icon_of(profile))
		var expected_icon: String = "" if stem.is_empty() else ICON_FOLDER + stem + ".svg"
		var expected_tab: String = "" if stem.is_empty() else ICON_FOLDER + stem + "_tab.svg"
		if icon != expected_icon or tab != expected_tab:
			wrong.append("%s: '%s', '%s'" % [WeaponProfile.name_of(profile), icon, tab])
	var mark: ProfileMark = MARK_SCENE.instantiate()
	_root.add_child(mark)
	mark.show_mark(ENEMY, NIMBLE)
	var plain: Texture2D = mark.get_icon()
	mark.look = ProfileMark.Look.TAB
	var on_tab: Texture2D = mark.get_icon()
	mark.free()
	_check.call("icons: each profile's icon and tab icon resolve to its files; None none", (
			wrong.is_empty() and plain == ProfileMark.icon_of(NIMBLE)
			and on_tab == ProfileMark.tab_icon_of(NIMBLE)
	), "; ".join(wrong))


# The SVGs import lossless with mipmaps, white for tinting, and at least as many pixels as the
# largest size each is drawn at under the largest stretch; the mark samples them with mipmaps.
func _test_import() -> void:
	var info: UnitInfo = INFO_SCENE.instantiate()
	_root.add_child(info)
	var tab_mark: ProfileMark = info.get_profile_mark()
	var tab_icon_size: float = tab_mark.mark_size * tab_mark.tab_icon_scale
	var key: BoardKey = KEY_SCENE.instantiate()
	_root.add_child(key)
	var key_icon_size: float = key.get_rows()[0].get_profile_mark().mark_size
	var wrong: PackedStringArray = []
	for stem: String in STEMS.values():
		for file: String in [stem + ".svg", stem + "_tab.svg"]:
			var largest: float = tab_icon_size if file.ends_with("_tab.svg") else key_icon_size
			var problem: String = _import_problem(ICON_FOLDER + file, largest * MAX_STRETCH)
			if not problem.is_empty():
				wrong.append("%s: %s" % [file, problem])
	var mipmapped: bool = (
			tab_mark.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	)
	_check.call("icons: imported white, lossless and mipmapped, sharp at the tab's %.1f and the " % [
		tab_icon_size,
	] + "key's %.0f at %.0fx" % [key_icon_size, MAX_STRETCH], (
			wrong.is_empty() and mipmapped
	), "; ".join(wrong))
	info.free()
	key.free()


# The token's tab: a circle in the side's colour (the seat's for a seated player), the band's
# edge, gray with it while dimmed, under the dark tab icon; None shows neither tab nor icon.
func _test_tab() -> void:
	var info: UnitInfo = INFO_SCENE.instantiate()
	_root.add_child(info)
	var mark: ProfileMark = info.get_profile_mark()
	var band: UnitBand = info.get_band()
	var screen: Color = UiTokens.combat_color(UiTokens.COMBAT_SCREEN)
	var wrong: PackedStringArray = []
	var owners: Array[Array] = [
		[PLAYER, -1, UiTokens.combat_color(UiTokens.COMBAT_ALLY)],
		[PLAYER, 1, UiTokens.combat_seat_color(1)],
		[ENEMY, -1, UiTokens.combat_color(UiTokens.COMBAT_ENEMY)],
	]
	for owner: Array in owners:
		info.show_owner(owner[0] as CombatFact.CombatSide, owner[1] as int)
		info.show_profile(BALANCE)
		var expected: Color = owner[2]
		if (
				mark.look != ProfileMark.Look.TAB or not band.has_tab()
				or not mark.drawn_circle_color().is_equal_approx(expected)
				or not mark.drawn_circle_color().is_equal_approx(band.drawn_edge())
				or not mark.drawn_color().is_equal_approx(screen)
				or mark.get_icon() != ProfileMark.tab_icon_of(BALANCE)
		):
			wrong.append("side %d seat %d: circle %s, icon %s" % [
				owner[0], owner[1], mark.drawn_circle_color(), mark.drawn_color(),
			])
	_check.call("tab: the circle in the seat's or side's colour, the dark tab icon on it", (
			wrong.is_empty()
	), "; ".join(wrong))
	info.set_dimmed(true)
	var gray: Color = UiTokens.combat_color(UiTokens.COMBAT_LABEL)
	var is_gray: bool = (
			mark.is_dimmed() and mark.drawn_circle_color().is_equal_approx(gray)
			and band.drawn_edge().is_equal_approx(gray)
	)
	info.set_dimmed(false)
	_check.call("tab: a spent unit's circle turns gray with its band", is_gray)
	info.show_profile(NONE)
	_check.call("tab: None has no tab and no icon", (
			not band.has_tab() and not mark.is_shown() and mark.get_icon() == null
	))
	info.free()


# On the M1 board every token's tab shows its held weapon's tab icon, its circle its band's edge;
# a token holding a None weapon has no tab.
func _test_board_tabs() -> void:
	var board: BattleViewCases.Board = _board("board tabs: the M1 battle begins")
	if board == null:
		return
	var wrong: PackedStringArray = []
	for unit_id: String in board.view.token_ids():
		var token: UnitToken = board.view.token_of(unit_id)
		var mark: ProfileMark = token.info.get_profile_mark()
		var has_icon: bool = token.profile != NONE
		if (
				token.info.get_band().has_tab() != has_icon
				or mark.get_icon() != ProfileMark.tab_icon_of(token.profile)
				or has_icon and not mark.drawn_circle_color().is_equal_approx(
						token.info.get_band().drawn_edge()
				)
		):
			wrong.append("%s: profile %d, tab %s, icon %s" % [
				unit_id, token.profile, token.info.get_band().has_tab(), _path_of(mark.get_icon()),
			])
	_check.call("board tabs: each token's tab icon and circle; None no tab", (
			wrong.is_empty()
	), "; ".join(wrong))
	board.close()


# The unit panel's weapon line: the icon before the name, in the side's text colour; none for
# None or a keg.
func _test_unit_panel() -> void:
	var board: BattleViewCases.Board = _board("unit panel: the M1 battle begins")
	if board == null:
		return
	var session: CombatSession = board.session
	var panel: UnitPanel = PANEL_SCENE.instantiate()
	_root.add_child(panel)
	var wrong: PackedStringArray = []
	for side: CombatFact.CombatSide in [PLAYER, ENEMY]:
		var view: HudViewModel.UnitView = HudViewModel.unit_view(
				session, session.state.units_of(side)[0]
		)
		var held: WeaponProfile.Profile = session.state.weapon_profile_of(
				session.state.equipped_weapon_id(view.unit_id)
		)
		if view.weapon_profile != held:
			wrong.append("side %d: view profile %d, held %d" % [side, view.weapon_profile, held])
		# Drawing only: a profile with an icon, whatever the unit holds.
		view.weapon_profile = POWER
		panel.show_unit(view)
		var mark: ProfileMark = panel.get_weapon_mark()
		var text: Color = (
				UiTokens.combat_seat_text_color(view.seat) if side == PLAYER and view.seat >= 0
				else UiTokens.combat_color(
						UiTokens.COMBAT_ALLY_TEXT if side == PLAYER else UiTokens.COMBAT_ENEMY_TEXT
				)
		)
		if (
				not mark.visible or mark.get_icon() != ProfileMark.icon_of(POWER)
				or not _leads(mark, panel.get_node(^"%Weapon") as Control)
				or not mark.drawn_color().is_equal_approx(text)
		):
			wrong.append("side %d: shown %s, colour %s" % [side, mark.visible, mark.drawn_color()])
		view.weapon_profile = NONE
		panel.show_unit(view)
		if mark.visible:
			wrong.append("side %d: None shows an icon" % [side])
	_check.call("unit panel: the icon before the weapon's name in the side's colour; None none", (
			wrong.is_empty()
	), "; ".join(wrong))
	panel.free()
	board.close()


# A gear card: the weapon's icon before its name in the side's text colour; None, an item and an
# empty slot none.
func _test_gear_card() -> void:
	var row: DetailGearRow = GEAR_SCENE.instantiate()
	_root.add_child(row)
	var mark: ProfileMark = row.get_profile_mark()
	row.show_gear("Weapon", "Iron Axe", "Power", null, ENEMY, POWER)
	var axe: bool = (
			mark.visible and mark.get_icon() == ProfileMark.icon_of(POWER)
			and _leads(mark, row.get_node(^"%Item") as Control)
			and mark.drawn_color().is_equal_approx(
					UiTokens.combat_color(UiTokens.COMBAT_ENEMY_TEXT)
			)
	)
	row.show_gear("Weapon", "Short Bow", "None", null, PLAYER, NONE)
	var bow: bool = not mark.visible
	row.show_gear("Pouch", "Potion", "Heals 10 HP.", null, PLAYER)
	var item: bool = not mark.visible
	row.show_gear("Equipment", "", "", null, PLAYER, NIMBLE)
	var empty: bool = not mark.visible
	_check.call("gear card: the icon before the weapon's name; None, items and empty none", (
			axe and bow and item and empty
	), "axe %s, bow %s, item %s, empty %s" % [axe, bow, item, empty])
	row.free()


# WeaponCompare's Profile row: each value led by its icon in the heading's gold; None has none.
func _test_compare() -> void:
	var holder: Control = Control.new()
	holder.theme = load(BATTLE_THEME)
	_root.add_child(holder)
	var compare: WeaponCompare = COMPARE_SCENE.instantiate()
	compare.compact = true
	holder.add_child(compare)
	var row: WeaponCompareModel.Row = WeaponCompareModel.Row.new(
			WeaponCompareModel.PROFILE, "Power: Smash", "None"
	)
	row.before_profile = POWER
	row.after_profile = NONE
	var rows: Array[WeaponCompareModel.Row] = [row]
	compare.show_rows("Iron Axe", "Short Bow", rows)
	var marks: Array[ProfileMark] = compare.get_marks()
	var gold: Color = UiTokens.combat_color(UiTokens.COMBAT_GOLD)
	var label: Label = null
	if not marks.is_empty():
		for child: Node in marks[0].get_parent().get_children():
			if child is Label:
				label = child as Label
	_check.call("weapon compare: Power's value led by its gold icon; None's by none", (
			marks.size() == 1 and marks[0].get_icon() == ProfileMark.icon_of(POWER)
			and marks[0].drawn_color().is_equal_approx(gold)
			and label != null and _leads(marks[0], label)
	), "%d icons" % [marks.size()])
	holder.free()


# The key's tiles: 40-unit chip squares, radius 8, the 26-unit icon in the text colour, the name
# under each at 13; None's tile dashed, reading "none", its name muted.
func _test_key_tiles() -> void:
	var holder: Control = Control.new()
	holder.theme = load(BATTLE_THEME)
	_root.add_child(holder)
	var key: BoardKey = KEY_SCENE.instantiate()
	holder.add_child(key)
	var chip: Color = UiTokens.combat_color(UiTokens.COMBAT_CHIP)
	var text: Color = UiTokens.combat_color(UiTokens.COMBAT_TEXT)
	var wrong: PackedStringArray = []
	var names: PackedStringArray = []
	for row: BoardKeyRow in key.get_rows():
		var tile: ProfileKeyTile = row.get_tile()
		var square: PanelContainer = tile.get_tile()
		var mark: ProfileMark = tile.get_profile_mark()
		names.append(tile.get_profile_name())
		var name_label: Label = tile.get_node(^"%Name") as Label
		if (
				square.custom_minimum_size != Vector2(TILE_SIZE, TILE_SIZE)
				or name_label.get_theme_font_size(&"font_size") != NAME_SIZE
		):
			wrong.append("%s: tile %s, name %d" % [
				tile.get_profile_name(), square.custom_minimum_size,
				name_label.get_theme_font_size(&"font_size"),
			])
		if tile.profile == NONE:
			if not tile.is_dashed() or tile.get_none_text() != "none" or mark.visible:
				wrong.append("None: dashed %s, '%s'" % [tile.is_dashed(), tile.get_none_text()])
			continue
		var style: StyleBoxFlat = square.get_theme_stylebox(&"panel") as StyleBoxFlat
		if (
				style == null or not style.bg_color.is_equal_approx(chip)
				or style.corner_radius_top_left != TILE_RADIUS
				or tile.is_dashed() or not mark.visible
				or not is_equal_approx(mark.mark_size, TILE_ICON_SIZE)
				or not mark.drawn_color().is_equal_approx(text)
		):
			wrong.append("%s: style %s, icon %.0f" % [tile.get_profile_name(), style, mark.mark_size])
	_check.call("key tiles: 40-unit chip tiles with the 26-unit icon; None dashed, 'none'", (
			wrong.is_empty() and names == PackedStringArray(["Power", "Balance", "Nimble", "None"])
	), "%s; %s" % [", ".join(names), "; ".join(wrong)])
	holder.free()


# The rules read as profiles-and-defense.md words them, and the tooltip heading names the rule.
func _test_rule_words() -> void:
	var wrong: PackedStringArray = []
	for profile: WeaponProfile.Profile in RULE_WORDS:
		if ProfileMark.rule_text(profile) != RULE_WORDS[profile]:
			wrong.append(ProfileMark.rule_text(profile))
	_check.call("rule words: each profile's rule as before", (
			wrong.is_empty() and ProfileMark.tip_title(POWER) == "Power: Smash"
			and ProfileMark.rule_name(NONE).is_empty()
	), "; ".join(wrong))


func _board(case_name: String) -> BattleViewCases.Board:
	var map: CombatMapDefinition = load(M1_DEFINITION) as CombatMapDefinition
	if map == null:
		_check.call(case_name, false, M1_DEFINITION)
		return null
	var run: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, SEED, PackedInt32Array([0])
	)
	var battle: CombatEncounter = BattleViewCases.begin_m1(_catalog, map, run)
	if battle == null:
		_check.call(case_name, false, "begin_battle gave no battle")
		run.close()
		return null
	var board: BattleViewCases.Board = BattleViewCases.Board.new()
	board.run = run
	board.battle = battle
	board.session = battle.get_session(0)
	board.view = VIEW_SCENE.instantiate()
	_root.add_child(board.view)
	board.view.bind(board.session)
	return board


# What is wrong with the import at path for a drawing largest pixels across; empty for nothing.
static func _import_problem(path: String, largest: float) -> String:
	var settings: ConfigFile = ConfigFile.new()
	if settings.load(path + ".import") != OK:
		return "no import file"
	var problems: PackedStringArray = []
	if settings.get_value("params", "compress/mode", -1) != 0:
		problems.append("not lossless")
	if settings.get_value("params", "mipmaps/generate", false) != true:
		problems.append("no mipmaps")
	var texture: Texture2D = load(path) as Texture2D
	if texture == null:
		return "doesn't load"
	if float(texture.get_width()) < largest or float(texture.get_height()) < largest:
		problems.append("%s under %.0f" % [texture.get_size(), largest])
	var image: Image = texture.get_image()
	if image == null or not image.has_mipmaps():
		problems.append("no mipmaps in the image")
	elif not _is_white(image):
		problems.append("not white")
	return ", ".join(problems)


# Whether every pixel drawn at least half opaque is white, so modulate gives its colour exactly.
static func _is_white(image: Image) -> bool:
	var drawn: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a < 0.5:
				continue
			drawn += 1
			if pixel.r < 0.99 or pixel.g < 0.99 or pixel.b < 0.99:
				return false
	return drawn > 0


# Whether mark sits just before control in the same container.
static func _leads(mark: Control, control: Control) -> bool:
	return (
			control != null and mark.get_parent() == control.get_parent()
			and mark.get_index() + 1 == control.get_index()
	)


static func _path_of(texture: Texture2D) -> String:
	return "" if texture == null else texture.resource_path
