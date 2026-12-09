# Heirlooms

The heirloom pool for Bandit Bash: army-wide passives in one shared collection, with no per-unit
assignment. It expands the heirloom bullet under
[Run-wide resources](game-vision.md#run-wide-resources), which wins where the two differ. Effects
are written in the [trigger vocabulary](effect-triggers.md) and follow the
[effects system](effects-system.md).

**Status:** first pass, October 23, 2026. Every heirloom and number is a starting point to tune in
playtesting.

## The short version

- **Four tiers:** Common, Uncommon and Rare make up the main pool; a small **Shop** tier of economy
  heirlooms is sold only at the Armory.
- **No cap.** A typical run gains about 7 heirlooms; a path through every extra key combat about 12.
- **Offers never duplicate** an heirloom the player owns (effects-system.md). Copies gained anyway
  stack.
- **Starting heirlooms** (run start only), **Commander Heirlooms** (one per commander,
  [below](#commander-heirlooms)) and **curses** (negative heirlooms,
  [events.md](events.md#curses)) sit outside this pool.
- Heirlooms use the Your Unit scope or wider, never This unit. One that reaches other players' units
  is tagged **unique** (one owner per co-op campaign).

## Tiers and sources

| Tier | Armory price | Treasure chest |
|------|--------------|----------------|
| Common | 150 | Small (50% of chests) |
| Uncommon | 200 | Medium (33%) |
| Rare | 250 | Large (17%) |
| Shop | 150 | — (sold only at the Armory) |

- **Treasure:** the chest's size is its rarity, rolled with Slay the Spire's chest-size odds above,
  so the chest shows what's inside. Half of chests also add 20–60 gold (game-vision.md). A Large
  chest has a 10% chance to hold a Legendary item instead of its heirloom
  ([weapons.md](weapons.md#rarity)).
- **Events:** the revive shrine, the Black Altar and other "rare heirloom" options draw from Rare.
- **Key combats:** one random heirloom, rolled Common 50 / Uncommon 33 / Rare 17.
- **Armory:** two heirlooms per visit: one from the pool (rolled 50 / 33 / 17) and one Shop tier.
- **Co-op only:** heirlooms marked *co-op* are offered only in co-op campaigns, since they do
  nothing in solo.

## Common (14)

| Heirloom | Kind | Effect |
|----------|------|--------|
| Grandfather's Whetstone | Profile | Your Units with a Power weapon: +2 damage |
| Dueling Manual | Profile | Your Units with a Nimble weapon: +2 Attack Speed |
| Drillmaster's Baton | Profile | Your Units with a Balance weapon: +1 damage, +1 Defense |
| Fletcher's Kit | Profile | Hit dealt by Your Unit at range 2 or more: +1 damage |
| Hammerhead Charm | Behavior | Your Units deal +3 damage against Armored units |
| Horsebane Charm | Behavior | Your Units deal +3 damage against Mounted units |
| Bloodied Banner | Behavior | Defeated an enemy, by Your Unit: that unit's next attack this combat gains +3 damage |
| Iron Rations | Behavior | First Phase Start this combat: Your Units gain 3 Block |
| Hunter's Horn | Behavior | Before Combat, while Your Unit is the initiator: +5 Hit |
| Shoving Pole | Behavior | Shoved a unit, by Your Unit: the shover gains 2 Block |
| Sapper's Fuse | Behavior | Object used, by Your Unit: that unit gains 3 Block |
| Lantern Oil | Behavior | Darkness damage taken by Your Unit: take 50% less |
| Bounty Ledger | Economy | Every combat won pays +8 gold |
| Scrapper's Tongs | Economy | +20% scrap value: scrapping pays 40% of an item's buy price with one pair; copies stack |

## Uncommon (11)

| Heirloom | Kind | Effect |
|----------|------|--------|
| Executioner's Brand | Behavior | Hit dealt by Your Unit while the target is Exposed: +3 damage |
| Breaker's Maul | Behavior | Every 5th Hit dealt by Your Unit this combat: the target loses 1 Stance (even if the hit doesn't reach HP) |
| War Ledger | Behavior | Every 10th Attack made by Your Unit this campaign: that attack deals double damage |
| Overflowing Cup | Behavior | Healed, Your Unit: healing beyond max HP becomes Block |
| Tactical Map | Behavior | First Phase Start this combat: Your Units gain +1 Movement until Phase End |
| Grave Candle | Behavior | Defeated, Your Unit: every other one of Your Units gains 4 Block |
| Warlord's Spoils | Behavior | Defeated an enemy, by Your Unit: that unit heals 3 HP |
| Burglar's Roll | Economy | Once per combat, Your Unit can open a chest or door without a Key or Lockpick (still its action) |
| Veteran's Medal | Economy | Your Units earn +20% shared XP from combat |
| Brothers in Arms | Behavior | *Unique, co-op.* Phase Start: Any Ally Unit adjacent to a unit of another player gains 2 Block |
| Communal Cauldron | Behavior | *Unique, co-op.* Your Feasts heal every player's units. *Planned (RF-085), not built; the tier count above includes it once it is* |
| Bowyer's String | Profile | Your Units' bows reach at least 3 (a bow at 2 reaches 2–3; the Long Bow stays 2–3, the Short Bow becomes 1–3, the Dragonslayer Bow stays 3–5) |

## Rare (7)

| Heirloom | Kind | Effect |
|----------|------|--------|
| Muster Roll | Army | +1 max army size (never past the ceiling of 8) |
| Warhorse Lineage | Behavior | Always: Your Units have +1 Movement |
| Ancestral Mail | Behavior | Always: Your Units have +1 Stance |
| Bloodhound's Collar | Behavior | Defeated an enemy, by Your Unit: that unit may use its remaining movement |
| Champion's Belt | Behavior | Defeated an enemy, by Your Unit: that unit deals +1 damage for the rest of this combat (stacks) |
| Commander's Standard | Behavior | Phase Start: Your Units within 2 tiles of your commander gain 2 Block |
| Gilded Purse | Economy | +25% grade bonus: each grade bonus pays +50% with one Purse; copies stack |

## Shop (4)

| Heirloom | Effect |
|----------|--------|
| Merchant's Ledger | The Armory offers one more item |
| Guild Charter | The Guildhall offers one more recruit |
| Membership Seal | Armory and Guildhall prices −20% |
| Tinker's Token | The first prefix re-roll at each Guildhall is free |

## Starting heirlooms

Offered only at run start, after the faction and commander. The player picks **1 of 3**, drawn
from this pool of 6 by the run seed. They add variety without forcing a build.

| Starting heirloom | Effect |
|-------------------|--------|
| Abundance | +1 max army size (Mercenary: 4 → 5), and recruit 1 of 2 offered units with no prefix |
| Ancestral Weapon | Pick 1 of 3 Rare weapons. Each offered weapon is usable by at least one unit in the army, and the three are of different weapon types where the army allows |
| War Chest | +100 gold |
| Veteran Company | Upgrade one starting unit (not the commander) for free, as a Camp's Train |
| Family Relic | Gain a random Uncommon heirloom |
| Mercenary Contract | Recruit 1 of 3 units with a guaranteed +1 or +2 prefix. The army starts full, so the recruit replaces a starting unit (not the commander) |

**Tactician's Manual** (doubled the weapon profile triangle) was retired with the triangle
(December 1, 2026, [profiles-and-defense.md](profiles-and-defense.md)). The pool is 6; whether it
gains a new seventh heirloom waits for the playtest.

## Commander Heirlooms

Each commander brings one, held from run start ([unit-roster.md](unit-roster.md#commander)). Tier
**Commander**: never offered, never sold, outside the pool. Each player holds their own
commander's; in co-op two players may pick the same commander, each with their own copy.

| Commander Heirloom | Commander | Effect |
|--------------------|-----------|--------|
| Iron Heart | Drengr | Every 7th Attack made by Your Unit this combat: that attack heals the attacker for the damage it deals to HP |
| Viper Clan Training | Iron Viper | While Your Unit is at full Stance (its maximum or above): +10 Avoid. A teammate's units are untouched |
| Blood Mead | Berserker | At the end of each combat, heal your units for 9 HP (every living unit you control, win or lose, capped at max HP) |

## Design notes

- **Proactive by default.** Most behavior heirlooms pay off for attacking, initiating, defeating
  enemies, breaking Stance or moving, never for standing still (see the
  [design pillars](game-vision.md#design-pillars)).
- **Bow reach** ([weapons.md](weapons.md#bow-reach)): bows reach 2, and Bowyer's String is one way
  back to 3. It is a floor on a bow's longest range, so it never shortens one and doesn't stack
  with the Long Bow. Uncommon: range is premium (+1 Range is 2 points in items.md), but it reaches
  only bow users.
- **Tags get answers.** Hammerhead and Horsebane Charm give the Armored and Mounted tags a use
  until effective weapons exist.
- **Damage over Might.** Stacking bonuses (Champion's Belt) add flat damage, not Might, so the
  forecast shows exactly what each stack added, as with Fighter+.
- **No extra lives.** No heirloom revives a unit or prevents a death; permadeath stays absolute.
- **One heal after a win.** Blood Mead is the only heirloom that heals after a combat; the vision
  otherwise keeps no heal after a win, for attrition. It heals outside a combat, so no Healed
  trigger fires (Overflowing Cup gains nothing from it).
- **Your units' foes.** A Your Units heirloom may change the foe in an exchange with one of your
  units ("your units' foes have …"): the change sits on the foe only in that exchange, so its own
  numbers elsewhere stay as they are ([effects-system.md](effects-system.md)). No heirloom does
  since Viper Clan Training changed; the engine keeps the rule (P19 question 33).
- **No darkness rewards yet.** Lantern Oil answers the darkness; heirlooms that reward standing in
  it wait until its damage model settles ([the-darkness.md](the-darkness.md)).
- **Commander's Standard** pulls the army toward the commander, whose Vanguard Block (2 × its
  level each Phase Start) lets it lead, so the army moves forward together.
- **Economy heirlooms add.** Gilded Purse and Scrapper's Tongs add points to the base rate (grade
  bonus 25, scrap value 20) rather than replace it, so a second copy stacks
  ([campaign values](effect-triggers.md#campaign)).

## Save impact

Owned heirlooms and their campaign-lane counters (War Ledger) are per-player run state, saved with
the player's army in the `CAMPAIGN` block (effects-system.md). Section key and version are chosen
when the system is built.

## Open questions

- **Balance:** every value above is untested.
