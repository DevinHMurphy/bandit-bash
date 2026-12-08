# Orchestrator Prompt Kit

How the orchestrator session writes build prompts, merges their reports and reports status. It is
the orchestrator's working reference, kept so the routine survives a context reset. The lanes and
their rules are in [dependencies.md](dependencies.md#concurrency-lanes); the queue below says what
each lane takes next.

## Every status update

End every update with the **lanes table**: one row per lane (A, B, C, D, E, G, F) and three
columns (user, November 20, 2026):

- **Now:** what is building, or "free" / "waiting" (and on what).
- **Queue:** the steps after it, in order, each with its gate in brackets (`EN16 [EN14]`),
  taken from the queue below.
- **Ready to send:** the step that can go out now, or "—".

Then offer or give the prompts that fill the free lanes, at most four builds at once.

Before the table, an **Open questions** block carries forward every question still waiting on
the user, old and new, each with its source and a recommendation, so one "yes to all" clears
them (user, November 22, 2026). Find them by searching `decisions/` for rows not yet Answered
(`Open`, `Proposed`, `Draft; confirm`, `built as (a)`), rebalance-and-features.md for Open items,
and the chat for anything asked there (a prompt's send, the user's own tasks).

## Prompt skeleton

Each prompt goes in a code block, with "Written for: a fresh build agent session in this repo."
outside it, under the heading `## <ID> prompt - Expected Effort (low/medium/high)`. Its first line
is `<ID>: <scope>` (for example `EN14: Preview diff and cache`), so the session tab is named
after the step (user, November 20, 2026). Paste-ready notes to a running agent start the same
way (`EV4 note: ...`).

```
<ID>: <scope in a few words>

You are building <plan> <ID>, <what>, for Bandit Bash (Godot 4.7.1).

SETUP
git worktree add .claude/worktrees/<ID> -b feature/<ID> dev
Then call EnterWorktree with path ".claude/worktrees/<ID>" (not name: that branches from main).
Work only in that worktree. Read CLAUDE.md and .claude/rules/gdscript.md first and follow them.

LANE (up to four builds run at once; docs/plans/orchestrator/dependencies.md#concurrency-lanes)
- You are Lane <X> (<name>). You own: <folders>.
- Shared, append only: <project.godot, save-system.md rows, enums others append to>.
- Don't touch: <each running build's folders, named by step>.
- Don't edit the orchestrator records, the bug tracker, rebalance-and-features.md or ui-lift.md.
  Put proposed entries in your report.
- Your decision rows are <plan> questions <N> onward, in docs/plans/decisions/<file>.
- New case files declare const SUITE: String = "<suite as run_tests.sh prints it>" and are never
  added to a run_all.gd; iterate with run_tests.sh --quick, but the final run is a full one.
- (UI steps) Screenshots: add your shots as a new
  bandit-bash/tools/captures/<number>_<name>.gd that extends
  "res://tools/captures/capture_group.gd" and overrides run() -> bool (use capture(), goto(),
  frames(), note()). Pick an unused number that runs it after the group whose state it needs,
  and name that group in its class doc. Don't edit capture_screens.gd or another lane's group.

READ FIRST
- The plan's row and its decisions; the vision and design sections; the code it builds on;
  Godot_FE/ files (read-only, behaviour not code).

BUILD
1. ...

RULES
- (UI steps) Every element is its own .tscn with documented @exports. Keyboard, mouse and
  controller from the start, with glyph hints. No theme overrides; the tests/ui/theme scene scan
  must pass.
- Save, network or snapshot: say what is allowed; anything else, STOP and report.
- Ask before inferring (CLAUDE.md §1). Batch questions, each with a recommendation.

TESTS AND CHECKS
- Cases for: ...
- Captures (UI): run sh bandit-bash/tools/run_captures.sh (never capture_screens.gd directly):
  1280x720, 1920x1080 and 1280x800, with 0 layout issues; give the captures folder it prints.
- Before reporting, merge dev into your branch and fix any conflicts. Then do one full run:
  JOBS=8 SUITE_TIMEOUT=450 sh bandit-bash/tools/run_tests.sh   (no --open). Give the report path.
- Never kill Godot processes by image name (taskkill /IM): other lanes run tests at the same
  time. Stop only your own run's processes (UR2's incident, December 3, 2026).

REPORT
- Write your final message from docs/plans/orchestrator/report-template.md: every section, in
  its order, "None" where a section is empty. It covers the CLAUDE.md §5 summary. Don't commit
  the report as a file.
- Commit on feature/<ID>. Don't merge or push.
```

**Effort labels:** low (one fix or a small data step), medium (one system, a few files), high (a
screen or system with many parts).

**Worktree location** (user, December 4, 2026): worktrees go in `.claude/worktrees/<ID>`, inside
the repo, so a session's `cd`, reads and edits there need no approval (`../` sat outside the working
folder and prompted on every command). `.gitignore` keeps that folder out of `git status` and
searches. Entering by path keeps the `feature/<ID>` branch off `dev`. A session in a worktree reads
that worktree's own `.claude/settings.json`, which changes only when `dev` is merged into the branch:
a rule committed after a branch was made doesn't reach it until then.

## Shared enums that several lanes append to

When two branches append, the second to merge renumbers its own. Check the last value on `dev`
before writing a prompt and name it in the LANE block.

- `CampaignFact.Kind` (`scripts/bus/campaign_fact.gd`): ends at `SEAT_FORFEITED = 38` (CO14) on November 23, 2026;
  `CampaignFact.flags` defines `FLAG_BOUGHT = 1` (RN8).
- `CombatFact.Kind` (`scripts/bus/combat_fact.gd`): ends at `SEAT_STARTED = 53` (CO23) on November 23, 2026; every kind joins `event_log_writer.gd`'s list (P11 question 149).
  `docs/design/event-bus.md` lists every kind with what records it.
- `SceneRouter.Screen`: ends at `GUILDHALL = 17` (RN9).
- `FactCueMap.Shape`: ends at `GUILDHALL_NODE = 9` (RN9).
- `capture` group numbers in `tools/captures/`: 100 to 700 used; EV3 took 450, RN7 460, RN8 470, RN9 480, EV1G 455, UL9 405, UL10 475, CO10 485 (needs 480), TX3 420, BF8 487 (needs 485), BF9 488 (needs 487); CO12 458 (needs 455), BF10 335, EV7 459, NT5 489 (unrun), CO11 moved to 490, UL11 336. NT6 491 (needs 490). CO19 494 (needs 493). UL13 496 (needs 495). BF18 497 (needs 496). UL15 498 (needs 497). BF22 499 (needs 498). UL16 499_sapper_and_sticks (same number, name order). RC4 499_team_gates (needs 499_sapper_and_sticks; a name that sorts after it). UL23 466 (needs 465) and 499_stance_detail. UL26 410 (needs 405). UL24 499_coop_seat_log (needs 499_coop_seat_colours; borrows its staging). UL25 150 (needs 100). UL20 499_unit_modifiers (needs 499_stance_detail). MP15 499_wall_joins (needs 499_stance_detail). BF27 499_worst_case_hud (needs 499_wall_joins; shots 282 to 284). UL27 499_x_token_slots (needs 499_worst_case_hud; shots 285 to 288). RC8 499_y_route_ready (needs 499_x_token_slots; shots 286 to 288 in its own run). CR3 takes a 499_z_ group on combat_rework. UL22 499_coop_seat_colours. `500_campaign_after_battle.gd` ends the run, so new groups that need the battle board use `499_<name>` (groups with one number run in plain name order, so the name must sort after the last 499 group's) until the numbers are spread out.

## Reviewing a report

- Reports follow [report-template.md](report-template.md) (user, November 30, 2026); read them in
  the order its last section gives. Ask the agent for a missing section before merging. When the
  template changes, republish its artifact view (https://claude.ai/artifact/5PgAWoJmXHhtQxnJuqtarQ) too.
- Check the report against the prompt: scope, lanes, save and network changes, markers.
- Recommendations that need the user go in one batch, each with the recommended answer, so one
  "yes" accepts them; give a paste-ready reply for the agent.
- A clean report is merged straight away. Proposed record entries are filed by the orchestrator.

## Merging

1. The main checkout must be clean apart from the user's `bandit-bash/ui/screens/boot.tscn`,
   `.vscode/` and `assests/` (`.claude/settings.json` is committed since December 4, 2026). Editor resaves of `.tres` files (same lines,
   new order or `uid`s) are checked with `diff <(git show HEAD:f | sort) <(sort f)` and committed
   on their own; real user edits are asked about, never swept into a merge commit.
2. `git merge --no-ff --no-commit feature/<ID>`; resolve conflicts (keep both sides' additions;
   for marker comments keep the confirmed removals).
3. Full run, foreground, 600000 ms timeout:
   `export TMPDIR="C:/Users/demur/AppData/Local/Temp/claude/edbd0acd0014a836/1b27d07f-610b-46d4-a620-8a49246414b0/scratchpad" && SUITE_TIMEOUT=450 sh bandit-bash/tools/run_tests.sh --open > "$TMPDIR/x_run.txt" 2>&1; grep -E "FAIL|HUNG|Report:|ALL PASS" "$TMPDIR/x_run.txt"`
   and the case total: `grep -o -- "--- [0-9]* passed" "$TMPDIR/x_run.txt" | awk '{s+=$2} END{print s}'`.
4. Update the records: the dashboard's test count and plan rows, dependencies.md (gate rows, the
   graph's `class ... done / active / ready / waiting` lines), design-items.md, the bug tracker,
   rebalance-and-features.md, ui-lift.md or the plan's scope doc.
5. `git add docs/` (plus any files resolved by hand), commit with a message ending
   "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>".
6. `git worktree remove .claude/worktrees/<ID>` and `git branch -d feature/<ID>` (worktrees made
   before December 4, 2026 sit at `../Bandit_Bash-<ID>`; remove those there).
7. Mark a prompt issued only when the user says it was sent. Log it in the records but don't
   commit it: the edit stays unstaged and goes in with the next merge commit (user, November 22,
   2026), so a session that fails before merging leaves no commit to undo.

### The gameplay rework branch

Gameplay enhancements build on `map_gameplay_rework` (user, November 24, 2026), made from `dev` at
1e37508: only CT15 (Movement by type) and MP13 (the maps and enemy placements). Other reworks
use `dev` as usual unless the user names this branch for them. Their prompts say `git worktree add ../Bandit_Bash-<ID> -b feature/<ID> map_gameplay_rework`
and "merge map_gameplay_rework into your branch" before the final run. The orchestrator merges them
into `map_gameplay_rework` through its worktree, `../Bandit_Bash-rework` (the main checkout stays
on `dev`), with the same full run. After every merge into `dev`, merge `dev` into
`map_gameplay_rework` too. The user playtests the branch, then it is merged into `dev` or cut.
The records stay on `dev`.

**Approved** (user, November 29, 2026, after the playtest): the branch (CT15, CT16, BF17, BF19)
joins `dev` through BF21, whose branch is the rework with `dev` merged in and the clashing tests
fixed; the orchestrator merges `feature/BF21` into `dev`, then retires `map_gameplay_rework` and
its worktree. Done November 29, 2026: `feature/BF21` merged into `dev`; `map_gameplay_rework` and `../Bandit_Bash-rework` retired. MP13 builds on `dev`.

### The combat rework branch

P19 (user, December 1, 2026): the combat rework builds on `combat_rework`, made from `dev` at c77f0b5d in
the worktree `../Bandit_Bash-combat-rework`; it holds the rework's design docs, the hand-off
(`docs/briefs/2026-12-01-combat-rework-handoff.md`) and the plan. CR prompts say
`git worktree add ../Bandit_Bash-CR<n> -b feature/CR<n> combat_rework` and "merge combat_rework
into your branch" before the final run; the orchestrator merges them into `combat_rework` through
its worktree with the same full run. After every merge into `dev`, merge `dev` into
`combat_rework` too (done December 1, 2026 at 9a6db8f2). The user playtests the branch (CR5), then it joins
`dev` in one merge or is cut. Records stay on `dev`. Order: plan now, build later: CR1 waits
behind the engine list unless the user moves it ahead. P19 approved (user, December 1, 2026). Retired December 4, 2026 (user): the branch had joined `dev`; `combat_rework` and its worktree are removed, and CR steps build on `dev`. The worktree's editor resaves are backed up in the orchestrator's scratchpad (`user_backup_2026-12-04/combat_rework_worktree/`).

## Queue by lane (November 30, 2026)

**Priority (user, December 4, 2026): finish P24, the UI upgrade, then go back to features.** Fold
each bug into the UI step that touches its files; a standalone bug step runs only when it blocks a
UI step. The rest wait as [after P24].

| Lane | Next | Then | Gated on |
|------|------|------|----------|
| A Battle UI | — (free: UR17 merged December 8, 2026: P24's radial action menu (CActionMenu6: `ActionRing`, eight `ActionWedge`s, `WedgeReason`; letter keys A U W V I S D as seven `menu_*` actions, Esc cancels), greyed wedges with reasons from the new read-only `TurnInputModel.refusals_at`, Peek on fast forward held, Staff in Attack's slot, the second move without a ring (MOVE_AFTER), the Pouch (`PouchViewModel`; Use, Swap on the compact `WeaponCompare`, Passive) and `ItemTargetPicker`, `TargetReticle` and `SelectedFrame` reached through `TileCursor`, fast forward read only in playback and WALK (the co-op notice sent less, its format unchanged); P24 420-437 open. UR20 merged December 8, 2026: P24's saved battle settings (settings schema 4 → 5), Combat options (`ui/battle/options/`, one General tab, room for Key mapping), the log's Showing line in place of its filter row, the battle pause in the battle theme with Combat options and Controls, one HeirloomBar with `key_action`, the phase banners on Motion, the all-controls overlay on F1 (`ui/battle/controls/`), playback mode, capture 497 on `point_at`; P24 300-318 open. UR16 merged December 7, 2026: P24's intents on the December 6 frame, vector glyphs on a 16-unit chip, kind-coloured lines with the order number at the middle, the description on mouse hover only, `intent_info` on I / RT in idle and move (fast forward no longer read there), feature 19's tooltip, Clouded Sight hiding it all; BUG-106 fixed; the description's grow-without-shrink fixed; P24 260-268 open. UR14b merged December 7, 2026: P24's shared HpBar (moved to `ui/common/bars/`) and StanceBar, the December 6 HUD (text-only turn panel, Log left and collapsed, Runes row, effective-stat unit panel, TerrainCard), tokens on the shared bars; BUG-108 fixed; P24 220 answered, 221-232 open. UR15 merged December 6, 2026: P24's map tokens on a seat-edged band, the elite decagram, leader and boss styles, the darkness preview on HP, objective tile marks and Turn N / Closed chips, the objective panel, the Tile panel's objective line, Find on Y / G; BUG-093 fixed; P24 180-189 open. UR14 merged December 4, 2026: P24's HUD frame and one turn track, the unit panel, End Turn's fill and count, Saved, the co-op bar at 884, the gold focus ring in battle; BUG-097, BUG-102 and BUG-103 fixed; P24 127-135 open) | the hint bar's detail stage reads Move · Explain · Prev / next unit (P24 406; `control_hint_bar.gd`) [UR18]; the HUD unit panel's weapon line wraps to two lines beside the Default chip at 720p and 1080p, perhaps from UR15b's 14-unit icon: check it against the boards [the next step touching `unit_panel`]; `unit_token.gd:229`'s doc still says "as its [ProfileMark]'s shape" (UR15b) [the next step touching `unit_token.gd`]; UR18 (reuses `TileCursor.get_reticle()` and `get_selected_frame()` from UR17); a Staff capture in `499_zzzzzzzzzz_action_menu.gd` once a staff user can be staged (UR17 covered Staff in cases only) [UR23]; `499_zzzzzzzzzz_unit_detail.gd`'s doc says it runs after `armory_guildhall`; `profile_icons` now runs between them (each leaves the map, so it works) [UR23]; `rune_cases.gd`'s mouse cancel right-clicks a unit in MOVE and logs "PanelHost: no panel scene given" (its harness has no detail scene; the cases pass) [the next step touching `rune_cases.gd`]; standards note: iterating a const `Array[PackedStringArray]` crashed Godot 4.7.1 (signal 11), a function returning the array avoids it (UR17) [a Lane F docs step, into `docs/standards/gdscript/`]; UR21; the Key mapping step (P24 210; UR20's tab strip has room for the tab) [after UR21]; `battle_theme.tres` keeps unused `EnemyBannerPanel`, `DarknessBannerPanel` and `PhaseBannerLabel` [UR23's tidy]; `campaign_map_screen.gd:94`'s comment still gives PhaseBanner's hold as 1.5 s (now 0.9 s) [the next step touching that file]; the tokens' low-zoom spacing: at the Powder Keep's zoom (about 1.5) a neighbour's item slots meet the intent chip, and at 1280x800 the top-left token's item slots fall outside the map's left edge (UR16's find) [UR17 to UR21, whichever touches UnitInfo]; per-song and per-move intent glyphs (content fields), the could-defeat skull (open question 10), the proposed corner markers and the intent legend panel [after P24]; captures 496 and 497 still call `set_hovered`, so their hover shots show no description: move them to `point_at` (497's `_model` sets only `action_text`), and hide the phase banner in 498 and 499_sapper_and_sticks [the capture-fix step]; possibly dead: `IntentRuleLabel` in both themes and `IntentViewModel.Entry.action_text` [UR23]; UR17 and UR19 on revision 6's boards (URB4 merged December 8, 2026; P24 211 menu hotkeys for UR17; P24 360-372 shape both); `tile_cursor.gd:12` documents the cursor as drawn over the unit tokens, while P24 187 has it under them: check and fix the doc [UR18, which redraws the target cursor]; UR18 moves ExchangeRow and the forecast onto the shared HpBar and StanceBar, and `ForecastViewModel.Flash` gains Block (UR14b's follow-ups) [UR18]; UR20 adds the Tile hints setting (`TerrainCard.are_hints_shown`), the Log's start-open option (`EventLog.is_open_at_start`) and a 32 px hit area for the rune ✕ if mouse play needs it (P24 230) [UR20]; art: a door glyph (P24 229) and a dashed empty-rune-slot style [with the next request];  UR18 docks the forecast, narrows the map while targeting and drops the 330-wide panel area over the map's right edge (`panel_host.gd:35`'s `# ASSUMPTION`, P24 132; UR14's follow-up) [UR18]; UR20's Combat options filters and the log's "Showing … · Change in Combat options" line replace the log's filter row, now at 12 px (P24 133) [UR20]; three lines at or over 100 characters, `battle_view.gd:836` and `:1351` and `hud_view_model.gd:91` (UR15's find) [UR18]; if the segment Block style is ever chosen, Block has no room on the bar at full HP (P24 182) [when chosen]; UR15's captures go to Claude Design to check, the elite decagram first (P24 180) [with the next request]; fast forward pressed outside playback still sends the co-op notice: settle with peek (P24 82) [UR17]; each battle screen step moves its elements onto the combat scale and the side, intent and seat tokens (P24 36, 37); UR19 fixes `unit_detail_panel.gd:118`'s comment on the panel shadow; UR20 moves the pause menu and its options panel to the battle theme (P24 38) and decides `heirloom_icon.tscn`'s theme out of battle (it shows the combat neutrals there now; UR1's notes); UR17 uses the MDI action glyphs, or credits Lucide if it copies the radial board's own icons (UR2's note); BUG-099, the darkness on an ally's map (the client's display isn't redrawn on the switch; user, December 4, 2026) [UR21]; the hint bar's labels over a default (Pick up / Put down at a Camp, Scrap on the map; P22 32, 33) [after the playtest]; the Train card's "The commander is never upgraded." and `Camp.train_option_problem` name basics too (P23 53) [the wording pass]; mark the rule names in the forecast's tags and the Armory's Type row (P19 79; `combat_rework`) [after the playtest]; the Codex screen (RF-075) [P20 and the combat rework joining dev]; a keyword column taller than the window (about 7 tooltips) has nowhere to go, and the starting offer's fallback column covers about 17 units of its own card's title at 720 high (CR4's follow-ups) [when content first needs it]; a co-op case for the left column's fit with the owner line, once a test can set the local co-op seat (BF27's follow-up); RB1 after the full-run playtest; faction switching on the New Run header [a second faction] | RB1: the user's full-run playtest (user, November 20 and 22, 2026) |
| B Campaign and run | — (free: UR6e merged December 8, 2026: BUG-109 fixed (`FocusRing` loses a freed target), the ring takes the focused control's own corners (P24 345; `FocusRing.OUTLINE_METHOD` lets a control name what the ring outlines), New Run's title as `PageTitleLabel` in `text`, Start run as `AccentFillButton`, the carousel's gold frame gone (the ring now sits on the selected card), 499_y_route_ready's drawn shot reads "You · Ready"; P24 490-497 open. UR15b merged December 8, 2026, battle UI run in Lane B's slot: the weapon profile icons from the user's WeaponTypes design (`assets/icons/profiles/`, imported at scale 4) in place of RF-039's shapes; `ProfileMark` draws them (None draws nothing), the token's tab circle (MapUnits7), the icon before the weapon name on the HUD unit panel, unit detail's gear cards and `WeaponCompare`, the key's `ProfileKeyTile`s with None's dashed tile; the key's side rows dropped (P24 462); P24 460-463 answered, 464-469 open. UR19 merged December 8, 2026, battle UI run in Lane B's slot: P24's unit detail on revision 6 (three columns, the effective grid with A to explain a cell, Short and Extended from `core.detail_level`, the enemy section, Haunted's ban mark on the detail and the HUD unit panel), the shared rarity styling in `ui/common/rarity/` (`RarityStyle`, `RarityCardFrame`, `RarityArtFrame` on UR12's `ItemArtSlot`); P24 400-415 open. UR6d merged December 7, 2026: P24 273 and 274, the save card at radius 6 (`MenuCardButton`), the empty card in the new shared `DashedBorder` (`ui/common/dashed_border.tscn`), "Empty" at 18, Main's error as `MenuAlert`, the spaced eyebrow on Main, `StatTile` drawn per board through `value_type`; P24 340-343 answered, 344 and 345 open. UR6c merged December 7, 2026: Main's 64 Alegreya title, the 440 run card with wells, Save Select's 960 row and card glyphs, the dialogs at 24 titles and the boards' widths; `MenuDialog.ask` takes a width; P24 270-274 open. UR6b merged December 7, 2026: P24's menus brought to the boards (the first session's WIP reviewed and finished), the short date, Options' pinned Apply, the run card without heirlooms; the battle theme mirrors its nine new types in its own block (P24 252 (d): out-of-battle lanes add their own mirror entries there); P24 250-252 answered. UR8 merged December 4, 2026: P24's campaign map, vote and pause; `ready_toggle`, `team_panel`, `open_army`, `open_heirlooms` on dev; P24 150-157 answered) | New Run's board elements in the shared run_setup scenes: the hero column and its glow (P24 493), the weapon row, starting army and header at 32 (494), the carousel's round arrows and 64-tall cards (495), the error line as `MenuAlert` (496), the lobby's commander title as `PageTitleLabel` (497) [a later Lane B step, once 493-497 are answered]; `tests/ui/menus/commander_select_cases.gd:74` is 102 characters (UR6e's find) [the next step touching it]; every screen step uses `DashedBorder` for its boards' dashed empty slots: ItemPick's dashed card [UR13], Unit detail's empty slots [UR19], CCoopSendSent's sent rows [UR21], the lobby's open seats [after P24, or any step touching `lobby_screen.gd`], the recruit's "?" slots and EventOutcomeLines' placeholder [after P24] (UR6d's list); the boards' dashed lines (map paths, target and intent markers) need a line form, not this rectangle [when a step needs one]; the pause menu's confirms at 24 padding and 520 wide as `PauseForfeitAsk` draws them [UR20, which moves the pause menu]; check UR6c's "⇡" glyph (a fallback font) on the Mac and the Deck (P24 272) [the next two-machine check]; BUG-091, map loot labelled by content id (S3), with BUG-094's rune labels, as one step (user, December 4, 2026) [after P24]; RN14, the map generation rebalance (RF-067) [RN13]; SaveService's run-start and checkpoint messages under the relay's size check [NT8] | — |
| C Events | — (free: UR13 merged December 8, 2026: P24's rewards: ItemPick with three `RewardCard`s (items, heirlooms, recruits; UR19's rarity styling), the dashed `RewardSkipCard` and `ItemPickCompare` (X / C: `WeaponCompare` or `ItemComparison`), the Key combat's heirloom and recruit picks on `RewardCard`, the victory recap's HP on the shared `HpBar`, the victory screens' fades and the pickers' rise on Motion, the chest's missing-art mark (`ItemOfferCard` on `RewardIcon`); the stray CampaignService log line fixed in three teardowns; P24 440-448 open. UR12 merged December 8, 2026: P24's Armory and Guildhall in the screen host, the shared `WeaponCompare` (`ui/common/compare/`, full and compact), X / C Compare (`compare_item`), the 44-unit art slot and the rarity tokens (`UiTokens.RARITY_*`), `GuildhallRecruitCard` with the generated trait lines, `HandOverRow` restyled for the Guildhall and the event hand-over, `GearSlotButton` on `DashedBorder`; P24 380-395 open. UR11 merged December 8, 2026: P24's army view as one tabbed view (Gear, Team, Swaps; Team and Swaps in co-op on the map), `UnitGearRow` on the shared HpBar with `GearSlotButton`s, the convoy as `ConvoyItemRow`s, the swap cards with player-named chips and the declined line (feature 5), the re-gear carrying state; the map's Team and Swap overlays removed; `UnitChoicePanel` and `UpgradePreviewLine` removed; P24 320, 321, 323, 326 answered, 322, 324, 325, 327-333 open. UR10 merged December 7, 2026: P24's Treasure, Camp and starting heirloom in the screen host (`RunScreenChrome`), `Emblem`, `CampArmyPanel` and `CampUnitCard` on the shared HpBar, the starting offer's steps on the pickers, the missing-art placeholder for trinkets and Pouch items, UR9's placement rows as picker rows; BUG-096 fixed; P24 280-295 open. UR9 merged December 7, 2026: P24's event screens in the screen host, the shared UnitPicker and WeaponPicker, `EventOption.outcome_text` (feature 8), vote shares (feature 6), a teammate's default refused naming its seat (P22 26); P24 240-249, 253, 254 open (UR9's 250 and 251 renumbered at the merge). UR7 merged December 6, 2026: P24's co-op front screens, Lobby, Loading, the waiting and reconnecting overlay, on the host's hint bar; Ready on Y / R; the lobby's commander picker is UR6's; BUG-098 fixed; P24 160-171 open. UR6 merged December 4, 2026: P24's menus, boot to Main, `core.summary`, campaign schema 3; P24 96-101 open) | Unique's look agreed across the Armory's `ItemArtSlot` (P24 393: plain border) and the gear cards (P24 363 and 400: Common's look, "Unique" written) [a later Lane C step, once 400 is answered]; type-glyph art for `RarityCardFrame.glyph`, the item icon standing in (P24 409) [with the next art request]; the heirloom cards' looks once P24 364's slate has a token (P24 415) [after P24]; the Armory's review §5 points UR12 didn't reach: the Short Quiver's refusal, "Whole army", the heirloom, consumable and full-convoy panes, not enough gold, co-op "bought by" (UR12's plan entry) [a later Lane C step]; a focused Guildhall recruit card's keyword column covers the neighbour's title (capture 452), and the Armory's "Can wield it" tooltip covers the card below (448) [a later Lane C step]; `470_armory.gd:157`'s unused `panel` parameter [any small Lane C step]; `TeamPanel` stays the overlay on the event, Treasure, Camp and placeholder screens (the Armory's Team is a pane tab and the Guildhall's an overlay holding `TeamList` since UR12) [after P24]; `UnitChoicePanel` and `UpgradePreviewLine` are no longer used by any screen (only `train_preview_cases.gd` loads them): remove them or reuse them, and fix `upgrade_preview_model.gd`'s class doc that names `UnitChoicePanel` [UR11]; the screen titles move to UR6c's 40-unit `ScreenTitleLabel` once Treasure and the co-op starting offer make room (P24 280; UR13 left both on `TitleLabel`, as neither layout has the room at 1280x720) [the last out-of-battle step]; the Legendary reveal (P24 371) for Treasure's Large chest, if wanted (UR13) [after P24]; lines over 100 columns at `event_hand_over_panel.gd:229`, `event_story.gd:15` and `train_preview_cases.gd:104`, and `tests/ui/campaign/run_all.gd`'s 25-line class doc (UR10's find) [the next step touching each]; UR9's follow-ups: EventPlace as picker rows, the outcome's sprite rows (P24 244), the "UNKNOWN · EVENT" kicker and keyword colouring inside option text, `EventScreenModel.summary_lines` unused [UR10 or a small Lane C step];  UR8's vote rows tell apart stops of one type (P24 215) [any small Lane C step, once answered]; UR7's confirmed marker `loading_gate.gd:207` (P24 162, answered December 6, 2026) [any small Lane C step]; a SeatWaitClient capture and a test-side way to stage Steam in captures (UR7's follow-ups) [after P24]; BUG-107, a leaving lobby's focus warning [after P24, or a step that touches `lobby_screen.gd`]; UR6 onward as their boards are revised (UR6-UR8's boards taken in by URB1; each prompt carries its plan entry's points still open, and each screen moves onto the host's `RunBar` and `HintBarSlot` through the three root methods, UR5's note); UR6 also clears the out-of-battle theme's focus box borders (fill kept) in `game_theme.tres`, updating `tests/ui/theme/theme_cases.gd` and the menus suite's slider focus-outline check to expect the ring (UR5's follow-up), and removes the four confirmed UR3 `# ASSUMPTION:` markers (P24 56, 58, 59, 60: `scripts/autoload/motion.gd` `speed` setter and `stagger()`, `ui/common/focus_ring.gd` class top and `_is_shown_focus()`); UR6 and UR8 check the Options and pause panels' room first (near full height at 1280x720; UR20 adds three settings rows; UR3's note); the event option's expected-heirloom field [a unique heirloom at events] (MP13 is in the holding cell); two lints in scripts/map/ from before MP16 (`map_objects.gd:25` a 102-character class-doc line, `map_state.gd:141` private access to `_blocking`) [any small Lane C step]; joined rivers, cliffs and ocean edges from Godot_FE's Overworld sheet (your licence call) and pits (corner matching) (MP15's follow-up, RF-066) [held behind the engine list] | — |
| D Engine, AI, content | — (free: CR10 merged December 2, 2026, P21's tuning data; SA1 the same day) | `CombatEncounter._SNAPSHOT_FORMAT`'s comment to P03 question 85's rule [any small step]; BUG-101, check whether any leader map's pack can draw without its leader (filed December 4, 2026) [after the playtest]; EN20 intents on the worker, at high priority since BF25 left one low-priority pool slot [the EN20 plan]; CT12 [the weapon modification design] | — |
| E Network | — (free: BF35 merged December 2, 2026: the host's labels on a client, BUG-089 and BUG-090 fixed) | BF37 [after P24: UI first (user, December 4, 2026)], the campaign schema in the co-op fingerprint: `NetContract.format_parts()` gains `CampaignData.SCHEMA_VERSION`, so a schema 3 host refuses a schema 2 build at admission (P24 101, answered December 4, 2026; UR6's find) [ready; prompt on request]; BF36: find a co-op seed where a won map's seat sends every unit to the frozen map, they fall and it freezes again; fill `SENT_LOST_SEEDS` in `tests/net/coop_seeded_battle_cases.gd` (P21 23; start at 0000-0000-003C-6, about 3.6 s a seed, `SUITE_TIMEOUT=0`; a staged setup if no small seed exists) [after the playtest]; BUG-095, a client's unit detail sprite [re-check in the playtest first]; the event screen's Team notes follow late names (P11 223) [any small Lane E step]; CO22, each player's selection shown (RF-070) [ask the user its scope (unit highlights and more) before writing the prompt: likely a major feature]; BUG-080, a client's run restore warns after a forfeit (S4, a look) [any Lane E step]; then CO21; settle `CombatSession._SNAPSHOT_FORMAT`'s rule (its comment says raise on any shape change, but EN11 and MP16 added object keys without raising it) [with RC9]; the lobby messages in a multiplayer design doc (RC9's follow-up, Lane F) | — |
| G Audio and tooling | — (free: BF39 merged December 7, 2026: 496's tag shots each from their own seed, its hover shots on `point_at`, the phase banner hidden in 498 and 499_sapper_and_sticks; BUG-086 fixed; the first capture run with every size PASS (428 shots, 0 issues). BF38 merged December 5, 2026: the capture tool's text floor by theme, 12 in battle and 14 elsewhere, and 503 no longer ends the capture run; BUG-104 and BUG-105 fixed. LIC1 merged December 4, 2026: the project's MIT LICENSE at the root and in `bandit-bash/`, shipped and credited; UR2 merged December 3, 2026: the 44 redesign icons, three glyph tables, CREDITS.md by kind, the licence files) | the capture tool's text check reads a Label's `LabelSettings.font_size` when set, not only the theme's (BF38's follow-up; with TL4's follow-up below) [after P24]; UR23, the recaptures [every P24 step merged]; BUG-110, hide the phase banner in 496's intent hover shots [UR23]; rename `Serjeant.png` to `serjeant.png` with its `.import` (P23 38) [the next art step; the basics' art came from Godot_FE in ART1, December 2, 2026]; CR9, P21's combat simulator on the real engine [ready]; credits and licences (folds into P24's UR2, user December 3, 2026): the Apache 2.0 text for the icon font, and credit and ship the OFL fonts' licence and the other third-party art in `CREDITS.md` (UL20's follow-up, P15 question 71) [ready]; the theme scan also flags `LabelSettings` in `ui/` scenes (TL4's follow-up); a shared co-op helper for capture groups, so `499_coop_log_switch.gd` stops copying `499_coop_log_start.gd`'s staging (UL21's follow-up); AU2 after the audio direction (M5); the capture builder tidy-up; a fixed glyph family per capture run; TX2 when the user raises it (it also takes UR14b's and UR9's strings, listed in their reports of December 7, 2026, UR16's "Intent" hint label (`control_hint_bar.gd`), UR10's starting offer, Camp, Treasure, placement row, event kicker and run bar strings, listed in its report of December 7, 2026, UR7's new lobby, Loading and waiting strings, listed in UR7's report of December 6, 2026, and the board lines P24 161, 167 and 169 left out); recapture the board groups now that UL20's row and the joined walls are both on dev, and put `499_wall_joins`' cursor back on a unit for its Key shots now that BUG-077 is fixed (BF27's follow-up) [ready] | — |
| F Docs and plans | — (free: URB4 merged December 8, 2026: board revision 6 taken in (groups 12 and 14 as CActionMenu6, CPouch*6 and CUnitDetail6 boards; RewardCard, RewardCards and WeaponCompare revised), decisions.md's "Settled from the game's code (revision 6)" answering 108-116 (and correcting 67: Attack Speed counts the held weapon's weight, the Pouch only a per-item weight, 0 unless Heavy Pack), intake 117-133, P24 360-372 open; the zip deleted. Claude Design request 6 sent December 7, 2026 (`claude-design-request-6.md`: groups 12 and 14, CIntents and CIntentIcons redrawn to UR16 as built, the answers to their questions 56 to 85, points back from UR14b, UR15, UR9, UR6b and UR6c, a door glyph and an empty rune slot; new questions from 108); a line in the GDScript standards: in 4.7.1, indexing a `const Dictionary[StringName, PackedStringArray]` value in place (`_TYPES[role][i]`) returned "" inside a method; read it through a typed local (`weapon_compare.gd`, UR12's find) [the next standards edit]; URB5 takes in revision-6.md's next update, with request 6's Parts 3 to 5 (CIntents and CIntentIcons redrawn, the points back, the door glyph and empty rune slot) [when Claude Design sends it]; request 7 to Claude Design carries intake 117-133 and the answers to P24 360-372 [after the user answers them]. URB3 merged December 7, 2026: board revision 5 and its December 6 update taken in, the game's answers to 56-85, open-questions 86-107, 19 contradictions settled, UR14b's plan entry; P24 190-217 raised; `handoff_12_6_26/` and the zip deleted. URB2 merged December 4, 2026: board revision 4 taken in, the battle HUD frame; P24 120-126 raised; the zip deleted. URB1 merged the same day: revisions 1 to 3) | RN13, the map generation review (RF-067), then RN14, the build [after P24: a major lift (user, December 7, 2026); logged as issued November 30, 2026, but no session ever ran it]; P24 approved (user, December 3, 2026; `2026-12-03-ui-redesign.md`, 35 questions answered); URB4 onward, one per later revision; revision 5's request to Claude Design (written December 4, 2026: `claude-design-request-5.md`, sent with `decisions.md` and `open-questions.md` attached) asks for group 4 (UR9's event screens) plus the boards of UR17 and UR19, so the battle steps can run in parallel after UR14 (user, December 4, 2026); group 10 (UR15's boards) dropped December 5, 2026 (user): UR15 builds from the original boards, and its captures go to Claude Design later to check, the new elite mark first, and carries URB2's points back: the hint bar (one hint per button, Esc Pause, A Confirm in the forecast, labels per P24 120), the Militia's real values (HP 23, MGT 5, SPD 5, DEF 4, RES 0, CON 10, MOV 3, Stance 2, Simple Sword), the unit panel per P24 123 and 124, the Tile panel's heading is a terrain name ("Floor"), the co-op bar per P24 125, "End Turn" capitals, a failed-save state for the Saved indicator, SeatWaitBattle's focus on Save & Quit, CampaignMapQuiet titled "Unknown" plus a co-op board, CoopVoteTeam's note, LobbyClosed's and LobbyStart's text, MainAbandon's line, PauseNoRun's background, curses per P24 122, and that its 8-23 are settled (the numbering clash with request 4's 24-32 explained) (URB2's follow-up) [with revision 5's request]; UR24, P24's docs [after UR23]; CR11, P21's tuning docs [ready]; SA4, P23's docs [ready]; the join's doc notes: superseded notes in P01, P02, P03, P05, P07 and P15 and in RF-052, RF-055 and RF-072 (Parry cut by CR1 and CR2), the release note that pre-rework battles resume under the new rules (P19 E5) [ready]; small rework doc notes on dev: ui-lift.md's event log table gains the Counter cancelled row, profiles-and-defense.md notes the board's once-per-exchange Off-balance beat (CR6's follow-ups) [any Lane F step]; P20, the codex plan (RF-075: a Codex screen from the main and pause menus, the keyword glossary and gameplay articles, all visible; built after the combat rework joins dev) [after P24's build steps (user, December 4, 2026)]; RC7, P18's docs [ready: RC6 merged]; the EN20 plan [ready]; DW5, the default weapon's design docs, with DW1's content-authoring note [ready; P22's build steps all merged]; P12 plan when wanted | — |

## Holding cell

Work the user has pushed back (user, November 30, 2026). Held items leave the lanes table's
queues and the Open questions block, and nothing waits on them; they come back only when the
user pulls one out, into the lane named here. A report that still arrives for a held item that
was already issued is reviewed and merged as usual. List it here with the date it was held and
what it was waiting on, so it can restart where it stopped.

| Item | Lane | Held | It was waiting on | Restart from |
|------|------|------|-------------------|--------------|
| TL2, the rebalance board artifact | F | November 30, 2026 | Its report (issued November 23, 2026; read-only on the repo) | Ask the user whether the old session is still open; otherwise a new prompt. The EN20 plan no longer waits on it. |
| MP13, the maps and enemy placements for the movement rework | C | November 30, 2026 | The user's new maps | Builds on `dev`; turns per map from CT16 and BF21 are in design-items.md (P04 rows); author kegs as `MapMarker` nodes of kind Powder Keg to set their tiers (MP14) |
| P17, localization | F | November 22, 2026 (parked) | — | Very low priority; offer nothing until the user raises it |
| NT8a, the Mac setup (the macOS export from Windows) | G | December 2, 2026 | — (the user builds the Mac from source) | The macOS export template and preset on the Windows machine |
| NT8b, the live check, Windows against a Mac | E | December 2, 2026 | NT8a | The user ran the live test and a full run on December 2, 2026 (the playtest behind P21); restart only if a Mac export is wanted |
