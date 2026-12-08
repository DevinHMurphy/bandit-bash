# Revision 6: the action menu, the pouch and unit detail

December 7 to 8, 2026. Answers request 6, Parts 1 and 2 (groups 12 and 14), and brings in the
reward card work and the screens it reaches (see "Reward cards and the screens they reach").
Parts 3 to 5 (intents, points back, art) follow in the next update of this file.

**Where the boards are.** Every revision 6 board is on its own canvas tab, **Revision 6**, as a
new board with a `6` in its name (`CActionMenu6`, `CPouchSwap6`, `CUnitDetail6`…). The revision 5
boards stay on their tabs, unchanged, for comparison. Pictures are in `png/combat/` under the same
names; the HTML is in `source/boards/`.

All boards are 1280×768 on the December 6 `HudScreen2` frame with the keyboard bar on, and the
frame's `stage` prop drives the hint bars. New stages in `HudHints`: `menu`, `menuAfter`,
`pouchSwap`, `pouchUse`, `pouchPassive`, `pouchTarget` and `detail`.

## Shared components changed

These affect every board that imports them, on every tab.

- **`HpBar`:** empty track `combat_chip` #3A414B (was #2A3038); Blocked and Defeated chips 17
  tall with 12 px text; a forecast reserves an 18 px slot (was 16).
- **`StanceBar`:** the Broken chip is #AD5F1A, 17 tall, 12 px text; 18 px forecast slot.
  **New: Stance above its maximum** (Triage). Pass `now` greater than `max`: the bar gets one
  segment per extra point, in pale gold #FFE08A behind a 2 px gold tick. A hit spends the extra
  point first.
- **`HudScreen2`:**
  - The unit panel's sample values follow the game's formulas: the Serjeant reads HIT 80, CRIT 25,
    CON 13. The Militia reads HIT 80, CRIT 25.
  - "Pouch: Heartbeet" is marked "(sample)".
  - **New:** under Haunted, the ban mark sits where the Block shield would.
  - `stage` takes the new stages listed above.
- **`HudHints`:**
  - New stages: `menu`, `menuAfter`, `pouchSwap`, `pouchUse`, `pouchPassive`, `pouchTarget` and
    `detail`.
  - The `menu` keyboard bar ends with "A U W V I S D · Act at once".
  - Unit detail's keyboard bar uses Q / E for the previous and next unit, as the battle table
    has it.
- **`MapScene7`:**
  - The Serjeant's token shows the Balance tab.
  - New prop `layout="adjacent"` puts the Militia next to the Serjeant. The target pick uses it.
- **`BarsReference6`** (Revision 6 tab) replaces `BarsReference`. It adds the two new Stance
  rows and a "Beside the HP bar" section: shield with count, no Block, Haunted's ban mark.

New tokens: `stance_over` #FFE08A; the Haunted mark uses the curse purple #C9A8FF.

## Part 1: the action menu

### CActionMenu6 (was CActionMenu)
**Fixed**
- Wedge names sit inside the wedges. The readout box under the ring is gone.
- Keyboard hotkeys sit just outside each wedge: Attack A, Use U, Wait W, Rune V, Cancel Esc,
  Item I, Shove S, Demolish D. The number keys 1 to 8 are gone.
- The ring's own hint bar is replaced by the frame's `menu` stage. The danger zone is on R3 (R).
- The Serjeant's token shows the Balance tab.

**Not fixed:** nothing outstanding.

### CActionMenu6Greyed (new)
Pointing at a greyed wedge, or pressing its key, shows its reason in a tag just outside the
wedge. Nothing else happens. The wedge gets a dashed grey outline in place of the gold one. The
board shows the Rune wedge after a move: "Runes are cast before moving, on the unit's own tile."

### CActionMenu6Reasons (new)
A sheet with a drafted reason for every greyed action, for your wording pass. Swap weapon and Use
item are on it too. Where two reasons apply, the first in the list wins. Spark's line is "Spark is
cast from the rune bar."

### CActionMenu6Peek (new)
Hold RT (F): the ring and its key badges fade to 15%. Release to point again.

### CActionMenu6Staff (new)
A Battle Medic holding Shelter, a Block staff.
- The **Staff** wedge takes Attack's slot (up) and its key, A. It shows whenever the held weapon
  is a Block or heal staff.
- Attack staves keep Attack.
- The ally in the staff's reach is tinted Block-blue. The token art is a stand-in.

### CActionMenu6After (new)
After acting, a unit that can move after acting (Freewing, Bloodhound's Collar) gets no ring.
- Its moves left show in blue.
- A on its own tile waits.
- A on a blue tile moves there, then waits.
- Hints: ✥ Move, A Wait or move here, W Wait (keyboard).

### CActionMenuRadial
Superseded. CActionMenu6 is the radial menu, so this board isn't redrawn.

### CRadialMotion6 (was CRadialMotion)
**Fixed**
- "1–8 also work" is gone. A greyed wedge's key shows its reason.
- Peek is hold RT or F.
- The board is 1280×768 on the `menu` stage.
- The controls are shorter so they sit on one row.

## Part 1: the pouch

### CPouchSwap6 (was CPouchSwap)
**Fixed**
- "Swapping ends Serjeant's turn." sits under the Swap button.
- Real values: the Ash Spear is Lance, Dmg 4, Hit 85, Crit 0, Rng 1, Wt 8. Simple Lance values
  are from `decisions.md`.
- `WeaponCompare` in its compact form, with Crit chance and Crit × rows.
- The hints are on the `pouchSwap` stage (R3).
- One line notes that Attack Speed doesn't change: the stowed weapon's weight counts as well.

**Not fixed:** the Simple Lance's weight (12) and the Ash Spear's profile ("?") are ours (112).

### CPouchSwap6Refused (new)
- Swap greyed: "Can't swap: Serjeant has already acted."
- The other refusal: "Can't swap: no stowed weapon."
- A note that the Sidearm free swap lives in the attack forecast.

### CPouchUse6 (was CPouchUse)
**Fixed**
- Heartbeet's text is the game's: "When eaten, heal the target for 5 HP and permanently give the
  target +5% HP growth."
- On the Serjeant: HP 40 / 40, already full; HP growth 85% → 90%.
- A uses chip reads "1 use left · this run".
- "Using it ends Serjeant's turn."
- The button reads "Then pick who takes it".
- No "Afterwards the pouch is empty." line.
- The Heartbeet is marked as a sample.
- The bar is the shared `HpBar`.

### CPouchUse6Target (new)
The target pick:
- the user and orthogonally adjacent allies are tinted green;
- adjacent tiles with nobody on them are dashed;
- the cursor is gold;
- the panel lists each taker with the HP change and the growth change.

The Militia takes it: HP 17 → 22 / 22, +5% HP growth. The hints are on the `pouchTarget` stage.

### CPouchUse6Spent (new)
"No uses left · this battle", with Use item greyed: "No uses left this battle. It refills when
the next battle starts."

A per-run item like Heartbeet leaves the pouch when spent. The item on this board is a
placeholder (109).

### CPouchPassive6 (new)
A trinket in the pouch (the Cleansed Goblet) has no action. Its effect counts while carried. Keys
and lockpicks read the same way: "Spent by using a locked door or chest."

## Part 2: unit detail

### CUnitDetail6 (was CUnitDetail)
**Fixed**
- **Base stats** in the game's order, with growths: MGT, SPD, DEF, RES, CON, MOV. HP growth
  sits beside HP in the header.
- **Effective grid** as the HUD panel has it: DMG, HIT, CRIT, AS, then DEF, RES, MOV.
  - DMG = weapon + MGT + effects.
  - HIT = weapon Hit + effects.
  - CRIT = 25 + weapon Crit + effects.
  - AS = SPD − max(0, weight − CON), with the Pouch's weight counted.
- Pressing A on a cell explains it. The board shows CRIT: "25 + Simple Lance 0. Only against an
  Exposed foe (Stance 0), for ×2 damage."
- Shove 1. Carried weight "12 of CON 13". The Serjeant's CON is 13.
- The header uses the shared `HpBar` and `StanceBar`, with the Block shield and count beside HP.
- The weapon line has its range and Default tag. The Pouch line reads "Heartbeet · Sample", as in
  the HUD panel.
- Item and trait details: **Short** (the default).

### CUnitDetail6Extended (was CUnitDetailExtended)
The same board with **Extended** details. Each item, trait and heirloom gains its detail rows.

### CUnitDetail6Bonus (was CUnitDetailBonus)
**Fixed**
- The Thief's real base values: HP 24, MGT 3, SPD 9, DEF 2, RES 1, CON 6, MOV 4, Stance 2.
- Opportunist "+15 Crit.", and "Picks locks".
- Three slots: Weapon, Equipment, Pouch. There is no Trinket slot.
- The Simple Dagger has its Default tag. Crits deal ×3 with a dagger.
- Prefix bonuses are gold, gear and trait bonuses blue, on the base stats and on the grid.

**Not fixed:** Mighty, the Iron Shield and the Band of Fortune are samples. The dagger's Hit 90 and Wt 3
are ours (112).

### CUnitDetail6Enemy (new)
The Brigand Captain:
- "Enemy" and "Leader" chips.
- "Prefix: Stalwart (+2 DEF)".
- An **Intent** section as the description is built: the action row, "Also use Command", and the
  target rule last in grey with its glyph.
- The Signature move.
- **Active modifiers** with live values: "Bedrock · Now: +6 DEF".

The DEF cell explains "base 6 + Stalwart 2 + Bedrock 6 (now)". Stats, weapon, prefix and level are
samples.

### CUnitDetail6Clouded (new)
Under Clouded Sight the Intent section reads "Intent —", with "Clouded Sight hides enemy
intents." The target rule is hidden too (110).

### CUnitDetail6States (new)
The Militia, Haunted and over its Stance maximum:
- The ban mark sits where the shield would.
- The Stance bar shows the extra point in pale gold: "Stance 3 / 2 · 1 over".
- The modifiers list Haunted ("Can't gain Block") and Triage ("Now: Stance 3 / 2").

## Adjustments from canvas comments (December 7)

- **Target and selected unit look different** (`CPouchUse6Target` comment).
  - The target cursor is a **reticle**: four gold corner brackets just outside the tile, and a
    tick at the middle of each side pointing in. It has no continuous outline.
  - The **selected unit** is a solid 3 px gold frame with a faint gold fill (14%), plus a gold
    pointer above the tile.
  - Both have a thin dark edge so they read on any terrain.
  - They're used on every revision 6 board. `source/boards/` and the pictures
    in `png/combat/` show them.
- **Gear cards take the reward cards' rarity styling** (`CUnitDetail6Extended` comment), on every
  Unit detail board:
  - a 3 px rarity band on top (Legendary: the purple-to-gold band);
  - the art frame in the rarity colour, square-cornered for weapons and rounder for Equipment and
    Pouch items;
  - the rarity written out under the name ("Common · lance");
  - a small gem from Uncommon up, and a hairline with a soft glow from Rare up;
  - the type's large faint glyph behind.

  The Thief's sample Pouch item is now the Band of Fortune (Uncommon, +10 Crit), so the board shows
  a gem; its CRIT reads 50.

## Reward cards and the screens they reach

The rarity card work from December 7 is part of this hand-off. Its full notes are in
`revision-5.md`, "Reward cards"; its colours are under `rarity` in `tokens.json`.

**Build these:**

| Board | What it is | Picture |
|---|---|---|
| `RewardCard` | One reward pick, any kind, in its rarity (270 × 360). Props `preset`, `rarity`, `focused` | `png/out-of-battle/RewardCard.png` |
| `RewardCards` | Every kind: weapons, equipment, trinkets and consumables, heirlooms, runes, units, in each rarity | `png/out-of-battle/RewardCards.png` |
| `WeaponCompare` | Now-vs-new weapon table: the new value green if better, red if worse, no +/− column; Crit chance and Crit × rows | `png/combat/WeaponCompare.png` |

**Screens that use them:**

- **`ItemPick`** (Reward: pick a weapon) is built from three `RewardCard`s.
- **`Armory`** uses `WeaponCompare` (full size).
- **`CPouchSwap6`** and **`CPouchSwap6Refused`** use it compact, in combat gold. The revision 5
  `CPouchSwap` uses it too.
- **The Unit detail gear cards** take the same rarity styling (see "Adjustments from canvas
  comments" above). They appear on `CUnitDetail6`, `CUnitDetail6Extended`, `CUnitDetail6Bonus`,
  `CUnitDetail6Enemy`, `CUnitDetail6Clouded` and `CUnitDetail6States`.

The heirloom cards on Unit detail don't yet take the rarity styling.

`LiveRewardCards` is the same board on the Live page.

## New questions

108. **The Staff wedge** takes Attack's slot and the A key whenever the held weapon is a Block or
     heal staff. Can a staff wielder also have an attack in the menu (a weapon stowed in the
     Pouch, say)? If so, Staff needs its own slot.
109. **Uses per battle:** which real item refills its uses each battle? `CPouchUse6Spent` uses a
     placeholder. Can a per-run item stay in the Pouch with no uses ("No uses left this run")?
110. **Clouded Sight in Unit detail:** we hide the target rule along with the intent. Should the
     target rule stay, since it's a fact about the enemy rather than its plan?
111. **Moving after acting:** does the unit move with the moves it had left, or a fresh move? The
     board shows moves left (2).
112. **Values we made up:**
     - the Simple Lance's weight (12);
     - the Ash Spear's profile;
     - the Simple Dagger's Hit (90) and weight (3);
     - the Heartbeet's weight, read as 0 for Attack Speed.
113. **Shove's second reason**, "No room to push them": does the game refuse a shove into a
     blocked tile, or does it allow it and do nothing?
114. **Shelter's reach:** the board tints one ally two tiles away. What is a staff's reach?
115. **Stance over its maximum:** we chose pale gold #FFE08A behind a gold tick. If map tokens
     already use another colour for it, tell us which and we'll match it.
116. **Default weapons' rarity:** Unit detail writes the Simple Lance and the other default
     weapons as Common. Do they have a rarity in the data, or should the line show only the
     weapon type?
