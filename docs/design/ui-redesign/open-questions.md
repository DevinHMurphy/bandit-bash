# Open questions

Questions the developer answered on December 4 are moved into `decisions.md`. What's left
below still needs an answer. Each `revision-<n>.md` also lists the questions raised by that group.

## Placeholders still on the boards

1. **Unit detail with bonuses** (CUnitDetailBonus): the "Mighty (+1)" prefix and the gear bonuses
   are example values. (The Thief's real stats come in group 14.)
2. **Pouch** (CPouchSwap, CPouchUse): the Ash Spear's stats and profile, and Heartbeet's effect,
   are example values until group 12 uses real items.
3. **Event art**, commander portraits and unit sprites are art from the current build.

## Raised in revision 1 (Main, Save Select, New Run)

Questions 5, 7, 8 and 9 are answered from the game's code: see `decisions.md`, "Settled from the
game's code". The developer's P24 decision rows (in `docs/plans/decisions/P24-ui-redesign.md`)
are named on each question left.

4. **B on Main:** with the Start screen gone, Main is the root. The board shows no B hint. Should
   B do nothing, or open the Quit confirmation? (Today B on Main goes back to Save Select.) P24
   question 86.
6. **Quit confirmation on Save Select** (B with no save open): the game has no such dialog (the
   Start screen's Quit quits at once), so there is no game string. The board's "Quit the game?"
   with Cancel and Quit is new text. P24 question 87.
10. **Hosted-campaign card on Main** lists each player's commander. Each player's commander is
    already in the campaign file, so listing it needs no new saved data; listing more about each
    teammate would. Keep, or show only "Hosted campaign: N players, last played …"? P24
    question 89.

## Raised in revision 2 (Lobby, Loading, SeatWait, Reconnecting)

Questions 11 to 16 are answered from the game's code, and 17 in part: see `decisions.md`.

17. **Waiting text:** "The game is paused until everyone is back." is the game's. The host's note
    about Remove after 2 minutes is not. Keep, change, or drop? P24 question 94.

## Raised in revision 3 (CampaignMap, CoopVote, Pause)

Questions 18 and 20 to 23 are answered from the game's code: see `decisions.md`.

19. **Armory text:** the game has no stop descriptions (the map's key lists names only), so
    "Buy weapons, equipment, trinkets, consumables and heirlooms." and the Unknown line are new
    text. It matches what the Armory sells. P24 question 94.

## Raised at intake (December 4, revisions 1 to 3)

Checked against the game's code when revisions 1 to 3 were taken in. Paths are inside
`bandit-bash/`. These change boards; none was redrawn.

24. **Convoy size:** the convoy holds one item per slot of the seat's max army size, so it reads
    N / 8 only at 8 slots. Beside "Army 4 / 4" it reads "Convoy 3 / 4", not "3 / 8" (CampaignMap,
    CampaignMapQuiet, CoopVote and its states, every Pause board). `decisions.md`'s "The convoy
    is N / 8" holds only for an 8-unit army. Source: `scripts/campaign/item_placement.gd:252-256`.
25. **The example map:** floors 5, 6 and 9 now follow the rules, but floor 7 has a Key combat
    whose parents are floor 6's Key combats, and floor 11 has one under the all-Key floor 12. A
    rolled Key combat never follows another and never sits under a fixed Key floor, so no Key
    combat is rolled on floors 5, 7, 11 or 13. Source:
    `scripts/campaign/campaign_map_generator.gd:231-236`, `data/campaign/campaign_map_rules.tres:36`.
26. **Loading rows:** the game's rows read "Loading" with a bar, then "Done", then "Ready"; no
    percentage is written. Source: `ui/common/team_ready_status.gd:49-54`,
    `ui/common/team_ready_row.tscn:31`. P24 question 91.
27. **The lobby's Ready:** the Lobby and CoopVote boards draw a switch labelled Ready, as the
    game's lobby has today (`ui/screens/lobby_screen.tscn:116`). `decisions.md` says it reads
    "Ready", then "Not ready", as Loading's and the map vote's do. P24 question 90.
28. **Host closed the lobby:** the game shows it on the status line of the Host and Join view, not
    in a dialog (LobbyClosed). P24 question 92.
29. **The quiet road** is its own screen in the game, with the run header and heirlooms; the board
    draws it as a panel on the map (CampaignMapQuiet). P24 question 93.
30. **Text with no game string:** the line under Loading's Ready, the vote panel's "Where does the
    team go?" and its line, the co-op menu's "The game keeps running while this menu is open.",
    "progress saves at each stop", "No run in progress." and the Remove note. P24 question 94.
31. **The Team panel** (CoopVoteTeam) lists every seat with commander and sprites, and leaves out
    gold and heirlooms; the game's lists teammates with gold, army and heirlooms. P24
    question 95.
32. **Board slips, no question:** PauseNoRun draws a no-run menu over the campaign map, which
    always has a run. On SaveSelect at 1280×800, Save 2's Delete sits lower than Save 1's because
    of the restored-copy line. SeatWaitBattle draws the battle HUD from before its revision.

## Later

These come after this redesign: the skull ("could defeat"), double-chevron and moon intent
markers, and the Survive/Defend speed bonus.
