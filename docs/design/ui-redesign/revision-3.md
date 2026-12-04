# Revision 3: CampaignMap, CoopVote, Pause

December 4, 2026. Group 3 of the developer's order. Boards are 1280×768 with both hint bars, and
each has a 1280×800 render in `png/deck-1280x800/`. New boards are in the "Revision states" area,
rows 6 to 8.

**Applies to all three screens:**
- **Feature 4 kept:** the run bar reads Floor, Army 4 / 4, Convoy 3 / 8 and Gold. In co-op it also
  has "Co-op · 4 players".
- **Controls:** stops move with ◀ ▶ only. The bar uses L3 Army, R3 Heirlooms and ☰ Pause.
  - Keyboard: ← →, Enter, U, H and Esc. Esc for Pause is question 18.

## CampaignMap (`CampaignMap`, plus `CampaignMapQuiet`)

Fixed:
- **Rule:** the example map now follows the map rules.
  - Floor 6 is all Key combats.
  - Floor 9 is all Treasure.
  - Floor 5 has no Key combat; that stop is now Unknown.
  - The path walked is Combat (5), Key combat (6), Camp (7).
- **Value:** Armory reads "Buy weapons, equipment, trinkets, consumables and heirlooms. You have
  138 gold." Exact wording is question 19.
- **Value:** Unknown reads "Usually an event; sometimes a fight, a shop or a treasure."
- **Missing:** the quiet road, "The road is quiet. Nothing happens here." (`CampaignMapQuiet`).
- **Controls:** ✥ Move is now ◀ ▶ Move.

SeatWait and Reconnecting draw over this map, so they were re-rendered. The map's header now dims
with the rest of it there.

## CoopVote (`CoopVote`, plus `CoopVoteHost`, `CoopVoteResult`, `CoopVoteTeam`)

Fixed:
- **Value:** non-voters take the host's vote. With you as host on Armory, Armory is 3 of 4 (75%)
  and Unknown 1 of 4 (25%).
- **Feature 6 kept:** the vote shares, with non-voters marked "follows the host's vote".
- **Missing states:**
  - "Ready, locked", and "hasn't voted · Ready, follows the host's vote";
  - "3 of 4 voted · 3 Ready · weighted draw" (shot 285);
  - the host's greyed "Ready (vote first)" (`CoopVoteHost`, shot 284);
  - the result, "The team drew Floor 8 · Armory" and "3 of 4 votes were for it. Moving on."
    (`CoopVoteResult`, shot 175);
  - the Team panel (`CoopVoteTeam`, shot 173). Its contents are a guess (question 22).
- **Controls:** Y Ready (R on the keyboard), X Team (Tab), A Vote on the focused stop. "I'm ready"
  is now the Ready toggle used in the lobby.

New questions: 21, 22.

## Pause (`Pause`, plus `PauseCoopHost`, `PauseCoopClient`, `PauseForfeit`, `PauseForfeitError`, `PauseNoRun`, `PauseSaveError`)

Fixed:
- **Value:** the panel's floor now agrees with the header (Floor 7 / 18).
- **Value:** "Volume plays as you change it. Apply keeps it."
- **Value:** "Save & Quit", "Sound Effects".
- **Missing co-op variants:**
  - the title "Menu", with "The game keeps running while this menu is open.";
  - the host's Save & Quit asks first, "Save and end the match for everyone?", with Stay and
    Save & Quit (`PauseCoopHost`, shot 192);
  - a client gets Resume, Options, Leave Match and Forfeit (`PauseCoopClient`);
  - Forfeit asks first, then shows "Forfeiting..." (`PauseForfeit`) or "Couldn't forfeit: …"
    (`PauseForfeitError`), shots 194–195.
- **Missing:** with no run the button reads "Quit to Menu" (`PauseNoRun`).
- **Missing:** a failed save shows "Couldn't save (…)…" (`PauseSaveError`).
- **Controls:** ☰ Apply in Options, B Back. In the menu, B Resume.

New question: 23 (the dialog wording beyond what the review quotes).

## Steam Deck check

At 1280×800 the run bar and hint bar stay at the edges and the map and side panel sit in the
middle with 40 more units above and below. The side panel fits at 4 players with the swap offer
open. Behind the waiting panels the map stops above its own hint bar, so the band above the hint
bar is empty there.
