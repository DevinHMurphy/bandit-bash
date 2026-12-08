# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     default_weapon_screen_cases.gd
# Author:
# Created:  December 2, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The default weapon on campaign screens for tests/ui/campaign/run_all.gd, on a real solo run
## through the real SaveService and CampaignService, at 1280×720, each surface by keys, mouse and
## pad: a Camp's re-gear rows (the default greyed and tagged, its tooltip on focus and hover, the
## ARMY hints, picking it up refused with Regear's note, a weapon covering it and moved out
## revealing it, a Basic weapon refused in the Pouch), the map's view-only rows, the Armory (the
## covering line, the compare headed by the default, one Buy), placement (the covering line, no
## displaced step), the recruit card and the Guildhall header (the hand-over skipped with nothing
## carried), and legacy Basic items still shown as items. No price or scrap line for a default.
## Writes save files, so it runs only with a test user folder; it deletes user://saves/ before
## and after. It never names an autoload: they are reached as nodes.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const Fixture = preload("res://tests/campaign/node_fixture.gd")

const CAMP_SCENE: String = "res://ui/campaign/camp_screen.tscn"
const ARMORY_SCENE: String = "res://ui/campaign/armory_screen.tscn"
const GUILDHALL_SCENE: String = "res://ui/campaign/guildhall_screen.tscn"
const ARMY_SCENE: String = "res://ui/campaign/army_view.tscn"
const PLACEMENT_SCENE: String = "res://ui/campaign/placement_panel.tscn"
const RECRUIT_CARD_SCENE: String = "res://ui/campaign/recruit_offer_card.tscn"

# The save file the cases write, in the test user folder only; the walk uses 1.
const SAVE_NUMBER: int = 3
const RUN_SEED: int = 0xDEF4

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

# Gold a staged seat holds, enough for anything stocked. Units: gold.
const RICH: int = 1000

# The recruit type staged into the Guildhall's stock; its default is a Simple Sword.
const RECRUIT_TYPE: String = "sellsword"

# Regear's refusal of a default (Regear.move_problem), as the army view shows it.
const PICK_UP_REFUSAL: String = (
		"Can't pick it up: a default weapon is no item, so it can't be moved."
)

var _check: Callable
var _root: Window = null
var _saves: Node = null
var _service: Node = null
var _catalog: EffectCatalog.Index = null
var _placed: Array[ItemPlacement] = []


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
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	if _new_run() != null:
		_test_regear_by_key()
		_test_regear_by_mouse()
		_test_regear_by_pad()
		_test_cover_and_reveal()
		_test_pouch_refused()
		_test_view_only()
		_test_legacy_item()
		_test_armory_by_key()
		_test_armory_by_mouse()
		_test_armory_by_pad()
		_test_placement()
		_test_recruit_card()
		_test_guildhall()
		_test_guildhall_legacy()
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


func _test_regear_by_key() -> void:
	var camp: Control = _open_camp()
	var army: ArmyView = _open_army(camp, "key")
	var row: UnitGearRow = army.get_rows()[0]
	var slot: GearSlotButton = row.get_slot_button(Loadout.Slot.WEAPON)
	var entry: DefaultWeaponEntry = row.get_default_entry()
	var unit: UnitInstance = _session().run.seat_run(0).army[0]
	var hints: ScreenHints = camp.get_node(^"%ScreenHints")
	_check.call("re-gear (keys): an empty Weapon slot shows the default, greyed and tagged", (
			row.is_showing_default() and slot.get_default_entry().visible
			and entry.get_weapon_name() == unit.default_weapon(_catalog).display_name
			and entry.is_greyed() and entry.is_tag_shown()
	), entry.get_text())
	var tip: GameTooltip = entry.get_tip()
	var texts: String = "\n".join(tip.get_texts())
	_check.call("re-gear (keys): focus on it shows its tooltip, tagged; no price or scrap line", (
			slot.has_focus() and tip.visible and tip.is_default_tag_shown()
			and texts.contains(DefaultWeaponEntry.TIP_TEXT)
			and _has_no_price(texts)
	), texts)
	_check.call("re-gear (keys): the hints are the ARMY context's while focus is on a default", (
			hints.context == &"ARMY" and hints.get_live_actions().has(&"ui_accept")
	), str(hints.context))
	_press_key(KEY_ENTER)
	_check.call("re-gear (keys): Enter on the default is refused with Regear's note", (
			army.get_carrying().is_empty() and army.get_status_text() == PICK_UP_REFUSAL
	), army.get_status_text())
	_remove(camp)


func _test_regear_by_mouse() -> void:
	var camp: Control = _open_camp()
	var army: ArmyView = _open_army(camp, "mouse")
	var row: UnitGearRow = army.get_rows()[0]
	var slot: GearSlotButton = row.get_slot_button(Loadout.Slot.WEAPON)
	var tip: GameTooltip = row.get_default_entry().get_tip()
	army.get_close_button().grab_focus()
	_point_at(slot)
	var pointed: bool = tip.visible
	_point_at(army.get_close_button())
	var left: bool = not tip.visible
	_click(slot)
	_check.call("re-gear (mouse): pointing shows the tooltip, leaving hides it; a click refused", (
			pointed and left and army.get_carrying().is_empty()
			and army.get_status_text() == PICK_UP_REFUSAL
	), "pointed %s, left %s; %s" % [pointed, left, army.get_status_text()])
	_remove(camp)


func _test_regear_by_pad() -> void:
	var camp: Control = _open_camp()
	var army: ArmyView = _open_army(camp, "pad")
	var row: UnitGearRow = army.get_rows()[0]
	var focused: bool = row.get_slot_button(Loadout.Slot.WEAPON).has_focus()
	var tip_shown: bool = row.get_default_entry().get_tip().visible
	_press_pad(JOY_BUTTON_A)
	_check.call("re-gear (pad): the default takes focus with its tooltip; A is refused", (
			focused and tip_shown and army.get_carrying().is_empty()
			and army.get_status_text() == PICK_UP_REFUSAL
	), army.get_status_text())
	_press_pad(JOY_BUTTON_B)
	_check.call("re-gear (pad): B closes the view, no pause menu", (
			not army.visible and not _root.get_tree().paused
	))
	_remove(camp)


func _test_cover_and_reveal() -> void:
	var session: CampaignSession = _session()
	var seat_run: SeatRun = session.run.seat_run(0)
	var unit: UnitInstance = seat_run.army[0]
	var weapon: WeaponDefinition = _wieldable(unit)
	var item_id: String = Fixture.add_to_convoy(seat_run, weapon.id, session.ids)
	var camp: Control = _open_camp()
	var army: ArmyView = _open_army(camp, "key")
	_convoy_button(army, 0).grab_focus()
	_press_key(KEY_ENTER)
	var carrying: String = army.get_carrying()
	army.get_rows()[0].get_slot_button(Loadout.Slot.WEAPON).grab_focus()
	_press_key(KEY_ENTER)
	var row: UnitGearRow = army.get_rows()[0]
	_check.call("cover (keys): a weapon put on the default covers it; nothing goes back", (
			carrying == item_id and unit.weapon_id == item_id
			and not row.is_showing_default()
			and _weapon_text(row).contains(weapon.display_name)
			and not seat_run.convoy.has(item_id)
	), "%s; %s" % [army.get_status_text(), _weapon_text(row)])
	_click(row.get_slot_button(Loadout.Slot.WEAPON))
	_click(army.get_convoy_panel().get_to_convoy_button())
	row = army.get_rows()[0]
	_check.call("reveal (mouse): the weapon moved to the convoy shows the default again", (
			unit.weapon_id.is_empty() and seat_run.convoy.has(item_id)
			and row.is_showing_default() and row.get_default_entry().is_tag_shown()
	), army.get_status_text())
	seat_run.convoy.erase(item_id)
	seat_run.items.erase(item_id)
	_remove(camp)


func _test_pouch_refused() -> void:
	var session: CampaignSession = _session()
	var seat_run: SeatRun = session.run.seat_run(0)
	var unit: UnitInstance = seat_run.army[0]
	var basic: WeaponDefinition = unit.default_weapon(_catalog)
	# A real Basic item, as an old save holds it.
	var item_id: String = Fixture.add_to_convoy(seat_run, basic.id, session.ids)
	var camp: Control = _open_camp()
	var army: ArmyView = _open_army(camp, "pad")
	_convoy_button(army, 0).grab_focus()
	_press_pad(JOY_BUTTON_A)
	army.get_rows()[0].get_slot_button(Loadout.Slot.POUCH).grab_focus()
	_press_pad(JOY_BUTTON_A)
	var refusal: String = Regear.fit_problem(unit, Loadout.Slot.POUCH, basic, _catalog)
	_check.call("pouch (pad): a Basic weapon offered for the Pouch gets the Pouch rule's refusal", (
			not refusal.is_empty() and unit.pouch_id.is_empty()
			and army.get_status_text() == "Can't move it there: %s." % [refusal]
	), army.get_status_text())
	seat_run.convoy.erase(item_id)
	seat_run.items.erase(item_id)
	_remove(camp)


func _test_view_only() -> void:
	var session: CampaignSession = _session()
	var army: ArmyView = _add(ARMY_SCENE) as ArmyView
	army.open(session, 0, ArmyView.Mode.VIEW)
	_lay_out(army)
	var row: UnitGearRow = army.get_rows()[0]
	var slot: GearSlotButton = row.get_slot_button(Loadout.Slot.WEAPON)
	slot.grab_focus()
	var tip_shown: bool = row.get_default_entry().get_tip().visible
	_press_key(KEY_ENTER)
	_check.call("view only: the default stays focusable for its tooltip; the rest are locked", (
			row.is_showing_default() and slot.focus_mode == Control.FOCUS_ALL and tip_shown
			and row.get_slot_button(Loadout.Slot.EQUIPMENT).disabled
			and army.get_status_text().is_empty()
	), army.get_status_text())
	_remove(army)


func _test_legacy_item() -> void:
	var session: CampaignSession = _session()
	var seat_run: SeatRun = session.run.seat_run(0)
	var unit: UnitInstance = seat_run.army[0]
	var basic: WeaponDefinition = unit.default_weapon(_catalog)
	var item_id: String = Fixture.give_weapon(seat_run, unit, basic.id, session.ids)
	var camp: Control = _open_camp()
	var army: ArmyView = _open_army(camp, "key")
	var row: UnitGearRow = army.get_rows()[0]
	var text: String = row.get_slot_button(Loadout.Slot.WEAPON).get_slot_text()
	_press_key(KEY_ENTER)
	_check.call("legacy: a real Basic weapon shows as an item, no tag, and can be picked up", (
			not row.is_showing_default() and text == "Weapon: %s" % [basic.display_name]
			and army.get_carrying() == item_id
	), text)
	_remove(camp)
	unit.weapon_id = ""
	seat_run.items.erase(item_id)


func _test_armory_by_key() -> void:
	var session: CampaignSession = _at(CampaignGraph.NodeType.ARMORY)
	var unit: UnitInstance = session.run.seat_run(0).army[0]
	var weapon: WeaponDefinition = _wieldable(unit)
	_stage_armory(session, weapon)
	var screen: Control = _add(ARMORY_SCENE)
	var panel: PurchasePanel = screen.call(&"get_purchase_panel")
	(screen.call(&"get_stock_view") as StockView).card_for(0).grab_focus()
	_press_key(KEY_ENTER)
	var onto: Button = _starting(panel.get_choice_buttons(), "Onto")
	var line: String = "" if onto == null else onto.text
	var covered: WeaponDefinition = unit.default_weapon(_catalog)
	_check.call("armory (keys): the unit's choice reads \"Onto X, covering its default Y\"", (
			line.ends_with(", covering its default %s" % [covered.display_name])
	), line)
	if onto != null:
		onto.grab_focus()
	_press_key(KEY_ENTER)
	var deal: Array[String] = _texts(panel.get_choice_buttons())
	_check.call("armory (keys): the compare is headed by the default, by its own numbers", (
			_compare_ok(panel.get_comparison(), covered, weapon)
	), str(panel.get_comparison().shown))
	_check.call("armory (keys): one Buy for N gold, no trade-in, convoy or scrap line", (
			deal.size() == 2 and deal[0].begins_with("Buy for ") and deal[1] == "Back"
	), str(deal))
	_focus_starting(panel.get_choice_buttons(), "Buy for")
	_press_key(KEY_ENTER)
	_check.call("armory (keys): Enter on Buy puts the weapon on the unit, covering its default", (
			not panel.visible and not unit.weapon_id.is_empty()
	), screen.call(&"get_status_text") as String)
	_remove(screen)
	_clear_weapon(session, unit)
	_leave_node()


func _test_armory_by_mouse() -> void:
	var session: CampaignSession = _at(CampaignGraph.NodeType.ARMORY)
	var unit: UnitInstance = session.run.seat_run(0).army[0]
	var weapon: WeaponDefinition = _wieldable(unit)
	_stage_armory(session, weapon)
	var screen: Control = _add(ARMORY_SCENE)
	var panel: PurchasePanel = screen.call(&"get_purchase_panel")
	_click((screen.call(&"get_stock_view") as StockView).card_for(0))
	var onto: Button = _starting(panel.get_choice_buttons(), "Onto")
	var covering: bool = onto != null and onto.text.contains("covering its default")
	if onto != null:
		_click(onto)
	var covered: WeaponDefinition = unit.default_weapon(_catalog)
	var compared: bool = _compare_ok(panel.get_comparison(), covered, weapon)
	var buy: Button = _starting(panel.get_choice_buttons(), "Buy for")
	if buy != null:
		_click(buy)
	_check.call("armory (mouse): clicks show the covering line and compare, and Buy buys", (
			covering and compared and buy != null and not panel.visible
			and not unit.weapon_id.is_empty()
	), str(panel.get_comparison().shown))
	_remove(screen)
	_clear_weapon(session, unit)
	_leave_node()


func _test_armory_by_pad() -> void:
	var session: CampaignSession = _at(CampaignGraph.NodeType.ARMORY)
	var unit: UnitInstance = session.run.seat_run(0).army[0]
	var weapon: WeaponDefinition = _wieldable(unit)
	_stage_armory(session, weapon)
	var screen: Control = _add(ARMORY_SCENE)
	var panel: PurchasePanel = screen.call(&"get_purchase_panel")
	(screen.call(&"get_stock_view") as StockView).card_for(0).grab_focus()
	_press_pad(JOY_BUTTON_A)
	_focus_starting(panel.get_choice_buttons(), "Onto")
	_press_pad(JOY_BUTTON_A)
	var deal: Array[String] = _texts(panel.get_choice_buttons())
	var buy_focused: bool = (
			not panel.get_choice_buttons().is_empty()
			and panel.get_choice_buttons()[0].has_focus()
	)
	_press_pad(JOY_BUTTON_A)
	_check.call("armory (pad): A, A shows one Buy, focused; A buys onto the default", (
			deal.size() == 2 and buy_focused and not panel.visible
			and not unit.weapon_id.is_empty()
	), str(deal))
	_remove(screen)
	_clear_weapon(session, unit)
	_leave_node()


func _test_placement() -> void:
	var session: CampaignSession = _session()
	var seat_run: SeatRun = session.run.seat_run(0)
	var unit: UnitInstance = seat_run.army[0]
	var weapon: WeaponDefinition = _wieldable(unit)
	var covered: String = unit.default_weapon(_catalog).display_name
	for device: String in ["key", "mouse", "pad"]:
		var panel: PlacementPanel = _add(PLACEMENT_SCENE) as PlacementPanel
		_placed.clear()
		panel.placement_chosen.connect(_on_placement_chosen)
		panel.open(seat_run, weapon, weapon.id, _catalog, session.ids)
		_lay_out(panel)
		var choices: Array[Button] = panel.get_choice_buttons()
		var line: String = choices[0].text if not choices.is_empty() else ""
		match device:
			"key":
				choices[0].grab_focus()
				_press_key(KEY_ENTER)
			"mouse":
				_click(choices[0])
			_:
				choices[0].grab_focus()
				_press_pad(JOY_BUTTON_A)
		_check.call("placement (%s): \"Equip on X, covering its default Y\" settles at once" % [
			device,
		], (
				line.ends_with(", covering its default %s" % [covered])
				and _placed.size() == 1
				and _placed[0].destination == ItemPlacement.Destination.EQUIP
				and _placed[0].unit_id == unit.instance_id
				and panel.get_step() == PlacementPanel.Step.DESTINATION
				and _has_no_price(line)
		), line)
		_remove(panel)


func _test_recruit_card() -> void:
	var session: CampaignSession = _session()
	var offer: RecruitOffer = RecruitOffer.make(_catalog, RECRUIT_TYPE, "", 1, session.ids)
	var named: String = DefaultWeaponEntry.named(offer.unit.default_weapon(_catalog))
	var card: RecruitOfferCard = _add(RECRUIT_CARD_SCENE) as RecruitOfferCard
	card.show_recruit(offer, _catalog)
	card.grab_focus()
	_check.call("recruit card: it reads \"Brings Simple Sword (default)\"", (
			card.text.contains("Brings %s" % [named]) and card.has_focus()
	), card.text)
	var legacy: RecruitOffer = _legacy_recruit(session)
	card.show_recruit(legacy, _catalog)
	var basic: String = legacy.unit.default_weapon(_catalog).display_name
	_check.call("recruit card: an old save's recruit with a real Basic weapon names an item", (
			card.text.ends_with("Brings %s" % [basic])
	), card.text)
	_remove(card)


func _test_guildhall() -> void:
	for device: String in ["key", "mouse", "pad"]:
		var session: CampaignSession = _at(CampaignGraph.NodeType.GUILDHALL)
		var seat_run: SeatRun = session.run.seat_run(0)
		var offer: RecruitOffer = RecruitOffer.make(_catalog, RECRUIT_TYPE, "", 1, session.ids)
		_stage_guildhall(session, offer)
		var screen: Control = _add(GUILDHALL_SCENE)
		var panel: GuildhallPanel = screen.call(&"get_panel")
		var card: Button = (screen.call(&"get_stock_view") as GuildhallStockView).card_for(0)
		_press(device, card)
		var details: String = (panel.get_node(^"%Details") as EffectText).get_plain_text()
		var named: String = DefaultWeaponEntry.named(offer.unit.default_weapon(_catalog))
		var leaving: UnitInstance = seat_run.army[1]
		var replace: Button = _starting(panel.get_choice_buttons(), "Replace")
		var line: String = "" if replace == null else replace.text
		var asked: bool = panel.get_step() == GuildhallPanel.Step.REPLACE
		if replace != null:
			_press(device, replace)
		_check.call("guildhall (%s): the header names the default; Replace skips the hand-over" % [
			device,
		], (
				asked and details.contains("with %s" % [named])
				and line.contains(", recruit for ") and not panel.visible
				and seat_run.unit(leaving.instance_id) == null
				and panel.get_step() != GuildhallPanel.Step.HAND_OVER
		), "%s | %s | %s" % [details, line, screen.call(&"get_status_text")])
		_remove(screen)
		_leave_node()


func _test_guildhall_legacy() -> void:
	var session: CampaignSession = _at(CampaignGraph.NodeType.GUILDHALL)
	var offer: RecruitOffer = _legacy_recruit(session)
	_stage_guildhall(session, offer)
	var screen: Control = _add(GUILDHALL_SCENE)
	var panel: GuildhallPanel = screen.call(&"get_panel")
	_click((screen.call(&"get_stock_view") as GuildhallStockView).card_for(0))
	var details: String = (panel.get_node(^"%Details") as EffectText).get_plain_text()
	var replace: Button = _starting(panel.get_choice_buttons(), "Replace")
	var line: String = "" if replace == null else replace.text
	if replace != null:
		_click(replace)
	var rows: Array[HandOverRow] = panel.get_rows()
	var basic: String = offer.unit.default_weapon(_catalog).display_name
	_check.call("guildhall (legacy): a recruit's own Basic weapon is an item with its row", (
			details.contains("with %s." % [basic]) and not details.contains("(default)")
			and not line.contains("recruit for")
			and panel.get_step() == GuildhallPanel.Step.HAND_OVER and rows.size() == 1
	), "%s | %s | %d rows" % [details, line, rows.size()])
	_remove(screen)
	_leave_node()


# A new solo run through SaveService, past its starting offer; null, checked, if none starts.
func _new_run() -> CampaignSession:
	var err: Error = _saves.call(&"start_new_solo_run", RUN_SEED)
	var session: CampaignSession = _session()
	_check.call("defaults: a new solo run starts", err == OK and session != null, error_string(err))
	if session == null:
		return null
	session.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
	return session


func _session() -> CampaignSession:
	return _service.get(&"session") as CampaignSession


# The run inside its first node of type with plenty of gold.
func _at(type: CampaignGraph.NodeType) -> CampaignSession:
	var session: CampaignSession = _session()
	Fixture.enter(session.run, type)
	session.run.seat_run(0).gold = RICH
	return session


# The camp screen on the run inside its first Camp, with no choice made yet.
func _open_camp() -> Control:
	var session: CampaignSession = _session()
	Fixture.enter(session.run, CampaignGraph.NodeType.CAMP)
	session.run.seat_run(0).pending_offers.erase(Camp.OFFER_KEY)
	return _add(CAMP_SCENE)


# The camp's army view, opened by device from its Army button.
func _open_army(camp: Control, device: String) -> ArmyView:
	_press(device, camp.call(&"get_army_button") as Button)
	var army: ArmyView = camp.call(&"get_army_view")
	_lay_out(army)
	return army


# The convoy panel's item button at index.
func _convoy_button(army: ArmyView, index: int) -> Button:
	return army.get_convoy_panel().get_item_buttons()[index]


# Leaves the node the run is in, as the screen's Leave would.
func _leave_node() -> void:
	var left: CampaignBatch = _service.call(&"submit_command", LeaveNodeCommand.new(0))
	if left == null or left.is_rejected():
		_check.call("defaults: the node is left", false, (
				left.rejected_reason if left != null else ""
		))


# Puts unit back on its default, dropping the bought weapon from the roster.
func _clear_weapon(session: CampaignSession, unit: UnitInstance) -> void:
	session.run.seat_run(0).items.erase(unit.weapon_id)
	unit.weapon_id = ""


# The Armory's stock staged as one weapon entry.
func _stage_armory(session: CampaignSession, weapon: WeaponDefinition) -> void:
	var stock: ArmoryStock = ArmoryStock.new()
	stock.entries.append(ArmoryStock.Entry.new(
			ArmoryStock.CATEGORY_WEAPON, weapon.id, session.ids.next_item_id(weapon.id), false
	))
	stock.store(session.run)


# The Guildhall's stock staged as one recruit entry holding offer.
func _stage_guildhall(session: CampaignSession, offer: RecruitOffer) -> void:
	var stock: GuildhallStock = GuildhallStock.new()
	var entry: GuildhallStock.Entry = GuildhallStock.Entry.new(GuildhallStock.CATEGORY_RECRUIT)
	entry.recruit = offer
	entry.definition_id = offer.unit.unit_type_id
	entry.instance_id = offer.unit.instance_id
	stock.entries.append(entry)
	stock.store(session.run)


# A recruit as an old save holds it: its starting weapon a real Basic item of its own.
func _legacy_recruit(session: CampaignSession) -> RecruitOffer:
	var offer: RecruitOffer = RecruitOffer.make(_catalog, RECRUIT_TYPE, "", 1, session.ids)
	var basic: WeaponDefinition = offer.unit.default_weapon(_catalog)
	var item_id: String = session.ids.next_item_id(basic.id)
	offer.items[item_id] = ItemInstance.new(item_id, basic.id)
	offer.unit.weapon_id = item_id
	return offer


# Whether comparison is headed "<covered> (default)" over offered's name and compares by the
# default's own numbers.
func _compare_ok(
		comparison: ItemComparison, covered: WeaponDefinition, offered: WeaponDefinition
) -> bool:
	if not comparison.visible or comparison.shown.is_empty():
		return false
	var header: String = ""
	var damage: PackedStringArray = []
	for row: PackedStringArray in comparison.shown:
		if row[0] == "Damage":
			damage = row
	for child: Node in comparison.get_children():
		var label: Label = child as Label
		if label != null and label.text == DefaultWeaponEntry.named(covered):
			header = label.text
	return (
			not header.is_empty() and damage.size() == 3 and damage[1] == str(covered.damage)
			and damage[2].begins_with(str(offered.damage))
	)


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


# Whether text names no price or scrap line: no gold, and no scrap beyond the tooltip's own
# sentence that a default can't be scrapped.
func _has_no_price(text: String) -> bool:
	var lower: String = text.replace(DefaultWeaponEntry.TIP_TEXT, "").to_lower()
	return not lower.contains("gold") and not lower.contains("scrap")


func _texts(buttons: Array[Button]) -> Array[String]:
	var found: Array[String] = []
	for button: Button in buttons:
		found.append(button.text)
	return found


# scene instanced into the root at SCREEN_SIZE, anchored top-left, laid out.
func _add(path: String) -> Control:
	var scene: PackedScene = load(path)
	var screen: Control = scene.instantiate()
	_root.add_child(screen)
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	if not (screen is RecruitOfferCard):
		screen.size = SCREEN_SIZE
	_lay_out(screen)
	return screen


func _remove(screen: Control) -> void:
	_root.remove_child(screen)
	screen.free()


func _starting(buttons: Array[Button], prefix: String) -> Button:
	for button: Button in buttons:
		if button.text.begins_with(prefix) and not button.disabled:
			return button
	return null


func _focus_starting(buttons: Array[Button], prefix: String) -> void:
	var button: Button = _starting(buttons, prefix)
	if button != null:
		button.grab_focus()


# Presses target with device: Enter or A with it focused, or a click.
func _press(device: String, target: Control) -> void:
	match device:
		"mouse":
			_click(target)
		"pad":
			target.grab_focus()
			_press_pad(JOY_BUTTON_A)
		_:
			target.grab_focus()
			_press_key(KEY_ENTER)


# Sorts the screen's containers twice, parents first, as a frame's deferred sort would.
func _lay_out(screen: Control) -> void:
	for _pass: int in 2:
		for node: Node in screen.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)


# A left click at the middle of control, its screen laid out first.
func _click(control: Control) -> void:
	_point_at(control)
	var point: Vector2 = control.get_global_rect().get_center()
	for is_down: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.position = point
		click.global_position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = is_down
		_root.push_input(click, true)


# The mouse moved to the middle of control, its screen laid out first.
func _point_at(control: Control) -> void:
	var top: Control = control
	while top.get_parent_control() != null:
		top = top.get_parent_control()
	_lay_out(top)
	var point: Vector2 = control.get_global_rect().get_center()
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	_root.push_input(motion, true)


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


func _on_placement_chosen(placement: ItemPlacement) -> void:
	_placed.append(placement)


# The words row's Weapon slot shows.
func _weapon_text(row: UnitGearRow) -> String:
	return row.get_slot_button(Loadout.Slot.WEAPON).get_slot_text()
