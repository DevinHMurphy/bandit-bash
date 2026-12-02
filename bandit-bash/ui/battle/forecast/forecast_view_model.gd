# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     forecast_view_model.gd
# Author:
# Created:  November 4, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name ForecastViewModel
extends RefCounted
## What the forecast panel shows for one command, as plain rows read from [CombatForecast]: an
## attack's two sides, a staff's or a shove's two units, or a rune cast's changed units, now and
## after (combat UI plan, question 7; Godot_FE FR-UI-4 plus Block and Stance).
##
## [method build] and [method build_rune] run the command's own preview on the session's engine,
## so the rows are what it resolves to with every hit landing (FR-MATH-12). An exchange shows
## damage after armor, each side's armor ([constant ARMOR_LABEL]), every hit with the profile
## rules it met ([constant HITS_LABEL]), Stance after each hit, counters Off-balance cancels, and
## the crit line ([constant CRIT_LINE_LABEL]); it keeps each side's stages ([member breakdowns]).
## A defeat reads as a chance ([constant DEFEAT_ON_HIT]), its counter from [member counter] (the
## actor's strikes before it missing if they can, [CounterRolls]). [member flashes] gives the
## board each unit's predicted HP and Stance. Reading only: previews run on sandboxes.
##
## @tutorial(Profiles and defense): docs/design/profiles-and-defense.md

## Which preview the rows come from.
enum Kind {
	## An attack ([constant UnitTurnCommand.Action.ATTACK]).
	EXCHANGE = 0,
	## A Block or heal staff ([constant UnitTurnCommand.Action.STAFF]).
	STAFF = 1,
	## A shove ([constant UnitTurnCommand.Action.SHOVE]).
	SHOVE = 2,
	## A rune cast ([CastRuneCommand], [method CombatForecast.rune]).
	RUNE = 3,
}

# ASSUMPTION: a rune preview's column headings; no design doc words them.
## A rune preview's left column heading: each changed unit as it is now.
const RUNE_NOW_HEADING: String = "Now"

## A rune preview's right column heading: each changed unit after the cast.
const RUNE_AFTER_HEADING: String = "After"

## The cell shown where a side has no value, such as the Hit of a defender that can't counter.
const NONE_TEXT: String = "—"

## Each [enum CombatState.WeaponStats.Staff]'s name in the Staff row, by value.
const STAFF_TEXT: Array[String] = ["", "Block", "Heal", "Attack"]

## Each [enum ShoveResolver.Stop]'s reason in the notes, by value.
const STOP_TEXT: Array[String] = [
	"stops after its full Shove distance",
	"stops at the map's edge",
	"stops against something it can't enter",
	"bumps into %s: both take %d damage",
	"hits a spiked wall: takes %d damage",
]

## An exchange's HP cell for a unit defeated by one hit: [code]%d[/code] the chance, in percent.
const DEFEAT_ON_HIT: String = " (defeated on hit, %d%%)"

## As [constant DEFEAT_ON_HIT] for a defeat that takes several hits: the hits, then the chance.
const DEFEAT_ON_HITS: String = " (defeated on %d hits, %d%%)"

## The note naming [member counter]: the actor, the target, then the actor's HP cell.
const COUNTER_NOTE: String = "If %s misses, %s counters: %s HP %s."

# ASSUMPTION: the wording; map-objects.md gives the rule (DEF or RES, no counter, no crit, no
# Stance) but no text.
## The note on an attacked map object: its name, then the DEF and RES its hits go through. Its
## counter is said by the "can't counter" note.
const OBJECT_NOTE: String = "%s: DEF %d · RES %d. No crit, no Stance."

## The heading's action for an exchange on a map object, the menu's Demolish
## ([constant TurnInputModel.ActionKind.DEMOLISH]): "Demolish Wooden Debris".
const DEMOLISH_TITLE: String = "Demolish"

# What separates [method CombatForecast.HitBreakdown.to_text]'s stages, one per line here.
const HIT_BREAKDOWN_SEPARATOR: String = "; "

# The breakdown line of a hit that can crit, in stage 3's place: %d the chance, in percent.
const _CRIT_CHANCE_LINE: String = "critical %d%% chance (Exposed)"

# The breakdown's stage 6 to 8 lines after the damage: what armor absorbed and spent, what Block
# absorbed and lost (Smash spends 2 per point), and what reached HP.
const _LAYER_LINES: Array[String] = [
	"armor absorbs %d (spends %d)",
	"Block absorbs %d (loses %d)",
	"HP takes %d",
]

# The breakdown line of a hit that ignores armor and Block, in their lines' place.
const _SKIPPED_LAYERS_LINE: String = "ignores armor and Block"

## The row listing every hit of a multi-hit attack, under Damage; only shown when a side strikes
## more than once.
const HITS_LABEL: String = "Hits"

## What separates the hits' damage in the [constant HITS_LABEL] row, such as "2 · 4 · 6".
const HIT_SEPARATOR: String = " · "

## A missed hit in the [constant HITS_LABEL] row (the counter line's actor misses before it).
const MISS_TEXT: String = "miss"

## The row with each side's armor for the exchange, against the other side's damage type.
const ARMOR_LABEL: String = "Armor"

# The armor cell's words; profiles-and-defense.md asks the forecast to show armor.
## The armor cell: [code]%d[/code] the armor, then [code]%s[/code] what it comes from against the
## other side's damage type ([constant ARMOR_SOURCES]).
const ARMOR_FORMAT: String = "%d (%s)"

## Added to the armor cell when Block granted at Before Combat became armor: [code]%d[/code] it.
const ARMOR_BLOCK_FORMAT: String = ", +%d Block"

## The armor cell's source by the base line [method DamagePipeline.armor] gives (its label's end):
## DEF against Physical, RES against Magic, half of both against Split, none against Pure. Change
## with that method's labels.
const ARMOR_SOURCES: Dictionary[String, String] = {
	"half DEF and RES": "Split",
	"RES": "RES",
	"pure": "Pure",
	"DEF": "DEF",
}

## Each profile rule's tag on a hit it touched, in the [constant HITS_LABEL] row: " Smash",
## " Slip", " Steadfast" (the defender's cap stopped Stance it would have lost).
const TAG_FORMAT: String = " %s"

## The row with the crit line of each side whose hits can crit: attack × multiplier − armor, as
## [constant CRIT_LINE_FORMAT].
const CRIT_LINE_LABEL: String = "If crit"

## The crit line: the attack after Mitigation, the crit multiplier, the armor it meets, then the
## damage past armor ([code]%s[/code], [code]%s[/code], [code]%d[/code], [code]%d[/code]).
const CRIT_LINE_FORMAT: String = "%s × %s − %d = %d"

## As [constant CRIT_LINE_FORMAT] with a percent multiplier (stage 4) before the armor: attack,
## crit multiplier, the multipliers, armor, damage.
const CRIT_LINE_MULTIPLIED_FORMAT: String = "%s × %s × %s − %d = %d"

## The crit line of a crit that ignores armor and Block (Kukri, Jester Mask): attack, multiplier,
## damage.
const CRIT_LINE_NO_ARMOR_FORMAT: String = "%s × %s = %d, no armor"

## The Strikes cell of a defender whose every counter Off-balance cancels for certain: it is
## Exposed before its first turn whatever the rolls. Its Hit shows [constant NONE_TEXT].
const CANCELLED_TEXT: String = "Cancelled"

## Added to the Strikes cell when Off-balance cancels some of its turns for certain:
## [code]%d[/code] how many.
const CANCELLED_SOME_FORMAT: String = ", %d cancelled"

# "at risk" in the cell with the note saying why; the plan words a conditional
# cancel "if Stance breaks", and the panel's column has no room for it in a cell.
## Added to the Strikes cell when Off-balance cancels its turns only if the hits before them land
## (the forecast's rolls), [constant OFF_BALANCE_RISK_NOTE] saying why: [code]%d[/code] how many.
const CANCELLED_IF_FORMAT: String = ", %d at risk"

## The note under an exchange where Off-balance cancels a counter whatever the rolls.
const OFF_BALANCE_NOTE: String = "Off-balance: an Exposed unit can't counter."

## The note under an exchange where Off-balance cancels a counter only if the hits before it land:
## [code]%s[/code] the target.
const OFF_BALANCE_RISK_NOTE: String = "Off-balance: if %s's Stance breaks first, it can't counter."

## The Hits cell when every hit of a side met the same rules: [code]%s[/code] the rules, then the
## hits ("Smash: 11 · 13"), each tag shown once.
const SHARED_TAGS_FORMAT: String = "%s: %s"

# No parentheses, so "1 → 0 Exposed" stays on one line in the panel's column.
## The Stance cell's mark where a unit's Stance reaches 0 ([constant STANCE_STEP] separates hits).
const EXPOSED_MARK: String = " Exposed"

## What separates the Stance cell's values: before the exchange, then after each hit taken.
const STANCE_STEP: String = " → "

## Which preview this is.
var kind: Kind = Kind.EXCHANGE

## The heading, such as "Attack Brute".
var title: String = ""

## The command previewed: the one Confirm sends. Null for a rune's, in [member rune_command].
var command: UnitTurnCommand = null

## A rune preview's command, the one Confirm sends; null for every other kind.
var rune_command: CastRuneCommand = null

## The preview's tiles on the map, in the order reached: a rune's
## ([member CombatForecast.RuneForecast.tiles], Spark's whole chain of blasts), an exchange's every
## powder keg blast it sets off, down the chain, which the board draws as its splash. Empty for a
## staff or a shove, and for an illegal preview.
var tiles: Array[Vector2i] = []

## The preview itself, for readers that need more than the rows.
var forecast: CombatForecast.Forecast = null

## For an exchange whose all-hits line defeats a defender that could counter: the same exchange
## with the actor's strikes before the counter missing where they can ([CounterRolls]), which the
## target's Damage cell, its breakdown and [constant COUNTER_NOTE] read. Null otherwise, and when
## the counter can't happen (the strikes before it are at 100 Hit and defeat the target).
var counter: CombatForecast.ExchangeForecast = null

## The left column's heading: the acting unit.
var actor_label: String = ""

## The right column's heading: the target.
var target_label: String = ""

## Every row, in display order.
var rows: Array[Row] = []

## Lines under the rows: the chance-gated effects left out of the totals, other units the action
## changes, where a shove stops, why the preview isn't legal.
var notes: PackedStringArray = []

## For an exchange, each side's first landed hit's stages: the actor's, then the target's. Empty
## for a staff or a shove, and for a side that lands no hit.
var breakdowns: Array[Breakdown] = []

## The weapon cycle: this command's place among the target's weapons ([member weapon_count]).
var weapon_index: int = 0

## How many weapons can make this attack ([member TurnInputModel.TargetOption.commands]); 1 for a
## staff or a shove.
var weapon_count: int = 1

## Each unit whose HP or Stance the forecast changes, which the board flashes while the panel is
## open (question 34 (1)): the forecast's outcomes, the actor's from [member counter] when there
## is one. Empty for an illegal forecast.
var flashes: Array[Flash] = []


## Builds the rows; see [method build], which is how callers make one. Unset arguments build an
## empty model.
func _init(
		session: CombatSession = null,
		previewed: UnitTurnCommand = null,
		index: int = 0,
		count: int = 1
) -> void:
	if session == null or previewed == null:
		return
	command = previewed
	weapon_index = index
	weapon_count = maxi(count, 1)
	actor_label = BattleText.name_of(session, command.actor_id)
	target_label = BattleText.name_of(session, command.get_target_id())
	match command.action:
		UnitTurnCommand.Action.ATTACK:
			kind = Kind.EXCHANGE
			_fill_exchange(session, CombatForecast.exchange(session.engine, command))
		UnitTurnCommand.Action.STAFF:
			kind = Kind.STAFF
			_fill_staff(session, CombatForecast.staff(session.engine, command))
		UnitTurnCommand.Action.SHOVE:
			kind = Kind.SHOVE
			_fill_shove(session, CombatForecast.shove(session.engine, command))
		_:
			notes.append("No forecast for this action.")
			return
	var action_name: String = "Attack"
	var is_on_object: bool = session.state.side_of(command.target_id) == CombatFact.CombatSide.NONE
	if kind == Kind.EXCHANGE and is_on_object:
		action_name = DEMOLISH_TITLE
	elif kind != Kind.EXCHANGE:
		action_name = (Kind.find_key(kind) as String).capitalize()
	title = "%s %s" % [action_name, target_label]
	if not forecast.is_legal:
		notes.append("Not legal: %s" % [forecast.reason])
		return
	_fill_flashes()


## The row labelled [param label]; null when there is none.
func row(label: String) -> Row:
	for found: Row in rows:
		if found.label == label:
			return found
	return null


## Whether the target can be attacked with another weapon ([member weapon_count] above 1).
func can_cycle() -> bool:
	return weapon_count > 1


## [param unit_id]'s entry in [member flashes]; null when the forecast leaves it as it is.
func flash_of(unit_id: String) -> Flash:
	for found: Flash in flashes:
		if found.unit_id == unit_id:
			return found
	return null


# One Flash per unit the forecast changes, read from its outcomes: every hit landing, no crit, Block
# applied, HP after clipped at 0 and Stance after one lower per hit that got damage through (the
# forecast's rolls). An exchange's actor reads the counter line when there is one, as its Damage
# cell and COUNTER_NOTE do (question 18 (b)).
func _fill_flashes() -> void:
	for outcome: CombatForecast.UnitOutcome in forecast.units:
		var shown: CombatForecast.UnitOutcome = outcome
		# The counter line's actor outcome even when the all-hits line defeats the target first,
		# so a predicted kill still shows what the counter would take (question 35 (5)).
		if (
				counter != null
				and outcome.unit_id == forecast.actor_id
				and counter.attacker.outcome != null
		):
			shown = counter.attacker.outcome
		# Every unit the forecast changes flashes (splash, a shove's bump), not only the two named
		# ones (question 35 (5)).
		var hp_changed: bool = shown.hp_after != shown.hp_before
		var stance_dropped: bool = shown.stance_after < shown.stance_before
		if not hp_changed and not stance_dropped:
			continue
		var added: Flash = Flash.new()
		added.unit_id = shown.unit_id
		added.hp_before = shown.hp_before
		added.hp_after = maxi(shown.hp_after, 0)
		added.stance_before = shown.stance_before
		added.stance_after = mini(shown.stance_after, shown.stance_before)
		flashes.append(added)


# An exchange's rows: both sides' weapon, Hit, damage after armor, every hit with its rules' tags,
# crit chance and the crit line, strikes (Off-balance's cancels marked), effectiveness, armor, and
# HP, Block and Stance (after each hit). The target's damage, hits, crit, effectiveness and
# breakdown come from the counter line when the all-hits line defeats it first. A map object
# shows no Stance and its DEF and RES in OBJECT_NOTE; the kegs it sets off fill tiles.
func _fill_exchange(session: CombatSession, found: CombatForecast.ExchangeForecast) -> void:
	forecast = found
	var state: CombatState = session.state
	var is_cancel_certain: bool = _is_off_balance_certain(found)
	var is_all_cancelled: bool = (
			found.defender.turns > 0 and found.defender.cancelled_turns == found.defender.turns
	)
	# A counter Off-balance cancels whatever the rolls has no line where it lands.
	var has_counter: bool = not (is_all_cancelled and is_cancel_certain)
	if found.is_legal and found.defender.turns > 0 and found.defender.damage < 0 and has_counter:
		counter = _counter_line(session, found)
	var sides: Array[CombatForecast.SideForecast] = [found.attacker, found.defender]
	var actor_weapon: CombatState.WeaponStats = state.weapon(found.attacker.weapon_id)
	var target_weapon: CombatState.WeaponStats = state.weapon(found.defender.weapon_id)
	_add_row(
			"Weapon", _weapon_text(actor_weapon), _weapon_text(target_weapon),
			BattleText.item_icon(session, found.attacker.weapon_id),
			BattleText.item_icon(session, found.defender.weapon_id)
	)
	var cells: Array[PackedStringArray] = []
	var crit_lines: PackedStringArray = []
	for i: int in sides.size():
		var side: CombatForecast.SideForecast = sides[i]
		var hits_from: CombatForecast.ExchangeForecast = (
				found if i == 0 or counter == null else counter
		)
		var first: CombatForecast.AttackForecast = _first_landed(hits_from, side.unit_id)
		var attacks: bool = side.turns > side.cancelled_turns or not is_cancel_certain
		attacks = attacks and side.turns > 0
		var effective: String = NONE_TEXT
		if first != null and first.breakdown != null:
			effective = "Yes" if first.breakdown.stages.is_effective else "No"
		cells.append(PackedStringArray([
			"%d%%" % [side.hit] if attacks and side.hit >= 0 else NONE_TEXT,
			_damage_cell(hits_from, side.unit_id, first),
			_crit_cell(hits_from, side.unit_id),
			_strikes_cell(side, is_cancel_certain),
			effective,
		]))
		crit_lines.append(_crit_line(session, hits_from, side.unit_id))
		if first != null and first.breakdown != null:
			var stages: Breakdown = Breakdown.new()
			stages.unit_id = side.unit_id
			stages.label = BattleText.name_of(session, side.unit_id)
			stages.lines = first.breakdown.to_text().split(HIT_BREAKDOWN_SEPARATOR)
			breakdowns.append(stages)
			_add_later_breakdowns(stages, hits_from)
	var labels: PackedStringArray = ["Hit", "Damage", "Crit", "Strikes", "Effective"]
	for i: int in labels.size():
		# Effective shows only when a side's hit is, so the panel fits its column at
		# 1280×720 with the armor row added.
		if labels[i] == "Effective" and cells[0][i] != "Yes" and cells[1][i] != "Yes":
			continue
		_add_row(labels[i], cells[0][i], cells[1][i])
	if crit_lines[0] != NONE_TEXT or crit_lines[1] != NONE_TEXT:
		_insert_row_after("Crit", CRIT_LINE_LABEL, crit_lines[0], crit_lines[1])
	# Every hit, as later ones can differ (a Braced unit stripped of Stance takes more, armor is
	# spent) and each carries the rules it met: the target's from the counter line when there is
	# one, as its Damage cell.
	var actor_hits: String = _hits_cell(found, found.attacker.unit_id)
	var target_hits: String = _hits_cell(
			found if counter == null else counter, found.defender.unit_id
	)
	if _needs_hits_row(actor_hits) or _needs_hits_row(target_hits):
		_insert_row_after(
				"Damage", HITS_LABEL,
				actor_hits if not actor_hits.is_empty() else NONE_TEXT,
				target_hits if not target_hits.is_empty() else NONE_TEXT
		)
	_add_row(ARMOR_LABEL, _armor_text(found.attacker), _armor_text(found.defender))
	_add_outcome_rows(found.attacker.outcome, found.defender.outcome, found)
	row("Stance").actor = _stance_text(found, found.attacker.outcome)
	row("Stance").target = _stance_text(found, found.defender.outcome)
	var is_on_object: bool = state.side_of(found.target_id) == CombatFact.CombatSide.NONE
	if is_on_object:
		# An object has no Stance: its 0 is not Exposed, and nothing breaks.
		row("Stance").target = NONE_TEXT
	if not found.can_counter and found.is_legal:
		notes.append("%s can't counter." % [target_label])
	# A counter at risk with a counter line needs no note of its own: COUNTER_NOTE says when it
	# lands, and the panel's column has no room for both.
	if found.defender.cancelled_turns > 0 and found.is_legal:
		if is_cancel_certain:
			notes.append(OFF_BALANCE_NOTE)
		elif counter == null:
			notes.append(OFF_BALANCE_RISK_NOTE % [target_label])
	if is_on_object and found.is_legal:
		var sheet: StatSheet = session.stats(found.target_id)
		notes.append(OBJECT_NOTE % [
			target_label, sheet.get_int(CombatValue.Key.DEF), sheet.get_int(CombatValue.Key.RES),
		])
	if counter != null and counter.attacker.outcome != null:
		notes.append(COUNTER_NOTE % [
			actor_label, target_label, actor_label,
			exchange_hp(counter, counter.attacker.outcome),
		])
	for chance: CombatForecast.ChanceLine in found.chances:
		notes.append("Chance %s" % [chance.to_text()])
	_note_others(session, found)
	if found.is_legal:
		_add_blast_tiles(session, found)


# The on-map tiles of every powder keg blast found sets off ([constant MapObjects.KEG_BLAST]), each
# once, in the order the kegs break: the attacked keg's, then each keg its chain reaches.
func _add_blast_tiles(session: CombatSession, found: CombatForecast.Forecast) -> void:
	var state: CombatState = session.state
	for fact: CombatFact in found.facts:
		if (
				fact.kind != CombatFact.Kind.OBJECT_STATE_CHANGED
				or fact.key != MapObjects.Change.DESTROYED
		):
			continue
		var broken: MapState.ObjectState = state.map.object(fact.actor_id)
		if broken == null or broken.kind != MapLayout.ObjectKind.POWDER_KEG:
			continue
		for covered: Vector2i in MapObjects.KEG_BLAST.tiles(broken.tile):
			var is_on_map: bool = state.grid.step(covered, Vector2i.ZERO) != CombatFact.NO_TILE
			if is_on_map and not tiles.has(covered):
				tiles.append(covered)


# The Hits cell for unit_id's attacks in exchange, in order: each hit's damage past armor, tagged
# with each profile rule it met (TAG_FORMAT), a miss as MISS_TEXT (only the counter line has
# them); rules every hit met show once, first (SHARED_TAGS_FORMAT). Empty when it made none.
func _hits_cell(exchange: CombatForecast.ExchangeForecast, unit_id: String) -> String:
	var numbers: PackedStringArray = []
	var tagged: PackedStringArray = []
	var shared: PackedStringArray = []
	var is_shared: bool = true
	for attack: CombatForecast.AttackForecast in exchange.attacks:
		if attack.attacker_id != unit_id:
			continue
		if not attack.is_hit:
			numbers.append(MISS_TEXT)
			tagged.append(MISS_TEXT)
			is_shared = false
			continue
		var tags: PackedStringArray = _tags_of(attack)
		var number: String = "%d" % [_past_armor(attack)]
		numbers.append(number)
		tagged.append(number + "".join(_tag_texts(tags)))
		if numbers.size() == 1:
			shared = tags
		elif tags != shared:
			is_shared = false
	if numbers.size() > 1 and is_shared and not shared.is_empty():
		return SHARED_TAGS_FORMAT % [", ".join(shared), HIT_SEPARATOR.join(numbers)]
	return HIT_SEPARATOR.join(tagged)


# Whether a side's Hits cell needs the row: it strikes more than once. A single hit's tags are in
# its Damage cell.
func _needs_hits_row(cell: String) -> bool:
	return cell.contains(HIT_SEPARATOR.strip_edges())


# The Damage cell of unit_id in exchange: first, its first landed hit, past armor; when it is the
# side's only attack, with the rules it met (TAG_FORMAT), as no Hits row shows them.
func _damage_cell(
		exchange: CombatForecast.ExchangeForecast,
		unit_id: String,
		first: CombatForecast.AttackForecast
) -> String:
	if first == null:
		return NONE_TEXT
	var text: String = "%d" % [_past_armor(first)]
	var attacks: int = 0
	for attack: CombatForecast.AttackForecast in exchange.attacks:
		if attack.attacker_id == unit_id:
			attacks += 1
	if attacks == 1:
		text += "".join(_tag_texts(_tags_of(first)))
	return text


# A row labelled label, placed right after the row labelled after.
func _insert_row_after(after: String, label: String, left: String, right: String) -> void:
	var added: Row = Row.new()
	added.label = label
	added.actor = left
	added.target = right
	rows.insert(rows.find(row(after)) + 1, added)


# The crit line of unit_id's first attack in exchange that can crit (the other unit Exposed
# before it): the same preview with that crit roll passing ([CombatForecast.WhatIfRolls]), every
# roll before it as exchange made it, read as attack × multiplier − armor. NONE_TEXT when none
# can crit, or the passing preview doesn't crit there.
func _crit_line(
		session: CombatSession, exchange: CombatForecast.ExchangeForecast, unit_id: String
) -> String:
	var first: CombatForecast.AttackForecast = null
	for attack: CombatForecast.AttackForecast in exchange.attacks:
		if attack.attacker_id == unit_id and attack.is_hit and attack.crit_roll >= 0:
			first = attack
			break
	if first == null or command == null:
		return NONE_TEXT
	var outcomes: PackedInt32Array = []
	for j: int in first.crit_roll:
		outcomes.append(exchange.rolls[j].outcome)
	outcomes.append(1)
	var passing: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			session.engine, command, CombatForecast.WhatIfRolls.new(outcomes)
	)
	if first.index >= passing.attacks.size():
		return NONE_TEXT
	var crit: CombatForecast.AttackForecast = passing.attacks[first.index]
	if not crit.is_crit or crit.breakdown == null:
		return NONE_TEXT
	return crit_text(crit)


# The Crit cell for unit_id's attacks in exchange. Each attack can crit only if the other unit's
# Stance was 0 before it, which the attack's rolled crit chance records (-1 when not rolled); a
# miss can't crit. One value when every attack reads alike, else each attack's, as the Hits row.
func _crit_cell(exchange: CombatForecast.ExchangeForecast, unit_id: String) -> String:
	var chances: PackedStringArray = []
	for attack: CombatForecast.AttackForecast in exchange.attacks:
		if attack.attacker_id == unit_id:
			chances.append(_crit_text(attack))
	if chances.is_empty():
		return NONE_TEXT
	if chances.count(chances[0]) == chances.size():
		return chances[0]
	# Per attack, lined up under the Hits row: "— · 25%".
	return HIT_SEPARATOR.join(chances)


# After first (a side's first landed hit's stages), each later hit of that side in exchange whose
# stages differ from the hit before it, as its own Breakdown: hits that read alike show once. A
# hit that can crit lists its chance where the critical stage goes, so the first hit after the last
# Stance breaks gets its own section.
func _add_later_breakdowns(first: Breakdown, exchange: CombatForecast.ExchangeForecast) -> void:
	var previous: PackedStringArray = first.lines
	var number: int = 0
	var is_first_landed: bool = true
	for attack: CombatForecast.AttackForecast in exchange.attacks:
		if attack.attacker_id != first.unit_id:
			continue
		number += 1
		if attack.breakdown == null:
			continue
		var lines: PackedStringArray = _strike_lines(attack)
		if is_first_landed:
			is_first_landed = false
			first.hit_number = number
			first.lines = lines
			previous = lines
			continue
		if lines == previous:
			continue
		var later: Breakdown = Breakdown.new()
		later.unit_id = first.unit_id
		later.label = first.label
		later.lines = lines
		later.hit_number = number
		breakdowns.append(later)
		previous = lines


# A staff's rows: the staff and its amount, then both units' HP, Block and Stance.
func _fill_staff(session: CombatSession, found: CombatForecast.StaffForecast) -> void:
	forecast = found
	# A range-0 staff names no target: the forecast fills in the user.
	if not found.target_id.is_empty():
		target_label = BattleText.name_of(session, found.target_id)
	var held: CombatState.WeaponStats = session.state.equipped_weapon(found.actor_id)
	var staff_text: String = NONE_TEXT
	if held != null:
		staff_text = "%s: %s %s" % [
			_weapon_text(held), STAFF_TEXT[found.kind], EffectTerms.format_number(found.amount),
		]
	var given: PackedStringArray = []
	for recipient: CombatForecast.Recipient in found.recipients:
		if recipient.block_gained > 0:
			given.append("Block +%d" % [recipient.block_gained])
		if recipient.healed > 0:
			given.append("HP +%d" % [recipient.restored])
	_add_row(
			"Staff", staff_text, ", ".join(given) if not given.is_empty() else NONE_TEXT,
			null if held == null else BattleText.item_icon(session, held.id)
	)
	var user: CombatForecast.UnitOutcome = found.unit(found.actor_id)
	var target: CombatForecast.UnitOutcome = found.unit(found.target_id)
	_add_outcome_rows(user, target)
	for recipient: CombatForecast.Recipient in found.recipients:
		if recipient.overheal() > 0:
			notes.append("%s: %d healing lost to its maximum HP." % [
				BattleText.name_of(session, recipient.unit_id), recipient.overheal(),
			])
	_note_others(session, found)


# A shove's rows: both units' tile, HP and Block before and after; where it stops in the notes.
func _fill_shove(session: CombatSession, found: CombatForecast.ShoveForecast) -> void:
	forecast = found
	var shover: CombatForecast.UnitOutcome = found.unit(found.actor_id)
	var target: CombatForecast.UnitOutcome = found.unit(found.target_id)
	_add_row("Tile", _tile_change(shover), _tile_change(target))
	_add_outcome_rows(shover, target)
	if found.path != null:
		var stop: String = STOP_TEXT[found.path.stop]
		match found.path.stop:
			ShoveResolver.Stop.BUMP:
				stop = stop % [
					BattleText.name_of(session, found.path.bumped_id), ShoveResolver.BUMP_DAMAGE,
				]
			ShoveResolver.Stop.SPIKE:
				stop = stop % [ShoveResolver.SPIKE_DAMAGE]
		var slide: String = ", sliding on oil" if found.path.slid else ""
		notes.append("%s moves %d tiles and %s%s." % [
			target_label, found.path.tiles_moved, stop, slide,
		])
	_note_others(session, found)


# HP, Block and Stance rows, before and after, for the left and right units; an exchange's HP
# cells give a defeat's chance ([method exchange_hp]).
func _add_outcome_rows(
		left: CombatForecast.UnitOutcome,
		right: CombatForecast.UnitOutcome,
		exchange: CombatForecast.ExchangeForecast = null
) -> void:
	if exchange == null:
		_add_row("HP", _hp_change(left), _hp_change(right))
	else:
		_add_row("HP", exchange_hp(exchange, left), exchange_hp(exchange, right))
	_add_row("Block", _change(left, &"block"), _change(right, &"block"))
	_add_row("Stance", _change(left, &"stance"), _change(right, &"stance"))


# A note for each unit besides the two columns that the action changes (splash, a bump).
func _note_others(session: CombatSession, found: CombatForecast.Forecast) -> void:
	for outcome: CombatForecast.UnitOutcome in found.units:
		if outcome.unit_id == found.actor_id or outcome.unit_id == found.target_id:
			continue
		var text: String = outcome.describe_change()
		if not text.is_empty():
			var shown_name: String = BattleText.name_of(session, outcome.unit_id)
			notes.append(text.replace(outcome.unit_id, shown_name))


# The exchange with the actor's strikes before the target's first turn missing where they can
# (CounterRolls), so the target counters; null when the target has no turn, or lands no hit even
# so, as when those strikes are all at 100 Hit and defeat it.
func _counter_line(
		session: CombatSession, found: CombatForecast.ExchangeForecast
) -> CombatForecast.ExchangeForecast:
	var first_turn: int = found.turn_order.find(found.target_id)
	if first_turn < 0:
		return null
	var misses: int = 0
	for i: int in first_turn:
		if found.turn_order[i] == found.actor_id:
			misses += found.attacker.attacks_per_turn
	var line: CombatForecast.ExchangeForecast = CombatForecast.exchange(
			session.engine, command, CounterRolls.new(misses)
	)
	if not line.is_legal or line.defender.damage < 0:
		return null
	return line


# A rune cast's rows: for each unit it changes, the HP, Block, Stance and tile that change, now
# and after; its text and any refusal in the notes. A unit it names that changes none of those
# (Clarity's and Haste's timed modifiers, which the preview doesn't track) is read in the text.
func _fill_rune(session: CombatSession, cast: CastRuneCommand, text: String) -> void:
	kind = Kind.RUNE
	rune_command = cast
	var found: CombatForecast.RuneForecast = CombatForecast.rune(session.engine, cast)
	forecast = found
	var aimed: String = BattleText.name_of(session, cast.target_id)
	if found.target_kind == ContentIds.RUNE_PAIR:
		aimed = "%s ↔ %s" % [aimed, BattleText.name_of(session, cast.second_target_id)]
	elif found.target_kind == ContentIds.RUNE_OBJECT:
		aimed = BattleText.name_of(session, found.object_id)
	title = "%s %s" % [BattleText.name_of(session, cast.rune_id), aimed]
	actor_label = RUNE_NOW_HEADING
	target_label = RUNE_AFTER_HEADING
	if not text.is_empty():
		notes.append(text + ".")
	if not found.is_legal:
		notes.append("Not legal: %s" % [found.reason])
		return
	for tile: Vector2i in found.tiles:
		if session.state.grid.step(tile, Vector2i.ZERO) != CombatFact.NO_TILE:
			tiles.append(tile)
	for outcome: CombatForecast.UnitOutcome in found.units:
		var shown_name: String = BattleText.name_of(session, outcome.unit_id)
		if outcome.hp_after != outcome.hp_before or outcome.is_defeated:
			_add_row("%s HP" % [shown_name], "%d" % [outcome.hp_before], (
					"%d (defeated)" % [maxi(outcome.hp_after, 0)] if outcome.is_defeated
					else "%d" % [outcome.hp_after]
			))
		if outcome.is_defeated:
			continue
		if outcome.block_after != outcome.block_before:
			_add_row("%s Block" % [shown_name], "%d" % [outcome.block_before], (
					"%d" % [outcome.block_after]
			))
		if outcome.stance_after != outcome.stance_before:
			_add_row("%s Stance" % [shown_name], "%d" % [outcome.stance_before], (
					"%d (Exposed)" % [outcome.stance_after] if outcome.stance_after == 0
					else "%d" % [outcome.stance_after]
			))
		if outcome.tile_after != outcome.tile_before:
			_add_row("%s tile" % [shown_name], str(outcome.tile_before), str(outcome.tile_after))
	_fill_flashes()


func _add_row(
		label: String,
		left: String,
		right: String,
		left_icon: Texture2D = null,
		right_icon: Texture2D = null
) -> void:
	var added: Row = Row.new()
	added.label = label
	added.actor = left
	added.target = right
	added.actor_icon = left_icon
	added.target_icon = right_icon
	rows.append(added)


## The rows for [param previewed] on [param session], which must be an attack, a staff use or a
## shove (an empty, illegal model otherwise). [param index] and [param count]: its place in the
## target's weapon cycle ([member TurnInputModel.TargetOption.commands]).
static func build(
		session: CombatSession,
		previewed: UnitTurnCommand,
		index: int = 0,
		count: int = 1
) -> ForecastViewModel:
	return ForecastViewModel.new(session, previewed, index, count)


## The rows for [param cast], a rune cast, on [param session] ([method CombatForecast.rune]):
## each unit it changes now and after, its [member tiles], and [param text] (the rune's own
## text, [member TurnInputModel.RuneOption.text]) as the first note. Confirm sends
## [member rune_command]; there is one weapon and no breakdown.
static func build_rune(
		session: CombatSession, cast: CastRuneCommand, text: String = ""
) -> ForecastViewModel:
	var model: ForecastViewModel = ForecastViewModel.new()
	model._fill_rune(session, cast, text)
	return model


## The HP cell of [param outcome] in [param exchange]: before and after, and for a defeat by the
## other side's hits, how many it takes and their chance ([constant DEFEAT_ON_HIT],
## [method defeat_chance]); a defeat by anything else reads "(defeated)".
static func exchange_hp(
		exchange: CombatForecast.ExchangeForecast, outcome: CombatForecast.UnitOutcome
) -> String:
	if outcome == null or not outcome.is_defeated:
		return _hp_change(outcome)
	var hits: int = 0
	for attack: CombatForecast.AttackForecast in exchange.attacks:
		if attack.defender_id != outcome.unit_id or not attack.is_hit:
			continue
		hits += 1
		if not attack.defeated:
			continue
		var killer: CombatForecast.SideForecast = (
				exchange.attacker if attack.attacker_id == exchange.actor_id else exchange.defender
		)
		# Turns Off-balance cancels make no strikes.
		var turns: int = killer.turns - killer.cancelled_turns
		var strikes: int = maxi(killer.attacks_per_turn * turns, hits)
		var percent: int = roundi(defeat_chance(killer.hit, hits, strikes) * 100.0)
		var text: String = "%d → %d" % [outcome.hp_before, outcome.hp_after]
		if hits == 1:
			return text + DEFEAT_ON_HIT % [percent]
		return text + DEFEAT_ON_HITS % [hits, percent]
	return _hp_change(outcome)


## The chance that at least [param hits] of [param strikes] strikes land at [param hit] percent
## each, from 0.0 to 1.0. Reads the displayed Hit, as the Hit row shows it, and assumes every
## strike is made.
static func defeat_chance(hit: int, hits: int, strikes: int) -> float:
	# ASSUMPTION: the displayed Hit, not its true 2RN probability, so "60%" matches the Hit row's
	# 60% (question 18 (b)'s example); strikes are independent and all made.
	var p: float = clampf(hit / 100.0, 0.0, 1.0)
	var chance: float = 0.0
	for landed: int in range(maxi(hits, 0), strikes + 1):
		chance += (
				_choose(strikes, landed)
				* pow(p, float(landed))
				* pow(1.0 - p, float(strikes - landed))
		)
	return clampf(chance, 0.0, 1.0)


# Ways to choose k of n.
static func _choose(n: int, k: int) -> float:
	var ways: float = 1.0
	for i: int in k:
		ways = ways * float(n - i) / float(i + 1)
	return ways


# A weapon's label and its profile; a weapon with no profile (a staff) shows none.
static func _weapon_text(weapon: CombatState.WeaponStats) -> String:
	if weapon == null:
		return NONE_TEXT
	if weapon.profile == WeaponProfile.Profile.NONE:
		return weapon.label
	var profile: String = (WeaponProfile.Profile.find_key(weapon.profile) as String).capitalize()
	return "%s (%s)" % [weapon.label, profile]


static func _hp_change(outcome: CombatForecast.UnitOutcome) -> String:
	if outcome == null:
		return NONE_TEXT
	var text: String = "%d → %d" % [outcome.hp_before, outcome.hp_after]
	return text + " (defeated)" if outcome.is_defeated else text


# Block or Stance before and after; Stance 0 after is Exposed.
static func _change(outcome: CombatForecast.UnitOutcome, which: StringName) -> String:
	if outcome == null or outcome.is_defeated:
		return NONE_TEXT
	if which == &"block":
		return "%d → %d" % [outcome.block_before, outcome.block_after]
	var text: String = "%d → %d" % [outcome.stance_before, outcome.stance_after]
	return text + " (Exposed)" if outcome.stance_after == 0 else text


static func _tile_change(outcome: CombatForecast.UnitOutcome) -> String:
	if outcome == null:
		return NONE_TEXT
	if outcome.tile_after == outcome.tile_before:
		return "stays"
	return "%s → %s" % [outcome.tile_before, outcome.tile_after]


# attack's crit chance as the Crit cell shows it; NONE_TEXT when it isn't rolled.
static func _crit_text(attack: CombatForecast.AttackForecast) -> String:
	return "%d%%" % [attack.crit_chance] if attack.crit_chance >= 0 else NONE_TEXT


## [param crit], a critical hit, as the crit line reads it ([constant CRIT_LINE_FORMAT]): its
## attack after Mitigation, times its stage 3 multiplier (the weapon type's, effects included),
## less the armor it met, equals its damage past armor. A crit that ignores armor and Block
## reads [constant CRIT_LINE_NO_ARMOR_FORMAT]; one with a percent multiplier shows it too.
static func crit_text(crit: CombatForecast.AttackForecast) -> String:
	var stages: DamagePipeline.HitDamage = crit.breakdown.stages
	var attack: String = EffectTerms.format_number(stages.attack - stages.mitigation)
	var times: String = EffectTerms.format_number(stages.critical)
	if crit.skipped_armor_and_block:
		return CRIT_LINE_NO_ARMOR_FORMAT % [attack, times, crit.damage]
	if not is_equal_approx(stages.multipliers, 1.0):
		return CRIT_LINE_MULTIPLIED_FORMAT % [
			attack, times, EffectTerms.format_number(stages.multipliers), crit.armor_damage,
			_past_armor(crit),
		]
	return CRIT_LINE_FORMAT % [attack, times, crit.armor_damage, _past_armor(crit)]


## Whether every Stance [param exchange]'s defender loses before Off-balance cancels its turns is
## certain: it is Exposed as the exchange begins, or each hit on it that cost Stance, up to the one
## that Exposed it, can't miss. True too when nothing is cancelled. Otherwise the cancel holds
## only if those hits land, as the forecast's rolls assume.
static func _is_off_balance_certain(exchange: CombatForecast.ExchangeForecast) -> bool:
	if exchange.defender.cancelled_turns == 0:
		return true
	var outcome: CombatForecast.UnitOutcome = exchange.defender.outcome
	if outcome != null and outcome.stance_before == 0:
		return true
	for attack: CombatForecast.AttackForecast in exchange.attacks:
		if attack.defender_id != exchange.target_id or attack.stance_lost <= 0:
			continue
		if attack.hit_probability < 1.0:
			return false
		if attack.stance_after == 0:
			return true
	return true


# side's Strikes cell: attacks per turn × turns, and the turns Off-balance cancels, for certain
# or only if Stance breaks (is_certain); every turn cancelled for certain reads CANCELLED_TEXT.
static func _strikes_cell(side: CombatForecast.SideForecast, is_certain: bool) -> String:
	if side.turns <= 0:
		return NONE_TEXT
	if side.cancelled_turns == 0:
		return "%d × %d" % [side.attacks_per_turn, side.turns]
	if is_certain and side.cancelled_turns == side.turns:
		return CANCELLED_TEXT
	var text: String = "%d × %d" % [side.attacks_per_turn, side.turns]
	var format: String = CANCELLED_SOME_FORMAT if is_certain else CANCELLED_IF_FORMAT
	return text + format % [side.cancelled_turns]


# side's armor for the exchange and what it comes from ([constant ARMOR_FORMAT]); NONE_TEXT before
# any attack started.
static func _armor_text(side: CombatForecast.SideForecast) -> String:
	if side.armor_read == null or side.armor_read.lines.is_empty():
		return NONE_TEXT
	var base_line: String = side.armor_read.lines[0].text
	var source: String = ARMOR_SOURCES["DEF"]
	for label: String in ARMOR_SOURCES:
		if base_line.ends_with(label):
			source = ARMOR_SOURCES[label]
			break
	var text: String = ARMOR_FORMAT % [side.armor, source]
	if side.armor_from_block > 0:
		text = text.trim_suffix(")") + ARMOR_BLOCK_FORMAT % [side.armor_from_block] + ")"
	return text


# outcome's Stance in exchange: before, then after each landed hit on it, stopping at the first
# 0 with EXPOSED_MARK; a defeated unit's is NONE_TEXT.
static func _stance_text(
		exchange: CombatForecast.ExchangeForecast, outcome: CombatForecast.UnitOutcome
) -> String:
	if outcome == null or outcome.is_defeated:
		return NONE_TEXT
	var steps: PackedStringArray = ["%d" % [outcome.stance_before]]
	var is_exposed: bool = outcome.stance_before == 0
	for attack: CombatForecast.AttackForecast in exchange.attacks:
		if is_exposed or attack.defender_id != outcome.unit_id or not attack.is_hit:
			continue
		steps.append("%d" % [attack.stance_after])
		is_exposed = attack.stance_after == 0
	var text: String = STANCE_STEP.join(steps)
	return text + EXPOSED_MARK if is_exposed else text


# The damage of attack past armor: what reached Block and HP, as dealt (overkill included).
static func _past_armor(attack: CombatForecast.AttackForecast) -> int:
	return maxi(attack.damage - attack.armor_damage, 0)


# The profile rules attack met, in TAG_FORMAT's order: Smash, Slip, Steadfast.
static func _tags_of(attack: CombatForecast.AttackForecast) -> PackedStringArray:
	var tags: PackedStringArray = []
	for profile: WeaponProfile.Profile in [
		WeaponProfile.Profile.POWER, WeaponProfile.Profile.NIMBLE, WeaponProfile.Profile.BALANCE,
	]:
		var met: bool = false
		match profile:
			WeaponProfile.Profile.POWER:
				met = attack.is_smash
			WeaponProfile.Profile.NIMBLE:
				met = attack.is_slip
			WeaponProfile.Profile.BALANCE:
				met = attack.is_steadfast
		if met:
			tags.append(ProfileMark.rule_name(profile))
	return tags


# unit_id's first attack in exchange that landed; null when none did.
static func _first_landed(
		exchange: CombatForecast.ExchangeForecast, unit_id: String
) -> CombatForecast.AttackForecast:
	for attack: CombatForecast.AttackForecast in exchange.attacks:
		if attack.attacker_id == unit_id and attack.is_hit:
			return attack
	return null


# attack's stages, one per line, with _CRIT_CHANCE_LINE before the multipliers when it can crit and
# the preview's hit didn't (ForecastRolls never crits, so this is every hit that can); then stages
# 6 to 8, what armor, Block and HP took (_LAYER_LINES), and the rules it met.
static func _strike_lines(attack: CombatForecast.AttackForecast) -> PackedStringArray:
	var lines: PackedStringArray = attack.breakdown.to_text().split(HIT_BREAKDOWN_SEPARATOR)
	if attack.crit_chance >= 0 and not attack.is_crit:
		# HitBreakdown.to_text ends with the multipliers and the damage; stage 3 sits before them.
		lines.insert(maxi(lines.size() - 2, 0), _CRIT_CHANCE_LINE % [attack.crit_chance])
	if attack.skipped_armor_and_block:
		lines.append(_SKIPPED_LAYERS_LINE)
	else:
		lines.append(_LAYER_LINES[0] % [attack.armor_damage, attack.armor_spent])
		lines.append(_LAYER_LINES[1] % [attack.block_damage, attack.block_lost])
	lines.append(_LAYER_LINES[2] % [attack.hp_damage])
	var tags: PackedStringArray = _tags_of(attack)
	if not tags.is_empty():
		lines.append(", ".join(tags))
	return lines


# Each tag as the Hits cell adds it after a hit (TAG_FORMAT).
static func _tag_texts(tags: PackedStringArray) -> PackedStringArray:
	var texts: PackedStringArray = []
	for tag: String in tags:
		texts.append(TAG_FORMAT % [tag])
	return texts


## One row of the forecast: a label and one cell per column.
class Row:
	extends RefCounted

	## What the row shows, such as "Hit".
	var label: String = ""
	## The acting unit's cell.
	var actor: String = ""
	## The target's cell.
	var target: String = ""
	## The icon beside the acting unit's cell (its weapon's, on the Weapon and Staff rows); null
	## for none.
	var actor_icon: Texture2D = null
	## The icon beside the target's cell; null for none.
	var target_icon: Texture2D = null


## One unit's predicted HP and Stance, which its [HpBar] and [StancePips] flash between.
class Flash:
	extends RefCounted

	## The unit.
	var unit_id: String = ""
	## Its HP now.
	var hp_before: int = 0
	## Its HP after the action, never below 0; above [member hp_before] for a heal.
	var hp_after: int = 0
	## Its Stance now.
	var stance_before: int = 0
	## Its Stance after the action, never above [member stance_before].
	var stance_after: int = 0

	## Whether the action changes its HP.
	func changes_hp() -> bool:
		return hp_after != hp_before

	## Whether the action breaks any of its Stance.
	func breaks_stance() -> bool:
		return stance_after < stance_before


## One side's hit stages for the breakdown toggle.
class Breakdown:
	extends RefCounted

	## The unit whose hit it is.
	var unit_id: String = ""
	## Its heading: the unit's name ([method BattleText.name_of]).
	var label: String = ""
	## One line per stage, as [method CombatForecast.HitBreakdown.to_text] lists them.
	var lines: PackedStringArray = []
	## Which of the unit's attacks in the exchange it is, from 1: its first landed hit, or a later
	## one whose stages differ.
	var hit_number: int = 1


## The counter line's rolls ([member ForecastViewModel.counter]): of the first hit rolls, as many
## as it is made with, each that can miss does; a hit at 100 can't (2RN at 100 never misses), so it
## lands. Then as [ForecastRolls] decides (hits land, chances fail, the first candidate). Draws
## nothing, so it shifts no stream.
class CounterRolls:
	extends ForecastRolls

	var _misses: int = 0
	var _hit_rolls: int = 0

	## [param misses]: how many hit rolls come first, each missing unless it is certain.
	func _init(misses: int) -> void:
		_misses = misses

	func _draw_hit_2rn(_hit_percent: int, odds: float) -> bool:
		_hit_rolls += 1
		return _hit_rolls > _misses or odds >= 1.0
