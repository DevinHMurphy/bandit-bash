# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     gear_preview_cases.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## Two gear readouts for tests/ui/campaign/run_all.gd, on a real run's army at 1280×720: "Where
## does it go" shows each unit that can wield a weapon the stats it changes, at the row's right,
## as [WeaponCompareModel] computes them, "No stat change" for a unit holding the same; and the
## Camp's unit card fills its HP bar in the battle's ally colour ([member HpBar.fill_token]), not
## the heal green.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const Fixture = preload("res://tests/campaign/node_fixture.gd")

const PLACEMENT_SCENE: String = "res://ui/campaign/placement_panel.tscn"
const CARD_SCENE: String = "res://ui/campaign/camp_unit_card.tscn"

const RUN_SEED: int = 0x51A7
const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

var _check: Callable
var _root: Window = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the panels are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_stat_preview()
	_test_camp_hp_colour()


func _test_stat_preview() -> void:
	var session: CampaignSession = Fixture.session(RUN_SEED)
	var seat_run: SeatRun = session.run.seat_run(0)
	var bare: UnitInstance = seat_run.army[1]
	var default_weapon: WeaponDefinition = bare.default_weapon(_catalog)
	var offered: WeaponDefinition = _other_weapon(default_weapon)
	if offered == null:
		_check.call("stat preview: a second weapon of the type exists", false, "")
		return
	var twin: UnitInstance = _wielder_of(seat_run, default_weapon.weapon_type, bare)
	if twin != null:
		Fixture.give_weapon(seat_run, twin, offered.id, session.ids)
	var panel: PlacementPanel = (load(PLACEMENT_SCENE) as PackedScene).instantiate()
	panel.shows_rows = true
	_root.add_child(panel)
	panel.size = SCREEN_SIZE
	panel.open(seat_run, offered, offered.id, _catalog, session.ids)
	var rows: Array[Button] = panel.get_choice_buttons()
	var bare_text: String = _row_text(rows, seat_run.army.find(bare))
	var expected: String = _expected(default_weapon, offered)
	_check.call("stat preview: a unit on its default shows each stat the weapon changes", (
			not expected.is_empty() and bare_text.ends_with(expected)
	), "%s | want %s" % [bare_text.replace("\n", " / "), expected])
	if twin != null:
		var twin_text: String = _row_text(rows, seat_run.army.find(twin))
		_check.call("stat preview: a unit holding the same weapon shows No stat change", (
				twin_text.ends_with(PlacementPanel.NO_STAT_CHANGE)
		), twin_text.replace("\n", " / "))
	_root.remove_child(panel)
	panel.free()


func _test_camp_hp_colour() -> void:
	var card: CampUnitCard = (load(CARD_SCENE) as PackedScene).instantiate()
	_root.add_child(card)
	card.show_unit("unit:1", "archer", "Archer", 10, 20, 5)
	card.show_gain(true)
	var bar: HpBar = card.get_hp_bar()
	_check.call("camp HP (BUG-128): the bar fills in the battle's ally colour, no heal override", (
			bar.fill_token == UiTokens.COMBAT_ALLY and not (bar.get(&"_is_fill_set") as bool)
	), str(bar.fill_token))
	_root.remove_child(card)
	card.free()


# What the row shows for a unit on held taking offered: each changed WeaponCompareModel row.
func _expected(held: WeaponDefinition, offered: WeaponDefinition) -> String:
	var changes: PackedStringArray = []
	for row: WeaponCompareModel.Row in WeaponCompareModel.rows(held, null, offered):
		if row.before != row.after:
			changes.append(PlacementPanel.STAT_CHANGE % [row.label, row.before, row.after])
	return PlacementPanel.STAT_SEPARATOR.join(changes)


# Another weapon of held's type; null for none.
func _other_weapon(held: WeaponDefinition) -> WeaponDefinition:
	var kinds: Array[EffectCatalog.Kind] = [EffectCatalog.Kind.WEAPON]
	for definition: ItemDefinition in ItemPools.items_of(_catalog, kinds):
		var weapon: WeaponDefinition = definition as WeaponDefinition
		if weapon != null and weapon.id != held.id and weapon.weapon_type == held.weapon_type:
			return weapon
	return null


# Another living unit of seat_run that wields weapon_type; null for none.
func _wielder_of(seat_run: SeatRun, weapon_type: String, other: UnitInstance) -> UnitInstance:
	for unit: UnitInstance in seat_run.army:
		if unit != other and ItemPlacement.weapon_types_of(unit, _catalog).has(weapon_type):
			return unit
	return null


func _row_text(rows: Array[Button], index: int) -> String:
	if index < 0 or index >= rows.size():
		return ""
	var row: UnitPickRow = rows[index] as UnitPickRow
	return "" if row == null else row.get_row_text()
