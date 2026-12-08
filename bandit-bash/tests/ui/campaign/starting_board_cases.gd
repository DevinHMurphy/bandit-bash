# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     starting_board_cases.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The starting heirloom's offer as the StartingHeirloom board draws it, on [StartingOfferView]
## alone over new runs in memory at 1280×720: the cards stand upright, each heirloom that asks for
## more saying what comes next in its tag (a unit, 1 of N weapons, 1 of N recruits, then who
## leaves), one with nothing after or refused showing none, until each of the four has been seen;
## with every card refused, each greyed with its emblem muted, no tag and its reason shown, Skip
## showing and taking the keyboard's focus, Enter on it building the skip.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const VIEW_SCENE: PackedScene = preload("res://ui/campaign/starting_offer_view.tscn")
const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const MERCENARY: String = "mercenary"

# How many run seeds to search for offers showing every kind of tag.
const SEEDS: int = 300

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)

var _check: Callable
var _root: Window = null
var _catalog: EffectCatalog.Index = null
var _map_rules: CampaignMapRules = null
var _commands: Array[StartingHeirloomCommand] = []


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the view is added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


func run() -> void:
	_catalog = EffectCatalog.index()
	_map_rules = load(RULES_PATH) as CampaignMapRules
	_check.call("starting board: the catalog and map rules load", (
			_catalog != null and _map_rules != null
	), "")
	if _catalog == null or _map_rules == null:
		return
	_test_tags()
	_test_refused()


# Every card on real offers until each bonus that asks for more has shown its tag.
func _test_tags() -> void:
	var seen: Dictionary[StartingHeirloomDefinition.Bonus, bool] = {}
	var problems: PackedStringArray = []
	for run_seed: int in SEEDS:
		var session: CampaignSession = _session(run_seed)
		var offer: StartingOffer = StartingOffer.pending(session.run.seat_run(0))
		var view: StartingOfferView = _open(session)
		var cards: Array[Button] = view.get_cards()
		for index: int in mini(cards.size(), offer.options.size()):
			var option: StartingOffer.Option = offer.options[index]
			var definition: StartingHeirloomDefinition = StartingOffer.definition_of(
					option, _catalog
			)
			var card: HeirloomOfferCard = cards[index] as HeirloomOfferCard
			if definition == null or card == null:
				problems.append("seed %d: card %d isn't an heirloom card" % [run_seed, index])
				continue
			var want: String = "" if card.disabled else _tag_for(option, definition)
			if card.get_tag_text() != want or not card.is_upright:
				problems.append("%s: '%s', want '%s'" % [
					definition.display_name, card.get_tag_text(), want,
				])
			seen[definition.bonus] = true
		_close(view)
		if _has_seen_every(seen):
			break
	_check.call("starting board: upright cards; each that asks for more names it in its tag", (
			_has_seen_every(seen) and problems.is_empty()
	), "seen %s; %s" % [seen.keys(), "; ".join(problems)])


# Every option refused (the army reduced to its commander): each card greyed with its reason, its
# emblem muted and no tag; Skip shows, takes the focus, and Enter on it builds the skip.
func _test_refused() -> void:
	var session: CampaignSession = _session(4)
	var seat_run: SeatRun = session.run.seat_run(0)
	var offer: StartingOffer = StartingOffer.new()
	for heirloom_id: String in ["veteran_company", "mercenary_contract", "ancestral_weapon"]:
		offer.options.append(StartingOffer.Option.new(heirloom_id))
	offer.store(seat_run)
	for unit: UnitInstance in seat_run.army.duplicate():
		if unit.instance_id != seat_run.commander_id:
			seat_run.army.erase(unit)
			seat_run.fallen.append(unit)
	var view: StartingOfferView = _open(session)
	var problems: PackedStringArray = []
	for card: Button in view.get_cards():
		var heirloom: HeirloomOfferCard = card as HeirloomOfferCard
		var emblem: Emblem = card.get_node(^"%HeirloomIcon") as Emblem
		if (
				heirloom == null or not card.disabled or card.focus_mode != Control.FOCUS_NONE
				or not heirloom.get_card_text().contains("Can't take it: ")
				or emblem == null or not emblem.is_muted
				or not heirloom.get_tag_text().is_empty()
		):
			problems.append(card.name)
	var skip: Button = view.get_skip_button()
	var focused: bool = view.focus_first() and skip.has_focus()
	_press_key(KEY_ENTER)
	_check.call("starting board: every card refused, muted, saying why; Skip takes the focus", (
			problems.is_empty() and skip.visible and focused and _commands.size() == 1
			and _commands[0].option == StartingHeirloomCommand.SKIP
			and _commands[0].validate(session.run).is_empty()
	), "; ".join(problems))
	_close(view)


# The tag the view should show for option of definition: what picking it asks next; none
# for an offer of no weapons or recruits.
func _tag_for(option: StartingOffer.Option, definition: StartingHeirloomDefinition) -> String:
	match definition.bonus:
		StartingHeirloomDefinition.Bonus.UPGRADE:
			return StartingOfferView.UPGRADE_TAG
		StartingHeirloomDefinition.Bonus.WEAPON:
			if option.weapons.is_empty():
				return ""
			return StartingOfferView.WEAPON_TAG % [option.weapons.size()]
		StartingHeirloomDefinition.Bonus.RECRUIT:
			if option.recruits.is_empty():
				return ""
			return StartingOfferView.RECRUIT_TAG % [option.recruits.size()]
		StartingHeirloomDefinition.Bonus.REPLACE:
			if option.recruits.is_empty():
				return ""
			return StartingOfferView.REPLACE_TAG % [option.recruits.size()]
	return ""


func _has_seen_every(seen: Dictionary[StartingHeirloomDefinition.Bonus, bool]) -> bool:
	for bonus: StartingHeirloomDefinition.Bonus in [
		StartingHeirloomDefinition.Bonus.UPGRADE, StartingHeirloomDefinition.Bonus.WEAPON,
		StartingHeirloomDefinition.Bonus.RECRUIT, StartingHeirloomDefinition.Bonus.REPLACE,
	]:
		if not seen.has(bonus):
			return false
	return true


# The view on session's seat 0 offer, laid out at SCREEN_SIZE, its commands collected.
func _open(session: CampaignSession) -> StartingOfferView:
	_commands.clear()
	var view: StartingOfferView = VIEW_SCENE.instantiate()
	_root.add_child(view)
	view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	view.size = SCREEN_SIZE
	view.command_ready.connect(_commands.append)
	view.open(session, 0, _catalog)
	for _pass: int in 2:
		for node: Node in view.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)
	return view


func _close(view: StartingOfferView) -> void:
	_root.remove_child(view)
	view.free()


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)


# A new Mercenary solo run from run_seed, its starting offer rolled.
func _session(run_seed: int) -> CampaignSession:
	var session: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, run_seed, PackedInt32Array([0])
	)
	var factions: Dictionary[int, String] = {0: MERCENARY}
	var start: RunStart = RunStart.build(
			_map_rules, session.rng.stream(RngKey.new(RngKey.RngPurpose.MAP_GENERATION)),
			_catalog, factions, session.ids, session.starting_offer_streams()
	)
	session.run = start.run
	return session
