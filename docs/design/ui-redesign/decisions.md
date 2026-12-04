# Design decisions

Agreed in design review on December 3, 2026. They apply to every screen, including ones no board
shows.

## Two styles, split by context

- **Out of battle** follows the game's `ui-style.md`, evolved: Alegreya Bold for titles and
  Source Sans 3 for everything else, the `bg` / `panel` / `accent` tokens, a 4-unit grid and a
  14-unit text minimum. See `tokens.json` → `outOfBattle`.
- **In battle** follows the v11 combat style: Fira Sans with Alegreya titles, ally blue and enemy
  orange, 8-unit panel radius, and 11–12 px labels where space is tight. See `tokens.json` →
  `combat`.
- Don't mix them. A battle overlay (pause, options, co-op panels) uses the combat style.

## Visual rules

- **No drop shadows anywhere.** Separate layers with the panel colour, a 1-unit border or a dim
  layer. Focus rings and background glows stay.
- **Background glow is a radial gradient, not a blur.** It's one `GradientTexture2D` (radial, two
  stops) behind the focal art. The recipe is in `ui-style-proposed-additions.md`.
- **Colour is never the only signal.** Every state pairs a colour with a shape, icon or word.
  That covers intents, objective tiles, seat colours, banners and Block.
- **Use art wherever a choice involves a unit, weapon, stop or heirloom.** Unit sprites appear in
  unit pickers, vote rows, swap chips, send lists and wielder lists. Weapons always show their
  32×32 art. Map stops and heirlooms show their icons.
- **Icons where they help.** Traits, heirlooms, menu actions, log types and objective lines carry
  an icon beside the text.

## Game facts the UI must hold

- Armies hold up to **8 units**.
- Weapons have **32×32 art**. Units have a Weapon, an Equipment slot and a **one-item Pouch**.
- A pouch holding a weapon offers **Swap weapon**; any other item offers **Use item** (see
  CPouchSwap and CPouchUse).

## Battle HUD

- **Turn and Darkness share one turn track.** Past turns are blue and the current turn is gold.
  Darkness turns are purple with a ☾ mark. Par has a gold right edge and a PAR label. The line
  below reads "N to par · Darkness turn X".
- On **Survive and Defend** maps the track marks the last turn END in teal, reads "N to hold",
  and the darkness counter reads "No darkness".
- **Targeting docks in the right column**, never floats. The forecast replaces Runes and Log, and
  the column widens to 330. With more than one target, "LB ‹ Target N of M in reach › RB" sits at
  the top of the panel.
- **The action menu is radial** and centred on the selected unit (CActionMenu). There are fixed
  directions: Attack up, Use top-right, Wait right, Rune bottom-right, Cancel down, Item
  bottom-left, Shove left, Demolish top-left.
  - Unavailable actions show greyed with a reason.
  - The centre stays clear and the unit keeps a gold outline.
  - Hold RT to fade the ring to 15% and see the map.
  - Attack is crossed swords, Demolish a pickaxe, Item a pouch, Use a hand.
- **Ally maps are on LT** in co-op, shown in the hint bar wherever a map is visible.
- **Log filtering lives in Combat options**, as checkboxes per type (Combat, Movement, Events,
  Effects), not as tabs on the log. The log shows "Showing … · Change in Combat options".
- **Banners fit on one line**, for example "1 still fighting".

## Units and detail

- **Block shows as a plain chip** ("Block 3"), option A. The map token shows Block as a pale shield
  badge, with a striped HP outline in the striped mode.
- **Empty slots are shown, not hidden.** For example "No prefix", an empty Equipment slot or an
  empty Pouch.
- The bonus view shows prefix bonuses in gold and gear bonuses in blue, on a fixed grid aligned
  with the base stats. The stance bar stays.

## Co-op seats

- Seat 1, the host, uses the blue combat palette. Joining players' units use seat colours:
  - seat 2 green #5BD98A / #8EE6AE
  - seat 3 pink #E486F5 / #EFA9FA
  - seat 4 yellow #F2E66B / #F7EE9A
- Out of battle uses the style guide's seat colours: #1f5ae0, #4be37a, #e486f5, #fff06a.

## Enemy intents

- There are **six intent icons**, from `enemy_intent.gd`: Attack (red ✕), Heal (green +), Guard
  (battlement, never the Block shield), Advance (»), Use object (hand) and Signature (gold
  four-point star; the bolt belongs to Bonus turn).
- The tooltip leads with the intent icon and action line. Extra lines stack below it: object
  glyph, "Also use ‹move›", "Sing ‹song›", "Could defeat …". The target rule comes last, in muted
  grey with its own glyph.
- Chip markers come from the code: order number, song marker, move-preview tint and the "changed
  by your move" tint. The skull, two-actions and chasing markers are **proposals**; see
  `open-questions.md`.

## Objectives and tiles

- The objective panel uses the **exact headings and lines from `objectives.gd`** for all six
  objectives, plus the three reinforcement lines.
- Tile overlays:
  - Seize: gold, solid edge, flag
  - Defend: teal, double edge, shield with a star
  - Defend with an enemy on it: red, with "!"
  - Reinforcement: orange hatch and a horn, with a "Turn N" chip when a wave is due
  - Closed reinforcement point: grey, struck through
- When a unit stands on a tile, the tile icon moves into the unit's badge column.
- Leaders get a gold outline and a crown. Bosses get a heavier double outline and a crown on dark
  red.
- The HUD's Tile panel names the objective tile under the cursor and its rule (the hover text
  that was missing).
- Draw order, bottom to top:
  1. terrain
  2. objective overlay
  3. move and attack range
  4. path and cursor
  5. units
  6. intents and floating text
