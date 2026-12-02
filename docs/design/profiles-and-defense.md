# Profiles and Defense

The combat model that replaced the Weapon Profile Triangle and Parry: what each weapon profile does,
how armor, Block and Stance stop a hit, what Exposure costs, and how crits land. It expands the
Combat section of [game-vision.md](game-vision.md#combat), which wins where the two differ.

**Status:** decided December 1, 2026 (user, in the ideation thread). Values marked *first pass* are
tuned in playtesting; anything under [Open](#open) needs an answer before the step that builds it.
The engineering hand-off is
[briefs/2026-12-01-combat-rework-handoff.md](../briefs/2026-12-01-combat-rework-handoff.md).

## The short version

- **No triangle, no Parry.** Advantage, Disadvantage, the ±15 Hit and the ¼-damage bonus are gone,
  and so is Parry: a turn makes AtkX attacks.
- **Each profile has one rule about Block and Stance.** Power smashes Block, Nimble slips past it
  to cost Stance, Balance is Steadfast.
- **DEF and RES are armor:** a per-exchange Block layer that absorbs first and is gone when the
  exchange ends.
- **Stance only falls when a hit reaches HP.** While armor and Block hold, Stance holds.
- **Exposed units can't counterattack** (Off-balance), on top of being crittable and shovable.
  Every player unit has at least 2 Stance; enemies keep theirs.
- **A crit doubles the full attack** (daggers triple it), before armor and Block absorb.
- **No tile heals.** Terrain adds armor instead.

## Weapon profiles

A weapon's profile (Power, Balance, Nimble or None) gives its holder one rule. The rule follows the
weapon in hand, so a Sidearm swap changes it mid-combat. Enemies follow the same rules.

| Profile | Rule | Plays as |
|---------|------|----------|
| **Power: Smash** | Block and armor count half against this unit's hits. | Breaks guards and armored units |
| **Nimble: Slip** | This unit's hit costs the target 1 Stance even when it doesn't reach HP. Once per exchange. | Opens walls; finishes with crits (daggers) |
| **Balance: Steadfast** | This unit loses at most 1 Stance per exchange. | Holds a line; keeps countering |
| **None** | No rule. Bows win through range, Gauntlets through two hits a turn, staves through support. | Unchanged |

**Smash in numbers.** Against a Power hit, armor and Block each absorb at most half their value
(rounded down) and spend 2 for every point they absorb. 7 Block against a Power hit of 13 absorbs
3, loses 6, and 10 reaches HP.

**The old matchups come back from the rules, not from a table:**

- **Power beats Balance.** Smash halves the armor and Block that keep Balance's Stance, so its hits
  reach HP; Steadfast slows the Stance loss but not the damage.
- **Balance beats Nimble.** Small Nimble hits stall on armor, and Steadfast caps what Slip strips in
  one exchange.
- **Nimble beats Power.** Power units carry little DEF and no Steadfast, so Slip and speed Expose
  them, and then they can't counter.

They depend on the board (how much Block, how high the DEF, how much Stance is left), which the
player shapes with staves, runes and Shove.

**Held for the playtest:** Power's miss drawback, "Missed: this unit loses 1 Stance". It would make
the axe's "misses expose you" identity literal and strengthen Nimble over Power.

## How a hit is stopped

On a hit, damage passes through these stages, in order:

| # | Stage | What happens |
|---|-------|--------------|
| 1 | Attack | Weapon damage + scaling + flat attack bonuses and effectiveness |
| 2 | Mitigation | Subtract flat reductions from effects ("take 5 less damage"). DEF and RES are no longer here. Pure damage skips this stage |
| 3 | Critical | × the crit multiplier, only if the defender was Exposed before this hit |
| 4 | Multipliers | × every percent modifier, multiplied together |
| 5 | Floor | Round, and never below 0 |
| 6 | Armor | The defender's armor for this exchange absorbs what it can |
| 7 | Block | The defender's Block absorbs what it can |
| 8 | HP | HP takes the rest |
| 9 | After hit | If damage reached HP, Stance −1; after-hit effects resolve |

### Armor

- **At Before Combat, both units in the exchange gain armor** against the other's damage type:
  DEF against Physical, RES against Magic, half of each against Split (rounded half up, like other
  combat values), none against Pure. The damage type is the attacker's after any override (Spirit
  Coating). The tile's armor bonus and "+armor" effects add to it, except against Pure, which meets
  no armor at all (P19 question 17). A breakable object as the defender has its own DEF/RES as
  armor, with no tile bonus (question 22).
- **Armor absorbs first** and lasts only for that exchange: leftover armor is lost when it ends.
  It never carries over, is never saved, and isn't shown on the Block bar. The forecast shows it.
- **Single-hit exchanges play as DEF did:** armor stops the first DEF damage of the exchange. The
  difference is extra hits. A bonus turn or a second attack in the same exchange meets no fresh
  armor, so speed and multi-hit weapons get through armor, while many separate weak attackers
  still meet fresh armor each time.
- **Magic meets RES.** Armored units have low RES, so magic keeps its role against them. Block
  absorbs magic like any damage.

### Block

- **Block is the lasting layer:** staves, traits, items, heirlooms and runes grant it; it absorbs
  after armor and clears at its side's Phase Start (Garrison, after the MVP, can keep it).
- **Anything gained at Before Combat lasts only for that exchange.** Block granted at Before Combat
  becomes armor for the exchange's two units and is refused for any other unit (P19 question 16).
  Content says "+armor" instead: the shields' "+N armor" and the Armored Goblin's Shield Up ("while
  it is the defender, +3 armor"; questions 27 and 31).
- **Guardrail:** nothing makes a unit stronger beyond the exchange for being attacked and not hit.
  An effect such as "Dodged: gain Block" grants armor, or fires once per phase.
- **Staves are unchanged in how they work, and worth more:** staff Block now protects Stance as
  well as HP, so a Sheltered unit keeps countering. On a tank, small hits never reach it, so it is
  insurance against big hits; on a fragile unit it works as extra HP.

### Stance

- **Stance falls by 1 only when a hit's damage reaches HP.** A hit armor and Block fully absorb
  costs no Stance. This replaces both "real damage to Block or HP costs Stance" and "fully
  mitigated hits cost no Stance".
- **Effects that make a unit lose Stance apply whether or not the hit reached HP:** Slip, Breaker,
  the Hexer's Curse, the Shatter rune. A hit that lands and deals 0 still counts as landed (P19
  question 18).
- **Steadfast's exchange** runs from Before Combat through After Combat's reactions, so a Steadfast
  target of the Hexer's Curse loses only the hit's 1 (P19 question 19).
- **Every player unit type has at least 2 Stance** (user, December 1, 2026). The Berserker keeps
  1, by design. Without the floor, an enemy's first hit would Expose a Stance-1 unit before its
  counter turn. Enemy classes keep their Stance, 1 included: a light enemy's first damaging hit
  can still Expose it before its counter, which the player can use.
- A refresh always restores at least 1 Stance, and the crit gate is absolute (game-vision.md).

### Exposure (Stance 0)

An Exposed unit:

- **can be crit,**
- **can be shoved,**
- **can't counterattack (Off-balance).** Its turns as the defender, bonus turns included, are
  skipped from the moment it is Exposed; the check is made at the start of each of its turns.

Exposure still ends at the unit's own Phase Start, so an Exposed unit never takes its own turn
Exposed: the counter is the only thing it loses, and that is what Off-balance takes. The order of
attacks matters: **the first attacker trades blows, the next attacks free.**

**The Berserker is the exception:** it counterattacks while Exposed, with +1 AtkX.

### Crits

- **Only Exposed units can be crit.** Chance = 25 + bonuses, as before.
- **A crit multiplies the full attack** (stage 3, before armor and Block): **×2 for every weapon,
  ×3 for daggers.** The multiplier comes from the weapon type, not from each weapon; effects may
  change it (Loaded Die: ×1.5).
- **Daggers triple** because they are the finishers: their attack is the lowest, and finishing a
  broken target takes one big number. A crit-chance-only dagger was weighed and rejected: same
  average damage, but the Thief stops being a finisher.
- **Crits one-shot often, and that is accepted.** No safety net. Exposure is harder to reach than
  before (armor and Block protect Stance, the floor is 2, Steadfast caps Balance units), so the crit
  is the spike, not the default.
- **Kukri and Jester Mask:** crits ignore armor and Block. **Iron Viper:** its hits on Exposed foes
  ignore armor and Block, and a crit adds +2 attack before the multiplier.

### Terrain

- **The terrain table's DEF/RES bonus is an armor bonus,** added at Before Combat while the unit
  stands on the tile (DEF against physical, RES against magic).
- **No tile heals.** Camp, Fort, Castle Gate and Throne lose their heals and get a bigger armor
  bonus instead (values open; until the playtest they keep their old DEF/RES). Healing tiles
  rewarded sitting still to heal; armor rewards holding ground only while it matters.

### Attacks per turn

A turn makes **AtkX** attacks, at least 1 even when an effect lowers AtkX below 1 (P19 question
21). Parry is gone; Steadfast took over its job of protecting Stance from multi-hit attackers, in a
system players already read.

## What it means for each role

| Role | Before | Now |
|------|--------|-----|
| Daggers | Crit (attack − DEF) × 5 on Exposed targets, often into a counter | Open walls with Slip; finish Exposed targets with ×3 crits through armor, with no counter. A Thief's crit on an Armored Goblin goes from 0 to 6, the Iron Viper's from 0 to 18 |
| Gauntlets | ×2 crits, Stance from many hits | Normal ×2 crits; two hits a turn cost up to 2 Stance against soft targets; the second hit meets no fresh armor |
| Tanks (Lance Armor, Ward) | Immune to hits below DEF | Shrug off each attacker's first weak hit; multi-hit and Power get through; Balance's Steadfast keeps them countering |
| Power (axes, Dark) | Big hits, low Hit | Big hits that halve Block and armor: the answer to guards and armored units |
| Magic | Against RES | Unchanged: meets RES, so it stays the answer to armored units |
| Supports (Battle Medic) | Block for HP | Block for HP and Stance, which keeps the Sheltered unit countering |

## Content changes

Recorded in each system's doc on December 1, 2026.

| Doc | Change |
|-----|--------|
| [unit-roster.md](unit-roster.md) | Stance floor (Archer, Thief, Battle Medic, Freewing, Suncaster 1 → 2). Professional: "After Combat, if the target was Exposed: gain 3 Block" (5 for Professional+). Bulwark: "Smash doesn't halve this unit's armor or Block" (Bulwark+ adds +1 Stance). Breaker: "the target loses 1 Stance" (Breaker+ 2), no longer "extra". Iron Viper: Exposed hits ignore armor and Block. Berserker: counters while Exposed. Sidearm and big-upgrade text: a swap changes the profile rule. Terrain table: armor bonus, no heals |
| [enemy-roster.md](enemy-roster.md) | Stance unchanged (the floor of 2 is for player units only; user, December 1, 2026). Shield Up: +3 armor while defending. Stone Golem's Fortify: 4 Block and Steadfast. Stone Fists and the profile paragraph lose the triangle |
| [items.md](items.md) | Shields' Before Combat Block lines become "+N armor". Eye Shield: Steadfast instead of Parry. Jester Mask: crits ignore armor and Block. Loaded Die: +30 crit chance, crits deal ×1.5. Parry leaves the premium stats |
| [weapons.md](weapons.md) | Crit multiplier by type (×2, daggers ×3); the CritX column is retired. Kukri: crits ignore armor and Block. Daggers pick a profile for its rule, not to fill a triangle gap |
| [heirlooms.md](heirlooms.md) | Tactician's Manual retired; the starting pool is 6. Viper Clan Training: "While Your Unit is at full Stance: +10 Avoid" |
| [effect-text.md](effect-text.md) | The wording of every item above |
| [effect-triggers.md](effect-triggers.md), [map-objects.md](map-objects.md), [meta-progression.md](meta-progression.md) | Parry and the triangle removed from comparable values, the Ballista and the training yard |

## Numbers behind the decisions

Level 1, average growths; scripts were kept out of the repo.

**A bad swarm** (one Brute hit of 17, one Goblin sword hit of 9, a Hound's two bites of 7):

| Unit (DEF, HP) | DEF per hit (old) | Block at turn start (DEF × 2, rejected) | Armor per exchange (chosen) |
|----------------|-------------------|-----------------------------------------|-----------------------------|
| Lance Armor (7, 23) | 12 | 26, dead | 19 |
| Hakkapel (4, 36) | 24 | 32 | 28 |
| Archer (0, 21) | 40 | 40 | 40 |

A typical round (two single hits) costs the same in all three; turn-start Block lets many weak
attackers drain a tank, and its terrain timing would reward waiting.

**Crits on a target at full HP** (old: (attack − DEF) × CritX; chosen: attack × multiplier − armor):

| Crit | Old | Kept ×3 (rejected) | ×2, daggers ×3 (chosen) |
|------|-----|--------------------|-------------------------|
| Cutthroat on Hakkapel (36 HP) | 25 | 41 | 23 |
| Brute on Hakkapel | 39 | 47 | 30 |
| Brute on Archer (21 HP) | 51 | 51 | 34 |
| Iron Viper on Armored Goblin (22 HP, armor 9) | 0 | 36 | 18 |

**The dagger's punish** (Brawler opens an Armored Goblin, the Iron Viper finishes): the old rules
kill 20% of the time and the army takes about 15 damage from counters; the new rules kill 70% of
the time and the army takes none.

## Status effects

The rules statuses will change are built as combat values and permissions (game-vision.md, Status
effects): armor, the Stance a refresh restores, the Block a refresh keeps, the Stance a unit can
lose per exchange (Steadfast), counter permissions (Off-balance, the Berserker), and the profile
rules as grantable flags, so an item or a status can give a unit Smash or Slip.

## Open

Items 1 and 3 wait for the playtest; 2 and 4 are settled
([P19 decisions](../plans/decisions/P19-combat-rework.md)).

1. **Terrain armor values** for Camp, Fort, Castle Gate and Throne, now that they don't heal. Until
   the playtest they keep their old DEF/RES as their armor bonus (P19 question 10).
2. **Viper Clan Training. Settled:** "While Your Unit is at full Stance: +10 Avoid" (P19 questions
   12, 24 and 25). Full Stance is Stance at its maximum or above, read live, so Triage's surplus
   counts.
3. **The starting-heirloom slot** Tactician's Manual left: leave the pool at 6, or design a 7th.
   The pool is 6 until then.
4. **Mandate's crit chance. Settled:** it keeps 5 and crits ×2 like every non-dagger; tuned at the
   playtest (P19 question 14).

## Tune in playtesting

- **Measure:** HP lost per combat; whether a full-HP front-liner survives one bad swarm (the
  Sellsword, Fighter and Lancer currently don't; raise their HP if that becomes the target); how
  often units are Exposed; how often Sheltered units are Exposed (lower Shelter first if rarely).
- **First-pass values:** the Stance floor of 2; the crit multipliers; Slip once per exchange;
  Smash's half; Shelter's amount; Mandate's crit chance.
- **Held:** Power's miss drawback; the HP target (HP is unchanged for the first playtest).

## Superseded

The Weapon Profile Triangle (Advantage, Disadvantage, Standoff, ±15 Hit, WPTAE); Parry and the
attack-count formula `max(1, AtkX − Parry)`; DEF and RES as per-hit mitigation; per-weapon CritX;
"real damage to Block or HP costs Stance"; lasting Block granted at Before Combat; healing tiles.
Earlier ideation (an opening enemy pool without Disadvantage; Guard on Balance weapons; Hold as a
Balance rule; Block at turn start; Exposed units losing their armor) was weighed and dropped.
