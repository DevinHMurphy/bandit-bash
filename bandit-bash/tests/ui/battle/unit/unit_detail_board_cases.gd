# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_detail_board_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The unit detail on revision 6, for the ui/board suite: each board state (an ally, an enemy,
## Clouded Sight, Haunted, Stance past its maximum, the Thief's three slots); the effective grid's
## numbers against the HUD's formulas, a staff's and an empty hand's dashes; A, a click and
## left and right on the grid explaining a cell; Short and Extended details, and the setting they follow;
## the rarity look of a card for each rarity, a Basic default weapon and a Unique item; the ban
## mark beside the HP bar on the detail and on the HUD unit panel; Previous and Next naming their
## keys; and an empty slot's dashed square.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const ObjectCases = preload("res://tests/map/object_cases.gd")

const DETAIL_SCENE: PackedScene = preload("res://ui/battle/unit/unit_detail_panel.tscn")
const GEAR_SCENE: PackedScene = preload("res://ui/battle/unit/detail/detail_gear_row.tscn")
const UNIT_PANEL_SCENE: PackedScene = preload("res://ui/battle/unit/unit_panel.tscn")

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const SAVE_SERVICE_PATH: NodePath = ^"/root/SaveService"

# The Thief's trait text and its dagger's crit multiplier (data/units/thief.tres).
const THIEF_CRIT_TEXT: String = "+15 Crit"
const DAGGER_CRIT: String = "×3"

const KEG_ROWS: Array[String] = ["plain plain plain"]

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null
var _next_x: int = 0


func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_ally()
	_test_enemy_and_clouded()
	_test_haunted_and_over()
	_test_thief()
	_test_grid()
	_test_unarmed()
	_test_explain()
	_test_detail_level()
	_test_rarity()
	_test_unit_panel_ban()


# An ally: its name, HP and growth in the header; the table without HP; the three gear cards; no
# enemy section; an empty Equipment slot's dashed square; Previous and Next naming their keys.
func _test_ally() -> void:
	var session: CombatSession = _battle()
	var id: String = _place(session, "archer", PLAYER)
	var view: UnitDetailViewModel = UnitDetailViewModel.build(session, id)
	var panel: UnitDetailPanel = _open(view)
	var header: PackedStringArray = panel.get_header().get_texts()
	var labels: PackedStringArray = []
	for row: DetailStatRow in panel.get_value_rows():
		labels.append(row.get_texts()[0])
	var slots: PackedStringArray = []
	for row: DetailGearRow in panel.get_gear_rows():
		slots.append(row.get_texts()[0] if row.visible else "-")
	_check.call("detail (ally): the header names it with its HP; the table has no HP row", (
			header[0] == view.name
			and header[2] == "%d / %d" % [view.hp, view.max_hp]
			and not labels.has("HP") and labels.has("MGT")
			and not panel.get_enemy_section().visible
	), "%s; %s" % [header, labels])
	_check.call("detail (ally): Weapon, Equipment and Pouch cards", (
			slots == PackedStringArray(["Weapon", "Equipment", "Pouch"])
	), str(slots))
	var equipment: DetailGearRow = panel.get_gear_rows()[1]
	var dashes: DashedBorder = equipment.get_art_frame().get_dashed_border()
	_check.call("detail (ally): an empty slot shows a dashed square and Empty", (
			view.equipment_name.is_empty()
			and equipment.is_empty_shown() and dashes.visible
			and equipment.get_texts()[1] == equipment.empty_text
			and equipment.get_look() == RarityStyle.Look.NONE
	), "%s, dashes %s" % [equipment.get_texts(), dashes.visible])
	var buttons: Array[Button] = panel.get_header().get_step_buttons()
	var keys: PackedStringArray = []
	for button: Button in buttons:
		keys.append((button as DetailKeyButton).get_texts()[0])
	_check.call("detail (ally): Previous and Next name LB and RB with no hint bar", (
			keys == PackedStringArray(["LB", "RB"])
	), str(keys))
	_close(panel)


# An enemy: its section with its prefix; under Clouded Sight "Intent: —", the clouded line, no
# target rule.
func _test_enemy_and_clouded() -> void:
	var session: CombatSession = _battle()
	var id: String = _place(session, "hound", ENEMY)
	var view: UnitDetailViewModel = UnitDetailViewModel.build(session, id)
	view.prefix = UnitDetailViewModel.EffectLine.new()
	view.prefix.label = "Mighty"
	view.prefix.text = "+3 MGT."
	view.target_rule_text = "Nearest foe it can hit"
	view.intent_text = "Attack Archer"
	var panel: UnitDetailPanel = _open(view)
	var section: DetailEnemySection = panel.get_enemy_section()
	var shown: PackedStringArray = section.get_texts()
	_check.call("detail (enemy): its section shows the prefix, intent and target rule", (
			section.visible
			and shown[4] == section.prefix_format % ["Mighty", "+3 MGT."]
			and shown[0] == section.intent_format % ["Attack Archer"]
			and shown[1] == section.rule_format % ["Nearest foe it can hit"]
			and shown[5].is_empty()
	), str(shown))
	var clouded: UnitDetailViewModel = UnitDetailViewModel.build(session, id, null, false)
	panel.show_detail(clouded)
	shown = section.get_texts()
	_check.call("detail (Clouded Sight): Intent —, the clouded line, no target rule", (
			clouded.is_intent_hidden
			and shown[0] == section.no_intent_text
			and shown[1].is_empty()
			and shown[5] == section.clouded_text
			and section.get_rule_icon() == null
	), str(shown))
	_close(panel)


# Haunted: the ban mark beside the HP bar in the shield's place, with its words; Block held still
# shows its count. Stance past its maximum reads "N over".
func _test_haunted_and_over() -> void:
	var session: CombatSession = _battle()
	var id: String = _place(session, "fighter", PLAYER)
	var view: UnitDetailViewModel = UnitDetailViewModel.build(session, id)
	view.can_gain_block = false
	view.block = 0
	view.stance = view.stance_max + 1
	var panel: UnitDetailPanel = _open(view)
	var header: UnitDetailHeader = panel.get_header()
	var texts: PackedStringArray = header.get_texts()
	_check.call("detail (Haunted): the ban mark beside the HP bar and Can't gain Block", (
			header.get_ban_mark().is_shown()
			and not header.get_block_badge().visible
			and texts[9] == header.block_ban_text
	), str(texts))
	_check.call("detail (Stance past max): the Stance line reads 1 over", (
			texts[4] == header.stance_format % [view.stance, view.stance_max]
					+ header.stance_over_format % [1]
	), texts[4])
	view.block = 3
	panel.show_detail(view)
	_check.call("detail (Haunted): Block already held shows its count, not the mark", (
			not header.get_ban_mark().is_shown() and header.get_block_badge().visible
	), str(header.get_texts()))
	_close(panel)


# The Thief: three slots, no Trinket; its dagger tagged Default, Basic, with ×3 crits; its
# trait Opportunist's +15 Crit.
func _test_thief() -> void:
	var session: CombatSession = _battle()
	var id: String = _place(session, "thief", PLAYER)
	var view: UnitDetailViewModel = UnitDetailViewModel.build(session, id)
	var panel: UnitDetailPanel = _open(view)
	panel.follows_setting = false
	panel.detail_level = SettingsData.DetailLevel.EXTENDED
	var weapon: DetailGearRow = panel.get_gear_rows()[0]
	var rows: String = "\n".join(weapon.get_extended_rows().get_texts())
	var traits: PackedStringArray = []
	for line: UnitDetailViewModel.EffectLine in view.traits:
		traits.append(line.text)
	_check.call("detail (Thief): three slots, its default dagger Basic with ×3 crits", (
			view.gear.size() == 3
			and weapon.is_default_tag_shown()
			and weapon.get_look() == RarityStyle.Look.NONE
			and rows.contains(DAGGER_CRIT)
	), "%d cards; %s" % [view.gear.size(), rows])
	_check.call("detail (Thief): Opportunist's +15 Crit", (
			" ".join(traits).contains(THIEF_CRIT_TEXT)
	), str(traits))
	_close(panel)


# The grid's numbers are HudViewModel.effective_values'; a staff dashes DMG, HIT and CRIT and says
# why.
func _test_grid() -> void:
	var session: CombatSession = _battle()
	var archer: String = _place(session, "archer", PLAYER)
	var medic: String = _place(session, "battle_medic", PLAYER)
	var panel: UnitDetailPanel = _open(UnitDetailViewModel.build(session, archer))
	var values: PackedInt32Array = HudViewModel.effective_values(session, archer)
	var shown: PackedStringArray = []
	for cell: DetailGridCell in panel.get_grid_cells():
		shown.append(" ".join(cell.get_texts()))
	var expected: PackedStringArray = []
	for i: int in values.size():
		expected.append("%s %d" % [HudViewModel.EFFECTIVE_NAMES[i], values[i]])
	_check.call("detail grid: the Archer's cells are the HUD's effective values", (
			shown == expected
	), "%s / %s" % [shown, expected])
	var staff: UnitDetailViewModel = UnitDetailViewModel.build(session, medic)
	panel.show_detail(staff)
	var dashes: PackedStringArray = []
	for cell: DetailGridCell in panel.get_grid_cells():
		dashes.append(cell.get_texts()[1])
	var staff_values: PackedInt32Array = HudViewModel.effective_values(session, medic)
	_check.call("detail grid: a staff dashes DMG, HIT and CRIT and keeps the rest", (
			dashes.slice(0, HudViewModel.STRIKE_VALUES) == PackedStringArray(["—", "—", "—"])
			and dashes[3] == "%d" % [staff_values[3]]
			and staff.grid[0].explanation == UnitDetailViewModel.EXPLAIN_STAFF % ["DMG"]
	), "%s; %s" % [dashes, staff.grid[0].explanation])
	_close(panel)


# A unit with nothing in hand (a powder keg) dashes DMG, HIT and CRIT for its empty hand.
func _test_unarmed() -> void:
	var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new(KEG_ROWS, [
		[Vector2i(0, 0), MapLayout.ObjectKind.POWDER_KEG, -1, -1, 1],
	])
	world.add_unit("p1", PLAYER, Vector2i(2, 0))
	world.open()
	var view: UnitDetailViewModel = UnitDetailViewModel.build(world.session, "object:0")
	var first: UnitDetailViewModel.GridCell = null if view == null else view.grid[0]
	_check.call("detail grid: an empty hand dashes DMG and says why", (
			first != null and not first.is_shown
			and first.explanation == UnitDetailViewModel.EXPLAIN_UNARMED % ["DMG"]
	), "" if first == null else first.explanation)


# A on a focused cell, a click on another and right then A each show that cell's sum.
func _test_explain() -> void:
	var session: CombatSession = _battle()
	var id: String = _place(session, "archer", PLAYER)
	var view: UnitDetailViewModel = UnitDetailViewModel.build(session, id)
	var panel: UnitDetailPanel = _open(view)
	var cells: Array[DetailGridCell] = panel.get_grid_cells()
	var prompt: String = panel.get_explanation()
	cells[1].grab_focus()
	panel._input(_action(&"ui_accept"))
	var on_accept: String = panel.get_explanation()
	panel._input(_action(&"ui_right"))
	var moved: bool = cells[2].has_focus()
	panel._input(_action(&"ui_accept"))
	var on_right: String = panel.get_explanation()
	cells[4].pressed.emit()
	var on_click: String = panel.get_explanation()
	_check.call("detail grid: A explains the focused cell, its sum the session's", (
			prompt == panel.explain_prompt_text
			and on_accept == view.grid[1].explanation
			and on_accept.begins_with("HIT %d = " % [view.grid[1].value])
	), "'%s' / '%s'" % [prompt, on_accept])
	_check.call("detail grid: right steps to the next cell; a click explains its cell", (
			moved and on_right == view.grid[2].explanation
			and on_click == view.grid[4].explanation
	), "moved %s; '%s'; '%s'" % [moved, on_right, on_click])
	panel.get_close_button().grab_focus()
	_close(panel)


# Short hides the Extended rows and Extended shows them; following the setting reads it.
func _test_detail_level() -> void:
	var session: CombatSession = _battle()
	var id: String = _place(session, "archer", PLAYER)
	var view: UnitDetailViewModel = UnitDetailViewModel.build(session, id)
	var panel: UnitDetailPanel = _open(view)
	panel.follows_setting = false
	panel.detail_level = SettingsData.DetailLevel.SHORT
	var weapon: DetailGearRow = panel.get_gear_rows()[0]
	var short_shown: bool = weapon.get_extended_rows().visible
	panel.detail_level = SettingsData.DetailLevel.EXTENDED
	var rows: PackedStringArray = weapon.get_extended_rows().get_texts()
	_check.call("detail level: Short shows no Extended rows; Extended the weapon's Reach", (
			not short_shown and weapon.get_extended_rows().visible
			and " | ".join(rows).contains("Reach: ") and " | ".join(rows).contains("Weight: ")
	), str(rows))
	var service: Node = _root.get_node_or_null(SAVE_SERVICE_PATH)
	var settings: SettingsData = null
	if service != null:
		settings = service.get(&"settings") as SettingsData
	if settings == null:
		_check.call("detail level: SaveService holds settings to follow", false, "none")
		_close(panel)
		return
	var before: SettingsData.DetailLevel = settings.detail_level
	settings.detail_level = SettingsData.DetailLevel.EXTENDED
	panel.follows_setting = true
	panel.detail_level = SettingsData.DetailLevel.SHORT
	panel.show_detail(view)
	var followed: SettingsData.DetailLevel = panel.detail_level
	settings.detail_level = before
	_check.call("detail level: each show reads the Item and trait details setting", (
			followed == SettingsData.DetailLevel.EXTENDED
	), str(followed))
	_close(panel)


# A card for each rarity takes its look: a band from Common, a gem from Uncommon, a glow from Rare;
# Basic none, with its type alone; Unique Common's look with "Unique" written.
func _test_rarity() -> void:
	var row: DetailGearRow = GEAR_SCENE.instantiate()
	_root.add_child(row)
	var cases: Array[Array] = [
		[ItemDefinition.Rarity.BASIC, RarityStyle.Look.NONE, "Lance"],
		[ItemDefinition.Rarity.COMMON, RarityStyle.Look.COMMON, "Common · lance"],
		[ItemDefinition.Rarity.UNCOMMON, RarityStyle.Look.UNCOMMON, "Uncommon · lance"],
		[ItemDefinition.Rarity.RARE, RarityStyle.Look.RARE, "Rare · lance"],
		[ItemDefinition.Rarity.LEGENDARY, RarityStyle.Look.LEGENDARY, "Legendary · lance"],
		[ItemDefinition.Rarity.UNIQUE, RarityStyle.Look.COMMON, "Unique · lance"],
	]
	for entry: Array in cases:
		var card: UnitDetailViewModel.GearCard = UnitDetailViewModel.GearCard.new()
		card.slot = UnitDetailViewModel.SLOT_WEAPON
		card.name = "Test Lance"
		card.kind = "lance"
		var rarity: ItemDefinition.Rarity = entry[0]
		card.rarity = rarity
		card.weapon = UnitDetailViewModel.WeaponLine.new()
		row.show_card(card, "", PLAYER, false)
		var look: RarityStyle.Look = entry[1]
		var name: String = ItemDefinition.Rarity.find_key(rarity) as String
		_check.call("rarity (%s): look, line, band, gem and glow" % [name], (
				row.get_look() == look
				and row.get_texts()[3] == entry[2]
				and RarityStyle.has_band(look) == (look != RarityStyle.Look.NONE)
				and row.get_art_frame().is_gem_shown() == (look >= RarityStyle.Look.UNCOMMON)
				and RarityStyle.has_glow(look) == (look >= RarityStyle.Look.RARE)
				and row.get_art_frame().get_corner_radius() == row.get_art_frame().square_radius
		), "look %d, line '%s'" % [row.get_look(), row.get_texts()[3]])
	var pouch: UnitDetailViewModel.GearCard = UnitDetailViewModel.GearCard.new()
	pouch.slot = UnitDetailViewModel.SLOT_POUCH
	pouch.name = "Test Tonic"
	pouch.kind = "consumable"
	pouch.rarity = ItemDefinition.Rarity.COMMON
	pouch.uses_left = 2
	row.show_card(pouch, "", PLAYER, false)
	_check.call("rarity: an item's art frame is the rounder one; its uses show", (
			row.get_art_frame().get_corner_radius() == row.get_art_frame().round_radius
			and row.get_texts()[4] == pouch.uses_text()
			and not pouch.uses_text().is_empty()
	), str(row.get_texts()))
	_root.remove_child(row)
	row.free()


# The HUD unit panel: the ban mark beside its HP bar while banned with no Block.
func _test_unit_panel_ban() -> void:
	var session: CombatSession = _battle()
	var id: String = _place(session, "fighter", PLAYER)
	var panel: UnitPanel = UNIT_PANEL_SCENE.instantiate()
	_root.add_child(panel)
	var view: HudViewModel.UnitView = HudViewModel.unit_view(session, id)
	view.can_gain_block = false
	view.block = 0
	panel.show_unit(view)
	var banned: bool = panel.get_ban_mark().is_shown() and panel.is_ban_shown()
	view.can_gain_block = true
	panel.show_unit(view)
	var free: bool = not panel.get_ban_mark().is_shown()
	_check.call("unit panel: the ban mark beside the HP bar while banned, gone after", (
			banned and free
	), "banned %s, free %s" % [banned, free])
	_root.remove_child(panel)
	panel.free()


# The detail on its own canvas layer, drawing view.
func _open(view: UnitDetailViewModel) -> UnitDetailPanel:
	var layer: CanvasLayer = CanvasLayer.new()
	_root.add_child(layer)
	var panel: UnitDetailPanel = DETAIL_SCENE.instantiate()
	panel.follows_setting = false
	layer.add_child(panel)
	panel.show_detail(view)
	return panel


func _close(panel: UnitDetailPanel) -> void:
	var layer: Node = panel.get_parent()
	_root.remove_child(layer)
	layer.free()


static func _action(action: StringName) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


func _battle() -> CombatSession:
	var layout: MapLayout = MapLayout.new()
	layout.map_id = "unit_detail_board"
	var plain: MapLayout.Terrain = MapLayout.Terrain.from_definition(
			MapLoader.load_terrain("plain")
	)
	for x: int in 6:
		layout.set_terrain(Vector2i(x, 0), plain)
	_next_x = 0
	return CombatSession.new(
			0, PackedInt32Array([0]), MapGrid.new(layout), ForecastRolls.new(),
			InstanceIdAllocator.new()
	)


# Loads a new level-1 unit of type_id for side and places it on the row's next tile; its id, or
# empty with a failed case.
func _place(session: CombatSession, type_id: String, side: CombatFact.CombatSide) -> String:
	var ids: InstanceIdAllocator = session.ids
	var unit_id: String = ""
	if side == ENEMY:
		unit_id = ids.next_enemy_id(type_id)
	else:
		unit_id = ids.next_unit_id(type_id)
	var unit: UnitInstance = UnitInstance.new(unit_id, type_id)
	var seat: int = -1 if side == ENEMY else 0
	var items: Dictionary[String, ItemInstance] = {}
	var loaded: Loadout.LoadedUnit = Loadout.load_unit(_catalog, unit, items, side, seat, ids)
	if not loaded.is_loaded() or not loaded.problems.is_empty():
		_check.call("detail board: %s loads" % [type_id], false, str(loaded.problems))
		return ""
	for record: CombatState.WeaponStats in loaded.weapons:
		session.state.add_weapon(record)
	for instance: EffectInstance in loaded.effects:
		session.engine.register(instance)
	loaded.state.tile = Vector2i(_next_x, 0)
	_next_x += 1
	if not session.add_unit(loaded.state, loaded.bases):
		_check.call("detail board: %s placed" % [type_id], false, "")
		return ""
	return unit_id
