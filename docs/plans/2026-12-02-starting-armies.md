# Plan: Starting armies (basic units, the Serjeant, recruit pace)
**Date:** December 2, 2026
**Status:** Approved (user, December 2, 2026; decisions 1–33 in
[P23-starting-armies.md](decisions/P23-starting-armies.md); the number P23 is proposed, P22 being
the default weapon plan). Builds on `dev` (`combat_rework` joined it December 2, 2026),
prioritized once planning is complete.

## Problem

The vision wants Slay the Spire's curve: "Starting units are deliberately weak 'strikes and
defends', there to be replaced" (game-vision.md, Run structure). The code doesn't deliver it:

- **A starting unit is the median unit of a real type.** `StartingArmy.build` gives each commander
  its `starting_unit_type_ids` at level 1 with no prefix (`scripts/content/starting_army.gd:50-77`;
  `data/units/commanders/*.tres`). A recruit of the same type is better only on a positive prefix
  (45% of rolls) and worse on a negative one (25%: `UnitPrefixDefinition.TIER_WEIGHTS = [30, 10,
  35, 18, 7]`, `scripts/content/unit_prefix_definition.gd:35`, used by the Guildhall at
  `scripts/campaign/guildhall_stock.gd:124`).
- **Negative prefixes break P21's yardsticks.** P21 sized HP right at each role's bar, so a Frail
  recruit (−4 HP) misses it: two attackers kill a Frail Archer 63% of the time at step 1, most of
  the back line 42%; Sluggish and Feeble do the same to slow units (Shaman 75%, Lancer 40%).
- **Recruits are scarce.** A typical path has one Guildhall (3 offers, `guildhall_stock.gd:37`)
  and two Unknown nodes; key combats give gold, an item pick and an heirloom
  (`scripts/campaign/campaign_run_state.gd:628-708`). A run replaces about 1 to 3 units.
- **Nothing can keep a type out of recruiting or training.** `RecruitOffer.pool` takes every
  non-commander type (`scripts/campaign/recruit_offer.gd:132-141`) and Camp's Train refuses only
  commanders (`scripts/campaign/run_operations.gd:276-277`).
- **The commanders blur together.** The Drengr's approach is "Balance and block" but it holds a
  Nimble sword (`data/units/commanders/drengr.tres:34`); the Berserker's army repeats its own role
  (the Fighter, `berserker.tres:50`).
- **A fresh Lancer is slowed to Attack Speed 2** by its 12-weight Simple Lance (CON 8), so it
  survives a whole pack worse than a plain guard would (46% against 40%).

## Open Questions

Questions 1 to 48 are answered in the decisions file (46 to 48 on December 2, 2026, as SA2
built them). 49 to 53 (SA3's screens: wording, Leave with the pick open, the hand-over's start,
where "No trait" shows, Train's reasons) are open, built as recommended.

## Scope

**In scope:** the three basic units; the Serjeant replacing the Drengr in the faction's list, with
its trait and Commander Heirloom; Iron Heart as a Rare heirloom; the three starting armies; the
Lancer's Speed; recruit offers excluding basics and rolling no negative prefix; Camp's Train
refusing basics; a recruit pick in key-combat rewards; the docs.

**Out of scope:** a light sword for the Freewing (a new RF entry, decision 23); the Serjeant's art
(the user's; placeholder until then, commander_portraits falls back to the map sprite); the meta
starter core, which exists only in meta-progression.md (a docs change); enemy packages and
weapon rarities (their own sessions).

## Design Basis

- [game-vision.md](../design/game-vision.md): Run structure (the starting army is the commander's;
  "strikes and defends"; key-combat rewards; the commanders table), Army (recruits join at the
  army's average level with average growths; recruiting past the max replaces a unit; commanders
  never upgraded), Units (upgrades at a Camp).
- [unit-roster.md](../design/unit-roster.md): Commander, Prefixes (tiers and odds), Recruiting and
  item transfer (Simple starting weapons).
- [heirlooms.md](../design/heirlooms.md): Commander Heirlooms and the Rare pool.
- **The user's balance principle** (P21 decisions 1 and 2): judge each unit by its role's
  yardstick; a mistake costs HP, not a unit; healing is sparse. Basics meet the step-1 bar.
- **P21** ([plan](2026-12-02-combat-tuning.md)): every value below is measured on P21's roster.
- **P22** ([default weapon](2026-12-02-default-weapon.md)): an empty Weapon slot is the type's
  starting weapon; every new type here names a Basic starting weapon, as its content test requires.

## Legacy Behavior (ports from Godot_FE only)

Not a port. The Drengr came from `Godot_FE`; the Serjeant replaces it by the user's design.

## Approach

### Method

P21's exact model of the exchange (checked against the engine; P21, Method), plus an abstract
battle model for whole fights: an army against a standard pack, phase by phase, every unit able to
reach every other (no map), ruthless targeting on both sides, the Hedge Healer healing 13 three
times. 200 battles per pack, 12 standard packs. With no map it can't show a unit holding a
chokepoint, so it undervalues the Levy; unit losses are a pessimistic bound.

### The armies (decisions 1, 8, 25)

| Commander | Partner (complements it) | Basics | Step 1: any unit lost | Step 2 |
|-----------|--------------------------|--------|-----------------------|--------|
| **Serjeant** (Balance anchor) | Fighter: finishes 44% of the foes that attacked it | Militia + Chopper | 15% | 45% |
| Berserker (Power bruiser) | Archer: kills the range-2 attackers it can't counter (Hexer 100%, Raider 100%) | Militia + Chopper | 14% | 61% |
| Iron Viper (Nimble finisher) | Brawler: a foe it opens dies to the Viper 74% (7% alone) | Levy + Chopper | 16% | 50% |

Every army wins its step-1 battles in 2.1 to 2.4 rounds, as today's armies do (unit lost 17–22%).
From step 2 the basics are what gets lost, which is when the first key-combat recruit pick
arrives (floor 6). The faction lists the Serjeant first, so it is the default pick for a new player
(`faction_definition.gd:42-43`).

### The basic units (decisions 3, 4, 18 to 20, 26)

Plain, not fragile: each meets its role's step-1 bar, has no trait, low growths (half its
reference unit's), can't be trained, and appears only in starting armies.

| Basic | Weapon (profile) | HP/MGT/SPD/DEF/RES/MOV/CON | Stance | Growths HP/MGT/SPD/DEF/RES | Levels 1 / 3 / 5 |
|-------|------------------|-----------------------------|--------|-----------------------------|------------------|
| **Militia** (striker) | Simple Sword (Nimble) | 23/5/5/4/0/3/10 | 2 | 55/21/17/9/10 | damage 7.2 / 6.7 / 5.3 (Sellsword 9.5 / 9.5 / 10.5); dies to 2 attackers 9 / 28 / 28%, whole pack 45 / 71 / 92% |
| **Levy** (guard) | Simple Lance (Balance) | 22/2/3/5/0/3/12 | 2 | 35/12/14/22/5 | whole pack 40 / 70 / 92% (Lance Armor 26 / 53 / 79%, Ward 32 / 54 / 61%); damage 4.9 |
| **Chopper** (armor breaker) | Simple Axe (Power) | 23/2/3/4/0/3/15 | 2 | 42/27/17/16/7 | damage 8.7 (Fighter 12.1), 6.6 against armored foes (Militia 0.9); dies to 2 attackers 9%, whole pack 45% at level 1 |

The Militia's damage is 70–80% of the weakest striker recruit's (Slay the Spire's Strike against a
common attack); the Chopper's is banded against the Fighter, the Power recruit of its role.

### The Serjeant (decisions 11 to 17)

| | Value |
|---|---|
| Stats | HP 40, MGT 5, SPD 6, DEF 5, RES 4, MOV 3, CON 13; Stance 3; the Drengr's growths 85/55/40/35/15 |
| Weapon | Lance only; the Simple Lance (Balance) |
| Trait | "Before Combat: gain Block equal to its level" (the user's); built as +armor equal to its level each exchange, since Block granted at Before Combat becomes armor (P19 question 16; content says "+armor", P19 questions 27 and 31). Draft text: "Before Combat: +armor equal to this unit's level" |
| Commander Heirloom | **Parade-Ground Lungs** (draft name): "After Combat: if Your Unit has 0 Stance, it gains 1 Stance", for every unit its owner controls |
| Whole pack, steps 1 / 2 / 3 | dead 0 / 0 / 4% (0 / 0 / 0% with its heirloom); the Drengr's 2 / 8 / 30% |
| HP lost per whole-pack phase | 14.6 / 16.2 / 17.8 (the Drengr's 20.8 / 27.4 / 31.7) |
| Offense | 11.3–13.7 damage, 6% kills; 0.10–0.17 counter kills per phase: a stable front-liner, not a map-clearer |

Parade-Ground Lungs, measured on every unit type as if in the Serjeant's army: the Hakkapel's
whole-pack deaths 4 / 32 / 73 → 0 / 19 / 53%; against two attackers at step 3 the Archer, Freewing
and Battle Medic 46 → 30%, the rest of the back line 0 to 4 points lower. It reaches only its
owner's units, so the Berserker's Reckless Abandon is never blunted by it. Iron Heart becomes a
Rare heirloom, open from the start (decision 16).

### Recruits (decisions 2, 5, 6)

- **Superior by role:** a recruit, at its join level and with any prefix it can roll, beats the
  basic of its role on that role's main measure. Strikers against the Militia (Power ones also the
  Chopper) on damage; the Lancer and the tanks against the Levy on whole-pack survival. Every type
  passes once the Lancer's Speed rises (below); the Hakkapel passes with one tile of Charge.
- **No negative prefixes** for Guildhall recruits and the key-combat pick (decision 29 for the
  odds); events keep theirs (decision 33).
- **A key-combat recruit pick:** 1 of 3, beside the item pick and the heirloom (decision 30).

### The Lancer (decisions 21, 22)

Every unit keeps its Simple starting weapon. The Lancer's Speed rises 6 → 8 (CON stays 8): with the
Simple Lance it is Attack Speed 4 and a whole pack kills it 21% (the Levy 40%), and lighter lances
reward it more (the Ash Spear at Attack Speed 8: 6.7 / 8.3 / 9.8 damage at levels 1 / 3 / 5).
The Freewing keeps its stats (decision 23) and the Hakkapel is unchanged (decision 24).

## Save Impact

- **A new pending offer** in each seat's run (`SeatRun.pending_offers`, next to `"item_pick"` and
  `"key_heirloom"`; `scripts/campaign/seat_run.gd`): its campaign section's version rises with a
  no-op migration, since a section's data shape changed (save-system.md). The build confirms the
  section key.
- **Content ids only otherwise:** the new types and the Serjeant are saved by id like any unit
  (`unit_instance.gd:204`); ids are never checked against the faction on load
  (`seat_run.gd:158-191`), so a run started with the Drengr resumes and plays (its type stays in
  the catalog, decision 31). Iron Heart stays an heirloom id; only its tier changes.

## Work Breakdown

Each step a `feature/SA<n>` off `dev` (decision 27). Names are proposals.

### SA1: Content and the two rules (Lane D, Expected Effort medium) 🔴

- `scripts/content/unit_type_definition.gd`: `@export var is_basic: bool` (decision 28), documented.
- `scripts/campaign/recruit_offer.gd` (`pool` leaves out basics), `run_operations.gd`
  (`upgrade_problem`: "a basic unit is never trained").
- New data: `data/units/militia.tres`, `levy.tres`, `chopper.tres`;
  `data/units/commanders/serjeant.tres` (its trait as an ARMOR modifier equal to its level);
  `data/heirlooms/parade_ground_lungs.tres` (Commander tier).
- Changed data: `data/factions/mercenary.tres` (`commander_ids`: serjeant, iron_viper, berserker);
  the three commanders' `starting_unit_type_ids`; `iron_heart.tres` (tier Rare);
  `data/units/lancer.tres` (SPD 8). The Drengr stays, unlisted (decision 31).
- Tests: `tests/content/commander_cases.gd`, `m1_content_cases.gd` (the faction list and default),
  `tests/campaign/run_state_cases.gd`, `tests/sessions/commander_pick_cases.gd`,
  `tests/ui/menus/commander_select_cases.gd`, `lobby_commander_cases.gd`,
  `tests/net/commander_lobby_cases.gd`, `tests/content/content_rules.gd`,
  `heirloom_content_cases.gd`, `tests/campaign/guildhall_cases.gd`; new cases: a basic is never
  offered nor trained; the armies build; the Serjeant's armor equals its level; the heirloom gives
  1 Stance after an exchange that ends at 0.

### SA2: Recruit odds and the key-combat recruit pick (Lane B, with Lane E for the wire; Expected Effort medium) 🔴

- `scripts/content/unit_prefix_definition.gd`: a recruit roll with no negative tiers (decision 29),
  used by `guildhall_stock.gd:124` and the new pick; `roll()` stays for enemies and events.
- `campaign_run_state.gd` `_reward_seat`: a `"key_recruit"` pending offer on key combats, rolled from
  the seat's REWARD stream (`scripts/sessions/campaign_session.gd:363-372`); a `KeyRecruitCommand`
  (wire type `"key_recruit"`) beside `KeyHeirloomCommand`, in `HostFill.NOTHING_TO_FILL`
  (`scripts/net/host_fill.gd:49-50`); the hand-over when the army is full; the save version (Save
  Impact); `PROTOCOL_REVISION` +1 (a new command).
- Tests: `tests/content/pool_cases.gd:216-261` (the recruit odds), reward and command cases, solo
  and co-op (each seat its own pick), resume with a pick pending.

### SA3: Screens (Lane A, Expected Effort medium) 🟡

The key-combat recruit pick on the rewards screen (recruit cards as at the Guildhall, skip, the
hand-over); the commander select listing the Serjeant first (its portrait falls back to the map
sprite until the user's art, `ui/run_setup/commander_detail.gd:123-131`); Train showing basics as
not trainable; "No trait" (decision 32). Each element its own `.tscn`; keyboard and controller from
the start.

### SA4: Docs (Lane F, Expected Effort small) 🟢

game-vision.md (commanders table, starting armies, key-combat rewards, recruits' prefixes, a
decision-log row), unit-roster.md (basics, the Serjeant, the Lancer's Speed, prefix odds),
heirlooms.md (Parade-Ground Lungs, Iron Heart as a Rare), meta-progression.md (starter core),
world.md (the Serjeant).

```
P23 approved ──> SA1 content ──> SA2 picks and odds ──> SA3 screens ──> playtest
                 SA4 docs (beside)
```

## Breaking Changes

| Change | Kind | Current | Proposed | Status | Places to check | Risk |
|--------|------|---------|----------|--------|-----------------|------|
| `UnitTypeDefinition.is_basic` | New `@export` | — | default `false` | Proposed (SA1) | `recruit_offer.gd`, `run_operations.gd`, the three basics | 🟡 |
| The faction's commanders | Content | drengr, iron_viper, berserker | serjeant, iron_viper, berserker | Proposed (SA1) | commander select, lobby, the commander and M1 cases | 🟡 |
| Iron Heart | Content | Commander tier | Rare tier, open | Proposed (SA1) | `heirloom_draw.gd` candidates, heirloom cases | 🟢 |
| Recruit prefix odds | Rule constant | full odds | no negative tiers | Proposed (SA2) | `guildhall_stock.gd`, `pool_cases.gd` | 🟡 |
| `"key_recruit"` pending offer and command | Save and network | — | new | Proposed (SA2) | `seat_run.gd`, `net_relay.gd`, `host_fill.gd`, `PROTOCOL_REVISION` | 🔴 |
| Lancer SPD | Content | 6 | 8 | Proposed (SA1) | roster cases, unit-roster.md | 🟢 |

## Verification

- A full `sh bandit-bash/tools/run_tests.sh` passes after each step.
- The new cases above; a run starts with each army; a saved Drengr run resumes.
- With P21's CR9 built, the simulator re-measures: each basic meets its step-1 bar; every recruit
  beats the basic of its role at levels 1, 3 and 5; the three armies' battles.
- The user's playtest.

## Rollback

SA1's data and flag revert together (the Drengr is still in the catalog, so listing it again
restores today's armies). SA2's recruit roll reverts to `roll()`; a save with a pending
`"key_recruit"` offer needs the migration kept. SA3 and SA4 revert with them.
