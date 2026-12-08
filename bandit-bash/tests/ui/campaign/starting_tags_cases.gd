# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     starting_tags_cases.gd
# Author:
# Created:  November 29, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The starting heirloom offer's keyword tags for the ui/campaign suite (BUG-054): on real runs'
## offers, at each window size the style guide shows, every card's tooltip column, opened by
## keyboard focus (the arrows along the row), pad focus (the d-pad) and a mouse hover on each of
## its keywords, covers no other card and neither Back nor Skip, and stays on screen; mouse focus
## opens none. Ancestral Weapon's weapons, a [WeaponPicker], show each row's tooltip on screen
## by key, pad and pointer.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const VIEW_SCENE: PackedScene = preload("res://ui/campaign/starting_offer_view.tscn")
const RULES_PATH: String = "res://data/campaign/campaign_map_rules.tres"
const MERCENARY: String = "mercenary"

# The window sizes the style guide shows the UI at.
const SCREEN_SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1280, 800),
]

# Seeds searched for offers whose cards carry keywords.
const SEEDS: int = 300

# How often a card with keywords must be seen at each place in the heirloom row: first, middle
# and last.
const OFFERS_WANTED: int = 2
const ROW_PLACES: Array[int] = [0, 1, 2]

# Layout passes until the cards' heights settle to their wrapped text.
const LAYOUT_PASSES: int = 4

# Rects meeting along an edge, or within this much of one, don't count as covering.
const TOUCH: float = 0.5

var _check: Callable
var _root: Window = null
var _catalog: EffectCatalog.Index = null
var _map_rules: CampaignMapRules = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the view is added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


func run() -> void:
	_catalog = EffectCatalog.index()
	_map_rules = load(RULES_PATH) as CampaignMapRules
	_ok("tags: the catalog and map rules load", _catalog != null and _map_rules != null, "")
	if _catalog == null or _map_rules == null:
		return
	var old_size: Vector2i = _root.size
	for screen_size: Vector2i in SCREEN_SIZES:
		_root.size = screen_size
		_test_heirloom_rows(screen_size)
		_test_weapon_row(screen_size)
	_root.size = old_size


# The heirloom rows of offers with keywords, by key, pad and mouse, until a card with keywords has
# stood at each place in the row (first, middle, last) OFFERS_WANTED times.
func _test_heirloom_rows(screen_size: Vector2i) -> void:
	var tag: String = "%dx%d" % [screen_size.x, screen_size.y]
	var placed: Dictionary[int, int] = {}
	var problems: PackedStringArray = []
	var columns: int = 0
	var mouse_focus: PackedStringArray = []
	for run_seed: int in SEEDS:
		if _is_every_place_seen(placed):
			break
		var session: CampaignSession = _session(run_seed)
		var view: StartingOfferView = _open(session)
		var keyworded: Array[int] = _keyworded_places(view)
		if keyworded.is_empty() or not _adds_a_place(placed, keyworded):
			_close(view)
			continue
		for place: int in keyworded:
			placed[place] = placed.get(place, 0) + 1
		for device: String in ["keyboard", "pad", "mouse"]:
			columns += _walk_row(view, device, "seed %d" % [run_seed], problems)
		mouse_focus.append_array(_mouse_focus_problems(view, run_seed))
		_close(view)
	_ok("tags: %s, a card with keywords is seen %d times at each place in the row" % [
		tag, OFFERS_WANTED,
	], _is_every_place_seen(placed), str(placed))
	_ok("tags: %s, no card's tags cover another choice, by key, pad and mouse" % [tag], (
			problems.is_empty() and columns > 0
	), "%d columns; %s" % [columns, "; ".join(problems)])
	_ok("tags: %s, mouse focus on a card opens no column" % [tag], mouse_focus.is_empty(), (
			"; ".join(mouse_focus)
	))


# Ancestral Weapon's weapons, a column of picker rows, by key, pad and pointer.
func _test_weapon_row(screen_size: Vector2i) -> void:
	var tag: String = "%dx%d" % [screen_size.x, screen_size.y]
	var session: CampaignSession = null
	var index: int = -1
	for run_seed: int in SEEDS:
		session = _session(run_seed)
		index = _index_of(session, "ancestral_weapon")
		if index >= 0:
			break
	if index < 0:
		_ok("tags: %s, some seed offers Ancestral Weapon" % [tag], false, "")
		return
	var view: StartingOfferView = _open(session)
	view.get_cards()[index].grab_focus()
	_press_key(KEY_ENTER)
	_lay_out(view)
	var problems: PackedStringArray = []
	var shown: int = 0
	var with_tips: int = 0
	var is_weapons: bool = view.get_step() == StartingOfferView.Step.WEAPON
	var picker: WeaponPicker = view.get_weapon_picker()
	if is_weapons:
		for row: WeaponPickRow in picker.get_rows():
			with_tips += 0 if row.entry.tip_text.is_empty() else 1
		for device: String in ["keyboard", "pad", "mouse"]:
			shown += _walk_weapons(picker, device, problems)
	# The weapons on offer may carry no effect: then no row has a tooltip to show.
	_ok("tags: %s, each weapon row's tooltip shows on screen, by key, pad and pointer" % [tag], (
			is_weapons and problems.is_empty() and shown == with_tips * 3
	), "step %d, %d tooltips of %d; %s" % [
		view.get_step(), shown, with_tips * 3, "; ".join(problems),
	])
	_close(view)


# Shows each weapon row's tooltip in turn by device, top to bottom: keyboard and pad move by their
# down arrow from the first; the pointer enters each row. Adds a line to problems for each row
# whose tooltip doesn't show or leaves the screen; returns how many showed.
func _walk_weapons(picker: WeaponPicker, device: String, problems: PackedStringArray) -> int:
	var rows: Array[WeaponPickRow] = picker.get_rows()
	var screen: Rect2 = _root.get_visible_rect()
	var shown: int = 0
	if device != "mouse":
		picker.focus_first()
	for i: int in rows.size():
		var row: WeaponPickRow = rows[i]
		if device == "mouse":
			row.mouse_entered.emit()
		elif i > 0 and device == "pad":
			_press_pad(JOY_BUTTON_DPAD_DOWN)
		elif i > 0:
			_press_key(KEY_DOWN)
		if device != "mouse" and not row.has_focus():
			problems.append("weapons %s: row %d never took focus" % [device, i])
			continue
		var tip: GameTooltip = row.get_tip()
		if not row.entry.tip_text.is_empty():
			_settle_tip(row, device)
			if not tip.visible:
				problems.append("weapons %s: row %d shows no tooltip" % [device, i])
			elif not screen.grow(TOUCH).encloses(tip.get_global_rect()):
				problems.append("weapons %s: row %d's tooltip %s leaves the screen %s" % [
					device, i, tip.get_global_rect(), screen,
				])
			else:
				shown += 1
		if device == "mouse":
			row.mouse_exited.emit()
	if not rows.is_empty():
		rows[rows.size() - 1].release_focus()
	return shown


# Opens each card's tags in turn by device, left to right: keyboard and pad focus each card by
# their right arrow from the first; the mouse hovers each keyword of each text. Adds a line to
# problems for each column that covers another choice or leaves the screen; returns how many
# columns were checked.
func _walk_row(
		view: StartingOfferView, device: String, label: String, problems: PackedStringArray
) -> int:
	var cards: Array[Button] = _enabled(view.get_cards())
	var checked: int = 0
	if device == "mouse":
		for i: int in cards.size():
			for text: EffectText in _texts(cards[i]):
				for id: String in text.get_keyword_ids():
					text.meta_hover_started.emit(id)
					_settle(text)
					checked += _column_problems(view, cards[i], text, "%s %s card %d %s" % [
						label, device, i, id,
					], problems)
					text.meta_hover_ended.emit(id)
		return checked
	cards[0].grab_focus()
	for i: int in cards.size():
		if i > 0:
			if device == "pad":
				_press_pad(JOY_BUTTON_DPAD_RIGHT)
			else:
				_press_key(KEY_RIGHT)
		if not cards[i].has_focus():
			problems.append("%s %s: card %d never took focus" % [label, device, i])
			continue
		for text: EffectText in _texts(cards[i]):
			_settle(text)
			if not text.get_shown_tooltips().is_empty():
				checked += _column_problems(view, cards[i], text, "%s %s card %d" % [
					label, device, i,
				], problems)
	cards[cards.size() - 1].release_focus()
	return checked


# Checks text's column, if it shows: it must miss every other card and Back and Skip, and lie
# inside the visible rect. Returns 1 when a column was checked, else 0.
func _column_problems(
		view: StartingOfferView, card: Button, text: EffectText, label: String,
		problems: PackedStringArray
) -> int:
	if text.get_shown_tooltips().is_empty():
		return 0
	var column: Rect2 = text.get_tooltip_column().get_global_rect()
	var screen: Rect2 = _root.get_visible_rect()
	var others: Array[Control] = []
	for other: Button in view.get_cards():
		if other != card:
			others.append(other)
	for button: Button in [view.get_back_button(), view.get_skip_button()]:
		if button.visible:
			others.append(button)
	for other: Control in others:
		var rect: Rect2 = other.get_global_rect().grow(-TOUCH)
		if column.intersects(rect):
			problems.append("%s: column %s covers %s %s" % [label, column, other.name, rect])
	if not screen.grow(TOUCH).encloses(column):
		problems.append("%s: column %s leaves the screen %s" % [label, column, screen])
	return 1


# A click focuses with the focus hidden: no column opens on any card.
func _mouse_focus_problems(view: StartingOfferView, run_seed: int) -> PackedStringArray:
	var problems: PackedStringArray = []
	for card: Button in _enabled(view.get_cards()):
		card.grab_focus(true)
		for text: EffectText in _texts(card):
			if not text.get_shown_tooltips().is_empty():
				problems.append("seed %d: %s opened a column" % [run_seed, card.name])
		card.release_focus()
	return problems


# The places in the row (0 first) of the enabled cards whose texts hold a keyword.
func _keyworded_places(view: StartingOfferView) -> Array[int]:
	var places: Array[int] = []
	var cards: Array[Button] = view.get_cards()
	for place: int in cards.size():
		if cards[place].disabled:
			continue
		for text: EffectText in _texts(cards[place]):
			if not text.get_keyword_ids().is_empty():
				places.append(place)
				break
	return places


func _adds_a_place(placed: Dictionary[int, int], places: Array[int]) -> bool:
	for place: int in places:
		if placed.get(place, 0) < OFFERS_WANTED:
			return true
	return false


func _is_every_place_seen(placed: Dictionary[int, int]) -> bool:
	for place: int in ROW_PLACES:
		if placed.get(place, 0) < OFFERS_WANTED:
			return false
	return true


func _enabled(cards: Array[Button]) -> Array[Button]:
	var found: Array[Button] = []
	for card: Button in cards:
		if not card.disabled:
			found.append(card)
	return found


func _texts(card: Control) -> Array[EffectText]:
	var found: Array[EffectText] = []
	for node: Node in card.find_children("*", "RichTextLabel", true, false):
		var text: EffectText = node as EffectText
		if text != null and text.is_visible_in_tree():
			found.append(text)
	return found


# --- Helpers -----------------------------------------------------------------------------------


# The view on session's seat 0 offer, laid out over the visible rect.
func _open(session: CampaignSession) -> StartingOfferView:
	var view: StartingOfferView = VIEW_SCENE.instantiate()
	_root.add_child(view)
	view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	view.position = _root.get_visible_rect().position
	view.size = _root.get_visible_rect().size
	view.open(session, 0, _catalog)
	_lay_out(view)
	return view


func _close(view: StartingOfferView) -> void:
	_root.remove_child(view)
	view.free()


# Lays the view out as frames would: sorts its containers, parents first, then has each text and
# card refit its height to the width it got (a RichTextLabel refits only when drawn, and a card
# a frame after its content changes), until the sizes settle.
func _lay_out(view: Control) -> void:
	for _pass: int in LAYOUT_PASSES:
		for node: Node in view.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)
		for type: String in ["Label", "RichTextLabel"]:
			for node: Node in view.find_children("*", type, true, false):
				(node as Control).update_minimum_size()
		for node: Node in view.find_children("*", "Button", true, false):
			var card: HeirloomOfferCard = node as HeirloomOfferCard
			if card != null:
				card.fit_content()


# A weapon row's tooltip refit to its wrapped text and placed again, as its deferred refit and
# placement do a frame later.
func _settle_tip(row: WeaponPickRow, device: String) -> void:
	var tip: GameTooltip = row.get_tip()
	for _pass: int in LAYOUT_PASSES:
		for type: String in ["Label", "RichTextLabel"]:
			for node: Node in tip.find_children("*", type, true, false):
				(node as Control).update_minimum_size()
		for node: Node in tip.find_children("*", "Container", true, false):
			node.notification(Container.NOTIFICATION_SORT_CHILDREN)
		tip.notification(Container.NOTIFICATION_SORT_CHILDREN)
		tip.reset_size()
	if device == "mouse":
		row.mouse_entered.emit()
	else:
		row.focus_entered.emit()


# The tooltips' deferred refit and placement, done now.
func _settle(text: EffectText) -> void:
	var column: Control = text.get_tooltip_column()
	for _pass: int in 2:
		for tooltip: KeywordTooltip in text.get_shown_tooltips():
			tooltip.notification(Container.NOTIFICATION_SORT_CHILDREN)
			tooltip.get_node("Lines").notification(Container.NOTIFICATION_SORT_CHILDREN)
			tooltip.reset_size()
		column.notification(Container.NOTIFICATION_SORT_CHILDREN)
		text.place_tooltips()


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


func _index_of(session: CampaignSession, heirloom_id: String) -> int:
	var offer: StartingOffer = StartingOffer.pending(session.run.seat_run(0))
	if offer == null:
		return -1
	for index: int in offer.options.size():
		if offer.options[index].heirloom_id == heirloom_id:
			return index
	return -1


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)
