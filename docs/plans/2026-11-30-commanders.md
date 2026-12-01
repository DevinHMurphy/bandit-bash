# Plan: Commanders (the Iron Viper, the Berserker and the commander select)
**Date:** November 30, 2026
**Status:** Built (December 1, 2026): CT19, RN15, UL26, RC9 and UL25 merged. Approved (user, November 30, 2026; CT18 merged): builds CT19, RN15, RC9 and UL25 (design pass CT18, P03; decisions in
[P03 questions 43–60](decisions/P03-content-catalog.md))

## Problem

Every run has the same commander. The Mercenary faction fixes it
(`bandit-bash/data/factions/mercenary.tres`: `commander_id = "drengr"`), and `StartingArmy.build`
reads that one field (`scripts/content/starting_army.gd:61-67`). Neither the New Run screen
(`ui/screens/new_run_screen.gd:38-43`, Start and Back only) nor the co-op lobby
(`ui/screens/lobby_screen.gd:186-201`, Ready flags only) offers a choice, and
`CampaignService._build_new_run` gives every seat the default faction
(`scripts/autoload/campaign_service.gd:576-590`). The router notes that the faction and commander
pickers are skipped (`scripts/autoload/scene_router.gd:38-39`).

RF-071 (user, November 30, 2026) asks for a **commander select** at run start with **3
commanders**, all open from the start, duplicates allowed in co-op: the Drengr, a reworked **Iron
Viper** and a new **Berserker**. This plan designs both new commanders, their Commander Heirlooms
and starting armies, and the select screen, and sizes the builds. Nothing in `bandit-bash/` changes
here.

## Open Questions

None open: every question was answered or confirmed by the user in this session (P03 43–60).

## Scope

**In scope:** two commanders ready to build (stats, growths, Stance, weapons, movement, traits,
Commander Heirlooms, starting weapons); a unique starting army per commander; the effect terms each
uses and what the engine must add; a balance read; the commander select (solo and co-op), where the
pick lives, its save and network impact; placeholder art; the doc edits to make once approved; the
build steps, sized for prompts.

**Out of scope:** meta progression and commander milestones (set aside, RF-071); other factions;
the other Godot_FE Mercenary commanders (Destroyer, Line Breaker, War Maiden), which stay post-MVP;
cutting Parry (the user's intent, raised in this session: a separate entry, below); any change to
the Drengr itself (its army loses its starting Pouch items with every army's, P03 60); commander-specific heirlooms obtained later in the run (P03 59: a separate entry).

## Design Basis

- **game-vision.md:** Run structure (Start of a run, the faction table, the Commander Heirloom
  intent: "good and worth building around but doesn't win a run alone"; starting units are weak
  "strikes and defends"); Army (commanders keep fixed stats and names; HP carries over, "no heal
  after a win"); Units (Stats, Attack Speed, upgrades: commanders are never upgraded); Weapons (the
  Simple weapon table); Combat (the exchange, `Turn.AttackCount = max(1, AtkX − Parry)`, Hit and
  avoid: units have no avoid stat, the damage stages 1–8, Block, Stance and Exposure: only Exposed
  units can be crit, crit chance 25 + bonuses); Combat maps (co-op: a fallen commander returns at
  critical health; reinforcements; parallel maps).
- **master-ideation.md**, Commander Selection, and its sketch
  `living-labyrinth/images/commander-selection-sketch.png`: a faction header, a commander panel
  (name, weapons, a stat line, the Heirloom, the army as small icons) beside a large portrait, and a
  row of commanders on pedestals with left and right arrows. Its example heirloom for the Viper,
  "Seeking Kunai" (every dodge +1% crit), is superseded by RF-071.
- **unit-roster.md:** Commander (the Drengr's row and bullets), the trait table (the Thief's
  Opportunist: +15 crit), Upgrades, Movement and tags.
- **heirlooms.md:** Commander Heirlooms sit outside the pool; heirlooms use Your Unit or wider.
- **meta-progression.md:** the starter core and Commander milestones, set aside by RF-071.
- **Vision gaps this depends on:** none. RF-071 changes the vision in three places (the faction
  table, "no heal after a win", the starter core); the edits are listed under
  [Doc edits](#doc-edits-once-approved).

## Legacy Behavior (ports from Godot_FE only)

Godot_FE's engine is 4.7 (`Godot_FE/project.godot`), but its data and patterns are outdated; only
values are taken.

| Godot_FE file | Behavior | Keep / Change / Drop | Reason |
|---------------|----------|----------------------|--------|
| `resources/definitions/unit_types/commanders/iron_viper/iron_viper.tres` | Sword and bow (`usable_weapon_types` [1, 4]), default movement, Unique rarity, signature weapon Viper's Bite | **Change** | RF-071: a dagger commander. Dagger only (P03 43) |
| `iron_viper/iron_viper_base_combat_stats.tres` | HP 19, Str 4, Spd 9, Def 2, Res 1, Con 6 (a Thief's shape) | **Drop** | RF-071: "sword-unit stats"; the Sellsword's spread is used (P03 47) |
| `iron_viper/iron_viper_growth_stats.tres` | 70/40/60/20/30 (HP/Str/Spd/Def/Res) | **Drop** | As above: the Sellsword's growths |
| `items/weapons/commander_special/vipers_bite.tres` | A katana: 8 damage, 15 crit, CritX 3.5, +2 Speed, "critical strikes negate foe defenses" | **Drop** | Commanders have no signature weapon (the Drengr's Dawnbreak wasn't ported either). Its crit rule already lives on bandit-bash's Kukri ("Crit dealt: that hit skips Mitigation") |
| `iron_viper/iron_viper.png` | 32 × 32 map sprite | **Keep** | Placeholder sprite (P03 57) |
| `destroyer/destroyer_base_combat_stats.tres` | HP 17, Str 7, Spd 4, Def 5, Res 5, Con 8 | **Keep, two changed** | The Berserker's base (P03 52): MGT 7, SPD 4, DEF 5, RES 5 carried over; HP 17 → 40 and CON 8 → 12 |
| `destroyer/destroyer_growth_stats.tres` | 90/50/20/25/20 | **Keep** | The Berserker's growths |
| `destroyer/destroyer.tres` | Axe and bow | **Change** | RF-071 and P03 49: axe only |
| `war_maiden/*` | 17/6/7/4/3, Con 12; growths 90/50/25/35/18; sword and axe | **Not used** | Read as a second power base; the Destroyer was closer to a slow, hard-hitting brute |
| `combat/Combat.gd:360-450` | The Viper leads the how-to-play tutorial party with Viper's Bite | **Not ported** | No tutorial in the MVP |

**Values carried over:** MGT 7, SPD 4, DEF 5, RES 5 from `destroyer_base_combat_stats.tres`;
growths 90/50/20/25/20 from `destroyer_growth_stats.tres`; the sprite `iron_viper.png`.

## Approach

### Three approaches to the game (P03 59)

The user, November 30, 2026: the three commanders are three distinct ways to play, and
**commander-specific heirlooms obtained later in the run** are to be scoped around them.

| Approach | Commander | Its kit |
|----------|-----------|---------|
| **Nimble and dodge** | Iron Viper | A Nimble dagger, crits on Exposed foes, foes' Hit cut (dodging) |
| **Balance and block** | Drengr | Vanguard's Block every Phase Start, Stance 3, the even all-rounder |
| **Power and bulk** | Berserker | A Power axe, high DEF and RES, double swings, healing after combat |

- "Balance" here is the Drengr's even, Block-led style; its weapons are a sword (Nimble) and an
  axe (Power), not a Balance lance. If later commander heirlooms reward the Balance profile, the
  Drengr's weapon list is the place to look (not changed here).
- Commander-specific heirlooms later in the run are **out of this plan's scope**: a proposed
  entry for the orchestrator, to design with the user, each one pushing its commander's approach.
  The foe-held modifier this plan builds (Effects 2) is meant to serve them too.

### The three commanders

All three belong to the Mercenary faction (max army 4, 100 gold, unchanged). The Drengr row is
today's, for comparison.

| Commander | Weapons | Movement | Tags | Stance | Base HP/MGT/SPD/DEF/RES/MOV/CON | Growths % HP/MGT/SPD/DEF/RES |
|-----------|---------|----------|------|--------|---------------------------------|------------------------------|
| Drengr (`drengr`) | Axe, sword | Default | — | 3 | 40/5/6/3/2/3/13 | 85/55/40/35/15 |
| Iron Viper (`iron_viper`) | Dagger | Default | — | 2 | 40/5/7/4/1/3/11 | 110/42/34/18/20 |
| Berserker (`berserker`) | Axe | Default | — | 1 | 40/7/4/5/5/3/12 | 90/50/20/25/20 |

**Sources, number by number:**

| Value | Iron Viper | Berserker |
|-------|-----------|-----------|
| HP 40 | The Drengr's (the commander HP of the November 17 rebalance) | Same |
| MGT | 5, the Sellsword (`data/units/sellsword.tres`) | 7, the Destroyer (Godot_FE) |
| SPD | 7, the Sellsword | 4, the Destroyer (the Fighter's too) |
| DEF | 4, the Sellsword | 5, the Destroyer |
| RES | 1, the Sellsword | 5, the Destroyer |
| MOV | 3, Default movement (P03 44; unit-roster.md's table) | 3, Default |
| CON | 11, the Sellsword | 12, the Fighter (`data/units/fighter.tres`): the Destroyer's 8 would leave the Simple Axe (weight 15) at AS −3 |
| Stance | 2, the Sellsword (standard) | 1 (P03 51): one hit puts it on the edge |
| Growths | The Sellsword's, unchanged | The Destroyer's, unchanged |

#### Iron Viper

- **Identity:** a clan assassin who finishes what the army breaks. Weak against a foe that still
  has Stance; deadly against an Exposed one.
- **Weapons:** dagger only, no Sidearm (P03 43). **Starting weapon:** Simple Dagger (2 damage,
  Nimble, range 1–2, Hit 100, CritX 5, weight 3).
- **Trait: Critical Precision** (P03 45). Always: +20 Crit. Against an Exposed foe: this unit's
  hits ignore Block, and its crits deal +2 damage.
  - Relic-style, in the trigger vocabulary: *Always: +20 Crit. Hit dealt while the target is
    Exposed: that hit ignores Block. Crit dealt: +2 damage for that hit.* (Crits land only on
    Exposed foes, so the crit clause needs no condition.) The generated text follows
    `EffectTerms`; the content build checks it reads as one clear sentence per clause.
  - **Unlike the Thief:** Opportunist is a flat +15 Crit (+25 upgraded). The Viper's crit chance
    sits between them (45% against an Exposed foe: 25 + 20), and her identity is in what the Thief
    lacks: Block doesn't save an Exposed foe from her, and her crits hit harder.
  - **Where the +2 lands:** at the Attack stage (stage 1), so the dagger's CritX 5 multiplies it:
    +10 on a crit. The user asked for "extra attack damage on crits"; the alternative, crits skip
    Mitigation (Viper's Bite's rule), was rejected as far stronger against armor.
- **Commander Heirloom: Viper Clan Training** (P03 46). *Rarity: Commander (never offered, never
  sold; outside the pool).* Effect: **Exposed foes have −20 Hit against Your Units.**
  - **Your Units only** (user, November 30, 2026): the units its owner controls, wherever they
    fight (a unit sent to a teammate's map keeps it), never a teammate's units. An Exposed foe
    attacking or countering one of your units has −20 Hit in that exchange; against a teammate's
    unit it has its full Hit. Two Vipers never stack on one exchange, since each covers only their
    own units.
  - The user chose the literal −20 Hit over the equivalent "+20 Avoid against Exposed foes"
    because it reads better on the forecast (the foe's Hit drops), accepting an engine addition:
    a Your Units effect that changes **the foe** in an exchange
    ([Effects](#effects-terms-and-what-the-engine-must-add)). The user wants it built as a general
    piece, as future heirlooms will reuse "your units' foes have …".
- **Changes from `Godot_FE`:** reworked from a sword and bow duelist (19 HP, Speed 9, Thief-shaped
  stats, the Viper's Bite katana) into a dagger commander with the Sellsword's stats and the
  Drengr's commander HP. Viper's Bite isn't ported; its crits-skip-defense rule is the Kukri's in
  bandit-bash. master-ideation.md's "Seeking Kunai" heirloom is replaced by Viper Clan Training.

#### Berserker

- **Identity:** a power commander who fights best on the edge: once its Stance breaks, every swing
  lands twice, and every foe can crit it.
- **Weapons:** axe only (P03 49). **Starting weapon:** Simple Axe (10 damage, Power, range 1, Hit
  65, CritX 3, weight 15).
- **Trait: Reckless Abandon** (P03 50). *Always, while this unit is Exposed: +1 AtkX.* Every turn
  it takes while Exposed strikes one more time: initiating, countering and bonus turns alike, and
  it switches on mid-exchange the moment its Stance breaks (the condition is read live).
  - **AtkX and Parry:** it is +1 to AtkX, so a foe's Parry can cancel it
    (`max(1, AtkX − Parry)`). Only the Stone Golem's Fortify gives an enemy Parry today, and the
    user plans to cut Parry, so no "after Parry" rule is added (P03 50).
  - **Multi-hit weapons:** were it ever to hold gauntlets (it can't), AtkX 2 would become 3.
  - **Timing:** Stance refills at its own Phase Start, so the first swing of its own attack is never
    boosted. The bonus lands on counters (the enemy phase) and on any turn after a counter breaks
    its Stance. The user accepted this as the edge it plays on (P03 51).
- **Commander Heirloom: Blood Mead** (P03 53). *Rarity: Commander.* Effect: **At the end of each
  combat, heal your units for 9 HP.**
  - Your Units only, the same reach as Viper Clan Training: every living unit its owner controls
    (a unit that was sent to a teammate's map included, a teammate's units never), win or lose,
    after the combat's HP carries over to the run, so a co-op commander that returned at critical health (10% of max HP) gains the 9 too.
    Fallen units stay fallen. Capped at max HP. Outside a combat, so no Healed trigger fires
    (Overflowing Cup gains nothing from it).
- **Name:** Berserker (P03 48), Norse like the Drengr.
- **Changes from `Godot_FE`:** new. Its stats are the Godot_FE Destroyer's (axe and bow, 17 HP, CON
  8) with commander HP and the Fighter's CON, and it carries only the axe.

### Starting armies (P03 54)

The army moves from the faction to the commander: each commander brings its own three starting
units, with no unit shared between armies.

**Weapons only, every army, the commander's included** (user, November 30, 2026; P03 60): each
unit starts with its type's starting weapon and **no equipment and no Pouch item**, so starting
heirlooms, the starting relic the vision plans for the first node, and the first item picks matter
more. This replaces the first-pass Pouch items on today's army (a Potion on the Hakkapel, a Guard
Tonic on the Archer, Minor Heal stowed by the Battle Medic) and settles the vision's open item
"Starting gear".

| Commander | Starting units (starting weapon) | Why |
|-----------|----------------------------------|-----|
| Drengr | Hakkapel (Simple Lance), Archer (Simple Bow), Battle Medic (Shelter) | Today's units, unchanged |
| Iron Viper | Brawler (Simple Gauntlets), Lancer (Simple Lance), Suncaster (Simple Holy) | The Brawler breaks Stance for her to finish; the Lancer holds a line; the Suncaster gives Block and magic against high-DEF foes |
| Berserker | Fighter (Simple Axe), Ward (Simple Lance), Mage (Simple Anima) | The Fighter brawls beside it; the Ward bumps and shoves foes into place; the Mage hits from range |

- **What the Drengr's army loses:** its only heal staff (Minor Heal, 3 per map); the Battle Medic
  starts with Shelter (Block) alone. No army can restore HP in a combat until it finds a heal
  staff, a potion or healing terrain; the Berserker's Blood Mead heals between combats. Watch
  early-run attrition in the playtest.
- Only the Drengr's army has a healer (the Battle Medic is the only staff user); the Berserker has
  Blood Mead instead, the Viper has none. Accepted with the "no overlap" answer.
- The Brawler, Suncaster and Ward are locked in meta-progression's starter core; meta progression
  is set aside (RF-071), and a starting unit must be open, so the starter-core note lists them as
  open while their commander is (P03 58).

**Data model.** `FactionDefinition` loses `starting_unit_type_ids` to the commander's
`UnitTypeDefinition` (its Commander group, beside `commander_heirloom_id`). `starting_gear` is
**removed**, not moved: with weapons only, every unit takes its type's starting weapon, which
`StartingArmy` already does for a unit with no gear entry (each army's weapons above are their
types' `starting_weapon_id`s, the Battle Medic's `shelter` included). The faction's
`commander_id` becomes `commander_ids` (a list, in carousel order; the first is the default pick:
`drengr`, `iron_viper`, `berserker`). Rejected: a separate starting-army resource per commander
(one more file kind for three entries); keeping the army on the faction with per-commander
overrides (two places to read).

### Effects: terms, and what the engine must add

| Effect | Trigger | Scope | Conditions | Operations | Exists today? |
|--------|---------|-------|------------|------------|---------------|
| Critical Precision: +20 Crit | Always | This unit | — | `ModifyValue` `CRIT_CHANCE` +20 | Yes (Opportunist's shape) |
| Critical Precision: ignores Block | Hit dealt (8) | This unit | `WhileStateCondition` EXPOSED, subject OPPONENT | `ModifyThat` FLAG **`SKIP_BLOCK`** | **New flag** |
| Critical Precision: crits +2 | Crit dealt (14) | This unit | — | `ModifyThat` VALUE `DamageStage.ATTACK` +2 | Yes (needs the crit's inline window to come before stage 1 is summed; the Kukri's Crit-dealt flag uses the same window) |
| Viper Clan Training | Always | Your Unit | `WhileStateCondition` EXPOSED, subject OPPONENT | `ModifyValue` `HIT` −20, **held by the opponent** | **New: a modifier placed on the foe** |
| Reckless Abandon | Always | This unit | `WhileStateCondition` EXPOSED, subject THIS_UNIT | `ModifyValue` `ATK_X` +1 | Yes |
| Blood Mead | Combat ended (101) | Your Unit | — | `GainResource` HP, `Constant` 9, target `AllOfScope` Your Units | Terms yes; **no runtime fires campaign triggers today** |

What the content build must add (this sets its size):

1. **`ModifyThat.Flag.SKIP_BLOCK = 2`** (append only): "that hit ignores Block". Stage 6 (Block)
   in the resolver and `CombatForecast` skip the defender's Block for a flagged hit; Stance still
   drops at stage 8 because damage reached HP. The forecast must equal what executes
   (FR-MATH-12). Effect text: "that hit ignores [kw=block]Block[/kw]".
2. **Foe-held modifiers for Your Units effects** (user, November 30, 2026: built as a general
   piece, to be reused by later heirlooms). A `ModifyValue` gains who holds it: **the unit**
   (today's behaviour, the default) or **its opponent** (a new `holder` field, an enum saved as an
   int, append only). An opponent-held modifier on an Always effect of scope Your Unit sits on the
   foe's stat sheet only during an exchange with one of the owner's units, and only for queries in
   that exchange's context; conditions read as for the Your Unit (`subject OPPONENT` is the foe).
   No new scope: the reach stays "the units you control", and nothing reaches a teammate's units
   or every unit on a map. The forecast, the AI's exchange scoring and intents query stat sheets
   with the exchange's context, so they follow; anything that reads a foe's Hit outside an
   exchange (the unit panel) shows its own Hit, unchanged. Generated text to aim for: "Exposed
   foes have −20 Hit against your units." Content rule: an opponent-held modifier needs scope Your
   Unit or This unit and an Always trigger.
3. **Campaign triggers fire for Combat ended.** `CampaignRunState.apply_battle` (after
   `_apply_units`, when the node's battle is finished, once per seat that is still in the run) runs
   each owned heirloom's `COMBAT_ENDED` effects: `GainResource` HP on Your Units heals each living
   unit, capped at max HP, through the same path the Camp's Feast uses (so a curse's
   `HEALING_RECEIVED_PERCENT` applies the same way). No new save field: HP is already saved.
4. **Per-commander armies** (data model above), `StartingArmy.build(catalog, faction_id,
   commander_id, ids)`, and `RunStart.build` taking each seat's commander.
5. Two commander files (`data/units/commanders/iron_viper.tres`, `berserker.tres`), two heirlooms
   (`data/heirlooms/viper_clan_training.tres`, `blood_mead.tres`, `tier = "commander"`), the
   faction's `commander_ids`, and two sprite entries.

### Balance read

The vision's intent: each commander is good and worth building around, but doesn't win a run
alone. Figures are level 1 against Goblins (18 HP, DEF 2, Stance 1, `data/enemies/goblin_*.tres`);
true hit chances use 2RN (about: 100 → 100%, 80 → 92%, 65 → 76%, 60 → 68%, 45 → 41%).

| | Drengr | Iron Viper | Berserker |
|---|--------|-----------|-----------|
| Attack Speed (starting weapon) | 6 (sword 8 ≤ CON 13) | 7 (dagger 3 ≤ CON 11) | 1 (axe 15 − CON 12 = 3 over) |
| Hit on an unbroken Goblin | 8 | 5 | 15 at 65 Hit |
| Average per hit on an Exposed Goblin | 12 (8, or 24 on a 25% crit) | **18.5** (5, or 35 on a 45% crit) | 15 per hit; **2 hits per turn while it is Exposed** |
| Its own defense | Stance 3, Vanguard 2 × level Block every Phase Start | Stance 2, DEF 4 | Stance 1, DEF 5, RES 5, no Block source |
| Heirloom | Iron Heart: every 7th army attack heals the attacker its damage (about 2–3 heals a combat) | Exposed foes −20 Hit against your units | 9 HP to every living unit you control after each combat |

**Iron Viper.**
- *Strength:* most Goblins have Stance 1, so one damaging hit from anyone exposes them, and the
  dagger reaches 2 tiles without a melee counter. Against slow foes she gets bonus turns (a Goblin
  axe's AS is −4, a gap of 11: 2 bonus turns), so a typical kill is one breaking hit and one or
  two crits.
- *Risk and counterplay:* alone against unbroken foes she does 5 a hit; Stance 2–3 enemies (Brute,
  Armored Goblin, Warcaller, the Stone Golem's 3) need the army first; her own Stance 2 and DEF 4
  leave her open to crits once broken. Dagger only, so she can't switch to a sword.
- *Heirloom:* foes are usually exposed by your attacks, so −20 Hit mostly lands on
  their counters in your phase and on their later attacks in an exchange where your counter broke
  them; their opening enemy-phase attacks come at full Stance. Against a sword it turns 92% into
  68%, an axe 76% into 41%, a dagger or bow 100% into 92%. Useful and readable, never decisive.
- *Flag, possibly too strong:* every flat Attack bonus is multiplied by the dagger's CritX 5 on a
  crit: Executioner's Brand (+3) adds 15 to each crit, Champion's Belt stacks the same way. Watch
  a Viper with Attack heirlooms in the playtest; the knob is the +20 Crit, then the +2.

**Berserker.**
- *Strength:* in the enemy phase, the first enemy hit that gets through exposes it, and every
  counter after that swings twice at 15 each: a Goblin that attacks it usually dies to its
  counter. Slow foes still give it a bonus turn (Goblin axe AS −4 against its 1: a gap of 5), so
  four axe swings in one exchange.
- *Risk:* once Exposed, every attacker can crit it. A Goblin axe deals 11 (16 − DEF 5), 33 on a
  crit; a Brute 12, 36 on a crit; each axe attack has about a 19% chance (76% hit × 25% crit) to
  crit. Two crits in one enemy phase kill it from full HP. That is the edge the user asked for.
- *Counterplay:* foes with Stance and Block don't change its trait; foes that refuse to attack it
  (ranged units out of reach) do. Its own phase is weak: AS 1, Hit 65, no bonus turns against most
  foes, and its first swing is never boosted.
- *Anti-synergy, on purpose:* Ancestral Mail (+1 Stance), the Battle Medic's Triage and Stance
  equipment delay its trait; Block doesn't (damage that reaches Block still costs Stance).
- *Flag, possibly too weak on offense:* AS 1 means it rarely initiates well. If it underperforms,
  raise SPD toward the Drengr's 6 before touching the trait.
- *Heirloom, flagged as strong:* 9 HP is 25–56% of a starter's max HP (Mage 16, Fighter 22, Ward
  25) after **every** combat, about 80 HP per unit over a 9-combat run. A Camp's Feast heals 35%
  (Mage 6, Fighter 8) and comes about 3 times a run. The vision keeps "no heal after a win" on
  purpose for attrition; Blood Mead is the one exception and will be noticed. Tuning knobs, in
  order: 6 HP; or the commander alone at 9; or 25% of missing HP. Kept at 9 for the first pass
  (the user's value).

**Side by side.** The Drengr is the steady one (Block every phase, a sword that hits everything).
The Viper is the finisher: excellent once the army breaks Stance, weak before. The Berserker is
the counter-puncher: strongest in the enemy phase, weakest on its own turn, and the riskiest
commander to lose in solo. None wins alone: the Viper needs Stance breakers, the Berserker needs
enemies to come to it and survives on luck against crits, the Drengr needs damage around it.

### The commander select

**Solo, on the New Run screen** (`SceneRouter.Screen.NEW_RUN`), per the sketch:

- A **faction header** (Mercenary; up and down would change faction when there is more than one,
  so no up/down binding yet).
- A **carousel** of the faction's commanders (`FactionDefinition.commander_ids`, in order), each a
  pedestal card with its sprite and name; the selected one is centred and larger. Left and right
  change the selection, wrapping. The Drengr is selected on opening (P03 55).
- A **detail panel** for the selected commander: portrait (its 32 × 32 sprite, scaled up with
  nearest filtering), name, weapon type icons, Stance pips, the stat line HP / MGT / SPD / DEF /
  RES / MOV / CON, the trait (name and effect text, keyword-tagged through `EffectText`), the
  Commander Heirloom (icon, name, effect text) and the starting army (three small unit tokens with
  their type names).
- **Start run** confirms the pick and starts the run; **Back** returns to the main menu.

**Co-op, in the lobby:** each seat's row shows its commander (sprite and name). The player's own
row has a **Commander** button that opens the same carousel as an overlay; confirming sends the
pick. While the player is **Ready**, the button is disabled with the hint "Take back Ready to
change your commander" (as RF-069 locks a vote); taking Ready back unlocks it. Two seats may pick
the same commander. The host's Start still needs every seat Ready; every seat has a pick because
the Drengr is the default.

**Each element its own scene** (prompt-kit UI rules; ui-style.md tokens, no theme overrides):

| Scene | What it is |
|-------|-----------|
| `ui/run_setup/commander_card.tscn` | One pedestal card: sprite and name; selected and focused states |
| `ui/run_setup/commander_carousel.tscn` | The row of cards and the two arrow buttons; emits the selection |
| `ui/run_setup/commander_detail.tscn` | The panel: portrait, name, weapons, Stance pips, stat line, trait, heirloom, army |
| `ui/run_setup/commander_stat_line.tscn` | The seven stats in one row (reused by the lobby tooltip if wanted) |
| `ui/run_setup/starting_army_row.tscn` | The three unit tokens with names |
| `ui/run_setup/commander_picker.tscn` | Carousel + detail + confirm and back, used by both screens |
| `ui/screens/lobby_commander_chip.tscn` | A seat's commander in the lobby row; a button on the own seat |

Existing pieces to reuse where they fit: the unit sprite table (`UnitSpriteTable`), the Stance
pips, `EffectText`, the heirloom icon.

**Controls, from the start:**

| Action | Keyboard | Mouse | Controller |
|--------|----------|-------|------------|
| Previous / next commander | ← / → (also A / D) | Arrow buttons, or click a side card | D-pad left / right, left stick, LB / RB |
| Confirm (Start run, or pick in the lobby overlay) | Enter / Space | Start run button | A (South) |
| Back | Esc | Back button | B (East) |

Glyph hints on the arrows and buttons follow the active device, as the other screens do. Focus
stays on the carousel; the detail panel is read-only. Any new input actions are checked against
`project.godot` (the build lists any it adds).

**Where the choice lives.**

- **Before the run exists:** in `CampaignData`, the campaign block's core, per seat: each
  `players[]` entry (`PlayerRun`) gains `commander_id` (the commander's unit type content id).
  It must be in the first save: the run sections are written after it, and a crash in between
  rebuilds the run from the seed (`campaign_service.gd:555-571`), which must give the same
  commander. `_build_new_run` reads each seat's pick from `SaveService.campaign`; an empty pick
  means the faction's first commander.
- **Once the run exists:** nothing new. The `roster` section already holds `commander_id` (the
  commander's instance id) and every unit's type id, and the `heirlooms` section holds the
  Commander Heirloom; the archive copies the roster.
- **Solo:** `SaveService.start_new_solo_run(commander_id)`. **Co-op:**
  `start_new_multiplayer_run(steam_ids, commander_ids)` with the lobby's picks.
- `RUN_STARTED` keeps the faction id as its `definition_id` (the audio map and
  `run_state_cases.gd:253` read it).

## Save Impact

| Block | Key | Change | Version | Per player | Migration |
|-------|-----|--------|---------|------------|-----------|
| Campaign (core, `campaign_solo.json` / `campaign_multi.json`) | `players[].commander_id` | New field: the seat's picked commander (content id) | `CampaignData.SCHEMA_VERSION` 1 → 2 | Yes (one per seat) | 1 → 2 adds `commander_id: ""` to every player; empty means the faction's first commander, which is the Drengr, so an old save rebuilds as before |
| Campaign run sections (`roster`, `heirlooms`, …) | — | None: the commander's type and its heirloom are already saved | Unchanged | — | — |
| Combat block | — | None: the new flag and scope are content, rebuilt each load | Unchanged | — | — |
| Profile | — | None (milestones set aside) | Unchanged | — | — |

save-system.md gains the core field and the migration (the select build). Blood Mead's heal
changes HP, which `roster` already saves.

**Network impact.** Clients never build the run: the host builds it and sends the envelope
(`_client_run_started`), so the picks reach clients inside `CampaignData` with no new run message.
The lobby needs a new **client → host "my commander" request** and the members broadcast carrying
each seat's pick (`SteamNetwork._sync_members` gains a commanders array, or a sibling broadcast),
and the rule "a Ready seat's pick is locked" changes what the Ready gate means.
**`PROTOCOL_REVISION` 4 → 5** (`scripts/net/net_contract.gd:31`); the fingerprint picks up the
signature change by itself. The content fingerprint changes with the new content, as any content
step does.

## Doc edits (once approved)

Made by the builds below, not by this pass.

- **game-vision.md:** Run structure: the faction table becomes a faction row (Mercenary, max army
  4, 100 G) plus a commander table (Drengr, Iron Viper, Berserker: approach, weapons, Commander
  Heirloom, starting army), with the three approaches (Nimble and dodge, Balance and block, Power
  and bulk) as the design intent; "The player picks a faction and commander" stays, and the starting army is the
  commander's; the Commander Heirloom bullet names all three. Army: "There is no heal after a win"
  gains "except the Berserker's Blood Mead". A decision-log row for RF-071 (with what it
  supersedes: one commander per faction, the starter core's Drengr-only commanders). The co-op
  ownership note: Commander Heirlooms are per seat, duplicates allowed. Out of MVP scope: the
  remaining Godot_FE commanders. Open and unfinished: "Starting gear" is settled (starting units
  carry their weapon only, P03 60); the starting relic at the first node stays open.
- **unit-roster.md:** Commander: the intro ("The Mercenary faction's commanders"), two new rows in
  the commander table, a bullet block per commander in the Drengr's format (trait, Commander
  Heirloom, starting weapon, changes from Godot_FE); the MVP roster note "Archer, Battle Medic and
  Hakkapel are the Mercenary starting army" becomes the three armies, and the starting Pouch items
bullet becomes "starting units carry their weapon only" (P03 60), for the three
  armies; the short version's "The MVP commander is the Drengr".
- **heirlooms.md:** a Commander Heirlooms section (Iron Heart, Viper Clan Training, Blood Mead,
  tier Commander, never offered); the design note "No extra lives" unchanged; a note that Blood
  Mead is the one after-combat heal; a Your Units heirloom may change the foe in an exchange
  ("your units' foes have …").
- **meta-progression.md:** starter core: Commanders "Drengr, Iron Viper, Berserker (RF-071)";
  Brawler, Suncaster and Ward move to open (they start in armies); Commander milestones: a note
  that milestones are set aside until meta progression ships, and the first post-MVP wave becomes
  the Destroyer, Line Breaker and War Maiden (the Iron Viper is in the MVP; the Berserker is new);
  Open questions: "stats, traits and Commander Heirlooms for the four Mercenary commanders" narrows
  to three.
- **effect-triggers.md / effects-system.md:** foe-held modifiers (`ModifyValue`'s holder); Combat ended now fires for
  heirlooms; the Skip Block flag.
- **art-sources.md:** `iron_viper` (`iron_viper.png`, Godot_FE
  `resources/definitions/unit_types/commanders/iron_viper/iron_viper.png`, Exact) and `berserker`
  (`berserker.png`, the user's own art, November 30, 2026, the user's pick).
- **save-system.md:** `CampaignData` schema 2 and `players[].commander_id`.
- **master-ideation.md:** frozen; not edited.

## Work Breakdown

IDs and lanes as the orchestrator assigned them (November 30, 2026). Blood Mead's runtime is split
out of CT19 as RN15 (Lane B), built beside it; the select screens are UL25 (UL24 was taken).

### 1. CT19, the commanders and their armies (Lane D, Expected Effort high)

- **Built** (merged November 30, 2026; P03 questions 61 to 64): `RunStart.build` takes the picks as a
  trailing optional `commanders` argument, which RC9 fills from `CampaignService._build_new_run`.

- **Files:** `data/units/commanders/iron_viper.tres`, `berserker.tres` (new);
  `data/heirlooms/viper_clan_training.tres`, `blood_mead.tres` (new);
  `data/factions/mercenary.tres`, `data/units/commanders/drengr.tres` (the army moves);
  `scripts/content/faction_definition.gd`, `unit_type_definition.gd`, `starting_army.gd`;
  `scripts/campaign/run_start.gd` (each seat's commander; CT19 owns it while it builds);
  `scripts/effects/blocks/operations/modify_that.gd`, `modify_value.gd` (its holder),
  `effect_engine.gd` and `stat_sheet.gd` (or wherever an exchange's modifiers are gathered); `scripts/combat/damage_pipeline.gd` or the resolver's
  Block stage, `combat_forecast.gd`; `assets/sprites/units/iron_viper.png` (copied from Godot_FE),
  `unit_sprites.tres` (two entries; `berserker.png` is the user's file, committed with their
  word); the docs above except save-system.md.
- **Description:** [Effects](#effects-terms-and-what-the-engine-must-add) 1, 2, 4 and 5 (Blood
  Mead's data and text, not its runtime, which is RN15);
  the content test's rules for commander armies and the new scope; existing tests that pin the
  faction's army or `commander_id` (`tests/content/m1_content_cases.gd:164`,
  `tests/map/m1_cases.gd:273-295`, `tests/content/content_rules.gd:280`) move to the Drengr's
  army.
- **Cases:** each commander's stats, Stance, weapons and heirloom id; each army's units, each with its type's starting weapon and no equipment or Pouch item;
  Critical Precision (+20 Crit; an Exposed target's Block is skipped and an unbroken one's isn't;
  a crit's +2 before ×CritX; the forecast equals the result); Reckless Abandon (AtkX 1 → 2 when
  Exposed, mid-exchange after a counter breaks it, on a counter); Viper Clan Training (an Exposed
  foe's Hit −20 against your unit, attacking and countering, in the forecast and the roll; an
  unbroken foe's unchanged; the same foe against a teammate's unit unchanged; your unit sent to a
  teammate's map keeps it; the foe's own unit panel Hit unchanged); Blood Mead's definition (tier
  Commander, Your Unit scope, Combat ended, `GainResource` HP 9); the generated text of all four.
- **Risk:** 🔴 (`FactionDefinition`'s fields, an appended value in `ModifyThat.Flag`, the new
  `ModifyValue.holder`, a stage-6 change; no new scope). **Breaking changes** below.

### 1b. RN15, heirloom effects fire at the end of each combat (Lane B, Expected Effort medium)

- **Built** (merged November 30, 2026; P03 questions 80 to 82): a narrow runner for a constant HP heal on
  every Your Unit; other Combat ended shapes warn and are skipped.
- **Files:** `scripts/campaign/campaign_run_state.gd` and what it calls for the Feast's heal;
  the effects engine only where a campaign-side trigger must be dispatched.
- **Description:** [Effects](#effects-terms-and-what-the-engine-must-add) 3: once per finished
  node battle, per seat still in the run, after the battle's HP carries over, each owned heirloom's
  `COMBAT_ENDED` effects run; `GainResource` HP on Your Units heals each living unit that seat
  controls (one sent to a teammate's map included), capped at max HP, through the Feast's path.
- **Cases:** with a heirloom staged in the test (Blood Mead's shape), every living unit of the
  owner +9 capped, win and loss, a co-op commander returned at critical HP, a unit sent to a
  teammate's map, a teammate's units and fallen units untouched, a curse's
  `HEALING_RECEIVED_PERCENT`, once per battle, no Healed trigger, the resume of a saved run.
- **Risk:** 🟡 a campaign runtime change; no save change (HP is already saved).
- **After both merge:** RC9 adds the end-to-end case with `blood_mead.tres`.

### 2. RC9, the pick through the save, run start and lobby (Lane B with Lane E, Expected Effort medium)

- **Built** (merged November 30, 2026; P03 questions 83 to 87): `players[].commander_type_id`
  (CampaignData schema 2), `SaveService.start_new_*_run` with trailing optional picks,
  `SteamNetwork.set_commander` / `member_commander` / `_request_commander` and picks in
  `_sync_members`, a Ready seat's pick locked, a resume lobby takes no picks, PROTOCOL_REVISION 5.
  For UL25: disable the Commander button in a resume lobby; read `member_commander()` for the chips;
  a client's `set_commander` returning true means "sent", the chip updates on `lobby_state_changed`.

- **Needs:** CT19 (`commander_ids`, the new `StartingArmy.build`) and RN15.
- **Files:** `scripts/save/campaign_data.gd` (`PlayerRun.commander_id`, schema 2, the migration);
  `scripts/autoload/save_service.gd` (`start_new_solo_run(commander_id)`,
  `start_new_multiplayer_run(steam_ids, commander_ids)`); `scripts/autoload/campaign_service.gd`
  (`_build_new_run` reads the picks); `scripts/autoload/steam_network.gd` (the pick request, the
  members broadcast with picks, the lock while Ready, `member_commander(steam_id)` and a changed
  signal); `scripts/net/net_contract.gd` (revision 5); docs/design/save-system.md and the
  multiplayer doc that lists lobby messages.
- **Cases:** a v1 save migrates with empty picks and rebuilds the Drengr; a new solo run with each
  commander builds its army and heirloom; a crash between the first save and the run sections
  rebuilds the same commander; the host builds a co-op run with two different and two equal picks;
  a pick while Ready is refused; taking Ready back allows it; a client's pick reaches every peer.
- **Risk:** 🔴 save format and network contract.

### 3. UL25, the commander select screens (Lane A, Expected Effort high)

- **Built** (merged December 1, 2026; P15 questions 65 to 68): `ui/run_setup/` (card, carousel, detail,
  stat line, army row, picker, the empty portrait table), the New Run picker, the lobby's chips and
  Commander button with its lock reasons; `carousel_prev` / `carousel_next` (A / D, keys only).

- **Portrait slot** (P15 question 48): a portrait table in `ui/run_setup/`, empty for now; a
  commander with no entry shows its sprite scaled ×4 with nearest filtering.

- **Needs:** CT19 and RC9.
- **Files:** the scenes listed under [The commander select](#the-commander-select);
  `ui/screens/new_run_screen.tscn` / `.gd`; `ui/screens/lobby_screen.tscn` / `.gd`;
  `scripts/autoload/scene_router.gd` (its comment about skipped pickers); any new input actions.
- **Cases:** the carousel wraps, opens on the Drengr, and Start passes the selected id; keyboard,
  mouse and controller each change and confirm; the lobby chip shows each seat's pick, the own
  button is disabled while Ready; the theme scan passes.
- **Captures:** a new group after the lobby's (number from prompt-kit's list): the New Run screen
  on each of the three commanders, the lobby with two seats on different and on equal commanders,
  the overlay open, and the Ready-locked state, at 1280x720, 1920x1080 and 1280x800 with 0 layout
  issues.
- **Risk:** 🟡 scenes and screens.

### 4. UL26, Blood Mead's heal shown (Lane B, Expected Effort low)

- **Built** (merged November 30, 2026; P15 questions 60 to 64): heals saved as
  `{heirloom_id: {unit_id: HP}}`, under `heals` in a won seat's combat report and under
  `pending_offers["combat_heals"]` for a lost co-op map; each recap row shows "+N HP · name" with
  the heirloom's icon pulsing once; a lost map reads "Blood Mead: your units heal, N HP in all";
  nothing on a solo loss. The `{unit_id: HP}` shape below is superseded.

- **Needs:** RN15.
- **What** (P15 question 46): each living unit's victory recap row adds "+N HP · Blood Mead", N
  the amount healed; the heirloom bar's Blood Mead icon pulses as the recap opens; a loss screen
  adds one line. A resume shows the same. Commander heirlooms keep the shared category icon
  (P15 question 47).
- **Save** (P03 question 82): the amounts aren't saved today (the run's fact log and the battle-end
  HP aren't), so UL26 adds an optional `heals` key (`{unit_id: HP}`) to the won seat's combat report
  (`pending_offers["combat"]`, the `economy` section), written by `apply_battle`; a missing key
  shows no heals, as `stats` was added. save-system.md gains the key. A loss has no report: its
  line reads the run's facts, or says only that Blood Mead healed. UL26 also checks that the
  battle-end facts reach a co-op client.

## Breaking Changes

| Change | Kind | Current | Proposed | Status | Places to check | Risk |
|--------|------|---------|----------|--------|-----------------|------|
| Faction's commander | Renamed and retyped `@export` | `FactionDefinition.commander_id: String` | `commander_ids: PackedStringArray` (first is the default) | Proposed (CT19) | `starting_army.gd`, `content_rules.gd:280`, `mercenary.tres`, tests | 🔴 |
| Starting army fields | Moved and removed `@export`s | `FactionDefinition.starting_unit_type_ids`, `starting_gear` | `UnitTypeDefinition.starting_unit_type_ids` (commanders only); `starting_gear` removed (weapons only, P03 60) | Proposed (CT19) | `starting_army.gd`, `mercenary.tres`, `drengr.tres`, content tests, `m1_content_cases.gd:164`, any test or capture that expects the starting Potion, Guard Tonic or Minor Heal | 🔴 |
| `StartingArmy.build` | Re-signatured public method | `(catalog, faction_id, ids)` | `(catalog, faction_id, commander_id, ids)` | Proposed (CT19) | `run_start.gd`, tests | 🟡 |
| `RunStart.build` | Re-signatured public method | seat → faction | seat → faction and commander | Proposed (CT19) | `campaign_service.gd:585`, run tests | 🟡 |
| `ModifyThat.Flag` | Appended enum value | ends at `SKIP_MITIGATION = 1` | `SKIP_BLOCK = 2` | Proposed (CT19) | resolver, forecast, content saved as int | 🟡 |
| `ModifyValue.holder` | New `@export` (an enum saved as an int, append only) | every modifier sits on its unit | the unit (default) or its opponent in an exchange | Proposed (CT19) | `modify_value.gd`, the engine's modifier gathering, the forecast, the AI's exchange scoring, the content test | 🟡 |
| `CampaignData` core | Save format | schema 1 | schema 2, `players[].commander_id` | Proposed (RC9) | `campaign_data.gd`, save-system.md, save tests | 🔴 |
| `SaveService.start_new_*_run` | Re-signatured public methods | no commander | a commander per seat | Proposed (RC9) | `new_run_screen.gd`, `lobby_screen.gd`, `save_debug_panel.gd:187`, `capture_group.gd:120` | 🟡 |
| Lobby messages | Network contract | Ready flags only | + each seat's commander; picks locked while Ready | Proposed (RC9); `PROTOCOL_REVISION` 4 → 5 | `steam_network.gd`, `net_contract.gd` | 🔴 |

## Verification

- CT19: the content and effects suites (new cases above) and the full run; the forecast-equals-
  result cases for every new effect.
- RN15: the campaign suite and the full run.
- RC9: the save and campaign suites, the ENet co-op real-screen pair with two picks.
- UL25: the UI suites, the theme scan, the captures at three sizes with 0 layout issues.
- Playtest watch list (to the user after UL25): the Viper with Attack heirlooms; the Berserker's
  death rate in solo; Blood Mead's effect on run attrition.

## Rollback

Each step is its own merge. Reverting UL25 leaves the pick on the Drengr; reverting RC9 needs a
v2 campaign save to load on schema 1, so it is reverted only with the saves it wrote (dev saves
only); reverting CT19 restores the faction's army.
