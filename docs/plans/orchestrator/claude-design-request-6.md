# Revision 6 request: the action menu, the pouch and unit detail

December 7, 2026. For Claude Design, from the developer. Revision 5 and its December 6 update have
been taken in. Since then we've built the events, the shared bars and the December 6 HUD, the map
tokens, the intents, and the last of the menus. Thank you.

This revision is groups 12 and 14, which revision 5 moved here, plus the points back from what we
built.

## Before you start: use the attached files

Please start from the copies attached to this request, not your own:
- `decisions.md` now has "Settled from the game's code (revision 5)". It answers your questions
  56 to 85 wherever the answer is a fact about the game.
- `open-questions.md` holds intake items 86 to 107: our notes on revision 5's boards.

Number new questions from 108.

The screenshots are in two folders, `1280x720/` and `1280x800/`, with the same file names in each.
They show the game as built today.

## What this revision covers

| Part | Your group | Boards |
|---|---|---|
| 1 | 12, the action menu and the pouch | CActionMenu, CActionMenuRadial, CRadialMotion, CPouchSwap, CPouchUse |
| 2 | 14, unit detail | CUnitDetail, CUnitDetailBonus, CUnitDetailExtended |
| 3 | Intents, redrawn to the game as built | CIntents, CIntentIcons |
| 4 | Points back: answers to 56 to 85, and the screens built since revision 5 | as listed |
| 5 | Two small art requests | a door glyph, an empty rune slot |

Parts 1 and 2 matter most: they are the next battle steps to be built. If everything won't fit in
one revision, send Parts 1 and 2 first.

Keep the format of revision 5:
- boards at 1280×768, with the Xbox hint bar in the frame and the keyboard bar under it;
- battle boards on the December 6 `HudScreen2` frame, with the keyboard bar on;
- a `revision-6.md` with Fixed, Not fixed and New questions for each board;
- state boards named after their parent.

The battle hint bars now follow the game as built:
- In idle and move, I (RT) is **Intent**. It opens the description of the enemy under the cursor.
- **Fast** (RT, F) shows only during enemy playback.
- **Find** sits on the Objective panel's row, not on the hint bar.
- The danger zone is on **R3**, not RS. CPouchSwap and CPouchUse still read "RS Danger zone".
- The keyboard bar reads "T End turn", not "T Hold: End turn" (`open-questions.md` 106).

---

## Part 1: group 12, the action menu and the pouch

Request 5's Part 2 still stands. In short:
- **Greyed actions give a reason.** Draft each one; they go to our wording pass.
- **Peek:** in the action menu, hold RT (F) to fade the ring to 15%.
- **A Staff wedge** for Block and heal staves. Attack staves use Attack. The Battle Medic starts
  with Shelter, a Block staff.
- **The second-move state:** after acting, a unit that can move after acting (Freewing,
  Bloodhound's Collar) gets only Wait or a move.
- **The Rune wedge's reason:** a rune is offered only before the unit moves, on its own tile.
  Spark is cast only from the rune bar.
- **The Serjeant's token** shows the Balance tab, since the Simple Lance is a Balance weapon.
- **Swap weapon:**
  - It ends the unit's turn: "Swapping ends Serjeant's turn".
  - It is refused with "no stowed weapon" or "already acted".
  - The Sidearm trait's free swap is a weapon choice inside the attack forecast, not this panel.
- **Use item:**
  - It ends the turn.
  - It targets the user or an orthogonally adjacent ally, through a target pick. Please draw the
    pick.
  - It shows uses left, per battle or per run, and "no uses left" once spent.
- **A trinket in the Pouch is passive,** so it has no Use item. Keys and lockpicks are spent by
  using a door or chest, not through the Pouch.
- **Real items:** use real items and mark their values for us to check. The Ash Spear is Dmg 4,
  Hit 85, Crit 0, range 1, weight 8, a lance.

What December 6 already settled, so keep it:
- **Wedge names** sit inside the wedges, with no readout box.
- **Keyboard hotkeys** sit beside each wedge: Attack A, Use U, Wait W, Rune V, Cancel Esc, Item I,
  Shove S, Demolish D. A letter acts at once while the menu is open. A greyed wedge still refuses
  with its reason. **Drop the number keys 1 to 8:** they repeat the letters (P24 211).
- **CPouchSwap's comparison** is the shared `WeaponCompare` in its compact form.
- **CPouchUse** has no "Afterwards the pouch is empty." line.
- **Bars** are the shared `HpBar` and `StanceBar`.
- **Pouch items** without art take the missing-art placeholder.

New since revision 5:
- **The game's formulas** (`decisions.md`, 67):
  - Hit has no SPD term.
  - Crit happens only against an Exposed defender.
  - Attack Speed is SPD − max(0, weight − CON), with the Pouch item's weight counted.
- **Chip text is 12, not 10** (P24 201). A chip is 17 tall, and a forecast's bar slot is 18.

---

## Part 2: group 14, unit detail

Request 5's Part 3 still stands:
- **CUnitDetail:**
  - the Serjeant's Shove is 1;
  - a Crit row under Combat;
  - the enemy detail: "Prefix: …", Intent, Target rule, Signature move, and Active modifiers with
    live values ("Now: +6 DEF");
  - Clouded Sight's "Intent: —";
  - Haunted's "Can't gain Block".
- **CUnitDetailBonus:**
  - three slots: Weapon, Equipment and Pouch, with no Trinket slot (a trinket goes in the Pouch);
  - the default Simple Dagger carries its Default tag.
- **The Thief's real values:** HP 24, MGT 3, SPD 9, DEF 2, RES 1, CON 6, MOV 4, Stance 2, starting
  with a Simple Dagger. Its trait is Opportunist, "+15 Crit." (the game's own text), and it picks
  locks.

New since revision 5:
- **The HUD's unit panel now shows only the effective grid** (P24 195). The panel is
  `21_battle_hud`: DMG, HIT, CRIT, AS, then DEF, RES, MOV. That makes Unit detail the one place
  for the **base stats** in the game's order (MGT, SPD, DEF, RES, CON, MOV). Show both, and keep
  the two screens consistent: stat order, the weapon line with its range, and the Stowed and
  Pouch line.
- **What the effective numbers count** (P24 196):
  - DMG: weapon damage + MGT + Attack effects.
  - HIT: weapon Hit + Hit effects, before any Avoid.
  - CRIT: 25 + the weapon's Crit + effects, the chance against an Exposed foe.
  - AS: as in Part 1.
  - DEF, RES and MOV with their effects, and no terrain.
  - A staff, or a unit with no weapon, shows "—" for DMG, HIT and CRIT (P24 226).
- **The header's HP and Stance** are the shared bars, with the Block shield and its count beside
  HP.
- **Two bar states the bars don't draw yet** (P24 202):
  - Stance above its maximum (Triage): segments past the maximum in the overflow colour.
  - Haunted's ban on Block: the ban mark where the shield sits.

  Please draw both on `BarsReference` and use them here.
- **CUnitDetailExtended** is the Extended choice of the Combat option "Item and trait details"
  (Short or Extended, P24 209). Short is the default. Both need a board.
- **The enemy detail's Intent section** should match the intent description as built (Part 3).
- **Real values to use** (`decisions.md`, 67): the Serjeant's CON is 13. No unit starts with a
  Pouch item, so mark any sample Pouch item as a sample. Heartbeet heals 5, not 10
  (`decisions.md`, 77).

---

## Part 3: intents, redrawn as built

CIntents and CIntentIcons were never revised. We've now built them on the December 6 frame;
please redraw both to match. The shots are `387_intents_chips` to `395_intents_item_slots`, plus
`236`-`238` (the Warcaller's songs) and `275` (the Sapper).
- **The chip:**
  - a 16-unit chip with no number, 2 in from the tile's top-right;
  - it keeps clear of the neighbouring token's badges and item slots;
  - it is clamped inside the map area (P24 261).
- **The line:**
  - It takes the intent kind's colour.
  - Its order number sits at its middle.
  - Only a preview's line is dashed, in the preview blue; a live Attack line is solid (P24 264).
- **The description:**
  - It shows only while the mouse is over a chip, or when I / RT toggles it for the enemy under
    the cursor. A second press or moving the cursor away closes it (P24 267).
  - It sits centred above the tile, or below it on the top row, kept inside the map (P24 265).
  - The heading is the enemy's name.
  - Then come the action row, the song, signature and could-defeat rows, and the target rule last
    with its glyph.
  - There is no "Acts 1st" tag (P24 262), no "Has Block" line and no pin.
- **The hint:** "Intent" on I / RT, shown only when the enemy under the cursor has a chip
  (P24 266). There is no "Pin intent" or "RS All intents" hint.
- **The glyphs** (P24 263): one per intent kind, object glyphs per object kind, and rule glyphs by
  rule. A boss guarding its throne shows the throne. Stone and wooden debris share one glyph, and
  the line's text says which.
- **Not built, so leave them off or mark them as proposals:** the could-defeat skull, per-song and
  per-move glyphs, the corner markers (could defeat, two actions, chasing), and the legend panel.
- **Clouded Sight** hides every chip, line and description.

One question: at the Powder Keep's zoom (about 1.5), a neighbour's item slots touch the intent
chip, as they already touch the neighbour's own token. At 1280×800, the top-left token's item
slots fall outside the map's left edge (`395_intents_item_slots`). Please suggest how a token's
marks should pack at small zooms.

---

## Part 4: points back

### Your questions 56 to 85

The game's facts are in `decisions.md` ("Settled from the game's code (revision 5)"). The design
calls were ours, and these are the answers. Please apply them to the boards they name:
- **Turn panel:**
  - text only (P24 190);
  - no past-par signal, as you drew it (191);
  - hold maps show "Par N" above "N to hold" (193);
  - after the darkness arrives on a teammate's map, the purple panel outranks the seat edge (227).
- **"Darkness turn X"** names the first turn played in the darkness, from the map's data (192).
- **The allies' reinforcements line:**
  - one line per sending seat, giving its soonest arrival: "Player 2's reinforcements arrive in N
    turns", "… next turn", "… this turn" (194);
  - no line for a send that lands at once;
  - its colour is `combat_text_soft`, not #D4F5DE (224).
- **Map tokens:**
  - Block both ways, as drawn: after HP on the bar, and the badge (197).
  - The badge column top-left, as on MapUnits7 (198).
  - A spent unit greys its sprite and the band's edge, and its numbers stay at full strength so
    HP and Stance stay readable (200).
  - A breakable on neither side has a muted grey HP fill (225).
- **Tile panel:**
  - one hint line led by the mark's icon, shown only while Tile hints is on (199);
  - the terrain capsules read "Avoid +N", "Armor +N" and "vs Magic +N", from the data, with zeros
    hidden. Terrain never changes DEF or RES (206);
  - Use objects (207):
    - Chests, levers, houses, shelves, weapon racks and passages are used **standing on** their
      tile. Only doors and braziers are used from next to them.
    - Only one-use objects grey once used. A lever toggles every time it's pulled.
  - an open reinforcement point with no wave set reads only "End a unit's turn here to close it
    for XP." (228).
- **Runes:** three icon-only slots, since a seat has exactly three. The name shows on hover and
  focus (203). The ✕ stays 16 (230).
- **Log:** it starts collapsed to its one-line bar. View (L) opens and focuses it (204).
- **Objective panel:**
  - the lines go and the bar fills from the left, in gold (205, 231);
  - Find shows only where there is something to find (`decisions.md`, 76).
- **Combat options:**
  - Tile hints, default On (208);
  - Item and trait details, Short or Extended (209);
  - Key mapping becomes its own later step, so draw it but expect it after the rest (210).
- **The combined turn and objective panel** isn't built. The live boards' two panels stay (212).
- **No key** for keyword tooltips (213) or for Best fit (214). Focus does both.
- **Two stops of one type on a floor:** only where a floor has two or more alike, number them from
  the left ("Armory 1", "Armory 2") on the map stop, the share row and the seat line (215).
- **Main's run card** drops its heirlooms line (216).
- **Drafted text** (217): the game's string is used wherever one exists. Drafts that state a wrong
  rule are left out: "Keep my runes", "They return with full HP", "Fell on floor 4", the trait
  drafts, "Restores 10 HP". The others wait for our wording pass.

### Colours (P24 201, 221, 222)

Each new hex from December 6 is now a combat token. Please use these:
- The bars' empty track is `combat_chip`, not #2A3038.
- The Broken chip is #AD5F1A, which passes contrast under white text; #B5651D didn't.
- Chip text is 12.

### The bars and HUD as built (UR14b)

Shots: `21_battle_hud`, `371_499_ur14b_bars`, `372_499_ur14b_terrain_cards`,
`370_map_darkness_block_badge`. The darkness's damage takes HP and never Block, so the bar pulses
HP and leaves Block whole after it (P24 223). MapUnits7 draws Block taking it first; please match
the game.

### Map tokens and objectives as built (UR15): please check

We built group 10 from your original boards and the settled rules. As promised, here are the shots
for you to check: `22`, `23`, `356`-`369`. These choices are ours. Please confirm each or suggest a
change:
- **The elite mark** (P24 180) is MDI's decagram (F076C), a seal. It is drawn in the light text
  colour on the dark badge, under any crown. A crown belongs to leaders and bosses, a star to
  Signature and a shield to Defend. Shots `22_battle_board_elite`, `369_map_leader_boss_elite`.
- **Find on maps that mark nothing** (181): on Rout and Survive, the hint hides and Y (G) does
  nothing.
- **The HP number** (183) is the current HP alone, before the bar.
- **A unit on a reinforcement point** (185): the tile's icon moves into the unit's badge column,
  and the "Turn N" or "Closed" chip hides. The Tile panel still gives the turn.
- **The tile cursor** (187) is drawn under the units.
- **The boss map's reinforcement line** (188) is left off where the map has no reinforcement
  point, as on the Powder Keep.

### Events as built (UR9)

Shots: `373`-`386`. Where the build differs from group 4's boards:
- **The run bar** reads "Event". The event's name stays the story column's heading (P24 240).
- **Co-op keys:** X (Tab) opens Team, and Y (R) presses Leave or Fight, as on the map's co-op
  screens (241).
- **While an option is being picked for,** the story column reads "You chose ‹Option›: ‹what it
  does›". Above the outcome's title it reads "You chose", or "The team drew it with N of M
  votes." (242).
- **"Where does it go?"** is inline in the right column, as drawn (243).
- **The outcome's changes** are one panel headed "Changes", holding the option's lines as marked
  text. Sprite rows come later with unit art (244).
- **An option's tag** names the step it opens: "Pick a unit", "Pick a weapon", "Pick a fallen
  unit", "Pick who makes room", "Choose where it goes". An option that asks nothing has no tag
  (245).
- **Votes:**
  - "Your vote" in the accent under the share bar the seat voted for (246);
  - the team rows list teammates only, with no "You" row (247);
  - the note is "Everyone votes. Once every vote is in, one option is drawn: more votes make it
    more likely. Its result applies to the whole team." There is no Ready during a vote (248).
- **The outcome line** sits under the option's title, muted, above the option's text (249).
- **The hand-over rows** keep the Guildhall's shared row for now (253).

### Menus as built (UR6b, UR6c)

Shots: `289_ur6_main_menu_run_and_hosted`, `292_ur6_save_select`,
`294_ur6_save_select_too_new`, `296_ur6_save_select_quit`.
- **A run beside a hosted campaign** (P24 270): no board draws the two together. At 1280×720 the
  cards rise toward the 48 margin only as far as they must, and the version line hides while
  they cover it. Please draw `MainCoop` with a run card.
- **Save Select's quit** (271) is "Quit the game?" as the title, with no body line, 400 wide.
- **The too-new card's "⇡"** (272) isn't in Source Sans 3 or Alegreya, so a system font draws it.
  If you'd rather not depend on that, "↑" is in Source Sans 3.
- **The danger colour** is only on Main's two Abandon items. The dialogs' buttons are plain
  (250).

---

## Part 5: art

- **A door glyph** for the Tile panel and the intent rows. Doors use the generic object glyph,
  tinted the Use blue, until it exists (P24 229).
- **An empty rune slot:** a dashed outline style for the thin Runes row.

We can't draw dashed borders yet. The lobby's open seat and Save Select's empty card are solid for
the same reason. If dashes matter on any of these, say so, and we'll add a dashed drawing element.
