# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     event_screen_model.gd
# Author:
# Created:  November 19, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name EventScreenModel
extends RefCounted
## The words and choices the event screen shows, read from an [EventView] and the run: each
## option's rolled parts and named curse, the steps a chosen option asks for (a pick, the unit
## that leaves a full army and where its items go, item placements, a rune to discard), every
## chooser's entries and hand-over place with why each is greyed out, and the outcome summary.
## Option and summary lines mark their keywords for an [EffectText]
## ([method EffectTerms.plain_text] gives the words alone).
##
## Static and read-only: it reads only what it is handed and changes nothing. The summary is
## built from saved state alone (the option, its rolls and the team's votes), so the one shown
## after a quit and Continue is the one shown before it. Never instantiated.
##
## @tutorial(Events): docs/design/events.md

## A modified item's name (items.md, Modified items).
const INFUSED_FORMAT: String = "Infused %s"

## The hand-over's RECRUIT button for a revived unit ([HandOverRow.place_names]); a recruit's
## keeps the Guildhall's.
const REVIVED_PLACE: String = "Revived"

## The hand-over's word for the unit joining, in its reasons and notes: a recruit, then a revived
## unit.
const RECRUIT_NOUN: String = "recruit"
const REVIVED_NOUN: String = "revived unit"

## Each option card's tag for the step choosing it opens, by [enum EventOutcome.Chooser]
## ([method pick_tag]).
const PICK_TAGS: Dictionary[EventOutcome.Chooser, String] = {
	EventOutcome.Chooser.UNIT: "Pick a unit",
	EventOutcome.Chooser.WEAPON: "Pick a weapon",
	EventOutcome.Chooser.FALLEN_UNIT: "Pick a fallen unit",
}

## The option card's tag when choosing it asks which unit leaves a full army.
const LEAVING_TAG: String = "Pick who makes room"

## The option card's tag when choosing it asks where a new item goes.
const PLACE_TAG: String = "Choose where it goes"

## The outcome's line over a solo seat's option ([method outcome_kicker]).
const CHOSE_KICKER: String = "You chose"  # ASSUMPTION: (P24 242)

## A unit's level and HP on a picker row ([method unit_detail]).
const UNIT_DETAIL_FORMAT: String = "Lv %d · HP %d / %d"

## The commander's line on a picker row, in place of its level.
const COMMANDER_DETAIL_FORMAT: String = "Commander · HP %d / %d"

## A fallen unit's line on the revive pick: its level, and the HP it returns with of its max.
const FALLEN_DETAIL_FORMAT: String = "Lv %d · returns at HP %d / %d"

## A weapon's profile on a picker row ([method weapon_profile]).
const WEAPON_PROFILE_FORMAT: String = "%s · Dmg %d · Hit %d · Crit %d · Rng %s · Wt %d"

## Where a weapon in the convoy is, on the weapon pick.
const CONVOY_HOLDER: String = "Convoy"


## The lines [param shown] adds under its text on its card ([param is_done] false) or in the
## summary once taken (true): each block's rolled or named item, rune and heirloom and rolled
## recruit by name, then its curse with its tier and effect, keywords marked. [param seat_run]
## tells a rune gained with every slot full.
static func option_lines(
		shown: EventView.OptionView,
		seat_run: SeatRun,
		catalog: EffectCatalog.Index,
		is_done: bool = false
) -> PackedStringArray:
	var lines: PackedStringArray = []
	var verb: String = "Gained" if is_done else "Gain"
	for index: int in shown.option.outcomes.size():
		var outcome: EventOutcome = shown.option.outcomes[index]
		if outcome is ItemGrantOutcome:
			var item_id: String = granted_item(shown.option, index, shown.rolls)
			var item: ItemDefinition = catalog.item(item_id)
			lines.append("%s %s (%s)" % [
				verb, CombatResultsModel.item_name(item, item_id),
				CombatResultsModel.item_details(item).get_slice("\n", 0),
			])
		elif outcome is RuneOutcome:
			var rune_id: String = _granted_rune(outcome as RuneOutcome, index, shown.rolls)
			var rune_name: String = _carrier_name(catalog.rune(rune_id), rune_id)
			lines.append("%s the rune %s" % [verb, rune_name])
			if not is_done and seat_run != null and not has_free_rune_slot(seat_run):
				lines.append("Every rune slot is full: you discard one for it.")
		elif outcome is HeirloomOutcome:
			var heirloom_id: String = _granted_heirloom(
					outcome as HeirloomOutcome, index, shown.rolls
			)
			lines.append("%s the heirloom %s" % [
				verb, _described(catalog.heirloom(heirloom_id), heirloom_id),
			])
		elif outcome is RecruitOutcome:
			# Only a rolled recruit: a named one is in the option's own words.
			var recruit: RecruitOutcome = outcome as RecruitOutcome
			if shown.rolls.picks.has(index):
				lines.append("%s %s" % [
					"Recruited:" if is_done else "Recruit:",
					_recruit_title(recruit, index, shown.rolls, catalog),
				])
	if not shown.curse_id.is_empty():
		lines.append(curse_line(shown.curse_id, catalog, is_done))
	return lines


## The curse [param curse_id] as an option names it before it is chosen ([param is_done] false)
## or once taken, its effect's keywords marked: [code]Curse: Haunted (Minor curse). Phase Start:
## ...[/code].
static func curse_line(
		curse_id: String, catalog: EffectCatalog.Index, is_done: bool = false
) -> String:
	var curse: CurseDefinition = catalog.curse(curse_id)
	var tier: String = "" if curse == null or curse.tier.is_empty() else curse.tier.capitalize()
	var effect: String = "" if curse == null else " ".join(curse.describe_marked())
	var line: String = "%s: %s (%s curse). %s" % [
		"Cursed" if is_done else "Curse", _carrier_name(curse, curse_id), tier, effect,
	]
	return line.strip_edges()


## The content id of the item the block at [param index] of [param option] gives: its named
## item, or the one [param rolls] drew. Empty for a block that gives no item.
static func granted_item(option: EventOption, index: int, rolls: EventRolls) -> String:
	var grant: ItemGrantOutcome = option.outcomes[index] as ItemGrantOutcome
	if grant == null:
		return ""
	return grant.item_id if grant.random == ItemGrantOutcome.RandomItem.NONE else rolls.pick(index)


## The indices of [param option]'s item-granting blocks, in order: each asks where its item goes.
static func item_blocks(option: EventOption) -> PackedInt32Array:
	var found: PackedInt32Array = []
	for index: int in option.outcomes.size():
		if option.outcomes[index] is ItemGrantOutcome:
			found.append(index)
	return found


## Whether choosing [param option] asks [param seat_run] which rune to discard: it gives a rune
## and every slot is full.
static func needs_rune_discard(option: EventOption, seat_run: SeatRun) -> bool:
	if has_free_rune_slot(seat_run):
		return false
	for outcome: EventOutcome in option.outcomes:
		if outcome is RuneOutcome:
			return true
	return false


## Whether [param seat_run] has an empty rune slot.
static func has_free_rune_slot(seat_run: SeatRun) -> bool:
	for slot: SeatRun.RuneSlot in seat_run.rune_slots:
		if slot.is_empty():
			return true
	return false


## The question a chooser of [param kind] asks for the option [param option_title].
static func chooser_question(kind: EventOutcome.Chooser, option_title: String) -> String:
	match kind:
		EventOutcome.Chooser.UNIT:
			return "%s: which unit?" % [option_title]
		EventOutcome.Chooser.WEAPON:
			return "%s: which weapon?" % [option_title]
		EventOutcome.Chooser.FALLEN_UNIT:
			return "%s: which fallen unit returns?" % [option_title]
	return option_title


## The entries the chooser of option [param option_index] of [param event] lists for
## [param seat] of [param run], each greyed out with its own block's reason: the living units,
## the fallen ones, or the weapons on living units (a showing default as "Simple Sword (default)")
## then in the convoy. A full army greys no fallen unit: [method leaving_entries] asks which unit
## makes room next. Empty for no chooser.
static func chooser_entries(
		run: CampaignRunState,
		seat: int,
		event: EventDefinition,
		option_index: int,
		catalog: EffectCatalog.Index
) -> Array[Entry]:
	var entries: Array[Entry] = []
	var seat_run: SeatRun = run.seat_run(seat)
	var option: EventOption = event.options[option_index]
	match option.chooser():
		EventOutcome.Chooser.UNIT, EventOutcome.Chooser.FALLEN_UNIT:
			var is_fallen: bool = option.chooser() == EventOutcome.Chooser.FALLEN_UNIT
			var units: Array[UnitInstance] = seat_run.fallen if is_fallen else seat_run.army
			for unit: UnitInstance in units:
				var choice: EventChoice = EventChoice.new(unit.instance_id)
				var shown: String = unit_text(unit, catalog, is_fallen)
				var reason: String = _pick_reason(run, seat, event, option_index, catalog, choice)
				var entry: Entry = Entry.new(unit.instance_id, shown, reason.replace(
						unit.instance_id, title_of(unit, catalog)
				))
				_describe_unit(entry, unit, seat_run, catalog)
				if is_fallen:
					var unit_max: int = EventOutcome.max_hp(unit, catalog)
					entry.detail = FALLEN_DETAIL_FORMAT % [
						unit.level, revive_hp(option, unit_max), unit_max,
					]
				else:
					entry.preview = stat_preview(option, unit, catalog)
				entries.append(entry)
		EventOutcome.Chooser.WEAPON:
			for item_id: String in _weapon_ids(seat_run, catalog):
				var choice: EventChoice = EventChoice.new("", item_id)
				var item_name: String = _weapon_name(seat_run, item_id, catalog)
				var reason: String = _pick_reason(run, seat, event, option_index, catalog, choice)
				var place: String = _holder_text(seat_run, item_id, catalog)
				var entry: Entry = Entry.new(
						item_id, "%s, %s" % [item_name, place], reason.replace(item_id, item_name)
				)
				entry.holder_text = place
				_describe_weapon(entry, seat_run, item_id, catalog)
				var holder: UnitInstance = ItemPlacement.showing_default_of(seat_run, item_id)
				if holder != null:
					entry.default_weapon = holder.default_weapon(catalog)
				entries.append(entry)
	return entries


## Whether choosing [param option] asks [param seat_run] which unit leaves the army: a block
## brings a unit in (a recruit, a revived unit) and the army is full
## ([method RunOperations.max_army_size], read with [param catalog]).
static func needs_leaving_unit(
		option: EventOption, seat_run: SeatRun, catalog: EffectCatalog.Index
) -> bool:
	if seat_run.army.size() < RunOperations.max_army_size(seat_run, catalog):
		return false
	for outcome: EventOutcome in option.outcomes:
		if outcome is RecruitOutcome or outcome is ReviveOutcome:
			return true
	return false


## The question the leaving step asks for the option [param option_title], with
## [param seat_run]'s army size; where its items go is asked next ([method hand_over_question]).
static func leaving_question(
		option_title: String, seat_run: SeatRun, catalog: EffectCatalog.Index
) -> String:
	return "%s: the army is full (%d of %d). Which unit leaves?" % [
		option_title, seat_run.army.size(), RunOperations.max_army_size(seat_run, catalog),
	]


## The living units of [param seat] of [param run] that the leaving step lists, in roster order,
## each with its level and HP ([method leaving_text]); the commander is greyed out with
## [method EventHandOver.leave_problem]'s reason. A full convoy greys none: the hand-over can
## scrap.
static func leaving_entries(
		run: CampaignRunState, seat: int, catalog: EffectCatalog.Index
) -> Array[Entry]:
	var entries: Array[Entry] = []
	var seat_run: SeatRun = run.seat_run(seat)
	for unit: UnitInstance in seat_run.army:
		var reason: String = EventHandOver.leave_problem(run, seat, unit.instance_id)
		var entry: Entry = Entry.new(
				unit.instance_id, leaving_text(unit, catalog),
				reason.replace(unit.instance_id, title_of(unit, catalog))
		)
		_describe_unit(entry, unit, seat_run, catalog)
		entries.append(entry)
	return entries


## The unit option [param option_index] of [param event] brings into [param seat]'s army with the
## picks in [param choice], as it would join now ([method EventOutcome.joining]); null when it
## brings none or the unit isn't known yet.
static func joining(
		run: CampaignRunState,
		seat: int,
		event: EventDefinition,
		option_index: int,
		choice: EventChoice,
		catalog: EffectCatalog.Index
) -> RecruitOffer:
	var ctx: EventContext = EventContext.of(
			run, seat, event, option_index, catalog, null, null, choice
	)
	var option: EventOption = event.options[option_index]
	for index: int in option.outcomes.size():
		var found: RecruitOffer = option.outcomes[index].joining(ctx, index)
		if found != null:
			return found
	return null


## Whether [param option] brings a unit back from the fallen rather than recruiting one: the
## hand-over then names the unit joining [constant REVIVED_PLACE] and [constant REVIVED_NOUN].
static func is_revive(option: EventOption) -> bool:
	for outcome: EventOutcome in option.outcomes:
		if outcome is ReviveOutcome:
			return true
	return false


## The question the hand-over step asks when [param leaving] leaves [param seat_run]'s army for
## [param joining] (null while it isn't known), named for [param catalog]:
## [code]Fighter leaves for Steady (+1) Archer. Where does each of its items go?[/code].
static func hand_over_question(
		leaving: UnitInstance, joining: RecruitOffer, catalog: EffectCatalog.Index
) -> String:
	var newcomer: String = "the recruit" if joining == null else title_of(joining.unit, catalog)
	return "%s leaves for %s. Where does each of its items go?" % [
		title_of(leaving, catalog), newcomer,
	]


## The name of [param leaving]'s item [param item_id] on its hand-over row, with whose it is:
## [code]Iron Axe (Fighter's)[/code].
static func hand_over_item_name(
		seat_run: SeatRun, leaving: UnitInstance, item_id: String, catalog: EffectCatalog.Index
) -> String:
	var item: ItemInstance = seat_run.items.get(item_id, null)
	var item_name: String = item_id if item == null else held_item_name(item, catalog)
	return "%s (%s's)" % [item_name, title_of(leaving, catalog)]


## Why [param leaving]'s item [param item_id] can't go to each place now, given the rest of
## [param hand_over], by [enum Guildhall.HandOver], as the Guildhall greys them: onto
## [param joining] (called the [param joining_noun]) while it isn't known, a weapon it can't use,
## or one whose own item in the slot the convoy has no room for; into a full convoy. Scrap never
## is.
static func hand_over_refusals(
		seat_run: SeatRun,
		leaving: UnitInstance,
		joining: RecruitOffer,
		hand_over: Dictionary[String, int],
		item_id: String,
		joining_noun: String,
		catalog: EffectCatalog.Index
) -> Dictionary[int, String]:
	var refusals: Dictionary[int, String] = {}
	var place: int = EventHandOver.place_of(hand_over, item_id)
	var item: ItemInstance = seat_run.items.get(item_id, null)
	var definition: ItemDefinition = null if item == null else catalog.item(item.definition_id)
	var room: int = ItemPlacement.convoy_capacity(seat_run, catalog) - seat_run.convoy.size()
	var on_joining: Dictionary[String, int] = hand_over.duplicate()
	on_joining[item_id] = Guildhall.HandOver.RECRUIT
	if joining == null:
		refusals[Guildhall.HandOver.RECRUIT] = "who joins isn't known yet"
	elif definition == null or not EventHandOver.can_take(joining, definition, catalog):
		refusals[Guildhall.HandOver.RECRUIT] = "the %s can't use it" % [joining_noun]
	elif (
			place != Guildhall.HandOver.RECRUIT
			and EventHandOver.convoy_count(seat_run, leaving, joining, on_joining, catalog) > room
	):
		var own: String = ItemPlacement.item_in(joining.unit, ItemPlacement.slot_for(definition))
		refusals[Guildhall.HandOver.RECRUIT] = "the convoy has no room for its %s" % [
			_own_item_name(seat_run, joining, own, catalog),
		]
	var to_convoy: int = EventHandOver.convoy_count(seat_run, leaving, joining, hand_over, catalog)
	if place != Guildhall.HandOver.CONVOY and to_convoy >= room:
		refusals[Guildhall.HandOver.CONVOY] = "the convoy is full (%d of %d)" % [
			seat_run.convoy.size() + to_convoy, ItemPlacement.convoy_capacity(seat_run, catalog),
		]
	return refusals


## The lines under the hand-over's rows: each of [param joining]'s own items that
## [param hand_over] moves to the convoy, as [code]The recruit's Simple Bow goes to the
## convoy.[/code] ([param joining_noun] names the unit joining).
static func hand_over_notes(
		seat_run: SeatRun,
		leaving: UnitInstance,
		joining: RecruitOffer,
		hand_over: Dictionary[String, int],
		joining_noun: String,
		catalog: EffectCatalog.Index
) -> PackedStringArray:
	var lines: PackedStringArray = []
	for own: String in EventHandOver.displaced(seat_run, leaving, joining, hand_over, catalog):
		lines.append("The %s's %s goes to the convoy." % [
			joining_noun, _own_item_name(seat_run, joining, own, catalog),
		])
	return lines


## [param unit] as the leaving step lists it: [code]Steady (+1) Archer, level 3, HP 14 / 18[/code].
static func leaving_text(unit: UnitInstance, catalog: EffectCatalog.Index) -> String:
	var unit_max: int = EventOutcome.max_hp(unit, catalog)
	return "%s, level %d, HP %d / %d" % [
		title_of(unit, catalog), unit.level, EventOutcome.current_hp(unit, unit_max), unit_max,
	]


## [param seat_run]'s rune slots as a chooser lists them to discard one, by slot index.
static func rune_entries(seat_run: SeatRun, catalog: EffectCatalog.Index) -> Array[Entry]:
	var entries: Array[Entry] = []
	for index: int in seat_run.rune_slots.size():
		var slot: SeatRun.RuneSlot = seat_run.rune_slots[index]
		var rune_name: String = _carrier_name(catalog.rune(slot.definition_id), slot.definition_id)
		entries.append(Entry.new(str(index), "Discard %s" % [rune_name], ""))
	return entries


## The summary of [param view]'s chosen option for its seat: its text, what it gave by name (its
## curse with tier and effect, keywords marked), the team's draw, a surprise combat, or the seats
## still choosing by name ([method seat_names], escaped, so a Steam name shows as written). Empty
## with none chosen.
static func summary_lines(
		view: EventView, seat_run: SeatRun, catalog: EffectCatalog.Index
) -> PackedStringArray:
	var lines: PackedStringArray = []
	if not view.is_open() or view.chosen == EventRunState.NO_OPTION:
		return lines
	var shown: EventView.OptionView = view.options[view.chosen]
	if not shown.option.text.is_empty():
		lines.append(shown.option.text)
	lines.append_array(option_lines(shown, seat_run, catalog, true))
	if view.is_team_vote:
		lines.append(outcome_kicker(view))
	var notice: String = outcome_notice(view)
	if not notice.is_empty():
		lines.append(notice)
	elif not view.is_finished:
		lines.append(waiting_line(view, true))
	return lines


## The line over the chosen option's title on the outcome: in a team vote
## [code]The team drew it with 2 of 2 votes.[/code], else [constant CHOSE_KICKER]. Empty with none
## chosen.
static func outcome_kicker(view: EventView) -> String:
	if not view.is_open() or view.chosen == EventRunState.NO_OPTION:
		return ""
	if not view.is_team_vote:
		return CHOSE_KICKER
	return "The team drew it with %d of %d votes." % [
		view.options[view.chosen].vote_count, view.votes.size(),
	]


## The outcome's notice: a surprise combat waiting for Fight; empty with none.
static func outcome_notice(view: EventView) -> String:
	if not view.is_combat_pending:
		return ""
	return "A surprise combat begins: a Standard combat, with its full rewards."


## Who the team still waits on, [code]Waiting for Player 2 to choose.[/code], the names escaped
## for marked text when [param is_marked] ([method seat_names]); empty once every seat has chosen.
static func waiting_line(view: EventView, is_marked: bool = false) -> String:
	var waiting: PackedInt32Array = view.seats_still_choosing()
	if view.is_finished or waiting.is_empty():
		return ""
	var names: String = seat_names(waiting)
	return "Waiting for %s to choose." % [EffectTerms.escape(names) if is_marked else names]


## The tag on [param option]'s card naming the step choosing it opens for [param seat_run]: a
## pick ([constant PICK_TAGS]), the unit that makes room ([constant LEAVING_TAG]), or where a new
## item goes ([constant PLACE_TAG]). Empty when choosing it asks nothing more.
static func pick_tag(
		option: EventOption, seat_run: SeatRun, catalog: EffectCatalog.Index
) -> String:
	var chooser: EventOutcome.Chooser = option.chooser()
	if PICK_TAGS.has(chooser):
		return PICK_TAGS[chooser]
	if seat_run != null and needs_leaving_unit(option, seat_run, catalog):
		return LEAVING_TAG
	if not item_blocks(option).is_empty():
		return PLACE_TAG
	return ""


## What [param option]'s stat blocks on its chosen unit would make of [param unit]'s stats, as
## the unit pick previews it: [code]MGT 5 → 7 · Max HP 23 → 19[/code]. Max HP never goes below
## [constant StatOutcome.MIN_MAX_HP]. Empty when it changes no stat of a chosen unit.
static func stat_preview(
		option: EventOption, unit: UnitInstance, catalog: EffectCatalog.Index
) -> String:
	var parts: PackedStringArray = []
	var stats: StatSheet = unit.stats(catalog)
	for outcome: EventOutcome in option.outcomes:
		var change: StatOutcome = outcome as StatOutcome
		if change == null or change.target != EventOutcome.Target.CHOSEN or change.amount == 0:
			continue
		if not CombatValue.PERMANENT_KEYS.has(change.stat):
			continue
		var before: int = stats.get_int(CombatValue.PERMANENT_KEYS[change.stat])
		var after: int = before + change.amount
		if change.stat == CombatValue.Stat.HP:
			after = maxi(after, StatOutcome.MIN_MAX_HP)
		parts.append("%s %d → %d" % [_stat_name(change.stat), before, after])
	return " · ".join(parts)


## [param unit]'s line on a picker row: [constant UNIT_DETAIL_FORMAT], or the commander's
## [constant COMMANDER_DETAIL_FORMAT] for [param seat_run]'s commander.
static func unit_detail(
		unit: UnitInstance, seat_run: SeatRun, catalog: EffectCatalog.Index
) -> String:
	var unit_max: int = EventOutcome.max_hp(unit, catalog)
	var hp: int = EventOutcome.current_hp(unit, unit_max)
	if seat_run != null and unit.instance_id == seat_run.commander_id:
		return COMMANDER_DETAIL_FORMAT % [hp, unit_max]
	return UNIT_DETAIL_FORMAT % [unit.level, hp, unit_max]


## [param weapon]'s profile on a picker row: [code]Lance · Dmg 4 · Hit 85 · Crit 0 · Rng 1 · Wt
## 8[/code], from its definition. Empty for null.
static func weapon_profile(weapon: WeaponDefinition) -> String:
	if weapon == null:
		return ""
	var reach: String = (
			str(weapon.range_min) if weapon.range_min == weapon.range_max
			else "%d-%d" % [weapon.range_min, weapon.range_max]
	)
	return WEAPON_PROFILE_FORMAT % [
		weapon.weapon_type.capitalize(), weapon.damage, weapon.hit, weapon.crit, reach,
		weapon.weight,
	]


## The HP a fallen unit of max HP [param unit_max] returns with through [param option]'s revive
## block ([method ReviveOutcome.returning_hp]); [param unit_max] when it has none.
static func revive_hp(option: EventOption, unit_max: int) -> int:
	for outcome: EventOutcome in option.outcomes:
		var revive: ReviveOutcome = outcome as ReviveOutcome
		if revive != null:
			return revive.returning_hp(unit_max)
	return unit_max


## [param seats] by name ([method CampaignLink.seat_name]), in order, as a sentence lists them:
## [code]Player 2[/code], [code]Player 2 and Player 3[/code], [code]Player 2, Player 3 and
## Player 4[/code].
static func seat_names(seats: PackedInt32Array) -> String:
	var names: PackedStringArray = []
	for seat: int in seats:
		names.append(CampaignLink.seat_name(seat))
	if names.size() < 2:
		return "".join(names)
	return "%s and %s" % [", ".join(names.slice(0, names.size() - 1)), names[names.size() - 1]]


## [param item]'s name as the screen shows it: "Infused <name>" once modified (items.md).
static func held_item_name(item: ItemInstance, catalog: EffectCatalog.Index) -> String:
	var shown_name: String = CombatResultsModel.item_name(
			catalog.item(item.definition_id), item.instance_id
	)
	return INFUSED_FORMAT % [shown_name] if item.is_modified() else shown_name


## [param unit]'s name as a chooser lists it, with its HP: [code]Steady (+1) Archer, HP 14 / 18
## [/code]; a fallen one ([param is_fallen]) shows its max HP alone.
static func unit_text(
		unit: UnitInstance, catalog: EffectCatalog.Index, is_fallen: bool = false
) -> String:
	var unit_max: int = EventOutcome.max_hp(unit, catalog)
	if is_fallen:
		return "%s, fallen (max HP %d)" % [title_of(unit, catalog), unit_max]
	return "%s, HP %d / %d" % [
		title_of(unit, catalog), EventOutcome.current_hp(unit, unit_max), unit_max,
	]


## [param unit]'s name: its prefix, type and upgrade ([method RecruitOfferCard.title_of]).
static func title_of(unit: UnitInstance, catalog: EffectCatalog.Index) -> String:
	return RecruitOfferCard.title_of(unit, catalog)


# Why choice can't be picked for the option: the first refusal among the option's blocks that ask
# for a pick, nothing else. A full army isn't one (the revive validates its join last): the
# leaving step names the unit that makes room. Changes nothing. The stream is never drawn from
# (validation draws nothing); the prefix re-roll only checks that one is there.
static func _pick_reason(
		run: CampaignRunState,
		seat: int,
		event: EventDefinition,
		option_index: int,
		catalog: EffectCatalog.Index,
		choice: EventChoice
) -> String:
	var ctx: EventContext = EventContext.of(
			run, seat, event, option_index, catalog, null, RngStream.new(0), choice
	)
	var full_army: String = EventOutcome.join_problem(ctx)
	var option: EventOption = event.options[option_index]
	for index: int in option.outcomes.size():
		var outcome: EventOutcome = option.outcomes[index]
		if outcome != null and outcome.chooser() != EventOutcome.Chooser.NONE:
			var problem: String = outcome.validate(ctx, index)
			if not problem.is_empty() and problem != full_army:
				return problem
	return ""


# Ids of seat_run's weapons and staves: on living units in roster order, a showing default by its
# id, then in the convoy.
static func _weapon_ids(seat_run: SeatRun, catalog: EffectCatalog.Index) -> PackedStringArray:
	var held: PackedStringArray = []
	for unit: UnitInstance in seat_run.army:
		# A showing default is listed before the unit's items, so a new run can pick one to modify;
		# the chooser draws it greyed with its tag (Entry.default_weapon).
		if unit.weapon_id.is_empty() and unit.default_weapon(catalog) != null:
			held.append(InstanceIdAllocator.default_weapon_id(unit.instance_id))
		held.append_array(unit.item_ids())
	held.append_array(seat_run.convoy)
	var found: PackedStringArray = []
	for item_id: String in held:
		var item: ItemInstance = seat_run.items.get(item_id, null)
		if item == null:
			if ItemPlacement.showing_default_of(seat_run, item_id) != null:
				found.append(item_id)
		elif catalog.item(item.definition_id) is WeaponDefinition:
			found.append(item_id)
	return found


# The weapon chooser's name for item_id: a held item's ([method held_item_name]), or a showing
# default's weapon name with "(default)".
static func _weapon_name(
		seat_run: SeatRun, item_id: String, catalog: EffectCatalog.Index
) -> String:
	var holder: UnitInstance = ItemPlacement.showing_default_of(seat_run, item_id)
	if holder == null:
		return held_item_name(seat_run.items[item_id], catalog)
	return DefaultWeaponEntry.named(holder.default_weapon(catalog))


# Where item_id is: on which living unit (a showing default on its own unit), or in the convoy.
static func _holder_text(
		seat_run: SeatRun, item_id: String, catalog: EffectCatalog.Index
) -> String:
	var holder: UnitInstance = ItemPlacement.showing_default_of(seat_run, item_id)
	if holder != null:
		return "on %s" % [title_of(holder, catalog)]
	for unit: UnitInstance in seat_run.army:
		if unit.item_ids().has(item_id):
			return "on %s" % [title_of(unit, catalog)]
	return "in the convoy"


# The rolled recruit's name, prefix and type: "Steady (+1) Archer".
static func _recruit_title(
		recruit: RecruitOutcome, index: int, rolls: EventRolls, catalog: EffectCatalog.Index
) -> String:
	var unit: UnitInstance = UnitInstance.new("", recruit.joining_type(rolls, index))
	unit.prefix_id = recruit.joining_prefix(rolls, index)
	return title_of(unit, catalog)


# The name of joining's own item own_id, read from its items or seat_run's.
static func _own_item_name(
		seat_run: SeatRun, joining: RecruitOffer, own_id: String, catalog: EffectCatalog.Index
) -> String:
	var item: ItemInstance = joining.items.get(own_id, seat_run.items.get(own_id, null))
	return own_id if item == null else held_item_name(item, catalog)


# Fills entry's picker parts for unit: its sprite's type, name and level-and-HP line.
static func _describe_unit(
		entry: Entry, unit: UnitInstance, seat_run: SeatRun, catalog: EffectCatalog.Index
) -> void:
	entry.unit_type_id = unit.unit_type_id
	entry.title = title_of(unit, catalog)
	entry.detail = unit_detail(unit, seat_run, catalog)


# Fills entry's picker parts for the weapon item_id: its icon, name, profile and holder; a showing
# default's from its unit's default weapon, with the tooltip saying what a default is.
static func _describe_weapon(
		entry: Entry, seat_run: SeatRun, item_id: String, catalog: EffectCatalog.Index
) -> void:
	var holder: UnitInstance = ItemPlacement.showing_default_of(seat_run, item_id)
	var weapon: WeaponDefinition = null
	if holder != null:
		weapon = holder.default_weapon(catalog)
		entry.title = "" if weapon == null else weapon.display_name
		entry.is_default = true
	else:
		var item: ItemInstance = seat_run.items.get(item_id, null)
		weapon = null if item == null else catalog.item(item.definition_id) as WeaponDefinition
		entry.title = item_id if item == null else held_item_name(item, catalog)
		for unit: UnitInstance in seat_run.army:
			if unit.item_ids().has(item_id):
				holder = unit
				break
	entry.icon = null if weapon == null else weapon.icon
	entry.detail = weapon_profile(weapon)
	entry.holder_type_id = "" if holder == null else holder.unit_type_id
	entry.holder_name = CONVOY_HOLDER if holder == null else title_of(holder, catalog)


# A permanent stat's short name for a preview: MGT, Max HP, Hit.
static func _stat_name(stat: int) -> String:
	if stat == CombatValue.Stat.HP:
		return "Max HP"
	if stat == CombatValue.HIT_STAT:
		return "Hit"
	var key: Variant = CombatValue.Stat.find_key(stat)
	return str(stat) if key == null else key as String


static func _granted_rune(rune: RuneOutcome, index: int, rolls: EventRolls) -> String:
	return rolls.pick(index) if rune.is_random else rune.rune_id


static func _granted_heirloom(heirloom: HeirloomOutcome, index: int, rolls: EventRolls) -> String:
	return rolls.pick(index) if heirloom.is_tier_draw() else heirloom.heirloom_id


# A carrier's name, then its effects' text, keywords marked: "Gilded Purse: +10% gold from
# combats".
static func _described(carrier: EffectCarrierDefinition, fallback: String) -> String:
	var carrier_name: String = _carrier_name(carrier, fallback)
	var effects: PackedStringArray = (
			PackedStringArray() if carrier == null else carrier.describe_marked()
	)
	if effects.is_empty():
		return carrier_name
	return "%s: %s" % [carrier_name, " ".join(effects)]


static func _carrier_name(carrier: EffectCarrierDefinition, fallback: String) -> String:
	if carrier == null or carrier.display_name.is_empty():
		return fallback
	return carrier.display_name


## One thing a chooser lists: a unit, a weapon or a rune slot.
class Entry:
	extends RefCounted

	## What choosing it names: a unit's or item's instance id, a showing default's id, or a rune
	## slot's index.
	var id: String = ""
	## Its line on the chooser.
	var text: String = ""
	## Why it can't be chosen; empty when it can.
	var reason: String = ""
	## A weapon's place, after its name in [member text]: "on Sellsword" or "in the convoy"; empty
	## for a unit or a rune slot.
	var holder_text: String = ""
	## The weapon a showing default entry names, which the chooser draws greyed with its
	## [DefaultTag]; null for any other entry.
	var default_weapon: WeaponDefinition = null
	## Its name alone on a picker row; empty for a rune slot.
	var title: String = ""
	## The line under its name on a picker row: a unit's level and HP, a weapon's profile.
	var detail: String = ""
	## What picking a unit would change, previewed on its focused row; empty for none.
	var preview: String = ""
	## A unit's type, for the row's sprite; empty for a weapon or a rune slot.
	var unit_type_id: String = ""
	## A weapon's holder's type, for the row's holder sprite; empty in the convoy.
	var holder_type_id: String = ""
	## A weapon's holder by name, or [constant CONVOY_HOLDER], at the row's right.
	var holder_name: String = ""
	## A weapon's icon; null for none.
	var icon: Texture2D = null
	## Whether it is a unit's showing default.
	var is_default: bool = false

	func _init(entry_id: String = "", entry_text: String = "", refusal: String = "") -> void:
		id = entry_id
		text = entry_text
		reason = refusal

	## Whether it can be chosen.
	func is_available() -> bool:
		return reason.is_empty()
