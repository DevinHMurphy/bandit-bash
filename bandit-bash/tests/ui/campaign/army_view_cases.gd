# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     army_view_cases.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The tabbed [ArmyView] on its own at 1280×720, for tests/ui/campaign, over runs built in memory
## (no save file). Tabs: Gear, Team and Swaps in co-op, switched by Q / E, LB / RB (wrapping) and
## the mouse; solo, and a co-op view offering no other tab, shows Gear with no tab bar. Gear at 4
## and 8 units: a row per unit with its HP on the bar and no Block, the default weapon tagged, the
## placeholder mark for items with no art, the convoy's count. Re-gearing: the carrying banner,
## the slots outlined with what a press does, Esc dropping the item. Swaps at 2 and 4 seats, each
## card's state (none, sent, declined, offered, swapped) with its chip, the units named by player,
## and the decline remembered until the pair proposes again. Commands go through the session as
## the map would send them; the view only reads.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const Fixture = preload("res://tests/campaign/node_fixture.gd")

const ARMY_SCENE: String = "res://ui/campaign/army_view.tscn"

const RUN_SEED: int = 0xA4E1
const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

# Units the larger Gear case shows.
const BIG_ARMY: int = 8
# A Pouch item and a trinket with no art of their own yet.
const POUCH_ITEM: String = "adept_anchovy"
const TRINKET: String = "band_of_fortune"

var _check: Callable
var _root: Window = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the view is added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_tabs()
	_test_no_tabs()
	for size: int in [4, BIG_ARMY]:
		_test_gear(size)
	_test_carrying()
	for count: int in [2, 4]:
		_test_swap_states(count)


# Co-op on the map: Gear, Team and Swaps; E and RB step on, Q and LB back, both wrapping; a click
# picks a tab; Esc closes the view.
func _test_tabs() -> void:
	var session: CampaignSession = _session(2)
	var army: ArmyView = _add_view(true)
	army.open(session, 0, ArmyView.Mode.VIEW)
	_lay_out(army)
	var bar: ArmyTabBar = army.get_tab_bar()
	var all_shown: bool = bar.visible
	for tab: int in [ArmyView.Tab.GEAR, ArmyView.Tab.TEAM, ArmyView.Tab.SWAPS]:
		all_shown = all_shown and bar.get_tab_button(tab).is_visible_in_tree()
	_check.call("tabs: co-op opens on Gear with Gear, Team and Swaps", (
			all_shown and army.get_current_tab() == ArmyView.Tab.GEAR
			and bar.get_tab_button(ArmyView.Tab.GEAR).button_pressed
			and not army.get_team_list().is_visible_in_tree()
	), str(army.get_current_tab()))
	var seen: Array[int] = []
	_press_key(KEY_E)
	seen.append(army.get_current_tab())
	_press_pad(JOY_BUTTON_RIGHT_SHOULDER)
	seen.append(army.get_current_tab())
	_press_key(KEY_E)
	seen.append(army.get_current_tab())
	_check.call("tabs (keys, pad): E and RB step on through Team and Swaps, wrapping to Gear", (
			seen == [ArmyView.Tab.TEAM, ArmyView.Tab.SWAPS, ArmyView.Tab.GEAR]
	), str(seen))
	seen.clear()
	_press_key(KEY_Q)
	seen.append(army.get_current_tab())
	var swaps_shown: bool = army.get_swap_panel().is_visible_in_tree()
	_press_pad(JOY_BUTTON_LEFT_SHOULDER)
	seen.append(army.get_current_tab())
	var team_shown: bool = army.get_team_list().is_visible_in_tree()
	_check.call("tabs (keys, pad): Q and LB step back, wrapping from Gear to Swaps", (
			seen == [ArmyView.Tab.SWAPS, ArmyView.Tab.TEAM] and swaps_shown and team_shown
			and not army.get_convoy_panel().is_visible_in_tree()
	), str(seen))
	_click(bar.get_tab_button(ArmyView.Tab.GEAR))
	_check.call("tabs (mouse): a click on Gear shows the army and the convoy", (
			army.get_current_tab() == ArmyView.Tab.GEAR
			and army.get_convoy_panel().is_visible_in_tree()
			and not army.get_team_list().is_visible_in_tree()
	), str(army.get_current_tab()))
	_press_key(KEY_ESCAPE)
	_check.call("tabs: Esc closes the view", not army.visible, "")
	_remove(army)


# Solo, and co-op where the view offers no other tab (Camp): Gear alone, no bar; E and Q stay.
func _test_no_tabs() -> void:
	for count: int in [1, 2]:
		var offers: bool = count == 1
		var army: ArmyView = _add_view(offers)
		army.open(_session(count), 0, ArmyView.Mode.VIEW, ArmyView.Tab.SWAPS)
		_press_key(KEY_E)
		_press_key(KEY_Q)
		var what: String = "solo" if count == 1 else "co-op with no other tab offered"
		_check.call("tabs (%s): Gear alone, no tab bar; Q and E change nothing" % [what], (
				army.visible and not army.get_tab_bar().visible
				and army.get_current_tab() == ArmyView.Tab.GEAR
				and army.get_convoy_panel().is_visible_in_tree()
		), str(army.get_current_tab()))
		_remove(army)


# Gear at size units: a row per unit, HP on the bar with no Block, every slot shown, the default
# tagged, the placeholder mark for a Pouch item and a trinket, the rows beside the convoy.
func _test_gear(size: int) -> void:
	var session: CampaignSession = _session(1)
	var seat_run: SeatRun = session.run.seat_run(0)
	_grow_army(session, seat_run, size)
	Fixture.give_pouch(seat_run, seat_run.army[0], POUCH_ITEM, session.ids)
	Fixture.add_to_convoy(seat_run, TRINKET, session.ids)
	var army: ArmyView = _add_view(false)
	army.open(session, 0, ArmyView.Mode.VIEW)
	_lay_out(army)
	var tag: String = "gear (%d units)" % [size]
	var rows: Array[UnitGearRow] = army.get_rows()
	var wrong: PackedStringArray = []
	for i: int in rows.size():
		var unit: UnitInstance = seat_run.army[i]
		var max_hp: int = unit.stats(_catalog).get_int(CombatValue.Key.HP)
		var hp: int = max_hp if unit.hp == UnitInstance.FULL_HP else unit.hp
		var bar: HpBar = rows[i].get_hp_bar()
		if bar.hp != hp or bar.max_hp != max_hp or bar.block != 0 or bar.is_blocked():
			wrong.append("%s bar %d/%d block %d" % [
				unit.instance_id, bar.hp, bar.max_hp, bar.block,
			])
		if not rows[i].get_name_text().contains("HP %d / %d" % [hp, max_hp]):
			wrong.append("%s text %s" % [unit.instance_id, rows[i].get_name_text()])
		for slot: Loadout.Slot in UnitGearRow.SLOT_NAMES:
			if not rows[i].get_slot_button(slot).is_visible_in_tree():
				wrong.append("%s slot %d hidden" % [unit.instance_id, slot])
	_check.call("%s: a row per unit, HP on the bar with no Block, every slot shown" % [tag], (
			rows.size() == size and wrong.is_empty()
	), "%d rows; %s" % [rows.size(), ", ".join(wrong)])
	var first: UnitGearRow = rows[0] if not rows.is_empty() else null
	var pouch: GearSlotButton = (
			null if first == null else first.get_slot_button(Loadout.Slot.POUCH)
	)
	var convoy_rows: Array[ConvoyItemRow] = army.get_convoy_panel().get_rows()
	_check.call("%s: the default is tagged; art-less items draw the placeholder mark" % [tag], (
			first != null and first.is_showing_default()
			and first.get_default_entry().is_tag_shown()
			and pouch.get_icon().is_visible_in_tree() and pouch.get_icon().texture == null
			and convoy_rows.size() == 1 and convoy_rows[0].get_icon().texture == null
			and army.get_convoy_panel().get_title_text().begins_with("Convoy 1 / ")
	), "%s; %s" % [
		"no row" if pouch == null else pouch.get_slot_text(),
		army.get_convoy_panel().get_title_text(),
	])
	var convoy_left: float = army.get_convoy_panel().get_global_rect().position.x
	var overlaps: PackedStringArray = []
	for row: UnitGearRow in rows:
		var rect: Rect2 = row.get_global_rect()
		if rect.end.x > convoy_left or rect.size.y <= 0.0:
			overlaps.append("%s %s" % [row.unit_id, rect])
	_check.call("%s: the rows sit left of the convoy, none empty" % [tag], (
			overlaps.is_empty()
	), ", ".join(overlaps))
	_remove(army)


# Re-gearing at a Camp: picking a convoy weapon up names it on the banner and outlines where it
# can go with what a press does; Esc drops it, the view staying; Enter picks it up again with the
# focus kept on it; a held Pouch item's slot says Put it back.
func _test_carrying() -> void:
	var session: CampaignSession = _session(1)
	if not Fixture.enter(session.run, CampaignGraph.NodeType.CAMP):
		_check.call("carrying: the run reaches a Camp", false, "")
		return
	var seat_run: SeatRun = session.run.seat_run(0)
	var unit: UnitInstance = seat_run.army[1]
	var weapon: WeaponDefinition = unit.default_weapon(_catalog)
	var bow: String = Fixture.add_to_convoy(seat_run, weapon.id, session.ids)
	var anchovy: String = Fixture.give_pouch(seat_run, seat_run.army[0], POUCH_ITEM, session.ids)
	var army: ArmyView = _add_view(false)
	army.open(session, 0, ArmyView.Mode.REGEAR)
	_lay_out(army)
	var banner: CarryingBanner = army.get_carrying_banner()
	var hidden_at_first: bool = not banner.visible
	_click(_convoy_button(army, bow))
	var slot: GearSlotButton = _row_of(army, unit.instance_id).get_slot_button(Loadout.Slot.WEAPON)
	_check.call("carrying (mouse): the banner names the weapon; its unit's default outlined", (
			hidden_at_first and army.get_carrying() == bow and banner.visible
			and banner.get_item_name() == weapon.display_name
			and army.get_cancel_move_button().is_visible_in_tree()
			and slot.get_target() == GearSlotButton.Target.CAN_GO
			and slot.get_slot_text() == "Weapon: Put it here (covers default)"
	), "%s; %s" % [banner.get_item_name(), slot.get_slot_text()])
	_press_key(KEY_ESCAPE)
	_check.call("carrying (keys): Esc drops it, the outlines gone, the view open", (
			army.visible and army.get_carrying().is_empty() and not banner.visible
			and slot.get_target() == GearSlotButton.Target.NONE
	), army.get_carrying())
	_convoy_button(army, bow).grab_focus()
	_press_key(KEY_ENTER)
	var focused: Control = _root.gui_get_focus_owner()
	_check.call("carrying (keys): Enter on a convoy item picks it up, the focus kept on it", (
			army.get_carrying() == bow and focused != null
			and focused == _convoy_button(army, bow) and focused.is_visible_in_tree()
	), str(focused))
	_press_key(KEY_ESCAPE)
	var held: GearSlotButton = army.get_rows()[0].get_slot_button(Loadout.Slot.POUCH)
	held.grab_focus()
	_press_key(KEY_ENTER)
	var empty_pouch: GearSlotButton = _row_of(army, unit.instance_id).get_slot_button(
			Loadout.Slot.POUCH
	)
	_check.call("carrying (keys): a held Pouch item says Put it back; an empty one, Put it here", (
			army.get_carrying() == anchovy
			and held.get_target() == GearSlotButton.Target.ORIGIN
			and held.get_slot_text() == "Pouch: Put it back"
			and empty_pouch.get_target() == GearSlotButton.Target.CAN_GO
			and empty_pouch.get_slot_text() == "Pouch: Put it here"
	), "%s | %s" % [held.get_slot_text(), empty_pouch.get_slot_text()])
	_remove(army)


# Each swap state on the teammate's card, acting for seat 0 with count seats, the commands sent
# through the session as the map sends them and every batch noted: none, sent, declined (kept
# while closed, until the pair proposes again), offered, swapped. With 4 seats, a third seat's
# offer names its units by that player.
func _test_swap_states(count: int) -> void:
	var session: CampaignSession = _session(count)
	var run: CampaignRunState = session.run
	var tag: String = "swaps (%d seats)" % [count]
	var mine: PackedStringArray = _swappable(run, 0)
	var theirs: PackedStringArray = _swappable(run, 1)
	var army: ArmyView = _add_view(true)
	army.command_ready.connect(_send.bind(session, army))
	army.open(session, 0, ArmyView.Mode.VIEW, ArmyView.Tab.SWAPS)
	_lay_out(army)
	var panel: SwapPanel = army.get_swap_panel()
	var card: SwapRow = panel.get_row(1)
	var names: PackedStringArray = []
	for row: SwapRow in panel.get_rows():
		names.append(CampaignLink.seat_name(row.partner))
	_check.call("%s: a card per teammate, none swapping" % [tag], (
			panel.get_rows().size() == count - 1 and card != null
			and card.get_chip_state() == SwapStateChip.State.NONE
			and card.get_unit_words().is_empty()
			and card.get_buttons() == [card.get_propose_button()]
			and card.get_summary() == "No swap with Player 2."
	), str(names))
	if card == null or mine.size() < 2 or theirs.size() < 1:
		_remove(army)
		return
	var own_title: String = SwapText.unit_title(run, 0, mine[0], _catalog)
	var their_title: String = SwapText.unit_title(run, 1, theirs[0], _catalog)
	var words: PackedStringArray = ["Your %s" % [own_title], "Player 2's %s" % [their_title]]
	_send(ProposeSwapCommand.new(0, mine[0], 1, theirs[0]), session, army)
	card = panel.get_row(1)
	_check.call("%s: sent: Offer sent, both units named, Withdraw" % [tag], (
			card.get_chip_state() == SwapStateChip.State.SENT
			and card.get_unit_words() == words
			and card.get_buttons() == [card.get_withdraw_button()]
	), str(card.get_unit_words()))
	_send(AnswerSwapCommand.new(1, 0, false, mine[0], theirs[0]), session, army)
	card = panel.get_row(1)
	var declined_now: bool = (
			card.is_declined() and card.get_chip_state() == SwapStateChip.State.DECLINED
			and card.get_summary() == "Player 2 declined your offer."
			and card.get_unit_words() == words
			and card.get_propose_button().text == "Propose another"
	)
	army.close()
	army.open(session, 0, ArmyView.Mode.VIEW, ArmyView.Tab.SWAPS)
	card = panel.get_row(1)
	_check.call("%s: declined: the line, its units and Propose another, kept on reopening" % [
		tag,
	], declined_now and card.is_declined(), "%s; %s" % [
		card.get_summary(), card.get_propose_button().text,
	])
	_send(ProposeSwapCommand.new(1, theirs[0], 0, mine[0]), session, army)
	card = panel.get_row(1)
	_check.call("%s: offered: the teammate's proposal clears the decline, Accept and Decline" % [
		tag,
	], (
			not card.is_declined() and card.get_chip_state() == SwapStateChip.State.OFFERED
			and card.get_unit_words() == words
			and card.get_buttons() == [card.get_accept_button(), card.get_decline_button()]
	), card.get_summary())
	card.get_accept_button().grab_focus()
	_press_key(KEY_ENTER)
	card = panel.get_row(1)
	_check.call("%s: swapped: Enter accepts; each unit says where it goes" % [tag], (
			card.get_chip_state() == SwapStateChip.State.SWAPPED
			and card.get_unit_words() == PackedStringArray([
				words[0] + SwapRow.GOES_THEIRS, words[1] + SwapRow.GOES_YOURS,
			])
			and card.get_buttons() == [card.get_withdraw_button()]
	), str(card.get_unit_words()))
	if count > 2:
		var third: PackedStringArray = _swappable(run, 2)
		_send(ProposeSwapCommand.new(2, third[0], 0, mine[1]), session, army)
		var other: SwapRow = panel.get_row(2)
		_check.call("%s: a third seat's offer names its unit by that player" % [tag], (
				other != null and other.get_chip_state() == SwapStateChip.State.OFFERED
				and other.get_unit_words() == PackedStringArray([
					"Your %s" % [SwapText.unit_title(run, 0, mine[1], _catalog)],
					"Player 3's %s" % [SwapText.unit_title(run, 2, third[0], _catalog)],
				])
				and panel.get_row(1).get_chip_state() == SwapStateChip.State.SWAPPED
		), "none" if other == null else str(other.get_unit_words()))
	_remove(army)


# Sends command through session as the map does, then shows the result on army.
func _send(command: CampaignCommand, session: CampaignSession, army: ArmyView) -> void:
	var batch: CampaignBatch = session.submit(command)
	if batch == null:
		_check.call("co-op: %s resolves" % [command.get_label()], false, "no batch")
		return
	army.note_batch(batch, 0)
	if batch.is_rejected():
		army.show_swap_refusal(batch.rejected_reason)
		return
	army.refresh()
	army.refresh_swaps()
	_lay_out(army)


# A run of count seats built in memory, every starting offer put aside.
func _session(count: int) -> CampaignSession:
	var made: CampaignSession = Fixture.session(RUN_SEED, count)
	for seat: int in made.run.seat_numbers():
		made.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	return made


# Adds units to seat_run's army, copying its second unit's type, until it holds size.
func _grow_army(session: CampaignSession, seat_run: SeatRun, size: int) -> void:
	var type_id: String = seat_run.army[1].unit_type_id
	while seat_run.army.size() < size:
		seat_run.army.append(UnitInstance.new(session.ids.next_unit_id(type_id), type_id))


# Seat's living units a swap may name, in army order.
func _swappable(run: CampaignRunState, seat: int) -> PackedStringArray:
	var found: PackedStringArray = []
	for unit: UnitInstance in run.seat_run(seat).army:
		if UnitSwap.unit_problem(run, seat, unit.instance_id).is_empty():
			found.append(unit.instance_id)
	return found


func _row_of(army: ArmyView, unit_id: String) -> UnitGearRow:
	for row: UnitGearRow in army.get_rows():
		if row.unit_id == unit_id:
			return row
	return null


func _convoy_button(army: ArmyView, item_id: String) -> Button:
	for row: ConvoyItemRow in army.get_convoy_panel().get_rows():
		if row.item_id == item_id:
			return row.get_item_button()
	return null


# The view, offering Team and Swaps as the map's does (offers), in the root at SCREEN_SIZE.
func _add_view(offers: bool) -> ArmyView:
	var army: ArmyView = (load(ARMY_SCENE) as PackedScene).instantiate()
	army.offers_team = offers
	army.offers_swaps = offers
	_root.add_child(army)
	army.set_anchors_preset(Control.PRESET_TOP_LEFT)
	army.size = SCREEN_SIZE
	return army


func _remove(army: ArmyView) -> void:
	_root.remove_child(army)
	army.free()


# Sorts the view's containers twice, parents first, wrapped labels measuring their new width
# and buttons fitting their content between, as a frame's deferred sort would.
func _lay_out(army: Control) -> void:
	for _pass: int in 2:
		for node: Node in army.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)
		for node: Node in army.find_children("*", "Label", true, false):
			var label: Label = node as Label
			if label.autowrap_mode == TextServer.AUTOWRAP_OFF or label.text.is_empty():
				continue
			var text: String = label.text
			label.text = ""
			label.text = text
		for node: Node in army.find_children("*", "Button", true, false):
			if node is UnitPickRow:
				(node as UnitPickRow).fit_content()
			elif node is GearSlotButton:
				(node as GearSlotButton).fit_content()


# A left click at the middle of control, the view laid out first.
func _click(control: Control) -> void:
	if control == null:
		_check.call("click: the control exists", false, "")
		return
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
