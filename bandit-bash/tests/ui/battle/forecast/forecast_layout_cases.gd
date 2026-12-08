# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     forecast_layout_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The docked forecast's layout (Panel11, ExchangeRow, ExchangeRows, Breakdown; ui/display
## suite): a strike, a counter pointing back past a "Counter" divider, a bonus turn, the dashed
## "can't counter" row with its reason, a map object with no counter row, the crit line, the
## Defeated chip's odds, HP + Block in one number with the Block on the shield; ExchangeRow's
## harm, heal, ward and neutral looks; a staff's heal and ward rows; a shove's Move row and every
## unit it touches; Details' "Turn N · strike N" steps over the target's HP bar. Duels on a plain
## map in a real [CombatSession] (rework_forecast_cases.gd's), the panel built from its scene.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"

const ReworkForecastCases = preload("res://tests/ui/battle/forecast/rework_forecast_cases.gd")

const FORECAST_SCENE: PackedScene = preload("res://ui/battle/forecast/forecast_panel.tscn")
const ROW_SCENE: PackedScene = preload("res://ui/battle/forecast/exchange_row.tscn")

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const ATTACK: UnitTurnCommand.Action = UnitTurnCommand.Action.ATTACK
const STAFF: UnitTurnCommand.Action = UnitTurnCommand.Action.STAFF
const SHOVE: UnitTurnCommand.Action = UnitTurnCommand.Action.SHOVE

# The map object a structure case places, and its marker index.
const OBJECT_INDEX: int = 960

# A speed far past any doubling threshold, so the faster side takes a bonus turn.
const FAST_SPD: float = 40.0

var _check: Callable
var _root: Node = null
var _duels: ReworkForecastCases = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where the panels are added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_duels = ReworkForecastCases.new(check, root)


## Runs every case.
func run() -> void:
	_test_strike_and_counter()
	_test_bonus_turn()
	_test_no_counter()
	_test_structure()
	_test_crit_line()
	_test_defeat_odds()
	_test_hp_and_block()
	_test_row_looks()
	_test_staff_rows()
	_test_shove_touched()
	_test_details()


# A sword duel: the actor's strike points at the target with its Hit and damage; the counter
# points back after a divider screen readers call "Counter"; no heading names it.
func _test_strike_and_counter() -> void:
	var model: ForecastViewModel = _attack(_duels.duel("sword", "sword"), "e1")
	var panel: ForecastPanel = _panel(model)
	var rows: Array[ExchangeRow] = panel.get_rows()
	var dividers: Array[Control] = panel.get_exchange_rows().get_dividers()
	var first: ForecastViewModel.Strike = null
	var texts: PackedStringArray = ["", "", "", "", ""]
	if not model.strikes.is_empty() and not rows.is_empty():
		first = model.strikes[0]
		texts = rows[0].get_texts()
	_check.call("forecast strike: the actor's row points at the target, its Hit and damage", (
			first != null and not first.is_counter
			and rows.size() == model.strikes.size()
			and not rows[0].is_pointing_back()
			and texts[0] == "%d%%" % [first.hit]
			and texts[4] == "%d" % [first.damage]
	), "%s" % [texts])
	var counter_at: int = -1
	for i: int in model.strikes.size():
		if model.strikes[i].is_counter and counter_at < 0:
			counter_at = i
	_check.call("forecast counter: points back after a divider read as Counter", (
			counter_at > 0
			and rows[counter_at].is_pointing_back()
			and not dividers.is_empty()
			and dividers[0].accessibility_name == ExchangeRows.COUNTER_ROLE
			and rows[counter_at].accessibility_name.begins_with(ExchangeRows.COUNTER_ROLE)
			and panel.get_exchange_rows().get_heading() == ExchangeRows.EXCHANGE_HEADING
	), "counter at %d, dividers %d" % [counter_at, dividers.size()])
	panel.free()


# The faster actor's second turn: a row worded "Bonus turn" after a divider of that name.
func _test_bonus_turn() -> void:
	var session: CombatSession = _duels.duel("sword", "sword", {CombatValue.Key.SPD: FAST_SPD})
	var model: ForecastViewModel = _attack(session, "e1")
	var panel: ForecastPanel = _panel(model)
	var bonus_rows: int = 0
	for row: ExchangeRow in panel.get_rows():
		if row.get_spec().text == ExchangeRows.BONUS_TURN_TEXT:
			bonus_rows += 1
	var named: bool = false
	for divider: Control in panel.get_exchange_rows().get_dividers():
		named = named or divider.accessibility_name == ExchangeRows.BONUS_TURN_TEXT
	var marked: int = 0
	for strike: ForecastViewModel.Strike in model.strikes:
		if strike.is_bonus_turn:
			marked += 1
	_check.call("forecast bonus turn: worded on its row, after its own divider", (
			bonus_rows > 0 and bonus_rows == marked and named
	), "%d rows, %d strikes" % [bonus_rows, marked])
	panel.free()


# A bow at range 2 on a sword: the dashed grey row says the target can't counter and why; no
# counter row, and the "can't counter" note isn't repeated under the rows.
func _test_no_counter() -> void:
	var model: ForecastViewModel = _attack(_duels.duel("bow", "sword", {}, {}, 2), "e1")
	var panel: ForecastPanel = _panel(model)
	var specs: Array[ExchangeRow.Spec] = ExchangeRows.specs_of(model)
	var no_counter: ExchangeRow = null
	var counters: int = 0
	for row: ExchangeRow in panel.get_rows():
		if row.get_spec().look == ExchangeRow.Look.NO_COUNTER:
			no_counter = row
		elif row.is_pointing_back():
			counters += 1
	var texts: PackedStringArray = ["", "", "", "", ""]
	if no_counter != null:
		texts = no_counter.get_texts()
	_check.call("forecast can't counter: a dashed row with the reason, no counter row", (
			no_counter != null
			and no_counter.is_dashed()
			and counters == 0
			and texts[2] == ForecastViewModel.NO_COUNTER_TITLE % [model.target_label]
			and texts[3] == ForecastViewModel.NO_COUNTER_REACH
			and not panel.get_notes().contains("can't counter")
			and specs.size() == model.strikes.size() + 1
	), "%s | notes %s" % [texts, panel.get_notes()])
	panel.free()


# Wooden debris next to the actor: Demolish's forecast has no counter row and no dashed row, the
# object's column no Stance.
func _test_structure() -> void:
	var session: CombatSession = _duels.duel("axe", "sword", {}, {}, 3)
	var object_id: String = _place_debris(session, Vector2i(1, 2))
	var model: ForecastViewModel = _attack(session, object_id)
	var panel: ForecastPanel = _panel(model)
	var looks: PackedStringArray = []
	for row: ExchangeRow in panel.get_rows():
		looks.append(str(ExchangeRow.Look.find_key(row.get_spec().look)))
	var target: ForecastSide = panel.get_sides()[1]
	_check.call("forecast structure: no counter or can't-counter row; no Stance", (
			model.forecast != null and model.forecast.is_legal
			and model.target_side.is_object
			and not looks.is_empty()
			and not looks.has("COUNTER") and not looks.has("NO_COUNTER")
			and target.get_texts()[6].is_empty()
			and model.title.begins_with(ForecastViewModel.DEMOLISH_TITLE)
	), "%s | %s" % [looks, "" if model.forecast == null else model.forecast.reason])
	panel.free()


# The actor's crit line shows under its weapon; on an Exposed target that can be crit, with the
# crit's damage ("Crit 55% · 8 dmg").
func _test_crit_line() -> void:
	var session: CombatSession = _duels.duel("gauntlets", "sword")
	session.state.weapon("w:p1").crit = 30
	session.state.load_bases(session.engine, "p1")
	session.state.set_stance("e1", 0)
	var model: ForecastViewModel = _attack(session, "e1")
	var panel: ForecastPanel = _panel(model)
	var actor: PackedStringArray = panel.get_sides()[0].get_texts()
	var plain: ForecastViewModel = _attack(_duels.duel("sword", "sword"), "e1")
	_check.call("forecast crit line: under the weapon, with the crit's damage when it can crit", (
			actor[3] == model.actor_side.crit_line
			and actor[3].begins_with("Crit ")
			and actor[3].ends_with(" dmg")
			and plain.actor_side.crit_line.begins_with("Crit ")
			and not plain.actor_side.crit_line.contains("dmg")
	), "%s | %s" % [actor[3], plain.actor_side.crit_line])
	panel.free()


# A target the hits defeat: the Defeated chip carries the game's odds on its HP bar.
func _test_defeat_odds() -> void:
	var session: CombatSession = _duels.duel("axe", "sword")
	session.state.set_hp("e1", 3)
	var model: ForecastViewModel = _attack(session, "e1")
	var panel: ForecastPanel = _panel(model)
	var bar: HpBar = panel.get_sides()[1].get_hp_bar()
	_check.call("forecast Defeated: the chip carries the game's odds", (
			model.target_side.is_defeated
			and not model.target_side.defeat_odds.is_empty()
			and bar.get_chip() == HpBar.Chip.DEFEATED
			and bar.get_chip_text().to_lower() == (
					"defeated · %s" % [model.target_side.defeat_odds]
			)
	), "%s | %s" % [bar.get_chip_text(), model.target_side.defeat_odds])
	panel.free()


# A target with Block: its HP reads HP + Block as one number, the Block on the shield.
func _test_hp_and_block() -> void:
	var session: CombatSession = _duels.duel("sword", "sword")
	session.engine.gain_block("e1", 5.0)
	var model: ForecastViewModel = _attack(session, "e1")
	var panel: ForecastPanel = _panel(model)
	var texts: PackedStringArray = panel.get_sides()[1].get_texts()
	var hp: int = session.state.get_hp("e1")
	_check.call("forecast HP + Block: one number, the Block on the shield", (
			texts[4].begins_with("%d" % [hp + 5])
			and texts[5] == "5"
			and panel.get_sides()[1].get_hp_bar().block == 5
	), "%s" % [texts])
	panel.free()


# ExchangeRow's looks: heal and harm tinted by their colours, ward with the shield in its lead's
# place, neutral grey; a counter points back, the rest forward; "can't counter" is a box.
func _test_row_looks() -> void:
	var row: ExchangeRow = ROW_SCENE.instantiate()
	_root.add_child(row)
	row.size = Vector2(300.0, 42.0)
	var problems: PackedStringArray = []
	var expected: Dictionary[ExchangeRow.Look, Color] = {
		ExchangeRow.Look.HEAL: UiTokens.combat_with_alpha(UiTokens.COMBAT_HEAL, row.tint_alpha),
		ExchangeRow.Look.HARM: UiTokens.combat_with_alpha(UiTokens.COMBAT_LOSS, row.tint_alpha),
		ExchangeRow.Look.WARD: UiTokens.combat_color(UiTokens.COMBAT_ALLY_TINT),
		ExchangeRow.Look.NEUTRAL: UiTokens.combat_color(UiTokens.COMBAT_CHIP),
	}
	for look: ExchangeRow.Look in expected:
		var spec: ExchangeRow.Spec = ExchangeRow.Spec.new()
		spec.look = look
		spec.lead = "HP"
		spec.text = "Unit"
		spec.value = "+5"
		row.show_row(spec)
		var name: String = str(ExchangeRow.Look.find_key(look))
		if not row.fill_color().is_equal_approx(expected[look]):
			problems.append("%s fill %s" % [name, row.fill_color()])
		if row.is_pointing_back() or row.get_outline().size() != 5:
			problems.append("%s doesn't point forward" % [name])
		var lead: String = row.get_texts()[0]
		if (look == ExchangeRow.Look.WARD) != lead.is_empty():
			problems.append("%s lead '%s'" % [name, lead])
	var counter: ExchangeRow.Spec = ExchangeRow.Spec.new()
	counter.look = ExchangeRow.Look.COUNTER
	row.show_row(counter)
	if not row.is_pointing_back() or not is_zero_approx(row.get_outline()[4].x):
		problems.append("the counter doesn't point back")
	var box: ExchangeRow.Spec = ExchangeRow.Spec.new()
	box.look = ExchangeRow.Look.NO_COUNTER
	row.show_row(box)
	if not row.is_dashed() or row.get_outline().size() != 5 or row.is_pointing_back():
		problems.append("can't counter isn't a dashed box")
	_check.call("exchange row: harm, heal, ward and neutral looks; counter back; box dashed", (
			problems.is_empty()
	), "; ".join(problems))
	row.free()


# A heal staff on a hurt ally and a Block staff on another: a green HP row and a ward row with
# the shield, under the Effect heading; no breakdown.
func _test_staff_rows() -> void:
	var problems: PackedStringArray = []
	var staffs: Dictionary[CombatState.WeaponStats.Staff, ExchangeRow.Look] = {
		CombatState.WeaponStats.Staff.HEAL: ExchangeRow.Look.HEAL,
		CombatState.WeaponStats.Staff.BLOCK: ExchangeRow.Look.WARD,
	}
	for staff: CombatState.WeaponStats.Staff in staffs:
		var session: CombatSession = _duels.duel("sword", "sword", {}, {}, 4)
		_add_ally(session, "p2", Vector2i(1, 2))
		session.state.set_hp("p2", 10)
		var held: CombatState.WeaponStats = session.state.weapon("w:p1")
		held.staff = staff
		held.staff_amount = 5
		session.state.load_bases(session.engine, "p1")
		var command: UnitTurnCommand = UnitTurnCommand.new(0, "p1", STAFF, "p2")
		var model: ForecastViewModel = ForecastViewModel.build(session, command)
		var panel: ForecastPanel = _panel(model)
		var rows: Array[ExchangeRow] = panel.get_rows()
		var name: String = str(CombatState.WeaponStats.Staff.find_key(staff))
		if model.forecast == null or not model.forecast.is_legal:
			problems.append("%s illegal: %s" % [
				name, "" if model.forecast == null else model.forecast.reason,
			])
		elif rows.size() != 1 or rows[0].get_spec().look != staffs[staff]:
			problems.append("%s rows %d" % [name, rows.size()])
		elif not rows[0].get_texts()[4].begins_with("+"):
			problems.append("%s value %s" % [name, rows[0].get_texts()[4]])
		if panel.get_exchange_rows().get_heading() != ExchangeRows.EFFECT_HEADING:
			problems.append("%s heading %s" % [name, panel.get_exchange_rows().get_heading()])
		if panel.can_show_breakdown():
			problems.append("%s has a breakdown" % [name])
		panel.free()
	_check.call("forecast staff: a heal row and a ward row, no breakdown", problems.is_empty(), (
			"; ".join(problems)
	))


# An Exposed enemy shoved into another: the neutral Move row, then every unit the shove touches
# (both bumped) under its heading, their HP before and after.
func _test_shove_touched() -> void:
	var session: CombatSession = _duels.duel("sword", "sword")
	_add_enemy(session, "e2", Vector2i(3, 1))
	session.state.set_stance("e1", 0)
	var command: UnitTurnCommand = UnitTurnCommand.new(0, "p1", SHOVE, "e1")
	var model: ForecastViewModel = ForecastViewModel.build(session, command)
	var panel: ForecastPanel = _panel(model)
	var rows: Array[ExchangeRow] = panel.get_rows()
	var touched: PackedStringArray = []
	for unit_row: ForecastUnitRow in panel.get_unit_rows():
		touched.append(unit_row.get_unit().unit_id)
	_check.call("forecast shove: the Move row, then every unit it touches", (
			model.forecast != null and model.forecast.is_legal
			and not rows.is_empty()
			and rows[0].get_spec().look == ExchangeRow.Look.NEUTRAL
			and rows[0].get_texts()[0] == ForecastViewModel.MOVE_LEAD
			and touched.has("e1") and touched.has("e2")
			and panel.get_touched_heading() == ForecastViewModel.TOUCHED_HEADING
	), "%s | %s" % [touched, "" if model.forecast == null else model.forecast.reason])
	panel.free()


# Details: the breakdown replaces the forecast with one "Turn N · strike N" step per strike in
# turn order, then the target's HP bar previewing the exchange's total; again, the forecast.
func _test_details() -> void:
	var model: ForecastViewModel = _attack(_duels.duel("sword", "sword"), "e1")
	var panel: ForecastPanel = _panel(model)
	var closed: bool = not panel.is_breakdown_showing()
	panel.toggle_breakdown()
	var breakdown: ForecastBreakdown = panel.get_breakdown()
	var headings: PackedStringArray = []
	var expected: PackedStringArray = []
	for step: BreakdownStep in breakdown.get_steps():
		headings.append(step.get_texts()[0])
	for strike: ForecastViewModel.Strike in model.strikes:
		expected.append(BreakdownStep.HEADING_FORMAT % [strike.turn, strike.number])
	var bar: HpBar = breakdown.get_hp_bar()
	var opened: bool = panel.is_breakdown_showing()
	var steps: Array[BreakdownStep] = breakdown.get_steps()
	var is_step_focused: bool = not steps.is_empty() and steps[0].has_focus()
	panel.toggle_breakdown()
	_check.call("forecast details: a step per strike, the target's HP bar; toggles back", (
			closed and opened and not panel.is_breakdown_showing()
			and headings == expected and not headings.is_empty()
			and bar.hp == model.target_side.hp_before
			and bar.preview_after == model.target_side.hp_after
			and panel.get_details_button().text == panel.details_text
	), "%s | expected %s" % [headings, expected])
	_check.call("forecast details: focus opens on the first step, closes on Details", (
			is_step_focused and panel.get_details_button().has_focus()
			and steps[0].focus_mode == Control.FOCUS_ALL
	), "step %s, details %s" % [is_step_focused, panel.get_details_button().has_focus()])
	panel.free()


# p1's attack on target_id.
func _attack(session: CombatSession, target_id: String) -> ForecastViewModel:
	return ForecastViewModel.build(session, UnitTurnCommand.new(0, "p1", ATTACK, target_id))


# A forecast panel showing model, in the tree.
func _panel(model: ForecastViewModel) -> ForecastPanel:
	var panel: ForecastPanel = FORECAST_SCENE.instantiate()
	_root.add_child(panel)
	panel.show_forecast(model)
	return panel


# Wooden debris placed on tile; its object id.
func _place_debris(session: CombatSession, tile: Vector2i) -> String:
	var layout: MapLayout = MapLayout.new()
	var marker: MapLayout.Marker = layout.add_marker(
			MapLayout.MarkerKind.OBJECT_SPOT, tile, MapLayout.ObjectKind.WOODEN_DEBRIS
	)
	marker.index = OBJECT_INDEX
	marker.container_index = -1
	MapObjects.place_objects(session.engine, session.state, layout, session.ids)
	return InstanceIdAllocator.object_id(OBJECT_INDEX)


func _add_ally(session: CombatSession, unit_id: String, tile: Vector2i) -> void:
	_add_unit(session, unit_id, PLAYER, 0, tile)


func _add_enemy(session: CombatSession, unit_id: String, tile: Vector2i) -> void:
	_add_unit(session, unit_id, ENEMY, -1, tile)


# A unit with the duel's bases and a sword, as rework_forecast_cases.gd adds its two.
func _add_unit(
		session: CombatSession,
		unit_id: String,
		side: CombatFact.CombatSide,
		seat: int,
		tile: Vector2i
) -> void:
	var unit: CombatUnitState = CombatUnitState.new()
	unit.id = unit_id
	unit.side = side
	unit.seat = seat
	unit.tile = tile
	unit.hp = roundi(ReworkForecastCases.BASES[CombatValue.Key.HP] as float)
	unit.equipped_weapon_id = "w:%s" % [unit_id]
	var like: CombatState.WeaponStats = session.state.weapon("w:e1")
	var sword: CombatState.WeaponStats = CombatState.WeaponStats.new()
	sword.id = unit.equipped_weapon_id
	sword.label = like.label
	sword.damage = like.damage
	sword.atk_x = like.atk_x
	sword.profile = like.profile
	sword.range_min = like.range_min
	sword.range_max = like.range_max
	sword.hit = like.hit
	sword.weight = like.weight
	sword.weapon_type = like.weapon_type
	sword.damage_type = like.damage_type
	session.state.add_weapon(sword)
	session.add_unit(unit, ReworkForecastCases.BASES.duplicate())
