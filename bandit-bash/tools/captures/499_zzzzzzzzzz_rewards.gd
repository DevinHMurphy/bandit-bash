# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzzzz_rewards.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The reward screens as their boards draw them, each a won combat's Results staged on the run: a
## weapon pick on RewardCards, Compare on it by pad (the weapon table), X moving it to the next
## unit; an equipment pick and its Compare (the kind-and-effects table); a pouch pick taken into a
## full convoy (the scrap step); the recap with a level-up, a hurt unit's HP and a fallen unit; a
## Key combat's rewards, its heirloom and its recruits on RewardCards; and a Treasure chest's
## Legendary trinket, which draws the missing-art mark. Each pick is skipped, every staged thing
## put back and the node left; the route is put back, so the group ends on the map. Runs after
## 499_zzzzzzzzzz_armory_guildhall by name.[br]
## Needs: the map with the throwaway run, as 499_zzzzzzzzzz_armory_guildhall leaves it.

const Fixture = preload("res://tests/campaign/node_fixture.gd")

# SceneRouter.Screen's Treasure (the script can't name the autoload; see the base).
const SCREEN_TREASURE: int = 14

# VictoryOverlay.Stage values: the script can't name the overlay, whose script names autoloads.
const STAGE_RECAP_LEVEL_UPS: int = 2
const STAGE_RECAP_DONE: int = 3
const STAGE_REWARDS: int = 4

# Offers per pick, as the real ones hold.
const OFFERS: int = 3

# The hurt unit's HP in the recap: under any unit's maximum.
const HURT_HP: int = 3

# The level-up unit's XP award, from level 1 at 0 to level 2 at 50.
const LEVEL_UP_XP: int = 150


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the reward board shots need the map (screen %d)" % [router_screen()])
		return true
	var run_state: CampaignRunState = campaign().run
	var visited: PackedInt32Array = run_state.visited.duplicate()
	var floor_number: int = run_state.floor_number
	var at_node: int = run_state.node
	await _weapon_pick()
	await _equipment_pick()
	await _full_convoy()
	await _recap()
	await _key_combat()
	await _chest_placeholder()
	run_state.visited = visited
	run_state.floor_number = floor_number
	run_state.node = at_node
	run_state.flow.stage = RunFlow.Stage.MAP
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# Three weapons the army wields: the pick, Compare on the first by pad, then on the next unit.
func _weapon_pick() -> void:
	var overlay: Node = await _results(ItemPick.Slot.WEAPON, true, "rewards_board_weapon")
	if overlay == null:
		return
	var picker: Control = await _open_row(overlay)
	if picker == null:
		return
	await fade_capture("rewards_board_weapon")
	await _press_pad(JOY_BUTTON_X)
	await fade_capture("rewards_board_compare_weapon")
	await _press_pad(JOY_BUTTON_X)
	await capture("rewards_board_compare_next_unit")
	await _press_pad(JOY_BUTTON_B)
	await _skip_and_leave(picker)


# Three equipment: the pick, then Compare by pad.
func _equipment_pick() -> void:
	var overlay: Node = await _results(ItemPick.Slot.EQUIPMENT, false, "rewards_board_equipment")
	if overlay == null:
		return
	var picker: Control = await _open_row(overlay)
	if picker == null:
		return
	await fade_capture("rewards_board_equipment")
	await _press_pad(JOY_BUTTON_X)
	await fade_capture("rewards_board_compare_equipment")
	await _press_pad(JOY_BUTTON_B)
	await _skip_and_leave(picker)


# A pouch pick with the convoy filled: its first card to the convoy asks which item to scrap.
func _full_convoy() -> void:
	var seat_run: SeatRun = campaign().run.seat_run(0)
	var overlay: Node = await _results(ItemPick.Slot.POUCH, false, "rewards_board_full_convoy")
	if overlay == null:
		return
	var filler: String = ItemPick.items_for(ItemPick.Slot.POUCH, EffectCatalog.index())[0].id
	var added: PackedStringArray = []
	while not ItemPlacement.is_convoy_full(seat_run, EffectCatalog.index()):
		added.append(Fixture.add_to_convoy(seat_run, filler, campaign().ids))
	note("rewards_board_full_convoy: the convoy filled with %d %s" % [added.size(), filler])
	var picker: Control = await _open_row(overlay)
	if picker != null:
		var panel: ItemPickPanel = picker.call(&"get_pick_panel")
		panel.get_offer_cards()[0].pressed.emit()
		await frames(SETTLE_FRAMES)
		var placement: PlacementPanel = picker.call(&"get_placement_panel")
		for choice: Button in placement.get_choice_buttons():
			if PlacementPanel.choice_text(choice).begins_with("Send it to the convoy"):
				choice.pressed.emit()
				break
		await frames(SETTLE_FRAMES)
		if placement.get_step() == PlacementPanel.Step.CONVOY_SCRAP:
			await fade_capture("rewards_board_full_convoy")
		else:
			fail("the full convoy didn't ask for an item to scrap")
		placement.step_back()
		placement.step_back()
		await frames(SETTLE_FRAMES)
		await _skip_and_leave(picker)
	for item_id: String in added:
		seat_run.convoy.erase(item_id)
		seat_run.items.erase(item_id)


# The recap with the first unit levelling up, the second hurt and the third fallen, then still.
func _recap() -> void:
	var seat_run: SeatRun = campaign().run.seat_run(0)
	if seat_run.army.size() < 3:
		note("the army has fewer than 3 units, so rewards_board_recap_hp isn't shot")
		return
	var leveled: UnitInstance = seat_run.army[0]
	var hurt: UnitInstance = seat_run.army[1]
	var fallen: UnitInstance = seat_run.army[2]
	var level: int = leveled.level
	var xp: int = leveled.xp
	var hp: int = hurt.hp
	leveled.level = 2
	leveled.xp = LEVEL_UP_XP - CombatRewardRules.load_default().xp_per_level
	hurt.hp = HURT_HP
	seat_run.army.erase(fallen)
	seat_run.fallen.append(fallen)
	var report: Dictionary = _report([leveled, hurt, fallen], leveled.instance_id)
	note("rewards_board_recap_hp: a level-up, a unit at %d HP and a fallen unit staged" % [HURT_HP])
	var overlay: Node = await _results(
			ItemPick.Slot.WEAPON, true, "rewards_board_recap_hp", report, false
	)
	if overlay != null:
		(overlay.call(&"get_primary_button") as Button).pressed.emit()
		overlay.call(&"skip")
		await frames(SETTLE_FRAMES)
		if (overlay.call(&"get_stage") as int) == STAGE_RECAP_LEVEL_UPS:
			await fade_capture("rewards_board_recap_level_up")
		while (overlay.call(&"get_stage") as int) == STAGE_RECAP_LEVEL_UPS:
			(overlay.call(&"get_primary_button") as Button).pressed.emit()
			await tree.process_frame
		await frames(SETTLE_FRAMES)
		if (overlay.call(&"get_stage") as int) == STAGE_RECAP_DONE:
			await fade_capture("rewards_board_recap_hp")
		else:
			fail("the staged recap didn't settle (stage %d)" % [overlay.call(&"get_stage")])
		await _to_rewards(overlay)
		var picker: Control = await _open_row(overlay)
		if picker != null:
			await _skip_and_leave(picker)
	seat_run.fallen.erase(fallen)
	seat_run.army.insert(2, fallen)
	leveled.level = level
	leveled.xp = xp
	hurt.hp = hp


# A Key combat's three rewards; its heirloom's card; its recruits' cards. Both key offers are put
# aside before the pick is skipped.
func _key_combat() -> void:
	var seat_run: SeatRun = campaign().run.seat_run(0)
	var overlay: Node = await _results(
			ItemPick.Slot.WEAPON, true, "rewards_board_key", {}, true, CampaignGraph.NodeType.KEY
	)
	if overlay == null:
		return
	await fade_capture("rewards_board_key")
	for title: String in ["Heirloom", "Recruit"]:
		var row: RewardRow = _row_titled(overlay, title)
		if row == null:
			note("the Key combat lists no %s row, so it isn't shot" % [title])
			continue
		row.pressed.emit()
		await frames(SETTLE_FRAMES)
		await fade_capture("rewards_board_key_%s" % [title.to_lower()])
		await _press_key(KEY_ESCAPE)
	seat_run.pending_offers.erase(KeyHeirloom.OFFER_KEY)
	seat_run.pending_offers.erase(KeyRecruit.OFFER_KEY)
	var picker: Control = await _open_row(overlay)
	if picker != null:
		await _skip_and_leave(picker)


# A Treasure node's Rare chest holding a Legendary trinket: its card draws the missing-art mark.
func _chest_placeholder() -> void:
	var run_state: CampaignRunState = campaign().run
	if not Fixture.enter(run_state, CampaignGraph.NodeType.TREASURE):
		note("the map has no Treasure node, so rewards_board_chest_placeholder isn't shot")
		return
	var seat_run: SeatRun = run_state.seat_run(0)
	var trinket: ItemDefinition = null
	var kinds: Array[EffectCatalog.Kind] = [EffectCatalog.Kind.TRINKET]
	for item: ItemDefinition in ItemPools.items_of(EffectCatalog.index(), kinds):
		if item.rarity == ItemDefinition.Rarity.LEGENDARY:
			trinket = item
			break
	if trinket == null:
		note("no Legendary trinket, so rewards_board_chest_placeholder isn't shot")
		return
	var chest: TreasureChest = TreasureChest.new()
	chest.tier = ContentIds.HEIRLOOM_RARE
	chest.item = ItemPick.Offer.new(trinket.id, campaign().ids.next_item_id(trinket.display_name))
	chest.store(seat_run)
	note("rewards_board_chest_placeholder: a Rare chest staged with %s" % [trinket.display_name])
	await goto(SCREEN_TREASURE, "rewards_board_chest_placeholder")
	(scene().call(&"get_leave_button") as Button).pressed.emit()
	await frames(SETTLE_FRAMES)
	(scene().call(&"get_confirm_dialog") as LeaveConfirmDialog).confirmed.emit()
	await frames(SETTLE_FRAMES)


# A won combat of type's Results staged with a pick of slot's offers (with needs_users, weapons
# the army wields) and report (an empty one when none is given), opened on Rewards unless
# to_rewards is off; its overlay, or null with a NOTE or FAIL.
func _results(
		slot: ItemPick.Slot,
		needs_users: bool,
		shot_name: String,
		report: Dictionary = {},
		to_rewards: bool = true,
		type: CampaignGraph.NodeType = CampaignGraph.NodeType.STANDARD,
) -> Node:
	var run_state: CampaignRunState = campaign().run
	if not Fixture.enter(run_state, type):
		note("the map has no %s node, so %s isn't shot" % [
			CampaignGraph.NodeType.find_key(type), shot_name,
		])
		return null
	var seat_run: SeatRun = run_state.seat_run(0)
	var items: Array[ItemDefinition] = _offers(seat_run, slot, needs_users)
	if items.size() < OFFERS:
		note("the catalog has too few offers, so %s isn't shot" % [shot_name])
		return null
	run_state.flow.stage = RunFlow.Stage.RESULTS
	seat_run.pending_offers[CampaignRunState.COMBAT_REPORT_KEY] = (
			report if not report.is_empty() else _report([], "")
	)
	var pick: ItemPick = ItemPick.new()
	pick.slot = slot
	for item: ItemDefinition in items:
		pick.offers.append(ItemPick.Offer.new(
				item.id, campaign().ids.next_item_id(item.display_name)
		))
	pick.store(seat_run)
	if type == CampaignGraph.NodeType.KEY:
		_stage_key_offers(seat_run)
	note("%s: a won %s combat's Results staged with this pick" % [
		shot_name, CampaignGraph.NodeType.find_key(type),
	])
	node(^"SceneRouter").call(&"goto_screen", SCREEN_COMBAT_RESULTS)
	await frames(SETTLE_FRAMES)
	var overlay: Node = null
	if scene() != null and scene().has_method(&"get_overlay"):
		overlay = scene().call(&"get_overlay") as Node
	if overlay == null:
		fail("the staged Results showed no victory sequence")
		return null
	if to_rewards:
		await _to_rewards(overlay)
	return overlay


func _to_rewards(overlay: Node) -> void:
	overlay.call(&"skip")
	while (overlay.call(&"get_stage") as int) < STAGE_REWARDS:
		(overlay.call(&"get_primary_button") as Button).pressed.emit()
		overlay.call(&"skip")
		await tree.process_frame
	await frames(SETTLE_FRAMES)


# The key heirloom and recruit pick a Key combat adds, drawn as the game draws them.
func _stage_key_offers(seat_run: SeatRun) -> void:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var candidates: PackedStringArray = HeirloomDraw.candidates(
			seat_run, catalog, HeirloomDraw.TIERS, false
	)
	if not candidates.is_empty():
		var key: KeyHeirloom = KeyHeirloom.new()
		key.heirloom_id = candidates[0]
		key.store(seat_run)
	var recruit: KeyRecruit = KeyRecruit.roll(
			RngStream.new(RUN_SEED), seat_run, catalog, campaign().ids
	)
	if recruit != null:
		recruit.store(seat_run)


# The picker of the Rewards row titled title, opened and settled; null with a FAIL when there's
# none.
func _open_row(overlay: Node, title: String = "Item pick") -> Control:
	var row: RewardRow = _row_titled(overlay, title)
	if row == null:
		fail("the staged Results listed no %s row" % [title])
		return null
	row.pressed.emit()
	await frames(SETTLE_FRAMES)
	return overlay.call(&"get_picker") as Control


func _row_titled(overlay: Node, title: String) -> RewardRow:
	var stage: VictoryRewardsStage = overlay.call(&"get_rewards_stage")
	for row: RewardRow in stage.get_rows():
		if row.get_title() == title:
			return row
	return null


# Skips the item pick through its picker, then leaves the node.
func _skip_and_leave(picker: Control) -> void:
	var panel: ItemPickPanel = picker.call(&"get_pick_panel")
	panel.get_skip_button().pressed.emit()
	await frames(SETTLE_FRAMES)
	node(^"CampaignService").call(&"submit_command", LeaveNodeCommand.new(0))
	await frames(SETTLE_FRAMES)


# A combat report for fought, each with a few stats; leveled_id, when set, gains LEVEL_UP_XP and
# reaches level 2, every other standing unit 10 XP.
func _report(fought: Array[UnitInstance], leveled_id: String) -> Dictionary:
	var seat_run: SeatRun = campaign().run.seat_run(0)
	var xp: Array = []
	var level_ups: Array = []
	var stats: Dictionary = {}
	for unit: UnitInstance in fought:
		stats[unit.instance_id] = {"kills": 1, "damage_dealt": 6, "damage_taken": 4, "healed": 0}
		if seat_run.fallen.has(unit):
			continue
		var award: XpAward = XpAward.new()
		award.unit_id = unit.instance_id
		award.total = LEVEL_UP_XP if unit.instance_id == leveled_id else 10
		award.personal = award.total
		xp.append(award.capture())
		if unit.instance_id == leveled_id:
			var reached: LevelUp = LevelUp.new()
			reached.unit_id = unit.instance_id
			reached.level = 2
			reached.gains = {CombatValue.Stat.HP: 1}
			level_ups.append(reached.capture())
	return {
		"grades": CombatGrades.new().capture(), "xp": xp, "level_ups": level_ups, "stats": stats,
	}


# OFFERS items of slot's kind from the rarities a pick offers, in catalog order; with needs_users,
# items some unit wields.
func _offers(
		seat_run: SeatRun, slot: ItemPick.Slot, needs_users: bool
) -> Array[ItemDefinition]:
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var found: Array[ItemDefinition] = []
	for item: ItemDefinition in ItemPick.items_for(slot, catalog):
		if found.size() == OFFERS or not ItemPick.OFFERED_RARITIES.has(item.rarity):
			continue
		if needs_users and ItemUsableBy.wielders(item, seat_run, catalog).is_empty():
			continue
		found.append(item)
	return found


# A pad button pressed and released, as a player would, then settled.
func _press_pad(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = is_down
		tree.root.push_input(event)
	await frames(SETTLE_FRAMES)


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		tree.root.push_input(event)
	await frames(SETTLE_FRAMES)
