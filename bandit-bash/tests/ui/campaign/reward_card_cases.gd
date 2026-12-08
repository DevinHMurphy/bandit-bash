# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     reward_card_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## RewardCard and the item pick's row at 1280×720, over armies built in memory from the real
## catalog. Each kind: a weapon (its slot pill, numbers and wielders, at 270 × 360), one no unit
## can wield, equipment (its slot), a trinket and a consumable (the Pouch, the placeholder art), an
## heirloom of a loot tier and of the shop tier (the line names the tier, no foot), a recruit (its
## stat block, weapon and trait rows, the army's room, then a full army); the shared rarity look
## (RarityStyle) of each rarity, of Basic (its type alone, no band) and Unique (Common's look,
## written out), of each heirloom tier, and a recruit's plain one; the longest Pouch item and a
## recruit fitting the card. Then the item pick: its title and line, three
## cards and Skip, picked and skipped by keyboard, pad and mouse (a click on an icon picks).

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const CARD_SCENE: PackedScene = preload("res://ui/campaign/reward_card.tscn")
const PANEL_SCENE: PackedScene = preload("res://ui/campaign/item_pick_panel.tscn")

const MERCENARY: String = "mercenary"
const IRON_SHIELD: String = "iron_shield"
const BAND_OF_FORTUNE: String = "band_of_fortune"
const BRAWN_PRAWN: String = "brawn_prawn"
const WAR_LEDGER: String = "war_ledger"
const MERCHANTS_LEDGER: String = "merchants_ledger"
const ARMING_SWORD: String = "arming_sword"
const HEADSMANS_AXE: String = "headsmans_axe"

# The card's size on the boards.
const CARD_SIZE: Vector2 = Vector2(270.0, 360.0)

# The layout every case runs at: the project's base viewport.
const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

# Layout passes before a size is read; see _settle().
const LAYOUT_PASSES: int = 4

# Slack for sizes compared after layout, in base units.
const TOLERANCE: float = 0.5

var _check: Callable
var _root: Window = null
var _catalog: EffectCatalog.Index = null
var _ids: InstanceIdAllocator = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the cards are added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


func run() -> void:
	_catalog = EffectCatalog.index()
	var sword: WeaponDefinition = _weapon_of("sword")
	var bow: WeaponDefinition = _weapon_of("bow")
	_ok("reward card: the catalog, a sword and a bow load", (
			_catalog != null and sword != null and bow != null
	))
	if _catalog == null or sword == null or bow == null:
		return
	_test_weapon(sword)
	_test_no_wielder(bow)
	_test_equipment()
	_test_pouch_items()
	_test_rarity_looks(sword)
	_test_basic_and_unique()
	_test_heirlooms()
	_test_heirloom_tiers()
	_test_recruit()
	_test_fits()
	_test_pick_row(sword)
	_test_pick_by_keys(sword)
	_test_pick_by_pad(sword)
	_test_pick_by_mouse(sword)


func _test_weapon(sword: WeaponDefinition) -> void:
	var seat_run: SeatRun = _army([["drengr", false], ["thief", true], ["archer", false]])
	var card: RewardCard = _card()
	card.show_item(sword, sword.id, seat_run, _catalog, _ids)
	_settle(card)
	var lines: PackedStringArray = card.get_lines()
	var reach: String = (
			str(sword.range_min) if sword.range_min >= sword.range_max
			else "%d–%d" % [sword.range_min, sword.range_max]
	)
	var expected: PackedStringArray = [
		sword.display_name, RarityStyle.line_text(sword.rarity, RewardCard.kind_of(sword)),
		"Weapon slot",
		"Dmg %d" % [sword.damage], "Hit %d" % [sword.hit], "Crit %d" % [sword.crit],
		"Rng %s" % [reach],
	]
	expected.append_array(sword.describe())
	expected.append("Can wield it: Ana 1, Ana 2")
	_ok("weapon: name, line, slot pill, its numbers, effects, then who can wield it", (
			lines == expected
	), " | ".join(lines))
	_ok("weapon: the card is 270 × 360, its art drawn, its wielders' icons at the foot", (
			card.size.is_equal_approx(CARD_SIZE) and not card.get_art_slot().is_placeholder()
			and card.get_usable_by().visible
			and card.get_usable_by().get_icon_names() == PackedStringArray(["Ana 1", "Ana 2"])
	), "%s; %s" % [card.size, card.get_usable_by().get_icon_names()])
	card.grab_focus()
	_ok("weapon: focus lists its wielders' names", card.get_usable_by().get_tip().visible)
	_free(card)


func _test_no_wielder(bow: WeaponDefinition) -> void:
	var card: RewardCard = _card()
	card.show_item(bow, bow.id, _army([["drengr", false]]), _catalog, _ids)
	_ok("weapon: a bow no unit can wield says so at its foot, with no icons", (
			card.get_foot_text() == "Can wield it: No unit can wield it"
			and not card.get_usable_by().visible
	), card.get_foot_text())
	_free(card)


func _test_equipment() -> void:
	var shield: ItemDefinition = _catalog.item(IRON_SHIELD)
	var card: RewardCard = _card()
	card.show_item(shield, IRON_SHIELD, _army([["drengr", false]]), _catalog, _ids)
	var expected: PackedStringArray = [
		shield.display_name, RarityStyle.line_text(shield.rarity, RewardCard.kind_of(shield)),
	]
	expected.append_array(shield.describe())
	expected.append("Equipment")
	_ok("equipment: no slot pill or numbers; its effects, then the Equipment slot at its foot", (
			card.get_lines() == expected and card.get_slot_pill_text().is_empty()
			and card.get_number_cells().is_empty() and not card.get_art_slot().is_placeholder()
	), " | ".join(card.get_lines()))
	_free(card)


func _test_pouch_items() -> void:
	for item_id: String in [BAND_OF_FORTUNE, BRAWN_PRAWN]:
		var item: ItemDefinition = _catalog.item(item_id)
		var card: RewardCard = _card()
		card.show_item(item, item_id, _army([["drengr", false]]), _catalog, _ids)
		var effects: bool = true
		for line: String in item.describe():
			effects = effects and card.get_lines().has(line)
		_ok("pouch: %s goes in the Pouch, the placeholder mark for its art, the game's text" % [
			item_id,
		], (
				card.get_foot_text() == "Pouch" and card.get_art_slot().is_placeholder()
				and effects and item.icon != null
		), " | ".join(card.get_lines()))
		_free(card)


# Common, Uncommon and Rare items: the band, art frame and line in the rarity's look and colour.
func _test_rarity_looks(sword: WeaponDefinition) -> void:
	var shown: PackedStringArray = []
	var right: bool = true
	for item_id: String in [sword.id, ARMING_SWORD, HEADSMANS_AXE]:
		var item: ItemDefinition = _catalog.item(item_id)
		var card: RewardCard = _card()
		card.show_item(item, item_id, null, _catalog, _ids)
		var look: RarityStyle.Look = RarityStyle.look_of(item.rarity)
		var line: Label = _line_label(card)
		shown.append("%s: %s (%s)" % [item_id, card.get_line_text(), line.theme_type_variation])
		right = right and (
				card.get_look() == look and card.get_card_frame().look == look
				and card.get_art_slot().look == look and not card.get_art_slot().is_rounded
				and card.get_line_text() == RarityStyle.line_text(item.rarity, RewardCard.kind_of(item))
				and line.theme_type_variation == RarityStyle.line_type(look)
		)
		_free(card)
	_ok("rarity: Common, Uncommon and Rare each take their band, frame and coloured line", (
			right and shown.size() == 3
	), " | ".join(shown))


# A Basic item shows its type alone with no band; a Unique one takes Common's look, written out.
func _test_basic_and_unique() -> void:
	var basic: ItemDefinition = _first_of_rarity(ItemDefinition.Rarity.BASIC)
	var unique: ItemDefinition = _first_of_rarity(ItemDefinition.Rarity.UNIQUE)
	_ok("rarity: the catalog has a Basic and a Unique item", basic != null and unique != null)
	if basic == null or unique == null:
		return
	var card: RewardCard = _card()
	card.show_item(basic, basic.id, null, _catalog, _ids)
	_ok("basic: %s shows its type alone, muted, with no band, gem or glow" % [basic.id], (
			card.get_line_text() == RewardCard.kind_of(basic).capitalize()
			and card.get_look() == RarityStyle.Look.NONE
			and not RarityStyle.has_band(card.get_card_frame().look)
			and _line_label(card).theme_type_variation == &"MutedLabel"
	), card.get_line_text())
	card.show_item(unique, unique.id, null, _catalog, _ids)
	_ok("unique: %s takes Common's look with \"Unique\" written" % [unique.id], (
			card.get_line_text() == "Unique · %s" % [RewardCard.kind_of(unique)]
			and card.get_look() == RarityStyle.Look.COMMON
			and _line_label(card).theme_type_variation == &"RarityLineCommon"
	), card.get_line_text())
	_free(card)


func _test_heirlooms() -> void:
	for heirloom_id: String in [WAR_LEDGER, MERCHANTS_LEDGER]:
		var heirloom: HeirloomDefinition = _catalog.heirloom(heirloom_id)
		var card: RewardCard = _card()
		card.show_heirloom(heirloom, heirloom_id)
		var expected: PackedStringArray = [
			heirloom.display_name, "%s · heirloom" % [heirloom.tier.capitalize()],
		]
		expected.append_array(heirloom.describe())
		_ok("heirloom: %s's line names its tier, its effects follow, no foot" % [heirloom_id], (
				card.get_lines() == expected and card.get_foot_text().is_empty()
				and card.get_kind() == RewardCard.Kind.HEIRLOOM
		), " | ".join(card.get_lines()))
		_free(card)


# One heirloom of each tier: the loot tiers in their colours, shop, starting and commander plain.
func _test_heirloom_tiers() -> void:
	var by_tier: Dictionary[String, HeirloomDefinition] = {}
	for resource: Resource in _catalog.all_of(EffectCatalog.Kind.HEIRLOOM):
		var heirloom: HeirloomDefinition = resource as HeirloomDefinition
		if heirloom != null and not heirloom is CurseDefinition:
			if not by_tier.has(heirloom.tier):
				by_tier[heirloom.tier] = heirloom
	var wrong: PackedStringArray = []
	var card: RewardCard = _card()
	for tier: String in by_tier:
		card.show_heirloom(by_tier[tier], by_tier[tier].id)
		var look: RarityStyle.Look = RarityStyle.heirloom_look(tier)
		if card.get_look() != look or card.get_art_slot().look != look:
			wrong.append("%s: %d" % [tier, card.get_look()])
	_free(card)
	var loot_tiers: bool = (
			RarityStyle.heirloom_look(ContentIds.HEIRLOOM_COMMON) == RarityStyle.Look.COMMON
			and RarityStyle.heirloom_look(ContentIds.HEIRLOOM_RARE) == RarityStyle.Look.RARE
			and RarityStyle.heirloom_look(ContentIds.HEIRLOOM_SHOP) == RarityStyle.Look.NEUTRAL
	)
	_ok("heirloom tiers: each of %d tiers takes its look; shop's is the plain one" % [
		by_tier.size(),
	], wrong.is_empty() and by_tier.size() >= 3 and loot_tiers, ", ".join(wrong))


func _test_recruit() -> void:
	var seat_run: SeatRun = _army([["drengr", false]])
	var offer: RecruitOffer = RecruitOffer.new()
	offer.unit = UnitInstance.new(_ids.next_unit_id("Recruit"), "thief")
	var card: RewardCard = _card()
	card.show_recruit(offer, seat_run, _catalog)
	_settle(card)
	var sheet: StatSheet = offer.unit.stats(_catalog)
	var cells: PackedStringArray = []
	for key: int in RewardCard.RECRUIT_STATS:
		cells.append("%s %d" % [RewardCard.RECRUIT_STATS[key], sheet.get_int(key)])
	var limit: int = RunOperations.max_army_size(seat_run, _catalog)
	var thief: UnitTypeDefinition = offer.unit.definition(_catalog)
	_ok("recruit: the stat block in Unit detail's order, two rows of four", (
			card.get_number_cells() == cells
	), " | ".join(card.get_number_cells()))
	var lines: PackedStringArray = card.get_lines()
	_ok("recruit: its name, level, the weapon it brings, its trait, the army's room", (
			lines[0] == RecruitOfferCard.title_of(offer.unit, _catalog)
			and lines[1] == "Unit · level 1"
			and lines.has(GuildhallModel.brought_weapon(offer, _catalog))
			and lines.has("Trait: %s" % [thief.trait_label(false)])
			and card.get_foot_text() == RewardCard.ARMY_ROOM_FORMAT % [1, limit]
			and not card.get_trait_tip().is_empty()
	), " | ".join(lines))
	while seat_run.army.size() < limit:
		seat_run.army.append(UnitInstance.new(_ids.next_unit_id("Filler"), "militia"))
	card.show_recruit(offer, seat_run, _catalog)
	_ok("recruit: a full army's foot says it is full and asks who leaves", (
			card.get_foot_text() == RewardCard.ARMY_FULL_TEXT
	), card.get_foot_text())
	_free(card)


# The longest Pouch item and a recruit fit 270 × 360: every visible label inside the card.
func _test_fits() -> void:
	var longest: ItemDefinition = _longest_pouch_item()
	var item_card: RewardCard = _card()
	item_card.show_item(longest, longest.id, _army([["drengr", false]]), _catalog, _ids)
	_settle(item_card)
	var offer: RecruitOffer = RecruitOffer.new()
	offer.unit = UnitInstance.new(_ids.next_unit_id("Recruit"), "battle_medic")
	var unit_card: RewardCard = _card()
	unit_card.show_recruit(offer, _army([["drengr", false]]), _catalog)
	_settle(unit_card)
	_ok("fit: the longest Pouch item and a recruit stay inside 270 × 360", (
			item_card.size.is_equal_approx(CARD_SIZE) and unit_card.size.is_equal_approx(CARD_SIZE)
			and _fits_inside(item_card) and _fits_inside(unit_card)
	), "%s, %s" % [item_card.size, unit_card.size])
	_free(item_card)
	_free(unit_card)


func _test_pick_row(sword: WeaponDefinition) -> void:
	var panel: ItemPickPanel = _panel([sword, sword, sword], _army([["drengr", false]]))
	var cards: Array[RewardCard] = panel.get_offer_cards()
	var row_fits: bool = cards.size() == 3
	for card: RewardCard in cards:
		row_fits = row_fits and card.size.is_equal_approx(CARD_SIZE)
	var skip: RewardSkipCard = panel.get_skip_button()
	_ok("item pick: titled Item pick, the game's line, three 270 × 360 cards and Skip", (
			panel.get_title() == "Item pick"
			and panel.get_detail() == ItemPickReward.SLOT_DETAILS[ItemPick.Slot.WEAPON]
			and row_fits and skip.visible and skip.get_note() == "Take nothing"
			and panel.size.x <= SCREEN_SIZE.x
	), "%s / %s; %d cards, %.0f wide" % [
		panel.get_title(), panel.get_detail(), cards.size(), panel.size.x,
	])
	_free(panel)


func _test_pick_by_keys(sword: WeaponDefinition) -> void:
	var panel: ItemPickPanel = _panel([sword, sword, sword], _army([["drengr", false]]))
	var chosen: Array[int] = []
	var skipped: Array[bool] = []
	panel.offer_chosen.connect(chosen.append)
	panel.skip_chosen.connect(func() -> void: skipped.append(true))
	panel.focus_first()
	_press_key(KEY_RIGHT)
	var moved: bool = panel.get_offer_cards()[1].has_focus() and panel.get_focused_index() == 1
	_press_key(KEY_ENTER)
	_press_key(KEY_RIGHT)
	_press_key(KEY_RIGHT)
	_press_key(KEY_ENTER)
	_ok("item pick keys: Right along the cards, Enter takes one; Right to Skip, Enter skips", (
			moved and chosen == [1] and skipped.size() == 1
	), "%s, %d skips" % [chosen, skipped.size()])
	_free(panel)


func _test_pick_by_pad(sword: WeaponDefinition) -> void:
	var panel: ItemPickPanel = _panel([sword, sword, sword], _army([["drengr", false]]))
	var chosen: Array[int] = []
	var skipped: Array[bool] = []
	panel.offer_chosen.connect(chosen.append)
	panel.skip_chosen.connect(func() -> void: skipped.append(true))
	panel.focus_first()
	_press_pad(JOY_BUTTON_DPAD_RIGHT)
	_press_pad(JOY_BUTTON_DPAD_RIGHT)
	_press_pad(JOY_BUTTON_A)
	_press_pad(JOY_BUTTON_DPAD_RIGHT)
	var on_skip: bool = panel.get_skip_button().has_focus()
	_press_pad(JOY_BUTTON_A)
	_ok("item pick pad: the d-pad along the cards, A takes the third; on to Skip, A skips", (
			chosen == [2] and on_skip and skipped.size() == 1
	), "%s, %d skips" % [chosen, skipped.size()])
	_free(panel)


func _test_pick_by_mouse(sword: WeaponDefinition) -> void:
	var seat_run: SeatRun = _army([["drengr", false], ["freewing", false]])
	var panel: ItemPickPanel = _panel([sword, sword, sword], seat_run)
	var chosen: Array[int] = []
	var skipped: Array[bool] = []
	panel.offer_chosen.connect(chosen.append)
	panel.skip_chosen.connect(func() -> void: skipped.append(true))
	var cards: Array[RewardCard] = panel.get_offer_cards()
	_click(cards[0].get_global_rect().get_center())
	var icons: Array[ItemUserIcon] = cards[2].get_usable_by().get_icons()
	if not icons.is_empty():
		_click(icons[0].get_global_rect().get_center())
	_click(panel.get_skip_button().get_global_rect().get_center())
	_ok("item pick mouse: a click on a card takes it, a click on its unit icon too; Skip skips", (
			chosen == [0, 2] and skipped.size() == 1
	), "%s, %d skips, %d icons" % [chosen, skipped.size(), icons.size()])
	_free(panel)


# --- Helpers -----------------------------------------------------------------------------------


# A seat run of the mercenaries whose living army is one unit per [type id, is upgraded] entry,
# in order, named "Ana 1", "Ana 2" and on by a fresh _ids; the first is the commander.
func _army(units: Array[Array]) -> SeatRun:
	_ids = InstanceIdAllocator.new()
	var seat_run: SeatRun = SeatRun.new(0)
	seat_run.faction_id = MERCENARY
	for index: int in units.size():
		var entry: Array = units[index]
		var unit: UnitInstance = UnitInstance.new(
				_ids.next_unit_id("Ana %d" % [index + 1]), entry[0] as String
		)
		unit.is_upgraded = entry[1] as bool
		seat_run.army.append(unit)
	seat_run.commander_id = seat_run.army[0].instance_id
	return seat_run


# A card in the root, at its top left.
func _card() -> RewardCard:
	var card: RewardCard = CARD_SCENE.instantiate()
	_root.add_child(card)
	card.position = Vector2.ZERO
	return card


# An open pick panel in the root offering definitions for seat_run, laid out.
func _panel(definitions: Array[ItemDefinition], seat_run: SeatRun) -> ItemPickPanel:
	var model: CombatResultsModel = CombatResultsModel.new()
	model.pick = ItemPick.new()
	for index: int in definitions.size():
		model.pick.offers.append(
				ItemPick.Offer.new(definitions[index].id, "item:pick%d" % [index])
		)
		model.offers.append(definitions[index])
	var panel: ItemPickPanel = PANEL_SCENE.instantiate()
	_root.add_child(panel)
	panel.position = Vector2.ZERO
	panel.show_pick(model, "", seat_run, _catalog, _ids)
	_settle(panel)
	return panel


func _free(control: Control) -> void:
	_root.remove_child(control)
	control.free()


# Lays out control as frames would, LAYOUT_PASSES times: control sized to its content, every
# container under it sorted, parents first, then every card fitted to its content.
func _settle(control: Control) -> void:
	var nodes: Array[Node] = [control]
	nodes.append_array(control.find_children("*", "", true, false))
	for pass_index: int in LAYOUT_PASSES + 1:
		control.size = control.get_combined_minimum_size()
		for node: Node in nodes:
			if node is Container and is_instance_valid(node):
				node.notification(Container.NOTIFICATION_SORT_CHILDREN)
		if pass_index == LAYOUT_PASSES:
			return
		# A resized label rewraps when drawn, and nothing draws here: asking its size rewraps it.
		for node: Node in nodes:
			if node is Label and is_instance_valid(node):
				(node as Label).get_minimum_size()
		for node: Node in nodes:
			if node is RewardCard and is_instance_valid(node):
				(node as RewardCard).fit_content()


# Whether every visible label of card lies inside it.
func _fits_inside(card: RewardCard) -> bool:
	var area: Rect2 = card.get_global_rect().grow(TOLERANCE)
	for label: Label in card.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and not area.encloses(label.get_global_rect()):
			return false
	return true


func _weapon_of(weapon_type: String) -> WeaponDefinition:
	if _catalog == null:
		return null
	for item: ItemDefinition in ItemPick.items_for(ItemPick.Slot.WEAPON, _catalog):
		var weapon: WeaponDefinition = item as WeaponDefinition
		if weapon != null and weapon.weapon_type == weapon_type:
			return weapon
	return null


# The Pouch item with the most effect text, for the fullest card.
func _longest_pouch_item() -> ItemDefinition:
	var longest: ItemDefinition = null
	for item: ItemDefinition in ItemPick.items_for(ItemPick.Slot.POUCH, _catalog):
		var length: int = "\n".join(item.describe()).length()
		if longest == null or length > "\n".join(longest.describe()).length():
			longest = item
	return longest


func _click(point: Vector2) -> void:
	for is_down: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.position = point
		click.global_position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = is_down
		_root.push_input(click, true)


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)


func _press_pad(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = is_down
		_root.push_input(event, true)


# The label under the card's name.
func _line_label(card: RewardCard) -> Label:
	return card.find_child("Line", true, false) as Label


# The first item of rarity in the catalog, by id; null for none.
func _first_of_rarity(rarity: ItemDefinition.Rarity) -> ItemDefinition:
	var ids: PackedStringArray = _catalog.ids()
	ids.sort()
	for id: String in ids:
		var item: ItemDefinition = _catalog.definition(id) as ItemDefinition
		if item != null and item.rarity == rarity:
			return item
	return null


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)
