# UI Style Guide

How Bandit Bash's UI looks: colours, fonts, sizes, panels, focus and icons. The game has **two
styles, split by context**, each carried by one theme:

- **Out of battle** (menus, the run's screens, results): `ui/theme/game_theme.tres`, the project
  theme. [Part 1](#part-1-out-of-battle).
- **In battle** (the board, the HUD, battle overlays such as pause, options and the co-op
  panels): `ui/theme/battle_theme.tres`, set on each scene under `ui/battle/`.
  [Part 2](#part-2-battle).

Don't mix them: a screen uses one style throughout. A scene sets no colour, font or size of its
own outside its theme's tokens (`tests/ui/theme/` scans every scene for overrides).

**Status:** decided November 18, 2026 (user; P15 UL0, [ui-lift.md](ui-lift.md)). Revised the same
day with UL1 (user): `text_muted` lightened from `#9aa3ad` so it meets the contrast line on
`panel_raised`, the row looks set state by state, the 14-unit floor applied to the board.
Revised November 19, 2026 with UL3 (user): the `danger_fill` token for danger chips.
Revised November 30, 2026 with P15 UL22 (RF-068): the four seat colours and two text tints,
proposed for the user to confirm (P11 questions 196 onward). Revised the same day with P11 UL24:
the event log's frame in the seat colours too.
Revised December 3, 2026 with P24 UR1 (RF-083; [the UI redesign plan](../plans/2026-12-03-ui-redesign.md),
decisions 3, 4 and 25 and 36 to 45 in [its decisions](../plans/decisions/P24-ui-redesign.md)):
split into the two styles, the battle style from the hand-off's
[`tokens.json`](ui-redesign/tokens.json) `combat` set (Fira Sans, a 12 floor on the board), no drop
shadows, the background glow, and the hand-off's rules on art, icons and empty slots
([ui-redesign/decisions.md](ui-redesign/decisions.md)).
Placeholder art stays until the art pass; this guide sets the frame it fits in.

## Rules for both styles

### Mood

**Torchlight on slate.** Dark blue-grey panels over a darkened scene; warm parchment and gold for
headers and highlights; red only for danger and damage. The darkness has its own violet, so it
never reads as a dim tile. Ornament is rare: the parchment ribbon is kept for big moments (the
victory stages, screen titles). In battle the palette is cooler and the sides are coloured: ally
blue against enemy orange.

### Base resolution

- **Base viewport 1280×720**, `canvas_items` stretch, aspect `expand`. It scales ×1.5 to
  1920×1080 and ×1 on the Steam Deck's 1280×800 (the extra height is spare room).
- **Sizes are in base units** (1 unit = 1 px on the Deck, 1.5 px at 1080p).
- **Spacing:** a 4-unit grid; panels pad 12, rows pad 8 vertically and 12 horizontally, gaps
  between rows 4, between groups 16.
- **Targets:** anything clickable is at least 32 units tall.

### Depth: no drop shadows

Nothing draws a drop shadow (`tests/ui/theme/` checks every style box in both themes). Layers are
separated by:

- the panel colour against what is behind it;
- a 1-unit border;
- a dim layer behind a panel: `bg` at 60% under the pause menu (`UiTokens.DIM_PAUSE_ALPHA`), at
  85% under the victory sequence (`UiTokens.DIM_VICTORY_ALPHA`).

Focus outlines and background glows are not shadows, and stay.

### Colour is never the only signal

Every state pairs a colour with a shape, icon or word: intents, objective tiles, seat colours,
banners, Block. Wherever a seat's colour shows, the seat's name shows beside it.

### Focus and hover

- **Keyboard and pad focus:** a 2-unit outline in the style's gold (`accent` out of battle,
  `combat_gold` in battle) and the row lightened.
- **Mouse hover:** the lighter row alone, no outline, so pad focus can always be found.
- Every focusable element shows focus; nothing relies on hover alone (a tooltip opens on focus as
  well as hover).
- **Disabled:** a control at 45% opacity (`UiTokens.DISABLED_ALPHA`), its text muted. Refused
  options say why (as UI13 and UI14 do).

### Art in choices

Wherever the player picks a unit, weapon, map stop or heirloom, its art shows beside the name:

- unit sprites in unit rows and chips (unit pickers, vote rows, swap chips, send lists, wielder
  lists);
- 32×32 weapon art in weapon rows and slots;
- the stop icon in vote rows;
- heirloom icons in lists.

### Icons

- **Icons beside text:** traits, heirlooms, menu actions, log types and objective lines carry a
  16 to 24 unit icon beside their text. It backs up the rule that colour is never the only signal.
- **Godot_FE's painted icons** (`Godot_FE/resources/sprites/`) wherever one fits.
- **Otherwise one placeholder style:** a flat symbol in the style's gold on a dark circle (panel
  fill, 1-unit border), like UI14's rune slots. Every placeholder is listed in
  rebalance-and-features.md RF-008 until the art pass.
- Icons sit on a 24-unit grid (16 in dense rows, 32 in the heirloom bar and reward rows).
- At-rest icons that should stay out of the way (the heirloom bar) sit at 50% opacity and come to
  full on hover, focus or when they fire.

### Empty slots

Empty slots are shown, not hidden, with a muted label ("No prefix", "Empty", an empty Equipment
slot or Pouch), so the layout and the player's sense of what is possible stay stable.

### Motion

Tweens only (no new animation in the MVP). Panels fade and slide in over 150 ms; stage changes
(the victory sequence, phase banners) over 250 ms; everything skippable follows the battle's
playback speed and skip.

## Part 1: Out of battle

The hand-off's `outOfBattle` set is this part's tokens unchanged: every hex below is the same.

### Colour tokens

Every colour comes from a token. Names are the theme's: the colours of the `Palette` type in
`ui/theme/game_theme.tres`. Code reads them through `UiTokens` (`ui/theme/ui_tokens.gd`), as
`UiTokens.color(UiTokens.DANGER)`.

| Token | Hex | Use |
|-------|-----|-----|
| `bg` | `#14171c` | Screen background, the dim layers (60% under pause, 85% under victory) |
| `panel` | `#2a3038` | Panels, menus, tooltips, rows at rest |
| `panel_raised` | `#3a434d` | Hovered and focused rows and buttons |
| `border` | `#4a5560` | Panel and row borders |
| `text` | `#e8e2d4` | Body text, names, numbers |
| `text_muted` | `#a6afb9` | Secondary text, disabled labels, the event log's tiles and times |
| `accent` | `#d9b45a` | Focus, highlights, gold amounts, headers on dark |
| `parchment` | `#d8c9a3` | The ribbon header's fill (its text is `bg`) |
| `danger` | `#c8463c` | Damage, enemy intents, lethal warnings, the danger zone |
| `danger_fill` | `#9e352e` | The fill of danger chips under `text`: warnings, the turn counter past par, the "Enemy" chip, the enemy phase banner |
| `heal` | `#5fae6b` | Healing, positive changes |
| `block` | `#6fa3d8` | Block, the player side's colour |
| `darkness` | `#6b4fa0` | The darkness's layers, its phase banner and its log lines |
| `danger_text` | `#f4978e` | `danger`'s hue as text on panels: damage keywords in effect text |
| `heal_text` | `#7fbe89` | `heal`'s hue as text on panels: healing keywords in effect text |
| `block_text` | `#89b4df` | `block`'s hue as text on panels: Block keywords in effect text |
| `darkness_text` | `#bba5ea` | `darkness`'s hue as text on panels: the darkness keyword |
| `seat_0` | `#1f5ae0` | Seat 0, the host: its units' outlines (solo's too) and its marks in co-op |
| `seat_1` | `#4be37a` | Seat 1 (Player 2), likewise; also its text on panels |
| `seat_2` | `#e486f5` | Seat 2 (Player 3), likewise |
| `seat_3` | `#fff06a` | Seat 3 (Player 4), likewise; also its text on panels |
| `seat_0_text` | `#8fb0ff` | `seat_0`'s hue as text on panels: the HUD's headers on the host's map |
| `seat_2_text` | `#eb9cf7` | `seat_2`'s hue as text on panels |
| `fire` | `#d98c3c` | The camp's background glow; never text |
| `rarity_common` | `#a6afb9` | A Common item: its art frame, and its rarity as text on panels |
| `rarity_uncommon` | `#89b4df` | An Uncommon item, likewise |
| `rarity_rare` | `#6fd6c8` | A Rare item, likewise |
| `rarity_legendary` | `#bba5ea` | A Legendary item, likewise |
| `panel_sunken` | `#1c2026` | A row set back below the panels: New Run's default weapon row (`SunkenRowPanel`, drawn at 75%) |

- **Contrast:** `text` and `text_muted` on `panel` and `panel_raised` meet WCAG AA (4.5:1):
  `text` 10.30:1 on `panel` and 7.78:1 on `panel_raised`, `text_muted` 5.99:1 and 4.52:1
  (`tests/ui/theme/` measures them).
- **Chips:** `danger` and `darkness` fail as text on `panel` (2.79:1 and 2.06:1), so text that
  carries them is `text` on a filled chip: `danger_fill` (5.42:1) or `darkness` (5.00:1). Plain
  `danger` under `text` is only 3.70:1, which is why danger chips have their own fill.
- **Keyword text** (TX3, [keywords.md](keywords.md); drafts for the user to confirm): effect
  text colours each keyword by its group, through the `EffectText` theme type's `keyword_*`
  colours. A hue that fails as text gets a lighter tint of its own: `danger_text` 6.12:1 on
  `panel` and 4.62:1 on `panel_raised`, `block_text` 6.12:1 and 4.62:1, `heal_text` 6.10:1 and
  4.61:1, `darkness_text` 6.14:1 and 4.63:1; the accent group is `accent` itself (6.73:1 and
  5.08:1). `tests/ui/theme/` measures each. `EffectTextMuted` is the muted 14-unit look
  (`HudNote`, `MutedLabel`) with the same keyword colours.
- **Seat colours** (RF-068): one per co-op seat by join order, read as
  `UiTokens.seat_color(seat)` and `UiTokens.seat_text_color(seat)`. A player unit's sprite
  outline takes its owner's colour; co-op rows carry a seat swatch; on a teammate's map the HUD's
  left-column panels take its owner's colour on their borders and headers, and the event log its
  frame's border (the `HudPanelSeatN`, `HudHeadingSeatN`, `ViewingChipSeatN` and
  `EventLogPanelSeatN` types in `battle_theme.tres`, which keep these colours until the co-op
  battle step moves them to the battle seats). They are kept apart from `block`, `heal`,
  `darkness`, `accent` and the enemy's dark red by hue, and from each other in greyscale too
  (relative luminance 0.13, 0.58, 0.40, 0.85) and under protan, deutan and tritan simulation.
  `seat_0` (2.28:1) and `seat_2` (4.32:1 on `panel_raised`) fail as text, so their text tints
  carry them: `seat_0_text` 6.22:1 on `panel` and 4.70:1 on `panel_raised`, `seat_2_text`
  6.74:1 and 5.09:1; `seat_1` (7.96:1, 6.01:1) and `seat_3` (11.36:1, 8.58:1) pass as they
  are. `tests/ui/theme/` measures each.
- **Rarity** (the boards' `rarity` colours, P24 372, a draft for the user to confirm): Common to
  Legendary each have a token; a Basic or Unique item and an heirloom take `border`. Each passes
  as text on `panel` and `panel_raised` (`tests/ui/theme/` measures them).
- **Keyword tooltip:** a tooltip panel, the keyword's name in Alegreya in its colour
  (`KeywordTooltipName`), its explanation below in body text; several stack in a column beside
  the card, 4 units apart; under it (else over it) for a card in a row of choices.

### Fonts

Two fonts, both under the SIL Open Font License, shipped in `bandit-bash/assets/fonts/` with their
licence files:

- **Alegreya** (serif), Bold: headers, unit and item names, the ribbon.
- **Source Sans 3** (sans): body text, numbers. Its digits are tabular, so HP, damage and gold
  line up in columns.

### Sizes

| Role | Font | Base units | At 1080p |
|------|------|-----------|----------|
| Screen title, ribbon | Alegreya Bold | 24 | 36 |
| Header, unit name | Alegreya Bold | 18 | 27 |
| Body | Source Sans 3 | 16 | 24 |
| Small labels, tooltips' footers | Source Sans 3 | 14 | 21 |
| Big numbers (damage, grades) | Source Sans 3 Bold | 28 | 42 |

**Floor:** no text below 14 base units out of battle, so nothing on the Deck is under 14 px. The
scene scan fails any scene outside `ui/battle/` that uses a type under 14.

### Panels, rows and buttons

- **Panel:** `panel` fill, 1-unit `border`, corner radius 4. A panel over the board or another
  screen sits on a dim layer, never a shadow.
- **Row** (menus, reward lists): full width, an icon on the left (24 units), label, and a value
  or hint on the right. Its looks:

  | State | Look |
  |-------|------|
  | Rest | `panel` fill, 1-unit `border` |
  | Hover | `panel_raised` fill, 1-unit `border` |
  | Focus | `panel_raised` fill, 2-unit `accent` outline |
  | Disabled | the rest look at 45% opacity, text `text_muted` |

- **Button:** a row with centred text. The primary button of a screen (Continue, Start) uses an
  `accent` border at rest and on hover (theme type `PrimaryButton`).
- **Ribbon header:** `parchment` fill with `bg` text in Alegreya; only on screen titles and the
  victory stages.
- **Tooltip:** a panel, at most 320 units wide; name in Alegreya, then body text, then muted
  footer (tier, counter).
- **Empty slot** (an empty save card): a borderless `panel` inside a 1-unit dashed `border` edge,
  3 on and 2 off, at the panel's radius. A style box can't dash: the `DashedBorder` scene
  (`ui/common/dashed_border.tscn`) draws it round its parent, its first child.
- **Alert** (a screen's error, as MainLoadError draws it): a 3-unit `danger` left edge on `danger`
  at 12% (theme type `AlertPanel`), a `danger_text` "!" and the line in body text (`MenuAlert`).

### Background glow

One radial gradient behind a screen's focal art, drawn under everything else, with no blur and no
shader: the `BackgroundGlow` scene (`ui/common/background_glow.tscn`), a `TextureRect` with a
two-stop `GradientTexture2D` (the colour at the glow's alpha, fading to clear). It fills its
parent, lets the mouse through, and is the screen's first child. Its exports are `colour`,
`alpha`, `centre` and `fade_radius` (fractions of its rect), and `preset`, which sets all four:

| Preset | Colour | Alpha | Centre | Fades at | From |
|--------|--------|-------|--------|----------|------|
| `EVENT` | the event's glow colour, else the art's brightest warm hue (the goblet gives `danger`) | 0.10 | 30% / 45% | 55% | `tokens.json`, Event board |
| `MAP` | `accent` | 0.06 | 50% / 70% | 60% | CampaignMap board |
| `TREASURE` | `accent` | 0.16 | its rect's centre | its rect's edge | Treasure board |
| `CAMP` | `fire` | 0.16 | its rect's centre | its rect's edge | Camp board |
| `MAIN_EXTRA` | `darkness` | 0.10 | 70% / 40% | 60% | Main board |
| `COMMANDER` | `accent` | 0.13 | its rect's centre | its rect's nearest edge | NewRun board (520 × 620 behind the hero column) |

`EVENT` keeps the colour the event screen sets. The treasure and camp glows sit behind their
focal art, sized to it. Each screen places its own glow in its screen step.

## Part 2: Battle

The battle style is the hand-off's v11 combat style (`tokens.json` → `combat`). It covers every
scene under `ui/battle/` (each sets `battle_theme.tres` on its root) and every battle overlay:
pause, options and the co-op panels. The pause menu and its options panel are shared scenes in
`ui/common/`; they move to the battle theme in battle with the pause step.

### Combat colour tokens

The colours of the `CombatPalette` type in `ui/theme/battle_theme.tres`, read as
`UiTokens.combat_color(UiTokens.COMBAT_ALLY)`. No combat name is also an out-of-battle token, so a
token read through the wrong set logs an error and shows magenta.

| Token | Hex | Use |
|-------|-----|-----|
| `combat_screen` | `#14171c` | The battle screen's background |
| `combat_panel` | `#262b33` | Panels at rest |
| `combat_panel_border` | `#3a424d` | Panel and row borders |
| `combat_chip` | `#3a414b` | Chips, hovered and focused rows |
| `combat_inset` | `#1f242b` | Wells set into a panel (stat grids, slots) |
| `combat_hint_bar` | `#1c2128` | The control hint bar's fill |
| `combat_text` | `#edebe6` | Body text, names, numbers |
| `combat_text_soft` | `#d4d9e0` | Secondary text a step below `combat_text` |
| `combat_text_muted` | `#b4bcc6` | Muted text; the text on a chip where `combat_label` would fail |
| `combat_label` | `#9aa3ae` | Small captions and labels; never on a chip |
| `combat_ally` | `#6aa9ff` | The player side's hue (marks, fills) |
| `combat_ally_text` | `#8fc0ff` | `combat_ally` as text |
| `combat_ally_tint` | `#24344a` | A panel tinted to the player side |
| `combat_enemy` | `#f08a4b` | The enemy side's hue (marks, fills) |
| `combat_enemy_text` | `#f6a979` | `combat_enemy` as text |
| `combat_enemy_tint` | `#4a2e22` | A panel tinted to the enemy side |
| `combat_block` | `#cfe3f7` | Block: its chip and badge |
| `combat_gold` | `#e3b341` | Focus, highlights, the selected unit's outline |
| `combat_gold_text` | `#ffe08a` | Gold text that must stand out |
| `combat_loss` | `#ff6b6b` | Damage and HP lost |
| `combat_loss_text` | `#ff8a8a` | `combat_loss` as text on a chip or the enemy tint |
| `combat_heal` | `#7fd08c` | Healing and HP gained |
| `combat_dark` | `#b48cff` | The darkness's hue |
| `combat_dark_text` | `#d9c7ff` | `combat_dark` as text |
| `combat_grass` | `#4f8e39` | The boards' grass tile; never text |
| `combat_selected_outline` | `#e3b341` | The selected unit's outline (see Sizes) |

**Seats in battle:** seat 0, the host, takes the ally blue; joining players their own colour.
Read as `UiTokens.combat_seat_color(seat)` and `UiTokens.combat_seat_text_color(seat)`.

| Seat | Edge | Text |
|------|------|------|
| 0 (host) | `combat_seat_0` `#6aa9ff` | `combat_seat_0_text` `#8fc0ff` |
| 1 | `combat_seat_1` `#5bd98a` | `combat_seat_1_text` `#8ee6ae` |
| 2 | `combat_seat_2` `#e486f5` | `combat_seat_2_text` `#efa9fa` |
| 3 | `combat_seat_3` `#f2e66b` | `combat_seat_3_text` `#f7ee9a` |

**Ranges, intents and objective tiles** (translucent ones at the alpha shown):

| Token | Colour | Use |
|-------|--------|-----|
| `range_move` | `#6aa9ff` at 30% | The move range's tile fill |
| `range_move_edge` | `#8fc0ff` at 22% | Its tile edge |
| `range_attack` | `#ff6b6b` at 28% | The attack range's tile fill |
| `range_attack_edge` | `#ff6b6b` at 40% | Its tile edge |
| `intent_attack` | `#ff6b6b` | Attack (✕) |
| `intent_heal` | `#7fd08c` | Heal (+) |
| `intent_guard` | `#aec4da` | Guard (a battlement, never the Block shield) |
| `intent_advance` | `#f6a979` | Advance (») |
| `intent_use_object` | `#d4d9e0` | Use object (a hand) |
| `intent_signature` | `#ffd45c` | Signature (a four-point star) |
| `intent_song` | `#6fd6c8` | The song marker |
| `intent_target_rule` | `#b4bcc6` | The tooltip's target rule line and glyph |
| `intent_chip` | `#101318` at 82% | An intent chip's fill on the map |
| `intent_chip_preview` | `#1d2836` | Its fill while a move is previewed |
| `intent_chip_preview_edge` | `#8fc0ff` | Its edge while a move is previewed |
| `intent_chip_changed` | `#8fc0ff` | An intent the previewed move changes |
| `tile_seize` | `#ffcc33` | Seize: edge and flag |
| `tile_seize_fill` | `#ffcc33` at 22% | Seize: fill |
| `tile_defend` | `#33d9bf` | Defend: edge and shield |
| `tile_defend_fill` | `#33d9bf` at 20% | Defend: fill |
| `tile_defend_danger` | `#ff6b6b` | Defend with an enemy on it: edge and "!" |
| `tile_defend_danger_fill` | `#ff6b6b` at 32% | Its fill |
| `tile_reinforce` | `#ff801a` | Reinforcement point: hatch, edge and horn |
| `tile_reinforce_wave_text` | `#ffb27a` | Its "Turn N" chip's text |
| `tile_reinforce_closed` | `#8a939e` | Closed reinforcement point: edge and strike |
| `tile_reinforce_closed_fill` | `#14171c` at 16% | Its fill |
| `tile_leader_badge` | `#101318` at 70% | Behind a leader's crown |
| `tile_boss_badge` | `#5a1e1e` | Behind a boss's crown |

The December 6 bars, turn panel and Tile panel (`tokens.json` → combat: chips, phaseChips,
turnPanelDarknessArrived, tilePanel):

| Token | Value | Use |
|---|---|---|
| `bar_defeat` | `#ff5a5a` | The HP a forecast's defeat takes; the bar's glow |
| `bar_broken_glow` | `#f0963c` | The Stance bar's glow when a forecast breaks it |
| `chip_defeated` | `#b8323a` | The Defeated and Destroyed chips |
| `chip_broken` | `#ad5f1a` | The Broken chip (the board's `#b5651d` is 4.34:1 under white) |
| `chip_ink` | `#ffffff` | Text and icon on those chips |
| `phase_player` | `#1f2a37` | The player phase chip, under `combat_ally_text` |
| `phase_enemy` | `#2d2622` | The enemy phase chip, under `combat_enemy_text` |
| `phase_darkness` | `#3a2f55` | The darkness phase chip, under `combat_dark_text` |
| `phase_preparing` | `#1c2026` | The Preparing chip before turn 1, under `combat_text_soft` |
| `track_dark` | `#28243a` | The turn panel once the darkness has arrived |
| `track_dark_border` | `#7a5fbf` | Its border |
| `tile_use` | `#8fb8ff` | A usable object's icon and hint edge on the Tile panel |
| `tile_use_hint` | `#1e2838` | Its hint's fill, under `tile_use_hint_text` |
| `tile_use_hint_text` | `#c7daff` | Its hint's text |
| `tile_seize_hint` | `#2d2a1e` | A Seize tile's hint, under `combat_gold_text` |
| `tile_defend_hint` | `#1b2e2c` | A Defend tile's hint, under `tile_defend_hint_text` |
| `tile_defend_hint_text` | `#8febdd` | Its text |
| `tile_danger_hint` | `#3a1e22` | A Defend tile with an enemy on it, under `tile_danger_hint_text` |
| `tile_danger_hint_text` | `#ffb3b3` | Its text |
| `tile_reinforce_hint` | `#33251a` | A reinforcement point's hint, under `tile_reinforce_wave_text` |
| `tile_closed_hint` | `#22262c` | A closed point's or a used object's hint, under `combat_text_soft` |

The edge widths, hatch and badge shapes of the tiles are in `tokens.json` → `objectiveTiles`, for
the objectives step.

**Contrast:** every combat text colour on every combat fill (screen, panel, inset, hint bar, chip,
ally tint, enemy tint) meets 4.5:1 (`tests/ui/theme/combat_theme_cases.gd` measures all 130
pairs), but three pairs, which are never drawn:

| Pair | Ratio | Drawn instead |
|------|-------|---------------|
| `combat_label` on `combat_chip` | 4.04:1 | `combat_text_muted`, 5.37:1 |
| `combat_loss` on `combat_chip` | 3.71:1 | `combat_loss_text`, 4.54:1 |
| `combat_loss` on `combat_enemy_tint` | 4.44:1 | `combat_loss_text`, 5.43:1 |

On the panel: `combat_text` 11.94:1, `combat_text_muted` 7.42:1, `combat_label` 5.57:1. The side
hues `combat_ally`, `combat_enemy` and `combat_dark` are for marks and fills; as text they use
their `_text` tints. Every battle label drawn on a filled box (warnings, the enemy chip) is
measured on that fill too.

### Fonts

- **Fira Sans** (sans; SIL OFL, `assets/fonts/fira_sans/`, weights 400, 500, 600 and 700): body
  text, numbers, the HUD, the event log, the board. The battle theme's default font is Fira Sans
  400 with tabular digits; bold text is Fira Sans 700.
- **Alegreya** at weight 800: titles (panel titles, phase banners, headers, unit names).
- The icon font (Material Design Icons) for the modifier glyphs.

### Sizes

The combat type scale, as Label types in `battle_theme.tres`:

| Role | Type | Font | Base units |
|------|------|------|-----------|
| Label (captions) | `CombatLabel` | Fira Sans 700, `combat_label` | 12 |
| Small | `CombatSmall` | Fira Sans 400, `combat_label` | 12 |
| Body | `CombatBody` | Fira Sans 400, `combat_text_muted` | 13 |
| Emphasis | `CombatEmphasis` | Fira Sans 400, `combat_text_soft` | 14 |
| Panel title | `CombatPanelTitle` | Alegreya 800, `combat_text` | 15 |
| Banner title | `CombatBannerTitle` | Alegreya 800, `combat_text` | 28 |

- **Floor:** no text below 12 base units in battle; labels the boards draw at 11 are 12. Only
  scenes under `ui/battle/` may use a type under 14 (the scene scan fails any other).
- The battle HUD's existing types (`HudText`, `HpBarLabel`, `EventLogText` and the rest) keep
  their sizes, 14 and up, until each screen step rebuilds them on the scale.
- **Radii** (`UiTokens.combat_size()`): panels 8 (`radius_panel`), rows and buttons 6
  (`radius_row`), chips 4 (`radius_chip`).
- **The selected unit:** a 3-unit `combat_selected_outline` outline, corner radius 8
  (`selected_outline_width`, `selected_outline_radius`).

### Panels, rows and buttons

- **Panel:** `combat_panel` fill, 1-unit `combat_panel_border`, radius 8, no shadow.
- **Row and button:** at rest `combat_panel` with its border; hover and focus `combat_chip`; focus
  adds the 2-unit `combat_gold` outline; radius 6. Disabled as in both styles.
- **Hint bar:** `combat_hint_bar` fill.
- **Chips** (warnings, the enemy chip, the viewing chip): radius 4.

### How the battle theme is built

Godot reads a control's look from its own scene's theme first, through the type's whole chain
(`HudNote`, then `Label`), before it tries the project theme. So a base type the battle theme sets
(`Label`'s colour) would hide a project-theme variation's own (`HudNote`'s muted colour). To keep
every type's look, the battle theme declares every colour, style box and font a project-theme type
declares, in the battle style (`tests/ui/theme/` checks it). A type added to `game_theme.tres`
gets its battle look in `battle_theme.tres` in the same change.

Today's types take the battle style's neutrals through the theme alone:

| Out of battle | In battle |
|---------------|-----------|
| `panel` `#2a3038` | `combat_panel` `#262b33` |
| `panel_raised` `#3a434d` | `combat_chip` `#3a414b` |
| `border` `#4a5560` | `combat_panel_border` `#3a424d` |
| `text` `#e8e2d4` | `combat_text` `#edebe6` |
| `text_muted` `#a6afb9` | `combat_text_muted` `#b4bcc6` |
| `accent` `#d9b45a` | `combat_gold` `#e3b341` |
| Source Sans 3 | Fira Sans |
| Alegreya 700 | Alegreya 800 |

The side, intent, darkness, HP and seat colours on today's board (the enemy's `danger` red, the
player side's `block` blue, the intent and object glyphs, the stance pips) stay as they are until
each element's screen step moves it to the combat tokens, so no screen shows the old red beside
the new orange. Many of them are drawn by code from the out-of-battle tokens, which the theme
alone can't recolour.

### Profile marks

The held weapon's profile shows as its line icon (WeaponTypes; P24 460 to 469), drawn by
`ProfileMark` from the white SVGs in `assets/icons/profiles/` (24-unit view, round strokes) and
tinted as it draws. Power, Balance and Nimble each have an icon; **None (bows, gauntlets, the
Shieldmace) has none, anywhere**. The profile gives the profile rule: Smash, Slip or Steadfast.

| Profile | Icon |
|---------|------|
| Power | a hammer: a tilted square head on a handle |
| Balance | a seesaw: a level beam on a triangle |
| Nimble | a feather: a curved quill with two barbs |
| None | no icon |

- **On the map token:** the tab rising from the band's left (MapUnits7) holds a 10.5-unit circle
  in the unit's seat's colour, else its side's (`combat_ally`, `combat_enemy`), gray
  (`combat_label`) with the band's edge while the unit is spent, and on it the icon in
  `combat_screen`, at 0.54 of the circle and drawn from the heavier `_tab` SVGs (stroke 4.5 in
  24). A None weapon has no tab. A unit on neither side (a map object standing as a unit) shows
  nothing.
- **The side reads by colour alone** on the token (band edge, HP fill, tab circle), with each
  side's sprites, enemies' intent chips and the unit panel's Enemy chip; RF-039's filled and
  hollow marks are gone (P24 466 asks whether the token needs a cue that isn't colour).
- **Beside a weapon's name:** the HUD unit panel's weapon line (14 units) and the unit detail's
  gear cards (16) lead the name with the icon in the seat's or side's text colour;
  `WeaponCompare`'s Profile values lead with it in the heading's gold.
- **It follows the weapon in hand:** it changes as each `WEAPON_SWAPPED` plays (the only fact that
  changes a held weapon in battle), from that fact's weapon.
- **The board key** (the pause menu's Board Key, on the battle screen only) has a row per profile:
  a 40-unit tile on `combat_chip`, radius 8, the icon at 26 in `combat_text` with the name under
  it at 13; None's tile dashed, reading "none". Each row then names the profile and its rule
  ("Power · Smash: …"; None "no rule"). The key has no side rows.
- **Its tooltip:** the mouse over a token's tab shows the profile and its rule ("Power: Smash"),
  with the footer "The weapon in hand's rule"; None has no tab and so no tooltip. The pad reaches
  each rule through the unit detail's weapon card and the board key; the board adds no key for it
  (P19 question 66).
- **Sharpness:** the SVGs import at 4× (96 pixels), lossless with mipmaps, and the mark samples
  them with mipmaps, so the key's 26-unit icon stays sharp up to a 3840×2160 window.
- **The greyscale check:** capture group `336_battle_profile_marks` shoots the board with every
  profile on both sides, then the same board through a luminance overlay, so each icon can be
  checked without colour.
