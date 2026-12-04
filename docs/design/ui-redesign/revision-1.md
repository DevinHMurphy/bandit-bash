# Revision 1: Main, Save Select, New Run

December 4, 2026. Group 1 of the developer's order. The look is unchanged; rules, text and states
follow `review-2026-12-03.md` and the decisions sent with it.

**Applies to every board from now on:**
- each board is 1280×768: the 1280×720 screen with the Xbox hint bar, then a keyboard hint bar
  under it;
- `png/deck-1280x800/` has each revised board at 1280×800;
- the hint bars follow the new button map (in `decisions.md`, "Buttons").

New boards sit in a "Revision states" area on the canvas's Out of battle page, one row per screen.

## Main (`Main`, plus `MainNoRun`, `MainCoop`, `MainLoadError`, `MainAbandon`)

Fixed:
- **Rule:** Continue run and New run no longer show together. A solo run shows Continue run and
  Abandon run (`Main`); no run shows New run (`MainNoRun`).
- **Missing:** Abandon run and its confirmation (`MainAbandon`).
- **Missing:** Resume Campaign and Abandon Multiplayer Campaign when the save hosts a co-op
  campaign (`MainCoop`).
- **Missing:** the load error "Couldn't load the run (…). You can abandon it." Continue is greyed
  and Abandon takes focus (`MainLoadError`).
- **Missing:** Quit, beside Change save (Start screen removed; the game boots here).
- **Feature 1 kept:** the run card now has the commander sprite, the army's sprites, level, gold,
  floor, heirlooms and where it was saved.
- **Controls:** ☰ does nothing here, so it isn't on the bar. Pad: ↕ Move, A Select. Keyboard: ↑ ↓
  Move, Enter Select.

Not fixed / new questions: B on Main (open question 4); the Abandon dialog's text (5); a save
with both a solo run and a hosted campaign (9); the co-op card listing teammates' commanders (10).

## Save Select (`SaveSelect`, plus `SaveSelectFirst`, `SaveSelectDelete`, `SaveSelectErrors`, `SaveSelectQuit`)

Fixed:
- **Start screen removed:**
  - opened from Main, B returns to Main (`SaveSelect`);
  - shown on its own only when no save can be opened, where B asks to quit (`SaveSelectFirst`,
    `SaveSelectQuit`);
  - Quit is on the screen in both cases.
- **Missing:** Delete on each filled card, and the confirmation "Delete save 2? This can't be
  undone." (`SaveSelectDelete`).
- **Missing card states:**
  - "Can't be read. Delete it to reuse this slot." and "Made by a newer version of the game."
    (`SaveSelectFirst`);
  - "Save 2 was restored from its backup copy.", play time ("3h 12m played") and "Hosted
    campaign: 4 players, last played Dec 2" (`SaveSelect`);
  - the open and delete error lines (`SaveSelectErrors`).
- **Value:** an empty card reads "Empty" with a New button, as in the game.
- **Feature 1 kept:** the filled card shows the run's sprites, commander, floor and gold.
- **Controls:** ☰ does nothing. Pad: ✥ Move, A Open, B Back to Main (or B Quit). Keyboard: Arrows,
  Enter, Esc.

New questions: the Quit dialog's text (6), the Delete dialog's buttons (7), the error reasons (8).

## New Run (`NewRun`, plus `NewRunError`)

Fixed:
- **Value:** trait "Before Combat: +armor equal to this unit's level." and heirloom "After Combat:
  if Your Unit has 0 Stance, it gains 1 Stance.", as in the data. The heirloom is tagged
  "Commander heirloom".
- **Missing:** the error line "Couldn't start the run (…)." (`NewRunError`; the reason is an
  example).
- **Controls:** ☰ tap starts the run (☰ is its own button now). Pad: LB RB Commander, ☰ Start run,
  B Back. Keyboard: Q / E Commander, Enter Select, Esc Back. Keyboard has no Start run key, so
  Start run is pressed with Enter.
- **Default weapons:** the commander's Simple Lance shows greyed with its Default tag (Dmg 7, Hit
  80, Balance). There's no lance art in the design assets, so its slot shows the empty art frame.
- Unchanged, as the review confirmed: the stats and the starting army (Fighter, Militia, Chopper).

## Steam Deck check (all three screens)

At 1280×800 the run bar (where there is one) and the hint bar stay at the edges and the content gets 40 more units above and below. Nothing is
anchored in a way that clips or overlaps. See `png/deck-1280x800/`.
