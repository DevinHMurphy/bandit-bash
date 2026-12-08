# Bandit Bash UI redesign: hand-off from Claude Design

This folder holds the redesign made in Claude Design on December 3, 2026, last updated December 6
(see "The December 6 update" below). It is meant to sit at
`docs/design/ui-redesign/` in the repo.

**Revisions:** the boards are being revised against the developer's review, group by group. Each
`revision-<n>.md` says what changed. Changes asked for in canvas comments after a group was sent are listed at the end of that group's file. Revised boards are 1280×768: the 1280×720 screen with its Xbox
hint bar, then the keyboard hint bar under it. `png/deck-1280x800/` holds the revised boards at
the Steam Deck size.

**Revision 6 (December 7)** is on the canvas's own **Revision 6** tab: new boards named with a `6`
(`CActionMenu6`, `CPouchSwap6`, `CUnitDetail6`…) beside the unchanged revision 5 boards. Read
`revision-6.md` first; it lists the shared components it changed (`HpBar`, `StanceBar`,
`HudScreen2`, `HudHints`, `MapScene7`). `decisions.md` and `open-questions.md` are the copies from
request 6, with questions 108 onward added at the end.

**Reward cards and rarity.** The rarity card system is `RewardCard` (one component for every
reward pick) shown in full on `RewardCards`. Its notes are in `revision-5.md` ("Reward cards") and
`revision-6.md` ("Reward cards and the screens they reach"); its colours are under `rarity` in
`tokens.json`.

**Start with the pictures.** Each board in `png/` is a 1:1 render of the agreed design at the
1280×720 base resolution, unless the table below gives another size. When a picture and a written
note disagree, the picture wins, then `decisions.md`.

| Folder or file | What it holds |
|---|---|
| `png/out-of-battle/` | Menus, map, events, camp, armory, co-op, motion spec |
| `png/combat/` | Battle HUD, map units, forecasts, menus, intents, objectives, pouch |
| `png/deck-1280x800/` | Revised boards at 1280×800 (Steam Deck) |
| `revision-<n>.md` | What each revision group changed, what it didn't, and the questions it raised |
| `source/boards/` | Each board's HTML. Open it for exact sizes, colours, spacing and strings. `HudScreen2`, `TurnTrack`, `HudHints`, `Objective`, `TerrainCard`, `HeirloomBar`, `HpBar`, `StanceBar`, `ExchangeRow`, `WeaponCompare`, `MapScene7`, `MapUnits7` and `Panel11` are shared components the screens import. Battle boards that haven't been revised yet import `HudScreen2` with `kb="false"` (no keyboard bar). |
| `source/assets/` | The sprites, weapon art and reference screenshots the boards use. `source/assets/ASSETS.md` names each file. They are copies of art from the game. |
| `icons/` | New SVG icons, 24×24, ready to import: enemy intents, object glyphs, signature moves, songs, target rules, objective tiles, bar chips and Use objects |
| `decisions.md` | Rules settled during design review. Apply them everywhere, not only on the boards that show them. |
| `tokens.json` | Both palettes, seat colours, objective and intent colours, type sizes, spacing, motion timings |
| `motion.md` | Transitions and in-battle motion, with Godot 4.7.1 notes |
| `open-questions.md` | Placeholders and assumptions to settle with the developer before building |
| `ui-style-proposed-additions.md` | Proposed additions to `ui-style.md`. Not applied; review first. |
| `review-2026-12-03.md` | The developer's review of every board against the game: rules, values, missing states, new features and binding clashes. Fix the boards against it before building. |

## How to use this with Claude Code

Work one screen at a time. A prompt that works well:

> Read `docs/design/ui-redesign/README.md` and `decisions.md`. Then plan the Armory screen against
> `png/out-of-battle/Armory.png`, using `source/boards/Armory.dc.html` for exact values and
> `motion.md` for its transitions. Check `open-questions.md` before guessing anything.

**The December 6 update** adds shared battle components. Build those first, then the screens that
use them:

> Read `docs/design/ui-redesign/README.md`, `decisions.md` (from "Canvas comments (December 6)")
> and `revision-5.md` › "Adjustments from canvas comments (December 6)". Then plan the HP and
> Stance bars as reusable Godot scenes against `png/combat/BarsReference.png`, using
> `source/boards/HpBar.dc.html` and `StanceBar.dc.html` for exact values. Next, in this order:
> `ExchangeRow` (`ExchangeRows.png`), the forecast panel (`Panel11.png`, `P11A`–`P11E`), the
> Tile panel (`TerrainCard`, `TerrainCards.png`), the text-only turn panel
> (`HudScreen2TrackText.png`) and Combat options (`CCombatOptions.png`). Check
> `open-questions.md` (77–85) before guessing anything.

The `.dc.html` files are design source written in HTML. Do not port the HTML. Rebuild each
screen in Godot with the project's own scenes, theme and tokens. The "Shots" column lists the
current-build screenshots (from `shot-index.md`, December 3 set) that each board replaces, so
the old and new can be compared side by side. "≈" marks a loose match. Finding the matching
Godot scene is up to Claude Code; folders mentioned in design notes include `ui/battle/intents/`,
`ui/battle/objectives/` and `scripts/map/objectives.gd`.

## Out of battle (style: `ui-style.md` evolved; Alegreya + Source Sans 3)

| Board | Screen | Shots |
|---|---|---|
| Main, MainNoRun, MainCoop, MainLoadError, MainAbandon | Main menu (the game boots here): run in progress, no run, hosted co-op campaign, load error, abandon | 002, 004 |
| SaveSelect, SaveSelectFirst, SaveSelectDelete, SaveSelectErrors, SaveSelectQuit | Save select: from Main, shown alone (no save opens), delete, errors, quit | 003 |
| NewRun, NewRunError | New run: choose commander, and its error | 005, 008–010, 315 |
| Lobby, LobbyClient, LobbyResume, LobbyCommander, LobbyCommanderShared, LobbyClosed | Co-op lobby: host, client, resume lobby, commander picker (and a commander every other player chose); the host closed the lobby (back to Host and Join, with a status line) | 011–014 |
| LobbyStart, LobbyStartResume, LobbyNoSteam, LobbyJoinError | Multiplayer before a lobby exists: Host and Join, resume, Steam not available, join errors | 007 |
| Loading, LoadingReady, LoadingSolo | Loading: co-op with 4 players, you are Ready, solo | 015, 065, 067, 198–199 |
| SeatWait, SeatWaitClient, SeatWaitError, SeatWaitBattle | Co-op waiting for players: host, client, error lines, in battle (combat style) | 176–177, 196–197, 200–201 |
| Reconnecting | Co-op: reconnecting (client) | 178 |
| StartingHeirloom | Starting heirloom | 016–017, 130 |
| CampaignMap, CampaignMapQuiet | Campaign map (solo); the quiet road (its own screen) | 018, 304 |
| CoopVote, CoopVoteHost, CoopVoteResult, CoopVoteTeam | Campaign map: co-op vote and swap offer, host has not voted, the draw, Team panel | 131, 146–148, 159–164, 173–175, 283–286 |
| CoopSwaps | Co-op unit swaps, all states | 149–157, 165–172 |
| Pause, PauseCoopHost, PauseCoopClient, PauseForfeit, PauseForfeitError, PauseNoRun, PauseSaveError | Pause and options; co-op Menu for host and client; Forfeit; no run (over Main); save failed | 006, 191–195, 303, 305 |
| Event | Event | 083–084, 086 |
| EventOutcome | Event outcome (co-op) | 085, 094, 103 |
| EventRecruit | Event: army full, who leaves | 088–090, 101–104 |
| CoopEvent | Co-op event: team vote | 087, 091–100 |
| Treasure / TreasureOpen | Treasure, closed and opened | 106–107, 132–133 |
| Camp | Camp | 108–110, 115–116, 134–136, 316 |
| Army | Army re-gear: 8 units, carrying an item | 111–112, 105 ≈ |
| Armory | Armory | 117–123, 137, 140–142, 297, 307–308 |
| Guildhall | Guildhall | 124–129, 138, 143 |
| ItemPick | Reward: pick a weapon | 062, 069–071, 254–255 |
| RewardCards, RewardCard | Every combat reward pick, with rarities; the card component ItemPick uses (1920×2980) | 062, 069–071, 254–255 |
| Victory | Victory and rewards | 057–061, 063–064, 066, 068 |
| Motion | Motion spec (2640×3140) | — |
| TransitionsPlay | Transitions prototype, first frame (1280×800). The live version is interactive on the canvas. | — |

## Combat (style: the v11 combat style; Fira Sans + Alegreya)

| Board | Screen | Shots |
|---|---|---|
| HudScreen2 | Battle HUD: idle, no unit selected, solo | 020, 145, 246–253 |
| HudScreen2Selected, HudScreen2Hover | The unit panel: a unit selected (focus on Details), a unit under the cursor (Haunted) | 020 |
| HudScreen2Tile | The Tile panel on an objective tile | — |
| HudScreen2TrackText | The turn track, text only: every state, phase chips, reinforcements line | — |
| HudScreen2Hints, HudScreen2Hold | Hint bars by stage, pad and keyboard; holding ☰ to end the turn | — |
| HudScreen2Coop | Co-op: the co-op bar beside the hint bar | — |
| HudScreen2PastPar | Past par, on the frame | — |
| HudScreen2LogOpen | The Log opened (it starts collapsed) | — |
| HudScreen2Runes | Rune slots expanded to six, icons only | — |
| HudScreen2Deck | Battle HUD at Steam Deck 1280×800 (80 more units of map) | 020 ≈ |
| TurnTrack, HudHints, Objective, TerrainCard, HeirloomBar | Components: the turn panel, the battle hint bar, the objective panel, the Tile panel, the heirloom and curse bar | — |
| HpBar, StanceBar, ExchangeRow, WeaponCompare | Components: the HP and Stance bars, one forecast row, the weapon compare table | — |
| BarsReference | Every HP and Stance bar state, with the Defeated, Destroyed, Blocked and Broken chips (1280×840) | — |
| ExchangeRows | Every forecast row kind, and a stacked check (1360×1440) | — |
| TerrainCards | Every Tile panel state, with Tile hints on and off (1280×940) | — |
| MapScene7 | Map units on a field (1160×725) | 020 ≈ |
| MapUnits7 | Map unit tokens, with forecast, defeat and support states | 021–026, 039–042, 279–282 |
| MapUnits7Stripes | Striped Block and co-op seat colours (1500×1100) | 025, 239–245 |
| Panel11, PanelBreakdown11 | Forecast and breakdown panel (330×540) | 045–047, 289–291 |
| P11A–E, B11A–D | Forecast and breakdown examples: Brute, Bandit, kill, Powder Keg, a target that can't counter | 050, 052, 256–262 |
| Other11, O11Ward, O11Shove, O11Rune | Staff, Block gained, Shove, Rune panels | 038, 189 |
| WeaponTypes | Weapon type icons (330×200) | — |
| CActionMenu | Unit selected: **radial action menu** | 044, 048 |
| CRadialMotion | Radial menu motion, first frame. Interactive on the canvas. | — |
| CPouchSwap, CPouchUse | Pouch: swap weapon / use item | 071 ≈ |
| CTarget | Choosing a target, forecast docked right | 045–046, 049, 051 |
| CUnitDetail, CUnitDetailExtended | Unit detail; with Item and trait details set to Extended | 034–037, 077, 190, 268–273, 292 |
| CUnitDetailBonus | Unit detail with prefix and gear bonuses | 268, 292 ≈ |
| CIntents | Enemy intents on the map | 205–223 |
| CIntentIcons | Enemy intent icon sheet (1920×1460) | 205–228, 263–265 |
| CHeirloomsKey | Heirloom bar and board key | 032–033, 043, 224–225, 229–230, 295, 300–301 |
| CBanners | Phase and result banners | 027–031, 184, 186 |
| CPause | Battle pause | 056 |
| CCombatOptions, CCombatOptionsKeys | Combat options: General (log, playback, battle options incl. Tile hints) and Key mapping | 053, 266–267 |
| CCoopSwap | Co-op opening swap | 019, 144, 202–204, 236 |
| CCoopView | Co-op: viewing a frozen map | 179–180, 187 |
| CCoopSend, CCoopSendSent | Co-op: send units; with units already on another player's map | 181–185 |
| CObjectives | Objective panel, all six objectives | — |
| CSeize, CDefend, CSurvive, CBoss | The HUD on each objective type, with tile overlays | — |
| CTileOverlays | Objective tile overlays spec, with the Tile panel hover row (1920×1250) | — |

Left out on purpose: the Block options comparison (option A was chosen and is already in
CUnitDetail), the radial-menu exploration board (its final version is CActionMenu) and the
"current build" comparison board.

Not to build (the canvas's Ideation page; source kept for reference, no pictures):
`HudScreen2Track` (squares turn track, replaced), `HudScreen2TrackDots` (dots prototype),
`HudScreen2Combined`, `CTurnObjective` and `TurnObjective` (turn and objective in one panel,
awaiting a decision: question 85) and `MapUnits7Detailed` (tabled).
