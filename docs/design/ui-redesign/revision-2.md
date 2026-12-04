# Revision 2: Lobby, Loading, SeatWait, Reconnecting

December 4, 2026. Group 2 of the developer's order. Boards are 1280×768 with both hint bars, and
each has a 1280×800 render in `png/deck-1280x800/`. New boards sit in the "Revision states" area
on the Out of battle page, rows 3 to 5.

## Lobby (`Lobby`, plus `LobbyClient`, `LobbyResume`, `LobbyCommander`, `LobbyStart`, `LobbyStartResume`, `LobbyNoSteam`, `LobbyJoinError`, `LobbyClosed`)

Fixed:
- **Missing:** before a lobby exists (`LobbyStart`, shot 007). It has:
  - Host Lobby;
  - a code field with Join;
  - Friends' games with Refresh and "No friends are in a lobby right now.";
  - Back.
- **Missing:** the client view (`LobbyClient`). It has no Invite and no Start, and reads "Joined.
  Press Ready, then wait for the host."
- **Missing:** the resume lobby (`LobbyResume`, `LobbyStartResume`). It has:
  - "Host Resume Lobby";
  - "Resume Campaign" as the host's start button;
  - missing players marked "· missing";
  - "This run already has its commanders", with Change commander greyed.
- **Missing:** "Steam is not available…" in place of the friends list (`LobbyNoSteam`).
- **Missing:** the version-mismatch and can't-join errors under the code field (`LobbyJoinError`).
- **Missing:** the host-closed dialog (`LobbyClosed`).
- **Missing:** the commander picker, confirmed with "Choose" (`LobbyCommander`). It is the New
  Run commander screen, opened over the lobby: the same stats, default weapon, trait, heirloom,
  starting army and carousel. Only the title, the line under it and the button ("Choose" for
  "Start run") change. Commanders other players have chosen carry their seat pip and name on
  the carousel card ("Player 1", or "You" for your current pick), and the portrait shows
  "Also chosen by Player 1". Players can share a commander, so a chosen one is never blocked.
  With two or more choosers the card reads "N players" under the name and the pips overlap;
  the chip under the portrait names them all ("Also chosen by Player 1, Player 3 and Player 4",
  `LobbyCommanderShared`).
- **Controls:** Ready is on Y (R on the keyboard). ☰ does nothing, so it isn't on the bar.
  - Pad: ✥ Move, A Select, Y Ready, B Back.
  - Keyboard: Arrows, Enter, R Ready, Esc.
  - The picker uses LB RB (Q / E) for Commander.

Not fixed: nothing from the review is left open here. The error and dialog wording is a
placeholder (questions 12 and 13).

New questions: 11 to 15 in `open-questions.md`.

## Loading (`Loading`, plus `LoadingReady`, `LoadingSolo`)

Fixed:
- **Rule:** in co-op the button is your own Ready toggle. It never greys.
  - It reads "Ready" (`Loading`), then "Not ready" to take it back (`LoadingReady`).
  - The line under it reads "The run starts once everyone is Ready."
- **Missing:** the "Done" state between Loading N% and Ready.
- **Missing:** the solo board, with one "You" row and Continue (`LoadingSolo`, shot 015).
- **Feature 2 kept:** the destination ("Floor 8 · Campaign map") and each player's commander, with
  their sprite.
- **Controls:** pad A Select, Y Ready (Not ready once you're Ready); keyboard Enter, R. Solo shows
  A Continue only. ☰ does nothing.

Not fixed: none.

## SeatWait (`SeatWait`, plus `SeatWaitClient`, `SeatWaitError`, `SeatWaitBattle`)

Fixed:
- **Rule:** there is one Remove button, "Remove Player 2", on the row of the player who has waited
  longest. It shows once that wait passes 2:00. Other rows have no button.
- **Feature 3 removed:** there are no "Connection lost" or "Reconnecting…" rows. Each row reads
  "Waiting for ‹name› · m:ss".
- **Value:** "Save & Quit".
- **Missing:** the client variant with "Leave Match" (`SeatWaitClient`).
- **Missing:** the in-battle variant in the combat style, over the battle HUD (`SeatWaitBattle`).
- **Missing:** the error lines (`SeatWaitError`). Their wording is a guess (question 16).
- **Deck:** the campaign map behind the panel is cut at its own hint bar, so only one hint bar
  shows at 1280×800.

New questions: 16, 17.

## Reconnecting (`Reconnecting`)

Fixed:
- **Value:** "Reconnecting to Player 1 · 0:12" and "Leave Match", as in the game. The earlier
  rewording wasn't on purpose.

## Also changed: group 1 dialogs

The hint bar now sits above a dialog's dim layer, so it no longer looks greyed behind a dialog.
`MainAbandon`, `SaveSelectDelete` and `SaveSelectQuit` were re-rendered; nothing else changed.

## Adjustments from canvas comments (December 4, after the first send)

- **Commander picker is the New Run screen.** `LobbyCommander` is no longer a small dialog with
  three cards. It is the New Run commander screen opened over the lobby, with the same portrait,
  stats, default weapon, trait, heirloom, starting army and LB/RB carousel. Only three things
  change: the title reads "Choose your commander", the line under it reads "Player 1's lobby ·
  you are Player 2", and the gold button reads "Choose" in place of "Start run".
- **Other players' choices are shown.** Each carousel card carries the seat pips of the players who
  chose that commander, and their name under the commander's name ("Player 1", or "You" for your
  own pick). The portrait shows "Also chosen by Player 1".
- **Commanders can be shared.** Several players can pick the same commander, so a chosen one is
  marked but never greyed or blocked. This is now a rule in `decisions.md`.
- **Scaling (`LobbyCommanderShared`, new):** this board shows every other player on the Serjeant.
  - The pips overlap on the card's corner.
  - The card's second line becomes "3 players".
  - The chip under the portrait names them all: "Also chosen by Player 1, Player 3 and Player 4".
- **Pip numerals** are 14 px, the out-of-battle text floor.

## Steam Deck check

At 1280×800 the hint bar stays at the bottom edge and the content is centred with 40 more units
above and below. Nothing clips or overlaps, including the boards drawn over the campaign map and
the battle HUD.
