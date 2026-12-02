# Weapons

Every weapon in the Bandit Bash MVP, by rarity. The weapon rules (types, profiles, the Simple
weapons, damage and Hit formulas) are in
[game-vision.md](game-vision.md#weapons-and-equipment), which wins where the two differ. Effects are
written in the [trigger vocabulary](effect-triggers.md).

**Status:** first pass, October 23, 2026, converted from `Godot_FE/resources/definitions/items/weapons/`.
Every number is a starting point to tune in playtesting.

## The short version

- **Five rarities**, shared with all items: Basic, Common, Uncommon, Rare and Legendary, plus **Unique** for items from events or other unique sources (no MVP weapon is Unique yet).
- **Weight is the price of power.** Higher tiers hit harder and weigh more; they never lose Hit
  below their type's Simple weapon, because accuracy comes only from the weapon and leveling never
  raises it.
- **Scaling:** every MVP weapon adds Might one-for-one (scaling modifier 1).
- **Every bow is effective against Fliers** (×3 weapon damage), as in `Godot_FE`.
- **No durability**, except per-map uses on some staves (see [Staves](#staves)).
- **Fresh names.** `Godot_FE`'s Iron / Steel / Silver / Killer / Valor ladders are renamed; the
  rarity colour tells the player a weapon's tier, so the name can carry flavour.

## Rarity

| Rarity | Weapons | Armory price | Where it comes from |
|--------|---------|--------------|---------------------|
| Basic | The Simple weapons and Shelter | — | Starting gear and recruits only; never loot or stock |
| Common | 11 (Minor Heal and Rampart included) | 40 | Armory, rewards, chests |
| Uncommon | 20 (Far Ward, Recover and Harm included) | 60 | Armory, rewards, chests |
| Rare | 19 (Sanctuary and Ruin included) | 200 | Armory, events, Ancestral Weapon, rare rewards |
| Legendary | 11, Everwall and Everbloom included (plus the Eye Greatshield) | Never sold | A Large Treasure chest has a 10% chance to hold a Legendary item, one a unit in the army can use, instead of its heirloom: about 3% of runs |

`Godot_FE`'s seven rarities map as Standard → Basic, Common → Common, Uncommon → Uncommon, Rare and
Mythical → Rare, Legendary → Legendary. Its Unique tier (commander signature weapons) is not ported.

Legendary items are deliberately close to unbalanced, like Balatro's legendary jokers: finding one
should change a run.

## Converting from Godot_FE

The vision already reshaped each Simple weapon (e.g. Simple Sword 80 Hit, weight 8, against
`Godot_FE`'s Iron Sword 100 Hit, weight 5). Every other weapon keeps its distance from `Godot_FE`'s
Iron weapon of the same type:

- **Damage, crit, CritX and weight:** `Godot_FE` value + (vision Simple − `Godot_FE` Iron) for that
  type. Crit and weight never go below 0.
- **Hit:** the type's Simple Hit, plus however much the `Godot_FE` weapon out-hit its Iron weapon
  (never less than the Simple Hit).
- **Range:** `Godot_FE`'s, so its range-2 bows reach 2 (see [Bow reach](#bow-reach)).
- **Skill and Luck bonuses:** Skill becomes Hit at 5 Hit per point ([items.md](items.md)); Luck is
  dropped. Strength and Magic bonuses become Might.
- **Durability** is dropped.

| Type | Damage | Hit (Simple) | Crit | CritX | Weight |
|------|--------|--------------|------|-------|--------|
| Sword | +0 | 80 | +0 | +0 | +3 |
| Axe | +2 | 65 | +0 | +0 | +5 |
| Lance | +0 | 80 | +0 | +0 | +4 |
| Bow | +0 | 100 | +0 | +0 | +0 |
| Dagger | −1 | 100 | −10 | +1 | +0 |
| Gauntlets | +0 | 100 | +0 | +0 | −2 |
| Anima | +0 | 80 | +0 | +0 | +0 |
| Holy | +0 | 100 | −5 | +0 | +0 |
| Dark | +0 | 80 | +0 | +0 | +0 |

Profiles follow each weapon's flavour (game-vision.md); daggers are spread across the profiles, so
each dagger's profile picks its rule (Smash, Slip or Steadfast;
[profiles-and-defense.md](profiles-and-defense.md)).

**Crit multiplier by type** (December 1, 2026): a crit multiplies the full attack by **×2, or ×3
for a dagger**, set by the weapon type, not by each weapon: weapons and prefixes carry no CritX of
their own. The CritX column above records how the old per-weapon values were converted; the
"Crit ×" column in the tables below is the type's multiplier. Weapons that leaned on a high CritX
(Kukri, Sanguis, Mandate, Deliverance, the Short Bow) keep their identity through crit chance and
effects. Mandate keeps its 5 crit chance and crits ×2, to tune at the playtest (P19 question 14).

## Basic

The nine Simple weapons and the Shelter staff, as listed in
[game-vision.md](game-vision.md#weapons-and-equipment). The Simple Bow is effective against
Fliers, like every bow.

## Bow reach

Decided November 29, 2026 (user, RF-057): at 2–3 every bow out-ranged every melee threat at
little cost, so **bows reach 2**, as in `Godot_FE`: the Simple Bow (the Crossbowman's too),
Hunter's Bow, Recurve Bow, Steppe Hornbow and Ebonflight. The Short Bow (1–2) and the Dragonslayer
Bow (3–5) keep their ranges. Reaching 3 now costs something:

- **The Long Bow** reaches 2–3 at a lower Hit (85, the user's value, under the port rule's floor
  of 100) and a heavier weight than its tier's other bows.
- **Bowyer's String** (an Uncommon heirloom, [heirlooms.md](heirlooms.md#uncommon-11)) gives Your
  Units' bows a longest range of at least 3. It never shortens a range and doesn't stack with the
  Long Bow, which stays 2–3; the Short Bow becomes 1–3 and the Dragonslayer Bow stays 3–5.
- **The Short Quiver** ([items.md](items.md#equipment)) turns a bow's range into 1–2; with
  Bowyer's String, 1–3.

A bow's longest range is also where the Archer's Volley (+2 damage at maximum range) applies, so a
plain bow at 2 always has it; with the Long Bow or Bowyer's String it needs range 3.

## Monster

Decided November 25, 2026 (user, RF-052): a weapon type for a non-humanoid enemy's natural attack
(fangs, claws, a stone fist, a slime's tendril). **Enemies only**: no player unit type, starting
army or weapon prefix names it, and the content test fails any that does.

- **As simple as a weapon gets:** Hit, profile, range, AtkX and Crit. **Dmg 0**, no weight,
  no effects, no effectiveness; scaling stays Might × 1, so the unit's Might is its damage.
- **Profile:** Nimble, Balance, Power or None, by the creature, which gives it that profile's rule.
- **Normal values:** one attack, Crit 0, crits ×2 (every non-dagger type's). Edge cases may differ.
- **Basic rarity:** never loot, stock or sold. A Monster weapon has no prefix folder.

The Monster weapons and the creatures that carry them are in
[enemy-roster.md](enemy-roster.md#enemy-only-weapons); the rule for every creature is its
[Non-humanoid enemies](enemy-roster.md#non-humanoid-enemies) section.

## Enemy-only weapons

Decided November 29, 2026 (user, the goblin design pass): two humanoid weapons only enemies carry,
of ordinary types, so the profile rules and every weapon rule apply to them. Both are **Basic**: never
loot, stock or sold, and no player unit type or starting army names them.

| Weapon | Type | Dmg | AtkX | Profile | Range | Hit | Crit | Crit × | Weight | Effective vs | Carried by |
|--------|------|-----|------|---------|-------|-----|------|-------|--------|--------------|------------|
| War Lute | Sword | 5 | 1 | Nimble | 1 | 80 | 0 | 2 | 8 | — | The Warcaller (RF-061): the Simple Sword's numbers; the user's art is a guitar |
| Sapper's Wrench | Axe | 7 | 1 | Power | 1 | 80 | 0 | 2 | 10 | Breakable objects | The Sapper (RF-043) |

**Effective against breakable objects:** the Wrench names the `breakable` tag, which no unit
carries: it counts against any map object of a breakable kind (wooden and stone debris, powder
kegs), by its kind, so its weapon damage counts three times there, as a bow's does against a
Flier. Against a unit it is a plain axe.

## Staves

Using a staff is the unit's action. Block and heal staves target an ally; attack staves target an
enemy. Decided October 24, 2026: **more Block, fewer heals**, a few tightly limited attack staves,
and stubs for status staves. Every staff and weapon has a range: 0 means the user's own tile, and
an area staff such as Everwall acts around it.

| Staff | Rarity | Kind | Effect | Range | Uses | Weight |
|-------|--------|------|--------|-------|------|--------|
| Shelter | Basic | Block | Target ally gains 3 + Might Block | 1 | Unlimited | 0 |
| Rampart (new) | Common | Block | Target ally gains 5 + Might Block | 1 | Unlimited | 1 |
| Far Ward (new) | Uncommon | Block | Target ally gains 3 + Might Block | 1–3 | Unlimited | 1 |
| Sanctuary (new) | Rare | Block | Target ally and every ally adjacent to it gain 3 + Might Block | 1–2 | 2 per map | 2 |
| Everwall (new) | Legendary | Block | Every ally within 3 tiles of the user gains 5 + Might Block | 0 (self) | 1 per map | 3 |
| Minor Heal (`Godot_FE` Minor Heal) | Common | Heal | Target ally heals 5 + Might HP | 1 | 3 per map | 0 |
| Recover (`Godot_FE` Recover) | Uncommon | Heal | Target ally heals 15 + Might HP | 1 | 1 per map | 3 |
| Everbloom (`Godot_FE` Everbloom) | Legendary | Heal | Target ally heals to full | 1–10 | 1 per map | 7 |
| Harm (`Godot_FE` Harm) | Uncommon | Attack | An attack: 15 damage + Might, Magic, profile None, 100 Hit | 1–2 | 2 per map | 10 |
| Ruin (`Godot_FE` Harm, its Mythical version) | Rare | Attack | An attack: 20 damage + Might, Magic, profile None, 85 Hit | 1–4 | 1 per map | 15 |
| Hex, Slumber, Fetter | — | Status | **Stubs:** each will apply one status effect once status effects exist (after the MVP) | — | — | — |

- **Block staves** are the everyday support tool, so the low tiers have unlimited uses. Block given
  on the player phase lasts until that unit's side refreshes at its next Phase Start.
- **Heal staves** are few and limited because HP carries over between combats; uses refresh at the
  start of every combat. `Godot_FE`'s Minor Heal was unbreakable; limiting it stops stalling the
  last enemy to heal everyone for free. `Godot_FE`'s Heal and Imbue are cut.
- **Attack staves** are rare and limited to 1–2 uses a map. They never counterattack (as in
  `Godot_FE`): a unit holding one can't strike back when attacked.
- Weights follow the conversion (`Godot_FE` staff weight − 5); new staves have first-pass weights.

## Common

| Weapon (`Godot_FE`) | Type | Profile | Dmg | AtkX | Range | Hit | Crit | Crit × | Weight | Effect |
|---------------------|------|---------|-----|------|-------|-----|------|-------|--------|--------|
| Gladius (Short Sword) | Sword | Nimble | 3 | 1 | 1 | 100 | 15 | 2 | 8 | — |
| Woodsman's Axe (Slim Axe) | Axe | Nimble | 8 | 1 | 1 | 80 | 5 | 2 | 12 | — |
| Throwing Hatchet (Hatchet) | Axe | Power | 6 | 1 | 1–2 | 70 | 0 | 2 | 10 | — |
| Ash Spear (Slim Lance) | Lance | Nimble | 4 | 1 | 1 | 85 | 0 | 2 | 8 | — |
| Javelin (was the Pilum; shared with enemies, the Raider carries it) | Lance | Balance | 5 | 1 | 1–2 | 80 | 0 | 2 | 9 | — |
| Hunter's Bow (Reinforced Bow) | Bow | None | 9 | 1 | 2 | 100 | 0 | 2 | 5 | Effective vs Flier |
| Butcher's Knife (Knife) | Dagger | Power | 6 | 1 | 1 | 100 | 0 | 3 | 9 | — |
| Brass Knuckles | Gauntlets | None | 1 | 3 | 1 | 120 | 15 | 2 | 6 | — |
| Earthsplitter (Earth Split) | Anima | Balance | 13 | 1 | 1–2 | 90 | 0 | 2 | 12 | — |

## Uncommon

| Weapon (`Godot_FE`) | Type | Profile | Dmg | AtkX | Range | Hit | Crit | Crit × | Weight | Effect |
|---------------------|------|---------|-----|------|-------|-----|------|-------|--------|--------|
| Arming Sword (Steel Sword) | Sword | Nimble | 8 | 1 | 1 | 80 | 0 | 2 | 13 | — |
| Rapier | Sword | Nimble | 6 | 1 | 1 | 80 | 10 | 2 | 8 | Effective vs Armored |
| Sabre | Sword | Balance | 9 | 1 | 1 | 80 | 0 | 2 | 14 | Effective vs Mounted |
| Bearded Axe (Steel Axe) | Axe | Power | 15 | 1 | 1 | 65 | 0 | 2 | 20 | — |
| Halberd | Axe | Balance | 12 | 1 | 1 | 65 | 0 | 2 | 20 | Effective vs Mounted |
| Hand Axe | Axe | Power | 9 | 1 | 1–2 | 65 | 0 | 2 | 17 | — |
| Boar Spear (Steel Lance) | Lance | Balance | 11 | 1 | 1 | 80 | 0 | 2 | 17 | — |
| Heavy Lance | Lance | Power | 11 | 1 | 1 | 80 | 0 | 2 | 18 | Effective vs Armored |
| Recurve Bow (Steel Bow) | Bow | None | 12 | 1 | 2 | 100 | 0 | 2 | 10 | Effective vs Flier |
| Short Bow | Bow | None | 5 | 1 | 1–2 | 100 | 15 | 2 | 3 | Effective vs Flier |
| Long Bow | Bow | None | 5 | 1 | 2–3 | 85 | 0 | 2 | 9 | Effective vs Flier |
| Rondel (Steel Dagger) | Dagger | Balance | 5 | 1 | 1–2 | 100 | 0 | 3 | 5 | — |
| Armorbreaker | Dagger | Power | 4 | 1 | 1–2 | 100 | 0 | 3 | 8 | Effective vs Armored |
| Cestus (Steel Fist) | Gauntlets | None | 4 | 2 | 1 | 100 | 0 | 2 | 4 | — |
| Wind | Anima | Balance | 1 | 2 | 1–2 | 90 | 0 | 2 | 3 | Effective vs Flier |
| Mandate | Holy | Nimble | 1 | 2 | 1–2 | 100 | 5 | 2 | 4 | — |
| Fiend Fire | Dark | Power | 8 | 1 | 1–2 | 80 | 0 | 2 | 7 | — |

## Rare

`Godot_FE`'s Mythical weapons are marked **M**. Every Rare weapon costs 200 (one price per rarity per kind).

| Weapon (`Godot_FE`) | Type | Profile | Dmg | AtkX | Range | Hit | Crit | Crit × | Weight | Effect |
|---------------------|------|---------|-----|------|-------|-----|------|-------|--------|--------|
| Starforged Blade (Silver Sword) | Sword | Nimble | 13 | 1 | 1 | 80 | 0 | 2 | 11 | — |
| Heartseeker (Killer Sword) | Sword | Nimble | 8 | 1 | 1 | 80 | 30 | 2 | 8 | — |
| Twin Fang (Valor Blade) **M** | Sword | Nimble | 9 | 2 | 1 | 80 | 0 | 2 | 15 | — |
| Dark Sword **M** | Sword | Power | 12 | 1 | 1–2 | 80 | 0 | 2 | 15 | Deals Magic damage. Hit dealt: heals the attacker for half the damage it deals to HP |
| Headsman's Axe (Silver Axe) | Axe | Power | 17 | 1 | 1 | 65 | 0 | 2 | 17 | — |
| Tomahawk **M** | Axe | Power | 15 | 1 | 1–2 | 65 | 5 | 2 | 19 | — |
| Wyvern Pike (Silver Lance) | Lance | Balance | 15 | 1 | 1 | 80 | 0 | 2 | 14 | — |
| Spear **M** | Lance | Balance | 13 | 1 | 1–2 | 80 | 5 | 2 | 14 | — |
| Steppe Hornbow (Silver Bow) | Bow | None | 15 | 1 | 2 | 100 | 0 | 2 | 6 | Effective vs Flier |
| Dragonslayer Bow **M** | Bow | None | 18 | 1 | 3–5 | 100 | 0 | 2 | 15 | Effective vs Flier |
| Whisperknife (Silver Dagger) | Dagger | Nimble | 11 | 1 | 1–2 | 100 | 5 | 3 | 6 | — |
| Stiletto (Killer Dagger) | Dagger | Nimble | 7 | 1 | 1–2 | 100 | 30 | 3 | 9 | — |
| Kukri **M** | Dagger | Power | 1 | 1 | 1–2 | 105 | 25 | 3 | 9 | Crit dealt: that hit ignores armor and Block |
| Ogre Knuckles (Silver Fist) | Gauntlets | None | 6 | 2 | 1 | 100 | 5 | 2 | 4 | — |
| Torrent | Anima | Balance | 10 | 1 | 1–3 | 90 | 30 | 2 | 10 | — |
| Lumen **M** | Holy | Nimble | 15 | 1 | 1–2 | 100 | 25 | 2 | 14 | — |
| Life Tap | Dark | Power | 10 | 1 | 1–2 | 80 | 0 | 2 | 14 | Hit dealt: heals the attacker for the damage it deals to HP |

Life Tap's `Godot_FE` data is ambiguous: its `specials` list says lifesteal (`VAMPYRIC`), but its
attached effect (value 6, weight 100) reads as "can only attack once" in the other effect enum. It
is ported as full lifesteal, matching its name and its `VAMPYRIC` flag.

## Legendary

Nearly unbalanced on purpose. Never sold, never a reward; see [Rarity](#rarity).

| Weapon | Type | Profile | Dmg | AtkX | Range | Hit | Crit | Crit × | Weight | Effect |
|--------|------|---------|-----|------|-------|-----|------|-------|--------|--------|
| Colossus | Axe | Power | 27 | 1 | 1 | 65 | 20 | 2 | 25 | Equipped: +20 HP, +5 DEF, +5 CON |
| Zweihander | Sword | Power | 22 | 1 | 1 | 100 | 20 | 2 | 16 | Equipped: +4 MGT, +2 SPD (its old +4 Skill is the +20 Hit) |
| Titan's Will | Lance | Balance | 12 | 1 | 1–2 | 100 | 5 | 2 | 24 | Equipped: +17 HP, +5 MGT, +9 SPD, +4 DEF, +14 RES |
| Ebonflight | Bow | None | 12 | 2 | 2 | 100 | 30 | 2 | 10 | Equipped: +5 SPD. Effective vs Flier |
| Sanguis | Dagger | Nimble | 9 | 2 | 1–2 | 105 | 40 | 3 | 7 | — |
| All-Seeing Hands | Gauntlets | None | 4 | 5 | 1 | 100 | 0 | 2 | 4 | — |
| Mage Blade | Anima | Balance | 16 | 2 | 1 | 80 | 15 | 2 | 20 | — |
| Deliverance | Holy | Nimble | 12 | 1 | 1–2 | 115 | 45 | 2 | 14 | — |
| Abyss Typhoon | Dark | Power | 8 | 3 | 1–2 | 85 | 25 | 2 | 14 | Equipped: +5 MGT |

The Eye Greatshield ([items.md](items.md#equipment)) is the Legendary equipment piece.

## Not ported

Left for later, with their themes free to reuse: the Sword Reaver, Tri-Edge, Tri-Axe and Tri-Pike
(they reversed or tripled the old weapon-type triangle, which no longer exists), Sword Breaker and
Shotel (effective against weapon types), Devil Knuckles (Luck-based backfire), Soul Rip and
Annihilate (defence-negating and no-counter specials), Bolting (siege range), the remaining
Killer and Valor weapons, Great Sword, Great Axe, Great Lance, Great Bow, Heavy Knife,
Kunai, Tanto, Spirit Dagger, Jousting Lance, Warpick, Evil Eye,
Dark Pulse, Ray, Holy Fire, Enchanted Bow and the monster claws. Commander signature weapons
(Dawnbreak and the other four) are not ported.

## Open questions

- **Weight against Constitution:** Uncommon axes and lances weigh 17–20 against Constitution 8–14,
  so their wielders lose a lot of Attack Speed. That is the intended trade-off, but check the Fighter
  and Lancer in playtesting.
- **Balance:** none of these values has been tested.
