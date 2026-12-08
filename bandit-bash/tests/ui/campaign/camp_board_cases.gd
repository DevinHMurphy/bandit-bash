# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     camp_board_cases.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The Camp as its board draws it, in a screen host on a real solo run through the real
## SaveService and CampaignService, at 1280×720: the run bar titled Camp; the army panel's cards,
## one per living unit, each HP on the shared [HpBar]; focus on Feast previewing its heal on the
## bars ("+N"), focus on Train hiding it; Heartbeet's tooltip the game's own generated text, its
## row the missing-art placeholder; the Feast's rows, then Cook nothing, then Back, down in
## order; Train's picker in two columns under its question, Back below the last line.[br]
## Writes save files, so it runs only with a test user folder; it deletes user://saves/ before
## and after. It never names an autoload: they are reached as nodes.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"
# Runs only with a test user folder, as it writes save files; the suite skips it otherwise.
const NEEDS_TEST_USER_FOLDER: bool = true

const Fixture = preload("res://tests/campaign/node_fixture.gd")

const CAMP_SCENE: String = "res://ui/campaign/camp_screen.tscn"

# The save file the cases write, in the test user folder only.
const SAVE_NUMBER: int = 3
const RUN_SEED: int = 0xCA4B

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

const HEARTBEET: String = "heartbeet"
# The Train picker's question (camp_screen.gd's TRAIN_QUESTION).
const TRAIN_QUESTION: String = "Upgrade which unit?"
# Heartbeet's tooltip as the game generates it from its effects (decisions.md 77: 5 HP, +5%).
const HEARTBEET_TEXT: String = (
		"When eaten, heal the target for 5 HP and permanently give the target +5% HP growth."
)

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
	SaveFile.delete_folder("user://saves/")
	_saves.call(&"open_save_file", SAVE_NUMBER)
	var err: Error = _saves.call(&"start_new_solo_run", RUN_SEED)
	var session: CampaignSession = _service.get(&"session") as CampaignSession
	var entered: bool = (
			err == OK and session != null
			and Fixture.enter(session.run, CampaignGraph.NodeType.CAMP)
	)
	_check.call("camp board: a new solo run inside a Camp", entered, error_string(err))
	if entered:
		session.run.seat_run(0).pending_offers.erase(StartingOffer.OFFER_KEY)
		_test_bars(session)
		_test_feast_rows(session)
		_test_train_grid(session)
	_saves.call(&"close_save_file")
	SaveFile.delete_folder("user://saves/")


func _test_bars(session: CampaignSession) -> void:
	var seat_run: SeatRun = session.run.seat_run(0)
	var wounded: UnitInstance = seat_run.army[seat_run.army.size() - 1]
	wounded.hp = 1
	var screen: Control = _add(CAMP_SCENE)
	var title: String = HostedScreen.run_bar_of(screen).get_texts()[0]
	var panel: CampArmyPanel = screen.call(&"get_army_panel")
	var cards: Array[CampUnitCard] = panel.get_cards()
	var problems: PackedStringArray = []
	if cards.size() != seat_run.army.size():
		problems.append("%d cards for %d units" % [cards.size(), seat_run.army.size()])
	for index: int in mini(cards.size(), seat_run.army.size()):
		var unit: UnitInstance = seat_run.army[index]
		var max_hp: int = EventOutcome.max_hp(unit, _catalog)
		var hp: int = EventOutcome.current_hp(unit, max_hp)
		var bar: HpBar = cards[index].get_hp_bar()
		if (
				cards[index].unit_id != unit.instance_id or bar.hp != hp or bar.max_hp != max_hp
				or bar.is_previewing()
				or not cards[index].get_card_text().ends_with(
					CampUnitCard.HP_FORMAT % [hp, max_hp]
				)
		):
			problems.append(cards[index].get_card_text().replace("\n", " · "))
	_check.call("camp board: titled Camp; a card per living unit, its HP on the shared HpBar", (
			title == "Camp" and problems.is_empty()
	), "'%s'; %s" % [title, "; ".join(problems)])
	var gain: int = Camp.heal_amount(seat_run, wounded, _catalog)
	(screen.call(&"get_feast_card") as Button).grab_focus()
	var wounded_card: CampUnitCard = cards[cards.size() - 1]
	var bar_after: int = wounded_card.get_hp_bar().preview_after
	var feast_text: String = wounded_card.get_card_text()
	var full_quiet: bool = true
	for card: CampUnitCard in cards:
		if card != wounded_card and card.get_hp_bar().hp == card.get_hp_bar().max_hp:
			full_quiet = full_quiet and not card.get_hp_bar().is_previewing()
	var on_feast: bool = panel.is_feast_preview_shown()
	(screen.call(&"get_train_card") as Button).grab_focus()
	_check.call("camp board: Feast's focus previews its heal on the bars; Train's hides it", (
			gain > 0 and on_feast and bar_after == 1 + gain
			and feast_text.ends_with(" " + CampUnitCard.GAIN_FORMAT % [gain])
			and full_quiet and not panel.is_feast_preview_shown()
			and not wounded_card.get_hp_bar().is_previewing()
	), "gain %d, after %d; '%s'" % [gain, bar_after, feast_text.replace("\n", " · ")])
	_remove(screen)
	wounded.hp = UnitInstance.FULL_HP


func _test_feast_rows(session: CampaignSession) -> void:
	var seat_run: SeatRun = session.run.seat_run(0)
	var beet: String = Fixture.add_to_convoy(seat_run, HEARTBEET, session.ids)
	var generated: String = IngredientPanel.eaten_text(
			_catalog.item(HEARTBEET) as ConsumableDefinition
	)
	_check.call("camp board: Heartbeet's text is the game's own (5 HP, +5% HP growth)", (
			generated == HEARTBEET_TEXT
	), generated)
	var screen: Control = _add(CAMP_SCENE)
	(screen.call(&"get_feast_card") as Button).grab_focus()
	_press_key(KEY_ENTER)
	var panel: IngredientPanel = screen.call(&"get_ingredient_panel")
	var choices: Array[Button] = panel.get_choice_buttons()
	var first: WeaponPickRow = null if choices.is_empty() else choices[0] as WeaponPickRow
	_check.call("camp board: Heartbeet's row shows the placeholder icon and the game's text", (
			first != null and first.entry.id == beet and first.entry.icon == null
			and first.entry.tip_text == generated
	), "" if first == null else first.get_row_text().replace("\n", " · "))
	var walked: Array[Control] = []
	for step: int in choices.size():
		if step > 0:
			_press_key(KEY_DOWN)
		walked.append(_root.gui_get_focus_owner())
	var order: Array[Control] = []
	order.assign(choices)
	var last: Button = choices[-1] if not choices.is_empty() else null
	_check.call("camp board: the Feast's rows, then Cook nothing, then Back, down in order", (
			walked == order and last != null and last.text == "Back"
			and choices[-2].text == "Cook nothing"
	), str(walked.map(func(control: Control) -> String: return str(control))))
	_press_key(KEY_ESCAPE)
	_remove(screen)
	seat_run.convoy.erase(beet)
	seat_run.items.erase(beet)


func _test_train_grid(session: CampaignSession) -> void:
	var screen: Control = _add(CAMP_SCENE)
	(screen.call(&"get_train_card") as Button).grab_focus()
	_press_key(KEY_ENTER)
	var picker: UnitPicker = screen.call(&"get_unit_picker")
	var question: Label = screen.get_node(^"%TrainQuestion") as Label
	var first: UnitPickRow = null
	for row: UnitPickRow in picker.get_rows():
		if not row.disabled:
			first = row
			break
	var starts: bool = first != null and first.has_focus()
	for _step: int in picker.get_rows().size():
		_press_key(KEY_DOWN)
	var to_back: bool = picker.get_back_button().has_focus()
	_press_key(KEY_ESCAPE)
	_check.call("camp board (keys): Train's picker, two columns under its question; Down to Back", (
			picker.columns == 2 and question.text == TRAIN_QUESTION
			and picker.get_rows().size() == session.run.seat_run(0).army.size()
			and starts and to_back and not screen.call(&"is_unit_choice_shown")
	), "starts %s, back %s" % [starts, to_back])
	_remove(screen)


func _add(path: String) -> Control:
	var hosted: Control = HostedScreen.add(_root, path, SCREEN_SIZE)
	_lay_out(HostedScreen.host_of(hosted))
	return hosted


func _remove(screen: Control) -> void:
	HostedScreen.remove(screen)


# Sorts the screen's containers twice, parents first, as a frame's deferred sort would.
func _lay_out(screen: Control) -> void:
	for _pass: int in 2:
		for node: Node in screen.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)
