# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     shop_board_cases.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The Armory and Guildhall as their boards draw them, for the ui/campaign suite, on a real solo
## run through the real SaveService and CampaignService, at 1280×720 in a [ScreenHost]: each
## screen under the host's one run bar and one hint bar, with none of its own; Compare changing
## the unit compared by pad (X), keys (C) and mouse (a chip), focus kept; the 44-unit art slot,
## its placeholder mark and the pane's rarity frame; [DashedBorder] on an empty slot, a refused
## place and [GearSlotButton]'s outline; each Guildhall recruit's trait line the game's own text;
## and the Guildhall's hand-over rows in the restyled [HandOverRow].[br]
## Writes save files, so it runs only with a test user folder; it deletes user://saves/ before
## and after. It never names an autoload: they are reached as nodes.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const Fixture = preload("res://tests/campaign/node_fixture.gd")

const ARMORY_SCENE: String = "res://ui/campaign/armory_screen.tscn"
const GUILDHALL_SCENE: String = "res://ui/campaign/guildhall_screen.tscn"
const STOCK_CARD_SCENE: PackedScene = preload("res://ui/campaign/stock_card.tscn")
const ART_SLOT_SCENE: PackedScene = preload("res://ui/campaign/item_art_slot.tscn")
const GEAR_SLOT_SCENE: PackedScene = preload("res://ui/campaign/gear_slot_button.tscn")

# The save file the cases write, in the test user folder only; the walk uses 1.
const SAVE_NUMBER: int = 3
const RUN_SEED: int = 0xB0A2

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

# Gold a staged seat holds, enough for anything stocked. Units: gold.
const RICH: int = 1000

# The stock cards' art slot and the pane's, as the boards draw them. Units: base units.
const CARD_ART: Vector2 = Vector2(44.0, 44.0)
const PANE_ART: Vector2 = Vector2(76.0, 76.0)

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
	_test_slots()
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	if _new_run() != null:
		_test_armory_host_and_compare()
		_test_guildhall()
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


# The art slot, its placeholder and its empty state, and the gear slot's dashed outline, alone.
func _test_slots() -> void:
	var card: StockCard = STOCK_CARD_SCENE.instantiate()
	_root.add_child(card)
	card.show_entry(0, "Item", "", "40 gold", null, "", "Common weapon · axe")
	var slot: ItemArtSlot = card.get_art_slot()
	var placeholder: bool = slot.is_placeholder() and slot.get_art() == null
	var texture: PlaceholderTexture2D = PlaceholderTexture2D.new()
	card.show_entry(0, "Item", "", "40 gold", texture, "", "Common weapon · axe")
	_check.call("art slot: a card's is 44 units; no art shows the placeholder mark, art shows it", (
			slot.custom_minimum_size == CARD_ART and placeholder
			and not slot.is_placeholder() and card.get_entry_icon() == texture
			and not slot.get_dashed_border().visible
	), str(slot.custom_minimum_size))
	card.free()
	var empty: ItemArtSlot = ART_SLOT_SCENE.instantiate()
	_root.add_child(empty)
	empty.show_empty()
	var dashed: bool = empty.get_dashed_border().visible
	empty.show_art(null)
	_check.call("art slot: an empty slot is dashed (DashedBorder); an item's isn't", (
			dashed and empty.get_state() == ItemArtSlot.State.ITEM
			and not empty.get_dashed_border().visible
	))
	empty.free()
	var gear: GearSlotButton = GEAR_SLOT_SCENE.instantiate()
	_root.add_child(gear)
	gear.set_target(GearSlotButton.Target.CAN_GO)
	var can_go: bool = gear.get_dashed_border().visible
	gear.set_target(GearSlotButton.Target.ORIGIN)
	var origin: bool = gear.get_dashed_border().visible
	gear.set_target(GearSlotButton.Target.NONE)
	_check.call("gear slot: a slot it can go to is dashed (DashedBorder); the origin isn't", (
			can_go and not origin and not gear.get_dashed_border().visible
	), "can go %s, origin %s" % [can_go, origin])
	gear.free()


func _test_armory_host_and_compare() -> void:
	var session: CampaignSession = _at(CampaignGraph.NodeType.ARMORY)
	var equipment: ItemDefinition = _first_of(EffectCatalog.Kind.EQUIPMENT)
	var stock: ArmoryStock = ArmoryStock.new()
	stock.entries.append(ArmoryStock.Entry.new(
			ArmoryStock.CATEGORY_EQUIPMENT, equipment.id,
			session.ids.next_item_id(equipment.id), false
	))
	stock.store(session.run)
	var screen: Control = _add(ARMORY_SCENE)
	_check_hosted("armory", screen, "Armory")
	var view: StockView = screen.call(&"get_stock_view")
	var panel: PurchasePanel = screen.call(&"get_purchase_panel")
	var card: StockCard = view.card_for(0)
	card.grab_focus()
	var chips: Array[CompareUnitChip] = panel.get_chips()
	_check.call("armory: focus fills the pane, its art 76 units in the rarity's frame", (
			panel.get_entry_index() == 0 and not panel.is_buying()
			and panel.get_art_slot().custom_minimum_size == PANE_ART
			and panel.get_art_slot().frame_token == ItemArtSlot.rarity_token(equipment.rarity)
			and chips.size() == session.run.seat_run(0).army.size()
			and chips[0].is_chosen()
	), "%d chips" % [chips.size()])
	var hints: ScreenHints = screen.get_node(^"%ScreenHints")
	_check.call("armory: the stock's hints name Compare and Heirlooms (R3)", (
			hints.actions[&"STOCK"].has("compare_item")
			and hints.actions[&"STOCK"].has("open_heirlooms")
			and (screen.get(&"hint_labels") as Dictionary).get("compare_item", "") == "Compare"
	))
	if chips.size() < 3:
		_check.call("armory: the army has three units to compare on", false, str(chips.size()))
		_remove(screen)
		_leave_node()
		return
	_press_pad(JOY_BUTTON_X)
	_check.call("armory (pad): X compares on the next unit; focus stays on the card", (
			panel.get_compared_unit() == chips[1].unit_id and chips[1].is_chosen()
			and not chips[0].is_chosen() and card.has_focus()
	), panel.get_compared_unit())
	_press_key(KEY_C)
	_check.call("armory (keys): C compares on the next unit", (
			panel.get_compared_unit() == chips[2].unit_id and chips[2].is_chosen()
	), panel.get_compared_unit())
	_click(chips[0])
	_check.call("armory (mouse): a click on a chip compares on its unit; focus stays put", (
			panel.get_compared_unit() == chips[0].unit_id and chips[0].is_chosen()
			and card.has_focus()
	), panel.get_compared_unit())
	_press_pad(JOY_BUTTON_A)
	var first: Button = panel.get_choice_buttons()[0] if panel.is_buying() else null
	_press_pad(JOY_BUTTON_X)
	var deals: Array[Button] = panel.get_choice_buttons()
	_check.call("armory (pad): buying, X compares on the next unit, its first deal focused", (
			first != null and panel.get_compared_unit() == chips[1].unit_id
			and not deals.is_empty() and deals[0].has_focus()
	), panel.get_compared_unit())
	_press_pad(JOY_BUTTON_B)
	_remove(screen)
	_leave_node()


func _test_guildhall() -> void:
	var session: CampaignSession = _at(CampaignGraph.NodeType.GUILDHALL)
	var seat_run: SeatRun = session.run.seat_run(0)
	var screen: Control = _add(GUILDHALL_SCENE)
	_check_hosted("guildhall", screen, "Guildhall")
	var view: GuildhallStockView = screen.call(&"get_stock_view")
	var stock: GuildhallStock = GuildhallStock.pending(session.run)
	var wrong: PackedStringArray = []
	var with_trait: int = 0
	var first: int = -1
	for index: int in stock.indexes_of(GuildhallStock.CATEGORY_RECRUIT):
		var card: GuildhallRecruitCard = view.card_for(index) as GuildhallRecruitCard
		var offer: RecruitOffer = Guildhall.recruit_for(session.run, 0, index, _catalog)
		if card == null or offer == null:
			wrong.append("entry %d has no recruit card" % [index])
			continue
		if first < 0:
			first = index
		var expected: String = _trait_text(offer.unit)
		with_trait += 0 if expected.is_empty() else 1
		if card.get_trait_text() != expected:
			wrong.append("%s: '%s', not '%s'" % [card.unit_title, card.get_trait_text(), expected])
	_check.call("guildhall: each recruit's trait line is the game's own text for its trait", (
			wrong.is_empty() and with_trait > 0
	), "; ".join(wrong))
	var leaving: UnitInstance = seat_run.army[1]
	Fixture.give_weapon(seat_run, leaving, leaving.default_weapon(_catalog).id, session.ids)
	var panel: GuildhallPanel = screen.call(&"get_panel")
	if first >= 0:
		_click(view.card_for(first))
	var replace: Button = _starting(panel.get_choice_buttons(), "Replace")
	if replace != null:
		_click(replace)
	var rows: Array[HandOverRow] = panel.get_rows()
	var weapon: ItemDefinition = _catalog.item(seat_run.items[leaving.weapon_id].definition_id)
	_check.call("guildhall: the hand-over rows are HandOverRows in the row look, art and kind", (
			not rows.is_empty() and rows[0].theme_type_variation == &"RowPanel"
			and rows[0].get_art_slot().get_state() == ItemArtSlot.State.ITEM
			and rows[0].get_text().contains(HandOverRow.kind_text(weapon))
	), rows[0].get_text() if not rows.is_empty() else "no rows")
	panel.step_back()
	panel.step_back()
	_remove(screen)
	_leave_node()


# The screen sits under its host's one run bar, titled title, and its one hint bar, with no run
# header, heirloom bar or hint bar of its own.
func _check_hosted(tag: String, screen: Control, title: String) -> void:
	var host: ScreenHost = HostedScreen.host_of(screen)
	var bar: RunBar = HostedScreen.run_bar_of(screen)
	var own: int = (
			screen.find_children("*", "RunHeader", true, false).size()
			+ screen.find_children("*", "ControlHintBar", true, false).size()
			+ screen.find_children("*", "HeirloomBar", true, false).size()
	)
	_check.call("%s: in the host, one run bar titled %s and one hint bar; none of its own" % [
		tag, title,
	], (
			host != null and bar != null and bar.get_texts()[0] == title
			and host.find_children("*", "RunBar", true, false).size() == 1
			and host.find_children("*", "ControlHintBar", true, false).size() == 1
			and HostedScreen.hint_bar_of(screen) != null and own == 0
	), "%s; %d of its own" % [bar.get_texts()[0] if bar != null else "no bar", own])


# The game's own text for unit's trait: each effect described, one per line; empty for none.
func _trait_text(unit: UnitInstance) -> String:
	var unit_type: UnitTypeDefinition = unit.definition(_catalog)
	if unit_type == null or unit_type.trait_name.is_empty():
		return ""
	var lines: PackedStringArray = []
	for effect: EffectDefinition in unit.trait_effects(unit_type):
		if effect != null:
			lines.append(effect.describe())
	return "\n".join(lines)


# A new solo run through SaveService, past its starting offer; null, checked, if none starts.
func _new_run() -> CampaignSession:
	var err: Error = _saves.call(&"start_new_solo_run", RUN_SEED)
	var session: CampaignSession = _session()
	_check.call("shop boards: a new solo run starts", err == OK and session != null, (
			error_string(err)
	))
	if session == null:
		return null
	session.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	return session


func _session() -> CampaignSession:
	return _service.get(&"session") as CampaignSession


# The run inside its first node of type, with plenty of gold.
func _at(type: CampaignGraph.NodeType) -> CampaignSession:
	var session: CampaignSession = _session()
	Fixture.enter(session.run, type)
	session.run.seat_run(0).gold = RICH
	return session


# Leaves the node the run is in, as the screen's Leave would.
func _leave_node() -> void:
	var left: CampaignBatch = _service.call(&"submit_command", LeaveNodeCommand.new(0))
	if left == null or left.is_rejected():
		_check.call("shop boards: the node is left", false, (
				left.rejected_reason if left != null else ""
		))


# The first Common item of kind.
func _first_of(kind: EffectCatalog.Kind) -> ItemDefinition:
	var kinds: Array[EffectCatalog.Kind] = [kind]
	for definition: ItemDefinition in ItemPools.items_of(_catalog, kinds):
		if definition.rarity == ItemDefinition.Rarity.COMMON:
			return definition
	return null


func _starting(buttons: Array[Button], prefix: String) -> Button:
	for button: Button in buttons:
		if button.text.begins_with(prefix) and not button.disabled:
			return button
	return null


# scene in a ScreenHost in the root at SCREEN_SIZE, laid out.
func _add(path: String) -> Control:
	var screen: Control = HostedScreen.add(_root, path, SCREEN_SIZE)
	_lay_out(HostedScreen.host_of(screen))
	return screen


func _remove(screen: Control) -> void:
	HostedScreen.remove(screen)


# Sorts the containers twice, parents first, as a frame's deferred sort would.
func _lay_out(top: Control) -> void:
	for _pass: int in 2:
		for node: Node in top.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)


# A left click at the middle of control, its screen laid out first.
func _click(control: Control) -> void:
	var top: Control = control
	while top.get_parent_control() != null:
		top = top.get_parent_control()
	_lay_out(top)
	var point: Vector2 = control.get_global_rect().get_center()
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
