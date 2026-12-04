# Revision 4 request: the battle HUD frame

December 4, 2026. For Claude Design, from the developer. Revisions 1 to 3 have been taken in;
thank you. This is the next request. It has two parts:

1. **The battle HUD frame (HudScreen2, HudScreen2Deck).** Please do this next, ahead of group 4
   (the event screens). The out-of-battle screens already have revised boards to build from,
   while the battle screens have none, and every battle board imports HudScreen2. Groups 4 to 8
   follow afterwards in the order you have.
2. **Answers to your open questions 4, 6, 10, 17, 19 and 24 to 32.** Fold them into
   `decisions.md` and `open-questions.md`, and touch up the boards they name. The look doesn't
   change.

Keep the format of revisions 1 to 3:
- boards at 1280×768 with both hint bars (Xbox in the frame, keyboard under it);
- a 1280×800 render of each in `png/deck-1280x800/`;
- a `revision-4.md` with Fixed, Not fixed and New questions for each board;
- new state boards named after their parent (`HudScreen2PastPar`, and so on).

Number new questions from 33.

---

## Part 1: HudScreen2 and HudScreen2Deck

Start from `review-2026-12-03.md` §6 (HudScreen2 and HudScreen2Deck), §2 items 15 to 17, and §3's
HudScreen2 rows. `decisions.md` → Battle HUD and Buttons → Battle stay the rules. The points below
are what the review asked for, plus what the build has settled since.

### The turn track: every state

Draw each state as its own board, or as a strip of tracks on one board:
- **Before turn 1:** "Before turn 1 · par N".
- **A map with no par.**
- **Past par:** the warning style once par has passed.
- **After the darkness arrives:** "Next darkness wave in N turns", and "…at the end of this turn".
- **Hold maps** (Survive, Defend): the teal END mark, "N to hold" and "No darkness", as already
  decided.
- **Par 14:** the longest track has to fit the frame.

### The unit panel: say where it lives

Today's HUD shows the hovered or selected unit's panel (shot 020). It holds:
- HP, Block and Stance;
- the stats;
- the weapon, with its Default tag;
- "Can't gain Block" (Haunted);
- a Details button.

The redesign doesn't place it. Show where it sits, both with no unit selected and with one
selected, and how it shares the right column with Runes and the Log. Unit detail (L3 / Ctrl)
opens the full CUnitDetail screen from here; it is a separate board, not this panel.

### The Tile panel

The HUD's Tile panel names the terrain under the cursor. As decided, it also names an objective
tile and that tile's rule. Draw it on the frame with one objective tile under the cursor.

### The heirloom and curse bar, and the Saved indicator

- **The bar:** heirlooms, then a divider, then curses. In battle it also shows heirloom counters
  (`ui/common/heirlooms/heirloom_bar.gd:125-140`). No board draws the curse half yet.
  - RS ← (H) opens the bar; the d-pad then moves along it.
  - The bar's key and pinned tooltips are a later board (CHeirloomsKey). This board only needs
    the bar's place and its closed look.
- **The Saved indicator** (shot 020): give it a place.

### The hint bar: bindings as built

These are now in the game (the plan's step UR4). Draw the hint bar for each stage:

| Stage | Pad | Keyboard |
|---|---|---|
| Idle | ☰ tap Menu · hold ☰ End turn · Y Find · X Runes · L3 Unit detail · R3 Danger zone · View Log · LT Ally maps (co-op only) | Esc · T · G · V · Ctrl · R · L · M |
| A unit selected / moving | the same, without Ally maps (LT does nothing with a unit selected) | |
| Forecast | Y Details · X Next weapon · LB / RB Targets · B Back | Tab · C · Q / E · Esc |
| Playback | LT Skip · hold RT Fast forward | X · hold F |
| Swap window (co-op) | hold ☰ Start battle | T |

Notes:
- **Holding ☰** fills its hint while held (600 ms). Show one board mid-hold.
- **Ally maps** never shows in solo. The solo board must not carry "LT Ally maps".
- **L3 Unit detail** is on the bar now; no board shows it yet.
- **Keep labels short.** In the co-op HUD the hint bar is narrower, because it sits beside the
  co-op bar. The built labels had to be shortened to "Menu" and "Maps" to fit. Draw the co-op
  idle row at that real width, and keep every label to that length.

### Co-op

Add a co-op variant of the frame: the co-op bar beside the hint bar, with seat colours as in
`decisions.md` → Co-op seats.

### The focus ring in battle

The focus ring (a 2-unit `accent` border that moves to the focused control) is placed in battle by
the same step. Show it on one focused HUD control, such as the unit panel's Details button.

### Values

- **The log:** the log shows the Iron Viper and the Serjeant together on a solo map. A solo army
  has one commander, so use one. If the board is meant as a co-op map, label it that way.
- **Use the game's text,** capitals included. Mark any line with no game string as a question.

### Steam Deck (1280×800)

The game shows 80 more units of map; nothing else moves. One render is enough to confirm that.

### Afterwards

Redraw SeatWaitBattle over the revised HUD (your point 32).

---

## Part 2: answers to your open questions

### Answered by the developer

| Your # | Answer | Boards to touch |
|---|---|---|
| 4 | **B on Main opens Save Select,** as Change save does. Save Select's B comes straight back, so B never quits and is never dead. Your call whether Main's bar shows it as "B Change save". | Main, MainNoRun, MainCoop |
| 6 | **Keep "Quit the game?" with Cancel and Quit.** It is new text and is accepted. | SaveSelectQuit |
| 5, 7 (buttons) | **Dialog buttons name the action:** Keep run / Abandon run, and Cancel / Delete. Titles and questions stay the game's ("Abandon Run", "Delete Save" and their lines, as in `decisions.md`). | MainAbandon, SaveSelectDelete |
| — | **Continue after a failed load stays pressable,** and focus stays on it: some failures pass on a retry. Keep the error line and its look. | MainLoadError |
| 10 | **Keep it:** the hosted-campaign card lists each player's name and commander, and nothing more per teammate. | Main (hosted card), SaveSelect |
| 17, 30 (Remove note) | **Drop the host's note about Remove after 2 minutes.** The Remove button appearing is the signal. | SeatWait |
| 19, 30 (the rest) | **Keep the drafts.** That covers the Armory and Unknown lines, the line under Loading's Ready, "Where does the team go?" and its line, "The game keeps running while this menu is open.", "progress saves at each stop" and "No run in progress." They go to a later wording pass, so no change now. | none |
| 26 | **Add the percentage:** rows read "Loading 72%", then "Done", then "Ready", as drawn. The game gains the number. | none |
| 27 | **One Ready control everywhere:** the Ready / Not ready button (Y, R), in your button style. The lobby's switch goes. | Lobby, LobbyClient, LobbyResume, CoopVote and its states |
| 28 | **The host closing the lobby is a status line, not a dialog.** The screen returns to Host and Join, and its status line reads "The host closed the lobby." | LobbyClosed (redraw as the status line) |
| 29 | **The quiet road stays its own screen,** with the run header and heirlooms. Lay your panel's look out as that screen. | CampaignMapQuiet |
| 31 | **The game's Team rows, plus your sprites:** teammates only (not your own seat). Each row reads "Player 2 · Gold 138 · Army 4 / 4", then that player's heirloom bar and note, with the commander and army sprites added. Close is at the end. | CoopVoteTeam |

### Corrections from the game, no question

- **24, the convoy:** the convoy holds one item per slot of the seat's max army size. Beside "Army
  4 / 4" it reads "Convoy 3 / 4". Change `decisions.md`'s "The convoy is N / 8" to "The convoy is
  N / the army's max size". Boards: CampaignMap, CampaignMapQuiet, CoopVote and its states, and
  every Pause board.
- **25, the example map:** a rolled Key combat never follows another and never sits under a fixed
  Key floor. That means no Key combat on floors 5, 7, 11 or 13. Fix floor 7 and floor 11.
- **32, board slips:**
  - PauseNoRun draws a no-run menu over the campaign map, which always has a run. Draw it over
    Main's background, or drop it.
  - On SaveSelect at 1280×800, Save 2's Delete sits lower than Save 1's. Align them.
  - Redraw SeatWaitBattle after Part 1.

### Still open on your side

Only the placeholders: 1 to 3. They clear with groups 12 and 14, and with real art.
