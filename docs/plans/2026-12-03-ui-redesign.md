# Plan: The UI redesign

**Date:** December 3, 2026
**Status:** Draft — awaiting approval

Builds RF-083 ([rebalance-and-features.md](../design/rebalance-and-features.md)) from Claude
Design's hand-off in [docs/design/ui-redesign/](../design/ui-redesign/README.md), checked against
the game in [review-2026-12-03.md](../design/ui-redesign/review-2026-12-03.md) ("the review"
below). Answered questions are in [decisions/P24-ui-redesign.md](decisions/P24-ui-redesign.md);
rows 1 to 12 there were settled by the user before this plan.

## Problem

The hand-off restyles every screen (69 boards) and adds systems the game doesn't have. Today:

- **One style everywhere.** `docs/design/ui-style.md` sets a 14-unit text floor for every screen,
  the board included (`ui-style.md:111`), Source Sans 3 for all body text, and a soft drop shadow
  under floating panels (`ui-style.md:119`). The boards split out of battle from battle, use
  Fira Sans in battle with a 12 floor (decisions 3 and 4), and allow no drop shadows
  (`ui-redesign/decisions.md`, Visual rules).
- **Every screen is a scene change.** `SceneRouter.goto_screen()` calls
  `change_scene_to_file()` (`bandit-bash/scripts/autoload/scene_router.gd:224`) and a route for
  everyone ends in `change_scene_to_packed()` (`scene_router.gd:470`), so an old and a new screen
  never share a frame and nothing can cross-fade. The ready gate learns a screen takes input from
  the tree's `scene_changed` (`scene_router.gd:557`).
- **Motion is ad hoc.** `ui-style.md:155-159` allows 150 and 250 ms tweens, with no shared
  timings, no reduced-motion option and no common skip.
- **☰ is cancel.** `ui_cancel` holds Esc, B and Start (`bandit-bash/project.godot:75`), so the
  boards' ☰ meanings (Start run, Apply, hold to end turn) can't exist. The battle reads one
  action per pad input (`bandit-bash/ui/battle/battle_controller.gd:167-170`), and every button
  is taken; review §3 lists 22 clashes.
- **Settings and summaries are short.** `settings.json` is schema 3 with three kinds of key
  (`bandit-bash/scripts/save/settings_data.gd:42`); a save's summary holds only floors climbed and
  when it was last opened (`bandit-bash/scripts/save/save_file_summary.gd:53-57`).
- **The boards break rules and miss states.** The review lists wrong rules (exchange order,
  Block and the darkness, one item pick), wrong values, missing states for every board, and 23
  features the game lacks (review §4).

## Open Questions

Each has a recommendation and a default: the default is the recommendation unless a row says
otherwise, so "yes to all" accepts every row. Answered rows move to the decisions file.

| # | Question | Options | Recommendation | Answer |
|---|----------|---------|----------------|--------|
| 13 | The user's uncommitted `bandit-bash/ui/theme/game_theme.tres` and `bandit-bash/ui/screens/boot.tscn`: UR1 rewrites the theme, UR5 changes the boot path | Commit them as they are before UR1 / revert them / let UR1 and UR5 work over them | You commit or revert both before UR1 is sent: a build would otherwise sweep your edits into its branch or conflict with them | Open |
| 14 | ☰ (Menu / Options) as its own button | As in [Bindings](#bindings): off `ui_cancel`; a tap opens the pause menu wherever one exists, and presses the screen's primary button where none does (Start run, Apply); a hold commits the phase (end turn, start battle) / ☰ only pauses, ends nothing | As drawn; the pause menu gains a Controls entry (the all-controls overlay) | Open |
| 15 | How long a hold is (☰ end turn, ☰ start battle, T) | 600 ms, the Reveal token, with a fill on the hint / 400 ms / 1 s | 600 ms. A tap of T still asks as today; holding T ends the turn without asking | Open |
| 16 | Face buttons in battle | Y: Find (idle) and Details (forecast); X: runes (idle) and next weapon (forecast); keyboard G Find, Tab Details, V runes, C weapon / keep Y end turn and X weapon only | As listed: Y leaves End Turn for the hold on ☰; runes move off R3 | Open |
| 17 | The view button and the right stick in battle | View: event log; R3: danger zone; RS ←: heirloom bar; RS ↑ ↓: log scroll; RS → unbound / keep today's (View danger zone, RS → log, R3 runes) | As listed (the board's), the hint reading "RS ←" | Open |
| 18 | The triggers in battle | LT: skip during playback, ally maps (co-op) otherwise, only on a press that starts after playback settles and with no unit selected; RT: fast forward while held in playback, peek while held in the action menu (fast forward and its co-op notice suppressed there), the intent description on a press in idle with the cursor on an enemy (the RT RF-081 chose) / move peek or the intent description elsewhere | As listed. The build confirms a press outside playback sends no fast-forward notice to teammates, and stops if it does | Open |
| 19 | Three board inputs with no clear home | Stepping through strikes with LB / RB (targets keep them), number keys 1–3 on event options, ✥ four-way movement on the campaign map: drop each / build each | Drop all three: the breakdown lists every strike in order; focus and A reach each option; the map moves between linked stops with ◀ ▶ only | Open |
| 20 | Out-of-battle actions | Y Ready (R), X Team (Tab) on co-op screens or Compare (C) in the Armory and the item pick, L3 Army (U) and R3 Heirlooms (H) on the campaign map, LB / RB tabs and the commander carousel (Q / E) / other keys | As listed; no screen offers both Team and Compare | Open |
| 21 | The 23 new features (review §4) | Keep or drop each, as in [the feature table](#new-features) | As the table recommends: 16 kept, 4 dropped (3, 13, 15, 23), 3 kept in part (18 without strike stepping, 19 without the chip number, Block line and pin, 21 without "by ‹unit›") | Open |
| 22 | `open-questions.md` 7 to 16 | Settled as in [the settlements table](#open-questionsmd-7-to-16) / change any | As the table says | Open |
| 23 | Which steps wait on revised boards | Foundations (UR1–UR5) start now; each screen step waits for its boards' revision ([Boards](#boards-and-revisions)), unless you waive a step to build from the current board and the review / every step starts now | Foundations now, screens after their revision: a board fixed later means a screen built twice | Open |
| 24 | How a revised hand-off is taken in | A Lane F intake step per revision ([Revisions](#taking-in-a-revised-hand-off)) / the next build step takes it in itself | The intake step | Open |
| 25 | Where `ui-style-proposed-additions.md` goes | UR1 rewrites `ui-style.md` in two parts (out of battle, battle) with the additions merged / a separate Lane F docs step | UR1: it builds the tokens the guide describes, and the guide changes where behaviour does | Open |
| 26 | The credits and licences tidy-up (Lane G, waiting) | Fold into UR2 / keep it separate | Fold into UR2: UR1 adds Fira Sans and UR2 the icons, so the credits change anyway | Open |
| 27 | The Start screen (Play, Quit), which the Main board replaces | Drop it: boot opens Save Select, which offers Quit to desktop; Main gains Quit; B on Save Select asks to quit / keep it, restyled | Drop it. A change to the game: one screen fewer at launch; `SceneRouter.Screen.START` keeps its value (append-only enum), routed to Save Select | Open |
| 28 | The screen host's reach | Battle stays a scene change, every other screen lives in the host (menus, lobby, loading, results) / only in-run screens in the host | As listed ([Screen host](#the-screen-host)) | Open |
| 29 | Motion's API, speed and reduced motion | As in [Motion](#motion); `reduced_motion` in `settings.json`, schema 3 → 4, local to the machine | As drafted | Open |
| 30 | Where the fuller save summary lives (feature 1) | A `summary` dictionary in the campaign file's `core`, written at every save (campaign schema 2 → 3) / read from the saved sections when Save Select opens | The `core` summary: Save Select reads `core` today without opening a file, and section shapes stay free to change | Open |
| 31 | Saved battle settings (feature 17) | `settings.json` schema 4 → 5: `log_filters`, `log_open_at_start`, `playback_mode` (normal, fast, skip); in co-op a seat on Fast counts as holding fast forward, and Skip skips as the skip key does / keep only the log keys | All three keys | Open |
| 32 | Icons beside traits (decisions.md, Visual rules) | One Material Design Icons glyph per trigger (Before Combat, After Combat, Always…) / one per trait / none until the art pass | Per trigger, from the MDI font already shipped, listed as placeholders under RF-008 | Open |
| 33 | Order and lanes | As in [Order and lanes](#order-and-lanes): three waves of foundations, then two tracks; the capture-fix step (Lane G) after UR2 and before UR6 / other | As drawn | Open |
| 34 | Capture group numbers | Each step edits its own screens' groups and adds new ones as `499_ur<N>_<name>`; UR23 spreads the numbers out / new numbers now | As listed | Open |
| 35 | Step numbering | Renumbered from the starting outline: the bindings get their own step (UR4), Army and swaps split from Treasure and Camp (UR11), so the steps run UR1 to UR24 / keep the outline's numbers | Renumbered; nothing is issued yet | Open |

## Scope

**In scope:**

- Every board in the hand-off rebuilt in Godot with the project's own scenes, theme and tokens,
  corrected by the review: the game's rules, values and text win (review §1, §2, §5, §6), and
  every state the review lists as missing is built.
- The foundations: the two themes and their tokens, Fira Sans, the redesign's icons, the `Motion`
  autoload, reduced motion, one focus ring, the input map, and the screen host.
- The kept features from review §4, each in the step named in [the feature table](#new-features).
- RF-081's intent description (the intents step) and BUG-099, the darkness drawn on an ally's
  map (the co-op battle step).
- `ui-style.md` rewritten for both styles; captures re-staged; the design docs brought up to date.

**Out of scope:**

- New intent markers (the skull, two actions, chasing) and the speed bonus: after the redesign
  (decision 11).
- AI changes (enemies ignoring defend tiles), new mechanics (a "bonus turn, acts again" turn) and
  the art pass: every sprite, portrait and event picture stays a placeholder.
- Effect and event wording, beyond drafts for refusals and reasons: the wording pass (TX2).
- Network protocol changes. `PROTOCOL_REVISION` stays 11
  (`bandit-bash/scripts/net/net_contract.gd:31`); a step that finds it needs one stops and
  reports.
- Localization (parked).

## Design Basis

Not covered by the vision: this is UI and input work. Two vision rules bound it, as the review
applies them: armies hold 4 at the start and up to 8 with enhancements (decision 1), and a
default weapon is not an item (decision 2). The design sources are the hand-off
(`docs/design/ui-redesign/`: `decisions.md`, `tokens.json`, `motion.md`, the boards and their
`source/boards/*.dc.html`), the review, `docs/design/ui-style.md`, `docs/design/ui-lift.md` and
`docs/design/save-system.md`.

## Legacy Behavior

Not a port: nothing comes from `Godot_FE/`.

## Approach

### Rules for every step

- **The board shows the look; the game sets the rules.** Each step builds its boards against the
  review: a Rule or Value point is built as the game has it, a Missing state is built in the
  board's own style, and a New feature only as [the feature table](#new-features) decides. Where
  this plan changes the game, it is a decision row.
- **Every element is its own `.tscn`,** with documented `@export`s, reachable by keyboard, mouse
  and pad from the start, hints for keyboard and Xbox drawn and captured (review §2, item 15).
- **Every army screen is built for 4 to 8 rows,** captured at 4 and at 8.
- **Default weapons** show greyed with the Default tag and can't be carried, swapped, stowed or
  scrapped.
- **No theme overrides** in scenes: the `tests/ui/theme` scene scan passes.
- **Captures:** 1280×720, 1920×1080 and 1280×800, 0 layout issues, keyboard and Xbox hints.

### The two styles

- **Out of battle** keeps `ui-style.md`'s tokens (the hand-off's `outOfBattle` colours are the
  same hexes), Alegreya Bold titles and Source Sans 3 body, the 14 floor, and drops the panel
  shadow for a panel colour, a 1-unit border or a dim layer (60% under pause, 85% under victory).
  A `BackgroundGlow` scene draws the radial glow (one `GradientTexture2D`, two stops) per
  `tokens.json`.
- **In battle** gets its own token set (`tokens.json` → `combat`): Fira Sans body with Alegreya
  titles, the ally blue and enemy orange, radii 8 / 6 / 4, a 12 floor (labels drawn at 11 go to
  12), the selected unit's 3-unit gold outline, the intent and objective colours, the four seat
  edges. `battle_theme.tres` carries it; `UiTokens` reads both sets. A battle overlay (pause,
  options, co-op panels) uses the battle style.
- **Contrast:** `tests/ui/theme/` measures every new text-on-fill pair, as it does today; any pair
  under 4.5:1 gets a text tint or a filled chip, as `danger_text` did.

### Bindings

☰ means Menu on Xbox and Options on PlayStation. Keyboard keys keep today's meaning unless a row
says otherwise.

**Battle**

| What | Keyboard | Pad (Xbox) | Where | Change, and the step |
|------|----------|------------|-------|----------------------|
| Cursor, focus | Arrows | D-pad, LS | everywhere | — |
| Accept | Enter, Space | A | everywhere | — |
| Back | Esc | B | a stage to step back from | Start leaves `ui_cancel` (UR4) |
| Pause menu | Esc, with nothing to step back from | ☰ tap | any stage | new `open_menu` (UR4) |
| End turn | T (asks while units can act); T held (no question) | ☰ held | idle, move | leaves Y (UR4) |
| Start battle | T; T held | ☰ held | the swap window | leaves Y (UR4) |
| Next / previous unit or target | E / Q | RB / LB | idle, targeting, detail | — |
| Find (the objective's marked enemy or tile, cycling) | G | Y | idle, move | new `find_objective` (UR15) |
| Forecast details (breakdown) | Tab | Y | the forecast | new `forecast_details` (UR18) |
| Next weapon | C | X | the forecast | — |
| Runes | V | X | idle, move | leaves R3 (UR4) |
| Unit detail | Ctrl | L3 | swap, idle, move, detail | now on the hint bar (UR14) |
| Danger zone | R | R3 | any stage | leaves View (UR4) |
| Event log | L | View | idle, move | leaves RS → (UR4) |
| Heirloom bar | H | RS ← | idle, move | hint reads "RS ←" (UR20) |
| Log scroll | PgUp / PgDn | RS ↑ / ↓ | while the log shows | — |
| Skip playback | X | LT | during playback | — |
| Ally maps (co-op) | M | LT | idle, no unit selected, no playback | leaves X; new `ally_maps` (UR4) |
| Fast forward | F held | RT held | during playback | — |
| Peek at the map | F held | RT held | the action menu | (UR17) |
| Intent description of the enemy under the cursor | I | RT press | idle, move | new `intent_info` (UR16) |
| Send units | Enter on Send | A on Send | the send panel | — (the board's Y Send is not built) |
| All controls | F1 | ☰, then Controls | any stage | new overlay (UR20) |

The battle stops reading one action per pad input: X, Y, LT and RT each carry two actions, read
by stage, as LB and RB already are. UR4 rewrites the controller's input block and
`LIVE_ACTIONS` around that.

**Out of battle**

| What | Keyboard | Pad (Xbox) | Where | Change, and the step |
|------|----------|------------|-------|----------------------|
| Focus, accept, back | Arrows, Enter, Esc | D-pad / LS, A, B | everywhere | — |
| Pause menu | Esc, with nothing to back out of | ☰ tap | run screens | new `open_menu` (UR4) |
| Start run | Enter on Start | ☰ tap, or A on Start | New Run | (UR6) |
| Apply | Enter on Apply | ☰ tap | Options, Combat options | (UR6, UR20) |
| Ready / Not ready | R | Y | co-op Ready toggles: Lobby, Loading, map vote, events, Treasure, Camp | new `ready_toggle` (UR7) |
| Team panel | Tab | X | co-op screens with a Team panel | new `team_panel` (UR8) |
| Compare | C | X | Armory, item pick | new `compare_item` (UR12) |
| Army | U | L3 | campaign map | new `open_army` (UR8) |
| Heirlooms | H | R3 | campaign map | new `open_heirlooms` (UR8) |
| Tabs, commander carousel | Q / E (A / D on the carousel) | LB / RB | army view, New Run, Lobby | reuses `target_prev` / `target_next`, which the carousel already reads |
| Stops on the campaign map | ← / → | D-pad ◀ ▶ | campaign map | — |

**☰ by screen**

| Screen | Tap | Hold |
|--------|-----|------|
| Save Select, Main menu, Lobby, Loading | nothing | — |
| New Run | Start run | — |
| Options (screen and panel), Combat options | Apply | — |
| Pause menu open | Resume | — |
| Run screens out of battle | Pause menu | — |
| Battle: player phase | Pause menu | End turn |
| Battle: swap window | Pause menu | Start battle |
| Battle: playback, enemy phase | Pause menu | — |

A tap acts on release; a hold acts once, when it reaches the hold length, with a fill on its
hint. Esc stays the keyboard's back-then-pause key, as today.

**Input map blocks that change:** `bandit-bash/project.godot` `[input]` (`ui_cancel`, `end_turn`,
`toggle_danger_zone`, `open_runes`, `event_log_focus`, and the new actions above, each added by
the step that first reads it); the input map blocks of `ui/battle/battle_controller.gd`,
`ui/common/pause_menu.gd`, `ui/battle/hud/control_hint_bar.gd`, `ui/battle/coop/coop_battle.gd`,
and every screen or panel script that gains an action.

### New features

Review §4, numbered as there.

| # | Feature | Keep or drop | Step | Save, protocol or data impact |
|---|---------|--------------|------|-------------------------------|
| 1 | A fuller save summary (commander, level, gold, army, heirlooms, where saved) | Keep | UR6 | Campaign `core` `summary`, schema 2 → 3; a save from before shows the floor alone until its next save |
| 2 | Loading: the destination and each player's commander | Keep | UR7 | None if a client's run mirror holds both; the build checks, and stops if it doesn't |
| 3 | SeatWait: a separate "Reconnecting…" per player | Drop: the host knows connected, dropped or removed, not a client's reconnect; rows keep "Waiting for ‹name› · m:ss" | — | — |
| 4 | Run bar: Army N / M, Convoy N / M, Co-op · N players | Keep | UR5 (the bar), UR8 (its first screen) | None: the data exists |
| 5 | "‹Player› declined your offer · Propose another" | Keep | UR11 | None: `SWAP_ENDED` carries the reason `declined` (`scripts/campaign/unit_swap.gd:27`) |
| 6 | Vote shares and percentages | Keep, non-voters marked "follows the host's vote" | UR8, UR9 | None: the tallies exist |
| 7 | A tabbed army view (Gear, Team, Swaps) | Keep | UR11 | Structural: the army view, Team panel and swap panel become tabs of one view |
| 8 | Outcome flavour text per event option | Keep the field; the 13 events' lines come in the wording pass, and until then the outcome shows the option's own text | UR9 | A new optional text `@export` on the event option definition |
| 9 | Compare on the reward pick, and X Compare in the Armory | Keep, reusing `ItemComparison` | UR12, UR13 | None |
| 10 | Greyed action-menu wedges with a reason | Keep; the reasons drafted for the wording pass | UR17 | None |
| 11 | Find | Keep | UR15 | None |
| 12 | An all-controls overlay; hold ☰ to end the turn | Keep both | UR20 (overlay), UR4 (hold) | None |
| 13 | Pinned heirloom tooltips | Drop: focus already keeps a tooltip open on keyboard and pad | — | — |
| 14 | A darkness damage preview on tokens, HP only | Keep | UR15 | None |
| 15 | A "Bonus turn · acts again" banner | Drop: no such mechanic; bonus turns are strikes inside one exchange | — | — |
| 16 | A banner when a teammate's units arrive | Keep | UR21 | None: from `UNIT_SENT` (`scripts/bus/combat_fact.gd:162`) |
| 17 | Saved battle settings: log filters, open the log at battle start, a playback mode | Keep | UR20 | `settings.json` schema 4 → 5 |
| 18 | The forecast's Details button; stepping through strikes | Keep Details (on Y); drop stepping | UR18 | None |
| 19 | Intent tooltips: the enemy's name, turn order, target rule; the order number on the chip; "Has Block N"; a pin; the "Could defeat" skull | Keep the name as the heading and the target rule as the last line; drop the chip's number (it stays on the line), "Has Block N" (Block shows on the token) and the pin (`intent_info` toggles); the skull comes after the redesign | UR16 | None |
| 20 | Objective marks in the Tile panel | Keep | UR15 | None |
| 21 | Reinforcement points: a "Turn N" chip, closed points drawn, "Closed by ‹unit›" | Keep the chip and closed points (closed state is already held: `scripts/map/reinforcements.gd:198`); drop "by ‹unit›" | UR15 | None; "by ‹unit›" would have changed the battle save |
| 22 | Separate leader and boss styles | Keep | UR15 | None |
| 23 | A starting enemy count for Rout's pips | Drop the pips; "Enemies left: N" stays | — | — |

### `open-questions.md` 7 to 16

| # | Settled as | Step |
|---|------------|------|
| 7 | Swapping weapons ends the unit's turn; the Sidearm's free swap is a weapon choice inside the forecast. Using an item is the unit's action. An item targets its user or an orthogonally adjacent ally, through a target pick like the forecast's. Charges show, with "no uses left"; a trinket in the Pouch offers no Use; keys and lockpicks are spent through Use on a door or chest | UR17 |
| 8 | Cancel stays in the ring (mouse players need it). Use covers doors (with a key or lockpick), levers, chests, houses, shelves, braziers and passages; debris and kegs are Demolish. A Staff wedge is added; after acting, a unit that can still move gets only Wait or a move | UR17 |
| 9 | With a unit selected, LT does nothing and its hint hides | UR4 |
| 10 | The skull, two-actions and chasing markers come after the redesign | — |
| 11 | An enemy's own friendly fire and the reason for its plan stay out | — |
| 12 | Enemies ignoring defend tiles is an AI question: proposed as a new entry for the rebalance pass, not built here | — |
| 13 | "Pick a unit" and "Pick a weapon" are their own scenes, built once and shared by events, rewards, the Camp and the starting heirloom | UR9 |
| 14 | A viewed map's units use their owner's seat colour | UR21 |
| 15 | No Block on Camp or Victory HP bars: Block exists only in battle | — |
| 16 | The speed bonus comes after the redesign | — |

### The screen host

- **What it is:** `ui/host/screen_host.tscn`, the tree's current scene whenever no battle runs. It
  holds RunBar, ScreenSlot, HintBar, FlyLayer and FocusRing, as `motion.md` lays out. Every screen
  but the battle is instanced into ScreenSlot: menus, lobby, loading, the run's screens and
  results. RunBar shows only for screens that ask for it, so each screen step moves its screen
  off its own `RunHeader` when it rebuilds it.
- **What stays a scene change:** the battle (`SceneRouter.Screen.GAMEPLAY`). It has its own
  chrome in the battle style and the heaviest load. Entering a battle changes the scene from the
  host to `gameplay.tscn`; leaving it changes back to the host, which instances the next screen.
- **The router's contract doesn't change.** `goto_screen()`, `goto_screen_for_everyone()`,
  `is_screen_ready()`, `current_screen`, `screen_changed`, the held route and the client's wait
  for its run keep their meaning. Inside, a host screen's `PackedScene` still loads on a thread
  (`_load_route()`), the old screen is still frozen while it loads, and NetRelay still hears the
  progress and the shown screen. Only the swap differs: the host instances the new screen, starts
  its enter and the old one's exit together (200 ms out, overlapping 200 ms in), and frees the
  old one when its exit ends. A host screen counts as entered, for `is_screen_ready()`, when
  it enters the slot and takes focus, at the start of its enter, never at its end: co-op never
  waits on motion. No message changes.
- **Pause** stays a per-screen `PauseMenu` for now; its look moves with UR8 and UR20.
- **Tests and captures** set `Motion.instant` (below), so a swap completes in one frame and every
  existing route, ready-gate and capture case runs as before. The host has its own cases for
  overlap, freezing, freeing and the ready timing, and a capture group shoots a transition
  mid-way with `Motion.instant` off.

### Motion

`scripts/autoload/motion.gd`, autoload `Motion` (decision 6):

| Member | What it does |
|--------|--------------|
| `enum Duration { INSTANT, PANEL, STAGE, SCREEN, REVEAL }`, `seconds(d)` | 100, 150, 250, 400 and 600 ms, from `tokens.json` |
| `enum Ease { ENTER, EXIT, MOVE, SETTLE }`, `apply_ease(tweener, e)` | The four eases in `motion.md` |
| `var speed: float` | 1 out of battle; in battle it follows the playback's fast forward while held |
| `var reduced: bool` | From `settings.json`; every move and scale becomes a 100 ms fade, numbers show their final value |
| `var instant: bool` | Tests and captures; every tween completes at once |
| `tween(node) -> Tween` | `node.create_tween()` with `set_speed_scale(speed)`, completing at once while `instant` |
| `skip(t)` | Ends a tween at its final values (`custom_step` far past its length) |
| `fade(...)`, `rise(...)`, `stagger(...)` | The helpers every step uses, so reduced motion is applied in one place |
| `signal reduced_changed(is_reduced)` | Apply in Options changes it at once |

- **Never block input.** A press during a transition skips it to its end state; accept or cancel
  during a sequence calls `skip()`.
- **Battle playback** keeps its own timings (`BattleView`); Motion reads the fast forward, it
  doesn't own it.
- **Reduced motion:** `settings.json` gains `reduced_motion: false`, schema 3 → 4, repaired like the
  other keys, local to the machine (never sent to the host). An Options row toggles it.
- **The focus ring** is its own scene, a panel with the 2-unit `accent` border that tweens to the
  focused control's rect on `gui_focus_changed`. UR3 builds it; the host places it out of battle,
  and UR14 places it in battle; the themes' focus style boxes clear where it is placed.

### Boards and revisions

The screen steps wait for the revised boards (question 23); the foundations don't. A step's
boards are the ones it rebuilds:

| Step | Boards |
|------|--------|
| UR6 | Main, SaveSelect, NewRun |
| UR7 | Lobby, Loading, SeatWait, Reconnecting |
| UR8 | CampaignMap, CoopVote, Pause |
| UR9 | Event, EventOutcome, EventRecruit, CoopEvent |
| UR10 | Treasure, TreasureOpen, Camp, StartingHeirloom |
| UR11 | Army, CoopSwaps |
| UR12 | Armory, Guildhall |
| UR13 | ItemPick, Victory |
| UR14 | HudScreen2, HudScreen2Deck |
| UR15 | MapScene7, MapUnits7, MapUnits7Detailed, MapUnits7Stripes, CObjectives, CSeize, CDefend, CSurvive, CBoss, CTileOverlays |
| UR16 | CIntents, CIntentIcons |
| UR17 | CActionMenu, CRadialMotion, CPouchSwap, CPouchUse |
| UR18 | CTarget, Panel11, PanelBreakdown11, P11A–D, B11A–D, Other11, O11Ward, O11Shove, O11Rune |
| UR19 | CUnitDetail, CUnitDetailBonus |
| UR20 | CHeirloomsKey, CBanners, CPause, CCombatOptions, WeaponTypes |
| UR21 | CCoopSwap, CCoopView, CCoopSend |
| UR22 | Motion, TransitionsPlay |

The HUD (UR14) needs the most from a revision: where the hovered or selected unit's panel lives,
the heirloom and curse bar and the Saved indicator, and the turn track's other states.

### Taking in a revised hand-off

Each revision from Claude Design is taken in by a short Lane F step:

1. Replace the changed files in `docs/design/ui-redesign/`, keeping `review-2026-12-03.md`.
2. Check each revised board against the review's points for it, and list in this plan, under the
   step that builds it, any point still open, so its build prompt carries it.
3. Mark the step's boards revised in [Boards and revisions](#boards-and-revisions), which frees
   the step.

### Order and lanes

At most four builds run at once. P24 uses at most three, leaving a lane for other work.

| Wave | Lane A (battle) | Lane C's slot (out of battle) | Lane B | Lane G |
|------|-----------------|-------------------------------|--------|--------|
| 1 | UR1 tokens and themes | UR3 Motion | — | UR2 icons and credits |
| 2 | UR4 bindings | — (the capture-fix step goes in Lane G) | UR5 screen host | the capture-fix step |
| 3 on | UR14 → UR15 → UR16 → UR17 → UR18 → UR19 → UR20 → UR21 | UR6 → UR7 → UR8 → UR9 → UR10 → UR11 → UR12 → UR13 → UR22 | back to its queue | back to its queue |
| last | — | — | — | UR23 recaptures; then UR24 docs (Lane F) |

Within a track the order is the list's; a step whose boards are late can be passed by the next
one if their files don't meet. Lane A's queued HUD work (the hint bar over a default, the Train
card's wording) folds into the step that rebuilds that screen.

## Save Impact

| Block | Key | Version | Step | Per player | Migration |
|-------|-----|---------|------|------------|-----------|
| Settings (`SettingsData`) | `core.reduced_motion` (bool, default false) | schema 3 → 4 | UR3 | No; local to the machine | Step 3 → 4 adds `false`; a bad value is repaired |
| Settings | `core.log_filters` (array of log kinds), `core.log_open_at_start` (bool), `core.playback_mode` (`normal`, `fast`, `skip`) | schema 4 → 5 | UR20 | No; local | Step 4 → 5 adds every log kind, `false`, `normal` |
| Campaign (`CampaignData`) | `core.summary` (commander id, level, gold, army count and size, heirloom ids, where saved) | schema 2 → 3 | UR6 | No (solo and the hosted campaign) | Step 2 → 3 adds an empty summary; Save Select shows the floor alone until the next save |

Nothing in the combat or profile blocks changes. The build of UR6 checks whether the campaign
schema is part of the co-op fingerprint; if it is, peers on either side of the change are refused
at the lobby, as for any version change.

## Work Breakdown

Effort follows the prompt kit's labels (low, medium, high). Paths are inside `bandit-bash/`.

### Foundations

**UR1: tokens and themes.** Lane A · high · 🟡 · depends on: question 13.
- Files: `ui/theme/game_theme.tres`, `ui/theme/battle_theme.tres`, `ui/theme/ui_tokens.gd`, a new
  `ui/common/background_glow.tscn`, `assets/fonts/` (Fira Sans and its OFL), `CREDITS.md`,
  `tests/ui/theme/`; docs: `docs/design/ui-style.md` rewritten in two parts with
  `ui-style-proposed-additions.md` merged.
- The combat token set, the battle font and 12 floor, no panel shadows, the glow component.
- Tests: contrast for every new pair; the scene scan allows 12 only under `ui/battle/`.
- Captures: none re-staged; every group runs with 0 layout issues.

**UR2: icons and credits.** Lane G · medium · 🟢 · depends on: nothing.
- Files: the redesign's SVGs under `assets/icons/` (intents, objects, signatures, songs, target
  rules, objective tiles) with import settings; glyph tables as resources, like
  `ui/battle/unit/modifier_glyphs.tres` (menu actions, log kinds, trait triggers);
  `CREDITS.md` and the licence files (the icon font's Apache 2.0 text, the OFL fonts, the
  third-party art); the placeholder list in RF-008 proposed in the report.
- Tests: every glyph table entry resolves; every shipped font and icon set has a licence file.

**UR3: Motion, reduced motion and the focus ring.** Lane C's slot · medium · 🟡 · depends on:
nothing.
- Files: `scripts/autoload/motion.gd` (new autoload, `project.godot` `[autoload]`),
  `scripts/save/settings_data.gd`, `ui/screens/options_panel.tscn` (a `setting_toggle.tscn` row),
  a new `ui/common/focus_ring.tscn`; docs: `save-system.md` (Settings).
- Tests: a new `tests/motion/` suite (durations, eases, speed, skip, reduced motion, instant);
  settings migration 3 → 4 and repair in `tests/save/`; the focus ring following focus.
- Captures: `501_solo_pause_options` (the new row).

**UR4: bindings.** Lane A · high · 🟡 · depends on: UR1 (lane order only).
- Files: `project.godot` `[input]`; `ui/battle/battle_controller.gd` (input block, stage reading,
  `LIVE_ACTIONS`), `ui/common/pause_menu.gd` (`open_menu`), `ui/battle/hud/control_hint_bar.gd`
  (the hold fill, "RS ←"), `ui/battle/coop/coop_battle.gd` (ally maps on LT), the turn bar's
  hold-to-end on ☰.
- ☰ off `ui_cancel`, pause on ☰ on every screen that has one, the hold, runes on X, the log on
  View, the danger zone on R3, ally maps on LT; the other new actions arrive with their steps.
- Tests: `tests/ui/input/` and the battle controller's cases for every changed stage; a case per
  shared button (X, Y, LT, RT) that each stage reads only its own action.
- Captures: `499_hint_bars`, `380_battle_pause`, `494_coop_pause_menu`.

**UR5: the screen host.** Lane B · high · 🟡 · depends on: UR3; question 13 (boot).
- Files: `scripts/autoload/scene_router.gd`, a new `ui/host/` (`screen_host.tscn`, `run_bar.tscn`,
  the hint bar placement, the fly layer), `ui/screens/boot.tscn`,
  `tools/captures/capture_group.gd` (its `goto()` through the host).
- Tests: host cases (overlap, freezing, freeing, ready timing, battle in and out); the net suites'
  route and ready-gate cases pass unchanged; the run screens' cases that read
  `get_tree().current_scene` move to the router.
- Captures: every out-of-battle group runs unchanged; a new mid-transition group.

### Out of battle (Lane C's slot)

**UR6: menus.** medium · 🔴 (campaign schema) · depends on: UR1, UR3, UR5; boards revised.
- Screens: Save Select (`ui/screens/save_select_screen.tscn`, `save_card.tscn`), Main
  (`main_menu.tscn`, the run card), New Run (`new_run_screen.tscn`, `ui/run_setup/`), Options
  (`options_screen.tscn`, `options_panel.tscn`, `volume_row.tscn`); the Start screen dropped
  (question 27).
- Feature 1 (`scripts/save/save_file_summary.gd`, `scripts/save/campaign_data.gd`,
  `SaveService.get_summary()`).
- Review §5: Main, SaveSelect, NewRun, Pause (its Options part).
- Captures: `100_boot_menus`, `150_commander_select`, `501_solo_pause_options`.

**UR7: co-op front screens.** medium · 🟡 · depends on: UR6.
- Screens: Lobby (`ui/screens/lobby_screen.tscn`, `friend_lobby_row.tscn`,
  `lobby_commander_chip.tscn`), Loading (`loading_gate.tscn`, `loading_overlay.tscn`), SeatWait
  and Reconnecting (`ui/net/seat_wait_overlay.tscn`), `ui/common/ready_toggle.tscn` and the team
  ready rows.
- Feature 2; `ready_toggle` (Y, R). Review §5: Lobby, Loading, SeatWait, Reconnecting.
- Captures: `150_commander_select`, `491_seat_wait`, `495_coop_ready_ui`.

**UR8: campaign map, vote and pause.** medium · 🟡 · depends on: UR5, UR4.
- Screens: `ui/campaign/campaign_map_screen.tscn`, `campaign_map_view.tscn`,
  `map_node_button.tscn`, `map_legend*.tscn`, `map_vote_badge.tscn`, `route_vote_status.tscn`, the
  host's RunBar (feature 4), `ui/common/pause_menu.tscn` in the out-of-battle style with its
  co-op variants, `node_placeholder_screen.tscn` (the quiet road).
- Features 4 and 6; `team_panel`, `open_army`, `open_heirlooms`. Review §5: CampaignMap,
  CoopVote, Pause.
- Captures: `250_campaign_map`, `490_coop_map`, `499_y_route_ready`, `494_coop_pause_menu`,
  `500_campaign_after_battle`.

**UR9: events.** high · 🟡 · depends on: UR8.
- Screens: `ui/campaign/events/` (every scene), `placement_panel.tscn`; new shared Pick a unit and
  Pick a weapon scenes.
- Feature 8 (the option definition's optional field), feature 6. Review §5: Event,
  EventOutcome, EventRecruit (4 and 8 rows), CoopEvent (2, 3 and 4 seats).
- Captures: `450_event_screen`, `455_event_replace`, `458_coop_events`, `459_event_hand_over`,
  `502_default_weapon` (its event picker).

**UR10: Treasure, Camp and the starting heirloom.** high · 🟡 · depends on: UR9 (the pickers).
- Screens: `treasure_screen.tscn`, `chest_view.tscn`, `camp_screen.tscn`, `camp_choice_card.tscn`,
  `camp_team_status.tscn`, `ingredient_panel.tscn`, `upgrade_preview_line.tscn`,
  `starting_heirloom_screen.tscn`, `starting_offer_view.tscn`, `heirloom_offer_card.tscn`.
- Review §5: Treasure, TreasureOpen, Camp, StartingHeirloom (refused cards, the steps after a
  pick, co-op).
- Captures: `220_starting_heirloom`, `460_treasure_and_camp`, `465_camp_train_stance`,
  `466_camp_train_preview`, `485_coop_screens`, `503_key_recruit_pick` (its Train shot).

**UR11: the army view and swaps.** high · 🟡 · depends on: UR10.
- Screens: `army_view.tscn` as a tabbed view (Gear, Team, Swaps), `unit_gear_row.tscn`,
  `convoy_panel.tscn`, `default_weapon_entry.tscn`, `team_panel.tscn`, `teammate_row.tscn`,
  `swap_panel.tscn`, `swap_picker.tscn`, `swap_row.tscn`, `swap_status.tscn`.
- Features 5 and 7. Review §5: Army (4 and 8 rows), CoopSwaps (every state, 2 and 4 players).
- Captures: `460_treasure_and_camp` (the army shots), `485_coop_screens`, `490_coop_map`,
  `502_default_weapon`.

**UR12: Armory and Guildhall.** high · 🟡 · depends on: UR11.
- Screens: `armory_screen.tscn`, `stock_view.tscn`, `stock_card.tscn`, `purchase_panel.tscn`,
  `item_comparison.tscn`, `guildhall_screen.tscn`, `guildhall_panel.tscn`,
  `guildhall_stock_view.tscn`, `hand_over_row.tscn`, `unit_choice_panel.tscn`.
- Feature 9 (Armory); `compare_item`. Review §5: Armory, Guildhall.
- Captures: `470_armory`, `475_armory_cards`, `480_guildhall`, `487_armory_compare_effects`,
  `488_shop_panel_keywords`, `502_default_weapon`.

**UR13: rewards.** high · 🟡 · depends on: UR12.
- Screens: `combat_results_screen.tscn`, `item_pick_panel.tscn`, `item_offer_card.tscn`,
  `item_usable_by.tscn`, `recruit_offer_card.tscn`, the victory sequence's scenes under
  `ui/battle/` and `ui/campaign/`.
- Feature 9 (the pick). Review §5: ItemPick, Victory (one pick, the key-combat variant, co-op,
  resumed, fallen, level-up).
- Captures: `400_victory`, `405_reward_cards`, `410_recap_heals`, `499_hint_bars`,
  `503_key_recruit_pick`.

### Battle (Lane A)

**UR14: the HUD frame and turn track.** high · 🟡 · depends on: UR1, UR4; boards revised.
- Files: `ui/battle/hud/` (`battle_hud.tscn`, `turn_bar.tscn`, `turn_counter.tscn`,
  `darkness_counter.tscn`, `control_hint_bar.tscn`), `ui/battle/unit/unit_panel.tscn`,
  `ui/battle/board/tile_info.tscn`, the focus ring placed in battle.
- One turn track for turns and the darkness, every state (before turn 1, no par, past par, hold
  maps, par 14). Review §6: HudScreen2.
- Captures: `300_battle_start`, `499_worst_case_hud`, `499_hint_bars`.

**UR15: map tokens and objectives.** high · 🟡 · depends on: UR14, UR2.
- Files: `ui/battle/unit/` (`unit_token.tscn`, `unit_info.tscn`, `hp_bar.tscn`, the marks),
  `ui/battle/objectives/` (every scene), `ui/battle/board/tile_info.tscn`.
- Features 11, 14, 20, 21, 22; `find_objective`. Review §6: MapScene7, MapUnits7*, CObjectives,
  CSeize, CDefend, CSurvive, CBoss, CTileOverlays.
- Captures: `310_battle_elite_board`, `315_battle_combat_feedback`, `336_battle_profile_marks`,
  `499_x_token_slots`, `499_unit_modifiers`, `499_keg_tiers`.

**UR16: intents.** medium · 🟡 · depends on: UR15.
- Files: `ui/battle/intents/` (`intent_display.tscn`, `intent_icon.tscn` loses its pixel art,
  `intent_line.tscn`, `intent_rule_tooltip.tscn`).
- RF-081: the description only while the mouse is over the icon, the tile still narrowing the
  lines; `intent_info` toggles it for the enemy under the cursor; the hint bar shows it. Feature 19
  as decided. Clouded Sight hides every chip, line and tooltip.
- Captures: `499_sapper_and_sticks`, `498_warcaller_song`, the intent hover shots.

**UR17: the action menu and the pouch.** high · 🟡 · depends on: UR14, UR4.
- Files: `ui/battle/menus/action_menu.tscn` replaced by a radial menu (new scenes for the ring and
  a wedge), `menu_row.tscn` where still used, the pouch's swap and use panels, the item target
  pick.
- Feature 10; the peek on RT; settlements 7 and 8; the menu's own motion (`motion.md`, In battle).
- Captures: `340_battle_attack`, `345_battle_object_attack`.

**UR18: targeting and the forecast.** high · 🟡 · depends on: UR17.
- Files: `ui/battle/forecast/` (every scene), `ui/battle/input/target_picker.tscn`,
  `target_mark.tscn`.
- Docked in the right column, 330 wide; Strike, Counter, Bonus turn; every forecast state in
  review §6; feature 18; `forecast_details`.
- Captures: `340_battle_attack`, `499_zzz_rework_forecast`, `499_keg_tiers`.

**UR19: unit detail.** medium · 🟢 · depends on: UR14.
- Files: `ui/battle/unit/unit_detail_panel.tscn` and its rows.
- Review §6: CUnitDetail (the Crit row, the enemy detail, Clouded Sight, Haunted),
  CUnitDetailBonus (three slots).
- Captures: `330_battle_details`, `335_battle_detail_keywords`, `499_stance_detail`,
  `499_zzzz_rule_keywords`.

**UR20: heirloom bar, key, banners, pause and options.** high · 🟡 (settings) · depends on:
UR14, UR3.
- Files: `ui/common/heirlooms/` (the bar with its curse half and counters), `ui/battle/key/`,
  `ui/battle/hud/phase_banner.tscn`, the battle's pause and Combat options (a route to audio
  kept), a new all-controls overlay.
- Features 12 (overlay) and 17. Review §6: CHeirloomsKey, CBanners, CPause, CCombatOptions,
  WeaponTypes ("Weapon profiles", "None").
- Captures: `320_battle_heirloom_bar`, `350_battle_event_log`, `380_battle_pause`,
  `497_hover_and_key_tags`.

**UR21: co-op battle.** high · 🟡 · depends on: UR14, UR15.
- Files: `ui/battle/coop/` (every scene), `ui/battle/menus/swap_window.tscn`.
- Feature 16; settlement 14; BUG-099; Send units only after your map is won. Review §6:
  CCoopSwap, CCoopView, CCoopSend.
- Captures: `489_coop_battle`, `492_coop_battle_screen`, `499_coop_*`.

### Finish

**UR22: the motion pass.** Lane C's slot · medium · 🟢 · depends on: UR13, UR20.
- Each screen step builds its own enter, exit and stagger through Motion; the radial menu and the
  banners build theirs. UR22 builds the rest of `motion.md`'s table: the map's floor reveal, the
  stop press and route dash, the event pick, the Armory's buy and refusal, the Camp Feast, the
  victory sequence, the reward deal, the co-op vote, route draw and swap offer.
- Tests: each sequence completes under `instant` and turns to fades under `reduced`.

**UR23: recaptures and the capture suite.** Lane G · medium · 🟢 · depends on: every step above;
the capture-fix step.
- Spread the capture numbers out, retire the shots of screens that are gone, add reduced-motion
  and 8-unit shots, and refresh the contact sheets.

**UR24: docs.** Lane F · low · 🟢 · depends on: UR23.
- `ui-lift.md`, `event-bus.md` if a fact's reader changed, the combat UI plan's notes, and the
  placeholder list in RF-008.

## Breaking Changes

Proposed; each lands in its step.

| Change | Kind | Current | Proposed | Status | Places to check | Risk |
|--------|------|---------|----------|--------|-----------------|------|
| `ui_cancel` loses Start | Input map | Esc, B, Start | Esc, B | Proposed (UR4) | every `ui_cancel` reader, hint bars | 🟡 |
| `end_turn`, `toggle_danger_zone`, `open_runes`, `event_log_focus` pad bindings | Input map | Y, View, R3, RS → | ☰ held, R3, X, View | Proposed (UR4) | battle controller, hint bar, co-op battle | 🟡 |
| New actions `open_menu`, `ally_maps`, `find_objective`, `forecast_details`, `intent_info`, `ready_toggle`, `team_panel`, `compare_item`, `open_army`, `open_heirlooms` | Input map | — | Added | Proposed (UR4, UR7, UR8, UR12, UR15, UR16, UR18) | `project.godot`, input blocks | 🟢 |
| `Motion` | Autoload | — | Added | Proposed (UR3) | `project.godot` | 🟡 |
| `SettingsData.SCHEMA_VERSION` | Save format | 3 | 4, then 5 | Proposed (UR3, UR20) | `save-system.md`, settings tests | 🟡 |
| `CampaignData.SCHEMA_VERSION` | Save format | 2 | 3 | Proposed (UR6) | `save-system.md`, summary tests, co-op fingerprint | 🔴 |
| Out-of-battle screens swapped by a host, not `change_scene` | Scene flow | scene change | host slot | Proposed (UR5) | router, captures, run screen tests | 🟡 |
| The Start screen | Scene flow | boot → Start → Save Select | boot → Save Select | Proposed (UR6) | router flow notes, capture 100 | 🟡 |
| `action_menu.tscn` | Scene | a list | a radial menu | Proposed (UR17) | battle controller, captures | 🟡 |
| `intent_icon.tscn` | Scene | pixel art | SVG icons | Proposed (UR16) | intent display | 🟢 |
| The event option definition | Data | — | an optional outcome text `@export` | Proposed (UR9) | events data, content tests | 🟢 |

## Verification

- Each step: its cases, a full run (`run_tests.sh`), and captures at all three sizes with 0
  layout issues, keyboard and Xbox hints shown.
- The net suites' route and ready-gate cases pass unchanged after UR5, with no protocol change.
- Settings and campaign migrations: a save from before each bump loads, repaired or migrated.
- After UR23: every board has a capture beside it, which the user compares.

## Rollback

Each step is its own merge into `dev` and reverts alone. UR5 keeps the router's API, so reverting
it puts every screen back on scene changes; the steps after it would need their screens'
`RunHeader` back, so UR5 is reverted only before UR6 lands. The settings and campaign bumps are
one-way for saves written after them: an older build refuses those files as newer.
