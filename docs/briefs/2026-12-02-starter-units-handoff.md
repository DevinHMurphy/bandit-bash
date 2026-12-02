# Hand-off: P21 done, the starter-units design in progress (December 2, 2026)

Context for the session after compaction. Not committed; written for the next session, not for
the team. Model scripts: `docs/briefs/starter-units-model/` here (copies of the session
scratchpad, which a reboot may clear).

## Latest (read first)

- **P23 approved and committed** (`60b43b61` and a follow-up on `feature/P21`, not merged or
  pushed): `docs/plans/2026-12-02-starting-armies.md`, `docs/plans/decisions/P23-starting-armies.md`
  (decisions 1–33, all answered as recommended). **`combat_rework` has joined `dev`** (`18bfdd0f`),
  so P21's and P23's steps build on `dev`; the user prioritizes P23 once planning is complete. P22 is the approved default-weapon plan (RF-080) on
  `dev`, so this plan took P23 (the orchestrator may renumber).
- Code facts gathered for it (December 2): no unit-type flag keeps a type out of recruiting or
  Train (both read `is_commander` only: `recruit_offer.gd:132-141`, `run_operations.gd:276`);
  prefix odds are code constants (`unit_prefix_definition.gd:31,35`; `roll_elite` keeps positive
  tiers); the faction's first commander id is the default pick (`faction_definition.gd:42-43`);
  key-combat rewards are built in `campaign_run_state.gd:628-708` as per-seat pending offers
  resolved by commands over the generic campaign RPCs (a new command means a protocol bump); saved
  ids are never checked against the faction on load (a Drengr run resumes if `drengr.tres` stays);
  the meta starter core exists only in meta-progression.md.
- After approval: commit P23 on `feature/P21` (or as the orchestrator directs), then the user plans
  two sessions on their own branches: enemy packs (easy, normal, elite, boss, factoring army depth)
  and weapon categories and rarities (see Seeds below). CR9 (P21's simulator) is still unbuilt.

## Where things stand

- **P21 is done and committed:** `773ebb6e` on `feature/P21` in `../Bandit_Bash-P21`, branched
  from `combat_rework` at `ce910622`. Plan `docs/plans/2026-12-02-combat-tuning.md` (Approved) and
  `docs/plans/decisions/P21-combat-tuning.md` (rows 1–20). Not merged, not pushed. The P21 report
  (report-template.md form) went to the user as the session's handoff to the orchestrator.
- **Decision 18 (P21):** CR9, the combat simulator on the real engine, is to be built in this
  session after the starter-units design. Not started.
- **Now:** the starter-units design thread (not P21). Decisions below live only in this file and
  the conversation; they become a new plan doc when the user says (it is Large by CLAUDE.md §2: new
  unit types, a commander swap, reward and prefix rule changes). It builds on P21's values, so it
  lives on `combat_rework` after P21.
- **Next, in order:** (1) the Lancer question (B3); (2) the open items below; (3) write the
  starter-units plan and its decisions file; (4) CR9.

## User principles (saved to memory)

- `combat-balance-principle`: commanders strong and survive several maps; enemies threaten but a
  mistake costs HP, not a unit; healing is sparse (judge durability with almost none); judge every
  unit by its gameplay role; the soft triangle favorable, not deterministic; back every proposal
  with data.
- `enemy-packages-direction`: enemy level scaling with the player goes away for good, replaced by
  packages with exact hand-set stat spreads ("much more control"); its own plan. P21 sizes the
  player side at step 1 only.
- `con-weight-identity`: CON against weapon and equipment weight is unit flavor; keep weapon
  restrictions; a slowed unit looks for lighter gear (the Lancer's Ash Spear); flag a unit with no
  lighter option (the Freewing: no sword under weight 8, CON 5).

## The model (how every number was made)

- `sim.py`: exact enumeration of one exchange (2RN, armor pool, Block, Smash, Slip, Steadfast,
  Off-balance, bonus turns, crits ×2 / daggers ×3) plus traits: Vanguard, Critical Precision,
  Opportunist, Backstab, Bedrock, Shield Up, Curse, Volley, Overwhelm, Professional, Reckless,
  Steady Aim, Breaker (first landed hit +1 Stance), `rally` (Stance 0 → 1 between exchanges),
  `level_armor` (+armor = level each exchange). Not modelled: Pack, Flank, Cleave, Trample, songs,
  Momentum, Flow, Charge, Phalanx, Skirmisher, Radiance, Triage, terrain, positions.
- **Checked against the engine** (`engine_check.gd`, 2,000 seeded runs per case through
  `ExchangeResolver.resolve` on `tests/combat/combat_world.gd`): all five cases match within
  sampling error; `levers.py` asserts them on import. Run the engine check with the console
  build, verify mode off (verify on made 100,000 worlds take over 10 minutes).
- `roster.py` (all units, enemies, packs as data), `levers.py` (World, role scorecard, yardsticks),
  `ranged.py` (capped packs `cap2`, Q14 HP `PQ`), `combos.py` (P21 final roster `P`, world `W`),
  `basics.py` (survival and offense measures), `battle.py` + `battles_run.py` (abstract battles:
  no map, everyone reaches everyone, ruthless targeting, Hedge Healer heals 13 ×3, Battle Medic
  gives 7 Block). Run: `python -I <script> <folder>` from the folder.
- **Measures:** one mistake = P(dead) when the first 2 attackers / the whole pack (setup order,
  healers out) attack a full-HP unit in one enemy phase, averaged over the 12 standard packs
  (capped); commander budget = HP ÷ 9 combats per enemy attack cost (+9 Blood Mead); offense = mean
  HP dealt by its own attack over the step's standard-pack enemies.

## Role yardsticks (P21 decisions 1–2)

Front-line commanders (now Serjeant, Berserker): whole pack ≤ 10% at step 1. Front line (Sellsword,
Fighter, Hakkapel, Lancer, Brawler) and tanks (Lance Armor, Ward): 2 attackers ≤ 10%, whole pack ≤
50%. Back line (Archer, Mage, Shaman, Suncaster, Freewing), finishers (Iron Viper, Thief), support
(Battle Medic): 2 attackers ≤ 25%. P21's package meets 17/17 at step 1.

## P21 values in force (the baseline for everything below)

Every axe +5 Hit (weights kept); Fighter CON 18, DEF 4, HP 25; Berserker Stance 1, DEF 3, HP 60,
CON 15; Hound and Bloodhound MGT 5, Fangs None; HP: Thief 24, Mage 25, Battle Medic 25, Suncaster
25, Archer 26, Freewing 23, Shaman 22, Sellsword 23, Brawler 30, Lancer 31; ranged cap 1 per basic
pack, 2 per hard or key pack (Shield and Bolt, Hex and Knife step 3, Stone Golem escort step 3).

## Starter-units decisions so far (user, December 2, 2026)

| ID | Decision |
|----|----------|
| S1 | Each starting army: the commander, 1 partner (a real unit type that complements the commander, never its own role), 2 shared basic units (Slay the Spire's Strike and Defend) |
| S2 | "Every recruit is superior": a recruit at its join level, any prefix it can roll, beats the basic of its role on that role's main measure |
| S3 | A basic meets the step-1 bar of its role, has no trait, low growths, and can't be trained (no upgrade) |
| S4 | Basics appear only in starting armies, never as recruits |
| S5 | Key combats add a 1-of-3 recruit pick to their rewards (today a typical path has one Guildhall: 1–3 replacements a run) |
| S6 | Recruits roll no prefix or a positive one; negative prefixes stay for event and curse trades and ladder enemies (a Frail recruit missed the yardsticks) |
| S7 | Weight penalties stay as flavor (see memory); flag missing light options |
| P1 | Partners: Iron Viper + Brawler (sets up 74% kills); Berserker + Archer (kills the range-2 threats it can't counter: Hexer 100%, Raider 100%; its HP lost in ranged packs 24 → 10); Serjeant + Fighter (finishes 44% of foes that attacked a lance commander) |
| P2 | The two basics: Striker on the Simple Sword, Guard on the Simple Lance |
| P3 | No healer in any starting army; the Battle Medic is recruit-only |
| D1–D2 | The Balance commander is lance only, starting with the Simple Lance |
| N1 | A new commander replaces the Drengr in the MVP (keep the Drengr's data aside) |
| Name | **Serjeant** (the medieval sergeant-at-arms; a fallen kingdom's drill sergeant now drilling bandits). The user makes its art |
| Serjeant | Lance (Balance), HP 40, MGT 5, SPD 6, DEF 5, RES 4, MOV 3, CON 13, Stance 3, growths as the Drengr's (85/55/40/35/15). Trait: "Before Combat: gain Block equal to its level" (becomes armor for the exchange, P19 question 16; draft text "Before Combat: +armor equal to this unit's level", N7) |
| N2/N8 | Commander Heirloom: "After Combat: if Your Unit has 0 Stance, it gains 1 Stance", army-wide like every Commander Heirloom; draft name **Parade-Ground Lungs** |
| N4/N9 | Iron Heart leaves the commander and becomes a Rare heirloom, open from the start |
| N5 | The Serjeant's partner is the Fighter |
| B1 | **Militia** (Striker): Simple Sword, HP 23, MGT 5, SPD 5, DEF 4, RES 0, CON 10, Stance 2, growths 55/21/17/9/10 (half the Sellsword's), no trait |
| B2 | **Levy** (Guard): Simple Lance, HP 22, MGT 2, SPD 3, DEF 5, RES 0, CON 12, Stance 2, growths 35/12/14/22/5 (half the Ward's), no trait |

| Chopper | The third basic (user: "Axe basic yes, call it chopper"): Simple Axe (Hit 70), HP 23, MGT 2, SPD 3, DEF 4, RES 0, CON 15, Stance 2, growths 42/27/17/16/7 (half the Fighter's), no trait. Offense 8.7 (the Fighter 12.1), 6.6 against armored foes (the Militia 0.9): the armor-breaking basic |
| Simple weapons | Every unit, recruits and starters, starts with its type's Simple weapon (user: simpler for the player). This was already the rule (unit-roster.md, Starting weapons); it withdraws the idea of starting the Lancer with the Javelin |

Names Militia and Levy are placeholders (B4 open). "Yes to all" (user) was read as covering N7,
N8, N9 and P2; confirm if it matters.

## Generic unit review (December 2, after the Chopper)

Every type with its Simple weapon, no prefix, average growths, levels 1/3/5 (`review2.py`). All
meet their step-1 bar. The "every recruit is superior" test (S2) against the basic of its role:
strikers on damage against the Militia (Power units also against the Chopper), the Lancer and the
tanks on whole-pack survival against the Levy; the back line, finishers and support have no basic
of their role.

- Basics at levels 1/3/5 (offense, 2 attackers, whole pack): Militia 7.2 9% 45% / 6.7 28% 71% /
  5.3 28% 92%; Levy 4.9 6% 40% / 4.8 24% 70% / 4.4 31% 92%; Chopper 8.7 9% 45% / 8.6 28% 77% /
  9.1 46% 94%.
- Pass: Sellsword (9.5), Fighter (12.1), Brawler (13.4), Lance Armor (26%), Ward (32%).
- **Lancer fails at level 1** (whole pack 46% against the Levy's 40%; Attack Speed 2, CON 8 with
  the 12-weight lance). Fixes measured: CON 10 → Attack Speed 4, 21% (recommended, R1; keeps a −2
  with the Simple Lance, so the light-lance hunt stays); CON 12 → 21% and offense 8.9; DEF +1 →
  40% (a tie); HP +4 → 34%; SPD +2 → as CON 10.
- **Hakkapel** 6.7 against the Militia's 7.2 only because Charge isn't modelled; Charge +1 gives
  7.6/7.5/7.9 (passes). Recommended no change (R3).
- **Freewing:** meets its bar (22% to 2 attackers) but the roster's lowest damage (4.4; Attack
  Speed 4, CON 5, no sword under weight 8). CON 8 would give 7.0 but breaks the weight-as-flavor
  rule; recommended: leave it, and file an RF entry for a light sword (weight 5 or under) for the
  next item pass (R2).
- **Decided (user):** R1 Lancer **SPD 6 → 8** (the user's idea; CON stays 8): identical with the
  Simple Lance (Attack Speed 4, whole pack 21%), never worse at any weight, and better with light
  lances (Ash Spear Attack Speed 8: damage 6.7/8.3/9.8 against CON 10's 5.6/6.1/7.0; Javelin
  7.0/7.2/8.8 against 6.5/7.1/8.0). R2 Freewing as is, plus an RF entry for a light sword (weight
  5 or under) in the next item pass. R3 Hakkapel unchanged ("in a good spot").
- **Basic pairs per army** (battles, 200 × 12 standard packs; any unit lost at step 1 / step 2):
  Serjeant + Fighter: Militia + Levy 23%/52%, **Militia + Chopper 15%/45%**, Levy + Chopper
  20%/48%. Berserker + Archer: 19%/72%, **14%/61%**, 18%/70%. Iron Viper + Brawler: 20%/54%,
  21%/43%, **Levy + Chopper 16%**/50%. The no-map model undervalues the Levy (it can't hold a
  chokepoint). Recommended (R4, open): Serjeant + Fighter + Militia + Chopper; Berserker + Archer
  + Militia + Chopper; Iron Viper + Brawler + Levy + Chopper (every basic used; the Viper's army
  has no other holder).
- Open: R4, B4 (Militia and Levy as names; recommended yes), then the plan doc, then CR9.

## Numbers behind them

- **Serjeant** (whole pack, steps 1/2/3): dead 0/0/4%, with its heirloom 0/0/0%; HP lost per
  whole-pack phase 14.6/16.2/17.8; one enemy attack costs 5.5/4.0/3.2 HP (0.8/1.1/1.5 attacks per
  map with no heals; the user said to disregard cross-map sustain, N3); own attack 11.3–13.7, 6%
  kills; counter kills 0.10–0.17 (doesn't clear maps). The Drengr was 2/8/30%.
- **Parade-Ground Lungs, army-wide** (whole pack, without → with): Iron Viper 5/19/55 → 0/2/30%;
  Berserker 0/5/20 → 0/0/3%; Hakkapel 4/32/73 → 0/19/53%; back line 2 attackers at step 3 about
  46 → 30%.
- **Militia:** offense 7.2 at level 1 (76% of the Sellsword's 9.5; band 70–80% from Slay the
  Spire's Strike against a common attack), 2 attackers 9%, whole pack 45%; level 3: 6.7 (Sellsword
  9.5), 28%/71%; level 5: 5.3 (10.5), 28%/92%.
- **Levy:** whole pack 40% (Lance Armor 26%, Ward 32%), 2 attackers 6%, offense 4.9; level 3: 70%
  (53%, 54%); level 5: 92% (79%, 61%). RES 0: Hexers are its threat.
- **Fighter vs Berserker** (the identity split): Fighter = player-phase striker carrying heavy
  axes at full speed (CON 18; Headsman's Axe 16.6 dealt, 45% kills at Attack Speed 4), Stance 3,
  counter kills 0.07, whole pack 25/63/81%. Berserker = enemy-phase bruiser: Stance 1, its counter
  kills 56–68% of single melee attackers, whole pack 0/5/20% with 1.2/1.7/1.9 kills; helpless
  against range-2 attackers (hence the Archer partner).

## Open items

- **Axe basic (user asked to scope one, December 2):** proposed HP 23, MGT 2, SPD 3, DEF 4, RES 0,
  CON 15, Simple Axe (Hit 70), growths 42/27/17/16/7 (half the Fighter's), no trait. Offense 8.7
  (70–80% of the Fighter's 12.1; the Sellsword band needed MGT 0), 6.6 against armored foes (the
  Militia 0.9), 2 attackers 9%, whole pack 45%. Needs: the user's yes, a name, and which 2 of the 3
  basics each army starts with.
- **B3, the Lancer:** with its Simple Lance (Attack Speed 2) a fresh Lancer recruit only matches
  the Militia on survival (8%/46% vs 9%/45%) and deals less (5.8 vs 7.2). With the Ash Spear
  (Attack Speed 6) 9%/23%, offense 5.6; with the Javelin (5) 6%/21%, 5.3. Recommended: start it
  with the Javelin. The user said "before we do lancer" the basics' competitiveness: answered below.
- **B4:** names for the basics.
- **Hakkapel:** offense 6.7 is under the Militia's 7.2 only because Charge isn't modelled; it
  survives far better (0%/4%).
- **The Freewing's** missing light sword (S7 flag).
- **The plan doc** for all of the above; then CR9.

## Unit sheet: every value after P21 and P23 (the input for the next sessions)

Stats HP/MGT/SPD/DEF/RES/MOV/CON, Stance, weapon (all Simple; P22 makes an empty slot mean it),
trait, growths HP/MGT/SPD/DEF/RES. Bold = changed by P21 or P23.

| Unit | Role | Stats | Stance | Weapon (profile) | Trait | Growths |
|------|------|-------|--------|------------------|-------|---------|
| Serjeant (commander, replaces the Drengr) | Front-line commander | 40/5/6/**5/4**/3/13 | 3 | Simple Lance (Balance) | **Before Combat: +armor = level**; heirloom **Parade-Ground Lungs** | 85/55/40/35/15 |
| Berserker (commander) | Front-line commander | **60**/7/4/**3**/5/3/**15** | 1 | Simple Axe (Power) | Reckless Abandon; heirloom Blood Mead | 90/50/20/25/20 |
| Iron Viper (commander) | Finisher | 40/5/7/4/1/3/11 | 2 | Simple Dagger (Nimble) | Critical Precision; heirloom Viper Clan Training | 110/42/34/18/20 |
| Sellsword | Front line | **23**/5/7/4/1/3/11 | 2 | Simple Sword (Nimble) | Professional | 110/42/34/18/20 |
| Fighter | Front line | **25**/6/4/**4**/2/3/**18** | 3 | Simple Axe (Power) | Momentum | 85/55/35/32/15 |
| Hakkapel | Front line | 36/4/5/4/0/4/10 | 2 | Simple Lance (Balance) | Charge | 70/30/40/20/12 |
| Lancer | Front line | **31**/3/**8**/3/2/3/8 | 2 | Simple Lance (Balance) | Phalanx | 85/42/55/15/17 |
| Brawler | Front line | **30**/6/4/1/3/3/7 | 2 | Simple Gauntlets (None) | Breaker | 65/50/22/22/15 |
| Lance Armor | Tank | 23/7/2/7/1/2/14 | 3 | Simple Lance (Balance) | Bulwark | 75/47/15/48/20 |
| Ward | Tank | 25/2/2/7/1/2/14 | 3 | Simple Lance (Balance) | Shield Bash | 70/25/28/45/10 |
| Thief | Finisher | **24**/3/9/2/1/4/6 | 2 | Simple Dagger (Nimble) | Opportunist | 65/30/65/25/20 |
| Archer | Back line | **26**/5/8/0/0/3/6 | 2 | Simple Bow (None, range 2) | Volley | 55/38/58/8/17 |
| Mage | Back line | **25**/3/7/1/3/3/5 | 2 | Simple Anima (Balance, magic, 1–2) | Flow | 55/45/45/8/30 |
| Shaman | Back line | **22**/8/3/3/4/3/12 | 2 | Simple Dark (Power, magic, 1–2) | Overwhelm | 75/65/22/18/30 |
| Suncaster | Back line | **25**/1/7/1/4/3/6 | 2 | Simple Holy (Nimble, magic, 1–2) | Radiance | 55/37/55/10/35 |
| Freewing | Back line | **23**/3/7/2/2/4/5 | 2 | Simple Sword (Nimble) | Skirmisher | 60/40/48/9/27 |
| Battle Medic | Support | **25**/4/5/1/1/4/7 | 2 | Shelter (staff) | Triage | 65/35/35/18/18 |
| **Militia** (basic) | Front line | 23/5/5/4/0/3/10 | 2 | Simple Sword (Nimble) | none; can't be trained | 55/21/17/9/10 |
| **Levy** (basic) | Tank | 22/2/3/5/0/3/12 | 2 | Simple Lance (Balance) | none; can't be trained | 35/12/14/22/5 |
| **Chopper** (basic) | Front line | 23/2/3/4/0/3/15 | 2 | Simple Axe (Power) | none; can't be trained | 42/27/17/16/7 |

Starting armies (P23 row 25): Serjeant + Fighter + Militia + Chopper; Berserker + Archer +
Militia + Chopper; Iron Viper + Brawler + Levy + Chopper. Weapon changes in force: every axe +5
Hit (Simple Axe 70); Fangs None. Enemies: Hound and Bloodhound MGT 5; the rest as
`data/enemies/`; packs capped (P21 change 7). MOV by movement type (Default 3, Mobile and Mounted
4, Heavy 2).

## Seeds for the next two sessions (user, December 2, 2026)

The user plans two separate sessions, each on its own branch, after compaction:

1. **Enemy packs: easy, normal and elite combats and the boss, factoring the army's depth.** The
   memory `enemy-packages-direction` holds the direction (level scaling goes; packages with exact
   stat spreads). Inputs from here: the role yardsticks; the one-mistake and commander-budget
   measures; P21's after-table, where steps 2 and 3 still fail for the front line against a whole
   pack (Sellsword 70% / 91%, Fighter 63% / 81%, Lancer 63% / 87%, Brawler 80% / 94%); the
   battles above (basic armies lose a unit in 43–61% of step-2 battles: the curve that makes the
   key-combat recruit pick matter); "army depth" = how many of the 4 are still basics at each step
   (S5's recruit pace: about one replacement per key combat plus the Guildhall). The ranged
   findings: per attack the Hexer deals 13.1 and takes 0.9 back, the Raider 7.4 / 1.8, the
   Crossbowman 9.0 / 2.7, the Cutthroat 4.0 / 2.1 (range-2 attackers trade without counters;
   melee enemies trade about even); the Hexer's Curse plus the Cutthroats' ×3 crits kill the back
   line 82% in Hex and Knife whatever the Hexer's damage. The battle model (`battle.py`) has no map:
   it suits pack-level comparisons, not placement.
2. **Weapon categories and rarities** (the user: the Tomahawk and the Dark Sword seem insanely
   overtuned and may need re-categorizing and retuning). Known so far, not yet measured per
   weapon: **range-2 weapons trade without melee counters** (the trade table above), and both
   suspects reach 2 (the Tomahawk: axe, 15 damage, range 1–2, weight 19, Hit 70 after P21, crit 5;
   the Dark Sword: sword, 12 **magic** damage, range 1–2, weight 15, Power, with effects); Smash
   makes Power weapons strong against armor and Block; CON against weight is intentional flavor
   (memory `con-weight-identity`); open asks from here: a light sword (weight 5 or under) for the
   Freewing (P23 row 23), light lances already exist (Ash Spear 8, Javelin 9). P22 (default
   weapon, approved) makes the Simple weapon a non-item default. Measure each weapon with the
   model's offense and trade measures against the role yardsticks, per rarity tier.

## Battles: do the basics compete? (abstract, `battles_run.py`, 200 battles × 12 standard packs)

| Army | Step 1: win, rounds, any unit lost | Step 2 (level 3): win, any unit lost |
|------|------------------------------------|--------------------------------------|
| Serjeant + Fighter + Militia + Levy | 100%, 2.4, 22% (Militia 14%, Levy 5%) | 100%, 52% (Militia 37%, Levy 11%) |
| Berserker + Archer + Militia + Levy | 100%, 2.2, 20% (Archer 18%, Militia 2%) | 98%, 73% (Archer 55%, Militia 30%) |
| Iron Viper + Brawler + Militia + Levy | 100%, 2.5, 20% (Brawler 11%, Militia 10%) | 96%, 54% (Brawler 35%, Militia 32%) |
| Same armies with a Sellsword and a Lance Armor instead | 100%, 2.0–2.3, 9–28% | 100%, 30–51% |
| Today's armies (P21 values) | 100%, 2.2–2.9, 17–22% | 92–99%, 52–68% |

Reading: the basics hold the first combats (step 1) about as well as today's armies; from step 2
they are what gets lost (the Militia most), which is when S5's first key-combat recruit pick
arrives (floor 6). Caveat: no map, so focus fire is free and positioning can't save anyone; unit
losses are a pessimistic bound.
