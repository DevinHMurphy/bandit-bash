# Plan: Combat tuning, round 1 (the combat rework's co-op playtest)
**Date:** December 2, 2026
**Status:** Approved (user, December 2, 2026; P21; decisions in
[P21-combat-tuning.md](decisions/P21-combat-tuning.md))

## Problem

The user's co-op playtest of the combat rework (December 1, 2026; plan P19, built on `combat_rework`
as CR1 to CR8) raised four reports, entries RF-076 to RF-079 in `rebalance-and-features.md` on
`dev`: the Berserker needs more Stance (RF-076), axes miss too often and are too heavy (RF-077),
multi-hit attacks are too strong under per-exchange armor (RF-078), and packs hold too many ranged
enemies (RF-079). Measured on `combat_rework` at `ce910622` ([Method](#method)):

- **Hounds kill the Berserker.** Three Hounds in one enemy phase kill it 86% of the time. The
  15-weight Simple Axe leaves it at Attack Speed 1, so a Hound (6) gets a bonus turn
  (`scripts/combat/exchange_resolver.gd:157`, `turn_order`; `scripts/combat/bonus_turns.gd:35`):
  four bites per exchange against one armor pool. The Fangs are Nimble
  (`data/items/weapons/monster/fangs.tres`, `profile = 3`), so a bite armor fully absorbs still
  costs 1 Stance through Slip (`scripts/combat/damage_pipeline.gd:244`). Stance 1
  (`data/units/commanders/berserker.tres`) leaves it Exposed after the first bite that lands.
- **One mistake kills a unit.** A full-HP unit left in reach of the first two attackers of a
  step-1 pack dies 47–86% of the time for the back line, finishers and supports (the Shaman lowest),
  and 81% for the Fighter (its axe's weight gives most enemies a bonus turn on it).
- **Ranged enemies deal damage without trading.** Per attack at step 1: the Hexer deals 13.1 and
  takes 0.9 back, the Crossbowman 9.0 and 2.7; only 29–35% of the player's units can counter them.
  One in five standard-pack fighters is ranged; Shield and Bolt fields up to 3 Crossbowmen.
- **The profile triangle barely decides a fight.** In 1v1 duels between real units the profile
  rules change the median outcome by 0 on every edge; Power beats Balance only 40% of the time at
  level 1 (backwards).
- **The orchestrator's Tables A to C** got the arithmetic right but left out Smash, Slip, the
  Hound's bonus turn and Pack ([Corrections](#corrections-to-tables-a-to-c)).

## Open Questions

None. Questions 1 to 20 are answered in the decisions file; work deferred to other plans is under
[Scope](#scope).

## Scope

**In scope:** content values (weapons, player unit types, the Berserker, the Hounds, three packs),
the design docs that list them, and a combat simulator tool that runs the real engine (CR9).

**Out of scope:**

- **Rule changes.** None: every rule lever measured was rejected ([Rejected](#rejected-measured)).
  `PROTOCOL_REVISION` stays at 8.
- **Enemy pressure at steps 2 and 3.** The user's direction (decision 6): enemy level scaling with
  the player goes away for good, replaced by packages with exact, hand-set enemy stat spreads. That
  is its own design pass and plan (a new RF entry); P21 sizes the player side against step 1.
- **The Hexer's trade and range-2 attackers** (the Raider's javelin and the Cutthroat's dagger
  strike from 2 tiles, out of melee counter range): to the packages plan (decision 17).
- **Player multi-hit weapons** (gauntlets, Twin Fang, Ebonflight, Sanguis, Mage Blade, Abyss
  Typhoon): unchanged; measure them with the simulator first (decision 12).
- **Maps** (MP13 is in the holding cell): no map change is needed.
- **Whole-battle simulation** with a player autopilot (SIM2): a later step.

## Design Basis

- [game-vision.md](../design/game-vision.md): Combat (Stance and Exposure; the Simple weapon table,
  whose Axe row's Hit 65 becomes 70), Run structure (HP carries over between combats with no heal
  after a win; enemy levels 1 / 3 / 5 by step), Army (the commanders).
- [master-ideation.md](../design/living-labyrinth/master-ideation.md), Block: "Block … reduces the
  pain of mistakes … removes the need to heal player units between combats".
- [profiles-and-defense.md](../design/profiles-and-defense.md), Tune in playtesting: the HP target
  was held for this playtest (P19, D14). The role yardsticks below set it.
- **The user's balance principle** (December 2, 2026; decisions 1 and 2): commander units should be
  strong and survive several combat maps; enemy units live for one map and should threaten, but a
  player mistake should cost HP, not a whole unit; healing is sparse, so durability is judged with
  almost none; every test judges a unit by its gameplay role; the soft profile triangle should give
  favorable, not deterministic, matchups.
- [unit-roster.md](../design/unit-roster.md), [enemy-roster.md](../design/enemy-roster.md),
  [enemy-packs.md](../design/enemy-packs.md), [weapons.md](../design/weapons.md): the values changed.
- Today's stats came from `Godot_FE/` through those docs; P21 changes them on the user's word.

## Legacy Behavior (ports from Godot_FE only)

Not a port: a tuning round on bandit-bash's own rules.

## Approach

### Method

- **A model of the exchange**, exact: every hit, miss and crit branch is enumerated. It mirrors
  `ExchangeResolver`, `DamagePipeline`, `BonusTurns`, `RollSource.hit_2rn_probability` and
  Steadfast's cap (`ExchangeTracker.limit_stance_loss`), with the traits that change a fight
  between two units: Vanguard, Critical Precision, Opportunist, Backstab, Bedrock, Shield Up, Curse,
  Volley, Overwhelm, Professional, Reckless Abandon, Steady Aim. **Not modelled** (they need
  positions or more units): Pack, Flank, Cleave, Trample, the Warcaller's songs, Momentum, Flow,
  Charge, Phalanx, Breaker, heals. These only add enemy damage, so every death rate below is a floor.
- **Checked against the engine:** five exchanges, 2,000 seeded runs each through
  `ExchangeResolver.resolve` on `tests/combat/combat_world.gd`:

| Case | Engine (2,000 runs) | Model (exact) |
|------|---------------------|---------------|
| Hound MGT 7 on a Stance-2, armor-5 axe user at Attack Speed 1 | 25.74 HP, Exposed 100% | 25.84 HP, 100% |
| Hound MGT 5 on the same at axe weight 12 | 4.78 HP, Exposed 95.7% | 4.81 HP, 96.2% |
| Axe, MGT 5, on armor 3, Stance 2, Block 3 | 9.71 HP | 9.86 HP |
| Gauntlets, MGT 5, SPD 8, on armor 3 | 28.47 HP, Exposed 100% | 28.50 HP, 100% |
| Gauntlets, MGT 6, on a Steadfast lance user | 13.00 dealt, 8.23 taken | 13.00, 8.30 |

- **Levels:** enemies are base + floor(growth × (level − 1)) at levels 1 / 3 / 5 (leaders +2, key
  escorts +1, mini-bosses +2); player units the same formula at the step's level.
- **Measures:**
  - **One mistake:** a full-HP unit is attacked in one enemy phase by the first two units of a pack
    in setup order, or by the whole pack (healers never attack), averaged over the 12 standard
    packs. HP, Stance and Block carry from one exchange to the next.
  - **Commander budget with no heals:** what one enemy attack costs, averaged over the step's
    enemies, against HP ÷ 9 combats (a typical path), plus Blood Mead's 9 for the Berserker.
  - **Triangle duels:** two units fight with alternating phases until one falls, initiative
    averaged. Stance refreshes and Block clears at each side's Phase Start. The equal body is HP 22,
    MGT 5, SPD 5, DEF 3, RES 2, CON 10, Stance 2.

### Roles and yardsticks (decisions 1 and 2)

| Role | Units | Yardstick at step 1 |
|------|-------|---------------------|
| Front-line commander | Drengr, Berserker | The whole pack kills it at most 10% of the time; enemy attacks it can afford per map with no heals, reported (the Drengr's is accepted, decision 14) |
| Front line | Sellsword, Fighter, Hakkapel, Lancer, Brawler | 2 attackers kill it at most 10%; the whole pack at most 50% |
| Tank | Lance Armor, Ward | As the front line |
| Finisher | Iron Viper (commander), Thief | 2 attackers kill it at most 25% |
| Back line | Archer, Mage, Shaman, Suncaster, Freewing | 2 attackers kill it at most 25% |
| Support | Battle Medic | 2 attackers kill it at most 25% |

Triangle: on equal bodies, the favored side wins 60–70% (decision 3).

### Corrections to Tables A to C

- **Table A** (one attack turn, MGT 5 against armor 3): Smash was left out. The Simple Axe deals
  10.6 at Stance 2 (not 9.1), 9.9 with Block 3 (not 6.8), 13.5 against an Exposed target (not
  12.0); the Simple Dark 10.1, 9.2 and 12.9 (not 8.3, 5.5 and 11.1). With Smash counted the axe
  already leads the single-hit weapons; with +5 Hit it deals 11.5, 10.7 and 14.6, ahead of the
  gauntlets (11.0, 8.0, 14.5).
- **Table B** (Hounds on the Berserker): the single-turn HP was right, but a Hound turn leaves a
  Stance-2 Berserker Exposed 96% of the time at attack 5 or 4 (not 0%), because of Slip. The full
  exchange adds the Hound's bonus turn (17.7 HP, not 10.4), and Pack's +2 per adjacent ally puts a
  supported MGT-5 Hound back at today's attack.
- **Table C** (the attacker's own turns): right except Smash; the axe and dark columns rise by
  1.5 to 2 (an axe at weight 10 and SPD 8: 21.8, not 19.9).

### The changes

| # | Change | From → to | Replaces |
|---|--------|-----------|----------|
| 1 | Every axe +5 Hit; weights unchanged | Simple Axe, Bearded Axe, Colossus, Halberd, Hand Axe, Headsman's Axe, Tomahawk 65 → 70; Throwing Hatchet 70 → 75; Woodsman's Axe 80 → 85; Sapper's Wrench 80 → 85 | RF-077's "weight −3 and +5 Hit" |
| 2 | Fighter: the armored heavy-axe carrier | CON 12 → 18; DEF 3 → 4; HP 22 → 25 | — |
| 3 | Berserker: big HP, Exposed often | DEF 5 → 3, HP 40 → 60, CON 12 → 15; Stance stays 1, RES stays 5 | RF-076's "Stance 2" |
| 4 | Hound and Bloodhound | MGT 7 → 5 | RF-078's answer, cut to the Hounds |
| 5 | Fangs | Profile Nimble → None | — |
| 6 | HP raises, sized at step 1 | Thief 14 → 24, Mage 16 → 25, Battle Medic 16 → 25, Suncaster 18 → 25, Archer 21 → 26, Freewing 17 → 23, Shaman 17 → 22, Sellsword 22 → 23, Brawler 25 → 30, Lancer 19 → 31 | P19's held HP target |
| 7 | Ranged cap: basic packs 1, hard and key packs 2 (Crossbowmen, Hexers, Hex Matrons; healers not counted; a pack's signature Hexer stays); a freed slot goes to the pack's own melee class | Shield and Bolt: step 1 Stonelet 2 + Crossbowman 1, step 2 Stonelet 3 + Crossbowman 1, step 3 Stonelet 4 + Crossbowman 1. Hex and Knife, step 3: Hexer + 4 Cutthroats. Stone Golem's escort, step 3: 2 Crossbowmen, 2 Armored Goblins, Hedge Healer | RF-079's answer, key packs counted as hard |

Unchanged on purpose: the gauntlets and every other multi-hit weapon; the Drengr and the Iron
Viper; the Crossbowman's and the Hexer's stats; the Hakkapel, Lance Armor and Ward (they already
meet their yardsticks at step 1); every rule.

### Before and after

**Role yardsticks** (P(dead); "pack" is the whole pack, "2 atk" the first two attackers):

| Unit | Role | Before, step 1 | After, step 1 | Met | After, step 2 | After, step 3 |
|------|------|----------------|---------------|-----|---------------|---------------|
| Drengr | Front-line commander | pack 4%, 0.6 attacks/map | pack 2%, 0.7/map | yes | pack 8%, 1.3/map | pack 30%, 2.2/map |
| Berserker | Front-line commander | pack 41%, 1.1/map | pack 0%, 1.9/map | yes | pack 5%, 1.9/map | pack 20%, 1.9/map |
| Iron Viper | Finisher | 2 atk 0% | 2 atk 0% | yes | 0% | 4% |
| Thief | Finisher | 2 atk 86% | 2 atk 16% | yes | 28% | 28% |
| Sellsword | Front line | 2 atk 16%, pack 56% | 9%, 45% | yes | 15%, 70% | 15%, 91% |
| Fighter | Front line | 81%, 91% | 6%, 25% | yes | 11%, 63% | 11%, 81% |
| Hakkapel | Front line | 0%, 8% | 0%, 4% | yes | 0%, 32% | 0%, 73% |
| Lancer | Front line | 46%, 74% | 8%, 46% | yes | 11%, 63% | 11%, 87% |
| Brawler | Front line | 22%, 68% | 9%, 45% | yes | 15%, 80% | 15%, 94% |
| Lance Armor | Tank | 7%, 37% | 0%, 26% | yes | 12%, 53% | 12%, 79% |
| Ward | Tank | 12%, 42% | 6%, 32% | yes | 23%, 54% | 23%, 61% |
| Archer | Back line | 67% | 24% | yes | 30% | 46% |
| Mage | Back line | 86% | 18% | yes | 24% | 30% |
| Shaman | Back line | 47% | 22% | yes | 28% | 35% |
| Suncaster | Back line | 84% | 22% | yes | 28% | 34% |
| Freewing | Back line | 69% | 22% | yes | 28% | 46% |
| Battle Medic | Support | 86% | 22% | yes | 28% | 46% |

Step 1: 4 of 17 yardsticks met before, 17 of 17 after. Steps 2 and 3 are the packages plan's job.

**Table B after** (Hounds on the Berserker; one exchange includes its counter and any bonus turn):

| Case | One exchange | Three Hounds in one enemy phase |
|------|--------------|---------------------------------|
| Before (Hound MGT 7, Nimble; Berserker 40 HP, DEF 5, CON 12, Hit 65) | 17.7 HP, a bonus turn | 38.7 HP lost, dead 86%, 1.2 Hounds killed |
| After (Hound MGT 5, None; Berserker 60 HP, DEF 3, CON 15, Hit 70) | 8.0 HP, no bonus turn | 26.5 HP lost, dead 0%, 2.0 Hounds killed |
| After, every Hound with Pack +2 | 12.4 HP | 40.7 HP lost, dead 1%, 2.0 Hounds killed |

**The Fighter and the Berserker** (decisions 8 and 9; Simple Axe unless named):

| Measure (step 1 unless named) | Fighter (CON 18, DEF 4, HP 25, Stance 3) | Berserker (CON 15, DEF 3, HP 60, Stance 1) |
|---|---|---|
| Its own attack: dealt / kill / damage taken back | 12.1 / 4% / 4.0 | 12.9 / 5% / 4.5 |
| Ends its own attack Exposed | 0% | 51% (Reckless is on for the enemy phase) |
| With the Headsman's Axe (17 weight) | Attack Speed 4; 16.6 dealt, 45% kill; takes 3.8 back | Attack Speed 2; 16.9 dealt, 55% kill; takes 6.4 back at step 3 |
| With the Bearded Axe (20 weight) | Attack Speed 2; takes 4.3 back | Attack Speed −1; takes 7.6 back (10.3 at step 3) |
| One melee attacker: its counter kills the attacker | 0% | Goblin (sword) 62%, Brute 56%, Hound 68%, Armored Goblin 62%, Stonelet 59% |
| A range-2 attacker (Crossbowman, Hexer, Cutthroat, Raider) | Can't counter | Can't counter |
| Whole pack, steps 1 / 2 / 3: dead | 25% / 63% / 81% | 0% / 5% / 20% |
| Whole pack: enemies killed on the counter | 0.07 | 1.2 / 1.7 / 1.9 |
| HP budget per map with no heals | 2.8 | 15.7 (Blood Mead) |

**Ranged** (decision 15): standard-pack fighters that are ranged, steps 1 / 2 / 3: 19% / 18% / 18%
before, 16% / 14% / 13% after; packs with 2 or more ranged: 1 / 2 / 3 before, 0 / 1 / 1 after.
The cap fixes "packs full of crossbows"; it barely changes one-mistake deaths, because the melee
units in the freed slots hit about as hard. The HP raises do that work.

**Triangle** (equal bodies; Power > Balance / Balance > Nimble / Nimble > Power): 64% / 57% / 70%
before, 73% / 57% / 65% after (+5 axe Hit). Balance > Nimble stays just under the band; no rule
change brought it in without overshooting another edge.

### Rejected (measured)

- **Axe weight −3** (RF-077's first answer): on equal bodies Nimble then beats Power 22% of the
  time instead of 70% (15% with the +5 Hit), and every enemy axe speeds up (the Brute from Attack
  Speed 1 to 4, so the Sellsword, Drengr, Mage and Lancer lose their bonus turn on it).
- **−2 damage on gauntlets and the other multi-hit weapons:** the Brawler on a Brute 14 → 10, on
  the Armored Goblin and Stonelet 7 → 3; no enemy carries them, and with Smash counted the axe
  matches them.
- **Berserker Stance 2:** about half the Reckless turns and counter kills of Stance 1 at about the
  same death rate.
- **Fighter DEF 5 or 6:** DEF 4 already brings two attackers at step 2 from 24% to 11%, level with
  the other front-liners; DEF 6 (whole pack 9% at step 1) edges toward the tanks. Each DEF point is
  worth about 2–3 HP to the Fighter (HP 22 with DEF 6 survives as HP 25 with DEF 5).
- **Lower DEF for Reckless procs:** at Stance 1 the first hit that reaches HP Exposes it anyway;
  DEF 3 is kept because DEF 3 with HP 60 matches DEF 5 with HP 50 on survival with slightly more
  kills.
- **Armor refills each turn** (rule): once the Hounds were cut it barely moved a unit (Lance Armor
  83% → 75%) and cost the player 8% damage per attack (9.0 → 8.3).
- **Armor meets every hit; at most 1 Stance lost per opposing turn** (rules): the first undoes
  P19's per-exchange armor (the Brawler deals 0 to the Armored Goblin and Stonelet); the second
  changes no HP and stops the Brawler Exposing a Brute (100% → 0%).
- **Block of 1 or 2 × level at Phase Start for the front line; enemy levels 1 / 2 / 4 or 1 / 2 / 3;
  one enemy fewer at steps 2 and 3:** they help steps 2 and 3 only and leave the back line, whose
  worst step is step 1, where it was. Held for the packages plan.
- **Slip+** (Slip's Stance also on a hit that reaches HP) **and a ±5 or ±10 Hit triangle bonus:**
  they overshoot (Nimble > Power 96%; Power > Balance 83% and 91%).
- **Crossbowman Hit 100 → 80:** with Steady Aim it shoots at 90, which 2RN rolls as 98%; damage
  9.0 → 8.8. **Crossbowman MGT 6 → 4** and **Hexer MGT 8 → 6 or 5:** no change to the back line
  once the HP raises land (Hex and Knife still kills it 82%: the Curse Exposes and the Cutthroats'
  ×3 crits finish, the pack's designed puzzle).

### P19 decisions amended

No rule decision (D1 to D16, E1 to E8) changes. P19's scope held "HP changes (D14) for the
playtest": decision 13 sets them. E7's content test keeps the Berserker's exception (Stance 1).

## Save Impact

Not saved: values only. A unit's maximum HP comes from its type
(`scripts/content/unit_instance.gd:250`), so a unit saved at full HP loads at its new maximum and a
wounded one keeps its current HP. No saved shape changes (P19 E5 stands). The content fingerprint
moves, as any data change does; no `PROTOCOL_REVISION` change.

## Work Breakdown

Each step is its own `feature/CR<n>` off `combat_rework`, merged back through
`../Bandit_Bash-combat-rework` with a full run. Names are proposals; the orchestrator may rename.

### CR9: Combat simulator (Lane G, Expected Effort high) 🟢

A headless tool that runs the **real engine**, never a copy of the rules:
`godot --headless --path bandit-bash --script res://tools/combat_sim/combat_sim.gd -- <scenario>`,
like `tools/dump_effect_text.gd`. Built before CR10 (decision 18), so CR10's numbers come from it.

- **Battles from content:** player unit types and enemy classes by id at a step's level, built as
  `tests/bench/bench_boards.gd` builds its boards, on a small stub grid in a formation the scenario
  names (melee attackers adjacent, ranged at 2, supporters adjacent for Pack and Flank). Traits,
  effects and the enemy AI's target choice are the game's own.
- **Overrides on the battle's own records** (unit bases through the engine, `CombatState.WeaponStats`
  copies, pack counts in the scenario), never on the shared `.tres` (gdscript.md §8.5).
- **Modes:** a duel matrix (every player unit against every enemy class, both ways); an enemy phase
  (a pack or a list attacks one unit; fixed order or the AI's); a **package check** (a package's
  exact enemies against every role yardstick, for the packages plan); Tables A to C.
- **Rolls:** seeded `LiveRolls`, N runs per case (default 2,000; measured at about 1.2 ms per
  exchange including the world, with the engine's verify mode off), standard errors reported.
- **Roles and yardsticks** as data in the scenario (decisions 1 and 2).
- **Output:** `report.html` and CSV in a temporary folder, path printed, nothing in the checkout.
- **Files (new):** `tools/combat_sim/combat_sim.gd`, `sim_scenario.gd`, `sim_battle.gd`,
  `sim_report.gd`, `scenarios/p21_round1.json`; a suite `tests/sim/run_all.gd` (its
  `SUITE_DESCRIPTION`, timed through `tests/group_clock.gd`) with `tests/sim/sim_cases.gd` (its
  `SUITE`), registered in `tests/case_files.gd`.
- **Cases:** the five engine cases of [Method](#method) within tolerance; a scenario parses; an
  override never reaches the shared resource.

**Verification:** reproduces this plan's step-1 role table within 2 standard errors where the model
covers the same rules, and reports where positions (Pack, Flank, Cleave) change it.

### CR10: Tuning data (Lane D, Expected Effort medium) 🟡

Three commits, each measured with CR9 (role table, Tables A to C):

1. **Playtest fixes:** the ten axes in `data/items/weapons/axe/` (Hit); `data/units/fighter.tres`
   (CON, DEF); `data/units/commanders/berserker.tres` (HP, DEF, CON); `data/enemies/hound.tres` and
   `bloodhound.tres` (MGT); `data/items/weapons/monster/fangs.tres` (profile).
2. **HP raises:** the ten unit types of change 6 and the Fighter's HP, in `data/units/`.
3. **Ranged cap:** `data/enemies/packs/shield_and_bolt.tres`, `hex_and_knife.tres`,
   `stone_golem_escort.tres` (each step keeps its size: 3 / 4 / 5).

**Tests:** the content cases that pin these values (`tests/content/roster_unit_cases.gd`,
`roster_enemy_cases.gd`, `weapon_content_cases.gd`, `commander_cases.gd`,
`combat_rework_content_cases.gd` and any pack-composition case); the seeded battle cases and golden
logs; the co-op test seeds (P19 rows 37 and 46): if a seed's outcome moves, ask before re-picking,
as P19 did.

**Verification:** a full run on `combat_rework`; CR9's role table shows 17 of 17 at step 1.

### CR11: Tuning docs (Lane F, Expected Effort small) 🟢

`unit-roster.md` (the roster table's HP and the Fighter's CON and DEF; the commander table's Berserker
60/7/4/3/5/3/15; the Berserker's and Fighter's identity lines), `enemy-roster.md` (the Hound row,
the Fangs row and the Hound's Might paragraph), `weapons.md` (the Axe row's Simple Hit 70, every axe
table), `enemy-packs.md` (the three packs; the ranged cap as a pack rule), `game-vision.md` (the
Simple weapon table's Axe Hit; the balance principle and the role yardsticks; a decision-log row),
`profiles-and-defense.md` (Tune in playtesting: the HP target set; the measured triangle). Can run
beside CR10: the values are decided.

### CR12: Playtest, round 2 (the user)

On `combat_rework` with CR9 to CR11 merged: whether one mistake costs HP rather than a unit, whether
the Berserker plays as the enemy-phase bruiser and the Fighter as the heavy-axe striker, and how
ranged packs feel.

```
P21 approved ──> CR9 simulator ──> CR10 tuning data ──┐
                                   CR11 tuning docs ──┴──> CR12 playtest
```

## Breaking Changes

| Change | Kind | Current | Proposed | Status | Places to check | Risk |
|--------|------|---------|----------|--------|-----------------|------|
| Axe Hit, unit HP, the Fighter's and Berserker's stats, Hound MGT | Content values | as listed | changes 1 to 6 | Proposed (CR10) | content cases, golden logs, co-op seeds, the docs in CR11 | 🟡 |
| Fangs profile | Content value | Nimble (3) | None (0) | Proposed (CR10) | `fangs.tres`, enemy-roster.md, Hound cases | 🟡 |
| Three packs' compositions | Content values | as listed | change 7 | Proposed (CR10) | pack cases, enemy-packs.md, setup cases | 🟡 |
| Co-op content fingerprint | Network | current | moves with the data | Proposed (CR10) | none: no `PROTOCOL_REVISION` change | 🟢 |
| `tools/combat_sim/` and `tests/sim/` | New tool and suite | — | new files | Proposed (CR9) | `tests/case_files.gd`, `run_tests.sh` finds the suite | 🟢 |

## Verification

- CR9 reproduces the engine cases and the plan's step-1 role table within 2 standard errors.
- After CR10, a full `sh bandit-bash/tools/run_tests.sh` passes on `combat_rework`, and CR9's report
  shows 17 of 17 role yardsticks met at step 1.
- CR11's docs list every value CR10 set.
- CR12: the user's playtest.

## Rollback

Data only: revert CR10's commits (one per group) to restore today's values; saves load either way.
CR9 is a tool: removing it touches nothing in the game. CR11's doc edits revert with them.
