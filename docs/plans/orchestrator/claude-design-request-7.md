# Revision 7 request: Unique, heirloom cards and type glyphs, plus fixes to revision 6

December 9, 2026. For Claude Design, from the developer. Revision 6 (groups 12 and 14) has been
taken in and built: the action menu and the pouch, unit detail, the reward cards, the Armory with
`WeaponCompare`, and the targeting and forecast. Since then we've also built Combat options with
Key mapping, the co-op battle, the motion pass, your weapon profile icons, the army view, and
Treasure and the Camp. Thank you.

This revision asks for three new designs the game now waits on, fixes to revision 6's boards, and
the points back from what we built.

## Before you start

**Request 6's Parts 3 to 5 still stand:**
- Part 3: the intents redrawn as built;
- Part 4: the points back on revision 5;
- Part 5: the door glyph and the empty rune slot.

If that update isn't on its way yet, fold it into this revision.

**Use the attached files, not your own copies:**
- `decisions.md` has "Settled from the game's code (revision 6)". It answers your questions 108
  to 116.
- `open-questions.md` holds intake items 117 to 133, our notes on revision 6's boards.

Number new questions from 134.

**The screenshots** are in two folders, `1280x720/` and `1280x800/`, with the same file names in
each. They show the game as built on December 9. The numbers at the front of each name change
between capture runs, so we refer to shots by number and name together.

## What this revision covers

| Part | What | Boards |
|---|---|---|
| 1 | Unique items' look (new) | CUnitDetail6's gear cards, CPouchPassive6, the item art slot |
| 2 | Heirloom cards (new) | RewardCards (the heirloom picks), CUnitDetail6's heirloom cards |
| 3 | Type glyphs (new art) | The faint glyph on gear and reward cards |
| 4 | Fixes to revision 6: intake 117 to 133 and our calls on 108 to 116 | as listed |
| 5 | Points back: the screens built since revision 6 | as listed |
| 6 | Optional: the Legendary reveal | Treasure, TreasureOpen |
| 7 | From the developer's playtest (December 10) | as listed |
| 8 | The Codex (new screen) | new boards; Main and the pause menus for its entry |

**Part 1 matters most.** The Armory's last build step waits on it. If everything won't fit in one
revision, send Part 1 first.

**Keep revision 6's format:**
- boards at 1280×768, with the Xbox hint bar in the frame and the keyboard bar under it;
- battle boards on the December 6 `HudScreen2` frame;
- a `revision-7.md` with Fixed, Not fixed and New questions for each board;
- state boards named after their parent.

---

## Part 1: Unique items' look

**What Unique is:**
- The game's sixth rarity. The full set is Basic, Common, Uncommon, Rare, Legendary and Unique.
- It isn't a step on the loot ladder. A Unique item comes only from an event or another unique
  source. It is never in a shop, chest, reward or Treasure, and it can't be sold.
- The game has five Unique items today:
  - four trinkets: the Cleansed Goblet, the Heavy Brick, the Oak Wood Charm and the Resonant Ore;
  - one consumable: the Emberglass Vial.

**What we built meanwhile:**
- Unique takes Common's look with "Unique · trinket" written on it (P24 363).
- The item art slot frames Unique, like Basic, on the plain `border` (P24 393, 400).
- Shots: `516_unit_detail_rarity_looks`, `454_pouch_passive` (the Cleansed Goblet).

**Please design one look for Unique** that says "one of a kind, from an event" rather than a rank
above Legendary:
- **The card:** the band, frame, sub-line, gem, glow and faint glyph, on `RarityCardFrame`'s
  layers. Draw it on a CUnitDetail6 gear card and on CPouchPassive6.
- **The art slot's frame:** the 44-unit slot on the Armory's stock cards, and the 76-unit slot in
  the Armory's item pane.
- **Its colours as tokens,** beside the rarity tokens in `tokens.json`.

**Basic needs no new look:** default weapons show their type alone, with no band (P24 362). The
plain frame stays for Basic unless you think it needs one.

---

## Part 2: Heirloom cards

**What the game has:**
- Heirlooms have tiers, not rarities: common, uncommon, rare, shop, starting and commander.
  There are 46 heirlooms.

**Our call** (P24 364):
- The common, uncommon and rare tiers take those rarity colours.
- Shop, starting and commander heirlooms take the runes' neutral slate (#6b7480), with the
  sub-line naming the tier.
- No heirloom is Legendary.

**What we built meanwhile:**
- The mapping is recorded, but the slate has no token, so those three tiers draw on the plain
  border (P24 415).
- The Key combat's heirloom pick uses `RewardCard` with the tier looks.
- Unit detail lists the army's heirlooms without card styling.
- Shots: `510_rewards_board_key_heirloom`, `17_starting_heirloom`, `513_unit_detail_ally_short`.

**Please draw:**
- **Heirloom cards** on RewardCards for the two picks that offer heirlooms: the Key combat's
  heirloom pick and the starting heirloom offer.
- **The heirloom cards in CUnitDetail6's heirloom section.**
- **The slate as a token.**

---

## Part 3: Type glyphs

Each gear and reward card has a faint type glyph behind its art, at 0.07 opacity (`tokens.json`).
No type glyph art exists, so the item's own icon stands in (P24 409).

**Please draw one glyph for each of these:**
- **Weapon types:** sword, lance, axe, bow, dagger, gauntlets, staff, anima, dark and holy. Add
  "monster" (the enemies' natural weapons) if you like: it shows only on an enemy's detail.
- **Item kinds:** equipment, trinket and consumable.

**Format:** a white, single-colour SVG on a 24-unit view at stroke 2, like your WeaponTypes icons.
They then import the same way.

---

## Part 4: fixes to revision 6

### Intake 117 to 133

These are in the attached `open-questions.md`. Each one names a board and what the game says.
Please apply them, mainly:
- the values your boards made up;
- the refusals the action menu misses;
- the Brigand Captain's real role and gear;
- the reward cards' texts;
- the Armory's review points;
- "Brigand Captain · 1 of 2" on every frame.

### Your questions 108 to 116, and our calls

The facts are in `decisions.md` ("Settled from the game's code (revision 6)"). The design calls
were ours, and we built them this way. Please match the boards:
- **The Staff wedge** shares Attack's slot and the A key. A unit that is ever able to do both
  adds a slot then (P24 360).
- **Clouded Sight** hides the target rule along with the intent, as you drew (361).
- **Default weapons** are Basic. The sub-line shows the type alone ("Lance"), with no band, gem
  or glow, and the Default tag says what the weapon is (362).
- **Unique:** see Part 1 (363).
- **Heirloom tiers:** see Part 2 (364).
- **The Block ban mark** is one mark everywhere: the token's red "no" sign over the shield, set
  beside the HP bar on panels. It is not the curse purple, because a ban on Block isn't only
  Haunted's (365). It shows on the HUD unit panel too (366).
- **The target reticle** replaces the tile cursor while a target is picked. The other targets
  keep their outlines, at one strength. The gold frame and pointer show on the selected unit
  until it acts (367).
- **`WeaponCompare`'s Crit row** reads "Crit" with the weapon's own number and no "%". The chance
  is in its tooltip (368).
- **CPouchSwap6:**
  - It adds the line "Attack Speed 6 → 6", from the game's formula, under the table (369).
  - Only the held weapon's weight counts, so a swap changes Attack Speed by the difference of
    the two weights.
- **`RewardCard`** covers items, heirlooms and recruits. Rune cards wait until runes are rewarded
  (370).
- **No Legendary reveal on reward picks:** a reward pick never deals a Legendary. Part 6 asks
  about Treasure (371).
- **The rarity colours are tokens,** and the card styling is one shared piece (372).

---

## Part 5: points back

What we built since revision 6, where it differs from a board or where no board covers it. Each
of these was our call. Please confirm it or suggest a change.

### Action menu and pouch (shots `448`–`455`)

- **Letter keys:** they act at once and sit beside each wedge, with no number keys. Esc
  cancels.
- **Greyed wedges:** they give the game's own refusals:
  - Shove's three reasons;
  - "No uses left.";
  - "Can't pick locks.";
  - "Needs a key or a lockpick.".
- **Peek:** hold RT or F to fade the ring to 15%.
- **The second move after acting** has no ring. It shows the moves left in blue; Accept moves
  or waits, and W waits.
- **CActionMenu6After** shows "Hold RT Peek", but there is no ring to fade there (intake 124).

### Unit detail (shots `513`–`519`, `524_default_gear_row`)

- **Three columns:**
  - base stats, with growths and bonus chips;
  - the effective grid (A explains a cell), with the facts line;
  - the gear cards and modifiers, then the enemy's sections.
- **Short and Extended** follow the "Item and trait details" option.

### Rewards (shots `501`–`512`)

- **`RewardCard`** is 270 × 360.
- **Skip** is a dashed card.
- **Compare** (X or C) opens as a modal.
- **One pick per combat.**
- **Take** goes on to placement. A full convoy asks which item to scrap.

### Armory and Guildhall (shots `457`–`462`, `120`–`132`)

- **Stock cards** are 240 wide, with the 44-unit art slot.
- **The item pane** has the 76-unit slot in its rarity frame, then the full `WeaponCompare`.
- **In co-op** the pane has Item and Team tabs.
- **The Guildhall's recruit cards** carry their traits' effect lines.

### Targeting and forecast (shots `481`–`486`, `468`–`470`)

- **The forecast docks:**
  - The HUD's right column hides, and the map narrows to 698 at 1280 wide, with the 330-wide
    panel column in its place.
  - The dock and undock ease over your Panel token with the Move ease.
- **Two `ForecastSide` columns,** then one `ExchangeRow` per strike, counter and bonus turn.
- **A counter that can't happen** gets a dashed row with its reason.
- **There is no** Armor row, defeat banner or counter heading.
- **Details** (Tab or Y) swaps in a breakdown with one focusable step per strike.

### Weapon profiles (shots `497`–`500`, `40`–`43`)

- **Your icons replace the old shapes.**
- **The token's tab circle** is 10.5 across, its share of the 14-tall tab (P24 468).
- **None** shows no icon and no tab.
- **The board key** is four rows of tiles. The side rows are dropped.

### Combat options and Key mapping (shots `433`–`442`, `487`–`493`)

- **Key mapping is built as drawn,** with four changes:
  - Accept, Back, the arrows and Pause are protected rows, muted, and can't be rebound.
  - Actions with no pad default have no row on the Controller tab.
  - The four d-pad caps are one "D-pad" cap.
  - Reset clears only the tab shown.
- **A clash swaps the two keys only when both actions are live in the same place.** The same key
  can mean different things in different stages: U is Use in the action menu and opens the army
  elsewhere.

### Co-op battle (shots `463`–`475`, `149`, `150`)

- **The Maps panel** is a strip of cards along the map's foot, with each card's captions inside
  it.
- **The Send panel** has two columns. Units already sent show under "Already sent", dashed and
  greyed, with where each one is.
- **The opening swap window** has no "1 swap made", Team panel or "Start battle".
- **Not built:**
  - LB and RB between maps;
  - X Send;
  - "Help Player 2";
  - a Y Send.
- **The arrival banner** reads "Player 2 sent help" over "Fighter arrives on your map". It shows
  after the phase banner, in the sender's colour.
- **The Victory banner** hides while the Send panel is open.

### Army view, Treasure and Camp (shots `410`–`432`, `109`–`119`, `401`–`406`)

- **The army view** is one page with Gear, Team and Swaps tabs. Team and Swaps show only on the
  map in co-op.
- **Treasure, the Camp and the starting offer** sit in the screen host, with its run bar and hint
  bar.

### Motion (shots `494`–`496`)

Built to `motion.md`. Its Built column says what plays.

---

## Part 6, optional: the Legendary reveal

A Legendary appears in only one place: Treasure's Large chest, in about 3% of runs. Revision 5
described a flash and a sound when a Legendary card is first dealt. If you'd like it there, please
draw it on TreasureOpen (shot `402_treasure_legendary`).

---

## Part 7: from the playtest

The developer played the build on December 10. These notes need a design before we build them.
Each is a change from what the boards draw, so please revise the boards named.

1. **Intent lines and arrows** (CIntents, CIntentIcons). The dashed line for a re-planned intent
   confused the player. Please draw intent lines in the same style as the player's own move and
   attack preview, with no order number on the line, and give the arrows a clearer look.
2. **What a map search found.** Houses and weapon racks give loot (a house: gold or a consumable;
   a rack: a weapon), but nothing on screen says so. Please draw:
   - a small HUD piece at the top right of the battle screen listing what this combat has found;
   - the extra pick each search adds at the combat's end (a weapon rack adds a weapon pick; a
     house adds a choice of consumables, and its gold is still paid automatically);
   - a house on the map (today it's a "?").
3. **Treasure** (Treasure, TreasureOpen). The chest shows closed, with its heirloom hidden. The
   player clicks the chest (or presses Accept) to open it, then clicks to take what's inside.
   Please draw the closed, opening and open states. Part 6's Legendary reveal fits into the open
   state.
4. **Events** (the event boards). Please draw:
   - the event's art covering the whole background, with the text over it;
   - a preview of the items or runes an option gives, on the option itself.
5. **The enemy phase.** The player couldn't tell whom an enemy was attacking. Please draw:
   - how the attacked unit is marked while the enemy acts;
   - a short beat for each trigger (heirloom, trait, terrain Block), so each one reads on its own.
6. **The run-lost screen.** Please give it more information: how far the run got, what defeated
   the army, and the army's fate.
7. **Optional, later:** an FE-style combat scene, a short pop-up for each exchange showing the two
   units fighting, so the player sees how cool their units are. A first look is enough; we'll
   build it after this redesign.

---

## Part 8: the Codex (new screen)

The game has no place that explains its rules outside the tooltips. The keyword glossary exists only
as data: every keyword tooltip reads it, but nothing lists it. The developer has settled what the
first version holds; please design the screen.

- **One Codex screen,** opened from Main and from the pause menus (out of battle and in battle,
  solo and co-op). Draw it in the out-of-battle style, and show how it opens over the battle pause.
- **Two sections:**
  - **Keywords:** every glossary entry, grouped by its colour group, each with its name and
    explanation. Keyword names keep their colours, as in the tooltips.
  - **Articles:** short pages on the game's systems: the exchange and Hit, crits, armor, Block
    and Stance, weapon profiles, the darkness, the map and its nodes, the army and inventory, and
    co-op sends, swaps and votes. Use placeholder text; the developer writes the copy.
- **Everything is visible from the start.** Nothing unlocks and nothing is saved.
- **Keyboard and controller first:** switching sections, moving through a list, and scrolling a long
  article, with the hint bar.
- **Not now, but leave room for:** links from keyword tooltips into the Codex, and a later almanac
  of discovered units, enemies and items.

Boards: Codex (the keyword section), CodexArticle (an article open), and the entry on Main and on
each pause menu.
