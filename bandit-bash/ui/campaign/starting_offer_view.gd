# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     starting_offer_view.gd
# Author:
# Created:  November 19, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name StartingOfferView
extends Control
## The starting heirloom offer, asked over its steps ([enum Step]): the three heirlooms (upright
## [HeirloomOfferCard]s, each tagged with what it asks next), then whatever the one chosen needs: a
## recruit ([RecruitOfferCard]), the unit it replaces or the unit to upgrade ([UnitPicker]), or a
## weapon ([WeaponPicker]) and where it goes ([PlacementPanel]). It builds one
## [StartingHeirloomCommand] by the offer's own rules and emits [signal command_ready]; the screen
## sends it, which checks it again, and shows a rejection here ([method show_problem]). Nothing is
## taken until then, so Back from any sub-choice returns to the three.[br]
## Each row of cards links left and right with its Back or Skip and stops at its ends. Names no
## autoload, so a suite can drive it.
##
## @tutorial(Campaign and run flow): docs/plans/2026-10-24-campaign-run-flow.md

# ============================================================
# INPUT MAP SETUP:
#   "ui_cancel" -> Esc; pad B [Circle] (read in _input in RECRUIT, WEAPON and
#                  UNIT: Back, taken first so the pause menu doesn't open; in HEIRLOOM it is left
#                  to the pause menu; in PLACEMENT the PlacementPanel reads it)
#   "ui_left" / "ui_right" / "ui_up" / "ui_down" / "ui_accept"   (not read here: the GUI moves
#                  focus along a row or column and presses the focused card or choice, by key,
#                  d-pad, stick or A [Cross])
#   Mouse: a click on a card or choice presses it; Back steps back as ui_cancel does.
# ============================================================

## The player settled the whole choice: send [param command].
signal command_ready(command: StartingHeirloomCommand)

## The view moved to [param step]; the screen's hints follow it.
signal step_changed(step: Step)

const HEIRLOOM_CARD_SCENE: PackedScene = preload("res://ui/campaign/heirloom_offer_card.tscn")
const RECRUIT_CARD_SCENE: PackedScene = preload("res://ui/campaign/recruit_offer_card.tscn")

## Each heirloom card's size upright, as the StartingHeirloom board draws three in a row.[br]
## [b]Units:[/b] base units.
const HEIRLOOM_CARD_SIZE: Vector2 = Vector2(300.0, 360.0)

# ASSUMPTION: (P24 286) the cards' tags, from the StartingHeirloom board, by what the heirloom
# asks next; a bonus that asks nothing, or a refused card, has none.
## The tag under an upgrade's heirloom card.
const UPGRADE_TAG: String = "Then pick a unit"

## The tag under a weapon's heirloom card: how many weapons.
const WEAPON_TAG: String = "Then pick 1 of %d weapons"

## The tag under a recruit's heirloom card: how many recruits.
const RECRUIT_TAG: String = "Then pick 1 of %d recruits"

## The tag under a replacement's heirloom card: how many recruits.
const REPLACE_TAG: String = "Then pick 1 of %d recruits, then who leaves"

## The unit step's question for an upgrade.
const UPGRADE_QUESTION: String = "Which unit is upgraded?"

## The unit step's question for a replacement: the recruit, its weapon.
const REPLACE_QUESTION: String = "Which unit does %s, with %s, replace? Its items go to the convoy."

## Why a unit can't be upgraded, under its row.
const CANT_UPGRADE: String = "can't be upgraded"

## Why a unit can't make way for the recruit, under its row.
const CANT_LEAVE: String = "can't leave"

# ASSUMPTION: (P24 287) the weapon step is a WeaponPicker; who wields each in its tooltip.
## The weapon rows' tip footer: who in the army can wield it, by name.
const WIELDERS_FORMAT: String = "Usable by %s"

# --- Offer step (meaningful only after open()) ---------------------------------------------
# HEIRLOOM:  the three heirlooms; a refused one can't be pressed. Skip shows only when all three
#            are refused. Choosing one with nothing to ask emits command_ready at once.
# RECRUIT:   Abundance's or Mercenary Contract's recruits. Back returns to HEIRLOOM. Choosing one
#            emits for Abundance, goes to UNIT for Mercenary Contract.
# UNIT:      the unit to upgrade (Veteran Company) or the unit the recruit replaces (Mercenary
#            Contract, its question naming the recruit's weapon, a default by name). Back returns
#            to RECRUIT for a replacement, else to HEIRLOOM. Choosing emits.
# WEAPON:    Ancestral Weapon's weapons. Back returns to HEIRLOOM. Choosing goes to PLACEMENT.
# PLACEMENT: where the weapon goes; the PlacementPanel's own Back from its first step returns to
#            WEAPON, and its choice emits command_ready.
# The view stays at its step after emitting, so a rejection is shown where it was made.
## Which question the view asks.
enum Step {
	## Which heirloom.
	HEIRLOOM = 0,
	## Which recruit.
	RECRUIT = 1,
	## Which unit.
	UNIT = 2,
	## Which weapon.
	WEAPON = 3,
	## Where the weapon goes.
	PLACEMENT = 4,
}

## The heading over the three heirlooms.
@export var offer_title: String = "Choose a starting heirloom"

var _step: Step = Step.HEIRLOOM
var _session: CampaignSession = null
var _seat: int = 0
var _catalog: EffectCatalog.Index = null
var _offer: StartingOffer = null
var _option: int = StartingHeirloomCommand.SKIP
var _recruit: int = StartingHeirloomCommand.NO_CHOICE
var _weapon: int = StartingHeirloomCommand.NO_CHOICE

@onready var _title_label: Label = %Title
@onready var _question_label: Label = %Question
@onready var _cards: HBoxContainer = %Cards
@onready var _back_button: Button = %BackButton
@onready var _skip_button: Button = %SkipButton
@onready var _unit_step: VBoxContainer = %UnitStep
@onready var _unit_question: Label = %UnitQuestion
@onready var _units: UnitPicker = %UnitPicker
@onready var _weapons: WeaponPicker = %WeaponPicker
@onready var _status_label: Label = %Status
@onready var _placement: PlacementPanel = %PlacementPanel


func _ready() -> void:
	# ASSUMPTION: (P24 280) the title reads in the text token, as the board's does.
	_title_label.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.TEXT))
	_back_button.pressed.connect(step_back)
	_skip_button.pressed.connect(_on_skip_button_pressed)
	_units.unit_picked.connect(_on_unit_picker_unit_picked)
	_units.cancelled.connect(step_back)
	_weapons.weapon_picked.connect(_on_weapon_picker_weapon_picked)
	_weapons.cancelled.connect(step_back)
	_placement.placement_chosen.connect(_on_placement_panel_placement_chosen)
	_placement.cancelled.connect(_on_placement_panel_cancelled)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _offer == null:
		return
	if _step == Step.HEIRLOOM or _step == Step.PLACEMENT:
		return
	if not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	step_back()


## Opens on seat [param seat]'s offer in [param session]'s run, read with [param catalog] (null:
## the loaded one), at the three heirlooms. Shows nothing for a seat with no offer.
func open(session: CampaignSession, seat: int, catalog: EffectCatalog.Index = null) -> void:
	_session = session
	_seat = seat
	_catalog = catalog if catalog != null else EffectCatalog.index()
	var seat_run: SeatRun = null if session.run == null else session.run.seat_run(seat)
	_offer = StartingOffer.pending(seat_run)
	_show_heirlooms()


## Shows [param problem] where the choice was made, such as the reason a command was rejected.
func show_problem(problem: String) -> void:
	if _step == Step.PLACEMENT:
		_placement.show_problem(problem)
		return
	_status_label.text = problem


## Goes back one step: to the three heirlooms from a recruit, a weapon or an upgrade's unit, to
## the recruits from a replacement's unit. Does nothing at the three or while placing.
func step_back() -> void:
	match _step:
		Step.RECRUIT, Step.WEAPON:
			_show_heirlooms()
		Step.UNIT:
			if _bonus() == StartingHeirloomDefinition.Bonus.REPLACE:
				_show_recruits()
			else:
				_show_heirlooms()


## The step shown.
func get_step() -> Step:
	return _step


## The cards shown in a row (heirlooms, recruits or weapons), in offer order; empty in the other
## steps. For the screen and tests.
func get_cards() -> Array[Button]:
	var cards: Array[Button] = []
	if not _cards.visible:
		return cards
	for child: Node in _cards.get_children():
		if child is Button and not child.is_queued_for_deletion():
			cards.append(child as Button)
	return cards


## The Back button, for tests.
func get_back_button() -> Button:
	return _back_button


## The Skip button, for tests.
func get_skip_button() -> Button:
	return _skip_button


## The unit picker, for tests; shown in the UNIT step.
func get_unit_picker() -> UnitPicker:
	return _units


## The unit picker's question, such as "Which unit is upgraded?", for tests.
func get_unit_question() -> String:
	return _unit_question.text


## The weapon picker, for tests; shown in the WEAPON step.
func get_weapon_picker() -> WeaponPicker:
	return _weapons


## The placement panel, for tests.
func get_placement_panel() -> PlacementPanel:
	return _placement


## The status line, for tests.
func get_status_text() -> String:
	return _status_label.text


## Focuses the first card or choice the step offers, or Skip when every card is refused; returns
## whether one took it.
func focus_first() -> bool:
	for card: Button in get_cards():
		if not card.disabled:
			card.grab_focus()
			return true
	if _skip_button.is_visible_in_tree():
		_skip_button.grab_focus()
		return true
	if _unit_step.visible:
		return _units.focus_first()
	if _weapons.visible:
		return _weapons.focus_first()
	return false


func _show_heirlooms() -> void:
	_option = StartingHeirloomCommand.SKIP
	_recruit = StartingHeirloomCommand.NO_CHOICE
	_weapon = StartingHeirloomCommand.NO_CHOICE
	_title_label.text = offer_title
	_question_label.text = "Pick 1 of 3. Each is offered only now."
	_clear_cards()
	var every_refused: bool = true
	var options: Array[StartingOffer.Option] = []
	if _offer != null:
		options = _offer.options
	for index: int in options.size():
		var option: StartingOffer.Option = options[index]
		var problem: String = StartingOffer.option_problem(_session.run, _seat, option, _catalog)
		every_refused = every_refused and not problem.is_empty()
		var card: HeirloomOfferCard = HEIRLOOM_CARD_SCENE.instantiate()
		card.is_upright = true
		card.card_size = HEIRLOOM_CARD_SIZE
		_cards.add_child(card)
		var definition: StartingHeirloomDefinition = StartingOffer.definition_of(option, _catalog)
		card.show_heirloom(definition, option.heirloom_id, problem)
		# A refused card asks nothing next, so it has no tag; its reason says why.
		card.show_tag(_tag_of(option, definition) if problem.is_empty() else "")
		card.pressed.connect(_on_heirloom_card_pressed.bind(index))
		_open_tags_below(card)
	_skip_button.visible = every_refused and not options.is_empty()
	_enter(Step.HEIRLOOM, false)


func _show_recruits() -> void:
	_recruit = StartingHeirloomCommand.NO_CHOICE
	var option: StartingOffer.Option = _offer.options[_option]
	_title_label.text = _heirloom_name()
	_question_label.text = (
			"Choose the recruit, then the unit it replaces." if _bonus() == (
					StartingHeirloomDefinition.Bonus.REPLACE
			)
			else "Choose the recruit who joins the army."
	)
	_clear_cards()
	for index: int in option.recruits.size():
		var card: RecruitOfferCard = RECRUIT_CARD_SCENE.instantiate()
		_cards.add_child(card)
		card.show_recruit(option.recruits[index], _catalog)
		card.pressed.connect(_on_recruit_card_pressed.bind(index))
		_open_tags_below(card)
	_enter(Step.RECRUIT, true)


func _show_weapons() -> void:
	_weapon = StartingHeirloomCommand.NO_CHOICE
	var option: StartingOffer.Option = _offer.options[_option]
	_title_label.text = _heirloom_name()
	_question_label.text = "Choose the weapon, then where it goes."
	_clear_cards()
	var seat_run: SeatRun = _session.run.seat_run(_seat)
	var entries: Array[WeaponPickEntry] = []
	for index: int in option.weapons.size():
		var weapon: ItemPick.Offer = option.weapons[index]
		var definition: ItemDefinition = _catalog.item(weapon.definition_id)
		var entry: WeaponPickEntry = WeaponPickEntry.new(
				str(index), CombatResultsModel.item_name(definition, weapon.definition_id),
				EventScreenModel.weapon_profile(definition as WeaponDefinition)
		)
		entry.icon = null if definition == null else definition.icon
		entry.tip_text = _effect_text(definition)
		entry.tip_footer = _wielders_text(definition, seat_run)
		entries.append(entry)
	_enter(Step.WEAPON, false)
	_weapons.show_weapons(entries)
	_weapons.focus_first()


func _show_units() -> void:
	var is_replacing: bool = _bonus() == StartingHeirloomDefinition.Bonus.REPLACE
	_title_label.text = _heirloom_name()
	_question_label.text = ""
	_clear_cards()
	var seat_run: SeatRun = _session.run.seat_run(_seat)
	var eligible: PackedStringArray = StartingOffer.eligible_units(
			_session.run, _seat, _catalog, is_replacing
	)
	_enter(Step.UNIT, false)
	if is_replacing:
		var recruit: RecruitOffer = _offer.options[_option].recruits[_recruit]
		_unit_question.text = REPLACE_QUESTION % [
			RecruitOfferCard.title_of(recruit.unit, _catalog),
			GuildhallModel.brought_weapon(recruit, _catalog),
		]
	else:
		_unit_question.text = UPGRADE_QUESTION
	var previews: Dictionary[String, String] = {}
	if not is_replacing:
		previews = UpgradePreviewModel.lines_for(seat_run, _catalog, eligible)
	var entries: Array[UnitPickEntry] = []
	for unit: UnitInstance in seat_run.army:
		var refusal: String = CANT_LEAVE if is_replacing else CANT_UPGRADE
		var entry: UnitPickEntry = UnitPickEntry.new(
				unit.instance_id, unit.unit_type_id,
				CombatResultsModel.unit_name(_session.ids, seat_run, unit.instance_id, _catalog),
				EventScreenModel.unit_detail(unit, seat_run, _catalog),
				"" if eligible.has(unit.instance_id) else refusal
		)
		entry.max_hp = EventOutcome.max_hp(unit, _catalog)
		entry.hp = EventOutcome.current_hp(unit, entry.max_hp)
		var preview: String = previews.get(unit.instance_id, "")
		entry.preview = preview
		entries.append(entry)
	_units.show_units(entries)
	_units.focus_first()


# Shows step: the card row with Back when has_back (else Skip only as _show_heirlooms set it), or
# the unit column; links the row and focuses its first card.
func _enter(step: Step, has_back: bool) -> void:
	_step = step
	_status_label.text = ""
	var is_row: bool = step == Step.HEIRLOOM or step == Step.RECRUIT
	_cards.visible = is_row
	_back_button.visible = is_row and has_back
	if step != Step.HEIRLOOM:
		_skip_button.visible = false
	_unit_step.visible = step == Step.UNIT
	_weapons.visible = step == Step.WEAPON
	if is_row:
		_link_row()
		_avoid_other_choices()
		focus_first.call_deferred()
	step_changed.emit(step)


# The enabled cards then Back or Skip as one row: left and right step along it and stop at its
# ends; up and down stay put.
func _link_row() -> void:
	var row: Array[Control] = []
	for card: Button in get_cards():
		if not card.disabled:
			row.append(card)
	for button: Button in [_back_button, _skip_button]:
		if button.visible:
			row.append(button)
	for i: int in row.size():
		var control: Control = row[i]
		var self_path: NodePath = control.get_path_to(control)
		control.focus_neighbor_left = control.get_path_to(row[maxi(i - 1, 0)])
		control.focus_neighbor_right = control.get_path_to(row[mini(i + 1, row.size() - 1)])
		control.focus_neighbor_top = self_path
		control.focus_neighbor_bottom = self_path
		control.focus_previous = control.focus_neighbor_left
		control.focus_next = control.focus_neighbor_right


# A keyword column beside a card in the row would cover its neighbours: every text on card opens
# its column under the card instead.
func _open_tags_below(card: Button) -> void:
	for node: Node in card.find_children("*", "RichTextLabel", true, false):
		var text: EffectText = node as EffectText
		if text != null:
			# ASSUMPTION: under the card, else over it; the playtest note asks only that no tag
			# covers another choice.
			text.tooltip_placement = EffectText.TooltipPlacement.BELOW


# Every text on each card in the row keeps its keyword column off the row's other cards and off
# Back and Skip: where under or over its card would cover one (a tall column), it takes another
# side, which the row's gaps leave room for (_space_for_tags).
func _avoid_other_choices() -> void:
	var cards: Array[Button] = get_cards()
	_space_for_tags(cards)
	for card: Button in cards:
		var others: Array[Control] = [_back_button, _skip_button]
		for other: Button in cards:
			if other != card:
				others.append(other)
		for node: Node in card.find_children("*", "RichTextLabel", true, false):
			var text: EffectText = node as EffectText
			if text != null:
				text.tooltip_avoid = others


# Widens the gaps between cards so a keyword column as wide as a tooltip can be, lined up with
# either edge of its card and a tooltip gap to spare, clears the card's neighbours. A column wider
# than its card and too tall to fit over or under the row otherwise has no spot clear of both.
# Only ever widens, so a later row keeps the widest gap any row needed.
func _space_for_tags(cards: Array[Button]) -> void:
	var text: EffectText = null
	var narrowest: float = INF
	for card: Button in cards:
		narrowest = minf(narrowest, card.get_combined_minimum_size().x)
		for node: Node in card.find_children("*", "RichTextLabel", true, false):
			if text == null and node is EffectText and (node as EffectText).tooltip_scene != null:
				text = node as EffectText
	if text == null:
		return
	var tooltip: KeywordTooltip = text.tooltip_scene.instantiate() as KeywordTooltip
	if tooltip == null:
		return
	var column: float = tooltip.max_width
	tooltip.free()
	var needed: int = ceili(column - narrowest + text.tooltip_gap)
	var gap: int = _cards.get_theme_constant(&"separation")
	if needed > gap:
		_cards.add_theme_constant_override(&"separation", needed)


# The tag under option's card: what taking it asks next, by its bonus. Empty for none, and for an
# offer of no weapons or recruits, which its refusal explains.
func _tag_of(option: StartingOffer.Option, definition: StartingHeirloomDefinition) -> String:
	if definition == null:
		return ""
	match definition.bonus:
		StartingHeirloomDefinition.Bonus.UPGRADE:
			return UPGRADE_TAG
		StartingHeirloomDefinition.Bonus.WEAPON:
			return "" if option.weapons.is_empty() else WEAPON_TAG % [option.weapons.size()]
		StartingHeirloomDefinition.Bonus.RECRUIT:
			return "" if option.recruits.is_empty() else RECRUIT_TAG % [option.recruits.size()]
		StartingHeirloomDefinition.Bonus.REPLACE:
			return "" if option.recruits.is_empty() else REPLACE_TAG % [option.recruits.size()]
	return ""


# definition's effect lines, keywords plain, for a weapon row's tip.
func _effect_text(definition: ItemDefinition) -> String:
	if definition == null:
		return ""
	var lines: PackedStringArray = []
	for line: String in definition.describe_marked():
		lines.append(EffectTerms.plain_text(line))
	return "\n".join(lines)


# Who in seat_run's army can wield definition, by name, for a weapon row's tip footer.
func _wielders_text(definition: ItemDefinition, seat_run: SeatRun) -> String:
	var names: PackedStringArray = []
	for unit: UnitInstance in ItemUsableBy.wielders(definition, seat_run, _catalog):
		names.append(
				CombatResultsModel.unit_name(_session.ids, seat_run, unit.instance_id, _catalog)
		)
	return "" if names.is_empty() else WIELDERS_FORMAT % [", ".join(names)]


func _clear_cards() -> void:
	for child: Node in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()


func _bonus() -> StartingHeirloomDefinition.Bonus:
	var definition: StartingHeirloomDefinition = (
			null if _option == StartingHeirloomCommand.SKIP
			else StartingOffer.definition_of(_offer.options[_option], _catalog)
	)
	return StartingHeirloomDefinition.Bonus.NONE if definition == null else definition.bonus


func _heirloom_name() -> String:
	var option: StartingOffer.Option = _offer.options[_option]
	var definition: StartingHeirloomDefinition = StartingOffer.definition_of(option, _catalog)
	return option.heirloom_id if definition == null else definition.display_name


# The command for what is chosen so far, with unit_id (empty: none) and placement (null: none).
func _emit(unit_id: String = "", placement: ItemPlacement = null) -> void:
	var command: StartingHeirloomCommand = StartingHeirloomCommand.new(_seat, _option)
	command.recruit = _recruit
	command.weapon = _weapon
	command.unit_id = unit_id
	command.placement = placement
	command.catalog = _catalog
	command_ready.emit(command)


func _on_heirloom_card_pressed(index: int) -> void:
	_option = index
	match _bonus():
		StartingHeirloomDefinition.Bonus.RECRUIT, StartingHeirloomDefinition.Bonus.REPLACE:
			_show_recruits()
		StartingHeirloomDefinition.Bonus.WEAPON:
			_show_weapons()
		StartingHeirloomDefinition.Bonus.UPGRADE:
			_show_units()
		_:
			_emit()


func _on_recruit_card_pressed(index: int) -> void:
	_recruit = index
	if _bonus() == StartingHeirloomDefinition.Bonus.REPLACE:
		_show_units()
		return
	_emit()


func _on_weapon_picker_weapon_picked(weapon_id: String) -> void:
	var index: int = weapon_id.to_int()
	_weapon = index
	var weapon: ItemPick.Offer = _offer.options[_option].weapons[index]
	_enter(Step.PLACEMENT, false)
	_placement.open(
			_session.run.seat_run(_seat), _catalog.item(weapon.definition_id),
			weapon.definition_id, _catalog, _session.ids
	)


func _on_unit_picker_unit_picked(unit_id: String) -> void:
	_emit(unit_id)


func _on_placement_panel_placement_chosen(placement: ItemPlacement) -> void:
	_emit("", placement)


func _on_placement_panel_cancelled() -> void:
	_placement.close()
	_show_weapons()


func _on_skip_button_pressed() -> void:
	_option = StartingHeirloomCommand.SKIP
	_emit()
