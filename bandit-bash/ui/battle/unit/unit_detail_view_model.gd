# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_detail_view_model.gd
# Author:
# Created:  November 7, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name UnitDetailViewModel
extends RefCounted
## Everything the session holds about one unit on the board, player or enemy, as plain data for the
## [UnitDetailPanel] (CUnitDetail6 and its states; game-vision.md, Units, Weapons and equipment).
##
## [method build] reads state, [method CombatSession.stats], the effect engine's instances, the
## intents and, for a player unit, its run record, and never changes them. It holds no rule: every
## number and source line is the session's ([method StatSheet.explain]), the grid's numbers
## [method HudViewModel.effective_values]', every name [BattleText]'s, every effect line
## [method EffectDefinition.describe]'s. A stat's bonus is split by what gives it: the prefix's
## effect (gold) or any other effect (blue); level gains and lasting deltas count as base. Effects
## are grouped by carrier: traits, each slot's item ([GearCard]), and the army's heirlooms.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## Where a stat's change comes from, for its colour: none (base), the prefix, or anything else.
enum Bonus { BASE = 0, PREFIX = 1, GEAR = 2 }

## The effect id of a unit's prefix source ([method UnitInstance.stat_sources]).
const PREFIX_SOURCE: String = "prefix"

## The effect ids of a unit's sources that count as its base: its level's gains and its upgrade;
## every id starting [constant DELTA_SOURCE] too (level-ups and other lasting deltas).
const BASE_SOURCES: PackedStringArray = ["level", "upgrade", "sidearm"]

## The start of a lasting delta's effect id ([method UnitInstance.stat_sources]).
const DELTA_SOURCE: String = "delta:"

## The grid cells that show one stat with its effects, by their short names.
const GRID_STAT_KEYS: Dictionary[String, int] = {
	"DEF": CombatValue.Key.DEF,
	"RES": CombatValue.Key.RES,
	"MOV": CombatValue.Key.MOVEMENT,
}

## The gear slots' names on their cards.
const SLOT_WEAPON: String = "Weapon"
const SLOT_EQUIPMENT: String = "Equipment"
const SLOT_POUCH: String = "Pouch"

## The grid's explanation line: [code]%s[/code] the cell's name, [code]%d[/code] its value, then
## the sum it is made of.
const EXPLAIN_FORMAT: String = "%s %d = %s."

# ASSUMPTION: (P24 404) the explanations' wording is a draft for the wording pass; every number in
# them is the session's breakdown.
## DMG's sum: the Attack breakdown ("7 Simple Lance"), then MGT and its value.
const EXPLAIN_DAMAGE: String = "%s + MGT %d"

## CRIT's rule after its sum: [code]%s[/code] the crit multiplier ("2", "3").
const EXPLAIN_CRIT_RULE: String = " Only against an Exposed foe (Stance 0), for ×%s damage."

## AS's sum: SPD, carried weight and CON.
const EXPLAIN_SPEED: String = "SPD %d − max(0, weight %d − CON %d)"

## HIT's rule after its sum.
const EXPLAIN_HIT_RULE: String = " Before the target's Avoid."

## DMG, HIT and CRIT's explanation when the unit can't strike: holding a staff.
const EXPLAIN_STAFF: String = "%s —: a staff doesn't strike."

## DMG, HIT and CRIT's explanation when the unit can't strike: an empty Weapon slot.
const EXPLAIN_UNARMED: String = "%s —: no weapon in hand."

## The Pouch card's uses line: [code]%d[/code] uses left, [code]%s[/code] the use or uses word,
## then when they refill ([constant USES_COMBAT] or [constant USES_RUN]).
const USES_FORMAT: String = "%d %s left · %s"

## When a per-battle item's uses refill, on its uses line.
const USES_COMBAT: String = "this battle"

## When a per-run item's uses refill (never), on its uses line.
const USES_RUN: String = "this run"

## The prefix card's text: [code]%s[/code] its stat changes ("+3 MGT").
const PREFIX_TEXT_FORMAT: String = "%s."

# ASSUMPTION: (P24 408) the Guildhall's re-roll is the game's (decisions.md); the line's
# words are the board's, a draft for the wording pass.
## Added to a player unit's prefix text: a Guildhall re-rolls it.
const PREFIX_REROLL_TEXT: String = " Re-rolled at a Guildhall."

## The kind written on a trait card, a heirloom's, a curse's and a prefix's.
const KIND_TRAIT: String = "Trait"
const KIND_HEIRLOOM: String = "Heirloom"
const KIND_CURSE: String = "Curse"
const KIND_PREFIX: String = "Prefix"

## The Extended rows' labels (P24 209): drafts for the wording pass, each stating the game's rule.
const ROW_DAMAGE: String = "Damage"
const ROW_REACH: String = "Reach"
const ROW_CRIT: String = "Crits"
const ROW_WEIGHT: String = "Weight"
const ROW_EFFECTIVE: String = "Effective vs"
const ROW_USES: String = "Uses"
const ROW_TRIGGER: String = "Trigger"
const ROW_CHARGES: String = "Charges"
const ROW_COUNT: String = "Count"
const ROW_NEXT: String = "Next"
const ROW_GROWTH: String = "Growth"

## Extended's Reach value: [code]%s[/code] the range ("1", "1–2") and "tile" or "tiles".
const REACH_FORMAT: String = "%s %s"

## Extended's Crits value: [code]%s[/code] the multiplier.
const CRIT_ROW_FORMAT: String = "×%s damage against an Exposed foe (Stance 0)"

## Extended's Weight value: the weapon's weight, then the unit's CON, then the Attack Speed it
## costs ([constant WEIGHT_FREE_TEXT] at 0).
const WEIGHT_ROW_FORMAT: String = "%d against CON %d: %s"

## Extended's Weight value's end while CON carries it all.
const WEIGHT_FREE_TEXT: String = "no Attack Speed lost"

## Extended's Weight value's end while it costs Attack Speed: [code]%d[/code] the loss.
const WEIGHT_COST_FORMAT: String = "−%d Attack Speed"

## Extended's Uses value: [code]%d[/code] the uses, then when they refill.
const USES_ROW_FORMAT: String = "%d, refilled %s"

## When per-battle uses refill, on Extended's Uses row.
const REFILL_COMBAT: String = "at the start of every battle"

## When per-run uses refill, on Extended's Uses row.
const REFILL_RUN: String = "never: spent for good"

## Extended's Count value: [code]%d[/code] the count, the period, then the lane's word.
const COUNT_ROW_FORMAT: String = "%d / %d %s"

## Extended's Next value: [code]%d[/code] how many more it counts before it fires.
const NEXT_ROW_FORMAT: String = "%d more until it fires"

## Extended's Charges value: [code]%d[/code] the charges left, then the lane's word.
const CHARGES_ROW_FORMAT: String = "%d left %s"

## Extended's Trigger value for an always-on effect.
const ALWAYS_TEXT: String = "Always on"

## Extended's Growth value on a prefix card: its growth changes ("+25% MGT").
const GROWTH_ROW_FORMAT: String = "%+d%% %s"

## The combat values the panel lists after Attack Speed, in order: each its short name and
## [enum CombatValue.Key]. Hit, Crit and the range are the weapon's, so they go on its line too.
## Attack Speed isn't a row: its key holds only modifiers, on a base the exchange's rule
## computes ([member attack_speed]).
const COMBAT_ROWS: Array[Array] = [
	["Avoid", CombatValue.Key.AVOID],
	["AtkX", CombatValue.Key.ATK_X],
	["Weight", CombatValue.Key.NET_WEIGHT],
	["Shove", CombatValue.Key.SHOVE_DISTANCE],
]

## The weapon-borne values listed with the combat rows, so their sources show: each its short name
## and [enum CombatValue.Key].
const WEAPON_ROWS: Array[Array] = [
	["Hit", CombatValue.Key.HIT],
	["Crit", CombatValue.Key.CRIT_CHANCE],
]

## The max Stance row's short name, in [member stat_rows] after HP; its value is
## [constant CombatValue.Key.STANCE_MAX], as HP's is the maximum.
const STANCE_LABEL: String = "Stance"

## Each [enum EnemyIntent.Kind]'s verb in the intent line, by value.
const INTENT_TEXT: Array[String] = [
	"Attack", "Heal", "Guard", "Advance", "Use an object", "Signature move",
]

## A powder keg's name: [code]%s[/code] its name ("Powder Keg", which its sprite keys by), then
## its tier's numeral ([method KegTierMark.numeral_of]). [UnitPanel]'s default too.
const KEG_NAME_FORMAT: String = "%s · Tier %s"

## A powder keg's blast, its trait line: [code]%d[/code] its splash damage
## ([method MapObjects.keg_splash]). [UnitPanel]'s default too.
const KEG_BLAST_FORMAT: String = (
		"Explodes when hit, dealing %d splash damage to every unit within 1 tile."
)

## [constant KEG_BLAST_FORMAT] with its keyword marked, for the panel's [EffectText].
const KEG_BLAST_MARKED_FORMAT: String = (
		"Explodes when hit, dealing %d splash [kw=damage]damage[/kw] to every unit within 1 tile."
)

## A powder keg's trait line label: [code]%s[/code] its tier's numeral.
const KEG_TIER_LABEL_FORMAT: String = "Tier %s"

# The key the army's effects go under in _effects_by_owner: no instance id is empty.
const _ARMY_KEY: String = ""

# Every catalog item by its display name, built on the first _item_definition().
static var _items_by_name: Dictionary[String, ItemDefinition] = {}
static var _is_item_index_built: bool = false

## Its instance id.
var unit_id: String = ""
## Its name ([method BattleText.name_of]).
var name: String = ""
## Its unit type's display name ("Battle Medic"; [method BattleText.type_name]).
var type_name: String = ""
## Its unit type's content id, for its sprite; never shown as text.
var type_id: String = ""
## Its side.
var side: CombatFact.CombatSide = CombatFact.CombatSide.NONE
## The seat that owns it ([method CombatState.seat_of]); -1 for none (an enemy).
var seat: int = -1
## Whether it is its army's commander.
var is_commander: bool = false
## HP now.
var hp: int = 0
## Maximum HP ([method CombatSession.stats]).
var max_hp: int = 0
## Stance now.
var stance: int = 0
## Stance after a refresh ([constant CombatValue.Key.STANCE_MAX]).
var stance_max: int = 0
## Block now.
var block: int = 0
## Whether it may gain Block; false under Haunted's ban or any other
## ([constant CombatValue.Permission.CAN_GAIN_BLOCK]), so the ban mark shows by its HP bar.
var can_gain_block: bool = true
## The base stats' short names, in [constant HudViewModel.STAT_ROWS] order.
var stat_names: PackedStringArray = []
## The base stats' values, in the same order.
var stat_values: PackedInt32Array = []
## Maximum HP, max Stance ([constant STANCE_LABEL]; left out at 0 with nothing changing it, as on
## a map object), then the base stats, each with its sources and, for a player unit, its growth.
var stat_rows: Array[ValueRow] = []
## Attack Speed with no exchange under way ([method ExchangeResolver.attack_speed]): SPD less the
## weight CON doesn't carry, effects included.
var attack_speed: int = 0
## The combat values' short names, in [constant COMBAT_ROWS] order.
var combat_names: PackedStringArray = []
## The combat values, in the same order.
var combat_values: PackedInt32Array = []
## Attack Speed, the [constant COMBAT_ROWS] values, then the [constant WEAPON_ROWS] ones, each
## with its sources.
var combat_rows: Array[ValueRow] = []
## Crit chance against an Exposed foe, effects included.
var crit_chance: int = 0
## The crit multiplier of the weapon in hand: its type's ([method DamagePipeline.crit_base]),
## effects included ([method crit_multiplier_of]); a base saved before the type set it is ignored.
var crit_x: float = 0.0
## The Weapon slot; null when it holds nothing.
var weapon: WeaponLine = null
## The stowed weapon in the Pouch; null for none.
var stowed: WeaponLine = null
## The Equipment slot's name; empty for none.
var equipment_name: String = ""
## The Equipment's icon ([method BattleText.item_icon]); null for none.
var equipment_icon: Texture2D = null
## The Equipment's effect lines.
var equipment_effects: Array[EffectLine] = []
## The Pouch item's name (a consumable or trinket); empty for none or a stowed weapon, which is
## [member stowed].
var pouch_name: String = ""
## The Pouch item's icon; null for none or a stowed weapon.
var pouch_icon: Texture2D = null
## The Pouch item's effect lines.
var pouch_effects: Array[EffectLine] = []
## The unit type's traits.
var traits: Array[EffectLine] = []
## Its army's heirlooms and curses; empty for enemies, which have none.
var heirlooms: Array[EffectLine] = []
## Its active modifiers, one per source, as its [ModifierRow] shows them
## ([method ModifierViewModel.read_unit]).
var modifiers: Array[ModifierViewModel] = []
## Its movement type, readable ("Mounted").
var movement_name: String = ""
## Its tags (Armored, Mounted, Flier, Terror), as content writes them.
var tags: PackedStringArray = []
## Whether it has taken its turn's action, with no second move left.
var has_acted: bool = false
## Its level: a player unit's from its run record when there is one, else the battle's
## ([member CombatUnitState.level]).
var level: int = 1
## Its prefix's display name ("Sturdy"), from the battle's [member CombatUnitState.prefix_id];
## empty for none.
var prefix_name: String = ""
## A player unit's XP toward its next level; -1 when there is no run record.
var xp: int = -1
## XP per level ([member CombatRewardRules.xp_per_level]); 0 when [member xp] isn't shown.
var xp_per_level: int = 0
## An enemy's next action as the intents show it, such as "Attack Archer"; empty with no intent,
## for a player unit, or while the intents are hidden.
var intent_text: String = ""
## An enemy's target rule as its intent states it; empty as [member intent_text].
var target_rule_text: String = ""
## An enemy's signature move's name; empty for one without.
var signature_name: String = ""
## The signature move's effect text.
var signature_text: String = ""
## [member signature_text] with its keywords marked, for the panel's [EffectText]
## ([method EffectDefinition.describe_marked]).
var signature_marked_text: String = ""
## The signature move's counter now, toward [member signature_period].
var signature_count: int = 0
## Events the signature move's counter counts to before it fires; 0 when it has no counter.
var signature_period: int = 0
## Whether the intents show the signature move firing at the coming enemy Phase Start.
var is_signature_next: bool = false
## Its place among its side's units on the map, from 0, for the pop-up's previous and next.
var place: int = 0
## How many units its side has on the map.
var side_count: int = 1
## HP growth, in percent, for the header; -1 when not shown (an enemy, no run record).
var hp_growth: int = -1
## CON now, which carried weight is set against.
var con: int = 0
## Its Shove distance, in tiles ([constant CombatValue.Key.SHOVE_DISTANCE]).
var shove: int = 0
## The weight Attack Speed counts ([constant CombatValue.Key.NET_WEIGHT]): the held weapon's, the
## Pouch's per-item weight and the Equipment's, with effects.
var carried_weight: int = 0
## The effective grid in [constant HudViewModel.EFFECTIVE_NAMES] order, each cell explained.
var grid: Array[GridCell] = []
## The gear cards in the board's slot order: Weapon, Equipment, Pouch (a stowed weapon's card when
## the Pouch holds one).
var gear: Array[GearCard] = []
## The prefix's card; null for no prefix.
var prefix: EffectLine = null
## An enemy's intent, as UR16's description draws it; null for a player unit, an enemy with no
## intent, or while the intents are hidden.
var intent: IntentViewModel.Entry = null
## Whether the seat's intents are hidden (Clouded Sight), so an enemy's Intent section says so.
var is_intent_hidden: bool = false


## [param unit_id]'s detail on [param session]; null when it isn't on the map.
## [param run_unit]: its run record, for a player unit's level, XP and growths; null shows none.
## [param shows_intent]: false while the seat's intents are hidden, so the pop-up hides them too.
static func build(
		session: CombatSession,
		unit_id: String,
		run_unit: UnitInstance = null,
		shows_intent: bool = true,
) -> UnitDetailViewModel:
	var state: CombatState = session.state
	if unit_id.is_empty() or not state.has_unit(unit_id):
		return null
	var unit: CombatUnitState = state.unit(unit_id)
	var sheet: StatSheet = session.stats(unit_id)
	var view: UnitDetailViewModel = UnitDetailViewModel.new()
	view.unit_id = unit_id
	view.name = BattleText.name_of(session, unit_id)
	view.type_name = BattleText.type_name(unit.unit_type)
	view.type_id = unit.unit_type
	view.side = unit.side
	view.seat = state.seat_of(unit_id)
	view.is_commander = session.commander_ids.values().has(unit_id)
	view.hp = unit.hp
	view.max_hp = sheet.get_int(CombatValue.Key.HP)
	view.stance = unit.stance
	view.stance_max = sheet.get_int(CombatValue.Key.STANCE_MAX)
	view.block = unit.block
	view.can_gain_block = sheet.is_allowed(CombatValue.Permission.CAN_GAIN_BLOCK)
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	view.level = unit.level
	var prefix: UnitPrefixDefinition = (
			catalog.unit_prefix(unit.prefix_id) if not unit.prefix_id.is_empty() else null
	)
	view.prefix_name = prefix.display_name if prefix != null else ""
	if prefix != null:
		view.prefix = _prefix_line(prefix, unit.side == CombatFact.CombatSide.PLAYER)
	var groups: Dictionary[String, Bonus] = _source_groups(session, unit_id)
	view.stat_rows.append(_value_row(sheet, "HP", CombatValue.Key.HP, groups))
	# The Stance row sits with the stat rows after HP, and only a max of 0 that nothing
	# changes (a map object) hides it, so a curse taking a unit to 0 still shows why.
	var stance_row: ValueRow = _value_row(
			sheet, STANCE_LABEL, CombatValue.Key.STANCE_MAX, groups
	)
	if stance_row.value > 0 or not stance_row.sources.is_empty():
		view.stat_rows.append(stance_row)
	for row: Array in HudViewModel.STAT_ROWS:
		view.stat_names.append(row[0] as String)
		view.stat_values.append(sheet.get_int(row[1] as int))
		view.stat_rows.append(_value_row(sheet, row[0] as String, row[1] as int, groups))
	if run_unit != null:
		_add_progress(view, run_unit, catalog)
		view.hp_growth = view.stat_rows[0].growth
	view.con = sheet.get_int(CombatValue.Key.CON)
	view.shove = sheet.get_int(CombatValue.Key.SHOVE_DISTANCE)
	view.carried_weight = sheet.get_int(CombatValue.Key.NET_WEIGHT)
	# A read: the exchange's rule, with no action in flight, changes nothing.
	view.attack_speed = ExchangeResolver.attack_speed(session.engine, unit_id, null).get_int()
	var speed: ValueRow = ValueRow.new()
	speed.label = "Atk Spd"
	speed.value = view.attack_speed
	view.combat_rows.append(speed)
	for row: Array in COMBAT_ROWS:
		view.combat_names.append(row[0] as String)
		view.combat_values.append(sheet.get_int(row[1] as int))
		view.combat_rows.append(_value_row(sheet, row[0] as String, row[1] as int, groups))
	for row: Array in WEAPON_ROWS:
		view.combat_rows.append(_value_row(sheet, row[0] as String, row[1] as int, groups))
	view.crit_chance = sheet.get_int(CombatValue.Key.CRIT_CHANCE)
	view.crit_x = crit_multiplier_of(
			session.engine, unit_id, state.weapon_type_of(unit.equipped_weapon_id)
	)
	view.movement_name = (
			CombatGrid.MovementType.find_key(unit.movement_type) as String
	).capitalize()
	view.tags = unit.tags.duplicate()
	view.has_acted = unit.has_acted and not unit.is_second_move_pending
	_add_gear(view, session, unit, sheet)
	_add_grid(view, session, unit_id, sheet, groups)
	_add_cards(view)
	view.modifiers = ModifierViewModel.read_unit(
			session, unit_id, ModifierGlyphTable.load_default()
	)
	_add_keg(view, state, unit_id)
	_add_place(view, state, unit)
	if unit.side == CombatFact.CombatSide.ENEMY:
		view.is_intent_hidden = not shows_intent
		_add_enemy(view, session, unit, catalog, shows_intent)
	return view


## [param unit_id]'s crit multiplier with a weapon of [param weapon_type] in hand, read through
## [param engine]: the type's base ([method DamagePipeline.crit_base]: ×2, daggers ×3) and every
## [constant CombatValue.Key.CRIT_X] modifier on the unit (Loaded Die's ×1.5 replaces the base), as
## [method DamagePipeline.crit_multiplier] reads it for a hit. The sheet's own base is never read,
## so a battle saved with a per-weapon multiplier shows the type's.
static func crit_multiplier_of(
		engine: EffectEngine, unit_id: String, weapon_type: String
) -> float:
	var label: String = weapon_type if not weapon_type.is_empty() else "rule"
	return DamagePipeline.value_with_base(
			engine, unit_id, CombatValue.Key.CRIT_X, DamagePipeline.crit_base(weapon_type), label,
			null
	).total


## [param instance]'s Extended rows: its trigger, its charges left and, on an every-Nth counter,
## the count and how many more it takes to fire. Read only.
static func effect_rows(instance: EffectInstance) -> Array[DetailRow]:
	var rows: Array[DetailRow] = []
	var effect: EffectDefinition = instance.definition
	if effect == null:
		return rows
	var trigger: String = EffectTerms.TRIGGER_TEXT.get(effect.trigger, "")
	if effect.trigger == EffectTerms.Trigger.ALWAYS:
		trigger = ALWAYS_TEXT
	if not trigger.is_empty():
		rows.append(DetailRow.of(ROW_TRIGGER, trigger))
	if instance.charges_left >= 0:
		rows.append(DetailRow.of(ROW_CHARGES, CHARGES_ROW_FORMAT % [
			instance.charges_left, _lane_word(effect.charge_lane),
		]))
	for condition: EffectCondition in effect.conditions:
		var counter: CounterCondition = condition as CounterCondition
		if counter == null or counter.count <= 0:
			continue
		if counter.mode != CounterCondition.Mode.EVERY_NTH:
			continue
		var count: int = instance.get_counter(counter.lane)
		rows.append(DetailRow.of(ROW_COUNT, COUNT_ROW_FORMAT % [
			count, counter.count, _lane_word(counter.lane),
		]))
		rows.append(DetailRow.of(ROW_NEXT, NEXT_ROW_FORMAT % [maxi(counter.count - count, 1)]))
	return rows


## The base stats as "MGT 7" pairs, for one line.
func stat_pairs() -> PackedStringArray:
	var pairs: PackedStringArray = []
	for i: int in stat_names.size():
		pairs.append("%s %d" % [stat_names[i], stat_values[i]])
	return pairs


## Attack Speed, then the combat values, as "Avoid 10" pairs, for one line.
func combat_pairs() -> PackedStringArray:
	var pairs: PackedStringArray = ["Atk Spd %d" % [attack_speed]]
	for i: int in combat_names.size():
		pairs.append("%s %d" % [combat_names[i], combat_values[i]])
	return pairs


# The effects on unit_id that set its base (level gains, upgrade, lasting deltas) or its prefix,
# by instance id, which every modifier they make carries as its source id; any other is GEAR.
static func _source_groups(session: CombatSession, unit_id: String) -> Dictionary[String, Bonus]:
	var groups: Dictionary[String, Bonus] = {}
	for instance: EffectInstance in session.engine.get_instances():
		if instance.owner == null or instance.definition == null:
			continue
		if instance.owner.holder_id != unit_id:
			continue
		var id: String = instance.definition.id
		if id == PREFIX_SOURCE:
			groups[instance.instance_id] = Bonus.PREFIX
		elif BASE_SOURCES.has(id) or id.begins_with(DELTA_SOURCE):
			groups[instance.instance_id] = Bonus.BASE
	return groups


# The prefix's card: its stat changes as its text, with the Guildhall's re-roll for a player unit,
# and its growth changes as its one Extended row.
static func _prefix_line(prefix: UnitPrefixDefinition, is_player: bool) -> EffectLine:
	var changes: PackedStringArray = []
	for stat: int in prefix.stat_deltas:
		changes.append("%+d %s" % [prefix.stat_deltas[stat], _stat_name(stat)])
	if prefix.hit_delta != 0:
		changes.append("%+d Hit" % [prefix.hit_delta])
	var line: EffectLine = EffectLine.new()
	line.label = prefix.display_name
	line.kind = KIND_PREFIX
	line.text = PREFIX_TEXT_FORMAT % [", ".join(changes)]
	if is_player:
		line.text += PREFIX_REROLL_TEXT
	line.marked_text = line.text
	var growths: PackedStringArray = []
	for stat: int in prefix.growth_deltas:
		growths.append(GROWTH_ROW_FORMAT % [prefix.growth_deltas[stat], _stat_name(stat)])
	if not growths.is_empty():
		line.extended.append(DetailRow.of(ROW_GROWTH, ", ".join(growths)))
	return line


# stat's short name ("MGT"), as HudViewModel.STAT_ROWS names it; "HP" for HP.
static func _stat_name(stat: int) -> String:
	var key: int = CombatValue.STAT_KEYS.get(stat, -1)
	if key == CombatValue.Key.HP:
		return "HP"
	for row: Array in HudViewModel.STAT_ROWS:
		if row[1] == key:
			return row[0] as String
	return ""


# The effective grid, each value from HudViewModel.effective_values and its explanation built from
# the breakdowns that value sums, so the two always agree.
static func _add_grid(
		view: UnitDetailViewModel,
		session: CombatSession,
		unit_id: String,
		sheet: StatSheet,
		groups: Dictionary[String, Bonus],
) -> void:
	var values: PackedInt32Array = HudViewModel.effective_values(session, unit_id)
	var held: CombatState.WeaponStats = session.state.equipped_weapon(unit_id)
	var can_strike: bool = held != null and not held.is_staff()
	var mgt: ValueBreakdown = sheet.explain(CombatValue.Key.MGT)
	var speed: ValueBreakdown = ExchangeResolver.attack_speed(session.engine, unit_id, null)
	for i: int in values.size():
		var cell: GridCell = GridCell.new()
		cell.label = HudViewModel.EFFECTIVE_NAMES[i]
		cell.value = values[i]
		cell.is_shown = can_strike or i >= HudViewModel.STRIKE_VALUES
		var parts: Array[ValueBreakdown] = []
		var sum: String = ""
		var rule: String = ""
		match i:
			0:
				var attack: ValueBreakdown = sheet.explain(DamageStage.Key.ATTACK)
				parts = [attack, mgt]
				sum = EXPLAIN_DAMAGE % [_lines_text(attack), mgt.get_int()]
				if _has_modifier(mgt):
					sum += " (%s)" % [_lines_text(mgt)]
			1:
				parts = [sheet.explain(CombatValue.Key.HIT)]
				sum = _lines_text(parts[0])
				rule = EXPLAIN_HIT_RULE
			2:
				parts = [sheet.explain(CombatValue.Key.CRIT_CHANCE)]
				sum = "%d + %s" % [ExchangeResolver.CRIT_BASE, _lines_text(parts[0])]
				rule = EXPLAIN_CRIT_RULE % [String.num(view.crit_x)]
			3:
				parts = [sheet.explain(CombatValue.Key.SPD), speed]
				sum = EXPLAIN_SPEED % [
					sheet.get_int(CombatValue.Key.SPD), view.carried_weight, view.con,
				]
				for line: ValueBreakdown.Line in speed.lines:
					if line.applied and line.modifier != null:
						sum += " " + line.text
			_:
				var key: int = GRID_STAT_KEYS.get(cell.label, CombatValue.Key.DEF) as int
				parts = [sheet.explain(key)]
				sum = _lines_text(parts[0])
		cell.bonus = _bonus_of(parts, groups)
		cell.explanation = EXPLAIN_FORMAT % [cell.label, cell.value, sum] + rule
		if not cell.is_shown:
			cell.bonus = Bonus.BASE
			cell.explanation = (EXPLAIN_STAFF if held != null else EXPLAIN_UNARMED) % [cell.label]
		view.grid.append(cell)


# The gear cards, from the slots _add_gear read: each item's rarity and kind from the catalog item
# of its name (combat keeps no content id for an item; item names are unique), and its Extended
# rows.
# ASSUMPTION: (P24 407) a stowed weapon's card takes the Pouch slot, so every unit shows three.
static func _add_cards(view: UnitDetailViewModel) -> void:
	view.gear.append(_weapon_card(SLOT_WEAPON, view.weapon, view, true))
	view.gear.append(_item_card(
			SLOT_EQUIPMENT, view.equipment_name, view.equipment_icon, view.equipment_effects
	))
	if view.stowed != null:
		view.gear.append(_weapon_card(SLOT_POUCH, view.stowed, view, false))
	else:
		view.gear.append(_item_card(
				SLOT_POUCH, view.pouch_name, view.pouch_icon, view.pouch_effects
		))


# A weapon slot's card; is_held for the Weapon slot, whose weight Attack Speed counts.
static func _weapon_card(
		slot: String, line: WeaponLine, view: UnitDetailViewModel, is_held: bool
) -> GearCard:
	var card: GearCard = GearCard.new()
	card.slot = slot
	if line == null:
		return card
	card.name = line.name
	card.icon = line.icon
	card.weapon = line
	card.effects = line.effects
	card.kind = "staff" if line.is_staff else line.weapon_type.to_lower()
	var definition: ItemDefinition = _item_definition(line.name)
	if definition != null:
		card.rarity = definition.rarity
	if not line.is_staff:
		card.extended.append(DetailRow.of(ROW_DAMAGE, "%d %s" % [line.damage, line.damage_type]))
	var tiles: String = "tile" if line.range_max == 1 else "tiles"
	card.extended.append(DetailRow.of(ROW_REACH, REACH_FORMAT % [line.range_text(), tiles]))
	if not line.is_staff:
		card.extended.append(DetailRow.of(ROW_CRIT, CRIT_ROW_FORMAT % [String.num(line.crit_x)]))
	if is_held:
		var cost: int = maxi(view.carried_weight - view.con, 0)
		var end: String = WEIGHT_FREE_TEXT if cost == 0 else WEIGHT_COST_FORMAT % [cost]
		card.extended.append(DetailRow.of(ROW_WEIGHT, WEIGHT_ROW_FORMAT % [
			line.weight, view.con, end,
		]))
	if not line.effective_against.is_empty():
		card.extended.append(DetailRow.of(ROW_EFFECTIVE, ", ".join(line.effective_against)))
	return card


# An Equipment or Pouch card: a consumable's uses from its use effect's charges, its Extended rows
# its effects' and its uses' refill.
static func _item_card(
		slot: String, item_name: String, icon: Texture2D, effects: Array[EffectLine]
) -> GearCard:
	var card: GearCard = GearCard.new()
	card.slot = slot
	card.name = item_name
	card.icon = icon
	card.effects = effects
	if item_name.is_empty():
		return card
	var definition: ItemDefinition = _item_definition(item_name)
	card.kind = "equipment" if slot == SLOT_EQUIPMENT else "trinket"
	if definition != null:
		card.rarity = definition.rarity
	var equipment: EquipmentDefinition = definition as EquipmentDefinition
	if equipment != null and not equipment.category.is_empty():
		card.kind = equipment.category
	for effect: EffectLine in effects:
		card.extended.append_array(effect.extended)
	var consumable: ConsumableDefinition = definition as ConsumableDefinition
	if consumable == null:
		return card
	card.kind = "consumable"
	if consumable.uses <= 0:
		return card
	card.uses_lane = consumable.uses_lane
	card.uses_left = consumable.uses
	for effect: EffectLine in effects:
		if effect.charges_left >= 0:
			card.uses_left = effect.charges_left
	var refill: String = REFILL_COMBAT
	if consumable.uses_lane == EffectTerms.Lane.CAMPAIGN:
		refill = REFILL_RUN
	card.extended.append(DetailRow.of(ROW_USES, USES_ROW_FORMAT % [consumable.uses, refill]))
	return card


# The catalog item named item_name (weapons, staves, equipment, trinkets, consumables); null for
# none. The index is built on the first call, as BattleText's icon index is.
static func _item_definition(item_name: String) -> ItemDefinition:
	if not _is_item_index_built:
		_is_item_index_built = true
		var kinds: Array[EffectCatalog.Kind] = [
			EffectCatalog.Kind.WEAPON, EffectCatalog.Kind.EQUIPMENT, EffectCatalog.Kind.TRINKET,
			EffectCatalog.Kind.CONSUMABLE,
		]
		for kind: EffectCatalog.Kind in kinds:
			for resource: Resource in EffectCatalog.all_of(kind):
				var item: ItemDefinition = resource as ItemDefinition
				if item != null and not item.display_name.is_empty():
					_items_by_name[item.display_name] = item
	return _items_by_name.get(item_name, null)


# Every applied line of breakdown, as the session words them ("80 Simple Lance +5 Band").
static func _lines_text(breakdown: ValueBreakdown) -> String:
	var parts: PackedStringArray = []
	for line: ValueBreakdown.Line in breakdown.lines:
		if line.applied:
			parts.append(line.text)
	return " ".join(parts)


# Whether any applied line of breakdown is a modifier's.
static func _has_modifier(breakdown: ValueBreakdown) -> bool:
	for line: ValueBreakdown.Line in breakdown.lines:
		if line.applied and line.modifier != null:
			return true
	return false


# Where breakdowns' changes come from: PREFIX if the prefix changes any, else GEAR if any other
# effect does, else BASE.
# ASSUMPTION: (P24 401) a cell both change takes the prefix's gold.
static func _bonus_of(
		breakdowns: Array[ValueBreakdown], groups: Dictionary[String, Bonus]
) -> Bonus:
	var found: Bonus = Bonus.BASE
	for breakdown: ValueBreakdown in breakdowns:
		for line: ValueBreakdown.Line in breakdown.lines:
			if not line.applied or line.modifier == null:
				continue
			var group: Bonus = groups.get(line.modifier.source_id, Bonus.GEAR)
			if group == Bonus.PREFIX:
				return Bonus.PREFIX
			if group == Bonus.GEAR:
				found = Bonus.GEAR
	return found


# The words for lane: "this battle" or "this run".
static func _lane_word(lane: EffectTerms.Lane) -> String:
	return USES_RUN if lane == EffectTerms.Lane.CAMPAIGN else USES_COMBAT


# A powder keg's tier beside its name, and its blast as its one trait line: its own reactions are
# the map object's, which no trait list shows.
static func _add_keg(view: UnitDetailViewModel, state: CombatState, unit_id: String) -> void:
	var tier: int = MapObjects.keg_tier_of(state, unit_id)
	if tier <= 0:
		return
	var numeral: String = KegTierMark.numeral_of(tier)
	view.name = KEG_NAME_FORMAT % [view.name, numeral]
	var splash: int = MapObjects.keg_splash(tier)
	var line: EffectLine = EffectLine.new()
	line.label = KEG_TIER_LABEL_FORMAT % [numeral]
	line.text = KEG_BLAST_FORMAT % [splash]
	line.marked_text = KEG_BLAST_MARKED_FORMAT % [splash]
	view.traits.append(line)


# Level, XP and each stat row's growth from the unit's run record.
static func _add_progress(
		view: UnitDetailViewModel, run_unit: UnitInstance, catalog: EffectCatalog.Index
) -> void:
	view.level = run_unit.level
	view.xp = run_unit.xp
	var rules: CombatRewardRules = CombatRewardRules.load_default()
	view.xp_per_level = rules.xp_per_level if rules != null else 0
	var unit_type: UnitTypeDefinition = run_unit.definition(catalog)
	for row: ValueRow in view.stat_rows:
		for stat: int in CombatValue.STAT_KEYS:
			if CombatValue.STAT_KEYS[stat] != row.key:
				continue
			var growth: int = run_unit.growth(catalog, stat)
			# A stat the type never grows (the MVP's MOV and CON) shows none unless one is given.
			if growth > 0 or (unit_type != null and unit_type.growths.has(stat)):
				row.growth = growth


# The Weapon, Pouch and Equipment slots and every effect line, grouped by carrier.
static func _add_gear(
		view: UnitDetailViewModel, session: CombatSession, unit: CombatUnitState, sheet: StatSheet
) -> void:
	var state: CombatState = session.state
	var effects: Dictionary[String, Array] = _effects_by_owner(session, unit)
	var held: CombatState.WeaponStats = state.equipped_weapon(unit.id)
	if held != null:
		view.weapon = _weapon_line(session, unit.id, held, effects)
		view.weapon.hit = sheet.get_int(CombatValue.Key.HIT)
		view.weapon.range_min = sheet.get_int(CombatValue.Key.RANGE_MIN)
		view.weapon.range_max = sheet.get_int(CombatValue.Key.RANGE_MAX)
	if not unit.stowed_weapon_id.is_empty() and unit.stowed_weapon_id != unit.equipped_weapon_id:
		var stowed_stats: CombatState.WeaponStats = state.weapon(unit.stowed_weapon_id)
		if stowed_stats != null:
			view.stowed = _weapon_line(session, unit.id, stowed_stats, effects)
			# The range it will have in hand: a quivered bow reaches what the Short Quiver gives.
			var reach: Vector2i = ExchangeResolver.weapon_range(
					session.engine, unit.id, unit.stowed_weapon_id
			)
			view.stowed.range_min = reach.x
			view.stowed.range_max = reach.y
	if not unit.equipment_id.is_empty():
		view.equipment_name = BattleText.name_of(session, unit.equipment_id)
		view.equipment_icon = BattleText.item_icon(session, unit.equipment_id)
		view.equipment_effects = _lines_of(effects, unit.equipment_id)
	if not unit.pouch_item_id.is_empty() and unit.pouch_item_id != unit.stowed_weapon_id:
		view.pouch_name = BattleText.name_of(session, unit.pouch_item_id)
		view.pouch_icon = BattleText.item_icon(session, unit.pouch_item_id)
		view.pouch_effects = _lines_of(effects, unit.pouch_item_id)
	view.traits = _lines_of(effects, unit.id)
	view.heirlooms = _lines_of(effects, _ARMY_KEY)


# Its place among its side's units on the map, in the order the state lists them.
static func _add_place(
		view: UnitDetailViewModel, state: CombatState, unit: CombatUnitState
) -> void:
	var units: PackedStringArray = state.units_of(unit.side)
	view.side_count = maxi(units.size(), 1)
	view.place = maxi(units.find(unit.id), 0)


# An enemy's intent and target rule (unless the intents are hidden) and its signature move.
static func _add_enemy(
		view: UnitDetailViewModel,
		session: CombatSession,
		unit: CombatUnitState,
		catalog: EffectCatalog.Index,
		shows_intent: bool,
) -> void:
	var intent: EnemyIntent = null
	if shows_intent and session.intents != null:
		intent = session.intents.intent_of(unit.id)
	if intent != null:
		view.intent_text = INTENT_TEXT[intent.kind] if intent.kind < INTENT_TEXT.size() else ""
		if not intent.target_id.is_empty():
			view.intent_text += " " + BattleText.name_of(session, intent.target_id)
		view.target_rule_text = intent.target_rule_text
		view.is_signature_next = not intent.signature_name.is_empty()
		# The board tooltip's own wording, so the two descriptions never drift apart.
		view.intent = IntentViewModel.build(session, session.intents, false).entry_of(unit.id)
	var enemy_class: EnemyClassDefinition = catalog.enemy_class(unit.unit_type)
	if enemy_class == null or enemy_class.signature_move == null:
		return
	var move: EffectDefinition = enemy_class.signature_move
	view.signature_text = move.describe()
	view.signature_marked_text = move.describe_marked()
	view.signature_name = enemy_class.signature_name
	for instance: EffectInstance in session.engine.get_instances():
		if instance.definition != move or instance.owner == null:
			continue
		if instance.owner.holder_id != unit.id:
			continue
		if view.signature_name.is_empty():
			view.signature_name = instance.label
		for condition: EffectCondition in move.conditions:
			var counter: CounterCondition = condition as CounterCondition
			if counter != null and counter.mode == CounterCondition.Mode.EVERY_NTH:
				view.signature_period = counter.count
				view.signature_count = instance.get_counter(counter.lane)
		break


# The row for key: its value, its added bonus split by groups (the prefix's, any other effect's;
# the rest is base) and, when anything changes it, every applied line of its breakdown ("7 base",
# "+2 Iron Heart"), as the session explains it.
static func _value_row(
		sheet: StatSheet, label: String, key: int, groups: Dictionary[String, Bonus]
) -> ValueRow:
	var row: ValueRow = ValueRow.new()
	row.label = label
	row.key = key
	var answer: ValueBreakdown = sheet.explain(key)
	row.value = answer.get_int()
	var has_modifier: bool = false
	for line: ValueBreakdown.Line in answer.lines:
		if not line.applied or line.modifier == null:
			continue
		has_modifier = true
		if line.modifier.mode != Modifier.Mode.ADD:
			continue
		match groups.get(line.modifier.source_id, Bonus.GEAR):
			Bonus.PREFIX:
				row.prefix_bonus += roundi(line.modifier.value)
			Bonus.GEAR:
				row.gear_bonus += roundi(line.modifier.value)
	row.base = row.value - row.prefix_bonus - row.gear_bonus
	if not has_modifier:
		return row
	for line: ValueBreakdown.Line in answer.lines:
		if line.applied:
			row.sources.append(line.text)
	return row


# Each effect the unit carries, as an EffectLine, by the id of what carries it: the unit's own
# (traits) under its id, each item's under the item's id, its army's heirlooms under _ARMY_KEY.
static func _effects_by_owner(
		session: CombatSession, unit: CombatUnitState
) -> Dictionary[String, Array]:
	var found: Dictionary[String, Array] = {}
	for instance: EffectInstance in session.engine.get_instances():
		var owner: EffectOwner = instance.owner
		if owner == null or instance.definition == null:
			continue
		# The prefix has its own card ([member prefix]).
		if instance.definition.id == PREFIX_SOURCE:
			continue
		var key: String = ""
		match owner.kind:
			EffectOwner.Kind.UNIT, EffectOwner.Kind.ITEM:
				if owner.holder_id != unit.id:
					continue
				key = owner.owner_id
			EffectOwner.Kind.ARMY:
				if unit.side != CombatFact.CombatSide.PLAYER or owner.seat != unit.seat:
					continue
				key = _ARMY_KEY
			_:
				continue
		if not found.has(key):
			found[key] = []
		found[key].append(EffectLine.from_instance(instance))
	return found


# The lines _effects_by_owner found under key, typed; empty for none.
static func _lines_of(effects: Dictionary[String, Array], key: String) -> Array[EffectLine]:
	var lines: Array[EffectLine] = []
	if effects.has(key):
		lines.assign(effects[key])
	return lines


# held's line for unit_id: its numbers, its profile's rule, whether it is unit_id's default, and
# the crit multiplier it would have in unit_id's hand (crit_multiplier_of), never the record's own
# per-weapon CritX.
static func _weapon_line(
		session: CombatSession,
		unit_id: String,
		held: CombatState.WeaponStats,
		effects: Dictionary[String, Array],
) -> WeaponLine:
	var line: WeaponLine = WeaponLine.new()
	line.weapon_id = held.id
	line.is_default = held.id == InstanceIdAllocator.default_weapon_id(unit_id)
	line.name = BattleText.name_of(session, held.id)
	line.icon = BattleText.item_icon(session, held.id)
	line.weapon_type = held.weapon_type.capitalize()
	line.profile = WeaponProfile.name_of(held.profile)
	line.triangle_profile = held.profile
	line.rule_name = ProfileMark.rule_name(held.profile)
	line.rule_text = ProfileMark.rule_text(held.profile)
	line.is_staff = held.is_staff()
	line.staff_kind = (CombatState.WeaponStats.Staff.find_key(held.staff) as String).capitalize()
	line.staff_amount = held.staff_amount
	line.damage = held.damage
	line.damage_type = (CombatFact.DamageType.find_key(held.damage_type) as String).capitalize()
	line.atk_x = held.atk_x
	line.hit = held.hit
	line.crit = held.crit
	line.crit_x = crit_multiplier_of(session.engine, unit_id, held.weapon_type)
	line.weight = held.weight
	line.range_min = held.range_min
	line.range_max = held.range_max
	line.effective_against = held.effective_against.duplicate()
	line.effects = _lines_of(effects, held.id)
	return line


## One value as the pop-up lists it: its short name, its value, the lines of its breakdown and,
## for a player unit's stat, its growth.
class ValueRow:
	extends RefCounted

	## Its short name ("MGT", "Avoid").
	var label: String = ""
	## Its [enum CombatValue.Key]; -1 for Attack Speed, which has no key of its own.
	var key: int = -1
	## Its value now.
	var value: int = 0
	## Every applied line of its breakdown, base first ("7 base", "+2 Iron Heart"); empty when
	## nothing changes it.
	var sources: PackedStringArray = []
	## Its growth, in percent; -1 when not shown (an enemy, a value that never grows, no run).
	var growth: int = -1
	## Its value less [member prefix_bonus] and [member gear_bonus]: the type's base, its level's
	## gains and lasting deltas.
	var base: int = 0
	## What the prefix adds to it.
	var prefix_bonus: int = 0
	## What every other effect adds to it: gear, traits, heirlooms, curses, runes.
	var gear_bonus: int = 0


## One cell of the effective grid ([constant HudViewModel.EFFECTIVE_NAMES]) and what A explains.
class GridCell:
	extends RefCounted

	## Its short name ("DMG").
	var label: String = ""
	## Its value now ([method HudViewModel.effective_values]).
	var value: int = 0
	## False for DMG, HIT and CRIT while the unit can't strike (a staff, no weapon): it shows "—".
	var is_shown: bool = true
	## Where its change comes from, for its colour: the prefix's wins over any other effect's.
	var bonus: Bonus = Bonus.BASE
	## Its explanation, its sum's parts from the session's breakdowns ([constant EXPLAIN_FORMAT]).
	var explanation: String = ""


## One label and value row under a card in Extended details (P24 209).
class DetailRow:
	extends RefCounted

	## The row's label ("Reach").
	var label: String = ""
	## The row's value ("1 tile").
	var value: String = ""

	## A row of [param row_label] and [param row_value].
	static func of(row_label: String, row_value: String) -> DetailRow:
		var row: DetailRow = DetailRow.new()
		row.label = row_label
		row.value = row_value
		return row


## One gear slot's card: its slot, the item's name, icon and rarity, and what it does.
class GearCard:
	extends RefCounted

	## The slot's name ("Weapon", "Stowed", "Equipment", "Pouch").
	var slot: String = ""
	## The item's name; empty for an empty slot.
	var name: String = ""
	## Its icon; null for none.
	var icon: Texture2D = null
	## Its [enum ItemDefinition.Rarity]; Basic when the catalog has no item of its name.
	var rarity: ItemDefinition.Rarity = ItemDefinition.Rarity.BASIC
	## What it is, lower case, for its rarity line: the weapon type ("lance"), "staff", the
	## equipment's category ("shield"), "trinket" or "consumable".
	var kind: String = ""
	## The weapon's numbers; null for Equipment and Pouch items.
	var weapon: WeaponLine = null
	## Its effect lines, keywords marked in [member EffectLine.marked_text].
	var effects: Array[EffectLine] = []
	## A Pouch consumable's uses left; -1 for none shown (no uses, or never used up).
	var uses_left: int = -1
	## When those uses refill ([enum EffectTerms.Lane]).
	var uses_lane: EffectTerms.Lane = EffectTerms.Lane.COMBAT
	## Its Extended rows (P24 209); empty for none.
	var extended: Array[DetailRow] = []

	## Whether the slot holds nothing.
	func is_empty() -> bool:
		return name.is_empty()

	## Its uses line ([constant USES_FORMAT]: "2 uses left · this battle"); empty with no uses.
	func uses_text() -> String:
		if uses_left < 0:
			return ""
		var word: String = "use" if uses_left == 1 else "uses"
		var lane: String = USES_RUN if uses_lane == EffectTerms.Lane.CAMPAIGN else USES_COMBAT
		return USES_FORMAT % [uses_left, word, lane]


## One weapon's profile (game-vision.md, Weapons and equipment: the forecast and the weapon card
## show the exact profile).
class WeaponLine:
	extends RefCounted

	## Its instance id.
	var weapon_id: String = ""
	## Whether it is the unit's default weapon ([method InstanceIdAllocator.default_weapon_id]),
	## in hand or stowed: its gear row shows the [DefaultTag].
	var is_default: bool = false
	## Its name.
	var name: String = ""
	## Its icon ([method BattleText.item_icon]); null when it has none.
	var icon: Texture2D = null
	## Its weapon type, readable ("Sword").
	var weapon_type: String = ""
	## Its profile, readable ("Nimble"; "None" for a weapon with no rule).
	var profile: String = ""
	## Its profile, which its gear row's [ProfileMark] shows.
	var triangle_profile: WeaponProfile.Profile = WeaponProfile.Profile.NONE
	## Its profile's rule name ("Slip"; [method ProfileMark.rule_name]); empty for None.
	var rule_name: String = ""
	## Its profile's rule ([method ProfileMark.rule_text]); "No rule." for None.
	var rule_text: String = ""
	## Whether it is a staff, which never counters; [member staff_kind] says which.
	var is_staff: bool = false
	## The staff's kind, readable ("Block", "Heal"); "None" for a weapon.
	var staff_kind: String = ""
	## A staff's Block or heal before Might.
	var staff_amount: int = 0
	## Damage before Might.
	var damage: int = 0
	## Its damage type, readable ("Physical", "Magic").
	var damage_type: String = ""
	## Attacks per turn.
	var atk_x: int = 1
	## Hit: on the Weapon slot the unit's, effects included; on a stowed weapon its own.
	var hit: int = 0
	## The weapon's own crit chance.
	var crit: int = 0
	## The crit multiplier it has in the unit's hand: its type's, the unit's effects included
	## ([method UnitDetailViewModel.crit_multiplier_of]).
	var crit_x: float = 0.0
	## Its weight.
	var weight: int = 0
	## Its shortest range, in tiles: on the Weapon slot the unit's, effects included; on a stowed
	## weapon the unit's once it is swapped in ([method ExchangeResolver.weapon_range]).
	var range_min: int = 1
	## Its longest range, in tiles, as [member range_min].
	var range_max: int = 1
	## The unit tags, weapon types or profiles it is effective against.
	var effective_against: PackedStringArray = []
	## Its effect lines.
	var effects: Array[EffectLine] = []

	## The range as "1" or "2-3".
	func range_text() -> String:
		if range_min == range_max:
			return "%d" % [range_max]
		return "%d-%d" % [range_min, range_max]


## One effect's text, under the name of what carries it.
class EffectLine:
	extends RefCounted

	## The carrier's display name ([member EffectInstance.label]), such as "Iron Heart".
	var label: String = ""
	## The effect text ([method EffectDefinition.describe]).
	var text: String = ""
	## [member text] with its keywords marked, for the panel's [EffectText]s
	## ([method EffectDefinition.describe_marked]).
	var marked_text: String = ""
	## Charges left this period; -1 when unlimited.
	var charges_left: int = -1
	## The kind its card names ("Trait", "Heirloom", "Curse", "Prefix"); empty on an item's line.
	var kind: String = ""
	## Its Extended rows (P24 209): trigger, charges, counter; empty for none.
	var extended: Array[DetailRow] = []

	## The line for [param instance].
	static func from_instance(instance: EffectInstance) -> EffectLine:
		var line: EffectLine = EffectLine.new()
		line.label = instance.label
		line.text = instance.definition.describe()
		line.marked_text = instance.definition.describe_marked()
		line.charges_left = instance.charges_left
		match instance.source_kind:
			Modifier.SourceKind.UNIT_TRAIT:
				line.kind = KIND_TRAIT
			Modifier.SourceKind.HEIRLOOM:
				line.kind = KIND_HEIRLOOM
			Modifier.SourceKind.CURSE:
				line.kind = KIND_CURSE
		line.extended = UnitDetailViewModel.effect_rows(instance)
		return line
