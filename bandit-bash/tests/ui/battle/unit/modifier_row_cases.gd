# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     modifier_row_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 5, 2026
# ==============================================================================

extends RefCounted
## The modifier row under the HP bar (RF-063) for the ui/board suite: a unit with only always-on
## traits shows no row; a conditional modifier (the Hound's Pack beside another) shows one icon
## and its tooltip; three icons overflow the HP bar's width and scroll so each shows in turn, held
## still while pointed at; a timed modifier (Haunted's ban) comes and goes on a bound board only as
## its fact plays, never ahead; a source the glyph table doesn't list gets the generic glyph, and
## every listed glyph is in the font; the unit detail lists each modifier as a focus row for keys
## and pads. No autoload is named or needed.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")
const INFO_SCENE: PackedScene = preload("res://ui/battle/unit/unit_info.tscn")
const LAYER_SCENE: PackedScene = preload("res://ui/battle/unit/unit_info_layer.tscn")
const TOKEN_SCENE: PackedScene = preload("res://ui/battle/unit/unit_token.tscn")
const DETAIL_SCENE: PackedScene = preload("res://ui/battle/unit/unit_detail_panel.tscn")
const MDI_FONT: String = "res://assets/fonts/material_design_icons/material_design_icons.ttf"

# Any fixed seed: no case compares golden numbers.
const SEED: int = 0x0D1CE

# The Haunted curse, whose one effect gives a unit a timed Block ban.
const HAUNTED: String = "haunted"

# The HP bar's width and the icons' (P14 questions 5 and 6): two 16-unit circles and the 4-unit
# gap fit in 44; a third overflows by 12.
const ROW_WIDTH: float = 44.0
const THREE_OVERFLOW: float = 12.0

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null
var _table: ModifierGlyphTable = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where the scenes are added, so their nodes are in the tree.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_table = ModifierGlyphTable.load_default()
	_test_none()
	_test_own_level()
	_test_one_with_tooltip()
	_test_scroll()
	_test_playback()
	_test_generic_glyph()
	_test_glyphs_in_font()
	_test_detail()


# A Lance Armor alone: its Bulwark is always on, so nothing shows; its info hides the row.
func _test_none() -> void:
	var session: CombatSession = _battle()
	var id: String = _place(session, "lance_armor", PLAYER, Vector2i(0, 0))
	var views: Array[ModifierViewModel] = ModifierViewModel.read_unit(session, id, _table)
	var host: CanvasLayer = _host()
	var info: UnitInfo = INFO_SCENE.instantiate()
	host.add_child(info)
	info.show_modifiers(views)
	_check.call("modifier row: a unit with only always-on traits shows no row", (
			views.is_empty() and not info.get_modifier_row().visible
	), _names(views))
	_free(host)


# An always-on +1 armor per this unit's level: the engine still reads it on every query, but no
# move on the board changes it, so it shows no row, like any always-on trait (BUG-093).
func _test_own_level() -> void:
	var session: CombatSession = _battle()
	var id: String = _place(session, "lance_armor", PLAYER, Vector2i(0, 0))
	var before: float = session.stats(id).get_value(CombatValue.Key.ARMOR)
	var per_level: ModifyValue = ModifyValue.new()
	per_level.key = CombatValue.Key.ARMOR
	per_level.value = 1.0
	per_level.per = LevelOf.new()
	var definition: EffectDefinition = EffectDefinition.new()
	definition.id = "own_level_armor"
	definition.operations = [per_level]
	session.engine.register(EffectInstance.new(
			session.ids.next_effect_id("Own Level"), definition,
			EffectOwner.for_unit(id, 0, PLAYER), Modifier.SourceKind.UNIT_TRAIT, "Own Level",
	))
	var after: float = session.stats(id).get_value(CombatValue.Key.ARMOR)
	var views: Array[ModifierViewModel] = ModifierViewModel.read_unit(session, id, _table)
	_check.call("modifier row: a per amount of the unit's own level shows no row", (
			per_level.is_live() and after > before and views.is_empty()
	), "armor %.1f -> %.1f; %s" % [before, after, _names(views)])


# Two Hounds side by side: each one's Pack (+2 Attack per adjacent ally) shows one icon, its glyph
# the table's; pointed at, the tooltip shows the source's name, effect text and change.
func _test_one_with_tooltip() -> void:
	var session: CombatSession = _battle()
	var first: String = _place(session, "hound", ENEMY, Vector2i(0, 0))
	_place(session, "hound", ENEMY, Vector2i(1, 0))
	var host: CanvasLayer = _host()
	var layer: UnitInfoLayer = LAYER_SCENE.instantiate()
	host.add_child(layer)
	var token: UnitToken = TOKEN_SCENE.instantiate()
	host.add_child(token)
	var info: UnitInfo = layer.add_info(first, token)
	layer.bind(session)
	layer.refresh_modifiers()
	var icons: Array[ModifierIcon] = info.get_modifier_row().get_icons()
	var view: ModifierViewModel = token.modifiers[0] if token.modifiers.size() == 1 else null
	var pack: EffectInstance = _instance_of(session, first, "pack")
	_check.call("modifier row: one modifier (Pack beside another Hound) shows one icon", (
			icons.size() == 1 and view != null and pack != null
			and view.source_id == pack.instance_id
			and icons[0].get_glyph_text() == String.chr(_table.glyph_for("pack"))
			and info.get_modifier_row().visible and not info.get_modifier_row().is_scrolling()
	), "%d icons; %s" % [icons.size(), _names(token.modifiers)])
	if icons.size() == 1 and pack != null:
		layer.point_at(icons[0])
		var texts: PackedStringArray = layer.get_tip().get_texts()
		_check.call("modifier row: its tooltip names the source, its effect text and change", (
				layer.get_pointed_icon() == icons[0] and layer.get_tip().visible
				and texts[0] == pack.label
				and texts[1] == EffectTerms.plain_text(pack.definition.describe_marked())
				and texts[2] == view.change_text() and not texts[2].is_empty()
		), str(texts))
		layer.point_at(null)
		_check.call("modifier row: pointing away hides the tooltip", (
				layer.get_pointed_icon() == null and not layer.get_tip().visible
		))
	var alone: CombatSession = _battle()
	var lone: String = _place(alone, "hound", ENEMY, Vector2i(0, 0))
	_check.call("modifier row: a Hound with no ally beside it shows no Pack", (
			ModifierViewModel.read_unit(alone, lone, _table).is_empty()
	))
	_free(host)


# Three icons overflow the 44-unit row by 12: the first two show, the row scrolls to the third
# after its end pause and back, and holds still while held.
func _test_scroll() -> void:
	var host: CanvasLayer = _host()
	var info: UnitInfo = INFO_SCENE.instantiate()
	host.add_child(info)
	var row: ModifierRow = info.get_modifier_row()
	info.show_modifiers(_made_views(2))
	_check.call("modifier row: two icons fit the HP bar's width and don't scroll", (
			is_equal_approx(row.size.x, ROW_WIDTH) and not row.is_scrolling()
			and row.is_icon_shown(0) and row.is_icon_shown(1)
	), "width %.1f, range %.1f" % [row.size.x, row.get_scroll_range()])
	info.show_modifiers(_made_views(3))
	var starts_left: bool = (
			row.is_scrolling() and row.is_icon_shown(0) and row.is_icon_shown(1)
			and not row.is_icon_shown(2)
			and is_equal_approx(row.get_scroll_range(), THREE_OVERFLOW)
	)
	var to_end: float = row.end_pause + THREE_OVERFLOW / row.scroll_speed
	row.advance_scroll(to_end)
	var reaches_last: bool = (
			is_equal_approx(row.get_scroll(), THREE_OVERFLOW) and row.is_icon_shown(2)
	)
	row.advance_scroll(to_end)
	var comes_back: bool = is_zero_approx(row.get_scroll()) and row.is_icon_shown(0)
	_check.call("modifier row: three icons scroll so every one shows in turn", (
			starts_left and reaches_last and comes_back
	), "range %.1f, scroll %.1f" % [row.get_scroll_range(), row.get_scroll()])
	row.set_held(true)
	row.advance_scroll(to_end)
	var held: bool = is_zero_approx(row.get_scroll())
	row.set_held(false)
	row.advance_scroll(to_end)
	_check.call("modifier row: held, it holds still; let go, it runs on", (
			held and is_equal_approx(row.get_scroll(), THREE_OVERFLOW)
	), "scroll %.1f" % [row.get_scroll()])
	info.show_modifiers(_made_views(0))
	_check.call("modifier row: emptied, it hides and stops", (
			not row.visible and not row.is_scrolling()
	))
	_free(host)


# On a bound M1 board, Haunted's ban given to a player unit shows only once its MODIFIER_GAINED
# fact plays, though the state holds it at once; its MODIFIER_EXPIRED takes it away the same way.
func _test_playback() -> void:
	var map: CombatMapDefinition = load(M1_DEFINITION) as CombatMapDefinition
	var run: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, SEED, PackedInt32Array([0])
	)
	var battle: CombatEncounter = BattleViewCases.begin_m1(_catalog, map, run)
	if battle == null:
		_check.call("modifier row: the M1 board begins", false, "")
		run.close()
		return
	var session: CombatSession = battle.get_session(0)
	var view: BattleView = VIEW_SCENE.instantiate()
	_root.add_child(view)
	view.bind(session)
	BattleViewCases.settle(view)
	var unit_id: String = session.state.units_of(PLAYER)[0]
	var token: UnitToken = view.token_of(unit_id)
	_check.call("modifier row: the board's layer follows its session", (
			view.get_info_layer().get_session() == session and token.modifiers.is_empty()
	), _names(token.modifiers))
	var curse: EffectInstance = null
	for instance: EffectInstance in Loadout.heirloom_effects(_catalog, HAUNTED, 0, session.ids):
		session.engine.register(instance)
		curse = instance
	var timed: AddTimedModifier = _timed_op(curse)
	if timed == null:
		_check.call("modifier row: Haunted has a timed modifier", false, "")
		view.free()
		run.close()
		return
	var modifier: Modifier = Modifier.new(
			timed.key, timed.mode, timed.value, curse.source_kind, curse.instance_id, curse.label
	)
	var mark: int = session.engine.fact_log.size()
	session.engine.add_timed_modifier(
			unit_id, modifier, timed.end, timed.uses, curse.instance_id,
			curse.definition.operations.find(timed),
	)
	session.playback.enqueue(session.engine.fact_log.slice(mark))
	var in_state: int = ModifierViewModel.read_unit(session, unit_id, _table).size()
	var before: int = token.modifiers.size()
	BattleViewCases.settle(view)
	var shown: Array[ModifierViewModel] = token.modifiers
	_check.call("modifier row: a timed modifier shows only once its fact plays", (
			in_state == 1 and before == 0 and shown.size() == 1
			and shown[0].source_id == curse.instance_id and shown[0].count == 1
			and shown[0].glyph == _table.glyph_for("haunting")
			and token.info.get_modifier_row().visible
	), "state %d, before %d, after %s" % [in_state, before, _names(shown)])
	mark = session.engine.fact_log.size()
	session.engine.reach_boundary(EffectEngine.Boundary.COMBAT_END)
	session.playback.enqueue(session.engine.fact_log.slice(mark))
	var still: int = token.modifiers.size()
	BattleViewCases.settle(view)
	_check.call("modifier row: it goes only once its expiry plays", (
			still == 1 and token.modifiers.is_empty()
			and not token.info.get_modifier_row().visible
	), "before %d, after %s" % [still, _names(token.modifiers)])
	view.free()
	run.close()


# A source the table doesn't list (Bulwark, an always-on trait read on its own) gets the generic
# glyph; so does an unknown id.
func _test_generic_glyph() -> void:
	var session: CombatSession = _battle()
	var id: String = _place(session, "lance_armor", PLAYER, Vector2i(0, 0))
	var bulwark: EffectInstance = _instance_of(session, id, "bulwark")
	var generic: int = ModifierGlyphTable.codepoint_of(_table.generic_glyph)
	var view: ModifierViewModel = null
	if bulwark != null:
		view = ModifierViewModel.of_source(session, bulwark.instance_id, _table)
	_check.call("modifier row: an unlisted source gets the generic glyph", (
			generic > 0 and view != null and view.glyph == generic
			and not _table.has_glyph("bulwark", view.carrier_id)
			and _table.glyph_for("no_such_effect") == generic
	), "generic %X, view %s" % [generic, "none" if view == null else "%X" % [view.glyph]])


# Every glyph the table names, and the generic one, is drawn by the font.
func _test_glyphs_in_font() -> void:
	var font: FontFile = load(MDI_FONT) as FontFile
	var missing: PackedStringArray = []
	var codes: PackedStringArray = [_table.generic_glyph]
	for key: String in _table.glyphs:
		codes.append(_table.glyphs[key])
	for code: String in codes:
		var codepoint: int = ModifierGlyphTable.codepoint_of(code)
		if font == null or codepoint <= 0 or not font.has_char(codepoint):
			missing.append(code)
	_check.call("modifier row: every glyph in the table is in the MDI font", (
			font != null and missing.is_empty()
	), ", ".join(missing))


# The unit detail lists a Hound's Pack with its glyph, name and text as a focus row, so keys and
# pads reach it; a unit with none hides the section.
func _test_detail() -> void:
	var session: CombatSession = _battle()
	var first: String = _place(session, "hound", ENEMY, Vector2i(0, 0))
	_place(session, "hound", ENEMY, Vector2i(1, 0))
	var lone: String = _place(session, "lance_armor", PLAYER, Vector2i(2, 2))
	var detail: UnitDetailViewModel = UnitDetailViewModel.build(session, first)
	var host: CanvasLayer = _host()
	var panel: UnitDetailPanel = DETAIL_SCENE.instantiate()
	host.add_child(panel)
	panel.show_detail(detail)
	var rows: Array[DetailModifierRow] = panel.get_modifier_rows()
	var texts: PackedStringArray = []
	if rows.size() == 1:
		texts = rows[0].get_texts()
	var modifier: ModifierViewModel = detail.modifiers[0] if detail.modifiers.size() == 1 else null
	_check.call("modifier row: the unit detail lists each modifier with glyph, name and text", (
			modifier != null and rows.size() == 1 and texts.size() == 3
			and texts[0] == modifier.glyph_text() and texts[1] == modifier.name
			and texts[2].begins_with(modifier.text)
			and texts[2].contains(modifier.change_text())
	), str(texts))
	var reachable: bool = rows.size() == 1 and panel.get_focus_rows().has(rows[0])
	_check.call("modifier row: each modifier is a focus row for keys and pads", (
			reachable and rows[0].focus_mode != Control.FOCUS_NONE
	))
	var report: PackedStringArray = panel.get_texts()
	_check.call("modifier row: the detail's report lists the modifier", (
			not report.is_empty() and report[report.size() - 1].contains(
					"Active modifiers:"
			) and modifier != null and report[report.size() - 1].contains(modifier.name)
	), report[report.size() - 1] if not report.is_empty() else "")
	panel.show_detail(UnitDetailViewModel.build(session, lone))
	_check.call("modifier row: a unit with none shows no modifier section", (
			panel.get_modifier_rows().is_empty()
	))
	_free(host)


# Views made by hand, count of them, each with its own name and the generic glyph.
func _made_views(count: int) -> Array[ModifierViewModel]:
	var views: Array[ModifierViewModel] = []
	for i: int in count:
		var view: ModifierViewModel = ModifierViewModel.new()
		view.source_id = "made:%d" % [i]
		view.name = "Made %d" % [i]
		view.glyph = ModifierGlyphTable.codepoint_of(_table.generic_glyph)
		views.append(view)
	return views


# The effect with definition id effect_id carried by unit_id; null for none.
func _instance_of(session: CombatSession, unit_id: String, effect_id: String) -> EffectInstance:
	for instance: EffectInstance in session.engine.get_instances():
		if (
				instance.owner != null and instance.owner.holder_id == unit_id
				and instance.definition != null and instance.definition.id == effect_id
		):
			return instance
	return null


# The first AddTimedModifier of instance's effect; null for none.
func _timed_op(instance: EffectInstance) -> AddTimedModifier:
	if instance == null or instance.definition == null:
		return null
	for operation: EffectOperation in instance.definition.operations:
		if operation is AddTimedModifier:
			return operation as AddTimedModifier
	return null


func _names(views: Array[ModifierViewModel]) -> String:
	var names: PackedStringArray = []
	for view: ModifierViewModel in views:
		names.append("%s x%d [%s]" % [view.name, view.count, view.change_text()])
	return "[%s]" % [", ".join(names)]


func _host() -> CanvasLayer:
	var host: CanvasLayer = CanvasLayer.new()
	_root.add_child(host)
	return host


func _free(host: CanvasLayer) -> void:
	_root.remove_child(host)
	host.free()


# A 3 × 3 plain map with no units.
func _battle() -> CombatSession:
	var layout: MapLayout = MapLayout.new()
	layout.map_id = "modifier_row"
	var plain: MapLayout.Terrain = MapLayout.Terrain.from_definition(
			MapLoader.load_terrain("plain")
	)
	for x: int in 3:
		for y: int in 3:
			layout.set_terrain(Vector2i(x, y), plain)
	return CombatSession.new(
			0, PackedInt32Array([0]), MapGrid.new(layout), ForecastRolls.new(),
			InstanceIdAllocator.new()
	)


# Loads a new level-1 unit of type_id for side and places it at tile; its id, or empty with a
# failed case.
func _place(
		session: CombatSession, type_id: String, side: CombatFact.CombatSide, tile: Vector2i
) -> String:
	var ids: InstanceIdAllocator = session.ids
	var unit_id: String = ids.next_enemy_id(type_id) if side == ENEMY else ids.next_unit_id(type_id)
	var unit: UnitInstance = UnitInstance.new(unit_id, type_id)
	var seat: int = -1 if side == ENEMY else 0
	var items: Dictionary[String, ItemInstance] = {}
	var loaded: Loadout.LoadedUnit = Loadout.load_unit(_catalog, unit, items, side, seat, ids)
	if not loaded.is_loaded() or not loaded.problems.is_empty():
		_check.call("modifier row: %s loads" % [type_id], false, str(loaded.problems))
		return ""
	for instance: EffectInstance in loaded.effects:
		session.engine.register(instance)
	loaded.state.tile = tile
	if not session.add_unit(loaded.state, loaded.bases):
		_check.call("modifier row: %s placed" % [type_id], false, "")
		return ""
	return unit_id
