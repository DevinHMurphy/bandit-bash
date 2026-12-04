# Open questions

The developer's answers so far (December 4, and request 4) are in `decisions.md`. What's left below
still needs an answer. Each `revision-<n>.md` also lists the questions raised by that group.

## Placeholders still on the boards

1. **Unit detail with bonuses** (CUnitDetailBonus): the "Mighty (+1)" prefix and the gear bonuses
   are example values. (The Thief's real stats come in group 14.)
2. **Pouch** (CPouchSwap, CPouchUse): the Ash Spear's stats and profile, and Heartbeet's effect,
   are example values until group 12 uses real items.
3. **Event art**, commander portraits and unit sprites are art from the current build.

## Not covered by request 4

These were all answered from the game's code when revisions 1 to 3 were taken in. Request 4 didn't
repeat them, so they are moved out here. See `decisions.md`, "Settled from the game's code
(December 4, revisions 1 to 3)", under the same number.

- 8, error reasons: the game's lines, with Godot's own error text as the reason.
- 9, a solo run and a hosted campaign together: yes; Main shows both.
- 11, Host Resume Lobby: it replaces Host Lobby.
- 12, join errors: the game's lines.
- 13, Steam not available: "Steam is not available. Open Steam, then restart the game."
- 14, resuming without everyone: the host can't; Resume Campaign stays greyed.
- 15, the lobby's commander picker: the same scene as New Run's.
- 16, SeatWait errors: the game's lines.
- 18, keyboard Pause out of battle: Esc.
- 20, the quiet road's title: "Unknown", in the panel and the header, not "A quiet road".
- 21, "voted, not Ready": no such string; a seat's line shows its vote alone.
- 23, co-op menu wording: the game's questions and lines.

## Raised in revision 4 (the battle HUD, and the answers)

Questions 37, 39, 40 and 41 are answered from the game's code: see `decisions.md`, "Settled from
the game's code (revision 4)". So are parts of 33 to 36 and 38. What the code leaves open, or where
a board proposes a change from the game, is a P24 decision row (in
`docs/plans/decisions/P24-ui-redesign.md`), named on each question left.

33. **Short hint labels:** the built labels are in `decisions.md` (33). The boards' "☰ Menu" and
    "Hold ☰ End turn" as two hints, "Esc Menu", "Detail", "Danger" and "Targets" differ. P24
    question 120.
34. **Turn track strings:** "Before turn 1 · par N" is the game's, and "in 1 turn" never shows.
    "Par turn", "No par", "N over par" and "Darkness turn X" have no game string. P24 question
    121.
35. **Curses on the bar:** the ten curses and the counters are in `decisions.md` (35). The game
    draws a curse on a circle in `danger`; the boards draw it square and purple. P24 question
    122.
36. **Unit panel lines:** the game's lines are in `decisions.md` (36). It shows no class line,
    level or XP, and its only state word is "Has acted". P24 question 123 (the panel), 124 (the
    focus ring on Details).
38. **The co-op bar:** the game's bar holds Maps and Call for aid, not seat chips
    (`decisions.md`, 38). P24 question 125.

## Raised at intake (December 4, revision 4)

Checked against the game's code when revision 4 was taken in. Paths are inside `bandit-bash/`.
These change boards; none was redrawn.

42. **The hint bar** (HudScreen2 and its states, HudScreen2Hints): ☰ is drawn as two hints, where
    the game has one per button, with B as Pause. The keyboard's "Esc Menu" should be Pause: Esc
    is Back, then Pause, and Menu has no key. The built idle row also lists Move, Select, Units
    (LB / RB), Heirlooms (RS ←), Scroll and Fast; at 884 the bar leaves hints out in a set order
    (`ui/battle/hud/control_hint_bar.gd:196-206`), so the co-op fit is checked with them in. The
    forecast row has no A Confirm (`control_hint_bar.gd:263`). P24 question 120.
43. **The unit panel's values** (HudScreen2Hover): the Militia's aren't the game's. It has HP 23,
    MGT 5, SPD 5, DEF 4, RES 0, CON 10, MOV 3 and Stance 2, and starts with a Simple Sword (Dmg 5,
    Hit 80) (`data/units/militia.tres:13, 17`). There is no Iron Sword. The Serjeant's values
    match. On both boards the weapon line has no range, the Stowed and Pouch line is missing and
    the stats run MOV before CON. P24 question 123.
44. **The focus ring** (HudScreen2Selected) sits on Details, which never takes focus in the game
    (`ui/battle/unit/unit_panel.tscn:121`). P24 question 124.
45. **The Tile panel** (HudScreen2Tile): "Gatehouse floor" isn't a terrain. The heading is the
    terrain's name, such as "Floor" (`decisions.md`, 37). The rule line "End a unit's turn here to
    win." is new text; the objective panel's is "End a unit's turn on one to win"
    (`ui/battle/objectives/seize_objective.gd:24`).
46. **The curse half of the bar:** square and purple, where the game uses a circle in `danger`.
    P24 question 122.
47. **The End turn button:** the game's reads "End Turn" (`ui/battle/hud/turn_bar.tscn:48`). The
    boards fill the button while ☰ is held and add "2 units can still act" under it. In the game
    only the hint fills, and the count is in End Turn's question ("2 units can still act. End the
    turn?", `ui/battle/battle_controller.gd:1534`). P24 question 126.
48. **The Saved indicator** has no failed state on the boards. "Save failed (‹reason›). Your last
    save is kept." stays on screen until the next good save (`decisions.md`, 41), so it needs
    room beside or in place of the "Saved" chip.
49. **The co-op bar** (HudScreen2Coop): seat chips, with no Maps or Call for aid. P24 question
    125.
50. **SeatWaitBattle:** focus is drawn on Remove Player 2. The game's focus starts on Save & Quit
    (a client's Leave Match) and never on Remove (`ui/net/seat_wait_overlay.gd:106-108,
    120-126`). The Paused bar has no ☰ Pause, though ☰ and Esc open the pause menu over it
    (`seat_wait_overlay.gd:17-18`).
51. **CampaignMapQuiet:** the header reads "Quiet road" and the title "A quiet road". The game's is
    "Unknown" in both (`decisions.md`, 20).
52. **CoopVoteTeam:** each row's note shows the vote and Ready state ("Voted Unknown · Ready,
    locked"). The game's note is "Voted for Floor 9 · Unknown." or "Hasn't voted.", then any swap
    sentences, with no Ready state (`decisions.md`, 39). P24 question 95 keeps the game's rows.
53. **LobbyClosed** carries LobbyStart's text: "Multiplayer", "Host a lobby or join one", "Join
    with a code", "Code". The game's are "Lobby", "Host a lobby, or join one with a lobby code or
    from a friend's game." and "Lobby code" (`ui/screens/lobby_screen.gd:381, 486`).
54. **MainAbandon:** the line is still Claude Design's. The game's is in `decisions.md` (5).
55. **PauseNoRun** is now drawn over Main, which has no pause menu: ☰ does nothing there. A menu
    with no run shows only on a run screen opened with no campaign loaded, such as a battle
    started from the editor (`ui/common/pause_menu.gd:215-218`). The state is right; only the
    background isn't one the game shows.

## Later

These come after this redesign: the skull ("could defeat"), double-chevron and moon intent
markers, and the Survive/Defend speed bonus.
