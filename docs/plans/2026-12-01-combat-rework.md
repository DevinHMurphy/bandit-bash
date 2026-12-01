# Plan: Combat rework (profiles and defense)
**Date:** December 1, 2026
**Status:** Approved (user, December 1, 2026; P19; decisions in
[P19-combat-rework.md](decisions/P19-combat-rework.md))

## Problem

Combat today runs on the Weapon Profile Triangle, Parry, DEF/RES as flat mitigation, Stance lost on
any hit that deals damage to Block or HP, and per-weapon crit multipliers. The user's ideation
thread (December 1, 2026; [the hand-off](../briefs/2026-12-01-combat-rework-handoff.md)) replaces
all of it with profile rules, per-exchange armor, Stance that only falls when HP is reached, and
Off-balance. The code still does the old thing:

- **Triangle:** `ExchangeResolver.hit_chance` adds `WeaponTriangle.hit_change(ctx.matchup)`
  (`scripts/combat/exchange_resolver.gd:195`), the matchup is set per exchange (`:279`), and
  `DamagePipeline.compute` adds `WeaponTriangle.damage_change` (`scripts/combat/damage_pipeline.gd:47`);
  the ±15 and ¼ live in `scripts/combat/weapon_triangle.gd:38`, `:41`. `WeaponDefinition.profile`
  is typed `WeaponTriangle.Profile` (`weapon_triangle.gd:25`).
- **Parry:** `attacks_per_turn` subtracts the target's `CombatValue.Key.PARRY`
  (`exchange_resolver.gd:178`, `:187`).
- **Mitigation:** DEF/RES are subtracted at the Mitigation stage (`damage_pipeline.gd:84`).
- **Stance:** `DamagePipeline.apply` costs `STANCE_LOSS` whenever damage lands
  (`damage_pipeline.gd:32`, `:149`), Block included.
- **Crits:** `CRIT_BASE` 25 (`exchange_resolver.gd:37`) and a per-weapon `crit_x`
  (`scripts/content/weapon_definition.gd:64`, prefix `crit_x_delta` at
  `weapon_prefix_definition.gd:52`).
- **Counters:** an Exposed defender still counters (`exchange_resolver.gd:125`, `can_counter`).
- **Terrain:** tiles heal (`scripts/combat/phase_runner.gd:297`, `:413`).
- **Stance values:** five player unit types have 1 (`archer`, `thief`, `battle_medic`,
  `freewing`, `suncaster` in `data/units/`); the Berserker has 1 by design.

## Open Questions

Design items the user owns; each blocks only the step named. Until answered, the step keeps
today's value.

| # | Question | Options | Recommendation | Answer |
|---|----------|---------|----------------|--------|
| 11 | Armor bonus for Camp, Fort, Castle Gate and Throne, now that no tile heals | Today's DEF/RES / higher values | Keep today's DEF/RES for the prototype; set values after the playtest | — (blocks only CR4's terrain values) |
| 12 | Viper Clan Training's new effect (Exposed foes rarely counter now) | e.g. "While Your Unit is at full Stance: +10 Avoid" / another | Decide before CR2; the Iron Viper keeps today's heirloom until then | **Answered** (user, December 1, 2026): "While Your Unit is at full Stance: +10 Avoid" (decisions row 12) |
| 13 | The starting-heirloom slot Tactician's Manual leaves | Stay at 6 / design a 7th | Stay at 6 for the prototype | — (blocks nothing) |
| 14 | Mandate's crit chance, now that its ×5 is gone | Keep 5 / raise | Decide before CR2 | **Answered** (user, December 1, 2026): keep it; tune at the playtest (decisions row 14) |

## Scope

**In scope:** decisions D1–D16 of the hand-off as amended at this plan (D7: player units only):
the rules core (CR1), the content data (CR2), the battle UI (CR3), terrain and text (CR4), and the
user's playtest (CR5), all on the `combat_rework` branch until the playtest approves it.

**Out of scope:** HP changes (D14, held for the playtest); Power's miss drawback (held); status
effects themselves (only the hooks, D15); new content beyond D13; the four open items above.

## Design Basis

- [profiles-and-defense.md](../design/profiles-and-defense.md): the whole model, numbers and open
  items (this branch's version).
- [game-vision.md](../design/game-vision.md), Combat (exchange, attacks per turn, Hit, damage stages,
  armor, Block, Stance and Exposure, weapon profiles, status effects), the Simple weapon table,
  Open and unfinished, and the December 1, 2026 decision-log rows (five October 15 rows superseded).
- The system docs changed with it on this branch: unit-roster, enemy-roster, items, weapons,
  heirlooms, keywords, effect-triggers, map-objects, meta-progression, ui-style.
- **Amended at this plan (user, December 1, 2026):** the Stance floor of 2 is for player unit types
  only; enemy classes keep their Stance, 1 included. The vision, profiles-and-defense.md,
  enemy-roster.md and the hand-off's D7 are updated to match.

## Legacy Behavior (ports from Godot_FE only)

Not a port: a redesign of bandit-bash's own rules. Godot_FE's weapon triangle and flat mitigation
were the basis of what this replaces.

## Approach

**Branch (E8, user):** the `map_gameplay_rework` pattern. Every CR step branches off
`combat_rework` as `feature/CR<n>` and merges into it through `../Bandit_Bash-combat-rework`;
`dev` is merged into `combat_rework` after every `dev` merge. The user playtests the branch, then
it joins `dev` in one merge (or is cut). Records stay on `dev`; this plan and the rework's design
docs live on the branch.

**Order (user):** plan now, build later; then **moved ahead** (user, December 1, 2026): CR1 builds
now, beside BF25, BF26 and BF27, since it lives on `combat_rework` and can't disturb `dev`. CR2 to
CR4 follow CR1's merge.

```
P19 approved ──> CR1 rules core ──┬──> CR2 content data ──┐
                                  ├──> CR3 battle UI ─────┼──> CR5 playtest and tuning
                                  └──> CR4 terrain + text ┘
```

CR1 alone is the prototype: with CR3's minimum forecast lines it can be played on today's content
(D16). CR2, CR3 and CR4 can run side by side once CR1 merges.

**Engineering decisions (user, December 1, 2026; P19 questions 3 to 9):**

- **E1 Armor** is an `ARMOR` combat value, so effects and statuses modify it, read at Before
  Combat; the remaining amount lives on a per-exchange tracker shared with Slip and Steadfast, never
  written to state or saves.
- **E2** Block granted in the Before Combat window becomes armor: content uses "+armor" modifiers
  (the shields, Shield Up), and the engine converts or refuses Block granted there, so no later
  content can bank it.
- **E3** The crit multiplier's base comes from the weapon type (×2, daggers ×3); the per-weapon
  `crit_x` and prefix `crit_x_delta` fields are removed with a data migration; Loaded Die replaces
  the value through an effect (×1.5, daggers included).
- **E4** The `Profile` enum moves to a small `WeaponProfile` class holding it and the rule lookups
  (a `class_name` change: grep `.gd`, `.tres`, `.tscn`).
- **E5** Battles saved before the rework resume under the new rules (the snapshot format doesn't
  change); say so in the release notes.
- **E6** `CombatValue.Key.PARRY` (3) is retired and its number reserved forever.
- **E7** The Stance floor is data: a content test fails any player unit type below 2 except the
  Berserker. Enemy classes have no floor.

**Settled at the write-up (user, December 1, 2026; P19 question 10):** Smash lets armor and Block
absorb at most half their value, rounded down, spending 2 per point absorbed; Split damage's armor
is half of DEF plus RES, rounded half up; the Iron Viper's hits on Exposed foes ignore armor and
Block (playtest watch); Breaker's Maul loses "extra" like Breaker; Loaded Die's ×1.5 applies to
daggers too; Camp, Fort, Castle Gate and Throne keep today's DEF/RES as their armor bonus until
question 11 is answered.

**Rejected:** building on `dev` (every lane and live test would play the prototype at once, with no
way back short of a revert); a rule clamp for the Stance floor (data is visible and tested); keeping
per-weapon `crit_x` (the type sets it, and a field nobody should tune invites drift).

## Save Impact

No new saved state. Armor and the per-exchange tracker live only inside an exchange (E1). Removing
`crit_x` / `crit_x_delta` changes content resources, not saves. A combat file saved before the
rework resumes under the new rules (E5); `combat_state`'s snapshot format is unchanged. Content
changes move the co-op content fingerprint as usual. `PROTOCOL_REVISION` rises (6 on `dev` at this
plan; take the current value plus one at CR1's merge) because the rules contract changes.

## Work Breakdown

Each step is its own `feature/CR<n>` off `combat_rework`, merged back through
`../Bandit_Bash-combat-rework` with a full run. Step details, file lists and cases are in the
hand-off's "Proposed plan and steps" and "Code map"; the differences from it are named here.

### CR1: Rules core, the prototype (Lane D, Expected Effort high) 🔴

The hand-off's CR1 items 1 to 12: retire the triangle (the `Profile` enum moves to `WeaponProfile`
first, E4; the matchup condition stays until Professional changes in CR2), retire Parry (E6),
armor (E1, D4, D5, D12), Stance only on HP (D6) with Slip and Steadfast on the per-exchange
tracker, Smash (D3) with Bulwark's permission, Off-balance (D8) with the Berserker's override and
the cancelled turns still listed for the forecast, crits by type (D9, E3's engine side), Before
Combat Block as armor (D10, E2), the status hooks (D15; `ModifyThat.Flag.SKIP_BLOCK` widens to
armor and Block), the forecast data mirroring execution, `PROTOCOL_REVISION` +1, and the tests:
the triangle and Parry cases rewritten, the golden fact logs regenerated, the new cases listed in
the hand-off, the AI still choosing legal plans, the forecast benchmark re-run.

**Verification:** the forecast equals execution for every rule; the full run passes on the branch.

### CR2: Content data (Lane D, Expected Effort medium) 🟡

The hand-off's CR2, with one change: **the Stance floor applies to player unit types only**:
`archer`, `thief`, `battle_medic`, `freewing` and `suncaster` go from 1 to 2; the Berserker keeps
1; no enemy class changes. The content test fails any player unit type below 2 except the
Berserker. Also: weapon `crit_x` and prefix `crit_x_delta` removed with their data migration (E3);
Professional, Bulwark, Breaker, Reckless Abandon (the counter permission), Critical Precision
(ignores armor and Block), Shield Up and the shields (armor), Fortify and Eye Shield (Steadfast),
Jester Mask, Kukri, Loaded Die, Breaker's Maul; Tactician's Manual out of the starting pool, the
meta starter core and its tests; `PARRY` retired from the names once nothing grants it. Waits on
questions 12 (Viper Clan Training) and 14 (Mandate) for those two items only.

### CR3: Battle UI (Lane A, Expected Effort high) 🟡

The hand-off's CR3: the forecast panel (the armor line, Stance after each hit with the Exposed
mark, counters marked as cancelled if Stance breaks, Smash, Slip and Steadfast tags, the crit line
as attack × multiplier − armor); the unit detail (no Parry row, the profile rule with the weapon,
the crit multiplier); the profile marks' tooltips and the board key; the Armory compare without
CritX (E3); terrain info as an armor bonus with no heal line; an exchange-feedback beat when
Off-balance cancels a counter. Every element its own `.tscn`; keyboard and controller from the
start. A minimum of the forecast lines can come with CR1 if the prototype needs them to be read.

### CR4: Terrain and text (Lane C, Expected Effort medium) 🟡

The hand-off's CR4: no terrain healing (`phase_runner.gd`'s `_heal_on_terrain`, its permission,
the heal fields in `data/terrain/`); the DEF/RES bonus feeds armor; the four strong tiles keep
today's values until question 11. The keyword glossary data (Parry out; Armor, Smash, Slip,
Steadfast in), `effect-text.md` regenerated with `tools/dump_effect_text.gd`, content-authoring.md
for the removed weapon fields.

### CR5: Playtest and tuning (the user)

On the branch with CR1 to CR4 merged. Measure HP lost per combat, whether a full-HP front-liner
survives one bad swarm, how often units are Exposed (Sheltered ones especially), how often
Off-balance cancels a counter. Then decide the held items (Power's miss drawback, the HP target),
tune the first-pass values (the Stance floor, the crit multipliers, Slip once per exchange,
Smash's half, Shelter's amount), and decide whether `combat_rework` joins `dev`.

## Breaking Changes

| Change | Kind | Current | Proposed | Status | Places to check | Risk |
|--------|------|---------|----------|--------|-----------------|------|
| `WeaponTriangle` | Removed `class_name` | the triangle's math and `Profile` enum | `WeaponProfile` holds the enum and rule lookups | Proposed (CR1) | `weapon_definition.gd`, every `.gd`/`.tres`/`.tscn` naming it, `triangle_change.gd`, `while_matchup_condition.gd` | 🔴 |
| `CombatValue.Key.PARRY` | Retired enum value | 3, read by `attacks_per_turn` | unread, then removed from names; 3 reserved | Proposed (CR1, CR2) | `combat_value.gd`, `effect_terms.gd`, `lance_armor.tres`, `stone_golem.tres`, the glossary | 🟡 |
| `CombatValue.Key.ARMOR` and status hooks | New enum values and permissions | — | appended | Proposed (CR1) | `combat_value.gd` (append only) | 🟡 |
| `ModifyThat.Flag.SKIP_BLOCK` | Widened meaning | skips Block | skips armor and Block | Proposed (CR1) | `damage_pipeline.gd`, Critical Precision, Kukri, Jester Mask | 🟡 |
| `WeaponDefinition.crit_x`, `WeaponPrefixDefinition.crit_x_delta` | Removed `@export`s | per weapon | from the weapon type | Proposed (CR2, E3) | every weapon and prefix `.tres`, `armory_model.gd`, content tests | 🔴 |
| Damage stages and Stance rules | Rules contract | triangle, Parry, mitigation, Stance on any damage | D1 to D10 | Proposed (CR1) | golden logs, forecast, AI scoring | 🔴 |
| `PROTOCOL_REVISION` | Network contract | 6 on `dev` | +1 at CR1's merge | Proposed (CR1) | `net_contract.gd` | 🔴 |
| Terrain healing | Removed rule | tiles heal | no tile heals | Proposed (CR4) | `phase_runner.gd`, `data/terrain/` | 🟡 |

## Verification

- Every rule D1 to D15 runs in the rules code, and the forecast equals execution for each (CR1).
- `sh bandit-bash/tools/run_tests.sh` passes on `combat_rework` after every step, with the new cases
  and regenerated golden logs; the forecast benchmark re-run and its numbers reported (CR1).
- The content, UI and text steps match the branch's design docs; effect-text.md and the glossary
  data are current (CR2 to CR4).
- The user has played the prototype and decided the held items (CR5).

## Rollback

Everything lives on `combat_rework` until the playtest. If it fails, the branch is cut and `dev`
is untouched. After it joins `dev`, a revert of that one merge restores the old rules; saves made
under the new rules resume under the old ones (no saved shape changes).
