# Enemy Roster

The enemy classes in Bandit Bash. It expands the [Enemies](game-vision.md#enemies) section of
game-vision.md, which wins where the two differ.

**Status:** first pass, October 22, 2026. Stats are carried over from `Godot_FE/` as a starting
point and have not been rebalanced. Every number is to be tuned in playtesting.

## The short version

- **12 enemy classes** (14 class files: the Goblin comes in three loadouts) for the MVP's single
  act, in one working faction, the **Goblins** (a
  placeholder name; faction themes are flavor, decided later). The humanoid classes are goblins,
  drawn in the user's own goblin sprites (RF-058); their class names stay.
- Built on [Model 1](game-vision.md#enemy-unit-types): each class has stats and growths, a movement
  type, tags, Stance, a weapon (so every attack has a profile) and a trait in effect text, and
  fights by exactly the player's rules.
- Each class has an **AI behavior** that sets its intent icon and target rule.
- Classes are designed to be **fielded in packs**: a healer with a brute it keeps alive, a hexer
  that strips Stance for a cutthroat that crits, a stonelet in front of crossbows, goblins that
  flank a foe together.
- Several traits are **side-agnostic** (they help or hurt whoever is in the right place), and the
  **AI is ruthless**: it chases kills and ignores friendly fire, so the player can turn enemy tools
  against them.
- **Elites** are ordinary classes plus a [prefix](unit-roster.md#prefixes) and, often, a signature
  move; they are not separate classes.

## Classes

Stats from `Godot_FE/resources/definitions/unit_types/units/<key>/`, mapped to the new stat list the
same way as the [player roster](unit-roster.md#mvp-roster): Might is the old Strength, or the old
Magic for casters.

| Class | Role | `Godot_FE` basis | Weapon (profile) | Movement | Tags | Stance | Base HP/MGT/SPD/DEF/RES/MOV/CON | Growths % HP/MGT/SPD/DEF/RES |
|-------|------|------------------|------------------|----------|------|--------|---------------------------------|------------------------------|
| Cutthroat | Striker | `cutthroat` | Simple Dagger (Nimble) | Mobile | — | 2 | 21/5/5/3/2/4/8 | 90/40/45/22/20 |
| Brute | Heavy hitter | `vandal` | Simple Axe (Power) | Default | — | 2 | 23/7/4/2/2/3/12 | 115/60/35/20/15 |
| Goblin (axe) | Flanker | — (RF-059) | Simple Axe (Power) | Default | — | 2 | 18/6/3/2/1/3/8 | 80/40/35/18/15 |
| Goblin (sword) | Flanker | — (RF-059) | Simple Sword (Nimble) | Default | — | 2 | 18/4/6/2/1/3/8 | 80/40/35/18/15 |
| Goblin (lance) | Flanker | — (RF-059) | Simple Lance (Balance) | Default | — | 2 | 18/5/4/3/1/3/8 | 80/40/35/18/15 |
| Armored Goblin | Counter-guard | — (RF-059, RF-060) | Simple Sword (Nimble) | Heavy | Armored | 2 | 22/5/2/6/1/2/12 | 80/40/20/35/15 |
| Sapper | Saboteur | — (RF-043) | Sapper's Wrench (Power) | Default | — | 2 | 16/3/5/2/2/3/7 | 75/30/40/15/15 |
| Crossbowman | Ranged | `crossbowman` | Simple Bow (None, range 2) | Default | — | 2 | 19/6/5/4/1/3/10 | 75/40/35/22/18 |
| Stonelet | Tank | `ward` | Stone Fists (None, Monster) | Heavy | Armored | 3 | 25/5/2/3/1/2/14 | 70/25/28/45/10 |
| Hedge Healer | Healer | `healer` | Minor Heal staff (None) | Default | — | 2 | 12/8/5/1/7/3/5 | 50/40/30/8/35 |
| Hexer | Debuffer | `shaman` | Dark (Shade) (Power, Magic) | Default | — | 2 | 17/8/3/3/4/3/12 | 75/65/22/18/30 |
| Warcaller | Battle bard | — (RF-061) | War Lute (Nimble) | Default | — | 2 | 24/6/5/4/3/3/10 | 80/45/35/25/20 |
| Raider | Trampler | `axe_cavalier` | Javelin (Balance) | Mounted | Mounted | 2 | 21/6/4/5/1/4/12 | 85/40/27/25/10 |
| Hound | Pack beast | `flesh_prowler` | Fangs (Nimble, Monster) | Mobile | — | 2 | 20/7/6/1/0/4/10 | 70/30/45/5/8 |

**Stance floor (December 1, 2026):** every class has at least 2 Stance, so the attacker's first
hit can't Expose a target before its counter turn (game-vision.md, Off-balance). The classes that
had 1 were raised to 2, and so were the Bloodhound and the Hex Matron built on them.

The Goblin is one class in three loadouts, three class files (`goblin_axe`, `goblin_sword`,
`goblin_lance`) all shown as "Goblin" and sharing Flank. The goblin classes' stats are the user's
(the goblin design pass, November 29, 2026, RF-059, RF-061, RF-043), with no `Godot_FE` basis;
the Armored Goblin's and the Sapper's growths were the build's proposals, confirmed (P05 questions
66 and 67). MOV is by
movement type, as for every class (Heavy 2, Default 3, Mobile and Mounted 4; RF-054). The Duelist is retired: the Armored Goblin takes every slot it
had (RF-060).

Profiles and their rules ([profiles-and-defense.md](profiles-and-defense.md)): Nimble 5 (Slip),
Balance 2 (Steadfast), Power 4 (Smash), None 3 (the healer, whose staff never attacks; the
Crossbowman, whose Simple Bow is None like every player bow and reaches only 2
([weapons.md](weapons.md#bow-reach)); and the Stonelet, whose Stone Fists carry no profile rule:
its DEF, which is its armor, not its weapon, is what the player has to read).

The Stonelet and the Hound are [non-humanoid](#non-humanoid-enemies): their Monster weapons deal no
damage of their own, so their Might is their damage. The Stonelet's DEF and damage come mostly from
its trait: base DEF 3 and +2 per point of current Stance, Might 5 and +1 damage per point. That is
DEF 9 and Attack 8 at full Stance 3, then 7 and 7, 5 and 6, and 3 and 5 when Exposed. Both fall as
Stance is stripped and return with the refresh at its side's Phase Start. The Hound's Might 7 is
the old Fangs' 3 damage folded into its 4, so each of its two bites deals what it did.

## Traits, behavior and intent

| Class | Trait | AI behavior | Target rule (shown with its intent) |
|-------|-------|-------------|-------------------------------------|
| Cutthroat | **Backstab:** +2 damage against Exposed foes | Aggressive | Exposed foes first, then lowest HP. The only enemy that loots: with no attack worth taking, it opens a chest or searches a searchable to deny it, and drops what it took when defeated ([map-objects.md](map-objects.md#enemy-ai)) |
| Brute | **Cleave:** Hit dealt: every other unit adjacent to the Brute, friend or foe, takes 2 splash damage | Aggressive | Nearest foe it can hit; swings even with its own allies beside it |
| Goblin (all three) | **Flank:** While the target is adjacent to another ally of this unit: +2 damage | Aggressive | Nearest foe it can hit |
| Armored Goblin | **Shield Up:** Before Combat, while it is the defender: gain 3 armor for that exchange (the Duelist's Riposte; anything gained at Before Combat lasts only for that exchange) | Guard | Holds its ground; attacks only foes that come within reach |
| Sapper | **Sabotage:** This unit can use an object once a turn, using an object does not take its action. The only enemy that works levers, Braziers, Passages and kegs; it sets off a powder keg from beside it as an object use (a rule of its turn, not in the text) | Saboteur | Objects that catch the most foes first, then the nearest foe: kills first; then the object use that catches the most of your units (a keg's blast, a Brazier's light, a lever that lengthens your route to a Seize or Defend tile), and its attack after from that tile; then the nearest foe it can hit, a Passage taken if that reaches one. See [The Sapper](#the-sapper) |
| Crossbowman | **Steady Aim:** while it hasn't moved this turn: +10 Hit | Hold | Lowest Defense in range; moves only if nothing is in range |
| Stonelet | **Bedrock**: +2 DEF and +1 damage per point of current Stance | Guard | Stays next to its pack's back-line ally |
| Hedge Healer | **Field Dressing:** Healed an ally: that ally gains 1 Stance | Support | Heals the most wounded ally; keeps away from your units |
| Hexer | **Curse:** Hit dealt: the target and every unit adjacent to it, friend or foe, but the Hexer itself, lose 1 Stance | Skirmisher | The foe whose curse catches the most player units, even if allies are caught too |
| Warcaller | **Battle Songs**: two songs it sings when it lands a hit, to adjacent allies only, alternating by turn and opening on the first. **War Song** (odd turns): +3 damage until the end of that ally's next attack. **Blade Ward** (even turns): 4 Block | Aggressive (front line) | Fights beside the most allies: kills first, then the attack from the tile beside the most allies; with no attack, it advances with its pack. Its intent names the song its next hit sings |
| Raider | **Trample:** while it moved 3+ tiles this turn, Hit dealt: every other unit adjacent to the target, friend or foe, but the Raider itself, takes 3 splash damage | Skirmisher | Any foe it can defeat this turn, splash included; otherwise back-line foes, whoever stands next to them |
| Hound | **Pack:** +2 damage per adjacent ally | Aggressive | Lowest HP; moves with its pack |

- Signature moves are for elites and mini-bosses; no regular class has one. The Warcaller's songs
  replaced its War Horn (RF-061): a turn is a player phase and the enemy phase after it, so a
  counter-hit in the player phase sings the song its intent shows for the enemy phase.
- No trait uses status effects, matching the player's MVP traits.
- Debuffs work through Stance and Block, which already exist: the Hexer strips Stance so crits can
  land, and Exposed is the debuff.
- The Raider was reworked from "Hit and Run" (a copy of the player Freewing's Skirmisher) into a
  trampler whose charge splashes everyone near its target.

## Side-agnostic effects

Four enemy traits help or hurt **whoever is in the right place**, friend or foe (the
[Any Unit](effect-triggers.md#scopes) scope). The AI uses them at full strength regardless of who
else is caught, so a player who reads the board can turn them around:

| Trait | What the enemy wants | How the player outplays it |
|-------|----------------------|----------------------------|
| Brute's **Cleave** | Splash every unit around the Brute | Fight the Brute where its own allies stand next to it; they take the splash |
| Stonelet's **Bedrock** | A wall of DEF (armor) in front of its back line that hits harder the more Stance it holds; a hit its armor fully absorbs costs it no Stance | Strip its Stance without reaching HP (a Nimble hit's Slip, the Shatter rune, or its own Hexer's Curse on a foe beside it), smash its armor with Power, or land a hit strong enough to get through; each Stance lost takes 2 DEF and 1 damage until its next Phase Start |
| Hexer's **Curse** | Strip Stance from a clump of your units | Keep its allies next to your target, so the curse makes them Exposed for your crits |
| Raider's **Trample** | Splash around its target after a charge | Make it charge a target with its own allies beside it |

Every one of these is telegraphed: the intent shows which effect is coming, and the danger zone
shows splash and aura areas, so outplaying the AI is a matter of reading, not luck.

**Splash damage** is flat damage to everyone in an area. It isn't an attack: there is no hit roll,
no Mitigation and no crit, and it never costs Stance. Block absorbs it, so Block protects against
Cleave and Trample (see [effect-triggers.md](effect-triggers.md)).

## The Sapper

Decided November 29, 2026 (user, RF-043); built in EN24. The Sapper is the only enemy that works
map objects, as the Cutthroat is the only one that loots, so a map with no Sapper has no lever race
([map-objects.md](map-objects.md#enemy-ai)).

- **Its turn:** move, use an object, then act from where the use left it: attack, or use a second
  object as its action (the far end of a Passage). It never attacks and then uses an object, and it
  never moves after its use. Its first use each turn is free (the Sabotage trait); a second takes
  its action.
- **What it works:** levers, Braziers, Passages and powder kegs. A keg is set off from beside it as
  an object use, with no attack; the Sapper stands in its blast, so it takes the keg's splash too
  (10, 20 or 30 by [tier](map-objects.md#powder-keg-tiers)).
- **The Saboteur behavior:** kills first (its attack, a keg's blast, or the attack after a use);
  then objects: a keg whose blast catches any of your units (for damage alone, whatever its own side
  loses), a lit Brazier whose light holds one of your units, a lever whose pull lengthens one of
  your units' routes to a Seize or Defend tile, and a Passage when an attack or an object waits at
  its far end; then its attack, as the nearest foe it can hit; then it advances. Among object uses,
  the one that catches the most of your units, then the damage of the attack after it.
- **Telegraphed:** its intent shows the object and, after it, the attack it makes from there; the
  danger zone shows a keg's blast, the doors its levers can move, and the foes a Passage puts in
  its reach.
- **Once the darkness arrives** it plays Aggressive like every enemy: it attacks, still works a
  lever or a Brazier when nothing is in reach, and blows a keg only by attacking it to kill.

## Ruthless AI

Enemies play to kill:

- **Kills first:** an enemy that can defeat a player unit this turn (with its attack, its splash, or
  both) does so, ahead of its behavior's normal target rule.
- **No fear of friendly fire:** collateral damage to its own side never stops an enemy. It will
  Cleave, Trample or Curse through its allies if that gets a kill or the best value.
- **No self-preservation tricks:** enemies don't hold back to protect each other's Block, Stance or
  auras; only the Hedge Healer keeps its distance, because that is its job.
- **Readable:** intents always reflect this. When a kill is available, the intent shows the kill
  target, so the player can see the threat coming and deny it.

## Non-humanoid enemies

Decided November 25, 2026 (user; RF-052 and RF-056 in rebalance-and-features.md). The rule for every
creature, now and later:

- **Its weapon is as simple as a weapon gets.** A creature carries a
  [Monster](weapons.md#monster) weapon with only Hit, profile (Nimble, Balance, Power or None),
  range, AtkX and Crit (its crit multiplier is ×2, by weapon type). Dmg is 0; there is no weight,
  no effect and no effectiveness.
- **Its combat numbers come from its stats, not its gear.** Its Might is its damage (through the
  weapon's scaling, Might × 1), its DEF and RES are its own, and it carries no equipment. What makes
  it different is its stats and its trait.
- **Normal values:** one attack, Crit 0, crits ×2, as the Simple weapons. Edge cases may differ: the
  Hound's Fangs bite twice.
- **Enemies only.** No player unit type, starting army or weapon prefix names a Monster weapon or
  the type; the content test fails any that does.

## Enemy-only weapons

| Weapon | Type | Dmg | AtkX | Profile | Range | Hit | Crit | Crit × | Weight | Note |
|--------|------|-----|------|---------|-------|-----|------|--------|--------|------|
| Fangs | Monster | 0 | 2 | Nimble | 1 | 90 | 0 | 2 | 0 | The Hound's and the Bloodhound's: two bites a turn |
| Stone Fists | Monster | 0 | 1 | None | 1 | 75 | 0 | 2 | 0 | The Stonelet's and the Stone Golem's. No profile, so no profile rule |
| War Lute | Sword | 5 | 1 | Nimble | 1 | 80 | 0 | 2 | 8 | The Warcaller's: the Simple Sword's numbers (RF-061; the user's art is a guitar). Its songs are the Warcaller's trait, not the lute's |
| Sapper's Wrench | Axe | 7 | 1 | Power | 1 | 80 | 0 | 2 | 10 | The Sapper's (RF-043): effective (×3 weapon damage) against breakable objects, powder kegs and debris, never against a unit |

No `Godot_FE` basis. The Fangs were a gauntlet-like weapon with Dmg 3 and CritX 2; on the Monster
type their 3 damage moved into the Hound's Might (4 → 7), so each bite deals what it did. The Stone
Fists keep the Shieldbearer's old Shieldmace's Hit 75, range 1 and profile None; its Dmg 4 moved
into the Stonelet's Might (1 → 5) and the Iron Shield's +2 DEF into its DEF (1 → 3). The War Lute
and the Sapper's Wrench are humanoid weapons only enemies carry: Basic, so no pool, shop or reward
offers them. The other classes carry the player's weapons (the Goblins and the Armored Goblin
Simple weapons, the Crossbowman a Simple Bow, the Raider the shared Javelin), so player knowledge
transfers. Enemy weapons and staves never run out; unique traits and signature moves have limited
uses. Enemies don't drop loot in the MVP.

## Packs

Standard combats field 3–5 enemies. Classes appear in packs whose parts cover each other. Every
pack has a basic and a hard variant, each sized to its step (3 / 4 / 5), and each key combat draws
the key pack built around its mini-boss; the full lists are in [enemy-packs.md](enemy-packs.md).
The basic packs at step 1, with their puzzles:

| Pack | Units | How it works |
|------|-------|--------------|
| Stone and Bolt | Stonelet, 2 Crossbowmen | The Stonelet stands beside the crossbows as a wall of DEF; they stand still for Steady Aim. Strip its Stance before you push through it |
| Hex and Knife | Hexer, 2 Cutthroats | The Hexer strips Stance; Cutthroats crit the Exposed target with Backstab |
| Field Hospital | Hedge Healer, Brute, Stonelet | The healer keeps the Brute fighting; the Stonelet guards the healer, and a heal on it gives back 1 Stance through Field Dressing, and with it 2 DEF and 1 damage |
| War Band | Warcaller, Brute, Hound | The Warcaller fights beside the Brute and the Hound: each hit it lands gives them +3 damage on odd turns and 4 Block on even ones |
| Hunting Party | Raider, 2 Hounds | The Hounds swarm a target; the Raider charges in and Tramples it, Hounds and all |
| Goblin Mob | Goblin (axe), Goblin (sword), Goblin (lance) | Goblins flank a foe together for +2 each; an Armored Goblin joins at step 2 and a Sapper at step 3 |

The player's counterplay is built in: kill the healer or the Hexer first, break up a pack so Pack
and Flank fall off, strip the Stonelet's Stance before hitting it, bait the Armored Goblin with a
unit that out-ranges it, kill the Warcaller before it sings to its line, and turn the
[side-agnostic effects](#side-agnostic-effects) against the pack that brought them. Packs that
cluster (War Band, Hunting Party) are the most exposed to their own Cleave and Trample.

## Elites

An elite is any class plus a prefix (rolled per [difficulty](game-vision.md#run-structure); on
Normal, elites and bosses only) and usually a signature move. A Defeat the Leader map's leader is
an elite. Examples, first pass:

- **Brigand Captain:** an elite Brute with "every 3rd Phase Start this combat: Command, every ally
  gains 1 Stance, even above its maximum".
- **Bloodhound:** an elite Hound with "Defeated an enemy: may move again".

## Mini-bosses and the boss

Decided October 23, 2026. All are elites built on the classes above (Model 1): no new rules
engine, just a prefix, a signature move and a role.

**Mini-bosses.** Every key combat fields one, drawn from these four by the run's seed, never
repeating in a run. Four mini-bosses for 2–4 key combats is deliberate variety: each is a different
puzzle, to learn which are fun. Their escorts are in [enemy-packs.md](enemy-packs.md#pack-lists):
the Brigand Captain's, the Hex Matron's and the Stone Golem's field an Armored Goblin where the
Duelist stood (RF-060).

| Mini-boss | Built on | Signature move (telegraphed as its intent) | The puzzle |
|-----------|----------|---------------------------------------------|------------|
| Brigand Captain | Brute | Every 3rd Phase Start this combat: Command, every ally gains 1 Stance, even above its maximum | Command comes after the refresh, so its pack holds one Stance over its maximum until their next Phase Start: every break takes an extra hit. Strike between Commands, or take the Captain first |
| Bloodhound | Hound | Defeated an enemy: may move again | Never leave a wounded unit in its reach |
| Hex Matron | Hexer | Every 3rd Phase Start this combat: Hex Storm, every unit within 2 tiles of its target, friend or foe, but the Hex Matron itself, loses 1 Stance | Bait it into catching its own pack, then crit them |
| Stone Golem | Stonelet (a big one: keeps Bedrock, the Stone Fists and the Stonelet's stats, gear folded in) | Every 2nd Phase Start this combat: Fortify, adjacent units, friend or foe, gain 4 Block and Steadfast until Phase End | Strip its Stance to open up its DEF, then break the formation, or stand in the wall and share it |

**The boss: the Powder Baron.** The MVP's one boss. The boss map is fully scripted (fixed enemies, placement
and scripted beats), a developed level of 15–20 minutes; key maps field the key pack built around
their mini-boss ([enemy-packs.md](enemy-packs.md#pack-lists)).

- **Unit:** an elite Brute at level 8 with a +2 prefix and the **Unshovable** trait. It holds the
  throne (Guard behavior) and fights by every normal rule, Cleave included.
- **Signature, Keg Barrage:** every 2nd enemy phase, the Baron throws a powder keg onto a tile within
  5 tiles, shown as its intent one phase ahead. It picks the tile that would catch the most player
  units, whatever its own side loses (ruthless AI).
- **The kegs** are normal [Powder Kegs](map-objects.md#new-objects) of
  [tier 2](map-objects.md#powder-keg-tiers) (10 HP; 20 splash within 1 tile; they chain) with a lit
  fuse: each explodes at the end of the 2nd enemy phase after it lands, or
  sooner if anything hits it, splash or the darkness included. Either side can detonate one early.
- **How it changes the map:** the arena fills with hazards both sides can use. Throwing the
  Baron's own kegs back at its guards is the intended outplay.
- **The darkness:** the boss's tile is the drain. Once the throne floods, it stops healing the Baron
  and the darkness wears it down, so outlasting it is a valid, slow plan.
- **First pass:** the 2-phase cadence, 5-tile reach and 2-phase fuse are starting values to tune.

## Open questions

- **Faction:** the Goblins' real name and theme, and later factions.
- **Balance:** none of these stats have been tested against the new combat rules.
