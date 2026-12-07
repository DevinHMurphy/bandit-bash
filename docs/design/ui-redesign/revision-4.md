# Revision 4: the battle HUD frame, and the answers to open questions

December 4, 2026. This answers `claude-design-request-4.md`.
- **Part 1:** the battle HUD frame.
- **Part 2:** the answers, folded into `decisions.md` and `open-questions.md`, with the boards they
  name touched up.

Boards are 1280×768, with the Xbox hint bar in the frame and the keyboard bar under it. Revised
out-of-battle boards also have a 1280×800 render in `png/deck-1280x800/`. For battle, one Deck
render (`HudScreen2Deck`) confirms the rule. New battle boards are on the Combat page, from
x 16000.

## Part 1: HudScreen2 and HudScreen2Deck

### How the HUD is built now

`HudScreen2` is still the one component every battle board imports, and it keeps all its old
props. It now uses two new components:
- `TurnTrack`: the turn and darkness panel, with every state.
- `HudHints`: the hint bar, by stage and device.

Its new props are:
- `stage`: idle, selected, forecast, playback or swap.
- `unit`: none, selected or hover.
- `focus`, `holding`, `wave`, `saved` and `kb`. The `kb` prop is the keyboard bar under the frame.

`coop` now defaults to off, so the solo HUD never shows Ally maps. CCoopSwap, CCoopView and
CCoopSend now pass `coop="true"`. The other battle boards pass `kb="false"` and keep their
1280×720 frame until their own group. They were re-rendered here because the shared frame changed
under them.

### HudScreen2 (plus `HudScreen2Selected`, `HudScreen2Hover`, `HudScreen2Tile`, `HudScreen2Track`, `HudScreen2Hints`, `HudScreen2Hold`, `HudScreen2Coop`, `HudScreen2PastPar`, `HudScreen2Deck`)

Fixed:
- **Missing: the turn track's states.** These are on `HudScreen2Track`, all from the one
  component:
  - before turn 1 ("Before turn 1 · par 4", no phase chip);
  - normal;
  - par turn;
  - past par, in the warning style (red edge, red cells past par, red current cell, warning
    icon, "2 over par");
  - no par;
  - after the darkness arrives ("Next darkness wave in 2 turns", and "Next darkness wave at the
    end of this turn");
  - hold maps (teal END, "4 to hold", "No darkness");
  - par 14, early and late.

  Cells never shrink below the 9-turn size; par 14 clips and scrolls (changed after a comment;
  see the adjustments at the end).
  `HudScreen2PastPar` shows the warning style on the full frame.
- **Missing: where the unit panel lives.** It sits in the right column under Runes, above the Tile
  panel (rearranged after a comment; see the adjustments at the end), whenever a unit is selected or under the cursor.
  - With no unit, the panel isn't drawn and the Tile panel moves up under Runes (`HudScreen2`).
  - **Selected** (`HudScreen2Selected`): the Serjeant, with HP, the Block chip, Stance, six stats,
    the Simple Lance greyed with "Default", and a Details button (L3).
  - **Hovered** (`HudScreen2Hover`): a Militia, with "Haunted · Can't gain Block".
  - Details opens CUnitDetail. That screen is a separate board.
- **Missing: the Tile panel on an objective tile** (`HudScreen2Tile`). The terrain name is the
  heading. The Seize mark and its rule sit under it, then Avoid and Armor.
- **Missing: the heirloom and curse bar.** It floats at the map's top-left:
  - "RS ←" first, then heirlooms;
  - War Ledger's counter, as a badge ("7");
  - a divider, then two curses, drawn square and purple so they don't rely on colour alone.

  The key and its tooltips stay with CHeirloomsKey.
- **Missing: the Saved indicator.** A small "Saved" chip floats at the map's top-right.
- **Controls: the hint bar uses the bindings as built**, for each stage, pad and keyboard
  (`HudScreen2Hints`):
  - Ally maps shows only in co-op idle, never in solo and never with a unit selected.
  - L3 Detail is on the bar.
  - Holding ☰ (or T) fills the End turn hint and the End turn button while held. This is shown at
    60% on `HudScreen2Hold`.
- **Co-op** (`HudScreen2Coop`): the co-op bar sits right of the hint bar. It is 372 wide, with one
  chip per seat in the seat colours. The hint bar keeps 884, the real width, and the co-op idle
  row fits there with "Menu" and "Maps" and the other labels kept short.
- **Focus ring:** a 2-unit accent border on the unit panel's Details button (`HudScreen2Selected`).
- **Value:** the log now has one commander. The Serjeant is the commander; the Fighter does the
  moving and hitting.
- **Steam Deck** (`HudScreen2Deck`): the map gains 80 units (778 × 746). Nothing else moves, and the
  keyboard bar sits under the frame as on every board.
- **Battle text floor:** pip numbers, marks, rune names and hint keys moved from 10–11 to 12.

Not fixed:
- **The intent tooltip and the Find target** aren't on these boards. They belong to CIntents and
  CObjectives (groups 11 and 10).

New questions: 33 to 38, and 41.

### SeatWaitBattle

Fixed:
- **Redrawn over the revised co-op HUD** (your point 32). It is now combat style all the way down,
  with its own "Paused" hint bars (✥ Move, A Select).
- **The host's note about Remove is gone.**

## Part 2: the answers, on the boards

| Answer | Board changes |
|---|---|
| 4, B on Main | Main, MainNoRun, MainCoop and MainLoadError show "B Change save" (Esc on the keyboard). I added the hint; the answer let me choose. |
| 6, Quit the game? | No change. SaveSelectQuit already uses Cancel and Quit. |
| 5 and 7, dialog buttons | MainAbandon's title is now "Abandon Run" and SaveSelectDelete's is "Delete Save". The buttons already named the action. Abandon Run's line is still mine (question 40). |
| Continue after a failed load | MainLoadError: Continue run is pressable and focused, and the error line stays. |
| 10, hosted card | Main already listed names and commanders. SaveSelect's hosted card now lists them too, in place of the sprite strip. |
| 17 and 30, Remove note | SeatWait, SeatWaitError and SeatWaitBattle: the note is gone. |
| 19 and 30, drafts | No change. |
| 26, Loading percentage | No change; already drawn. |
| 27, one Ready control | Lobby, LobbyClient and LobbyResume: the switch is gone. The button reads "Ready", or "Not ready" when you're Ready, and the Y / R hint says the same. CoopVote and its states use the same plain button. |
| 28, host closed the lobby | LobbyClosed is redrawn as Host and Join, with the status line "The host closed the lobby." |
| 29, quiet road | CampaignMapQuiet is its own screen: the run header with heirlooms, then the Unknown icon, title, the game's line and Continue. |
| 31, Team rows | CoopVoteTeam lists teammates only. Each row has "Player 2 · Gold 138 · Army 4 / 4", the commander and army sprites, the heirloom bar and a note, with Close at the end. What the note holds is question 39. |
| 24, convoy | "Convoy 3 / 4" on CampaignMap, CampaignMapQuiet, CoopVote and its states, and every Pause board. `decisions.md` is updated. |
| 25, example map | Floor 7's Key combat is now a Combat and floor 11's is now an Unknown. No Key combat remains on 5, 7, 11 or 13. SeatWait and Reconnecting draw over this map and were re-rendered. |
| 32, PauseNoRun | Redrawn over Main's background. |
| 32, SaveSelect at 1280×800 | Save 2's note ("restored from its backup copy") now sits under its Delete button, so both Deletes line up at every size. |
| 32, SeatWaitBattle | Redrawn; see Part 1. |

### Not covered by request 4

Request 4 says only placeholders 1 to 3 stay open. Its numbers 24 to 32 don't match mine, though:
my file stopped at 23. My questions 8, 9, 11 to 16, 18, 20, 21 and 23 weren't among its answers,
so they stay in `open-questions.md` under "Not covered by request 4". If some of them are settled
on your side, say which and I'll move them.

## Also changed

- **`decisions.md`, Battle HUD:** new rules for the turn track, the unit panel, the Tile panel, the
  heirloom bar and Saved indicator, the hint bar labels, the co-op bar and the focus ring.
- **`decisions.md`, out of battle:** B on Main, dialog buttons, failed load, the hosted card, the
  convoy, one Ready control, Key floors, the lobby closing, the quiet road and the Team panel.
- **The old Deck render of SeatWaitBattle is removed.** The battle Deck rule is shown by
  `HudScreen2Deck`.

## Adjustments from canvas comments

- **The unit panel shows effective combat stats** (`HudScreen2Selected`, `HudScreen2Hover`): the
  values with weapon and bonuses applied, not base stats. DMG, HIT, CRIT and AS are on the first
  row; DEF, RES and MOV are on the second. The weapon row now gives the weapon type ("Lance") in
  place of its own damage and hit, since those are counted in.
- **Stance is drawn as bars, as everywhere else:** the unit panel used diamonds. It now draws the
  same row of bars as Unit detail and the forecast: gold left, grey spent, red when Exposed, with
  "Stance 2 / 3" after them. The Block chip moved up beside the HP numbers in the solid style
  chosen in CBlockOptions, so the panel matches Unit detail line for line. `decisions.md` now has
  the Stance rule.
- **The HUD's columns are rearranged** (two comments):
  - Left: the turn track, the Objective panel, then the Log, which fills the rest of the column.
  - Right: Runes on top, then the unit panel, then the Tile panel ("Plain"), then End turn at the
    bottom.
  - While targeting, the forecast takes the right column as before.

  This is in the shared HUD, so every battle board's picture was re-rendered.
- **The unit panel's state word ("Selected") is on the name's line,** right-aligned, with the
  class line under the name.
- **Runes is one thin row,** about half its old height. It holds the word "Runes", the three slots
  side by side (a filled slot shows its icon and name, an empty one a dashed "Empty"), and the X
  chip.
- **The Log is collapsible and starts collapsed:** a one-line bar at the bottom of the left column,
  level with End turn, showing the latest entry. View / L opens it (`HudScreen2LogOpen`, new);
  Combat options' "open the log at battle start" starts it open.
- **The Saved indicator matches the heirloom bar:** both are 40 tall pills on the same top line.
- **Turn cells have a minimum size:** the 9-turn track's cells (19 wide), always numbered. Longer
  tracks clip and scroll to keep the current turn in view, with faded edges and a thin scroll bar.
  This replaces the narrow, unnumbered cells drawn for par 14.
