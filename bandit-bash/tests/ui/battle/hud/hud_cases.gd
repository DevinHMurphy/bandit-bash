# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     hud_cases.gd
# Author:
# Created:  November 5, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## The HUD's cases for the ui/display suite (combat UI plan, UI5 row): the tile info and the unit
## panel against state and [method CombatSession.stats]; the turn track's heading, par line and
## warning past par; a banner per phase change, the darkness phase's included, and the turn bar and
## track's chip naming each; each banner's tint, icon and readable word; the
## objective's text; the track's darkness line against [method Darkness.source_counters] before
## and after arrival; the fact log against [method CombatSession.describe_batch]; target labels by
## name; the panel area clear of the turn bar and the map; and Use, listed exactly where the
## validator accepts it and sending the command it accepted. No autoload is named or needed.
##
## [b]The harness[/b] is turn_input_cases.gd's (the board, swap window, panel host and message
## under a [CanvasLayer], and a [BattleController] on the M1 battle) with a [BattleHud] on that
## layer, its own turn bar the controller's, the board framed in its map area, as in gameplay. The
## HUD redraws on the board's settles; where a case moves the cursor itself it calls
## [method BattleHud.refresh] to stand for the frame that would redraw it. Use runs on the map
## suite's object fixture ([code]tests/map/object_cases.gd[/code]), which has every usable kind,
## and on M1's one house through the menu.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"

const BattleViewCases = preload("res://tests/ui/battle/board/battle_view_cases.gd")
const TurnInputCases = preload("res://tests/ui/battle/input/turn_input_cases.gd")
const ObjectCases = preload("res://tests/map/object_cases.gd")

const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"
const VIEW_SCENE: PackedScene = preload("res://ui/battle/board/battle_view.tscn")
const PANEL_HOST_SCENE: PackedScene = preload("res://ui/battle/menus/panel_host.tscn")
const SWAP_WINDOW_SCENE: PackedScene = preload("res://ui/battle/menus/swap_window.tscn")
const MESSAGE_SCENE: PackedScene = preload("res://ui/battle/hud/battle_message.tscn")
const ACTION_MENU_SCENE: PackedScene = preload("res://ui/battle/menus/action_menu.tscn")
const TARGET_PICKER_SCENE: PackedScene = preload("res://ui/battle/input/target_picker.tscn")
const CONFIRM_SCENE: PackedScene = preload("res://ui/battle/menus/confirm_dialog.tscn")
const FORECAST_SCENE: PackedScene = preload("res://ui/battle/forecast/forecast_panel.tscn")
const HUD_SCENE: PackedScene = preload("res://ui/battle/hud/battle_hud.tscn")
const BANNER_SCENE: PackedScene = preload("res://ui/battle/hud/phase_banner.tscn")
const UNIT_PANEL_SCENE: PackedScene = preload("res://ui/battle/unit/unit_panel.tscn")
const ThemeCases = preload("res://tests/ui/theme/theme_cases.gd")

# turn_input_cases.gd's seed: no case compares golden numbers.
const SEED: int = 0x0C0FFEE

# End Turn presses the turn and darkness case makes before giving up: enough to pass par (5) and
# the darkness's arrival (end of turn 4) on M1 if the battle lasts.
const MAX_PHASES: int = 10

# Wait phases a case may play to bring an enemy into reach.
const MAX_WAIT_PHASES: int = 4

# The screen size the layout case lays out at: the project's base size.
const BASE_SCREEN_SIZE: Vector2i = Vector2i(1280, 720)

# The panel area's width: the board's targeting column, the forecast's width.
const PANEL_AREA_WIDTH: float = 330.0

# Sorting rounds that settle a column: a wrapped line's height follows its width, set a round
# before.
const LAYOUT_ROUNDS: int = 3

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const USE: TurnInputModel.ActionKind = TurnInputModel.ActionKind.USE
const USE_OBJECT: UnitTurnCommand.Action = UnitTurnCommand.Action.USE_OBJECT

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null
var _map: CombatMapDefinition = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the harness is added.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_map = load(M1_DEFINITION) as CombatMapDefinition
	if _map == null:
		_check.call("hud: the M1 map definition loads", false, M1_DEFINITION)
		return
	_test_tile_info()
	_test_unit_panel()
	_test_turns_and_darkness()
	_test_darkness_banner()
	_test_danger_chips()
	_test_objective()
	_test_target_labels()
	_test_panel_area()
	_test_end_turn_count()
	_test_use()


# On turn 1 of M1: the line under End Turn counts the units that can still act, the same count End
# Turn's question asks with, in the same words.
func _test_end_turn_count() -> void:
	var rig: Rig = _rig(true)
	if rig == null:
		return
	var left: int = rig.h.controller.units_left_to_act()
	var line: String = rig.h.bar.get_line()
	rig.h.controller.request_end_turn()
	var dialog: ConfirmDialog = rig.h.host.top() as ConfirmDialog
	var question: String = "" if dialog == null else dialog.get_message()
	_check.call("end turn: the count under it is End Turn's question's count, in its words", (
			left > 0
			and left == TurnInputModel.acting_units(rig.h.session, 0).size()
			and line == TurnBar.units_left_text(left)
			and question == "%s. End the turn?" % [TurnBar.units_left_text(left)]
	), "%d left; line '%s'; question '%s'" % [left, line, question])
	rig.close()


# Every tile of the M1 map under the cursor: the terrain card shows its terrain's name, its
# capsules (zeros hidden) and its occupant or "Empty", and a Use object's icon by the name (M1's
# house on its tile); off the map it hides.
func _test_tile_info() -> void:
	var rig: Rig = _rig(true)
	if rig == null:
		return
	var session: CombatSession = rig.h.session
	var card: TerrainCard = rig.hud.get_terrain_card()
	var wrong: PackedStringArray = []
	var occupied: int = 0
	var with_objects: int = 0
	var rect: Rect2i = session.layout.get_rect()
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var tile: Vector2i = Vector2i(x, y)
			if not rig.h.controller.move_cursor(tile):
				wrong.append("%s: the cursor didn't move there" % [tile])
				continue
			rig.hud.refresh()
			var view: HudViewModel.TileView = card.get_view()
			var terrain: MapLayout.Terrain = session.layout.terrain_at(tile)
			var occupant: String = session.state.occupant_at(tile)
			var expected_name: String = BattleText.name_of(session, occupant)
			if (
					view == null
					or view.tile != tile
					or view.terrain_name != HudViewModel.terrain_name(terrain.id)
					or view.avoid != terrain.bonus.avoid
					or view.defense != terrain.bonus.defense
					or view.resistance != terrain.bonus.resistance
					or view.occupant_id != occupant
					or view.occupant_name != expected_name
			):
				wrong.append("%s: view differs from the layout" % [tile])
				continue
			var texts: PackedStringArray = card.get_texts()
			var capsules: PackedStringArray = []
			for pair: Array in [
				[card.avoid_label, terrain.bonus.avoid], [card.armor_label, terrain.bonus.defense],
				[card.magic_label, terrain.bonus.resistance],
			]:
				if pair[1] as int != 0:
					capsules.append("%s %s" % [pair[0], card.bonus_format % [pair[1]]])
			if texts[0] != view.terrain_name or card.get_capsule_texts() != capsules:
				wrong.append("%s: shows %s %s" % [tile, texts, card.get_capsule_texts()])
			var objects: int = 0
			for placed: MapState.ObjectState in session.state.map.objects_at(tile):
				if not placed.is_destroyed:
					objects += 1
			if objects > 0:
				with_objects += 1
			if view.use_kind != MapLayout.ObjectKind.NONE and not card.is_mark_shown():
				wrong.append("%s: no Use icon by the name" % [tile])
			if occupant.is_empty():
				if texts[1] != card.empty_text:
					wrong.append("%s: shows '%s', not '%s'" % [tile, texts[1], card.empty_text])
			else:
				occupied += 1
				if texts[1] != expected_name:
					wrong.append("%s: occupant shows '%s'" % [tile, texts[1]])
	_check.call("terrain card: every M1 tile shows its terrain, capsules, occupant and Use icon", (
			wrong.is_empty()
			and occupied == session.state.unit_ids().size()
			and with_objects == session.state.map.objects.size()
	), "%d occupied, %d with objects; %s" % [
		occupied, with_objects, "; ".join(wrong.slice(0, 3)),
	])

	card.show_tile(HudViewModel.tile_view(session, rect.end + Vector2i.ONE))
	_check.call("terrain card: hides off the map", not card.visible)
	rig.close()


# Every unit under the cursor: the panel matches its state and stats; with the cursor on an empty
# tile it shows the selected unit, and nothing once the selection is dropped.
func _test_unit_panel() -> void:
	var rig: Rig = _rig(true)
	if rig == null:
		return
	var session: CombatSession = rig.h.session
	var panel: UnitPanel = rig.hud.get_unit_panel()
	var wrong: PackedStringArray = []
	for unit_id: String in session.state.unit_ids():
		rig.h.controller.move_cursor(session.state.tile_of(unit_id))
		rig.hud.refresh()
		var problem: String = _unit_problem(session, unit_id, panel)
		if not problem.is_empty():
			wrong.append("%s: %s" % [unit_id, problem])
	_check.call("unit panel: each unit's HP, stats, weapon, Block and Stance match the session", (
			wrong.is_empty()
	), "; ".join(wrong.slice(0, 3)))

	var unit_id: String = TurnInputModel.acting_units(session, 0)[0]
	rig.h.controller.confirm_tile(session.state.tile_of(unit_id))
	var empty: Vector2i = CombatFact.NO_TILE
	for tile: Vector2i in TurnInputModel.move_tiles(session, unit_id):
		if session.state.occupant_at(tile).is_empty():
			empty = tile
			break
	rig.h.controller.move_cursor(empty)
	rig.hud.refresh()
	var shown: HudViewModel.UnitView = panel.get_view()
	var selected_shown: bool = panel.visible and shown != null and shown.unit_id == unit_id
	rig.h.controller.step_back()
	rig.hud.refresh()
	_check.call("unit panel: the selected unit shows off its tile, and nothing once dropped", (
			empty != CombatFact.NO_TILE and selected_shown and not panel.visible
	), "selected shown %s, then visible %s" % [selected_shown, panel.visible])
	rig.close()


# From the swap window, End Turn alone: after every settle the turn track's heading reads the
# turn, its par line the turn against par, in the warning style only past par; its darkness line is
# source_counters' first count, the darkness's turn before arrival and the next wave after; a
# banner shows per Phase Start and darkness phase played, and the turn bar's status and the
# track's chip name each as it plays; the fact log holds describe_batch's line for every batch.
func _test_turns_and_darkness() -> void:
	var rig: Rig = _rig(false)
	if rig == null:
		return
	var session: CombatSession = rig.h.session
	var track: TurnTrack = rig.hud.get_turn_track()
	var banner: PhaseBanner = rig.hud.get_phase_banner()
	var banners_before: int = banner.get_shown_count()
	var wrong_turn: PackedStringArray = []
	var wrong_dark: PackedStringArray = []
	var swap_text: String = track.get_heading()
	rig.h.controller.request_start()
	BattleViewCases.settle(rig.h.view)
	var saw_before: bool = false
	var saw_after: bool = false
	var saw_dark_panel: bool = false
	for _phase: int in MAX_PHASES + 1:
		_check_turn(session, track, wrong_turn)
		var problem: String = _darkness_problem(session, track)
		if not problem.is_empty():
			wrong_dark.append("turn %d: %s" % [session.state.turn, problem])
		saw_before = saw_before or not session.state.map.has_darkness_arrived
		saw_after = saw_after or session.state.map.has_darkness_arrived
		if track.is_dark_shown() != session.state.map.has_darkness_arrived:
			wrong_dark.append("turn %d: purple panel %s" % [
				session.state.turn, track.is_dark_shown(),
			])
		saw_dark_panel = saw_dark_panel or track.is_dark_shown()
		if session.is_finished:
			break
		rig.send(EndTurnCommand.new(0))
	var par: int = _map.turn_par
	_check.call("turn track: 'Before turn 1' in the swap window, then the turn and 'Par %d'" % [
		par,
	], (
			swap_text == track.before_first_turn_text and wrong_turn.is_empty()
	), "%s; %s" % [swap_text, "; ".join(wrong_turn.slice(0, 3))])
	_check.call("turn track: the darkness line from source_counters, purple once it arrives", (
			wrong_dark.is_empty() and saw_before and saw_after and saw_dark_panel
	), "before %s, after %s; %s" % [saw_before, saw_after, "; ".join(wrong_dark.slice(0, 3))])
	var shown: int = banner.get_shown_count() - banners_before
	var last_texts: PackedStringArray = banner.get_texts()
	var expected_text: String = (
			banner.player_text if rig.last_phase_side == PLAYER else banner.enemy_text
	)
	if rig.was_darkness_last:
		expected_text = banner.darkness_text
	_check.call("phase banner: one per Phase Start and darkness phase played, naming it", (
			rig.phase_starts > 1
			and shown == rig.phase_starts + rig.darkness_phases
			and last_texts[0] == expected_text
	), "%d banners for %d phase starts and %d darkness phases; last '%s'" % [
		shown, rig.phase_starts, rig.darkness_phases, last_texts[0],
	])
	_check.call("phase banner: the darkness phase shows once the darkness has arrived", (
			rig.darkness_phases > 0 or not saw_after
	), "%d darkness phases, arrived %s" % [rig.darkness_phases, saw_after])
	_check.call("turn bar: the status follows each phase as it plays, the darkness's included", (
			rig.wrong_status.is_empty()
	), "; ".join(rig.wrong_status.slice(0, 3)))
	_check.call("turn track: the phase chip names each phase as it plays", (
			rig.wrong_chip.is_empty()
	), "; ".join(rig.wrong_chip.slice(0, 3)))
	var logged: PackedStringArray = rig.hud.get_fact_log().get_lines()
	_check.call("fact log: describe_batch's line for every batch since bind, in order", (
			not rig.lines.is_empty() and logged == rig.lines
	), "%d logged, %d sent" % [logged.size(), rig.lines.size()])
	rig.close()


# The banner on its own: the darkness phase's shows darkness_text and its note on the darkness
# tint, with its own title type; a side's banner after it takes the player's tint again.
func _test_darkness_banner() -> void:
	var banner: PhaseBanner = BANNER_SCENE.instantiate()
	_root.add_child(banner)
	banner.show_darkness()
	var texts: PackedStringArray = banner.get_texts()
	var tint: Control = banner.get_node(^"%Tint")
	var title: Label = banner.get_node(^"%Text")
	_check.call("darkness banner: 'Darkness' and its note on the darkness tint", (
			texts[0] == "Darkness"
			and texts[1] == banner.darkness_note
			and tint.theme_type_variation == &"PhaseBannerKindDarkness"
			and title.theme_type_variation == &"PhaseBannerTitleDarkness"
			and banner.get_kind() == PhaseBanner.Kind.DARKNESS
			and banner.visible
			and banner.get_shown_count() == 1
	), "%s, %s, %s" % [texts, tint.theme_type_variation, title.theme_type_variation])
	banner.show_phase(PLAYER, 2)
	_check.call("darkness banner: the next side's banner takes the player's tint again", (
			tint.theme_type_variation == &"PhaseBannerKindPlayer"
			and banner.get_texts() == PackedStringArray([banner.player_text, "Turn 2"])
	), "%s, %s" % [tint.theme_type_variation, banner.get_texts()])
	banner.free()


# Each banner pairs a tint, an icon and a word (the CBanners board), its word 4.5:1 or more on
# its tint over the banner's fill; and the unit panel's enemy name in the text colour with its
# "Enemy" chip, none for a player unit.
func _test_danger_chips() -> void:
	var banner: PhaseBanner = BANNER_SCENE.instantiate()
	_root.add_child(banner)
	var shows: Dictionary[PhaseBanner.Kind, Callable] = {
		PhaseBanner.Kind.PLAYER: banner.show_phase.bind(PLAYER, 3),
		PhaseBanner.Kind.ENEMY: banner.show_phase.bind(ENEMY, 3),
		PhaseBanner.Kind.DARKNESS: banner.show_darkness,
		PhaseBanner.Kind.VICTORY: banner.show_result.bind(true),
		PhaseBanner.Kind.DEFEAT: banner.show_result.bind(false),
	}
	var tint: Control = banner.get_node(^"%Tint")
	var title: Label = banner.get_node(^"%Text")
	var icon: Label = banner.get_node(^"%Icon")
	var tints: Dictionary[StringName, bool] = {}
	var problems: PackedStringArray = []
	for kind: PhaseBanner.Kind in shows:
		shows[kind].call()
		var base: Color = (banner.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color
		var over: Color = (tint.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color
		var fill: Color = base.lerp(Color(over.r, over.g, over.b), over.a)
		var ratio: float = ThemeCases.contrast(title.get_theme_color(&"font_color"), fill)
		tints[tint.theme_type_variation] = true
		if banner.get_kind() != kind or icon.text.is_empty() or ratio < ThemeCases.MIN_CONTRAST:
			problems.append("%s: icon '%s', %.2f:1" % [
				PhaseBanner.Kind.find_key(kind), icon.text, ratio,
			])
	banner.free()
	var panel: UnitPanel = UNIT_PANEL_SCENE.instantiate()
	_root.add_child(panel)
	var view: HudViewModel.UnitView = HudViewModel.UnitView.new()
	view.name = "Brute"
	view.side = ENEMY
	panel.show_unit(view)
	var enemy_chip: bool = panel.is_enemy_chip_shown()
	view.side = PLAYER
	panel.show_unit(view)
	var player_chip: bool = panel.is_enemy_chip_shown()
	panel.free()
	_check.call("banners and chip: each banner its own tint, an icon and a readable word", (
			problems.is_empty() and tints.size() == shows.size()
	), "; ".join(problems))
	_check.call("danger chips: the enemy's name carries the Enemy chip, a player's none", (
			enemy_chip and not player_chip
	), "chip %s / %s" % [enemy_chip, player_chip])


# M1's objective (Rout) shows as text; every objective has one.
func _test_objective() -> void:
	var rig: Rig = _rig(true)
	if rig == null:
		return
	var missing: PackedStringArray = []
	for objective: int in CombatMapDefinition.Objective.values():
		if not HudViewModel.OBJECTIVE_TEXT.has(objective):
			missing.append(CombatMapDefinition.Objective.find_key(objective) as String)
	var shown: String = rig.hud.get_objective().get_text()
	_check.call("objective: M1 shows 'Rout: defeat every enemy'; every objective has a text", (
			shown == HudViewModel.OBJECTIVE_TEXT[CombatMapDefinition.Objective.ROUT]
			and missing.is_empty()
	), "'%s'; missing %s" % [shown, missing])
	rig.close()


# Every target TurnInputModel offers over a few player phases, and each forecast's headings, name
# the unit (BattleText.name_of), never its instance id.
func _test_target_labels() -> void:
	var rig: Rig = _rig(true)
	if rig == null:
		return
	var session: CombatSession = rig.h.session
	var wrong: PackedStringArray = []
	var labelled: int = 0
	var forecasts: int = 0
	for _phase: int in MAX_WAIT_PHASES:
		if session.is_finished:
			break
		for unit_id: String in TurnInputModel.acting_units(session, 0):
			for tile: Vector2i in _sample_tiles(session, unit_id):
				var path: Array[Vector2i] = TurnInputModel.path_to(session, unit_id, tile)
				for option: TurnInputModel.ActionOption in TurnInputModel.actions_at(
						session, unit_id, path
				):
					for rune: TurnInputModel.RuneOption in option.runes:
						for target: TurnInputModel.TargetOption in rune.targets:
							labelled += 1
							_check_label(session, target, wrong)
					for target: TurnInputModel.TargetOption in option.targets:
						labelled += 1
						_check_label(session, target, wrong)
						var turn: UnitTurnCommand = target.command as UnitTurnCommand
						if turn == null or not turn.needs_fresh_forecast():
							continue
						forecasts += 1
						var model: ForecastViewModel = ForecastViewModel.build(session, turn, 0, 1)
						var names: PackedStringArray = [
							BattleText.name_of(session, turn.actor_id),
							BattleText.name_of(session, turn.get_target_id()),
						]
						if (
								model.actor_label != names[0]
								or model.target_label != names[1]
								or model.title.contains(turn.get_target_id())
						):
							wrong.append("forecast '%s': %s | %s" % [
								model.title, model.actor_label, model.target_label,
							])
		rig.wait_phase()
	_check.call("target labels: names, not ids, in the picker and the forecast", (
			wrong.is_empty() and labelled > 0 and forecasts > 0
	), "%d targets, %d forecasts; %s" % [labelled, forecasts, "; ".join(wrong.slice(0, 3))])
	rig.close()


# At the base size: the HUD's columns and the turn bar cover none of the map, and the panel area is
# the 330 column at the right edge; it clips and stops above the turn bar, so the forecast with its
# breakdown open stays off the turn bar and End Turn, scrolling instead; it fits the area's width.
func _test_panel_area() -> void:
	var window: Window = _root.get_window()
	var old_size: Vector2i = window.size
	window.size = BASE_SCREEN_SIZE
	var rig: Rig = _rig(true)
	if rig == null:
		window.size = old_size
		return
	var map: Rect2 = _map_on_screen(rig)
	var area: Rect2 = rig.h.host.get_area_rect()
	var bar: Rect2 = rig.h.bar.get_global_rect()
	var left: Control = rig.hud.get_node(^"LeftColumn")
	var right: Control = rig.hud.get_node(^"RightColumn")
	# The columns sort at the frame's end; no frame passes here, so they are sorted as it would.
	for column: Control in [left, right]:
		for _round: int in LAYOUT_ROUNDS:
			for node: Node in column.find_children("*", "Control", true, false):
				if node is Container:
					node.notification(Container.NOTIFICATION_SORT_CHILDREN)
				(node as Control).update_minimum_size()
			column.notification(Container.NOTIFICATION_SORT_CHILDREN)
	bar = rig.h.bar.get_global_rect()
	var covers: PackedStringArray = []
	# Left out, as they float over the map's top edge by design while they show: the phase banner
	# (ui-lift.md, UL6; combat_feedback_cases.gd checks its place), and, the battle frame having no
	# top strip, the swap window and the message. The panel area lays over the map's right edge
	# while a panel is open (panel_host.gd); its own place is checked below.
	var widgets: Dictionary[String, Rect2] = {
		"left column": left.get_global_rect(),
		"right column": right.get_global_rect(),
		"turn bar": bar,
	}
	for widget_name: String in widgets:
		if widgets[widget_name].intersects(map):
			covers.append("%s %s" % [widget_name, widgets[widget_name]])
	_check.call("layout: at 1280×720 no HUD widget's area covers the M1 map", (
			map.has_area() and covers.is_empty()
	), "map %s; %s" % [map, "; ".join(covers)])
	_check.call("layout: the panel area is the 330 column at the right column's edge, over it", (
			is_equal_approx(area.size.x, PANEL_AREA_WIDTH)
			and is_equal_approx(area.end.x, right.get_global_rect().end.x)
			and area.position.y >= right.get_global_rect().position.y
	), "area %s, right column %s" % [area, right.get_global_rect()])

	var steps: PackedStringArray = []
	var pick: Array = []
	for _phase: int in MAX_WAIT_PHASES:
		pick = _find_forecast(rig.h.session)
		if not pick.is_empty() or rig.h.session.is_finished:
			break
		rig.wait_phase()
	var panel: ForecastPanel = null
	if pick.is_empty():
		steps.append("no attack, staff or shove offered")
	else:
		panel = _open_forecast(rig, pick, steps)
	var scroll: ScrollContainer = rig.h.host.get_node(^"%Scroll")
	if panel != null:
		panel.set_breakdown_open(true)
		if not scroll.is_ancestor_of(panel):
			steps.append("the forecast isn't in the panel area")
		if panel.get_combined_minimum_size().x > area.size.x:
			steps.append("the forecast is %d px wide, the area %d" % [
				panel.get_combined_minimum_size().x, area.size.x,
			])
	# Only an exchange has a breakdown; a staff's or a shove's forecast stays as it is.
	_check.call("forecast panel: with its breakdown open it stays off the turn bar and End Turn", (
			panel != null
			and panel.is_breakdown_showing() == panel.can_show_breakdown()
			and scroll.clip_contents
			and not area.intersects(bar)
			and not area.intersects(rig.h.bar.get_end_turn_button().get_global_rect())
			and steps.is_empty()
	), "area %s, bar %s; %s" % [area, bar, "; ".join(steps)])
	rig.close()
	window.size = old_size


# Use on the object fixture: from every tile the unit can end on, the menu's Use lists exactly the
# objects whose use the validator accepts (with no item or the Pouch's key), in menu order; the
# house's command, sent, resolves to Object used. Then M1's own house (_test_use_on_m1).
func _test_use() -> void:
	var world: ObjectCases.ObjectWorld = ObjectCases.ObjectWorld.new([
		"plain plain plain plain plain",
		"plain plain plain plain plain",
		"plain plain plain plain plain",
	], [
		[Vector2i(2, 0), MapLayout.ObjectKind.HOUSE],
		[Vector2i(4, 0), MapLayout.ObjectKind.CHEST],
		[Vector2i(0, 2), MapLayout.ObjectKind.LEVER, 1],
		[Vector2i(4, 2), MapLayout.ObjectKind.DOOR, 1],
	])
	world.add_unit("hero", PLAYER, Vector2i(0, 0), "sword")
	var key_id: String = world.give_item("hero", MapObjects.KEY_EFFECT_ID, 1)
	world.open()
	var session: CombatSession = world.session
	var wrong: PackedStringArray = []
	var used_on: Dictionary[String, bool] = {}
	var house_turn: UnitTurnCommand = null
	var keyed: int = 0
	for tile: Vector2i in TurnInputModel.move_tiles(session, "hero"):
		var path: Array[Vector2i] = TurnInputModel.path_to(session, "hero", tile)
		var options: Array[TurnInputModel.ActionOption] = TurnInputModel.actions_at(
				session, "hero", path
		)
		var last_rank: int = -1
		var listed: Dictionary[String, TurnInputModel.TargetOption] = {}
		for option: TurnInputModel.ActionOption in options:
			var rank: int = TurnInputModel.MENU_ORDER.find(option.kind)
			if rank <= last_rank:
				wrong.append("%s: %s out of menu order" % [tile, option.label])
			last_rank = rank
			if option.kind != USE:
				continue
			for target: TurnInputModel.TargetOption in option.targets:
				listed[target.target_id] = target
		var expected: PackedStringArray = []
		for object_id: String in session.state.map.objects:
			var plain: UnitTurnCommand = UnitTurnCommand.new(0, "hero", USE_OBJECT, object_id, path)
			var with_key: UnitTurnCommand = UnitTurnCommand.new(
					0, "hero", USE_OBJECT, object_id, path
			)
			with_key.item_id = key_id
			if plain.validate(session).is_empty() or with_key.validate(session).is_empty():
				expected.append(object_id)
		expected.sort()
		var found: PackedStringArray = PackedStringArray(listed.keys())
		found.sort()
		if found != expected:
			wrong.append("%s: lists %s, the validator accepts %s" % [tile, found, expected])
		for object_id: String in listed:
			var target: TurnInputModel.TargetOption = listed[object_id]
			var turn: UnitTurnCommand = target.command as UnitTurnCommand
			used_on[object_id] = true
			if (
					turn.action != USE_OBJECT
					or turn.target_id != object_id
					or turn.validate(session) != ""
					or target.tile != session.state.map.object(object_id).tile
					or target.label != BattleText.name_of(session, object_id)
			):
				wrong.append("%s: %s's option is wrong" % [tile, object_id])
			if turn.item_id == key_id:
				keyed += 1
			if session.state.map.object(object_id).kind == MapLayout.ObjectKind.HOUSE:
				house_turn = turn
	_check.call("use: listed exactly where the validator accepts it, in menu order", (
			wrong.is_empty() and used_on.size() == session.state.map.objects.size() and keyed > 0
	), "used on %s, %d with the key; %s" % [used_on.keys(), keyed, "; ".join(wrong.slice(0, 3))])

	var resolved: bool = false
	if house_turn != null:
		session.submit(house_turn)
		var batch: CombatSession.FactBatch = session.resolve_next()
		for fact: CombatFact in batch.facts:
			if fact.kind == CombatFact.Kind.OBJECT_USED and fact.target_id == house_turn.target_id:
				resolved = true
	_check.call("use: the house's listed command resolves to Object used", resolved)

	_test_use_on_m1()


# M1's one house, on turn 1: some unit reaches its tile, whose menu offers Use on it with the
# command the validator accepts; the menu, the target picker and the confirm dialog send exactly
# that command, which resolves to Object used on the house.
func _test_use_on_m1() -> void:
	var rig: Rig = _rig(true)
	if rig == null:
		return
	var h: TurnInputCases.Harness = rig.h
	var session: CombatSession = h.session
	var houses: PackedStringArray = []
	for object_id: String in session.state.map.objects:
		if session.state.map.object(object_id).kind == MapLayout.ObjectKind.HOUSE:
			houses.append(object_id)
	if houses.size() != 1:
		_check.call("use on M1: the map has one house", false, "%s" % [houses])
		rig.close()
		return
	var house_id: String = houses[0]
	var house_tile: Vector2i = session.state.map.object(house_id).tile
	var pick: Array = []
	for unit_id: String in TurnInputModel.acting_units(session, 0):
		if not TurnInputModel.move_tiles(session, unit_id).has(house_tile):
			continue
		var path: Array[Vector2i] = TurnInputModel.path_to(session, unit_id, house_tile)
		for option: TurnInputModel.ActionOption in TurnInputModel.actions_at(
				session, unit_id, path
		):
			if option.kind != USE:
				continue
			for target: TurnInputModel.TargetOption in option.targets:
				if target.target_id == house_id:
					pick = [unit_id, path, option, target]
		if not pick.is_empty():
			break
	if pick.is_empty():
		_check.call("use on M1: a unit reaches the house on turn 1 and is offered Use", false, (
				"house %s at %s" % [house_id, house_tile]
		))
		rig.close()
		return
	var unit_id: String = pick[0]
	var path: Array[Vector2i] = pick[1]
	var offered: TurnInputModel.TargetOption = pick[3]
	var expected: UnitTurnCommand = UnitTurnCommand.new(0, unit_id, USE_OBJECT, house_id, path)
	var turn: UnitTurnCommand = offered.command as UnitTurnCommand
	_check.call("use on M1: Use is offered on the house with the validator's command", (
			expected.validate(session).is_empty()
			and turn != null
			and turn.validate(session).is_empty()
			and _wire(turn) == _wire(expected)
	), "%s against %s" % [_wire(turn), _wire(expected)])

	var steps: PackedStringArray = []
	h.controller.confirm_tile(session.state.tile_of(unit_id))
	h.controller.confirm_tile(house_tile)
	BattleViewCases.arrive(h.view)
	var menu: ActionMenu = h.host.top() as ActionMenu
	if menu == null:
		steps.append("no action menu")
	else:
		var options: Array[TurnInputModel.ActionOption] = menu.get_options()
		for i: int in options.size():
			if options[i].kind == USE:
				menu.get_rows()[i].pressed.emit()
				break
	var picker: TargetPicker = h.host.top() as TargetPicker
	if picker == null:
		steps.append("no target picker")
	else:
		var targets: Array[TurnInputModel.TargetOption] = picker.get_options()
		for i: int in targets.size():
			if targets[i].target_id == house_id:
				picker.get_rows()[i].pressed.emit()
				break
	var dialog: ConfirmDialog = h.host.top() as ConfirmDialog
	if dialog == null:
		steps.append("no confirm dialog")
	else:
		dialog.get_confirm_button().pressed.emit()
		BattleViewCases.settle(h.view)
	var batch: CombatSession.FactBatch = h.last_batch()
	var used: bool = false
	if batch != null:
		for fact: CombatFact in batch.facts:
			if fact.kind == CombatFact.Kind.OBJECT_USED and fact.target_id == house_id:
				used = true
	_check.call("use on M1: the menu sends that command, which resolves to Object used", (
			steps.is_empty()
			and batch != null
			and not batch.is_rejected()
			and batch.actor_id == unit_id
			and batch.target_id == house_id
			and used
	), "%s; %s" % ["; ".join(steps), h.batch_labels()])
	rig.close()


# What a unit-turn command would send: its action, target, item and path.
static func _wire(command: UnitTurnCommand) -> String:
	if command == null:
		return "none"
	return "%s %s %s '%s' %s" % [
		command.actor_id, command.action, command.target_id, command.item_id, command.path,
	]


# --- Checks ----------------------------------------------------------------------------------


# Why panel doesn't show unit_id as the session has it; empty when it does.
func _unit_problem(session: CombatSession, unit_id: String, panel: UnitPanel) -> String:
	var view: HudViewModel.UnitView = panel.get_view()
	if view == null or not panel.visible or view.unit_id != unit_id:
		return "not shown"
	var state: CombatState = session.state
	var sheet: StatSheet = session.stats(unit_id)
	var unit: CombatUnitState = state.unit(unit_id)
	var values: PackedInt32Array = []
	for row: Array in HudViewModel.STAT_ROWS:
		values.append(sheet.get_int(row[1] as int))
	var held: CombatState.WeaponStats = state.equipped_weapon(unit_id)
	var weapon_name: String = "" if held == null else BattleText.name_of(session, held.id)
	if (
			view.name != BattleText.name_of(session, unit_id)
			or view.hp != state.get_hp(unit_id)
			or view.max_hp != sheet.get_int(CombatValue.Key.HP)
			or view.block != state.get_block(unit_id)
			or view.stance != state.get_stance(unit_id)
			or view.stance_max != sheet.get_int(CombatValue.Key.STANCE_MAX)
			or view.stat_values != values
			or view.weapon_name != weapon_name
			or view.pouch_name != BattleText.name_of(session, unit.pouch_item_id)
	):
		return "view differs"
	var texts: PackedStringArray = panel.get_texts()
	# The Block shield hides with no Block.
	var block: String = "" if view.block <= 0 else panel.block_format % [view.block]
	if (
			view.effective_values != HudViewModel.effective_values(session, unit_id)
			or texts[0] != view.name
			or texts[2] != panel.hp_format % [view.hp, view.max_hp]
			or texts[3] != block
			or texts[7] != panel.stance_format % [view.stance, view.stance_max]
			or (not weapon_name.is_empty() and not texts[5].begins_with(weapon_name))
	):
		return "shows %s" % [texts]
	return ""


# Appends why the track doesn't show the session's turn and "Par N", the same past par.
func _check_turn(session: CombatSession, track: TurnTrack, wrong: PackedStringArray) -> void:
	var turn: int = session.state.turn
	var par: int = session.setup.map.turn_par
	var shown: String = track.get_lines()[0]
	if track.get_heading() != track.turn_format % [turn] or shown != track.par_format % [par]:
		wrong.append("turn %d: '%s' / '%s'" % [turn, track.get_heading(), shown])


# Why the track's darkness line doesn't match source_counters; empty when it does.
func _darkness_problem(session: CombatSession, track: TurnTrack) -> String:
	var counters: PackedInt32Array = Darkness.source_counters(session.state)
	var view: HudViewModel.TrackView = track.get_view()
	if counters.is_empty() or view == null:
		return "no counter (%s)" % [counters]
	var darkness: HudViewModel.DarknessView = view.darkness
	var arrived: bool = session.state.map.has_darkness_arrived
	if darkness.turns != counters[0] or darkness.has_arrived != arrived or not darkness.is_coming:
		return "view %d %s, counters %s %s" % [
			darkness.turns, darkness.has_arrived, counters, arrived,
		]
	var expected: String = track.darkness_turn_format % [
		maxi(session.state.turn, 1) + counters[0],
	]
	if arrived:
		expected = track.wave_now_text if counters[0] <= 1 else track.wave_format % [counters[0]]
	var lines: PackedStringArray = track.get_lines()
	if lines[lines.size() - 1] != expected:
		return "shows '%s', expected '%s'" % [lines[lines.size() - 1], expected]
	return ""


# Appends why target's label isn't its target's name.
func _check_label(
		session: CombatSession, target: TurnInputModel.TargetOption, wrong: PackedStringArray
) -> void:
	var expected: String = BattleText.name_of(session, target.target_id)
	if target.label != expected or target.label.contains(target.target_id):
		wrong.append("'%s' for %s" % [target.label, target.target_id])


# --- Fixtures --------------------------------------------------------------------------------


# The unit's own tile and its move tile nearest an enemy: where most targets are on offer, and few
# enough tiles that each phase's menus stay cheap (a tile pick runs ~25 validations).
static func _sample_tiles(session: CombatSession, unit_id: String) -> Array[Vector2i]:
	var origin: Vector2i = session.state.tile_of(unit_id)
	var tiles: Array[Vector2i] = [origin]
	var best: Vector2i = origin
	var best_distance: int = 1 << 30
	for tile: Vector2i in TurnInputModel.move_tiles(session, unit_id):
		for enemy_id: String in session.state.units_of(ENEMY):
			var distance: int = session.state.grid.distance(tile, session.state.tile_of(enemy_id))
			if distance < best_distance:
				best = tile
				best_distance = distance
	if best != origin:
		tiles.append(best)
	return tiles


# The harness with the HUD; after the opening swap window's Start when is_started.
func _rig(is_started: bool) -> Rig:
	var h: TurnInputCases.Harness = TurnInputCases.Harness.new()
	h.run = CampaignSession.new(CampaignData.Mode.SOLO, SEED, PackedInt32Array([0]))
	h.battle = BattleViewCases.begin_m1(_catalog, _map, h.run)
	if h.battle == null:
		_check.call("hud: the M1 battle begins", false, "begin_battle gave no battle")
		h.run.close()
		return null
	h.session = h.battle.get_session(0)
	h.view = VIEW_SCENE.instantiate()
	_root.add_child(h.view)
	h.hud = CanvasLayer.new()
	_root.add_child(h.hud)
	var rig: Rig = Rig.new()
	rig.h = h
	rig.hud = HUD_SCENE.instantiate()
	h.hud.add_child(rig.hud)
	h.bar = rig.hud.get_turn_bar()
	h.swap = SWAP_WINDOW_SCENE.instantiate()
	h.host = PANEL_HOST_SCENE.instantiate()
	h.message = MESSAGE_SCENE.instantiate()
	for widget: Control in [h.swap, h.host, h.message]:
		h.hud.add_child(widget)
	h.controller = BattleController.new()
	h.controller.action_menu_scene = ACTION_MENU_SCENE
	h.controller.target_picker_scene = TARGET_PICKER_SCENE
	h.controller.confirm_dialog_scene = CONFIRM_SCENE
	h.controller.forecast_panel_scene = FORECAST_SCENE
	h.controller.view = h.view
	h.controller.panel_host = h.host
	h.controller.turn_bar = h.bar
	h.controller.swap_window = h.swap
	h.controller.message = h.message
	_root.add_child(h.controller)
	h.view.map_area = rig.hud.get_map_area()
	h.view.bind(h.session)
	h.controller.bind(h.battle, h.session, 0)
	rig.hud.bind(h.session, h.controller, h.view)
	h.session.batch_resolved.connect(h.record)
	h.session.batch_resolved.connect(rig.record_line)
	h.session.bus.flow.phase_started.connect(rig.count_phase)
	h.view.darkness_phase_started.connect(rig.count_darkness)
	if is_started:
		h.controller.request_start()
		BattleViewCases.settle(h.view)
	return rig


# Where the M1 map is on screen, with the camera's scroll applied as a frame would.
func _map_on_screen(rig: Rig) -> Rect2:
	var camera: Camera2D = _root.get_viewport().get_camera_2d()
	if camera != null:
		camera.force_update_scroll()
	return rig.h.view.get_global_transform_with_canvas() * rig.h.view.map_rect()


# The first [unit_id, tile, option, target] with a forecast (attack, staff, shove); empty for none.
func _find_forecast(session: CombatSession) -> Array:
	for unit_id: String in TurnInputModel.acting_units(session, 0):
		for tile: Vector2i in TurnInputModel.move_tiles(session, unit_id):
			var path: Array[Vector2i] = TurnInputModel.path_to(session, unit_id, tile)
			for option: TurnInputModel.ActionOption in TurnInputModel.actions_at(
					session, unit_id, path
			):
				for target: TurnInputModel.TargetOption in option.targets:
					var turn: UnitTurnCommand = target.command as UnitTurnCommand
					if turn != null and turn.needs_fresh_forecast():
						return [unit_id, tile, option, target]
	return []


# Walks the controller from IDLE to the forecast for pick with the panels' own rows; the panel, or
# null with the problem in steps.
func _open_forecast(rig: Rig, pick: Array, steps: PackedStringArray) -> ForecastPanel:
	var h: TurnInputCases.Harness = rig.h
	var option: TurnInputModel.ActionOption = pick[2]
	var target: TurnInputModel.TargetOption = pick[3]
	h.controller.confirm_tile(h.session.state.tile_of(pick[0] as String))
	h.controller.confirm_tile(pick[1] as Vector2i)
	BattleViewCases.arrive(h.view)
	var menu: ActionMenu = h.host.top() as ActionMenu
	if menu == null:
		steps.append("no action menu")
		return null
	var options: Array[TurnInputModel.ActionOption] = menu.get_options()
	for i: int in options.size():
		if options[i].kind == option.kind:
			menu.get_rows()[i].pressed.emit()
			break
	# An Attack with one legal target opens its forecast with no pick.
	var picker: TargetPicker = h.host.top() as TargetPicker
	if picker == null and not h.host.top() is ForecastPanel:
		steps.append("no target picker")
		return null
	if picker != null:
		var targets: Array[TurnInputModel.TargetOption] = picker.get_options()
		for i: int in targets.size():
			if targets[i].target_id == target.target_id:
				picker.get_rows()[i].pressed.emit()
				break
	var panel: ForecastPanel = h.host.top() as ForecastPanel
	if panel == null:
		steps.append("no forecast panel")
	return panel


## The turn input harness with the HUD on it, and what the session sent and played since bind.
class Rig:
	extends RefCounted

	## The board, widgets and controller (turn_input_cases.gd).
	var h: TurnInputCases.Harness = null
	## The HUD.
	var hud: BattleHud = null
	## describe_batch's line for every batch since bind, in order.
	var lines: PackedStringArray = []
	## Phase Start facts played since bind.
	var phase_starts: int = 0
	## The side of the last one.
	var last_phase_side: CombatFact.CombatSide = CombatFact.CombatSide.NONE
	## Darkness phases announced since bind ([signal BattleView.darkness_phase_started]).
	var darkness_phases: int = 0
	## Whether the last phase played was a darkness phase.
	var was_darkness_last: bool = false
	## Each turn bar status that didn't name the phase as it began to play.
	var wrong_status: PackedStringArray = []
	## Each phase the track's chip didn't name as it began to play.
	var wrong_chip: PackedStringArray = []

	## Keeps [param batch]'s log line.
	func record_line(batch: CombatSession.FactBatch) -> void:
		lines.append(h.session.describe_batch(batch))

	## Counts [param fact], a Phase Start played, and checks the turn bar names it.
	func count_phase(fact: CombatFact) -> void:
		phase_starts += 1
		last_phase_side = fact.side
		was_darkness_last = false
		var side_name: String = (CombatFact.CombatSide.find_key(fact.side) as String).to_lower()
		_check_status("Turn %d · %s phase" % [fact.amount, side_name])
		var track: TurnTrack = hud.get_turn_track()
		_check_chip(track.player_phase_text if fact.side == PLAYER else track.enemy_phase_text)

	## Counts turn [param turn]'s darkness phase, played, and checks the turn bar names it.
	func count_darkness(turn: int) -> void:
		darkness_phases += 1
		was_darkness_last = true
		_check_status("Turn %d · darkness phase" % [turn])
		_check_chip(hud.get_turn_track().darkness_phase_text)

	## Sends [param command] straight to the encounter and lets it play.
	func send(command: Command) -> void:
		h.battle.submit(command, h.session.session_id)
		h.battle.resolve_queued()
		BattleViewCases.settle(h.view)

	## Every acting unit waits, then End Turn.
	func wait_phase() -> void:
		for unit_id: String in TurnInputModel.acting_units(h.session, 0):
			send(UnitTurnCommand.new(0, unit_id, UnitTurnCommand.Action.WAIT))
		if not h.session.is_finished:
			send(EndTurnCommand.new(0))

	## Frees the nodes and closes the run.
	func close() -> void:
		if h.session.batch_resolved.is_connected(record_line):
			h.session.batch_resolved.disconnect(record_line)
		if h.session.bus.flow.phase_started.is_connected(count_phase):
			h.session.bus.flow.phase_started.disconnect(count_phase)
		if h.view.darkness_phase_started.is_connected(count_darkness):
			h.view.darkness_phase_started.disconnect(count_darkness)
		h.close()

	# Appends to wrong_chip when the track's chip doesn't read expected. The HUD hears the fact
	# first, as it connected first.
	func _check_chip(expected: String) -> void:
		var shown: String = hud.get_turn_track().get_phase_text()
		if shown != expected:
			wrong_chip.append("'%s', expected '%s'" % [shown, expected])

	# Appends to wrong_status when the turn bar doesn't show expected, unless the battle is over
	# (it then shows Won or Lost).
	func _check_status(expected: String) -> void:
		var shown: String = h.bar.get_status()
		if shown != expected and not h.session.is_finished:
			wrong_status.append("'%s', expected '%s'" % [shown, expected])
