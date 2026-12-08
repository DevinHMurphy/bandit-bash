# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     chest_board_cases.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The chest's states as the Treasure and TreasureOpen boards draw them, on [ChestView] alone over
## a new run in memory: shut, its tier over its size, the heirloom kicked "Heirloom", the gold as
## "+N", no state line, the emblem plain; taken, the emblem haloed, the heirloom kicked
## "New heirloom", no state line; left closed, the emblem muted, "Left closed."; a Legendary on its
## item card with no heirloom or gold; an empty chest saying so; no chest at all.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const EventFixture = preload("res://tests/events/event_fixture.gd")
const VIEW_SCENE: PackedScene = preload("res://ui/campaign/chest_view.tscn")

const SCREEN_SIZE: Vector2 = Vector2(1280.0, 720.0)
const GOLD: int = 41

var _check: Callable
var _root: Window = null
var _base: EventFixture = null
var _session: CampaignSession = null
var _seat_run: SeatRun = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the view is added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


func run() -> void:
	_base = EventFixture.new()
	_check.call("chest: the catalog and rules load", _base.is_ready(), "")
	if not _base.is_ready():
		return
	_session = _base.session()
	_seat_run = _session.run.seat_run(0)
	var heirlooms: PackedStringArray = HeirloomDraw.candidates(
			_seat_run, _base.catalog, PackedStringArray([ContentIds.HEIRLOOM_RARE]), false
	)
	_check.call("chest: a Rare heirloom can be drawn", not heirlooms.is_empty(), "")
	if heirlooms.is_empty():
		return
	_test_shut(heirlooms[0])
	_test_taken(heirlooms[0])
	_test_left_closed(heirlooms[0])
	_test_legendary()
	_test_empty()


func _test_shut(heirloom_id: String) -> void:
	var chest: TreasureChest = _chest(heirloom_id, false, false)
	var view: ChestView = _open(chest)
	var card: HeirloomOfferCard = view.get_heirloom_card()
	var emblem: Emblem = view.get_emblem()
	_check.call("chest (Treasure): the tier over the size, the heirloom kicked, +gold, no state", (
			view.get_kicker_text() == chest.tier.capitalize()
			and view.get_size_text() == "%s chest" % [chest.size_name()]
			and card.visible
			and card.get_card_text().begins_with(ChestView.HEIRLOOM_KICKER + "\n")
			and view.get_gold_text() == "+%d" % [GOLD]
			and view.get_state_text().is_empty()
			and not emblem.is_glowing and not emblem.is_muted and emblem.has_glyph()
	), "%s | %s | %s | '%s'" % [
		view.get_kicker_text(), view.get_size_text(), card.get_card_text().replace("\n", " · "),
		view.get_gold_text(),
	])
	_close(view)


func _test_taken(heirloom_id: String) -> void:
	var view: ChestView = _open(_chest(heirloom_id, true, true))
	var card: HeirloomOfferCard = view.get_heirloom_card()
	_check.call("chest (TreasureOpen): taken: the emblem haloed, the heirloom New heirloom", (
			view.get_emblem().is_glowing and not view.get_emblem().is_muted
			and card.get_card_text().begins_with(ChestView.TAKEN_HEIRLOOM_KICKER + "\n")
			and view.get_state_text().is_empty()
	), "%s | %s" % [card.get_card_text().replace("\n", " · "), view.get_state_text()])
	_close(view)


func _test_left_closed(heirloom_id: String) -> void:
	var view: ChestView = _open(_chest(heirloom_id, true, false))
	_check.call("chest: left closed, the emblem muted, no halo, saying so", (
			view.get_emblem().is_muted and not view.get_emblem().is_glowing
			and view.get_state_text() == "Left closed."
	), view.get_state_text())
	_close(view)


func _test_legendary() -> void:
	var legendaries: Array[ItemDefinition] = TreasureChest.usable_legendaries(
			_seat_run, _base.catalog
	)
	if legendaries.is_empty():
		_check.call("chest: a Legendary the army can use exists", false, "")
		return
	var chest: TreasureChest = _chest("", false, false)
	chest.gold = 0
	chest.item = ItemPick.Offer.new(
			legendaries[0].id, _session.ids.next_item_id(legendaries[0].display_name)
	)
	var view: ChestView = _open(chest)
	_check.call("chest: a Legendary shows on its item card; no heirloom, no gold row", (
			view.get_item_card().visible
			and view.get_item_card().item_name == legendaries[0].display_name
			and not view.get_heirloom_card().visible
			and view.get_gold_text().is_empty()
	), view.get_item_card().item_name)
	_close(view)


func _test_empty() -> void:
	var chest: TreasureChest = _chest("", false, false)
	chest.gold = 0
	var view: ChestView = _open(chest)
	var empty: String = view.get_state_text()
	view.show_chest(null, _base.catalog)
	_check.call("chest: an empty chest says so; no chest reads No chest", (
			empty == "It's empty." and view.get_size_text() == "No chest"
			and not view.get_heirloom_card().visible and view.get_gold_text().is_empty()
	), "'%s'; '%s'" % [empty, view.get_size_text()])
	_close(view)


# A Rare chest holding heirloom_id (none when empty) and GOLD gold, resolved and taken as given.
func _chest(heirloom_id: String, is_resolved: bool, is_taken: bool) -> TreasureChest:
	var chest: TreasureChest = TreasureChest.new()
	chest.tier = ContentIds.HEIRLOOM_RARE
	chest.gold = GOLD
	chest.heirloom_id = heirloom_id
	chest.is_resolved = is_resolved
	chest.is_taken = is_taken
	return chest


# The view showing chest for seat 0, at SCREEN_SIZE, laid out.
func _open(chest: TreasureChest) -> ChestView:
	var view: ChestView = VIEW_SCENE.instantiate()
	_root.add_child(view)
	view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	view.size = SCREEN_SIZE
	view.show_chest(chest, _base.catalog, _seat_run, _session.ids)
	for _pass: int in 2:
		for node: Node in view.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)
	return view


func _close(view: ChestView) -> void:
	_root.remove_child(view)
	view.free()
