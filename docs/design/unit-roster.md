# Unit Roster

The unit types in Bandit Bash, their traits, and how individual units are generated. It expands
the Army and Units sections of [game-vision.md](game-vision.md), which wins where the two differ.

**Status:** MVP roster chosen October 15, 2026. Stats are carried over from `Godot_FE/` as a
starting point and have not been rebalanced for the new combat rules.

## The short version

- The MVP has **14 unit types**: one per weapon role, one of each movement type, and a shove
  specialist (the Ward). Units have no tiers: each is **unupgraded or upgraded**, like a Slay the
  Spire card (see game-vision.md).
  "Tier" in this file only ever means a prefix's quality tier. All 14 upgrades are written.
- Every unit type has a **trait**: effect text that gives the type its identity (see
  [effects-system.md](effects-system.md)). Bulky, shield-style roles get their bulk from traits,
  not from a shield weapon type. All 14 MVP traits and Stance values are written.
- Each recruited unit rolls a **prefix**, Terraria-style ("Sturdy Lancer", "Frail Archer"), that
  shifts its stat spread. The prefix's tier tells the player at a glance whether a unit is good.
- Commanders keep fixed stats and names across runs (game-vision.md), are not generated and are
  never upgraded. The MVP commanders are the Drengr, the Iron Viper and the Berserker
  ([Commander](#commander)).

## MVP roster

Old stats from `Godot_FE/resources/definitions/unit_types/units/<key>/`, mapped to the new stat
list ([game-vision.md](game-vision.md#units)). Might (MGT) is the old Strength, except for Mage,
Shaman and Suncaster, where it is the old Magic, their attack stat. Old Skill, Luck and the other
units' Magic are dropped. Movement (MOV) is not `Godot_FE`'s: it comes from the movement type
([Movement and tags](#movement-and-tags)).

| Role | Unit (`Godot_FE` key) | Weapons | Movement | Tags | Base HP/MGT/SPD/DEF/RES/MOV/CON | Growths % HP/MGT/SPD/DEF/RES |
|------|-----------------------|---------|----------|------|---------------------------------|------------------------------|
| Sword | Sellsword (`sellsword`) | Sword | Default | — | 22/5/7/4/1/3/11 | 110/42/34/18/20 |
| Axe | Fighter (`fighter`) | Axe | Default | — | 22/6/4/3/2/3/12 | 85/55/35/32/15 |
| Lance | Lancer (`lancer`) | Lance | Default | — | 19/3/6/3/2/3/8 | 85/42/55/15/17 |
| Bow | Archer (`archer`) | Bow | Default | — | 21/5/8/0/0/3/6 | 55/38/58/8/17 |
| Fist | Brawler (`brawler`) | Gauntlets | Default | — | 25/6/4/1/3/3/7 | 65/50/22/22/15 |
| Dagger | Thief (`thief`) | Dagger | Mobile | — | 14/3/9/2/1/4/6 | 65/30/65/25/20 |
| Support | Battle Medic (`field_medic`) | Dagger, staff | Mobile | — | 16/4/5/1/1/4/7 | 65/35/35/18/18 |
| Mounted | Hakkapel (`hakkapel`) | Lance, sword | Mounted | Mounted | 36/4/5/4/0/4/10 | 70/30/40/20/12 |
| Flier | Freewing (`freewing`) | Sword | Flier | Flier, Mounted | 17/3/7/2/2/4/5 | 60/40/48/9/27 |
| Armored | Lance Armor (`lance_armor`) | Lance | Heavy | Armored | 23/7/2/7/1/2/14 | 75/47/15/48/20 |
| Shover | Ward (`ward`) | Lance | Heavy | — | 25/2/2/7/1/2/14 | 70/25/28/45/10 |
| Anima | Mage (`mage`) | Anima | Default | — | 16/3/7/1/3/3/5 | 55/45/45/8/30 |
| Dark | Shaman (`shaman`) | Dark | Default | — | 17/8/3/3/4/3/12 | 75/65/22/18/30 |
| Holy | Suncaster (`suncaster`) | Holy | Default | — | 18/1/7/1/4/3/6 | 55/37/55/10/35 |

Movement types and tags are defined under [Movement and tags](#movement-and-tags).

- Each commander brings its own starting army (game-vision.md): the Drengr's Hakkapel, Archer and
  Battle Medic; the Iron Viper's Brawler, Lancer and Suncaster; the Berserker's Fighter, Ward and
  Mage. No unit is in two armies. Battle Medic is the vision's name for `Godot_FE`'s Field Medic.
- **Starting units carry their weapon only** (RF-071): each starts with its type's starting
  weapon, no equipment and no Pouch item, in all three armies. Only the Drengr's army has a healer,
  and the Battle Medic starts with Shelter alone. A starting relic offered at the run's first
  node, before any combat (as in Slay the Spire), is still open.
- The old Anima, Dark and Holy units used Nature, Dark and Light tomes.
- Not ported: `Godot_FE`'s Lancer growths are identical to Lance Skeleton's (likely a copy-paste)
  and need fresh values. The Thief's broken tag is covered under
  [Movement and tags](#movement-and-tags).

## Commander

The Mercenary faction's commanders: the Drengr (decided October 23, 2026), and the Iron Viper and
the Berserker (RF-071, November 30, 2026; the
[commanders plan](../plans/2026-11-30-commanders.md)). The player picks one at run start.
Commanders keep fixed stats and names across runs, never roll prefixes, are never upgraded (a
Camp's Train always goes to another unit) and can't be replaced by a recruit.

| Commander (`Godot_FE` key) | Weapons | Movement | Tags | Stance | Base HP/MGT/SPD/DEF/RES/MOV/CON | Growths % HP/MGT/SPD/DEF/RES |
|----------------------------|---------|----------|------|--------|---------------------------------|------------------------------|
| Drengr (`drengr`) | Axe, sword | Default | — | 3 | 40/5/6/3/2/3/13 | 85/55/40/35/15 |
| Iron Viper (`iron_viper`) | Dagger | Default | — | 2 | 40/5/7/4/1/3/11 | 110/42/34/18/20 |
| Berserker (`berserker`) | Axe | Default | — | 1 | 40/7/4/5/5/3/12 | 90/50/20/25/20 |

**Drengr**

- **Trait: Vanguard.** Phase Start: gain Block equal to 2 × this unit's current level, always
  (user, November 19, 2026; it was 3 Block while no ally stood closer to an enemy). It scales with
  the commander through the run, and because the commander's fall ends a solo run, the commander
  can afford to lead. First-pass value, to tune in playtesting (RF-030).
- **Commander Heirloom: Iron Heart.** Every 7th Attack made by Your Unit this combat: that attack
  heals the attacker for the damage it deals to HP.
- **Starting weapon:** Simple Sword (the Simple Axe until the user's rebalance of November 17,
  2026, which also raised the Drengr's, Archer's and Hakkapel's HP). Like any unit, it can stow an
  axe in its Pouch and swap it in as its action; it has no Sidearm.
- **Changes from `Godot_FE`:** Speed 7 → 6 and Defense 5 → 3, because the old Drengr was
  overpowered; Resistance 2, which `Godot_FE` left unset (0). Its signature weapon, Dawnbreak (a
  lifesteal sword), is not ported; it may return later as a rare weapon. Iron Heart's lifesteal
  replaces it.
- **Starting army:** Hakkapel (Simple Lance), Archer (Simple Bow), Battle Medic (Shelter).

**Iron Viper** (Nimble and dodge: finishes what the army breaks)

- **Trait: Critical Precision.** Always: +20 Crit. Hit dealt while the target is Exposed: that
  hit ignores armor and Block. Crit dealt: +2 Attack for that hit, so the dagger's ×3 crit makes it
  +6. Crits land only on Exposed foes. Unlike the Thief's flat Opportunist, its edge is against an
  Exposed foe: armor and Block don't save it, and its crits hit harder (December 1, 2026,
  [profiles-and-defense.md](profiles-and-defense.md); watch it in the playtest).
- **Commander Heirloom: Viper Clan Training.** While Your Unit is at full Stance: +10 Avoid, for
  the units its owner controls, wherever they fight, never a teammate's. Full Stance is Stance at
  its maximum or above, read live, so Triage's surplus counts. It replaced "Exposed foes have −20 Hit
  against your units", which rarely fired once Exposed foes stopped countering (Off-balance; P19
  questions 12 and 25).
- **Starting weapon:** Simple Dagger. Dagger only, no Sidearm.
- **Starting army:** Brawler (Simple Gauntlets), Lancer (Simple Lance), Suncaster (Simple Holy).
- **Changes from `Godot_FE`:** reworked from a sword and bow duelist (HP 19, Speed 9, the Viper's
  Bite katana) into a dagger commander with the Sellsword's stats and the commanders' HP 40.
  Viper's Bite isn't ported; its crits-skip-defense rule is the Kukri's.

**Berserker** (Power and bulk: fights best on the edge)

- **Trait: Reckless Abandon.** Always, while this unit is Exposed: +1 AtkX, and it can still
  counterattack. The condition is read at each turn, so it switches on mid-exchange once a counter
  breaks its Stance, and on its counters in the enemy phase; its own attack's first swing is never
  boosted (Stance refills at its Phase Start). It is the one unit that counters while Exposed
  (game-vision.md, Off-balance), and the one that keeps Stance 1 below the floor of 2.
- **Commander Heirloom: Blood Mead.** At the end of each combat, heal your units for 9 HP: every
  living unit its owner controls, win or lose, capped at max HP. The one heal after a win.
- **Starting weapon:** Simple Axe. Axe only.
- **Starting army:** Fighter (Simple Axe), Ward (Simple Lance), Mage (Simple Anima).
- **Changes from `Godot_FE`:** new, on the Destroyer's stats (MGT 7, SPD 4, DEF 5, RES 5 and its
  growths) with the commanders' HP 40 and the Fighter's CON 12 (the Destroyer's 8 would leave the
  Simple Axe at Attack Speed −3); axe only, where the Destroyer had an axe and a bow.

## Movement and tags

Two classifications every unit type carries, separate from its trait.

**Tags** say what a unit *is*. Weapon effectiveness (×3 weapon damage, see game-vision.md),
heirlooms and traits refer to them, e.g. "effective against Armored", "Mounted units gain +1
Movement". `Godot_FE` called these "traits" (`unitConstants.TRAITS`); they are renamed **tags**
because "trait" now means a unit type's effect text.

| Tag | Meaning | MVP units |
|-----|---------|-----------|
| Armored | Heavily armored | Lance Armor |
| Mounted | Rides a mount (horse or flying mount) | Hakkapel, Freewing, Lancer+ |
| Flier | Flies | Freewing |
| Terror | Monstrous or undead (`Godot_FE`'s skeletons and monsters) | None; enemies only |

**Movement types** say which terrain a unit can enter. Every tile a movement type can enter costs
it 1 Movement (user, November 25, 2026; RF-055); "—" means it cannot enter. Which tiles each type
can enter is carried over from `Godot_FE/resources/definitions/terrians/`.
Avoid is the terrain's bonus to a unit standing on it; avoid now comes only from terrain and
effects, so it matters more than before. The DEF/RES column is the tile's **armor bonus**, added
to the unit's armor at Before Combat (DEF against physical damage, RES against magic;
[profiles-and-defense.md](profiles-and-defense.md#terrain)). **No tile heals** (December 1, 2026):
Camp, Fort, Castle Gate and Throne get a bigger armor bonus in place of their heals; the values
below are their old DEF/RES until those are set (open).

| Terrain | Default | Heavy | Mobile | Mounted | Flier | Avoid | Armor (DEF/RES) | Other |
|---------|---------|-------|--------|---------|-------|-------|---------|-------|
| Plain, Short Grass | 1 | 1 | 1 | 1 | 1 | 5 | 0/0 | |
| Road, Floor, Bridge, Broken Wall | 1 | 1 | 1 | 1 | 1 | 0 | 0/0 | |
| Stairs | 1 | 1 | 1 | 1 | 1 | 5 | 0/0 | |
| Ruins | 1 | 1 | 1 | 1 | 1 | 15 | 0/0 | |
| House | 1 | 1 | 1 | 1 | 1 | 10 | 0/0 | |
| Forest | 1 | 1 | 1 | 1 | 1 | 20 | 1/1 | |
| Thicket | 1 | 1 | 1 | 1 | 1 | 15 | 1/1 | |
| Knoll | 1 | 1 | 1 | 1 | 1 | 15 | 1/1 | |
| Wooded Knoll | 1 | 1 | 1 | 1 | 1 | 25 | 1/1 | |
| Pillar | 1 | 1 | 1 | 1 | 1 | 20 | 1/1 | |
| Camp | 1 | 1 | 1 | 1 | 1 | 15 | 1/1, raise (open) | No longer heals (was 2 HP) |
| Fort | 1 | 1 | 1 | 1 | 1 | 20 | 2/2, raise (open) | No longer heals (was 20% HP) |
| Castle Gate, Throne | 1 | 1 | 1 | 1 | 1 | 30 | 3/0, raise (open) | No longer heals (was 4 HP) |
| Mountain | 1 | — | 1 | — | 1 | 30 | 1/1 | |
| Peak | — | — | 1 | — | 1 | 40 | 2/2 | |
| River | — | — | 1 | — | 1 | 15 | 0/0 | |
| Ocean, Waterfall | — | — | — | — | 1 | 10 | 0/0 | |
| Wall, Cracked Wall, Cliff, Debris, Barrel | — | — | — | — | 1 | 0 | 0/0 | |
| Pit | — | — | — | — | 1 | −5 | 0/0 | |
| Door | — | — | — | — | — | 0 | 0/0 | Until opened. Outdoors a flier flies over a closed door but never ends its move on one; on an indoor map it stops fliers too ([map-objects.md](map-objects.md#doors-and-fliers)) |
| Spiked wall (new) | — | — | — | — | — | 0 | 0/0 | Blocks every unit, fliers included; a unit shoved toward it takes 4 damage and stays put |
| Spilled oil (new) | 1 | 1 | 1 | 1 | 1 | 0 | 0/0 | Slick: a unit shoved onto it slides on in the same direction until stopped |

In short, terrain decides access, not speed: **Mobile** units (thieves, medics) are the only ground
units onto Peak and River, and climb Mountain beside Default units; **Mounted** and **Heavy** units
are stopped by mountains and rivers; **Fliers** cross everything except spiked walls, and closed
doors on indoor maps. A flier never ends its move on a closed door, indoors or out (user, November
24, 2026; RF-042).

**Movement (MOV) by movement type** (user, November 24, 2026; RF-054), for player units, the
commander and enemies alike:

| Movement type | MOV |
|---------------|-----|
| Heavy | 2 |
| Default | 3 |
| Mobile, Mounted, Flier | 4 |

Mobile and Mounted units share 4, so only terrain access tells them apart. A unit whose upgrade
changes its movement type takes the new type's MOV (Lancer+). Items, heirlooms and runes that
grant Movement add to it; prefixes never change it.

Bugs fixed from `Godot_FE`, not ported:

- **Wooded Knoll** blocked Default units while letting Heavy units in at cost 4. Default units now
  enter it.
- **Mounted movement.** `Godot_FE` gave its cavaliers and the Hakkapel the Default movement type
  with the Mounted tag. Every ground unit with the Mounted tag uses Mounted movement.
- **Thief tag.** `Godot_FE`'s Thief carried a tag value outside the tag list, meant for lockpicking.
  There is no lockpicking tag. The Thief (and Thief+) **picks locks** through a permission on its
  unit type, not its trait text: only a lock picker can use a Lockpick, which is never used up;
  any unit can open a lock with a Key (2 uses). A unit
  hunting for loot still gives up its potion or trinket to carry either.

## Traits

A trait is effect text on a unit type, written with the [trigger vocabulary](effect-triggers.md).
It is the type's identity, separate from the random prefix on each unit. MVP traits avoid status
effects for now.

**MVP traits and Stance.** First pass; every number is a starting point to tune in playtesting.
Stance runs 2 (fragile, evasive or standard) and 3 (bulky); no player unit type goes below 2, the
floor that Off-balance needs, commanders included but for the Berserker's 1 (December 1, 2026;
game-vision.md, Stance and Exposure). The five types that had Stance 1 (Archer, Thief, Battle
Medic, Freewing, Suncaster) were raised to 2.

| Unit | Stance | Trait | Effect text | Identity |
|------|--------|-------|-------------|----------|
| Sellsword | 2 | Professional | After Combat, if the target was Exposed: gain 3 Block | Follows up on openings, then holds through the enemy phase |
| Fighter | 3 | Momentum | Missed: this unit's next attack this combat gains +15 Hit | Softens, but keeps, the axe's miss risk |
| Lancer | 2 | Phalanx | Unit Turn Start: gain 1 Block per adjacent ally | Holds a line with friends |
| Archer | 2 | Volley | Hit dealt while at maximum range: +2 damage | Rewards positioning |
| Brawler | 2 | Breaker | First Hit dealt this combat: the target loses 1 Stance | Doubles down on breaking Stance; works even when armor absorbs the punch |
| Thief | 2 | Opportunist | Always: +15 crit chance | Punishes Exposed foes |
| Battle Medic | 2 | Triage | Used a staff on an ally: that ally gains 1 Stance, even above its maximum, until that ally's side's next Phase Start | Support that guards against crits |
| Hakkapel | 2 | Charge | Always: +1 damage per tile this unit moved this turn (up to +4 at Mounted MOV 4) | Mounted aggression |
| Freewing | 2 | Skirmisher | After Combat: may use its remaining movement | Flier hit-and-run |
| Lance Armor | 3 | Bulwark | Always: Smash doesn't halve this unit's armor or Block | Built-in bulk (the shield-role pattern); the answer to Power |
| Ward | 3 | Shield Bash | Always: Shove distance +1 | Moves the battlefield: longer shoves into bumps, spikes, oil and kegs |
| Mage | 2 | Flow | Every 3rd Attack made this combat: +3 damage | Steady Balance caster |
| Shaman | 2 | Overwhelm | While this unit's AS is higher than its opponent's: +2 damage | Glass cannon |
| Suncaster | 2 | Radiance | Unit Turn End: adjacent allies gain 1 Block | Nimble support caster |

**Shaman.** Overwhelm starts mostly off: Shaman is slow (Speed 3, growth 22%) and Dark tomes are
typically Power-profile, so the player turns it on by choosing speed over bulk (a speed prefix,
speed gear, a lighter tome, slow targets). A fast Shaman can blow an enemy away at the cost of
being fragile (HP 17, DEF 3). Bonus turns need an AS gap of 4 or more, so it rarely gets both
bonus turns and Overwhelm. If it does overperform, the fix is to limit Overwhelm to gaps without
bonus turns, not to add conditions.

No MVP unit has convoy access yet.

## Upgrades

An upgraded unit is shown with a "+" ("Archer+"), like a Slay the Spire card. Rules in
[game-vision.md](game-vision.md#units); this is the first pass for the MVP units.

- **Standard upgrade:** the "+" trait and 3 stat points (the +1 prefix budget; 2 HP = 1 point).
- **Big upgrade:** the "+" trait, 1 stat point and a new weapon type or movement type. The new
  option is the main reward. A big upgrade that gains a weapon type also grants **Sidearm**
  (below), so the second weapon can be swapped in for free mid-combat.
- **Upgraded units gain +1 Stance** (per unit type, a rule of thumb for playtests), on top of the
  stat points, standard or big. It is set per unit type (`UnitTypeDefinition.upgrade_stance_gain`),
  1 on every type for now, and shows under the "Unit+" source in breakdowns. Trait Stance stacks
  on top: Lance Armor+ reaches Stance 5 (3, +1 upgrade, +1 Bulwark+); watch it in playtests.
- Upgrades never change growths.

| Unit+ | Trait+ | Stat gains | Big change |
|-------|--------|-----------|------------|
| Sellsword+ | Professional+: After Combat, if the target was Exposed: gain 5 Block | +1 MGT | Gains Axe and Sidearm (`Godot_FE`'s Man-at-Arms promotion was sword + axe), so it can switch between the sword's Slip and the axe's Smash each turn |
| Fighter+ | Momentum+: Missed: this unit's next attack this combat gains +25 Hit, and this unit gains +1 damage for the rest of the combat (stacks) | +2 MGT, +2 HP | — |
| Lancer+ | Phalanx+: Unit Turn Start: gain 2 Block per adjacent ally | +1 DEF | Becomes Mounted: gains the Mounted tag and movement type, Movement 3 → 4 (Hakkapel's), to reach allies and hold the line |
| Archer+ | Volley+: Hit dealt while at maximum range: +4 damage | +2 MGT, +1 SPD | — |
| Brawler+ | Breaker+: First Hit dealt this combat: the target loses 2 Stance | +4 HP, +1 MGT | — |
| Thief+ | Opportunist+: Always: +25 crit chance | +1 SPD | Gains Sword and Sidearm (`Godot_FE`'s Cutthroat promoted to Bladehand, sword + dagger), for foes that aren't Exposed |
| Battle Medic+ | Triage+: Used a staff on an ally: that ally gains 2 Stance, even above its maximum, until that ally's side's next Phase Start | +1 MGT, +1 DEF, +1 RES | — |
| Hakkapel+ | Charge+: Always: +2 damage per tile this unit moved this turn | +2 MGT, +1 DEF | — |
| Freewing+ | Skirmisher+: After Combat: may use its remaining movement, and gains 2 Block if it moves | +2 SPD, +1 RES | — |
| Lance Armor+ | Bulwark+: Always: Smash doesn't halve this unit's armor or Block; +1 Stance | +4 HP, +1 DEF | — |
| Ward+ | Shield Bash+: Always: Shove distance +1; Shoved a unit: this unit gains 2 Block | +4 HP, +1 DEF | — |
| Mage+ | Flow+: Every 3rd Attack made this combat: +5 damage | +1 MGT | Gains Dark and Sidearm (`Godot_FE`'s Sea Witch promotion used all magic), so it can switch between Anima's Steadfast and Dark's Smash each turn |
| Shaman+ | Overwhelm+: While this unit's AS is higher than its opponent's: +3 damage | +2 MGT, +1 SPD | — |
| Suncaster+ | Radiance+: Unit Turn End: adjacent allies gain 2 Block | +1 MGT, +1 SPD, +1 RES | — |

- **Fighter+** stacks flat damage, not Might, so the forecast shows exactly what each miss added.
  It is self-limiting: after a miss, the next attack has +25 Hit, so stacks build slowly
  (typically +1 or +2 a combat) and reset every combat. Uncapped for now; cap it if it overperforms.
- **Lance Armor+** keeps Bulwark's rule and adds Stance. Lance Armor is Balance, so Steadfast
  already caps its Stance loss; Bulwark covers the profile's weakness to Power.
- **Shaman+** gets Speed on purpose, nudging it toward turning Overwhelm on.

**Stowed weapons and Sidearm.**

- **Any unit** may carry a weapon in its Pouch instead of a trinket or consumable. Swapping it with
  the weapon in its Weapon slot is **its action for the turn** (the "swap equipment" action), so a
  unit can, for example, end its turn by switching to a weapon that counters what is coming in the
  enemy phase.
- **Sidearm** makes that swap **free**: once per Unit Turn, before acting, without using the
  action. It is granted by the big upgrades that add a weapon type (Sellsword+, Thief+, Mage+).
- **Forecast:** a Sidearm unit's attack forecast lets it cycle between both weapons, as
  `Godot_FE`'s targeting cycled every weapon that could reach the target (`08_grid_pathing_ai.md`,
  FR-GRID-6). Confirming the attack with the stowed weapon uses the free swap. The forecast still
  equals what executes (FR-MATH-12).
- Only the weapon in the Weapon slot counts toward Attack Speed; the stowed weapon is weightless,
  like every Pouch item.
- **Design intent:** stowing a weapon should be an **intentional** move, not the default. Pouch
  items (potions, stat boosters, trinkets) must be strong enough that most units would rather carry
  one, and stowing a weapon becomes the better choice mainly when a trait, such as Sidearm,
  reinforces it. Watch this in playtesting: if most units stow weapons, Pouch items are too weak.

**Shield roles.** `Godot_FE`'s shield-weapon units (Ward, Bulwark, Squire, Penitent, Shield
Runner) caused major balance problems, and shields are now equipment. Bulky roles get their bulk
from traits instead. Three patterns, all expressed as effect text:

| Pattern | Example trait |
|---------|---------------|
| Reward defensive builds | "Unit Turn Start: gain Block equal to this unit's Stance" |
| Reward carrying a shield | "While Equipment is a shield: +2 Defense, +1 Stance" |
| Built-in bulk | "Always: +3 Defense" |

The **Ward**, `Godot_FE`'s Mercenary shield unit, returns as the MVP's shove specialist: a lance and
Shield Bash instead of a shield weapon, with its bulk in its stats (HP 25, DEF 7, CON 14) and its
identity in moving enemies, not in damage (Might 2).

## Prefixes

Modeled on Terraria's item modifiers (prefixes): each recruited unit rolls one prefix that
permanently shifts its stats, shown before its name. This replaces `Godot_FE`'s hidden random
noise on every stat, so a unit's quality is readable at a glance.

| Terraria | Bandit Bash |
|----------|-------------|
| Prefix shown before the item name ("Demonic Minishark") | Prefix shown before the unit type ("Sturdy Lancer") |
| Tier +2 to −2, from strongest to weakest | Same scale; the UI colors the name by tier |
| Value changes with the prefix | A unit's recruit price changes with its prefix |
| Universal prefixes plus category prefixes (melee, ranged, magic, accessory) | Universal prefixes for every unit; role prefixes can come later |
| Mixed prefixes (Ruthless: more damage, less knockback) | Trade-off prefixes (e.g. more Might, less Defense) |
| Mercy rule: bad weapon prefixes are often voided | Bad prefixes can be made rarer the same way |
| Reforging at the Goblin Tinkerer for ⅓ of the item's current value | A Shop re-roll priced from the unit's value |

**Rules**

- **What it changes:** a prefix shifts a few base stats and their growths in the same direction,
  so one word describes the unit now and as it levels. For example, "Swift": more Speed and a
  higher Speed growth.
- **No prefix is the baseline.** A unit with no prefix ("Lancer") is the unit type in its pure
  form. Prefixes are tiered +2 to −2 around that.
- **Rolls lean positive.** Recruits are more likely to roll a positive prefix than a negative one,
  to reward the player and keep runs fun. Bad prefixes exist and can be fixed by re-rolling. A
  re-roll can land on a worse prefix or none, but never on the same prefix again.
- **Re-rolling:** a Guildhall service re-rolls a unit's prefix for gold, priced like Terraria's Goblin
  Tinkerer, whose reforge costs one-third of the item's current value:
  - **Base price** = ⅓ × the unit's value, where value = its unit type's recruit price × its
    current prefix's value multiplier (below). Fixing a bad prefix is cheap; fishing for a better
    one on an already good unit is expensive.
  - **Escalation:** each further re-roll in the same Guildhall costs +50% of the base price. The count
    resets at the next Guildhall.
  - Events can also offer a free re-roll.

| Current prefix | Value multiplier |
|----------------|------------------|
| −2 | ×0.5 |
| −1 | ×0.75 |
| None | ×1.0 |
| +1 | ×1.3 |
| +2 | ×1.8 |

The multipliers loosely follow Terraria's spread (Broken −69% to Godly +112%), compressed to five
tiers. The same multiplier sets a recruit's price (40 gold × the multiplier). First pass, to
retune in playtesting.
- **Enemies:** depend on difficulty. On Normal, only elites (leaders and mini-bosses) and bosses
  roll prefixes; from difficulty-ladder level 1 ([meta-progression.md](meta-progression.md#difficulty-ladder)),
  every enemy does, with the recruit odds below.
- **Commanders** never roll prefixes; their stats are fixed.

**Budget by tier.** Each tier has a budget matched to `Godot_FE`'s draft rolls
(`unit_draft_selector.gd`: a bell curve per stat, mean +0.25, spread 1.75 for stats, 3 for HP and
10% for growths). A simulation of 200,000 old rolls over the kept stats placed each tier at the
same rarity of old roll:

| Tier | Stat points | Growth points | Same as an old roll at about |
|------|-------------|---------------|------------------------------|
| +2 | +5 | +35% | the top 5% |
| +1 | +3 | +25% | the top 16% |
| None | 0 | 0 | the median |
| −1 | −2 | −10% | the bottom 16% |
| −2 | −4 | −25% | the bottom 5% |

- 2 HP counts as 1 stat point; old HP rolls were about 1.7 times as spread out as other stats.
- A prefix can spend budget on Hit, which is not a stat: 10 Hit counts as 1 stat point. This rate
  is a starting guess with no `Godot_FE` basis; tune it in playtesting.
- No single stat moves more than 5, the old per-stat maximum.
- Trade-off prefixes net out to their tier: +4 Might and −1 Defense is a +1 prefix.
- Negatives are smaller than positives because the old rolls leaned slightly upward.
- Prefixes touch HP, Might, Speed, Defense, Resistance and Hit. Movement and Constitution are
  never changed, as in `Godot_FE`. No stat or growth can go below 0.

**Prefix list (first pass).** Twelve prefixes; every number is a starting point to tune.

| Tier | Prefix | Stats | Growths | Points (stats / growths) |
|------|--------|-------|---------|--------------------------|
| +2 | Heroic | +2 MGT, +2 SPD, +2 HP | +15% MGT, +10% SPD, +10% HP | 5 / 35 |
| +2 | Stalwart | +3 DEF, +2 RES | +20% DEF, +15% RES | 5 / 35 |
| +1 | Mighty | +3 MGT | +25% MGT | 3 / 25 |
| +1 | Swift | +3 SPD | +25% SPD | 3 / 25 |
| +1 | Sturdy | +4 HP, +1 DEF | +15% HP, +10% DEF | 3 / 25 |
| +1 | Warded | +3 RES | +25% RES | 3 / 25 |
| +1 | Keen | +20 Hit, +1 SPD | +15% SPD, +10% MGT | 3 / 25 |
| +1 | Reckless | +4 MGT, −1 DEF | +30% MGT, −5% DEF | 3 / 25 (trade-off) |
| +1 | Hasty | +4 SPD, −2 HP | +30% SPD, −5% HP | 3 / 25 (trade-off) |
| −1 | Frail | −4 HP | −10% HP | −2 / −10 |
| −1 | Sluggish | −2 SPD | −10% SPD | −2 / −10 |
| −2 | Feeble | −2 MGT, −2 SPD | −15% MGT, −10% SPD | −4 / −25 |

**Odds (first pass).** Roll the tier first, then pick a prefix within the tier with equal odds,
as Terraria's reforge gives every eligible prefix equal odds.

| Result | Chance |
|--------|--------|
| No prefix | 30% |
| +2 | 10% |
| +1 | 35% |
| −1 | 18% |
| −2 | 7% |

That gives 45% positive against 25% negative, leaning positive as decided. Prefixes can be read
against traits: a Swift or Hasty Shaman turns Overwhelm on, and a Keen Fighter covers the axe's
low Hit.

## Recruiting and item transfer

How a bought unit joins the army and how gear moves onto it. First pass, October 20, 2026.

**Background** (decided elsewhere): recruits are bought at the Guildhall and are cheap, so
permadeath losses can be replaced; events can also give units. A recruit joins at the army's
average level, rounded down, with its prefix already rolled; its stats for those levels come from
average growths, like enemies, so the preview shows the real stats. Recruiting past max army size
replaces an existing unit (never the commander). Dead units keep their items. Unwanted items are
scrapped, never sold ([items.md](items.md#scrapping)).

| Topic | Rule |
|-------|------|
| Offers | A Guildhall offers 3 recruits per visit, rolled from the run's seed on arrival (in co-op, one shared stock with 1 more recruit per extra player). They don't refresh; the prefix re-roll is the Guildhall's only re-roll. |
| Preview | Before buying, each recruit shows its full card: type, prefix (name coloured by tier), trait, stats, starting gear and price. |
| Starting gear | One simple weapon for the unit's role (below), and nothing in Equipment or Pouch: weak, and meant to be replaced. |
| Hand-over | When a recruit replaces a unit, one swap screen shows the leaving unit's gear beside the recruit's slots. Each item is equipped on the recruit (if usable), sent to the convoy, or scrapped. A "best fit" button suggests choices. |
| Weapon compatibility | Gear the recruit can't use is greyed out for equipping; it can only go to the convoy or be scrapped. |
| Convoy overflow | The convoy's temporary space for a removed unit's items lasts until the next combat starts. Before deploying, anything over capacity must be scrapped. |
| Co-op gifting | Players can give items convoy-to-convoy at any Camp or shop, where the whole team is together. |

**Starting weapons**

| Unit | Starting weapon |
|------|-----------------|
| Sellsword, Freewing | Simple Sword |
| Fighter | Simple Axe |
| Lancer, Hakkapel, Lance Armor, Ward | Simple Lance |
| Archer | Simple Bow |
| Brawler | Simple Gauntlets |
| Thief | Simple Dagger |
| Battle Medic | Shelter (Block staff, unlimited uses) |
| Mage | Anima (Fire) |
| Shaman | Dark (Shade) |
| Suncaster | Holy (Smite) |

## Open questions

- **Prefix tuning:** the first-pass list and odds above need playtesting.
- **Lancer growths:** `Godot_FE`'s values are a copy of the Lance Skeleton's; kept as the first
  pass, to replace once the Lancer is playtested.
- **Re-roll details:** tune prices in playtesting.
- **Mage Tower (stub, not in the MVP):** whether it gets its own units (the vision names Mage
  Knight and Tower Guard) or draws from the magic units above. The MVP is built around Mercenary.
- **Convoy access:** which future unit types can reach the convoy, and how.
- **Recruiting and item transfer:** the first-pass rules above need playtesting.
