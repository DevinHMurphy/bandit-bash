# Art Needs

The art lane's list (Lane H, [dependencies.md](../plans/orchestrator/dependencies.md#concurrency-lanes)):
every piece of art the game shows or should show, keyed by the id its table uses, with its status.
Where each file in the game today came from is in [art-sources.md](art-sources.md). Code never
records art picks or mismatches: a table like `unit_sprite_table.gd` points here.

**Status:** opened December 10, 2026 (user), taking over RF-008's art list
([rebalance-and-features.md](rebalance-and-features.md)). All art stays placeholder until an artist
is contracted; **Approved** means the user's sign-off for now, and an artist pass may reopen any row.

## Statuses

| Status | Means |
|--------|-------|
| **Needed** | A stand-in shows in the game (Godot_FE art, a third-party sprite, a font glyph, a drawn shape, a "?" or letters), or nothing does |
| **Delivered** | The user handed the art over; an art step has wired it in and captured it for review |
| **Approved** | The user signed off on what the game shows |

**Release blockers** (marked ⚠): third-party art whose licence forbids shipping it. Replace before
any release or public push.

## How it works

1. **The user hands art to the orchestrator**, naming the rows it is for. A Claude Design
   hand-off counts too.
2. **The orchestrator logs it:** the row moves to **Delivered** with the date and files, and the
   batch is queued as a Lane H art step.
3. **The art step** copies the files into `bandit-bash/assets/`, imports them, sets the table or
   scene that shows them (`unit_sprites.tres`, `commander_portraits.tres`, an item's `icon`, ...),
   updates the art-sources.md row, and captures each piece in the game. It is a build step: one of
   the four concurrent builds, with the usual full run at merge.
4. **The user reviews the captures:** **Approved** (dated), or back to **Needed** with a note.

New needs found by any step (a missing-art mark, an icon standing in for another) are proposed in
that step's report; the orchestrator adds them here as **Needed**.

## Player units

`assets/sprites/units/`, `unit_sprites.tres`. 32 × 32.

| Id | Stands in now | Status | Notes |
|----|---------------|--------|-------|
| archer, battle_medic, brawler, fighter, freewing, hakkapel, lance_armor, lancer, mage, sellsword, shaman, suncaster, thief, ward | Godot_FE sprites of the same name | Needed | |
| militia, levy, chopper | Godot_FE `hewman.png`, `farmer.png`, `chopper.png` | Needed | Stand-ins are the user's picks (December 2, 2026), one per basic weapon |
| drengr, iron_viper | Godot_FE sprites | Needed | Commanders |
| berserker | the user's own art | Approved | November 30, 2026 |
| serjeant | the user's own art, `Serjeant.png` | Approved | December 2, 2026. The next art step renames it `serjeant.png` with its `.import` (P23 38) |

## Commander portraits

`ui/run_setup/commander_portraits.tres`, keyed by commander unit type id. The table is empty: each
commander shows its map sprite scaled up.

| Id | Stands in now | Status | Notes |
|----|---------------|--------|-------|
| drengr, iron_viper, berserker, serjeant | the map sprite, scaled up | Needed | A portrait drops in with no code change |

## Enemies

`assets/sprites/units/`, `unit_sprites.tres`. 32 × 32.

| Id | Stands in now | Status | Notes |
|----|---------------|--------|-------|
| brute, crossbowman, hedge_healer, cutthroat, hexer, raider, warcaller, goblin_axe, goblin_sword, goblin_lance, armored_goblin, sapper | the user's goblin sprites | Approved | November 29, 2026 (RF-058) |
| bloodhound | the user's own `blood_hound.png` | Approved | November 19, 2026 |
| stone_golem | the user's own `stone_golem_large.png` | Approved | November 25, 2026 |
| hound | 32rogues' wolf (`hound.png`) | Needed ⚠ | Third-party (Seth Boyles): no redistribution, no use with generative-AI projects |
| stonelet | 32rogues' minor golem (`minor_golem.png`) | Needed ⚠ | As the hound |
| brigand_captain | Godot_FE `Destroyer.png` | Needed | Stand-in confirmed by the user December 10, 2026. It is also a commander's look in Godot_FE |
| hex_matron | Godot_FE `tier1/herbalist.png` | Needed | Stand-in confirmed December 10, 2026; must read apart from the player Shaman and the Hexer |
| powder_baron | Godot_FE `gunner.png` | Needed | Stand-in confirmed December 10, 2026 |

## Breakables and map objects

Breakables key by their display label in `unit_sprites.tres`; map objects are set on
`ui/battle/board/map_object_mark.tscn`.

| Id | Stands in now | Status | Notes |
|----|---------------|--------|-------|
| Powder Keg | a barrel from Godot_FE's dungeon tile sheet | Needed | Stand-in confirmed December 10, 2026. RF-065 plans three keg tiers told apart by colour |
| Wooden Debris, Stone Debris | Godot_FE debris | Needed | |
| Chest, key door, lever door, lever, food shelf, book shelf, weapon rack (each with its spent state) | Godot_FE entity and dungeon-tile art | Needed | |
| Passage end, brazier (lit and out) | Godot_FE dungeon tiles: stairs, a wall torch | Needed | Claude's picks, never confirmed; Godot_FE built neither |
| House | a "?" in `accent` on the dark circle | Needed | No art at all |

## Terrain

`assets/sprites/terrain/terrain_atlas.png` and `joined_walls.png`, cut from Godot_FE's tile sheets.

| Id | Stands in now | Status | Notes |
|----|---------------|--------|-------|
| Every terrain but the two below | one Godot_FE tile each | Needed | Claude's unconfirmed picks: broken_wall, camp, knoll, mountain, road, ruins, short_grass, wooded_knoll |
| spiked_wall, spilled_oil | the greybox colour | Needed | No tile at all |
| Joined walls | Godot_FE's grey stone wall pieces | Needed | Walls join (MP15) |
| Joined rivers, cliffs, ocean edges, pits | one tile each, so they don't join | Needed | From Godot_FE's Overworld sheet (the user's licence call); pits need corner matching, a code change (MP15's follow-up, RF-066) |

## Items

`assets/sprites/items/<kind>/`, each item's `icon`. Every item has an icon.

| Id | Stands in now | Status | Notes |
|----|---------------|--------|-------|
| Every item but the rows below | Godot_FE item icons, by name or matched by hand | Needed | 150 items |
| bulls_draught, everwall, rampart, sanctuary, shelter, short_quiver, simple_coating, simple_quiver | Godot_FE's white per-kind glyph icons | Needed | No item art at all |
| war_lute | the sword glyph icon | Needed | The user's art for it is a guitar |
| stone_fists | the Simple Gauntlets' icon | Needed | Shared |
| sappers_wrench | the Hand Axe's icon | Needed | Shared |

## Heirlooms and runes

| Id | Stands in now | Status | Notes |
|----|---------------|--------|-------|
| Heirlooms (46) and curses | one flat white symbol per kind (`assets/sprites/heirlooms/`), and a "?" for one without art | Needed | Godot_FE candidates are in art-sources.md, "For heirlooms and curses" |
| Runes (`rune_02` to `rune_09`) | the user's own rune art | Approved | November 18, 2026 |

## Events

`assets/sprites/events/`, each event's `art`. 384 × 256.

| Id | Stands in now | Status | Notes |
|----|---------------|--------|-------|
| broken_shrine_of_valor, cavern_of_echoing_steel, clockwork_hermit, dark_goblet, festival_of_embers, frozen_armory, ghastly_library, mirror_of_doubt, whispering_oak | Godot_FE event backgrounds | Needed | |
| bandit_toll, black_altar, cursed_hoard, mercenary_camp | the event screen's placeholder | Needed | No art at all |

## Icons and glyphs

| Id | Stands in now | Status | Notes |
|----|---------------|--------|-------|
| The redesign icons (`assets/icons/intents/`, `objectives/`; 44) | Claude Design's icons | Delivered | December 3, 2026 (UR2); in the game since UR15 and UR16 |
| The weapon profile icons (`assets/icons/profiles/`) | the user's WeaponTypes design | Delivered | December 8, 2026 (UR15b) |
| The battle HUD's icons (`assets/icons/battle/`, `ui/battle/hud/icons/`) | drawn from the Claude Design boards | Delivered | P24 UR14 onward |
| Type glyphs: the 10 weapon types (and monster), equipment, trinket, consumable | the item's own icon at 0.07 opacity (P24 409) | Needed | Asked of Claude Design in request 7, Part 3 |
| Door glyph (P24 229) and the dashed empty rune slot | — | Needed | Asked of Claude Design in request 6, Part 5 |
| Block ban mark | Godot_FE's `shield_icon.png` with an "Ø" | Needed | The last Godot_FE icon from `assets/sprites/icons/` still drawn |
| Menu action, event log kind, trait trigger and modifier glyphs | Material Design Icons font glyphs (`action_glyphs.tres`, `log_kind_glyphs.tres`, `trait_trigger_glyphs.tres`, `modifier_glyphs.tres`) | Needed | Data, so the art swaps with no code change |
| The missing-art marks: the reward "?" (`reward_icon.gd`), the generic `help-circle-outline` glyph, the `sack` fallback glyph | drawn marks | Needed | |

## Placeholder looks

RF-008 also listed placeholder looks that are styling rather than art. They are carried here as
they stood on December 10, 2026. P24 has redrawn some since; P24's docs step (UR24) checks each
against the build and closes the ones it replaced.

- the board's 45% dim on spent objects; the fuse badge's `danger_fill` chip;
- three Stance pip colours (change, overflow, preview); the darkness damage preview's lilac;
- the campaign map's 8 node colours and letters; letter tokens for a type with no sprite;
- the gold Recall pick; the rune preview's "Now / After"; the rune bar's circle slots, gold focus
  ring, ✕, 0.35 dim and top-right place;
- the event log's group icons (drawn shapes in `accent` on a `panel` circle);
- the heirloom bar's tints, ready ring, count chip, 0.6 s pulse and place;
- the event screen's art slot (the muted "Event art" word);
- Demolish's object note in the forecast, and the unit panel's look for a targeted object;
- the item slot squares and empty-slot outline (UL27).
