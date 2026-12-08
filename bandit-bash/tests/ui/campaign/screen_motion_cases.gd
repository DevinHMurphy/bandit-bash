# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     screen_motion_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The run screens' motion (motion.md, Screen by screen) on real runs through the real
## SaveService and CampaignService, each screen in a [ScreenHost] at 1280×720: the first map's
## floors revealing, the Camp's Feast filling its bars, an Armory buy pulsing and ticking the run
## bar's gold and a refused one shaking, the victory's ribbon and grade rows, the item pick's cards
## dealing in and the chosen one lifting, and in co-op a teammate's pip dropping in, the route
## draw landing on the drawn stop with the same seed on both seats, and a swap offer that never
## takes focus. Each plays in full and ends on a key press, ends as it starts under instant, turns
## to fades under reduced motion, and leaves focus where it would be without motion.[br]
## Writes save files, so it runs only with a test user folder; it deletes user://saves/ before
## and after.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const Fixture = preload("res://tests/campaign/node_fixture.gd")

const MAP_SCENE: String = "res://ui/campaign/campaign_map_screen.tscn"
const CAMP_SCENE: String = "res://ui/campaign/camp_screen.tscn"
const ARMORY_SCENE: String = "res://ui/campaign/armory_screen.tscn"
const OVERLAY_SCENE: String = "res://ui/campaign/victory/victory_overlay.tscn"
const PICKER_SCENE: String = "res://ui/campaign/victory/item_reward_picker.tscn"

const SAVE_NUMBER: int = 3
const RUN_SEED: int = 0x5EC2
const STEAM_IDS: Array[int] = [0x6111, 0x6222]
const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

# Gold a staged seat holds, enough for anything stocked. Units: gold.
const RICH: int = 1000

# The motion modes each sequence is played in.
const MODES: Array[String] = ["full", "instant", "reduced"]

# Long enough to end any sequence here. Units: seconds.
const LONG: float = 5.0

# Every pick offers three, as the game's rules do.
const OFFERS: int = 3

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the screens are added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_saves = root.get_node(^"SaveService")
	_service = root.get_node(^"CampaignService")


## Runs every case. Call only with a test user folder.
func run() -> void:
	_catalog = EffectCatalog.index()
	var was_reduced: bool = Motion.reduced
	var was_instant: bool = Motion.instant
	for mode: String in MODES:
		_test_map_reveal(mode)
	for mode: String in MODES:
		_test_camp_feast(mode)
	for mode: String in MODES:
		_test_armory(mode)
	for mode: String in MODES:
		_test_victory(mode)
	_test_coop()
	Motion.reduced = was_reduced
	Motion.instant = was_instant
	_service.call(&"set_local_seat", CampaignData.HOST_SEAT)
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# The first map's floors reveal from the bottom; a press ends it; focus as without motion.
func _test_map_reveal(mode: String) -> void:
	if _solo() == null:
		return
	_set_mode(mode)
	var screen: Control = _add(MAP_SCENE)
	var view: CampaignMapView = screen.call(&"get_map_view")
	var revealing: bool = view.is_revealing()
	var faded: bool = view.modulate.a < 1.0
	var focus_before: Control = _root.gui_get_focus_owner()
	_press_key(KEY_SHIFT)
	var playing: bool = screen.call(&"is_motion_playing")
	var shown: bool = not view.is_revealing() and is_equal_approx(view.modulate.a, 1.0)
	var expected: bool = (
			(mode == "full" and revealing) or (mode == "instant" and not revealing)
			or (mode == "reduced" and not revealing and faded)
	)
	_check.call("map (%s): the floors reveal from the bottom (reduced: one fade, instant: at "
			% [mode] + "once); a press ends it, focus untouched", (
			expected and not playing and shown and _root.gui_get_focus_owner() == focus_before
	), "revealing %s, faded %s, playing %s" % [revealing, faded, playing])
	if mode == "full":
		var node_id: int = view.get_reachable()[0]
		var pulled: Tween = view.pull_out(node_id)
		var from: float = view.offset_transform_scale.x
		pulled.custom_step(LONG)
		var held: Node2D = Node2D.new()
		_root.add_child(held)
		var pushed: Tween = view.push_in(node_id, held)
		pushed.custom_step(LONG)
		_check.call("map: a return pulls out 1.08 to 1; leaving pushes in to 1.08", (
				is_equal_approx(from, CampaignMapView.PUSH_SCALE)
				and is_equal_approx(view.offset_transform_scale.x, CampaignMapView.PUSH_SCALE)
		), "%f" % [from])
		held.free()
		view.offset_transform_scale = Vector2.ONE
		var chosen: Tween = view.play_choice(view.get_reachable()[0], view.get_reachable()[1])
		var dash: RouteDash = view.get_route_dash()
		var dash_start: float = dash.progress if dash != null else -1.0
		Motion.skip_sequence(view)
		_check.call("choose a stop: the stop presses and a dash draws; skipped, it is drawn", (
				chosen != null and dash != null and is_zero_approx(dash_start)
				and is_equal_approx(dash.progress, 1.0) and not Motion.is_playing(view)
		))
	_remove(screen)


# The Feast: each bar fills from its HP before, 80 ms after the one above; the gain floats up
# off its card; a press ends it; focus as without motion (Leave, the choice made).
func _test_camp_feast(mode: String) -> void:
	var session: CampaignSession = _solo()
	if session == null or not Fixture.enter(session.run, CampaignGraph.NodeType.CAMP):
		_check.call("camp feast (%s): a run inside a Camp" % [mode], false)
		return
	_set_mode(mode)
	var seat_run: SeatRun = session.run.seat_run(0)
	var wounded: UnitInstance = seat_run.army[seat_run.army.size() - 1]
	wounded.hp = 1
	var screen: Control = _add(CAMP_SCENE)
	(screen.call(&"get_ingredient_panel") as IngredientPanel).ingredient_chosen.emit("")
	var panel: CampArmyPanel = screen.call(&"get_army_panel")
	var cards: Array[CampUnitCard] = panel.get_cards()
	var card: CampUnitCard = cards[cards.size() - 1] if not cards.is_empty() else null
	var bar_at: int = card.get_hp_bar().hp if card != null else -1
	var floats: int = _flying(screen, FlyAmountLabel)
	var playing: bool = screen.call(&"is_motion_playing")
	var focus_at: Control = _root.gui_get_focus_owner()
	_press_key(KEY_SHIFT)
	var max_hp: int = EventOutcome.max_hp(wounded, _catalog)
	var hp_now: int = EventOutcome.current_hp(wounded, max_hp)
	var ended: bool = (
			card != null and card.get_hp_bar().hp == hp_now and hp_now > 1
			and not (screen.call(&"is_motion_playing") as bool)
	)
	var played: bool = false
	match mode:
		"full":
			played = playing and bar_at == 1 and floats > 0
		"instant":
			played = not playing and bar_at == hp_now
		"reduced":
			played = bar_at == hp_now
	var leave: Button = screen.call(&"get_leave_button")
	_check.call("camp feast (%s): bars fill from the HP before, the gain floats up; a press ends "
			% [mode] + "it; focus on Leave, as without motion", (
			played and ended and focus_at == leave and _root.gui_get_focus_owner() == leave
	), "bar %d of %d, %d floating, playing %s, focus %s" % [
		bar_at, hp_now, floats, playing, focus_at,
	])
	_remove(screen)
	wounded.hp = UnitInstance.FULL_HP
	_leave_node()


# A buy: the card pulses, the icon flies to the run bar, the gold ticks down; a refused buy
# shakes its card. A press ends both; focus as without motion.
func _test_armory(mode: String) -> void:
	var session: CampaignSession = _solo()
	if session == null or not Fixture.enter(session.run, CampaignGraph.NodeType.ARMORY):
		_check.call("armory (%s): a run inside an Armory" % [mode], false)
		return
	_set_mode(mode)
	var seat_run: SeatRun = session.run.seat_run(0)
	seat_run.gold = RICH
	var unit: UnitInstance = seat_run.army[0]
	seat_run.items.erase(unit.weapon_id)
	unit.weapon_id = ""
	var weapon: WeaponDefinition = _wieldable(unit)
	var stock: ArmoryStock = ArmoryStock.new()
	for _i: int in 2:
		stock.entries.append(ArmoryStock.Entry.new(
				ArmoryStock.CATEGORY_WEAPON, weapon.id, session.ids.next_item_id(weapon.id), false
		))
	stock.store(session.run)
	var screen: Control = _add(ARMORY_SCENE)
	var view: StockView = screen.call(&"get_stock_view")
	var panel: PurchasePanel = screen.call(&"get_purchase_panel")
	var gold_label: Label = HostedScreen.run_bar_of(screen).get_value(RunBar.Value.GOLD)
	view.card_for(0).grab_focus()
	_press_key(KEY_ENTER)
	var buy: Button = _deal(panel)
	if buy == null:
		_check.call("armory (%s): Buy is offered" % [mode], false)
		_remove(screen)
		_leave_node()
		return
	buy.grab_focus()
	_press_key(KEY_ENTER)
	var gold_shown: String = gold_label.text
	var playing: bool = Motion.is_playing(screen)
	var icons: int = _flying(screen, RewardIcon)
	var focus_at: Control = _root.gui_get_focus_owner()
	_press_key(KEY_SHIFT)
	var gold_now: String = str(seat_run.gold)
	var bought: bool = stock.entries.size() > 0 and ArmoryStock.pending(session.run) != null
	var played: bool = false
	match mode:
		"full":
			played = playing and gold_shown != gold_now and icons > 0
		"instant":
			played = not playing and gold_shown == gold_now
		"reduced":
			played = gold_shown == gold_now
	_check.call("armory buy (%s): the card pulses, the icon flies, the gold ticks; a press ends "
			% [mode] + "it; focus kept as without motion", (
			bought and played and gold_label.text == gold_now and not Motion.is_playing(screen)
			and _root.gui_get_focus_owner() == focus_at
			and view.card_for(0).offset_transform_scale == Vector2.ONE
	), "%s then %s (%s); %d icons; playing %s" % [
		gold_shown, gold_label.text, gold_now, icons, playing,
	])
	# A refusal: the deal open, the gold gone before Buy.
	view.card_for(1).grab_focus()
	_press_key(KEY_ENTER)
	buy = _deal(panel)
	var card: StockCard = view.card_for(1)
	var reach: float = 0.0
	var flash: float = 1.0
	if buy != null:
		buy.grab_focus()
		seat_run.gold = 0
		_press_key(KEY_ENTER)
		var shaking: bool = Motion.is_playing(screen)
		flash = card.modulate.a
		for tween: Tween in _root.get_tree().get_processed_tweens():
			tween.custom_step(0.02)
		reach = absf(card.offset_transform_position.x)
		_press_key(KEY_SHIFT)
		var expected: bool = (
				(mode == "full" and shaking and reach > 0.0)
				or (mode == "instant" and not shaking)
				or (mode == "reduced" and is_zero_approx(reach) and flash < 1.0)
		)
		_check.call("armory refused (%s): the card shakes 4 units (reduced: a flash); a press "
				% [mode] + "ends it in place, the reason shown", (
				expected and card.offset_transform_position == Vector2.ZERO
				and is_equal_approx(card.modulate.a, 1.0)
				and _problem(panel).begins_with("Can't do that")
		), "reach %f, flash %f; %s" % [reach, flash, _problem(panel)])
	else:
		_check.call("armory refused (%s): a deal is offered for the second card" % [mode], false)
	_remove(screen)
	_leave_node()


# Victory: the board dims as the overlay fades in, the ribbon unfurls, the grade rows land with
# the gold counting up; a press ends it all. Then the item pick's cards deal in and the chosen
# one lifts while it is placed, setting back on Back.
func _test_victory(mode: String) -> void:
	var session: CampaignSession = _solo()
	if session == null:
		return
	var pick: ItemPick = _stage_pick(session)
	if pick == null:
		return
	_set_mode(mode)
	var overlay: VictoryOverlay = (load(OVERLAY_SCENE) as PackedScene).instantiate()
	_root.add_child(overlay)
	overlay.open(0, false)
	var ribbon: Control = overlay.get_node(^"%RibbonText").get_parent() as Control
	var ribbon_from: Vector2 = ribbon.offset_transform_scale
	var ribbon_alpha: float = ribbon.modulate.a
	var landing: Array[Control] = overlay.get_grade_stage().get_landing()
	var row_alpha: float = landing[0].modulate.a
	var playing: bool = overlay.is_motion_playing()
	var focus_at: Control = _root.gui_get_focus_owner()
	_press_key(KEY_SHIFT)
	var landed: bool = true
	for control: Control in landing:
		landed = landed and is_equal_approx(control.modulate.a, 1.0)
		landed = landed and control.offset_transform_position == Vector2.ZERO
	var total: String = landing[landing.size() - 1].get("text")
	var played: bool = false
	match mode:
		"full":
			played = playing and ribbon_from == Vector2(0.0, 1.0) and is_zero_approx(row_alpha)
		"instant":
			played = not playing and ribbon_from == Vector2.ONE
		"reduced":
			played = ribbon_from == Vector2.ONE and ribbon_alpha < 1.0
	_check.call("victory (%s): the ribbon unfurls, the grade rows land, the gold counts up; a "
			% [mode] + "press ends it, focus unmoved", (
			played and landed and ribbon.offset_transform_scale == Vector2.ONE
			and is_equal_approx(ribbon.modulate.a, 1.0)
			and total == VictoryGradeStage.TOTAL_FORMAT % [overlay.get_grade_stage().get_gold()]
			and not overlay.is_motion_playing() and _root.gui_get_focus_owner() == focus_at
	), "ribbon from %s (alpha %f), rows %f, total '%s', playing %s" % [
		ribbon_from, ribbon_alpha, row_alpha, total, playing,
	])
	overlay.free()
	_test_reward_pick(mode, pick)


func _test_reward_pick(mode: String, pick: ItemPick) -> void:
	var picker: ItemRewardPicker = (load(PICKER_SCENE) as PackedScene).instantiate()
	_root.add_child(picker)
	picker.set_anchors_preset(Control.PRESET_TOP_LEFT)
	picker.size = SCREEN_SIZE
	picker.open(ItemPickReward.new(pick), 0)
	var row: Array[Control] = picker.get_pick_panel().get_row()
	var cards: Array[RewardCard] = picker.get_pick_panel().get_offer_cards()
	var dealt_from: float = row[0].offset_transform_position.y
	var last_from: float = row[row.size() - 1].modulate.a
	var playing: bool = picker.is_motion_playing()
	var focus_at: Control = _root.gui_get_focus_owner()
	_press_key(KEY_SHIFT)
	var dealt: bool = true
	for control: Control in row:
		dealt = dealt and control.offset_transform_position == Vector2.ZERO
		dealt = dealt and is_equal_approx(control.modulate.a, 1.0)
	var expected: bool = (
			(mode == "full" and playing and is_equal_approx(dealt_from, RunMotion.DEAL_DISTANCE))
			or (mode == "instant" and not playing and is_zero_approx(dealt_from))
			or (mode == "reduced" and is_zero_approx(dealt_from) and is_zero_approx(last_from))
	)
	_check.call("reward pick (%s): the cards deal in from below; a press ends it; focus on the "
			% [mode] + "first card as without motion", (
			expected and dealt and not picker.is_motion_playing()
			and focus_at == cards[0] and _root.gui_get_focus_owner() == cards[0]
	), "from %f, alpha %f, playing %s, focus %s" % [dealt_from, last_from, playing, focus_at])
	picker.get_pick_panel().offer_chosen.emit(1)
	_press_key(KEY_SHIFT)
	var lift: float = cards[1].offset_transform_position.y
	var others: float = cards[0].modulate.a
	picker.get_placement_panel().cancelled.emit()
	_press_key(KEY_SHIFT)
	var lifts: bool = (
			is_equal_approx(lift, -RunMotion.LIFT_DISTANCE)
			if mode != "reduced" else is_zero_approx(lift)
	)
	_check.call("reward pick (%s): the chosen card lifts 8 (reduced: stays), the others fade; "
			% [mode] + "Back sets them back", (
			lifts and is_equal_approx(others, RunMotion.OTHERS_ALPHA)
			and cards[1].offset_transform_position == Vector2.ZERO
			and is_equal_approx(cards[0].modulate.a, 1.0)
	), "lift %f, others %f" % [lift, others])
	picker.free()


# Co-op on a 2-seat host run: a teammate's vote drops its pip and fades its line in; the draw's
# seed is the same on both seats and its frame lands on the drawn stop, which pulses; a swap
# offer slides in without taking focus.
func _test_coop() -> void:
	var session: CampaignSession = _coop()
	if session == null:
		return
	_set_mode("full")
	var run: CampaignRunState = session.run
	var stops: PackedInt32Array = _next_stops(run)
	if stops.size() < 2:
		_check.call("co-op: the first floor has two stops", false, str(stops))
		return
	# Seat 1, a client: the host's vote, swap and draw are a teammate's batches it follows.
	_service.call(&"set_local_seat", 1)
	var screen: Control = _add(MAP_SCENE)
	screen.call(&"skip_motion")
	var view: CampaignMapView = screen.call(&"get_map_view")
	var focus_at: Control = _root.gui_get_focus_owner()
	_submit(RouteVoteCommand.for_session(session, CampaignData.HOST_SEAT, stops[1]))
	var badge: MapVoteBadge = view.get_vote_badge(stops[1])
	var dropping: float = badge.get_drop(CampaignData.HOST_SEAT) if badge != null else -1.0
	var vote_status: Node = screen.call(&"get_vote_status")
	var status_playing: bool = Motion.is_playing(vote_status)
	_press_key(KEY_SHIFT)
	_check.call("co-op: a teammate's pip drops in and their line fades in; a press lands them", (
			badge != null and dropping < 1.0 and status_playing
			and is_equal_approx(badge.get_drop(CampaignData.HOST_SEAT), 1.0)
			and not (screen.call(&"is_motion_playing") as bool)
			and _root.gui_get_focus_owner() == focus_at
	), "drop %f, line fading %s" % [dropping, status_playing])
	_submit(RouteVoteCommand.for_session(session, 1, stops[0]))
	var seeds: Array[int] = []
	for seat: int in [CampaignData.HOST_SEAT, 1]:
		_service.call(&"set_local_seat", seat)
		var seat_screen: Control = _add(MAP_SCENE)
		seeds.append(seat_screen.call(&"_draw_seed", run, stops[0]))
		_remove(seat_screen)
	_service.call(&"set_local_seat", CampaignData.HOST_SEAT)
	var voted: PackedInt32Array = PackedInt32Array([stops[0], stops[1]])
	_check.call("route draw: both seats seed the draw alike; its steps end alike on the winner", (
			seeds.size() == 2 and seeds[0] == seeds[1]
			and CampaignMapView.draw_steps(voted, stops[0], seeds[0])
					== CampaignMapView.draw_steps(voted, stops[0], seeds[1])
	), str(seeds))
	var swap_status: SwapStatus = screen.call(&"get_swap_status")
	focus_at = _root.gui_get_focus_owner()
	var mine: SeatRun = run.seat_run(CampaignData.HOST_SEAT)
	var theirs: SeatRun = run.seat_run(1)
	_submit(ProposeSwapCommand.new(
			CampaignData.HOST_SEAT, mine.army[mine.army.size() - 1].instance_id, 1,
			theirs.army[theirs.army.size() - 1].instance_id
	))
	var sliding: float = swap_status.offset_transform_position.x
	var offer_focus: Control = _root.gui_get_focus_owner()
	Motion.skip_sequence(swap_status)
	_check.call("co-op swap offer: it slides in from the right and never takes focus", (
			swap_status.visible and sliding > 0.0 and offer_focus == focus_at
			and swap_status.offset_transform_position == Vector2.ZERO
			and _root.gui_get_focus_owner() == focus_at
	), "from %f, focus %s" % [sliding, offer_focus])
	var batch: CampaignBatch = _service.call(
			&"submit_command", RouteDrawCommand.for_session(session)
	)
	var drawn: int = -1
	if batch != null and not batch.is_rejected():
		for fact: CampaignFact in batch.facts:
			if fact.kind == CampaignFact.Kind.NODE_CHOSEN and fact.seat == CampaignFact.NO_SEAT:
				drawn = fact.amount
	var frame: RouteDrawFrame = view.get_draw_frame()
	var drawing: bool = Motion.is_playing(view)
	screen.call(&"skip_motion")
	var lands: bool = (
			frame != null and drawn >= 0
			and frame.position.is_equal_approx(
				frame.rect_round(view.node_center(drawn), view.node_size).position
			)
	)
	_check.call("route draw: the frame steps the voted stops and lands on the drawn one", (
			drawing and lands and not Motion.is_playing(view)
	), "drawn %d, frame %s" % [drawn, frame.position if frame != null else Vector2.INF])
	_remove(screen)


# A new solo run past its starting offer, its save open; null, checked, if none starts.
func _solo() -> CampaignSession:
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	var err: Error = _saves.call(&"start_new_solo_run", RUN_SEED)
	var session: CampaignSession = _service.get(&"session") as CampaignSession
	if err != OK or session == null:
		_check.call("screen motion: a new solo run starts", false, error_string(err))
		return null
	_service.call(&"set_local_seat", CampaignData.HOST_SEAT)
	session.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	return session


# A new 2-seat host run past its starting offers; null, checked, if none starts.
func _coop() -> CampaignSession:
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	var ids: PackedInt64Array = []
	for steam_id: int in STEAM_IDS:
		ids.append(steam_id)
	var err: Error = _saves.call(&"start_new_multiplayer_run", ids)
	var session: CampaignSession = _service.get(&"session") as CampaignSession
	if err != OK or session == null or session.seats.size() != STEAM_IDS.size():
		_check.call("screen motion: a 2-seat host run starts", false, error_string(err))
		return null
	_service.call(&"set_local_seat", CampaignData.HOST_SEAT)
	for seat: int in session.run.seat_numbers():
		session.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	return session


# The run staged at its Results with a fresh weapon pick of three; null, checked, if the catalog
# can't offer one.
func _stage_pick(session: CampaignSession) -> ItemPick:
	var seat_run: SeatRun = session.run.seat_run(0)
	var found: Array[ItemDefinition] = []
	for item: ItemDefinition in ItemPick.items_for(ItemPick.Slot.WEAPON, _catalog):
		if found.size() < OFFERS and ItemPick.OFFERED_RARITIES.has(item.rarity):
			found.append(item)
	if found.size() < OFFERS:
		_check.call("victory: the catalog has %d weapon offers" % [OFFERS], false)
		return null
	session.run.flow.stage = RunFlow.Stage.RESULTS
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = {
		"grades": CombatGrades.new().capture(), "xp": [], "level_ups": [],
	}
	var pick: ItemPick = ItemPick.new()
	pick.slot = ItemPick.Slot.WEAPON
	for item: ItemDefinition in found:
		pick.offers.append(ItemPick.Offer.new(item.id, session.ids.next_item_id(item.display_name)))
	pick.store(seat_run)
	return pick


# A Common weapon unit can wield.
func _wieldable(unit: UnitInstance) -> WeaponDefinition:
	var types: PackedStringArray = ItemPlacement.weapon_types_of(unit, _catalog)
	var kinds: Array[EffectCatalog.Kind] = [EffectCatalog.Kind.WEAPON]
	for definition: ItemDefinition in ItemPools.items_of(_catalog, kinds):
		var weapon: WeaponDefinition = definition as WeaponDefinition
		if (
				weapon != null and weapon.rarity == ItemDefinition.Rarity.COMMON
				and types.has(weapon.weapon_type)
		):
			return weapon
	return null


# The run's next stops in column order.
func _next_stops(run: CampaignRunState) -> PackedInt32Array:
	var next: Array[int] = []
	for node_id: int in run.next_nodes():
		next.append(node_id)
	next.sort_custom(func(a: int, b: int) -> bool:
		return run.graph.column_of(a) < run.graph.column_of(b)
	)
	return PackedInt32Array(next)


# How many of the screen's host's flying items are of type kind.
func _flying(screen: Control, kind: Variant) -> int:
	var host: ScreenHost = HostedScreen.host_of(screen)
	if host == null:
		return 0
	var count: int = 0
	for child: Node in host.get_fly_layer().get_children():
		if is_instance_of(child, kind) and not child.is_queued_for_deletion():
			count += 1
	return count


func _set_mode(mode: String) -> void:
	Motion.reduced = mode == "reduced"
	Motion.instant = mode == "instant"


func _leave_node() -> void:
	var left: CampaignBatch = _service.call(&"submit_command", LeaveNodeCommand.new(0))
	if left == null or left.is_rejected():
		_check.call("screen motion: the node is left", false, (
				left.rejected_reason if left != null else ""
		))


func _submit(command: CampaignCommand) -> void:
	var batch: CampaignBatch = _service.call(&"submit_command", command)
	if batch == null or batch.is_rejected():
		_check.call("screen motion: %s resolves" % [command.get_label()], false, (
				batch.rejected_reason if batch != null else "no batch"
		))


# The deal's choice that buys: "Buy for" onto a unit's default, else the first trade-in.
func _deal(panel: PurchasePanel) -> Button:
	for prefix: String in ["Buy for", "Trade in"]:
		for button: Button in panel.get_choice_buttons():
			if button.text.begins_with(prefix) and not button.disabled:
				return button
	return null


# scene in a ScreenHost in the root at SCREEN_SIZE, its containers sorted twice.
func _add(path: String) -> Control:
	var screen: Control = HostedScreen.add(_root, path, SCREEN_SIZE)
	var host: Control = HostedScreen.host_of(screen)
	for _pass: int in 2:
		for node: Node in host.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)
	return screen


func _remove(screen: Control) -> void:
	HostedScreen.remove(screen)


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)


# The purchase panel's problem line, where a refused deal says why.
func _problem(panel: Control) -> String:
	var label: Label = panel.find_child("Problem", true, false) as Label
	return label.text if label != null else ""
