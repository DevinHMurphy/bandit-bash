# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zzzzzzzzzz_unit_detail.gd
# Author:
# Created:  December 8, 2026
# Modified: December 9, 2026
# ==============================================================================

extends "res://tools/captures/499_stance_detail.gd"
## Unit detail on revision 6 (CUnitDetail6 and its states), on a seeded solo run standing in for
## the run in CampaignService, as 499_stance_detail stages it: an ally's detail Short, Extended,
## and with a grid cell explained; its gear cards staged Uncommon, Rare and Legendary to show the
## rarity looks; an enemy's detail, then under Clouded Sight; and an ally staged Haunted with its
## Stance past the maximum. Staged views are drawn by the panel alone and noted; nothing is saved.
## The run comes back after, so the group ends on the map. Runs last of the 499 groups by name,
## after 499_zzzzzzzzzz_rewards and before 500.[br]
## Needs: the map with the throwaway run, as 499_zzzzzzzzzz_armory_guildhall leaves it and each
## group between them puts it back.

# The rarities the ally's three cards are staged at for the rarity shot, Weapon to Pouch.
const STAGED_RARITIES: Array[ItemDefinition.Rarity] = [
	ItemDefinition.Rarity.UNCOMMON, ItemDefinition.Rarity.RARE, ItemDefinition.Rarity.LEGENDARY,
]
# The names and kinds an empty card takes for that shot, so each rarity draws on a held card.
const STAGED_NAMES: PackedStringArray = ["Staged weapon", "Staged shield", "Staged charm"]
const STAGED_KINDS: PackedStringArray = ["lance", "shield", "trinket"]


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the unit detail shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	await _detail_shots()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


func _detail_shots() -> void:
	var staged: CampaignSession = _new_solo(RUN_SEED)
	if staged == null or not _stage_node(staged.run, CampaignGraph.NodeType.STANDARD):
		fail("the staged solo run couldn't reach a Standard combat")
		if staged != null:
			staged.close()
		return
	var request: CampaignSession.BattleRequest = staged.run.battle_request(
			CombatMapPools.load_default(), EffectCatalog.index()
	)
	var battle: CombatEncounter = null if request == null else staged.begin_battle(request)
	if battle == null:
		fail("the staged Standard combat couldn't begin")
		staged.close()
		return
	node(^"CampaignService").set(&"session", staged)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GAMEPLAY)
	await frames(SETTLE_FRAMES)
	var view: BattleView = battle_view()
	var controller: BattleController = battle_controller()
	settle(view)
	controller.request_start()
	settle(view)
	await frames(SETTLE_FRAMES)
	var session: CombatSession = battle.get_session(0)
	await _ally_shots(controller, session)
	await _enemy_shots(controller, session)
	staged.close()


# The first player unit's detail: Short, Extended, a cell explained, staged rarities, staged
# Haunted with Stance over.
func _ally_shots(controller: BattleController, session: CombatSession) -> void:
	var unit_id: String = first_player(session)
	if not controller.request_unit_detail(unit_id):
		fail("the ally's detail didn't open")
		return
	await frames(SETTLE_FRAMES)
	var panel: UnitDetailPanel = controller.get_detail_panel()
	panel.follows_setting = false
	panel.detail_level = SettingsData.DetailLevel.SHORT
	await frames(SETTLE_FRAMES)
	await capture("unit_detail_ally_short")
	panel.detail_level = SettingsData.DetailLevel.EXTENDED
	await frames(SETTLE_FRAMES)
	await capture("unit_detail_ally_extended")
	panel.detail_level = SettingsData.DetailLevel.SHORT
	var cells: Array[DetailGridCell] = panel.get_grid_cells()
	if not cells.is_empty():
		cells[0].grab_focus()
		panel.explain_cell(0)
		await frames(SETTLE_FRAMES)
		await capture("unit_detail_ally_explained")
	var rare: UnitDetailViewModel = panel.get_view()
	for i: int in mini(rare.gear.size(), STAGED_RARITIES.size()):
		var card: UnitDetailViewModel.GearCard = rare.gear[i]
		card.rarity = STAGED_RARITIES[i]
		if card.is_empty():
			card.name = STAGED_NAMES[i]
			card.kind = STAGED_KINDS[i]
			card.icon = rare.gear[0].icon
	note("unit detail: the ally's cards staged Uncommon, Rare and Legendary, drawn only")
	panel.show_detail(rare)
	await frames(SETTLE_FRAMES)
	await capture("unit_detail_rarity_looks")
	var haunted: UnitDetailViewModel = UnitDetailViewModel.build(session, unit_id)
	haunted.can_gain_block = false
	haunted.block = 0
	haunted.stance = haunted.stance_max + 1
	note("unit detail: the ally staged Haunted with Stance 1 over its maximum, drawn only")
	panel.show_detail(haunted)
	await frames(SETTLE_FRAMES)
	await capture("unit_detail_states")
	controller.step_back()
	await frames(SETTLE_FRAMES)


# An enemy's detail, then the same enemy under Clouded Sight.
func _enemy_shots(controller: BattleController, session: CombatSession) -> void:
	var enemies: PackedStringArray = session.state.units_of(CombatFact.CombatSide.ENEMY)
	if enemies.is_empty() or not controller.request_unit_detail(enemies[0]):
		fail("an enemy's detail didn't open")
		return
	await frames(SETTLE_FRAMES)
	await capture("unit_detail_enemy")
	var panel: UnitDetailPanel = controller.get_detail_panel()
	note("unit detail: the enemy drawn as Clouded Sight hides intents, drawn only")
	panel.show_detail(UnitDetailViewModel.build(session, enemies[0], null, false))
	await frames(SETTLE_FRAMES)
	await capture("unit_detail_clouded")
	controller.step_back()
	await frames(SETTLE_FRAMES)
