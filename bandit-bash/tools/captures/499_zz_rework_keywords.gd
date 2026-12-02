# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_zz_rework_keywords.gd
# Author:
# Created:  December 1, 2026
# Modified: December 1, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The combat rework's keywords (keywords.md), over the map on a panel of their own: a sampler item
## card in written text made here, naming Armor, Smash, Slip and Steadfast, focused as a pad
## focuses it, each keyword's tooltip stacked beside it (the redrafted ones show in 420 and 497);
## then the starting heirloom offer of a seeded run whose first card's column fits neither
## under nor over the card, focused so the column takes another side and covers no other choice.
## No content names the four new keywords before the content step, hence the sampler. The panel
## and the offer are removed, so the group ends on the map as it found it.[br]
## Needs: the map (499_y_route_ready leaves it there).

const ITEM_CARD_SCENE: PackedScene = preload("res://ui/campaign/item_offer_card.tscn")
const OFFER_SCENE: PackedScene = preload("res://ui/campaign/starting_offer_view.tscn")
const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const FACTION: String = "mercenary"

# The sampler's text: the rework's four new keywords in plain sentences. Four tooltips fit the
# window; seven don't (a column taller than the window has nowhere to go).
const SAMPLER_TEXT: String = (
		"Before each exchange, +3 [kw=armor]armor[/kw]. [kw=smash]Smash[/kw], [kw=slip]Slip[/kw]"
		+ " and [kw=steadfast]Steadfast[/kw]."
)

# A run seed whose first offered heirloom's column is taller than the room under or over its card
# at 1280x720 and 1920x1080 (tests/ui/campaign/starting_tags_cases.gd found it).
const OFFER_SEED: int = 2


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the rework keyword shots need the map (screen %d)" % [router_screen()])
		return true
	var layer: CanvasLayer = CanvasLayer.new()
	tree.root.add_child(layer)
	var backdrop: PanelContainer = PanelContainer.new()
	backdrop.theme_type_variation = &"FloatingPanel"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(backdrop)
	var center: CenterContainer = CenterContainer.new()
	backdrop.add_child(center)
	var sampler: ItemOfferCard = ITEM_CARD_SCENE.instantiate()
	center.add_child(sampler)
	sampler.show_item(_sampler(), "rework_keyword_sampler")
	await frames(SETTLE_FRAMES)
	sampler.grab_focus()
	await frames(SETTLE_FRAMES)
	await capture("rework_keywords_pad_focus")
	sampler.release_focus()
	center.queue_free()
	await frames(SETTLE_FRAMES)

	var offer: CampaignSession = _new_solo(OFFER_SEED)
	if offer == null:
		fail("the seeded run for the offer couldn't be built")
	else:
		var view: StartingOfferView = OFFER_SCENE.instantiate()
		backdrop.add_child(view)
		view.open(offer, 0, EffectCatalog.index())
		await frames(SETTLE_FRAMES)
		var cards: Array[Button] = view.get_cards()
		if cards.is_empty():
			fail("the seeded offer shows no card")
		else:
			cards[0].grab_focus()
			await frames(SETTLE_FRAMES)
			await capture("rework_keywords_offer_fallback")
			cards[0].release_focus()
		offer.close()
	layer.queue_free()
	await frames(SETTLE_FRAMES)
	return true


# The sampler item: one effect whose written text is SAMPLER_TEXT.
func _sampler() -> ItemDefinition:
	var effect: EffectDefinition = EffectDefinition.new()
	effect.id = "rework_keyword_sampler"
	effect.written_text = SAMPLER_TEXT
	var item: ConsumableDefinition = ConsumableDefinition.new()
	item.id = "rework_keyword_sampler"
	item.display_name = "Rework Keywords"
	item.effects = [effect]
	return item


# A new solo run on run_seed with its starting offer pending, as the tags case builds one; null
# when it can't be built.
func _new_solo(run_seed: int) -> CampaignSession:
	var made: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, run_seed, PackedInt32Array([0])
	)
	var factions: Dictionary[int, String] = {0: FACTION}
	var start: RunStart = RunStart.build(
			load(RULES_PATH) as CampaignMapRules,
			made.rng.stream(RngKey.new(RngKey.RngPurpose.MAP_GENERATION)),
			EffectCatalog.index(),
			factions,
			made.ids,
			made.starting_offer_streams()
	)
	if start.run == null:
		made.close()
		return null
	made.run = start.run
	return made
