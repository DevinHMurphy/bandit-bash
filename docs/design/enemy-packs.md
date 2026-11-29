# Enemy Packs

A planning doc for the enemy groups a run fields: which packs exist, what size they are at each
difficulty step, which pack goes with each mini-boss, and where the Armored Goblin (the Duelist's
successor) appears. It works out
what [enemy-roster.md](enemy-roster.md) and [game-vision.md](game-vision.md#run-structure) leave
open. Nothing here is decided until it is in [Decisions](#decisions).

**Status:** rules and pack lists decided November 15, 2026 (user); written into game-vision.md and
enemy-roster.md November 19, 2026. The goblin packs decided November 29, 2026 (user, the goblin
design pass: RF-059, RF-060, RF-043; [Decisions](#decisions) 11). Feeds
P05 EN17 (pack pools), EN7 (leaders), EN8 (mini-bosses) and P04 MP10 (the M2 map set).

## Where it stands

**The rules packs must meet** (game-vision.md, Run structure and Objectives; enemy-roster.md):

| Combat | Enemies | Level (Normal) | Objectives |
|--------|---------|----------------|------------|
| Standard, step 1 (floors 1–5) | 3 | 1 | Rout, or Defeat the Leader for very short fights |
| Standard, step 2 (floors 6–11) | 4 | 3 | Same |
| Standard, step 3 (floors 12–17) | 5 | 5 | Same |
| Key combat | Its step's standard count +1 to +3, plus the mini-boss | Step +1; mini-boss +2 | Defeat the mini-boss, Seize, Survive or Defend |
| Boss (floor 18) | Fully scripted, fixed placement | Baron 8 | Defeat the Powder Baron |

- Enemy count never scales with the player's army size.
- Leaders and mini-bosses are elites: a class plus a prefix and a signature move. Leaders and
  mini-bosses are +2 levels over their step's enemies.
- The Hunted curse adds one standard-class enemy per copy, in a free enemy slot (P05 question 40).
  MP10 maps leave at least 2 slots free beyond their largest pack.

**What the code does today** (P05 EN6, EN10; `scripts/enemies/enemy_setup.gd`):

- Setup step 4 draws **one pack per map**, evenly from every pack in `data/enemies/packs/`, with the
  shared `ENCOUNTER_SETUP` stream. A pack with a varying count (the Hunting Party's 2–3 Hounds) then
  draws that count.
- Each reinforcement wave draws one whole pack the same way (step 5).
- Hunted draws a class evenly from the classes that appear in packs (step 6).
- On a map with a leader slot, the first unit of the pack's leader class stands there as an elite
  (step level +2, a positive prefix), counted in the pack (EN7).

**The packs** (enemy-roster.md; data in `data/enemies/packs/`):

| Pack | Units | Size |
|------|-------|------|
| Stone and Bolt | Stonelet, 2 Crossbowmen | 3 |
| Hex and Knife | Hexer, 2 Cutthroats | 3 |
| Field Hospital | Hedge Healer, Brute, Stonelet | 3 |
| War Band | Warcaller, Brute, 2 Hounds | 4 |
| Hunting Party | Raider, 2–3 Hounds | 3–4 |
| M1 Pack (from M1) | Brute, Crossbowman, Hedge Healer | 3 |

How often each class appears across the five design packs: Stonelet 2, Brute 2, Hound 2,
Crossbowman 1, Cutthroat 1, Hexer 1, Hedge Healer 1, Warcaller 1, Raider 1, **Duelist 0**.

## Gaps

1. **Step 2 and step 3 can't be filled.** Every pack is 3 or 4 units, and a map draws one pack, so
   no standard combat reaches step 3's 5, and step 2's 4 comes only from the War Band or a
   three-Hound Hunting Party.
2. **Key combats have no rule** for their +1 to +3 enemies or for which pack fights beside each
   mini-boss.
3. **The Duelist never appears.** It isn't in any pack, so neither setup nor Hunted fields it.
4. **The M1 Pack is still drawn** as a sixth pack in every standard combat.
5. **Defeat the Leader** needs a leader with its pack: which class, and whether the leader counts
   toward the step's enemy count.
6. **Reinforcement waves** send a whole pack each. A Survive map with several waves may field far
   more enemies than its step suggests.
7. **No pack weighting:** every pack is equally likely at every step and on every objective.

## Pack lists

**Status:** approved as drafted November 15, 2026 (user; decision 10), with the choices below. It
applies decisions 1–9: every pack fields exactly its step's count, so
the Hunting Party's varying 2–3 Hounds becomes a fixed count per step.

**Basic pool.** The five roster packs, each keeping its puzzle as it grows, and the Goblin Mob
(RF-059), which grows by a new class each step:

| Pack | Step 1 (3) | Step 2 (4) | Step 3 (5) | Leader |
|------|------------|------------|------------|--------|
| Stone and Bolt | Stonelet, 2 Crossbowmen | Stonelet, 3 Crossbowmen | 2 Stonelets, 3 Crossbowmen | Stonelet |
| Hex and Knife | Hexer, 2 Cutthroats | Hexer, 3 Cutthroats | Hexer, 3 Cutthroats, Crossbowman | Hexer |
| Field Hospital | Hedge Healer, Brute, Stonelet | Hedge Healer, 2 Brutes, Stonelet | Hedge Healer, 2 Brutes, Stonelet, Crossbowman | Brute |
| War Band | Warcaller, Brute, Hound | Warcaller, Brute, 2 Hounds | Warcaller, 2 Brutes, 2 Hounds | Warcaller |
| Hunting Party | Raider, 2 Hounds | Raider, 3 Hounds | 2 Raiders, 3 Hounds | Raider |
| Goblin Mob | Goblin (axe), Goblin (sword), Goblin (lance) | The three Goblins, Armored Goblin | The three Goblins, Armored Goblin, Sapper | Goblin (axe) *(assumption, P05 question 75)* |

**Hard pool.** A hard variant of each roster pack, which swaps a filler unit for one that makes the
puzzle harder, plus one new pack built on the Armored Goblin (the Duelist's, before RF-060):

| Pack | Step 1 (3) | Step 2 (4) | Step 3 (5) | Leader | What makes it hard |
|------|------------|------------|------------|--------|--------------------|
| Stone and Bolt (hard) | Stonelet, Crossbowman, Hedge Healer | Stonelet, Crossbowman, Hedge Healer, Sapper | 2 Stonelets, Crossbowman, Hedge Healer, Sapper | Stonelet | The healer sits behind the wall; from step 2 a Sapper takes a Crossbowman's place *(assumption, P05 question 74)* |
| Hex and Knife (hard) | Hexer, Cutthroat, Armored Goblin | Hexer, 2 Cutthroats, Armored Goblin | Hexer, 2 Cutthroats, Armored Goblin, Raider | Hexer | The Armored Goblin punishes the dive on the Hexer |
| Field Hospital (hard) | Hedge Healer, 2 Brutes | Hedge Healer, 2 Brutes, Stonelet | 2 Hedge Healers, 2 Brutes, Stonelet | Brute | Two Cleaves to keep alive, then two healers |
| War Band (hard) | Warcaller, Raider, Hound | Warcaller, Brute, Raider, Hound | Warcaller, 2 Brutes, Raider, Hound | Warcaller | The songs on a Trample charge |
| Hunting Party (hard) | Raider, Warcaller, Hound | Raider, Warcaller, 2 Hounds | 2 Raiders, Warcaller, 2 Hounds | Raider | The songs on the swarm |
| Goblin Guard (id `sellswords`; was Sellswords) | Armored Goblin, Crossbowman, Hedge Healer | Armored Goblin, 2 Crossbowmen, Hedge Healer | 2 Armored Goblins, 2 Crossbowmen, Hedge Healer | Armored Goblin | Guards that won't be baited off their healer |

**Key pool.** One key pack per mini-boss, built around its own class's pack. The escorts number
the step's count, so a key combat fields the count plus the mini-boss (4, 5 and 6). Each escort is
at the key level (step +1) and the mini-boss at +2, which makes a key pack harder than a standard
one of the same size. The Armored Goblin guards three of them.

| Mini-boss | Escorts, step 1 (3) | Step 2 (4) | Step 3 (5) | The puzzle |
|-----------|---------------------|------------|------------|------------|
| Brigand Captain (Brute) | Brute, Hedge Healer, Armored Goblin | Brute, Hedge Healer, Armored Goblin, Stonelet | Brute, Hedge Healer, Armored Goblin, Stonelet, Crossbowman | Command restores the Stance a healed front line lost |
| Bloodhound (Hound) | 2 Hounds, Raider | 3 Hounds, Raider | 3 Hounds, Raider, Warcaller | A kill lets it move again, so every wounded unit is bait |
| Hex Matron (Hexer) | 2 Cutthroats, Armored Goblin | 3 Cutthroats, Armored Goblin | 3 Cutthroats, Armored Goblin, Crossbowman | Hex Storm sets up Backstab crits on your clump |
| Stone Golem (Stonelet) | 2 Crossbowmen, Armored Goblin | 2 Crossbowmen, Armored Goblin, Hedge Healer | 3 Crossbowmen, Armored Goblin, Hedge Healer | Fortify turns the firing line into a wall |

**What this means for maps (P04 MP10):** a standard map needs 5 enemy slots at step 3 and a key
map 6 (with the mini-boss), each plus 2 free for Hunted: 7 on a step-3 standard map and 8 on a
step-3 key map. A map used across steps needs the largest step's slots.

**Choices made in the lists:**

- **Every leader is an elite of its pack's signature class,** the one the pack is named for.
- **Key escorts number the step's full count.** The lighter choice the user allowed ("fewer but
  more powerful") would be the count minus 1, with one escort an elite.
- **The Armored Goblin** appears in two hard packs (Hex and Knife hard, Goblin Guard) and three key
  packs, every slot the Duelist had (RF-060).
- **Step 3 adds a second unit of the signature class** (2 Stonelets, 2 Raiders) rather than a
  new class, where the basic pack's puzzle allows it.

## Open questions

None.

## Decisions

Decided by the user, November 15, 2026. The vision and enemy-roster.md are updated through the
ideation thread.

1. **Packs have a normal and a hard variant (gap 1).** Unit types and combinations drive the
   difficulty and vary play. A hard variant adds the extra unit that fills the step's count.
2. **Key combats draw from their own key-combat packs (gap 2).** These are more interesting than a
   standard pack plus extra units: harder combinations, or fewer but more powerful units. This
   changes the vision's "+1 to +3" rule.
3. **Basic and hard pools, Slay the Spire style (gaps 3 and 7).** After enough combats in a stretch
   of the run, combats draw from a harder pool of more unique and challenging packs. The Duelist
   stops being absent: classes like it can join the basic or hard packs.
4. **Waves and objective-specific packs are settled in playtesting (gap 6).** The user's guess is
   that Defend maps field packs with more units, each weaker.
5. **Basic and hard mean later in a step, not bigger.** Every variant is sized to its step's count
   (3, 4, 5), so the vision's counts stand. In each step, the first **2** standard combats draw the
   basic pool and later ones the hard pool. The 2 is a first value to tune in playtesting (Slay the
   Spire uses 3 in its first act and 2 after).
6. **Key packs replace the "+1 to +3, plus the mini-boss" rule.** A key pack may field fewer
   enemies than a standard one, when they are stronger. The vision update goes through the
   ideation thread.
7. **The Duelist goes in hard and key packs only,** not hand-placed, so maps need no Duelist slots.
   Since RF-060 the Armored Goblin holds those slots, under the same rule.
8. **The M1 Pack is retired from the draw.** It stays for tests and the M1 map.
9. **A leader is an elite of one of its pack's classes,** placed in the map's leader slot, and
   counts toward the step's enemy count.
10. **The [pack lists](#pack-lists) are approved as drafted,** with their four choices: each
    leader is an elite of its pack's signature class; key escorts number the step's full count;
    the Duelist is in two hard packs and three key packs; step 3 adds a second unit of the
    signature class where the puzzle allows.
11. **The goblin packs** (user, November 29, 2026: RF-059, RF-060, RF-043). A new basic **Goblin
    Mob**: step 1 one Goblin of each loadout, step 2 adds an Armored Goblin, step 3 a Sapper, so a
    class may join at a later step (each step still fields exactly its count). The **Armored
    Goblin** takes every Duelist slot, and Sellswords becomes **Goblin Guard**. **Stone and Bolt
    (hard)** adds a Sapper at steps 2 and 3. The build's choices, open in P05 questions 73 to 75:
    the Goblin Guard keeps the id `sellswords`; the Sapper takes a Crossbowman's place; the Goblin
    Mob's leader is the Axe Goblin.
