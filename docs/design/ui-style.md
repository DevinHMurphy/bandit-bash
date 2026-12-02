# UI Style Guide

How Bandit Bash's UI looks: colours, fonts, sizes, panels, focus and icons. Every screen follows
it through one shared theme (P15 UL1); a scene sets no colour, font or size of its own outside the
theme's tokens.

**Status:** decided November 18, 2026 (user; P15 UL0, [ui-lift.md](ui-lift.md)). Revised the same
day with UL1 (user): `text_muted` lightened from `#9aa3ad` so it meets the contrast line on
`panel_raised`, the row looks set state by state, the 14-unit floor applied to the board.
Revised November 19, 2026 with UL3 (user): the `danger_fill` token for danger chips.
Revised November 30, 2026 with P15 UL22 (RF-068): the four seat colours and two text tints,
proposed for the user to confirm (P11 questions 196 onward). Revised the same day with P11 UL24:
the event log's frame in the seat colours too.
Placeholder art stays until the art pass; this guide sets the frame it fits in.

## Mood

**Torchlight on slate.** Dark blue-grey panels over a darkened scene; warm parchment and gold for
headers and highlights; red only for danger and damage. The darkness has its own violet, so it
never reads as a dim tile. Ornament is rare: the parchment ribbon is kept for big moments (the
victory stages, screen titles).

## Colour tokens

Every colour comes from a token. Names are the theme's: the colours of the `Palette` type in
`ui/theme/game_theme.tres`, the project theme. Code reads them through `UiTokens`
(`ui/theme/ui_tokens.gd`), as `UiTokens.color(UiTokens.DANGER)`.

| Token | Hex | Use |
|-------|-----|-----|
| `bg` | `#14171c` | Screen background, the victory overlay's base (at 85% over the board) |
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

- **Disabled:** a control at 45% opacity, its text `text_muted`. Refused options say why (as UI13
  and UI14 do).
- **Contrast:** `text` and `text_muted` on `panel` and `panel_raised` meet WCAG AA (4.5:1):
  `text` 10.30:1 on `panel` and 7.78:1 on `panel_raised`, `text_muted` 5.99:1 and 4.52:1
  (`tests/ui/theme/` measures them). Colour is never the only signal: an icon, word or shape goes
  with it.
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
  `EventLogPanelSeatN` types in `battle_theme.tres`). They are kept apart
  from `block`, `heal`, `darkness`, `accent` and the enemy's dark red by hue, and from each
  other in greyscale too (relative luminance 0.13, 0.58, 0.40, 0.85) and under protan, deutan
  and tritan simulation. Wherever a seat's colour shows, the seat's name shows beside it.
  `seat_0` (2.28:1) and `seat_2` (4.32:1 on `panel_raised`) fail as text, so their text tints
  carry them: `seat_0_text` 6.22:1 on `panel` and 4.70:1 on `panel_raised`, `seat_2_text`
  6.74:1 and 5.09:1; `seat_1` (7.96:1, 6.01:1) and `seat_3` (11.36:1, 8.58:1) pass as they
  are. `tests/ui/theme/` measures each.
- **Keyword tooltip:** a tooltip panel, the keyword's name in Alegreya in its colour
  (`KeywordTooltipName`), its explanation below in body text; several stack in a column beside
  the card, 4 units apart; under it (else over it) for a card in a row of choices.

## Fonts

Two fonts, both under the SIL Open Font License, shipped in `bandit-bash/assets/fonts/` with their
licence files:

- **Alegreya** (serif): headers, unit and item names, the ribbon, phase banners.
- **Source Sans 3** (sans): body text, numbers, the HUD, the event log. Its digits are tabular, so
  HP, damage and gold line up in columns.

## Base resolution and sizes

- **Base viewport 1280×720**, `canvas_items` stretch, aspect `expand`. It scales ×1.5 to
  1920×1080 and ×1 on the Steam Deck's 1280×800 (the extra height is spare room).
- **Sizes are in base units** (1 unit = 1 px on the Deck, 1.5 px at 1080p):

  | Role | Font | Base units | At 1080p |
  |------|------|-----------|----------|
  | Screen title, ribbon | Alegreya Bold | 24 | 36 |
  | Header, unit name | Alegreya Bold | 18 | 27 |
  | Body | Source Sans 3 | 16 | 24 |
  | Small labels, the log, tooltips' footers | Source Sans 3 | 14 | 21 |
  | Big numbers (damage, grades) | Source Sans 3 Bold | 28 | 42 |

- **Floor:** no text below 14 base units, so nothing on the Deck is under 14 px. This holds on
  the board too: HP numbers, Block badges, object tags, intent numbers.
- **Spacing:** a 4-unit grid; panels pad 12, rows pad 8 vertically and 12 horizontally, gaps
  between rows 4, between groups 16.
- **Targets:** anything clickable is at least 32 units tall.

## Panels, rows and buttons

- **Panel:** `panel` fill, 1-unit `border`, corner radius 4, a soft shadow (`bg` at 50%, 4 units
  down) where it floats over the board.
- **Row** (menus, reward lists, the event log's filters): full width, an icon on the left (24
  units), label, and a value or hint on the right. Its looks:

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

## Focus and hover

- **Keyboard and pad focus:** a 2-unit `accent` outline and the row lightened to `panel_raised`.
- **Mouse hover:** the lighter row alone, no outline, so pad focus can always be found.
- Every focusable element shows focus; nothing relies on hover alone (a tooltip opens on focus as
  well as hover).

## Icons

- **Godot_FE's painted icons** (`Godot_FE/resources/sprites/`) wherever one fits.
- **Otherwise one placeholder style:** a flat `accent` symbol on a dark circle (`panel` fill, 1-unit
  `border`), like UI14's rune slots. Every placeholder is listed in rebalance-and-features.md
  RF-008 until the art pass.
- Icons sit on a 24-unit grid (16 in dense rows, 32 in the heirloom bar and reward rows).
- At-rest icons that should stay out of the way (the heirloom bar) sit at 50% opacity and come to
  full on hover, focus or when they fire.

## Motion

Tweens only (no new animation in the MVP). Panels fade and slide in over 150 ms; stage changes
(the victory sequence, phase banners) over 250 ms; everything skippable follows the battle's
playback speed and skip.

## Profile marks

Every unit's HP bar ends in a `ProfileMark` (RF-039; P15 UL11 decisions, questions 29 to 35). Its
shape gives the held weapon's profile (and so its profile rule: Smash, Slip or Steadfast), and its
style gives the unit's side, so both read
in greyscale and for a colour-blind player. It replaces UL6's side shape (a circle for the player
side, a diamond for the enemy).

| Profile | Shape |
|---------|-------|
| Power | a square |
| Balance | a circle |
| Nimble | an upward triangle |
| None (bows, gauntlets, the Shieldmace) | a short horizontal bar, half as tall as it is wide |

- **The side rule:** the player side's mark is filled in `block`; the enemy's is a 2-unit hollow
  outline in `danger` (brighter than `danger_fill`, so a thin line reads on dark tiles). Both
  carry a 1-unit `bg` edge just outside the shape, so they read on any tile. A unit on neither
  side (a map object standing as a unit) shows no mark.
- **Size:** 14 units, the bar 14 × 7, left of the HP bar with the edge clear of it.
- **It follows the weapon in hand:** it changes as each `WEAPON_SWAPPED` plays (the only fact that
  changes a held weapon in battle), from that fact's weapon.
- **Elsewhere:** the unit detail's Weapon and Stowed rows lead their profile line with the same
  mark, in the unit's side's style. The board key (the pause menu's Board Key, on the battle
  screen only) has a row per shape, naming the profile and its rule ("Power · Smash: …"; None "no
  rule"), then the side rule.
- **Its tooltip:** the mouse over a mark on the board shows the profile and its rule ("Power:
  Smash"), with the footer "The weapon in hand's rule". The pad reaches each rule through the unit
  detail's weapon row and the board key; the board adds no key for it (P19 question 66).
- **The greyscale check:** capture group `336_battle_profile_marks` shoots the board with every
  profile on both sides, then the same board through a luminance overlay. In greyscale every
  shape keeps its silhouette from the dark edge, and a player mark reads as a lighter solid fill.
  `danger` is close to the grass tiles' brightness, so on grass an enemy mark reads as a dark
  outline with the tile showing through: it differs from a filled mark by its open middle, not
  by the shade of its band.
