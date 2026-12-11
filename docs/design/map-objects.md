# Map Objects

The things placed on a map that units interact with: `Godot_FE/`'s map entities, carried over and
made neutral, plus new objects. Player units use them to change the battlefield; among enemies
the Sapper works them and the Cutthroat loots, as hard as the player can
([ruthless AI](enemy-roster.md#ruthless-ai)).
[game-vision.md](game-vision.md#combat-maps) wins where the two differ.

**Status:** second pass, October 22, 2026, rebuilt from `Godot_FE/scripts/combat/entities/` and the
entity data of its levels. Every number is to be tuned in playtesting.

**Objects are not terrain.** Terrain is the ground itself: its movement cost, avoid and DEF/RES
armor bonus (forts, thrones, forests; see [unit-roster.md](unit-roster.md#movement-and-tags)). An
object sits on a tile and is used, broken or triggered. Terrain ideas that came up here are listed
under [Terrain candidates](#terrain-candidates).

## The short version

- **Neutral:** every object works for whoever uses it. None belongs to a side.
- **Using one is the unit's action** for the turn (after moving), unless it is triggered by damage;
  the Sapper's first use each turn is free ([enemy-roster.md](enemy-roster.md#the-sapper)).
- **Among enemies, only Sappers work objects** (levers, Braziers, Passages, kegs) and only
  Cutthroats loot.
- **Breakable objects** have HP, Defense and Resistance like `Godot_FE`'s entities: units attack
  them, they never counter, and splash damages them.
- **Telegraphed:** hovering shows an object's area and effect; if an enemy can use one this turn,
  the effect shows in the danger zone and the enemy's intent.
- **Placed from candidates:** maps author candidate spots; the run's seed picks which objects
  appear, like darkness sources.

## Carried over from Godot_FE

| Object | `Godot_FE` | Here |
|--------|-----------|------|
| **Chest** | Key opens it; loot rolled at load | A Key (any unit), or a Lockpick in a lock picker's hands (the Thief), opens it; loot rolled from the run's seed. A Cutthroat can open one too and carries its loot until defeated, then drops it, so chests become a race |
| **Door** | Key or lever opens it; can span several tiles | Same. Locked doors block the darkness. Doors on a lever group can also be closed again (below). Fliers fly over a closed door outdoors, but not indoors ([below](#doors-and-fliers)) |
| **Lever** | Opens every door in its group | **Toggles** its group open or closed, for anyone who pulls it: both sides can seal or open a route |
| **Searchable** | "Search": house, food shelf, book shelf, weapon rack, each with a loot table | Keeps all four. A **house** gives 15–25 gold or one consumable, plus the personal-XP bonus (the vision's "looting houses"): gold is paid at once, and a consumable becomes a pick of consumables at the combat's end; a **food shelf** gives an [ingredient](items.md#consumables); a **book shelf** gives a rune; a **weapon rack** adds a weapon pick at the combat's end (RF-089, December 10, 2026). One search each; a Cutthroat can search one first to deny it, and drops what it took when defeated |
| **Debris** | Wooden (25 HP, 0 DEF/RES) or stone (35 HP, 5 DEF/RES); destroyed by attacking it | Same values. Destroying it restores the terrain beneath and opens a lane for both sides. The darkness erodes it |
| **Breakable wall** | Cracked wall; being replaced by debris | Folded into debris |
| **Passage** | "Movement" entity, declared but never built: moves a unit to a target tile | Built: a linked pair (stairs, a tunnel, a ladder). A unit on one end can use it to arrive at the other end, if it is free. Both sides can take the shortcut |

## New objects

| Object | How it's used | Effect |
|--------|---------------|--------|
| **Powder Keg** | Breakable (10 HP, 0 DEF/RES): any hit, any splash, or the darkness eroding it; a Sapper beside it also sets it off as an object use, with no attack | Explodes: splash damage by its [tier](#powder-keg-tiers) (10, 20 or 30) to every unit within 1 tile, friend or foe, and destroys adjacent breakables. A keg caught in another keg's blast explodes too, at its own tier, so kegs can chain |
| **Ballista** *(after the MVP)* | A unit next to it uses it | A siege attack: 8 damage, Power, physical, range 2–5, 70 Hit, ignoring the user's Might and weapon; 3 shots per map. It rolls to hit, carries Power's Smash through the damage stages, and can crit an Exposed target |
| **War Drum** *(after the MVP)* | A unit next to it uses it | Every unit within 2 tiles, friend or foe, gains +2 damage until the end of the next phase; then silent for 2 turns |
| **Brazier** | A unit next to it lights or douses it | While lit, tiles within 2 tiles never deepen past Dusk. It is [the darkness](the-darkness.md)'s torch (decided October 23, 2026) |

The Ballista and War Drum are held until after the MVP (decided October 23, 2026) to keep the
number of map rules down: the War Drum duplicates the Warcaller's War Horn, and the Ballista is a
second attack system. Their rules below stay for later.

## Rules

- **Using** an object (Chest, Lever, Searchable, Passage, Ballista, War Drum, Brazier) takes the
  unit's action for the turn, after moving. Chests need a Key, or a Lockpick held by a lock picker,
  in the Pouch; Cutthroats, the only
  enemies that loot, don't.
- **The Sapper** (Sabotage) works objects as no other enemy does: once per turn its use doesn't
  take its action, so it then acts from where the use left it (an attack, or a second object as its
  action); and it sets off a powder keg from beside it as an object use. The rules refuse levers,
  Braziers and Passages to every other enemy. Player units use objects as before.
- **Breaking** an object (Debris, Powder Keg) is an attack on it: the attacker hits its Defense or
  Resistance, the object never counters, and splash damages it.
- **Explosions are splash damage:** no hit roll, Mitigation or crit, no Stance loss; Block absorbs
  them.
- **The darkness:** Debris and Powder Kegs are breakables, so darkness contact counts down and
  breaks them (a keg becomes a timed bomb). Locked doors don't erode. A lit Brazier holds its area
  at Dusk.
- **Thrown kegs** (the Powder Baron's Keg Barrage): a thrown keg is **lit**. It explodes at the end
  of the 2nd enemy phase after it lands, or at its first darkness contact (an authored keg takes 3),
  or sooner if a hit, splash, Spark or a chain sets it off.
- **Trigger:** using an object fires **Object used**, so traits and heirlooms can reward it later.
- **Co-op:** each player's parallel map has its own copy of every object.

## Powder keg tiers

Decided November 30, 2026 (RF-065). A keg has a **tier**, 1 to 3, that sets only its damage: every
tier keeps the 1-tile blast, 10 HP, its triggers and chaining. One keg kind with a tier, not three
kinds.

| Tier | Mark | Splash to each unit in the blast |
|------|------|----------------------------------|
| 1 | I | 10 |
| 2 | II | 20 |
| 3 | III | 30 |

- **Authoring:** the map author names each keg's tier on a `MapMarker` of kind Powder Keg
  (`keg_tier`, 1 to 3). A plain `powder_keg` marker tile is tier 1, so every map laid before tiers
  has tier 1 kegs until it is re-laid. The three-keg limit counts every tier; a tier outside 1 to 3
  fails the map check.
- **Thrown kegs:** the Powder Baron's Keg Barrage throws **tier 2** kegs.
- **Chains:** each keg in a chain splashes at its own tier.
- **The look:** today's sprite tinted per tier, and an I / II / III mark on the token, so colour is
  never the only sign. The hover and the unit detail name the tier beside "Powder Keg" and its
  splash. The user's own sprite per tier replaces the tint later.
- **Saves:** no field holds the tier. An authored keg's comes from its map spot and a thrown keg's
  from being thrown, so a battle save or a co-op snapshot carries nothing new and every copy of the
  map agrees.

## Doors and fliers

Decided November 24, 2026 (user, RF-042): whether a closed door stops a flier depends on whether
the map is indoors.

- **Outdoors** (every map for now): a flier flies over a closed door, so a door never locks a
  flier out or shuts one in. It never ends its move on one: a door is a solid object. Every other
  unit is stopped as before, and spiked walls still stop fliers.
- **Indoors:** a map's `is_indoors` flag (`CombatMapDefinition`, off by default; no map sets it
  yet) puts a roof on it, and closed doors stop fliers as they stop every unit.
- **Unchanged either way:** a shove stops at a closed door, so no unit is shoved through or into
  one; a closed door still blocks the darkness; the danger zone still marks the doors a Sapper's
  levers can move, since closing one still stops every other unit and where a flier can stand.
- **What reads movement follows it:** reach, the path check, the move preview, enemy reach and
  intents, the danger zone, a lever's effect on a route (a Sapper doesn't seal a door a flier
  flies over), and an arrival's search for a free tile.

## Reachable maps

The user's rule (November 18, 2026, BUG-013): **only optional content (shortcuts, loot) may sit
behind a door that needs a key.** Every map must be finishable by an army with no key, no lockpick
and no Thief. The map check (`MapCheck`, rule `REACHABILITY`) enforces it:

- **The walk:** from the deployment zone, as the commander moves (Default movement: every other
  unit can fall, and a lone commander must still finish the map). A lever door opens once a lever
  of its group is reached; a passage links its two ends; debris and powder kegs stay solid, since
  breaking them costs turns; units and the darkness don't count.
- **Required, reached by that walk:** the Seize and Defend tiles, the leader slot, every
  reinforcement point, every enemy slot on a Rout map, and every lever of every lever door. Defeat
  the Leader or the Boss needs only the leader slot; Survive and Defend need no enemy, as ending
  early is optional. A required tile the commander can't stand on (a point on a river) counts as
  reached from next to it; other rules judge the tile itself.
- **No trap:** either side can pull a lever, so an area reached only through a lever door must hold
  a lever of that door's group, and a unit inside can always open its own way out (a lever on each
  side, as the Gatehouse has).
- **Fliers:** a flier stands wherever the commander can, so the commander's walk proves the map
  for fliers too. Outdoors no door stops a flier, so nothing more is checked. On an indoor map the
  no-trap rule is also walked as a flier (walls crossed, closed doors and spiked walls solid), for
  areas only a flier stands in (water, walls) behind a lever door.
- Each failure names the tile and why: behind a key-only door, behind its own door, behind doors
  whose levers can't be reached, only past breakables, walled off, or shut in by a lever (the
  commander, or a flier on an indoor map).

## Enemy AI

Decided November 29, 2026 (user, RF-043): **only Sappers work objects.** A map with no Sapper
has no lever race: nobody pulls a lever, douses a Brazier, takes a Passage or blows a keg against
the player. Other enemies still break a keg their hit or splash happens to catch.

- The Sapper plays the **Saboteur** behavior ([enemy-roster.md](enemy-roster.md#the-sapper)):
  kills first, then objects, then attacks. It blows a keg whose blast catches any of your units
  (for damage alone, whatever its own side loses, itself included), douses a lit Brazier whose
  light holds one, pulls a lever that lengthens one's route to a Seize or Defend tile, and takes a
  Passage to reach a foe or an object; its free use leaves it its attack.
- Only **Cutthroats** loot: they open chests and search searchables to deny loot, and drop what
  they took when defeated. Enemies have no drops of their own.
- An enemy's intent shows the object it plans to use, what that changes, and the Sapper's attack
  after it; the danger zone shows a Sapper's keg blasts and the doors its levers can move.

## Terrain candidates

Decided since: the **spiked wall** is terrain (see [unit-roster.md](unit-roster.md#movement-and-tags)
and Shove in [game-vision.md](game-vision.md#combat)): a wall no unit can enter that deals 4 damage
to a unit shoved into it. Shoving one unit into another also bumps both for 2 (see Shove).

These came up as objects but are terrain, so they belong with the terrain table, not here:

- **Watchtower:** +20 avoid and +1 bow range; costs 1 movement to enter, like every tile a unit can enter (RF-055).
- **Healing spring:** heals at Phase Start, as a Fort did before tiles stopped healing
  ([profiles-and-defense.md](profiles-and-defense.md#terrain)); possibly limited uses.
- **Rope bridge:** bridge terrain that can be cut, becoming impassable to non-fliers. It changes
  terrain when triggered, like `Godot_FE`'s interactable tiles (`changes_terrain`), so it may need a
  lever or breakable on it.

## Values (first pass, to tune in playtesting)

| Value | First pass |
|-------|------------|
| Wooden / stone debris | 25 HP, 0 DEF/RES / 35 HP, 5 DEF/RES (`Godot_FE`) |
| Powder Keg | 10 HP; 10 / 20 / 30 splash damage within 1 tile at tier 1 / 2 / 3 (RF-065); the Powder Baron throws tier 2 |
| Ballista | 8 damage, Power, physical, range 2–5, 70 Hit, crit 0, crits ×2, 3 shots per map |
| War Drum | +2 damage within 2 tiles until the end of the next phase; 2-turn cooldown |
| Brazier | Holds tiles within 2 tiles at Dusk at most |
| Objects per map | 1–3 notable objects, plus any number of debris |

## Open questions

- **Action economy** is decided ([game-vision.md](game-vision.md#combat)): move, then one action;
  using an object is that action.
- **Shove** is designed as a first pass in [game-vision.md](game-vision.md#combat): push an adjacent
  unit by its Shove distance (1 tile by default), with fairness rules (it costs the action, only onto
  legal tiles, only Exposed foes, once per phase), bumps into units (2) and spiked walls (4).
- **Keg chains** (decided October 23, 2026): no chain limit; maps author at most 3 kegs (the Powder
  Baron's arena excepted), so a chain is a set piece, not a map wipe.
- **Enemy looting** (decided October 23, 2026): Cutthroats only.
- **Enemy object use** (decided November 29, 2026, RF-043): Sappers only.
