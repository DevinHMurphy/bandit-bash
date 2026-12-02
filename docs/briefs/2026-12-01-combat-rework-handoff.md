# Hand-off: the combat rework (profiles and defense)

For the orchestrator session: what was decided in the ideation thread on December 1, 2026, where
it is recorded, and a proposed breakdown into a plan and build steps. Nothing here is built yet.

**Branch:** `combat_rework`, made from `dev` at c77f0b5d, holds the design-doc commit. It mirrors
the retired `map_gameplay_rework` pattern; how build steps use it is engineering question E8.

## Read first

1. [design/profiles-and-defense.md](../design/profiles-and-defense.md): the full model, the
   reasoning, the numbers, the content changes, and what is open.
2. [design/game-vision.md](../design/game-vision.md): **Combat** (exchange, attacks per turn, Hit,
   damage stages, armor, Block, Stance and Exposure, weapon profiles, status effects), the
   **Simple weapon** table, **Open and unfinished**, and the December 1 decision-log rows (five
   October 15 rows moved to Superseded).
3. The system docs changed with it: [unit-roster.md](../design/unit-roster.md),
   [enemy-roster.md](../design/enemy-roster.md), [items.md](../design/items.md),
   [weapons.md](../design/weapons.md), [heirlooms.md](../design/heirlooms.md),
   [keywords.md](../design/keywords.md), [effect-triggers.md](../design/effect-triggers.md),
   [effect-text.md](../design/effect-text.md) (a note only; it is a dump of today's game text),
   [map-objects.md](../design/map-objects.md), [meta-progression.md](../design/meta-progression.md),
   [ui-style.md](../design/ui-style.md).

## What was decided

All by the user, December 1, 2026.

| # | Decision |
|---|----------|
| D1 | **The Weapon Profile Triangle is retired:** no Advantage, Disadvantage or Standoff, no ±15 Hit, no ¼-weapon-damage bonus. Hit is weapon Hit + effects − avoid |
| D2 | **Parry is retired:** a turn makes AtkX attacks |
| D3 | **Profile rules:** Power **Smash** (Block and armor count half against its hits: absorb at most half their value, rounded down, spending 2 per point absorbed); Nimble **Slip** (its hit costs the target 1 Stance even when it doesn't reach HP, once per exchange); Balance **Steadfast** (loses at most 1 Stance per exchange); None no rule. The rule follows the weapon in hand; enemies too |
| D4 | **Armor:** DEF and RES leave the Mitigation stage. At Before Combat both units gain armor for the incoming damage type (DEF Physical, RES Magic, ½ each Split rounded half up, 0 Pure), plus the tile's DEF/RES bonus and "+armor" effects. Armor absorbs first and is lost when the exchange ends |
| D5 | **Damage stages:** Attack → Mitigation (effects only; Pure skips) → Critical → Multipliers → Floor → Armor → Block → HP → After hit |
| D6 | **Stance falls by 1 only when a hit's damage reaches HP.** Stance-loss effects (Slip, Breaker, Curse, Shatter) apply regardless |
| D7 | **Stance floor 2** for every player unit type; the Berserker keeps 1. Enemy classes keep their Stance, 1 included (user, December 1, 2026, at the plan) |
| D8 | **Off-balance:** an Exposed unit can't counterattack (its defender turns, bonus turns included, are skipped from the moment it is Exposed). The Berserker counters while Exposed, with +1 AtkX |
| D9 | **Crits** multiply the full attack before armor and Block: ×2 for every weapon, ×3 for daggers, set by weapon type; effects may change it (Loaded Die ×1.5). One-shot crits accepted; no safety net |
| D10 | **Anything gained at Before Combat lasts only for that exchange** (Block granted there is armor). Guardrail: nothing makes a unit stronger beyond the exchange for being attacked and not hit |
| D11 | **Terrain:** no tile heals; the DEF/RES bonus is an armor bonus; Camp, Fort, Castle Gate and Throne get a bigger armor bonus (values open) |
| D12 | **Magic:** RES feeds armor against magic; Block absorbs magic |
| D13 | **Content:** Professional "After Combat, if the target was Exposed: gain 3 Block" (5 for +); Bulwark "Smash doesn't halve this unit's armor or Block" (+1 Stance for Bulwark+); Breaker and Breaker's Maul lose "extra"; Iron Viper's Exposed hits ignore armor and Block; Eye Shield and the Stone Golem's Fortify give Steadfast; Shield Up and the shields' Before Combat Block become armor; Jester Mask and Kukri crits ignore armor and Block; Loaded Die +30 crit, crits ×1.5; Tactician's Manual retired (starting pool of 6) |
| D14 | **HP unchanged** for the first playtest |
| D15 | **Status-ready rules** (recorded earlier the same day): every rule a status may change is a combat value or permission: armor, the Stance a refresh restores (at least 1), the Block a refresh keeps, the Stance-loss cap, counter permissions, profile rules as grantable flags. Damage over time hits Block first. The crit gate is absolute |
| D16 | **Order:** a rules prototype and a playtest on the existing content before the content rework |

**Held for the playtest:** Power's miss drawback ("Missed: this unit loses 1 Stance"); the HP
target "a full-HP front-liner survives one bad swarm" (the Sellsword, Fighter and Lancer fail it).

**Design items open** (the user's; each blocks only the step named):

| Item | Blocks |
|------|--------|
| Armor bonus values for Camp, Fort, Castle Gate and Throne | CR4's terrain data (keep today's DEF/RES until answered) |
| Viper Clan Training's new effect (idea: "While Your Unit is at full Stance: +10 Avoid") | CR2's Iron Viper change |
| The starting-heirloom slot Tactician's Manual left: stay at 6 or design a 7th | Nothing (6 works) |
| Mandate's crit chance, now that its ×5 is gone | CR2's weapon data |

## Proposed plan and steps

**Size: Large** (new and removed public members: `WeaponTriangle`, `CombatValue` keys,
permissions, effect flags; the rules contract; a protocol bump). **A plan doc is needed** before
code; the plan's questions should include E1–E8 below. The plan ID is the orchestrator's to assign.

**Sequencing:** the user's standing order holds reworks behind the engine list unless the user
moves one ahead; ask where this goes. Within the rework:

```
Plan ──> CR1 rules core ──┬──> CR2 content data ──┐
                          ├──> CR3 battle UI ─────┼──> CR5 playtest and tuning
                          └──> CR4 terrain + text ┘
```

CR1 alone is the prototype: with CR3's minimum forecast lines it can be playtested on today's
content (D16), and the content steps follow.

### CR1: Rules core (the prototype)

Effort: Large · Risk: 🔴 (rules contract, forecast equals execution, protocol) · Lane: engine/combat

1. **Retire the triangle:** drop the matchup from `EffectContext` and `ExchangeResolver.context`,
   the ±15 from `hit_chance`, the damage term from `DamagePipeline.compute` and
   `CombatForecast`; delete `weapon_triangle.gd`'s math and `triangle_change.gd`. **The `Profile`
   enum needs a new home first:** `WeaponDefinition.profile` is typed `WeaponTriangle.Profile`
   (E4). The matchup condition goes with the Sellsword's Professional (CR2), so keep it until then
   or move Professional's data into CR1.
2. **Retire Parry:** `attacks_per_turn` returns AtkX. Stop reading `CombatValue.Key.PARRY`; retire
   the key in CR2 once no content grants it (E6).
3. **Armor (D4, D5, D12):** per-exchange armor for each side from the incoming damage type after
   overrides, plus the tile bonus and armor modifiers; absorbed at a new stage before Block;
   discarded at exchange end; never saved (E1). `DamagePipeline.mitigation` keeps only effect
   modifiers.
4. **Stance (D6):** `DamagePipeline.apply` costs Stance only when HP was reached; extra-loss
   effects still apply. **Slip** (Nimble attacker, a landed hit that didn't reach HP, once per
   exchange) and the **Steadfast** cap (per exchange) need a small per-exchange tracker, shared
   with armor's remaining amount.
5. **Smash (D3):** a Power attacker's hits meet half armor and half Block; a permission lets
   Bulwark refuse it.
6. **Off-balance (D8):** in `ExchangeResolver.resolve`, skip a defender turn when the defender is
   Exposed at its start; a permission (the Berserker's) overrides. `turn_order` still lists the
   turns, so the forecast can show them cancelled.
7. **Crits (D9):** the multiplier's base comes from the weapon type (2, dagger 3) through
   `CombatValue.Key.CRIT_X`; effects may replace it (E3).
8. **Before Combat (D10):** Block granted in the Before Combat window becomes armor (E2).
9. **Status hooks (D15):** values for the refresh's Stance amount (floor 1) and kept Block (default
   0) in the phase runner's refresh, the Stance-loss cap, counter permissions, and Smash, Slip and
   Steadfast as grantable flags. `ModifyThat.Flag.SKIP_BLOCK` widens to armor and Block (Iron
   Viper, Kukri, Jester Mask).
10. **Forecast data:** `CombatForecast` exposes the armor line, Stance after each hit, cancelled
    counters and which rule fired, mirroring execution exactly.
11. **Net and save:** bump `NetContract.PROTOCOL_REVISION` (currently 5 on `dev`; check at merge,
    another lane may bump it). No new saved state; battles saved before the rework resume under
    the new rules (E5).
12. **Tests:** rewrite the triangle and Parry cases; regenerate the golden fact logs
    (`tests/effects/golden_cases.gd`); add cases for: Smash rounding and spending; Slip once per
    exchange and not on misses; Steadfast's cap with multi-hit and bonus turns; Stance kept when
    armor or Block absorbs everything; extra-loss effects on absorbed hits; Off-balance mid-exchange
    (the counter and the bonus turns skipped) and the Berserker's override; armor for each damage
    type, terrain bonus, leftover discarded; crit order (attack × multiplier, then armor); Before
    Combat Block as armor; the forecast matching execution for each; the enemy AI still choosing
    legal, sensible plans (it rates through the forecast, so no AI code change is expected). Re-run
    the forecast benchmark.

### CR2: Content data

Effort: Medium · Risk: 🟡 · Depends on CR1

- **Stance floor (D7):** 2 for `archer`, `thief`, `battle_medic`, `freewing`, `suncaster` and for
  `cutthroat`, the three `goblin_*`, `sapper`, `crossbowman`, `hedge_healer`, `hexer`, `hound`,
  `bloodhound`, `hex_matron`; the Berserker stays 1. Add a content test for the floor.
- **Crit multipliers by type (D9):** weapon `crit_x` values follow the type, or the field goes
  (E3); prefix `crit_x_delta` likewise. Mandate's crit chance waits for the user.
- **Units and enemies (D13):** Professional(+), Bulwark(+), Breaker(+), Reckless Abandon (the
  counter permission), Critical Precision (ignores armor and Block), Shield Up (armor), Fortify
  (Steadfast instead of Parry), Viper Clan Training (waits for the user).
- **Items and heirlooms (D13):** the five shields (+armor), Eye Shield (Steadfast), Jester Mask,
  Kukri, Loaded Die, Breaker's Maul; remove Tactician's Manual from the starting pool, the meta
  starter core list and its tests.
- **Retire `PARRY`** once nothing grants it: remove it from `effect_terms.gd`'s names and the
  compare condition's docs; keep its enum value reserved (E6).

### CR3: Battle UI

Effort: Medium–Large · Risk: 🟡 · Depends on CR1's forecast data. Every UI step follows the UI
prompt rules: each element in its own `.tscn`; keyboard and controller from the start.

- **Forecast panel:** the armor line, Stance after each hit with the Exposed mark, counters marked
  "cancelled if Stance breaks", Smash, Slip and Steadfast tags on the hits they touch, the crit
  line as attack × multiplier − armor.
- **Unit detail:** remove the Parry row (`unit_detail_view_model.gd` `COMBAT_ROWS`); show the
  profile rule with the weapon; show the crit multiplier.
- **Profile marks** (`profile_mark.gd`) and the board key: the rule in the tooltip and key text.
- **Armory compare** (`armory_model.gd`): drop the per-weapon CritX row if the field goes (E3).
- **Terrain info:** armor bonus instead of DEF/RES, no heal line.
- **Exchange feedback:** a readable beat when Off-balance cancels a counter.

### CR4: Terrain and text

Effort: Small–Medium · Risk: 🟡 · Depends on CR1

- **Terrain (D11):** remove terrain healing (`phase_runner.gd` `_heal_on_terrain`, the
  `TERRAIN_HEALING_ALLOWED` registration, the heal fields in `data/terrain/`); the DEF/RES bonus
  feeds armor. Camp, Fort, Castle Gate and Throne keep today's values until the user sets new ones.
- **Text:** the keyword glossary data (`data/keywords/keyword_glossary.tres`: drop Parry; add
  Armor, Smash, Slip, Steadfast; the redrafted entries in keywords.md); re-dump
  [effect-text.md](../design/effect-text.md) with `tools/dump_effect_text.gd`; update
  [content-authoring.md](../design/content-authoring.md) for any weapon field that changed.

### CR5: Playtest and tuning (the user)

Measure: HP lost per combat; whether a full-HP front-liner survives one bad swarm; how often units
are Exposed, Sheltered ones especially; how often Off-balance cancels a counter. Then decide the
held items (Power's miss drawback, the HP target) and tune the first-pass values (the Stance floor,
the crit multipliers, Slip's once per exchange, Smash's half, Shelter's amount). Notes go to the
Inbox in rebalance-and-features.md, as for any playtest.

## Engineering questions for the plan

The orchestrator asks these in the plan's Open Questions (CLAUDE.md §1); recommendations come from
the ideation thread.

| # | Question | Recommendation |
|---|----------|----------------|
| E1 | How is armor held? | An `ARMOR` combat value (so effects and statuses modify it) read at Before Combat, with the remaining amount on a per-exchange tracker that never reaches state or saves |
| E2 | How do Before Combat Block grants become armor? | Content uses "+armor" modifiers (the shields, Shield Up), and the engine refuses or converts Block granted in the Before Combat window, so no later content can bank it |
| E3 | Per-weapon `crit_x` and prefix `crit_x_delta`: keep or remove? | Derive the base from the weapon type and remove both fields, migrating the data; Loaded Die replaces the value through an effect |
| E4 | Where does the `Profile` enum live once `WeaponTriangle` goes? | A small `WeaponProfile` class holding the enum and the rule lookups; a `class_name` change, so grep `.gd`, `.tres` and `.tscn` |
| E5 | Battles saved before the rework: resume under the new rules, or refuse? | Resume: the snapshot format doesn't change; say so in the release notes |
| E6 | `CombatValue.Key.PARRY` (explicitly 3): delete or reserve? | Reserve the number forever, never reuse it, so saved modifiers can't change meaning |
| E7 | The Stance floor: data or a rule clamp? | Data, with a content test that fails any class below 2 except the Berserker |
| E8 | The branch: do build steps branch off `combat_rework` and merge into it (with `dev` merged in after each `dev` merge), for a playtest before it joins `dev`? | Yes, the `map_gameplay_rework` pattern; confirm with the user |

## Code map

Found while scoping (paths under `bandit-bash/`):

- **Triangle:** `scripts/combat/weapon_triangle.gd`, `exchange_resolver.gd`, `damage_pipeline.gd`,
  `combat_forecast.gd`, `combat_state.gd`; `scripts/effects/effect_context.gd`, `sandbox_state.gd`,
  `blocks/values/triangle_change.gd`, `blocks/conditions/while_matchup_condition.gd`,
  `while_state_condition.gd`; `scripts/content/weapon_definition.gd`.
- **Parry:** `scripts/effects/combat_value.gd` (`PARRY = 3`), `effect_terms.gd`,
  `blocks/conditions/while_compare_condition.gd`, `scripts/content/prices.gd`,
  `scripts/combat/exchange_resolver.gd`, `combat_forecast.gd`, `combat_state.gd`;
  `data/units/lance_armor.tres`, `data/enemies/stone_golem.tres`,
  `data/keywords/keyword_glossary.tres`; `ui/battle/unit/unit_detail_view_model.gd`. (The Eye
  Shield's `data/items/equipment/eye_shield.tres` didn't name Parry when scoped; check what it
  grants before giving it Steadfast.)
- **Stance, Block, counters:** `scripts/combat/damage_pipeline.gd` (`apply`: stages 6–8, Stance),
  `exchange_resolver.gd` (`turn_order`, `can_counter`, the turn loop), `phase_runner.gd` (the
  refresh, terrain healing).
- **Crits:** `exchange_resolver.gd` (`CRIT_BASE`), `damage_pipeline.gd` (stage 3),
  `weapon_definition.gd` (`crit_x`), `weapon_prefix_definition.gd` (`crit_x_delta`).
- **Hit flags:** `scripts/effects/blocks/operations/modify_that.gd` (`SKIP_MITIGATION`,
  `SKIP_BLOCK`).
- **Protocol:** `scripts/net/net_contract.gd` (`PROTOCOL_REVISION`).
- **UI using profiles:** `ui/battle/unit/profile_mark.gd`, `unit_token.gd`, `unit_info.gd`,
  `unit_detail_panel.gd`, `detail/detail_gear_row.gd`; `ui/battle/forecast/forecast_view_model.gd`;
  `ui/battle/board/battle_view.gd`, `board_view_model.gd`; `ui/battle/key/board_key*.gd`;
  `ui/campaign/armory_model.gd`.
- **Tests touching the triangle or Parry:** about 30 files across `tests/combat`, `tests/effects`
  (golden logs, harness fakes), `tests/content`, `tests/enemies`, `tests/map`, `tests/net`,
  `tests/sessions`, `tests/ui`, `tests/bench`, plus `tools/captures/336_battle_profile_marks.gd`.

## Plans whose text this supersedes

Record in each plan's decisions or a plan note when its owner next touches it: **P02** combat core
(the triangle, Parry, the damage stages, mitigation, crits), **P01** seeded keys (`PARRY`), **P03**
content (Tactician's Manual, Parry content, `crit_x`), **P05** enemies (Stance values, Shield Up,
Fortify), **P07** and **P15** combat UI (triangle forecast lines, the Parry row; UL11's profile
marks stay).

## Done when

- Every rule D1–D15 runs in the rules code, and the forecast equals execution for each.
- `sh bandit-bash/tools/run_tests.sh` passes, with the new cases above and regenerated golden logs.
- The content, UI and text steps match the design docs; effect-text.md and the glossary data are
  current.
- The user has played the prototype and decided the held items.
