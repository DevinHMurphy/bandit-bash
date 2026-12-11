# Plan: The UI redesign

**Date:** December 3, 2026
**Status:** Approved (user, December 3, 2026; decisions 1–35 in
[P24-ui-redesign.md](decisions/P24-ui-redesign.md)). Foundations UR1 to UR3 issued first.
Revision 5 and its December 6 update taken in by URB3 (December 7, 2026): it adds UR14b, and its
questions are P24 rows 190 to 217.

Builds RF-083 ([rebalance-and-features.md](../design/rebalance-and-features.md)) from Claude
Design's hand-off in [docs/design/ui-redesign/](../design/ui-redesign/README.md), checked against
the game in [review-2026-12-03.md](../design/ui-redesign/review-2026-12-03.md) ("the review"
below). Answered questions are in [decisions/P24-ui-redesign.md](decisions/P24-ui-redesign.md):
rows 1 to 12 were settled by the user before this plan, rows 13 to 35 in review of its draft.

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

None. All 35 questions are answered; rows 13 to 35 are in the decisions file, and their
outcomes are folded into the sections below.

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
| Find (the objective's marked enemy or tile, cycling) | G | Y | idle, move; hidden where nothing is marked (Rout, Survive) | new `find_objective` (UR15) |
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

The screen steps wait for the revised boards; the foundations don't. A step's
boards are the ones it rebuilds:

| Step | Boards | Revised |
|------|--------|---------|
| UR6 | Main, SaveSelect, NewRun | [revision 1](../design/ui-redesign/revision-1.md); touched up in revisions 4 and [5](../design/ui-redesign/revision-5.md) |
| UR7 | Lobby, Loading, SeatWait, Reconnecting | [revision 2](../design/ui-redesign/revision-2.md); touched up in revisions 4 and 5 |
| UR8 | CampaignMap, CoopVote, Pause | [revision 3](../design/ui-redesign/revision-3.md); touched up in revisions 4 and 5 |
| UR9 | Event, EventOutcome, EventRecruit, CoopEvent | [revision 5](../design/ui-redesign/revision-5.md) (group 4) |
| UR10 | Treasure, TreasureOpen, Camp, StartingHeirloom | not yet (December 6 touched Camp's bars and run header) |
| UR11 | Army, CoopSwaps | not yet (December 6 touched the swap chips) |
| UR12 | Armory, Guildhall | [revision 6](../design/ui-redesign/revision-6.md) for the Armory's `WeaponCompare`, full size; the rest not yet (December 6 touched both; see their entries) |
| UR13 | ItemPick, RewardCard, RewardCards, Victory | revision 6 for ItemPick, `RewardCard` and `RewardCards` (the December 7 reward cards); Victory not yet |
| UR14 | HudScreen2, HudScreen2Deck | [revision 4](../design/ui-redesign/revision-4.md) |
| UR14b | BarsReference, HpBar, StanceBar, HudScreen2 and its states (TrackText, LogOpen, Runes, Selected, Hover, Tile, Hints, Hold, Coop, PastPar, SaveFailed, Deck), TurnTrack, HudHints, Objective, TerrainCard, TerrainCards, MapUnits7, MapUnits7Stripes, MapScene7, CTileOverlays (its hover row) | revision 5, December 6 update |
| UR15 | MapScene7, MapUnits7, MapUnits7Detailed, MapUnits7Stripes, CObjectives, CSeize, CDefend, CSurvive, CBoss, CTileOverlays | not redrawn: built from the original boards and the settled rules (user, December 5, 2026). Built; December 6's token changes are UR14b's |
| UR16 | CIntents, CIntentIcons | not yet: request 6 Part 3 redraws both to the build, and it isn't in revision 6's first hand-off |
| UR17 | CActionMenu6 and its states (Greyed, Reasons, Peek, Staff, After), CRadialMotion6, CPouchSwap6, CPouchSwap6Refused, CPouchUse6, CPouchUse6Target, CPouchUse6Spent, CPouchPassive6 | [revision 6](../design/ui-redesign/revision-6.md). CActionMenuRadial is superseded by CActionMenu6; the revision 5 boards stay for comparison |
| UR18 | CTarget, Panel11, PanelBreakdown11, P11A–E, B11A–D, Other11, O11Ward, O11Shove, O11Rune, ExchangeRow, ExchangeRows, WeaponCompare | December 6 update for the look; revision 6 for `WeaponCompare` and the December 7 target reticle and selected-unit frame; the review's points still open (see its entry) |
| UR19 | CUnitDetail6, CUnitDetail6Extended, CUnitDetail6Bonus, CUnitDetail6Enemy, CUnitDetail6Clouded, CUnitDetail6States | [revision 6](../design/ui-redesign/revision-6.md); `BarsReference6` for the bars' two new states |
| UR20 | CHeirloomsKey, CBanners, CPause, CCombatOptions, CCombatOptionsKeys, WeaponTypes, HeirloomBar | December 6 update for CCombatOptions, CCombatOptionsKeys and HeirloomBar; the rest not yet |
| UR21 | CCoopSwap, CCoopView, CCoopSend, CCoopSendSent, HudScreen2CoopAid, HudScreen2CoopView, HudScreen2CoopRaised | revision 5 (Part 4, the co-op bar) and the December 6 update for CCoopSendSent; the rest not yet |
| UR22 | Motion, TransitionsPlay | not yet |

A revised step also builds the state boards its revision file names; its entry under
[Work Breakdown](#work-breakdown) lists them with the points still open.

The HUD (UR14) needed the most from a revision: where the hovered or selected unit's panel lives,
the heirloom and curse bar and the Saved indicator, and the turn track's other states. Revision 4
places all of them. It also touched up boards of UR6, UR7 and UR8 with the answers to Claude
Design's questions; those entries list what changed.

Revision 5 redraws the events (UR9), the HUD as built and more out-of-battle touch-ups. Its
December 6 update, from the user's canvas comments, adds shared components (`HpBar`,
`StanceBar`, `ExchangeRow`, `TerrainCard`, `HeirloomBar`, `WeaponCompare`, the text-only
`TurnTrack`) and reworks the HUD and the map tokens, both already built. That rework is a step of
its own, UR14b, before UR16. The game's answers to the revision's questions are in
`ui-redesign/decisions.md`, "Settled from the game's code (revision 5)"; the calls are P24 rows
190 to 217.

Revision 6 (December 7 to 8) answers request 6's Parts 1 and 2: the action menu and the pouch
(UR17) and unit detail (UR19), as new boards with a `6` in their names on the canvas's Revision 6
tab, the revision 5 boards left unchanged beside them. It also brings the December 7 reward cards
(`RewardCard`, `RewardCards`, ItemPick; UR13), `WeaponCompare` in full (Armory, UR12) and compact
(CPouchSwap6), `BarsReference6` in place of `BarsReference`, and two canvas comments: the target
reticle and selected-unit frame (UR17 or UR18) and the rarity styling on Unit detail's gear cards
(UR19). The new tokens: `stance_over` doesn't come in (P24 202 keeps the built #99F2FF), the
Haunted purple is P24 365, `broken_chip` and `bar_track` are already built (P24 221, 222), and
`rarity` comes in with the first of UR13 and UR19 (P24 372). **Request 6's Parts 3 to 5 aren't in
it:** CIntents and CIntentIcons redrawn to the build, the points back on revision 5's questions and
the screens built since, and the door glyph and empty rune slot. `revision-6.md` says they follow
in its next update, so the next intake looks for them there. The game's answers to revision 6's
questions are in `ui-redesign/decisions.md`, "Settled from the game's code (revision 6)"; our notes
on its boards are `open-questions.md` 117 to 133; the calls are P24 rows 360 to 372.

**Not to build** (the canvas's Ideation page; source kept, no pictures): `HudScreen2Track`
(squares), `HudScreen2TrackDots`, `HudScreen2Combined`, `CTurnObjective` and `TurnObjective`
(P24 212), and `MapUnits7Detailed` (tabled). UR15 built none of them as a scene. It took
MapUnits7Detailed as the reference for the token's badge column (P24 184), which P24 198 now
reconsiders. Our `png/combat/HudScreen2Track.png` and `MapUnits7Detailed.png` are kept as records
of what UR14 and UR15 were built from.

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
| 3 on | UR14 → UR15 → UR14b → UR16 → UR17 → UR18 → UR19 → UR20 → UR21 | UR6 → UR7 → UR8 → UR9 → UR10 → UR11 → UR12 → UR13 → UR22 | back to its queue | back to its queue |
| last | — | — | — | UR23 recaptures; then UR24 docs (Lane F) |

Within a track the order is the list's; a step whose boards are late can be passed by the next
one if their files don't meet. Lane A's queued HUD work (the hint bar over a default, the Train
card's wording) folds into the step that rebuilds that screen.

## Save Impact

| Block | Key | Version | Step | Per player | Migration |
|-------|-----|---------|------|------------|-----------|
| Settings (`SettingsData`) | `core.reduced_motion` (bool, default false) | schema 3 → 4 | UR3 | No; local to the machine | Step 3 → 4 adds `false`; a bad value is repaired |
| Settings | `core.log_filters` (array of log kinds), `core.log_open_at_start` (bool), `core.playback_mode` (`normal`, `fast`, `skip`) | schema 4 → 5 | UR20 | No; local | Step 4 → 5 adds every log kind, `false`, `normal` |
| Settings (proposed, P24 208 and 209) | `core.tile_hints` (bool, default true), `core.detail_level` (`short`, `extended`) | in the same 4 → 5 | UR20 | No; local | Step 4 → 5 adds `true`, `short` |
| Settings (P24 210) | `core.key_bindings` (`{"keyboard": {action: id}, "controller": {action: id}}`) | schema 5 → 6 | UR25 | No; local | Step 5 → 6 adds both families empty |
| Campaign (`CampaignData`) | `core.summary` (commander id, level, gold, army count and size, heirloom ids, where saved) | schema 2 → 3 | UR6 | No (solo and the hosted campaign) | Step 2 → 3 adds an empty summary; Save Select shows the floor alone until the next save |

Nothing in the combat or profile blocks changes. The build of UR6 checks whether the campaign
schema is part of the co-op fingerprint; if it is, peers on either side of the change are refused
at the lobby, as for any version change.

## Work Breakdown

Effort follows the prompt kit's labels (low, medium, high). Paths are inside `bandit-bash/`.

### Foundations

**UR1: tokens and themes.** Lane A · high · 🟡 · depends on: nothing.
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

**UR5: the screen host.** Lane B · high · 🟡 · depends on: UR3.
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
  (`options_screen.tscn`, `options_panel.tscn`, `volume_row.tscn`); the Start screen dropped.
- The launch path: `ui/screens/boot.gd` opens the last chosen save file
  (`SaveService.get_last_selected()`, then `open_save_file()`) and goes to the Main menu; with no
  save file to open, or one that fails to open, it goes to Save Select. Main's Change save opens
  Save Select, whose B returns to Main while a save file is open and asks to quit when none is.
  Quit to desktop on Main and on Save Select. `SceneRouter.Screen.START` keeps its value, routed
  to the Main menu. Docs: `save-system.md`, Layout (a save file is chosen at boot from the last one
  opened, on Save Select only when none can be).
- Feature 1 (`scripts/save/save_file_summary.gd`, `scripts/save/campaign_data.gd`,
  `SaveService.get_summary()`).
- Review §5: Main, SaveSelect, NewRun, Pause (its Options part).
- Captures: `100_boot_menus`, `150_commander_select`, `501_solo_pause_options`.
- Boards: [revision 1](../design/ui-redesign/revision-1.md). State boards: MainNoRun, MainCoop,
  MainLoadError, MainAbandon, SaveSelectFirst, SaveSelectDelete, SaveSelectErrors,
  SaveSelectQuit, NewRunError. The game's strings for their dialogs and errors are in
  `ui-redesign/decisions.md`, "Settled from the game's code".
- Scope from the boards: Save Select's Quit question is a new dialog (the game has none). Main's
  hosted-campaign card lists each player's commander if P24 question 89 keeps it.
- Points still open:
  - Main: the game's capitals, "Continue Run", "Abandon Run", "New Run"
    (`ui/screens/main_menu.tscn:57-68`). B on Main is P24 question 86.
  - MainAbandon: the game's title and text ("Abandon Run"; "Abandon this run? It counts as a loss
    and can't be undone."). Its buttons are question 87.
  - MainLoadError: the reason is the engine's ("End of file"). Whether Continue greys is
    question 88.
  - MainCoop, SaveSelect: "last played Dec 2"; the game writes date and time
    (`ui/screens/save_select_screen.gd:119-122`). The build asks which.
  - SaveSelect: the title is "Select a Save" (`ui/screens/save_select_screen.tscn:39`). A save
    holding both a solo run and a hosted campaign has no board; its card lists both, as the game's
    does. At 1280×800 the Delete buttons sit at different heights; align them.
  - SaveSelectDelete: the title is "Delete Save", not the question again. Its buttons, and
    SaveSelectQuit's wording, are question 87.
  - SaveSelectErrors, NewRunError: the reasons are the engine's ("File already in use",
    "Can't write file").
  - NewRun: the title is "New Run" (`ui/screens/new_run_screen.tscn:33`).
- Revision 4 touched up these boards
  ([revision 4](../design/ui-redesign/revision-4.md), Part 2):
  - Main, MainNoRun, MainCoop, MainLoadError: the bar shows "B Change save" (Esc). The game's
    label is "Back" (`ui/battle/hud/control_hint_bar.gd:221`). Request 4 left the name to the
    board, so build it as drawn, as a label in the screen's hint bar.
  - MainAbandon: titled "Abandon Run". Its line is still the board's; build the game's
    (`ui-redesign/decisions.md`, 5).
  - MainLoadError: Continue stays pressable and focused (P24 question 88).
  - SaveSelect: the hosted card lists names and commanders in place of its sprite strip (P24
    question 89). Save 2's restored-copy note sits under its Delete, so both Deletes line up.
  - SaveSelectDelete: titled "Delete Save".
- Revision 5 touched up these boards ([revision 5](../design/ui-redesign/revision-5.md), Part 4,
  out of battle). Built; what changes:
  - Main and its states, SaveSelect and its states, Pause's "Display" heading, Quit at once: as
    built. Nothing changes.
  - MainAbandonCoop (new): drawn titled "Abandon Multiplayer Campaign"; the game's title is
    "Abandon Run" (`ui/screens/main_menu.gd:190-197`). Build stays.
  - December 6: the Main run card drops its heirlooms line (`ui/screens/run_card.gd:49, 59`,
    `run_card.tscn:90`; P24 216). A small follow-up, Lane C's slot; the save summary keeps its
    heirloom ids.
- UR6c (December 7, 2026; P24 251 (a)): the menus' remaining gap to the boards. Built as drawn:
  - Main: the title 64 in Alegreya 800 in `text`, its line as tall as the type
    (`DisplayTitleLabel`); the column top-aligned at 96 and the cards 128 down, 440 wide, 96 from
    the right, on a 720-unit frame centred on taller screens (as `png/deck-1280x800/` draws
    them); the run card's tiles as `bg` wells (`StatWellPanel`) and its army in 44-unit wells
    (`SpriteWellPanel`).
  - Save Select: the title 40 in Alegreya 800 in `text` (`ScreenTitleLabel`); the cards a 960-unit
    row at 150; the unreadable card's `danger_text` "!" and the too-new card's `accent` "⇡", 28
    units (`DangerGlyphLabel`, `AccentGlyphLabel`).
  - The dialogs: the title 24 in `text` (`DialogTitleLabel`, MenuConfirm's too, so the pause
    menu's Save & Quit and Forfeit questions take it, as `PauseForfeitAsk` draws), 24 padding
    (`DialogPanel`), 400, 480 and 520 wide (`MenuDialog.NARROW_WIDTH`, `WIDTH`, `WIDE_WIDTH`).
  - On the same elements, as drawn: the cards' 20 padding at radius 6 (`MenuCardPanel`), the run
    card's 24 gold title, its commander 18 in `text` (`CardNameLabel`) in a 64-unit bordered well
    (`PortraitWellPanel`), the hosted card's body line and 40-unit rows, the save cards' titles 24
    in Alegreya 800 (`CardTitleLabel`), the unopenable cards' title top left, Save Select's title
    at 44 and Quit at 596, both version lines where drawn, the dialogs' 16-unit gaps.
  - Each new type is mirrored at the end of `battle_theme.tres` on its existing styles (P24 252
    (d)); the new title types are on `combat_theme_cases.gd`'s Alegreya list.
  - Points still open: P24 270 (a run beside a hosted campaign at 1280×720: the cards rise and
    the version line hides), 271 (the quit question as a title alone), 272 ("⇡" from the system
    font), 273 (smaller gaps left on these screens), 274 (the run card's stat values, in
    `StatTile`).
- UR6d (December 7, 2026; P24 273 and 274 (a)): the menus' last gaps and `StatTile`. Built as
  drawn:
  - Save Select: the card's own button at radius 6 in every state (`MenuCardButton`; Delete, New
    and Quit stay at 4, P24 344); the empty card a borderless panel (`EmptyCardPanel`) in a dashed
    `border` edge, its "Empty" 18 in `text_muted` (`EmptyCardLabel`).
  - `DashedBorder` (`ui/common/dashed_border.tscn`): a reusable dashed outline round its parent's
    whole rect, in a container too; its token colour, dash (3), gap (2), width (1) and radius (6)
    are exports, the corners solid arcs (P24 343).
  - Main: the error line a danger-edged alert (`MenuAlert`, `ui/screens/menu_alert.tscn`;
    `AlertPanel`, a 3-unit `danger` edge on `danger` at 12%, P24 342; a `danger_text` "!"); the
    eyebrow spaced and muted (`MutedEyebrowLabel`, on the eyebrow's 2-unit spaced font, P24 341).
  - `StatTile` as each board draws it (P24 340): New Run's values 24 bold in `text`
    (`StatValueLabel`) on the bordered panel; Main's 28, Gold's in the accent
    (`BigNumberAccentLabel`), each suffix 16 in `text_muted` (`StatSuffixLabel`), on `bg` wells.
  - Each new type is mirrored at the end of `battle_theme.tres` on existing styles and fonts (P24
    252 (d)). Captures: `499_zzzzzzzzz_menu_gaps`.
  - Points still open: P24 344 (which buttons are at radius 6), 345 (the focus ring's radius on a
    radius-6 card). The boards' other dashed edges (the lobby's open seats, empty item and rune
    slots, the recruit's "?" slots) are their own screens' steps.
- UR6e (December 8, 2026; BUG-109, P24 345 (a)): the focus ring and New Run's last gaps. Built:
  - BUG-109: `FocusRing` loses a target freed while focused (`is_instance_valid`, never a null
    test), so no ring is left over no control, in or out of battle.
  - The ring takes the focused control's own corners: each corner of its first flat `focus`,
    `normal` or `panel` box (radius-6 save cards get radius-6 rings; the battle's rows and cards
    their panels'), else its `corner_radius` (P24 490). A focused control can name the control
    outlined in its place (`FocusRing.OUTLINE_METHOD`); the commander carousel names its selected
    card, so the gold frame round the carousel is gone, in the lobby's picker too (P24 491).
  - New Run: the title 28 in Alegreya 800 in `text` (`PageTitleLabel`), the line beside it 16 in
    `text_muted` (`PageSubtitleLabel`); Start run gold-filled
    (`AccentFillButton`, 52 tall; the lobby's Choose too; P24 492, 497). Each new type is
    mirrored at the end of `battle_theme.tres` on existing styles and fonts.
  - Capture `499_y_route_ready`'s drawn moment shows the host Ready. Captures:
    `499_zzzzzzzzzz_focus_ring`.
  - Points still open: New Run's hero column and glow (P24 493), weapon row and starting army
    (494), the carousel's round arrows and card size (495) and the error line as `MenuAlert` (496),
    each needing a shared scene or a new token.
- UR6f (December 9, 2026; P24 493 to 497): New Run's board elements and the lobby's commander
  title. Built:
  - The hero column in `CommanderDetail` (P24 493): the portrait 240 wide (the fallback sprite
    ×7.5), the name 40 in Alegreya 800 in `text` (`ScreenTitleLabel`), the faction line 14 in
    capitals, spaced, in the accent (`EyebrowLabel`), over the commander glow: `BackgroundGlow`'s
    new `COMMANDER` preset, the accent at 13%, 520 by 620, its left edge at the window's (P24 605).
  - The weapon row and army (P24 494): `CommanderWeaponRow`
    (`ui/run_setup/commander_weapon_row.tscn`), the icon in a 44-unit well, the name 16 semibold
    over its muted line, "Default" a chip at the right (its word in `text`, P24 607), the row at
    75% on the new `panel_sunken` token (#1c2026); "Starting army" 16 in Alegreya in
    `text_muted`; the army in 120 by 96 `bg` wells. The header moved from 24 to 32 on
    New Run and the lobby's picker: the Iron Viper needs 611 of the column's 632.
  - The carousel (P24 495): round arrows 40 across, "‹" and "›" (`RoundButton`); cards 64 tall with
    52-unit sprites; the selected card on `panel_raised` with no border (`CarouselCardButton`), the
    focus ring still on the focused card.
  - The error line (P24 496): `MenuAlert` in the picker in place of the `HudWarning` label, pinned
    24 above the buttons at their right edge, out of the layout, its line held to 520
    (`MenuAlert.max_line_width`).
  - The lobby's commander title `PageTitleLabel`, its line `PageSubtitleLabel` (P24 497); the
    lobby's own glow gives way to the detail's.
  - New types (`BodySemiboldLabel`, `CarouselCardButton`, `IconWellPanel`, `ChipLabel`,
    `MutedHeaderLabel`, `RoundButton`, `SunkenRowPanel`, `UnitWellPanel`) sorted into
    `game_theme.tres`, mirrored in `battle_theme.tres`'s UR6f block (P24 252 (d)). Captures:
    `150_commander_select` (the lobby's picker alone), `499_zzzzzzzzzz_focus_ring` (the error
    line wrapped at 520).
  - Points still open: P24 600 to 607 (built as recommended; 607 draws the "Default" chip's word
    in `text`, as the board's muted reads 4.28:1 at 75%), 608 (the board's column widths and
    spacing, unbuilt).

**UR7: co-op front screens.** medium · 🟡 · depends on: UR6.
- Screens: Lobby (`ui/screens/lobby_screen.tscn`, `friend_lobby_row.tscn`,
  `lobby_commander_chip.tscn`), Loading (`loading_gate.tscn`, `loading_overlay.tscn`), SeatWait
  and Reconnecting (`ui/net/seat_wait_overlay.tscn`), `ui/common/ready_toggle.tscn` and the team
  ready rows.
- Feature 2; `ready_toggle` (Y, R). Review §5: Lobby, Loading, SeatWait, Reconnecting.
- Captures: `150_commander_select`, `491_seat_wait`, `495_coop_ready_ui`.
- Boards: [revision 2](../design/ui-redesign/revision-2.md). State boards: LobbyStart,
  LobbyStartResume, LobbyNoSteam, LobbyJoinError, LobbyClient, LobbyResume, LobbyCommander,
  LobbyCommanderShared, LobbyClosed, LoadingReady, LoadingSolo, SeatWaitClient, SeatWaitError,
  SeatWaitBattle.
- Scope from the boards:
  - The lobby's commander picker is the New Run commander screen opened over the lobby. It is
    already the same `CommanderPicker` scene (`ui/screens/lobby_screen.tscn:168`), restyled by
    UR6; only its title, the line under it and "Choose" differ. UR7 adds each chooser's seat pip
    and name on the carousel cards ("You" for your pick, "N players" for two or more) and the
    "Also chosen by …" chip under the portrait; a chosen commander is never blocked. Files:
    `ui/run_setup/commander_card.tscn`, `commander_carousel.tscn`, `commander_picker.tscn`. Data:
    `SteamNetwork.member_commander()` per member; no network change.
  - The lobby lists open seats ("Seat 3 · Open · share the code or invite a friend") up to its
    size.
  - The waiting overlay draws in the battle style over the battle (SeatWaitBattle) and in the
    out-of-battle style elsewhere.
- Points still open:
  - Lobby, LobbyClient, LobbyResume: the game's capitals, "Player 1's Lobby", "Invite Friends",
    "Start Campaign", "Leave Lobby". The status lines are the game's: "Waiting for everyone to
    press Ready.", "Everyone is ready.", and in a resume lobby "Waiting for every player of the
    campaign to join." (`ui/screens/lobby_screen.gd:378, 487-493`). The resume lobby's title
    stays "Player 1's Lobby".
  - LobbyStart: the title is "Lobby", the line "Host a lobby, or join one with a lobby code or
    from a friend's game.", the code field "Lobby code" (`ui/screens/lobby_screen.gd:381, 486`).
  - LobbyStartResume is wrong as drawn. A resume lobby shows Host Resume Lobby alone, with no Host
    Lobby, code field or Friends' games. From Multiplayer, a save that hosts a campaign greys Host
    Lobby with its blocker line. Build both states (`decisions.md`, question 11).
  - LobbyNoSteam: Host Lobby and Join are greyed; the line is "Steam is not available. Open
    Steam, then restart the game."
  - LobbyJoinError: the game's lines (`decisions.md`, question 12).
  - LobbyClosed: P24 question 92. The line is "The host closed the lobby."
  - Lobby: Ready is a switch on the board; P24 question 90.
  - Loading: the title is "Loading" (`ui/screens/loading_gate.tscn:36`). "Loading 72%" is P24
    question 91. The line under Ready is new text, question 94.
  - SeatWait, SeatWaitError: the game's error lines (`decisions.md`, question 16). The host's
    Remove note is question 94. Focus starts on Save & Quit (a client's Leave Match), never on
    Remove (`ui/net/seat_wait_overlay.gd:106-108, 120-126`). ☰ and Esc still open the pause menu
    over it (`seat_wait_overlay.gd:17-18`), which its hint bar doesn't show; the build asks
    whether to add ☰ Pause.
  - SeatWaitBattle is redrawn over the revised co-op HUD
    ([revision 4](../design/ui-redesign/revision-4.md)). It is in the battle style all the way
    down, with its own Paused hint bars (✥ Move, A Select) and no Remove note. Build the overlay
    to it; the HUD behind is UR14's. Focus is drawn on Remove Player 2: build the game's, as for
    SeatWait above.
- Revision 4 touched up these boards
  ([revision 4](../design/ui-redesign/revision-4.md), Part 2):
  - Lobby, LobbyClient, LobbyResume: the switch is gone. The Ready button reads "Ready", or "Not
    ready" while you are Ready (P24 question 90).
  - LobbyClosed: redrawn as Host and Join with the status line (P24 question 92). It carries
    LobbyStart's text, so LobbyStart's point above applies to it too.
  - SeatWait, SeatWaitError, SeatWaitBattle: the Remove note is gone (P24 question 94).
- Revision 5 touched up these boards ([revision 5](../design/ui-redesign/revision-5.md), Part 4).
  Built; what changes: nothing. LobbyStart, LobbyClosed, LobbyJoinError, LobbyNoSteam,
  LobbyStartResume, LobbyStartHosts (new), Lobby, LobbyResume and SeatWait's focus, Pause hint
  and error lines now draw what UR7 built (P24 160 to 171). "Lobby code" is the join field's
  placeholder, as built (`ui/screens/lobby_screen.tscn:107-112`).

**UR8: campaign map, vote and pause.** medium · 🟡 · depends on: UR5, UR4.
- Screens: `ui/campaign/campaign_map_screen.tscn`, `campaign_map_view.tscn`,
  `map_node_button.tscn`, `map_legend*.tscn`, `map_vote_badge.tscn`, `route_vote_status.tscn`, the
  host's RunBar (feature 4), `ui/common/pause_menu.tscn` in the out-of-battle style with its
  co-op variants, `node_placeholder_screen.tscn` (the quiet road).
- Features 4 and 6; `team_panel`, `open_army`, `open_heirlooms`. Review §5: CampaignMap,
  CoopVote, Pause.
- Captures: `250_campaign_map`, `490_coop_map`, `499_y_route_ready`, `494_coop_pause_menu`,
  `500_campaign_after_battle`.
- Boards: [revision 3](../design/ui-redesign/revision-3.md). State boards: CampaignMapQuiet,
  CoopVoteHost, CoopVoteResult, CoopVoteTeam, PauseCoopHost, PauseCoopClient, PauseForfeit,
  PauseForfeitError, PauseNoRun, PauseSaveError.
- Scope from the boards: the quiet road (P24 question 93 decides whether it stays its own
  screen); the vote's states (the host not voted, the draw, the Team panel over the map); the
  co-op Menu for host and client, Forfeit, no run and a failed save. The swap offer drawn on
  CoopVote is UR11's; UR8 keeps today's swap panel.
- Points still open:
  - The run bar, every board: the convoy reads N / the seat's max army size, so "Convoy 3 / 4"
    beside "Army 4 / 4" (`scripts/campaign/item_placement.gd:252-256`). The heirloom row shows
    curses after a divider (review §2, item 16).
  - CampaignMap: the example map still has Key combats on floors 7 and 11, which the generator
    never rolls (`scripts/campaign/campaign_map_generator.gd:231-236`); the game draws its own
    map, so only captures compare. The stop descriptions are new text, P24 question 94. The
    tooltip is the game's "Armory · floor 8" (`ui/campaign/campaign_map_view.gd:165-166`).
  - CampaignMapQuiet: the title is "Unknown" (`decisions.md`, question 20). Co-op (the Ready
    toggle, Team, each seat's Ready row) has no board. Its form is P24 question 93.
  - CoopVote, CoopVoteHost: a seat's line shows its vote alone, with no "Voted" or "Not ready"
    chip (`decisions.md`, question 21). The game's heading is "Team vote"
    (`ui/campaign/route_vote_status.gd:89`); the board's heading and line are question 94. A
    non-voter counts toward the host's stop only once the host has voted, as drawn (1 of 2
    before, 3 of 4 after). The Ready switch is P24 question 90.
  - CoopVoteResult: the line under the heading becomes "3 of 4 votes were for it. Moving on." and
    the "4 of 4 Ready · weighted draw" line goes. Player 4's line reads "Floor 8 · Armory
    (followed the host)" (`ui/campaign/route_vote_status.gd:116-129`).
  - CoopVoteTeam: P24 question 95.
  - Pause: the Options line is the game's "Volume changes are heard at once; Apply keeps them."
    (`ui/screens/options_panel.gd:47`), and the toggles' lines are the game's
    (`ui/screens/options_panel.tscn:34-47`). The Reduced motion row (UR3) is missing from the
    board. "progress saves at each stop" is question 94.
  - PauseCoopHost, PauseCoopClient: the game's question text (`decisions.md`, question 23). "The
    game keeps running while this menu is open." is question 94.
  - PauseForfeit, PauseForfeitError: the game's question, with Stay and Forfeit. Once confirmed,
    the dialog closes. "Forfeiting..." (Forfeit greyed) and "Couldn't forfeit: ‹reason›." show
    on the menu's status line. No "the host did not answer" reason exists
    (`ui/common/pause_menu.gd:493-530`).
  - PauseSaveError: "Couldn't save (Can't write file). The game was not closed." solo; the host
    after its question: "… The match goes on."
  - PauseNoRun: a menu with no run never opens over the campaign map. "No run in progress." is
    question 94.
- Revision 4 touched up these boards
  ([revision 4](../design/ui-redesign/revision-4.md), Part 2):
  - Every board with the run bar reads "Convoy 3 / 4". The example map has no Key combat on floors
    7 and 11.
  - CampaignMapQuiet is laid out as its own screen (P24 question 93), but its header reads "Quiet
    road" and its title "A quiet road". The game's is "Unknown" in both
    (`ui-redesign/decisions.md`, 20).
  - CoopVote and its states use the plain Ready button (P24 question 90).
  - CoopVoteTeam lists teammates with their sprites (P24 question 95), but each note shows the
    vote and Ready state. Build the game's note: "Voted for Floor 9 · Unknown." or "Hasn't
    voted.", then any swap sentences (`ui-redesign/decisions.md`, 39).
  - PauseNoRun is drawn over Main, which has no pause menu. The no-run menu shows only on a run
    screen opened with no campaign loaded (`ui/common/pause_menu.gd:215-218`); only the
    background is wrong.
- Revision 5 touched up these boards ([revision 5](../design/ui-redesign/revision-5.md), Part 4).
  Built; what changes:
  - CampaignMapQuiet, CoopVote, CoopVoteHost, CoopVoteResult, CoopVoteTeam, PauseCoopHost,
    PauseForfeitAsk (new), PauseForfeit, PauseForfeitError, PauseNoRun: as built.
  - CampaignMapQuietCoop (new): the Ready button, Team and each seat's Ready row, as built with
    TeamReadyStatus (P24 154).
  - CoopVoteSameType (new): a cue for stops of one type. Not built: the rows read "Floor N ·
    ‹type›" (`ui/campaign/route_vote_status.gd:276-281`). P24 215 decides the cue; a small
    follow-up, Lane C's slot.
  - December 6: one `HeirloomBar` in every run header, with its key chip ("R3"). The run bar
    already holds the bar (`ui/host/run_bar.tscn:40`); the chip comes with UR20's component. The
    redrawn Key combat icon changes nothing built: the map draws letters until stops have icons
    (`ui/campaign/campaign_map_view.gd:61-74`).

**UR9: events.** high · 🟡 · depends on: UR8.
- Screens: `ui/campaign/events/` (every scene), `placement_panel.tscn`; new shared Pick a unit and
  Pick a weapon scenes.
- Feature 8 (the option definition's optional field), feature 6. Review §5: Event,
  EventOutcome, EventRecruit (4 and 8 rows), CoopEvent (2, 3 and 4 seats).
- Captures: `450_event_screen`, `455_event_replace`, `458_coop_events`, `459_event_hand_over`,
  `502_default_weapon` (its event picker).
- Boards: [revision 5](../design/ui-redesign/revision-5.md), group 4. State boards: EventLocked,
  EventPickUnit, EventPickWeapon, EventPlace, EventRuneDiscard, EventOutcomeSolo,
  EventOutcomeLines, EventOutcomeRecruit, EventOutcomeFight, EventRecruit8, EventRecruitHandover,
  EventRecruitRevive, CoopEventDrawn, CoopEventTeam, CoopEventRefusal, CoopEvent4. The game's
  answers to its questions (56 to 65) are in `ui-redesign/decisions.md`, "Settled from the game's
  code (revision 5)".
- Every review point for the four boards is drawn (review §5, Event to CoopEvent). The run header
  uses the shared `HeirloomBar` (its "R3" chip is UR20's).
- Points still open:
  - Text: the game's strings stand (`decisions.md`, 56, 57): the full Dark Goblet body, "Pour It
    Away"'s "Gain the Cleansed Goblet.", "Hire the Best" (no "Hire a Veteran"), no Wayside Shrine
    or Forgotten Chapel. The steps ask "‹Option›: which unit?", "‹Option›: which weapon?",
    "‹Option›: which fallen unit returns?" and "Where does it go?"; the boards' "Pick a unit",
    "Pick a weapon" and "Choose where it goes" tags are drafts (P24 217).
  - EventPlace: a full Pouch isn't greyed; build the game's replace step ("What happens to
    ‹item›?", convoy or scrap) (`decisions.md`, 61).
  - EventRuneDiscard: no "Keep my runes"; Back is the way out (`decisions.md`, 62).
  - EventPickWeapon: the default can be infused, and is then a real item; drop "They still can't
    be moved" (`decisions.md`, 60).
  - EventRecruitHandover: the default leaves with the unit, as drawn; Best fit is the game's rule
    (`decisions.md`, 63). Capture it with an axe on the Fighter, not the Ash Spear. Best fit's key
    is P24 214.
  - EventRecruitRevive: the unit returns at 10% HP (at least 1), at its level; no "Fell on floor
    N", which the run doesn't keep (`decisions.md`, 64).
  - EventOutcomeSolo: the keyword key is P24 213; the game shows keywords by focus and hover.
  - EventOutcomeLines: the sample line stays a placeholder until TX2 (feature 8).
  - CoopEvent: each seat places its own copy of a granted item (`decisions.md`, 65).
- Built. The event screen sits in the screen host (its run bar, hint bar and heirlooms); Pick a
  unit and Pick a weapon are `ui/campaign/pickers/` (`UnitPicker`, `WeaponPicker`, their rows and
  entries, `PickerFocus`), which `EventChooser` hosts and UR10 reuses. Feature 8 is
  `EventOption.outcome_text`; feature 6 is each vote card's share. Every point above is built as
  stated: a full Pouch reads "replacing" and leads to the replace step; the rune discard's way out
  is Back; Best fit has no key; a revived unit returns at 10% of its max HP, at least 1. A
  teammate's showing default is refused naming its seat. Design calls are P24 240 to 251, built
  as recommended. The state boards not in the captures above are `499_zzzzzzz_event_states`.
  Follow-ups: the outcome's sprite rows (244), the `HandOverRow` restyle with the Guildhall (253),
  and the shared `HpBar` in the picker rows once UR14b lands.

**UR10: Treasure, Camp and the starting heirloom.** high · 🟡 · depends on: UR9 (the pickers).
- Screens: `treasure_screen.tscn`, `chest_view.tscn`, `camp_screen.tscn`, `camp_choice_card.tscn`,
  `camp_team_status.tscn`, `ingredient_panel.tscn`, `upgrade_preview_line.tscn`,
  `starting_heirloom_screen.tscn`, `starting_offer_view.tscn`, `heirloom_offer_card.tscn`.
- Review §5: Treasure, TreasureOpen, Camp, StartingHeirloom (refused cards, the steps after a
  pick, co-op).
- Captures: `220_starting_heirloom`, `460_treasure_and_camp`, `465_camp_train_stance`,
  `466_camp_train_preview`, `485_coop_screens`, `503_key_recruit_pick` (its Train shot).
- December 6 (boards not yet revised): the Camp's HP bars use `HpBar` (UR14b); every run header
  uses `HeirloomBar`; trinkets and Pouch items take the missing-art placeholder. Heartbeet's text
  is the game's generated one (5 HP, +5% HP growth; `decisions.md`, 77).
- Built. Treasure, Camp and the starting offer sit in the screen host (its run bar, hint bar and
  heirlooms, through `RunScreenChrome`). The chest is a panel round an `Emblem` with its cards,
  gold row and state line; the Camp's two cards sit over the army's HP (`CampArmyPanel`,
  `CampUnitCard` on the shared `HpBar`, the Feast's heal previewed while its card has focus);
  Train picks on UR9's `UnitPicker`, the Feast's ingredients are `WeaponPickRow`s, and the
  starting offer's unit and weapon steps are UR9's `UnitPicker` and `WeaponPicker`. Refused
  starting cards are muted with their reason, and Skip takes focus when all three are. The
  placement panel's rows are picker rows (EventPlace), and the event's kicker reads "Unknown ·
  Event". `EventScreenModel.summary_lines` is gone. Group 485 takes a co-op starting offer
  (BUG-096). Design calls are P24 280 to 295, built as recommended except 295 (a shut chest's
  contents), which is a Treasure rule and is not built. The boards' states not in the captures
  above are `499_zzzzzzzz_treasure_camp`. Follow-ups: `UnitChoicePanel` and
  `UpgradePreviewLine` are no longer used by any screen; the chest's Legendary `ItemOfferCard`
  still draws a trinket's or Pouch item's stand-in sprite.

**UR11: the army view and swaps.** high · 🟡 · depends on: UR10.
- Screens: `army_view.tscn` as a tabbed view (Gear, Team, Swaps), `unit_gear_row.tscn`,
  `convoy_panel.tscn`, `default_weapon_entry.tscn`, `team_panel.tscn`, `teammate_row.tscn`,
  `swap_panel.tscn`, `swap_picker.tscn`, `swap_row.tscn`, `swap_status.tscn`.
- Features 5 and 7. Review §5: Army (4 and 8 rows), CoopSwaps (every state, 2 and 4 players).
- Captures: `460_treasure_and_camp` (the army shots), `485_coop_screens`, `490_coop_map`,
  `502_default_weapon`.
- December 6 (boards not yet revised): swap chips name the player ("Player 3's Fighter").
- Built. `ArmyView` is one page of tabs (`ArmyTabBar`): Gear always; Team (`TeamList`, shared
  with `TeamPanel`) and Swaps (`SwapPanel`, now a page) in a co-op run on the map, switched by
  Q / E, LB / RB (wrapping) and the mouse; solo and the Camp's re-gear view show Gear alone. The
  map's own Team and Swap overlays are gone: U / L3 opens Gear, Tab / X opens Team and closes it
  from Team. Gear rows carry a sprite, the name, HP text over the shared `HpBar` (no Block) and
  three `GearSlotButton`s (the `RewardIcon` "?" for trinkets and Pouch items); the convoy is an
  inset panel of `ConvoyItemRow`s with its count. Re-gearing shows the `CarryingBanner`, outlines
  from `Regear.move_problem` and each slot's words. Swaps are cards side by side (`SwapRow`): the
  teammate's name in their colour, a `SwapStateChip`, `SwapUnitChip`s naming each unit's owner,
  the game's line, and "‹Player› declined your offer." with Propose another, remembered from
  `SWAP_ENDED` until the pair proposes again. The swap picker is UR9's `UnitPicker`;
  `UnitChoicePanel` and `UpgradePreviewLine` are removed. No network, save or theme change.
  Design calls are P24 320 to 333. The boards' states not in the captures above are
  `499_zzzzzzzzz_army_view`; `499_zzzzz_map_vote_states` moved to the Team tab. Follow-ups:
  `TeamPanel` stays the overlay of the other screens until their own steps; UR12's list still
  names `unit_choice_panel.tscn`.

**UR12: Armory and Guildhall.** high · 🟡 · depends on: UR11.
- Screens: `armory_screen.tscn`, `stock_view.tscn`, `stock_card.tscn`, `purchase_panel.tscn`,
  `item_comparison.tscn`, `guildhall_screen.tscn`, `guildhall_panel.tscn`,
  `guildhall_stock_view.tscn`, `hand_over_row.tscn`. (`unit_choice_panel.tscn` is gone: UR11
  removed it, and its picker role is UR9's `UnitPicker`.)
- Feature 9 (Armory); `compare_item`. Review §5: Armory, Guildhall.
- Captures: `470_armory`, `475_armory_cards`, `480_guildhall`, `487_armory_compare_effects`,
  `488_shop_panel_keywords`, `502_default_weapon`.
- December 6 (the boards' review points not yet revised): the Armory's items take the 44 px art
  slot, its profile values the profile icons, and its compare table is the shared
  `WeaponCompare`, built by whichever of UR12 and UR17 (CPouchSwap, compact) comes first and
  reused by the other. The Guildhall
  shows each trait's effect line: the game's generated texts, not the drafts (`decisions.md`,
  78). Its hint "RS Heirlooms" is R3 out of battle (`open-questions.md` 105).
- Revision 6 (December 7, [revision-6.md](../design/ui-redesign/revision-6.md) › "Reward cards
  and the screens they reach"): the Armory's compare is `WeaponCompare` at full size. Fixed: the
  table shows no +/− column, the new value is green when better and red when worse, the change
  is in the value's tooltip, and Crit is two rows, chance and multiplier. Not fixed: the Crit
  row shows the weapon's own Crit as "Crit chance 0%" (P24 368); the Throwing Hatchet's range is
  1–2 (`open-questions.md` 118). Still open from review §5, untouched by revision 6
  (`open-questions.md` 132): the Short Quiver greyed as "No bow users" (equipment fits any unit),
  heirlooms reading "Whole army" (the tier with the price), comparing against a default, the
  detail panes for equipment, trinkets, consumables and heirlooms, a full convoy, not enough gold,
  co-op "bought by", and "RS Heirlooms". The Guildhall isn't redrawn.
- Built. Both screens sit in the screen host through `RunScreenChrome`: the host's run bar
  ("Armory", "Guildhall") and hint bar, the heirlooms on the run bar (H / R3). The Armory is a
  stock column beside an inset item pane. Focus on a card fills the pane: kind line, the 76-unit
  art slot in its rarity frame (P24 372's tokens), name, effect text, the Compare chips,
  `WeaponCompare` for a weapon or `ItemComparison` for anything else, "Can wield it" and the
  game's deals. A, Enter or a click opens the deals; B closes them. X / C moves Compare to the
  next unit and a click on a chip picks it (feature 9). In co-op the pane has Item and Team tabs
  (UR11's `TeamList`; RB / LB, E / Q). Stock cards are 240 wide with the 44-unit `ItemArtSlot`
  (the placeholder mark where there's no art), the game's kind line, users and price; a weapon's
  numbers moved to the pane, and rows and sections wrap at 800 units. `WeaponCompare`
  (`ui/common/compare/`) has its compact form styled in the battle theme, built with a case and
  unused until UR17; Crit is "Crit" with the weapon's own number (P24 368). The Guildhall's
  recruits are `GuildhallRecruitCard`s: art, name and prefix, trait and level, the trait's
  generated effect lines, the stat well and "Brings"; its Team stays the overlay, `TeamPanel`
  around `TeamList`. `HandOverRow` is a row card (art, name, kind line, places, a refused place
  dashed) in the Guildhall and the event hand-over; `GearSlotButton`'s outline is `DashedBorder`.
  No network or save change. Design calls are P24 380 to 395. Captures:
  `499_zzzzzzzzzz_armory_guildhall`. Left: review §5's points above that this step didn't touch
  (the Short Quiver's refusal, "Whole army", the heirloom, consumable and full-convoy panes, not
  enough gold, co-op "bought by"); the Guildhall's redraw when its boards come; P24 368 and 372
  answered.

**UR13: rewards.** high · 🟡 · depends on: UR12.
- Screens: `combat_results_screen.tscn`, `item_pick_panel.tscn`, `item_offer_card.tscn`,
  `item_usable_by.tscn`, `recruit_offer_card.tscn`, the victory sequence's scenes under
  `ui/battle/` and `ui/campaign/`.
- Feature 9 (the pick). Review §5: ItemPick, Victory (one pick, the key-combat variant, co-op,
  resumed, fallen, level-up).
- Captures: `400_victory`, `405_reward_cards`, `410_recap_heals`, `499_hint_bars`,
  `503_key_recruit_pick`.
- December 6 (boards not yet revised): Victory's HP bars use `HpBar` (UR14b), with no Block
  (settlement 15).
- Revision 6 (December 7, [revision-6.md](../design/ui-redesign/revision-6.md) › "Reward cards
  and the screens they reach", and [revision-5.md](../design/ui-redesign/revision-5.md) › "Reward
  cards"): `RewardCard` (one pick, 270 × 360, any kind, in its rarity), `RewardCards` (every kind
  and rarity) and ItemPick, now three `RewardCard`s. The colours are `tokens.json` › rarity.
  Victory isn't redrawn.
  - Fixed: X Compare is on ItemPick's hint bar (review §5's new feature).
  - Not fixed (review §5, ItemPick; `open-questions.md` 130): it still offers a Legendary, the
    Abyss Typhoon, and still reads "Reward 1 of 2"; a reward pick never draws a Legendary and a
    combat gives one pick, titled "Item pick" (`ui-redesign/decisions.md`, revision 6, rewards).
    Placement after Take, a full convoy and a non-weapon pick are still missing.
  - New on the boards: `RewardCards` draws kinds and texts the game doesn't have (131): rune and
    unit rewards, Legendary heirlooms, items that don't exist, and drafted effects where the game
    has its own text. What the card covers is P24 370; heirloom tiers P24 364; Basic and Unique
    P24 362 and 363; the Legendary flourish P24 371; the rarity styling, shared with UR19's gear
    cards, P24 372.
- Built (December 8, 2026; P24 440 to 448): `RewardCard` (`ui/campaign/reward_card.tscn`, 270 ×
  360) for items, heirlooms and recruits, no runes (370), in UR19's shared rarity styling
  (`RarityStyle`, `RarityCardFrame`, `RarityArtFrame`): Basic its type alone with no band, Unique
  Common's look written out, heirloom tiers by `RarityStyle.HEIRLOOM_LOOKS`, no Legendary flourish
  (371); the game's texts throughout. ItemPick: "Item pick" and the slot's line, three
  `RewardCard`s and a Skip card (`RewardSkipCard`); X / C Compare as a modal
  (`ItemPickCompare`: `WeaponCompare` for weapons, `ItemComparison` else, X moving the unit), Take
  going on to `PlacementPanel` (a full convoy asks which item to scrap). The Key combat's heirloom
  and recruit pickers on `RewardCard`. Victory: HP on the recap rows' shared `HpBar` with no
  Block; the overlay's and stages' fades, the pickers' rise and fade, the reward rows' stagger
  through Motion (the sequence and the deal left as they play for UR22). The chest's Legendary
  trinket and consumable cards draw the missing-art mark. Cases for each part and each victory
  state under normal, reduced and instant motion; capture group `499_zzzzzzzzzz_rewards`.
- Left: Treasure's and the co-op starting offer's titles stay on `TitleLabel` (P24 280: neither
  layout has gained the 22 units `ScreenTitleLabel` needs at 1280×720). Shop, starting and
  commander heirlooms take the plain border, not 364's slate, which has no token (P24 415). The
  Legendary reveal (371) and Victory's redraw wait for their boards. P24 440 to 448 are open.

### Battle (Lane A)

**UR14: the HUD frame and turn track.** high · 🟡 · depends on: UR1, UR4; boards revised.
- Files: `ui/battle/hud/` (`battle_hud.tscn`, `turn_bar.tscn`, `turn_counter.tscn`,
  `darkness_counter.tscn`, `control_hint_bar.tscn`), `ui/battle/unit/unit_panel.tscn`,
  `ui/battle/board/tile_info.tscn`, the focus ring placed in battle.
- One turn track for turns and the darkness, every state (before turn 1, no par, past par, hold
  maps, par 14). Review §6: HudScreen2.
- Captures: `300_battle_start`, `499_worst_case_hud`, `499_hint_bars`.
- Boards: [revision 4](../design/ui-redesign/revision-4.md). State boards: HudScreen2Selected,
  HudScreen2Hover, HudScreen2Tile, HudScreen2Track, HudScreen2Hints, HudScreen2Hold,
  HudScreen2Coop, HudScreen2PastPar, HudScreen2Deck. `TurnTrack` and `HudHints` are the boards'
  components for the turn track and the hint bar. The game's answers to the revision's questions
  are in `ui-redesign/decisions.md`, "Settled from the game's code (revision 4)".
- Scope from the boards: the unit panel moves to the top of the right column, above Runes, when a
  unit is selected or under the cursor, and the Log shrinks; with no unit it isn't drawn. The
  Tile panel stays in the left column. The heirloom and curse bar floats at the map's top-left,
  the Saved indicator at its top-right (today at the screen's right edge,
  `ui/battle/gameplay.tscn:126-128`). In co-op the hint bar is 884 wide beside a 372-wide co-op
  bar. At 1280×800 only the map grows.
- Placed by the frame, built by later steps: the heirloom bar's key and tooltips, and its curse
  half and counters (UR20); Find on Y, and the objective mark and rule in the Tile panel (UR15);
  the intent tooltip (UR16); the forecast's Details on Y (UR18); the co-op bar's own scenes
  (UR21). UR14 leaves room for them and doesn't build them.
- Points still open:
  - BUG-102: the hint fit check runs at the co-op bar's real width, 884, not the default 316
    margin (`tests/ui/battle/hud/hint_fit_cases.gd`), with every action the idle and move rows
    list (`ui-redesign/open-questions.md` 42).
  - The hint bar's labels and ☰'s form: P24 question 120. The keyboard's Esc is Pause, not Menu.
  - The turn track's lines: P24 question 121. "Before turn 1 · par N" and the two "Next darkness
    wave …" lines are the game's (`ui/battle/hud/turn_counter.gd:31`,
    `darkness_counter.gd:31-34`).
  - The unit panel: P24 question 123. The Militia's values on HudScreen2Hover aren't the game's
    (`open-questions.md` 43).
  - The focus ring on Details: P24 question 124.
  - The Tile panel: the heading is the terrain's name ("Floor", not "Gatehouse floor").
  - The curse half of the bar: P24 question 122 (built in UR20).
  - The co-op bar: P24 question 125.
  - The End Turn button: the game's capitals, "End Turn" (`ui/battle/hud/turn_bar.tscn:48`). Its
    fill and line are P24 question 126.
  - The Saved indicator: the failed-save line has no board; it stays until the next good save
    (`ui/common/save_indicator.gd:32-38`).
- Built. Revision 5 redraws HudScreen2 and its states on UR14's frame and confirms P24 120, 122,
  124 to 128 and 130 to 135; its December 6 update reworks the frame, which is UR14b's.

**UR14b: the shared bars, the December 6 HUD and tokens.** Lane A · high · 🟡 · depends on:
URB3 (P24 190 to 209 answered, or built as recommended); UR14 and UR15 are built.
- Boards: [revision 5](../design/ui-redesign/revision-5.md) › "Adjustments from canvas comments
  (December 6)", in the README's order: BarsReference (with the HpBar and StanceBar sources), then
  HudScreen2 and its states (TrackText, LogOpen, Runes, Selected, Hover, Tile, Hints, Hold, Coop,
  PastPar, SaveFailed, Deck), TurnTrack, HudHints, Objective, TerrainCard, TerrainCards, the hover
  row on CTileOverlays, then MapUnits7, MapUnits7Stripes and MapScene7. Exact sizes and colours
  are in each board's `source/boards/*.dc.html` and `tokens.json` → combat (chips, phaseChips,
  turnPanelDarknessArrived, tilePanel).
- Scope:
  1. **The shared bars.** `HpBar` and `StanceBar` as scenes any screen instances: a divider every
     10 HP of max HP over fill and track (2 px on panels, 1 px on tokens); Block after HP on one
     scale, the bar max HP long or HP + Block when larger, never wrapping; forecast changes (HP
     lost, Block lost or gained, Stance lost, darkness damage) solid in their colour and pulsing
     (opacity 1 → 0.25 → 1, 1 s), a Stance point that only may break at 55% over 1.6 s, held
     still at 55% under reduced motion; the Defeated (Destroyed for objects), Broken and Blocked
     chips centred on the bar, in a fixed 16 px slot wherever a forecast uses them (P24 201);
     Stance above max and the Block ban (P24 202). XP bars aren't split.
  2. **The HUD to the December 6 frame:** the text-only turn panel (P24 190 to 194), with its
     phase chips and the purple panel once the Darkness has arrived; the columns rearranged; the
     Log collapsed at the start (P24 204); the thin, icon-only Runes row (P24 203); the unit
     panel on the bars with the effective grid (P24 195, 196); the Saved pill, 40 tall on the
     heirloom bar's line; the hint bar's idle row in the board's order (Move, Select, Units, Hold:
     End turn, Pause, Runes, Info, Danger, Log, Heirlooms, Scroll, Fast; Maps in co-op), with
     Find moved to the Objective panel (P24 205); the Objective panel's lines and progress bar
     (P24 205); the Tile panel as `TerrainCard` (P24 199, 206, 207), its hint box shown while an
     export is on until UR20 adds the setting (P24 208).
  3. **The tokens on the shared bars:** Block after HP with the shield and count (P24 197); the
     darkness preview pulsing in purple, not striped, and skipping Block; a defeat's red tile
     glow and skull over the sprite; a heal's gain in green with the HP number green; each token
     flashing its expected HP number; the badge column (P24 198).
- What it changes in built work (paths inside `bandit-bash/`):

  | December 6 change | Built (step) | What has to change |
  |---|---|---|
  | Text-only turn panel | Cell track, PAR / END edges, ☾ cell, past-par warning frame and icon, "N to par", "Par turn", "N over par" (UR14: `ui/battle/hud/turn_track.gd:53-97, 200-295`, `turn_track_cell.gd`, `turn_track_cell.tscn`, `hud_view_model.gd:56, 412-475`) | Cells and their theme types go (`battle_theme.tres` `TrackCell*`); lines "Par N", the allies' line, the darkness line; "Preparing" chip before turn 1 (the chip hides there now, `turn_track.gd:270`); chip colours per `tokens.json`; purple panel after arrival (none now, `:287-295`) |
  | Columns | Left: TurnTrack, ObjectivePanel, TileInfo, FactLog; right: UnitPanel, RuneBar, EventLog, TurnBar (UR14: `ui/battle/hud/battle_hud.tscn:30-92`); TileInfo hides when the left column overflows (`battle_hud.gd:378-395`) | Left: TurnTrack, ObjectivePanel, the Log's bar at the foot; right: Runes, UnitPanel, TerrainCard, TurnBar. The overflow rule moves to the new column. A structural scene change |
  | Log collapsed | Opens at start, "Hide" / "Show" header (UR14: `event_log/event_log.gd:47-57, 271`) | Starts collapsed to one line with the latest entry and a View chip; View / L toggles it (P24 204); the filter row stays at 12 px until UR20 (P24 133) |
  | Runes row | 40×76 circles with a Discard button under each, the name when no icon (UR14: `rune_slot_button.tscn:7-73`, `rune_slot_button.gd:72-74`) | One thin row: "Runes", three icon-only slots (dashed when empty), the X chip; the name on hover and focus |
  | Unit panel | Plain 8 px bar, "HP N / M", "Block N" chip, "Stance N / M" text, base stats (UR14: `ui/battle/unit/unit_panel.tscn:94-141`, `unit_panel.gd:39-45, 168`, `hud_view_model.gd:28-35`) | `HpBar` with the shield and count, `StanceBar` with "Stance N / M", the effective grid (P24 195, 196); the rest stays |
  | Tile panel | TileInfo's terrain heading, "Avoid N · +N armor" line, occupant, and UR15's objective line, a title over a rule (`ui/battle/board/tile_info.gd:29-73`, `tile_info.tscn:24`, `tile_objective_line.gd:27-36`, `objective_tile_mark.gd:69-83`) | `TerrainCard`: terrain name, mark or Use icon, occupant; capsules (P24 206); one hint line while Tile hints is on (P24 199, 207, 208). `TileObjectiveLine` goes |
  | Objective panel | "End a unit's turn on one to win", "Outlined on the map", "Defend tiles: N, marked on the map", "Marked left: N of M" as text; Find on the hint bar (UR15: `seize_objective.gd:24`, `leader_objective.gd:20, 27`, `defend_objective.gd:24`; `battle_controller.gd:448-453`) | The three lines go; counts gain a segmented bar filling from the left; a Find row (Y / G) shown only when `ObjectiveFinder` has targets (P24 205) |
  | Saved pill | Sized by its content, 12 px text (UR14: `ui/battle/hud/saved_chip.tscn`, `battle_hud.tscn:117-123`) | 40 tall on the heirloom bar's line; the failed chip stays as built (P24 134) |
  | Token bars | Continuous bar, no dividers, Block as a badge (`BlockStyle`), a white flash for loss and heal alike, darkness as purple stripes, no reduced motion, the number keeping the current HP (UR15: `ui/battle/unit/hp_bar.gd:23-24, 34-37, 61, 69-90, 222-299`, `unit_info.gd:30`) | The shared `HpBar`: dividers, Block after HP, coloured pulses, green heal, darkness pulsing, reduced motion, the expected HP number flashing (P24 197) |
  | Token marks | No defeat preview; badge column top right; spent band edge grey (UR15: `unit_info.tscn:101-126`, `unit_band.gd:82-105`) | Red tile glow and skull on a forecast defeat; P24 198 and 200 |
  | Stance | Token pips that dim and flash (UR15: `ui/battle/unit/stance_pips.gd`, `unit_info.gd:100-102`) | `StanceBar` on the panel; the token's pips follow its rules (segments, the 55% may-break pulse) |

- Files: new `HpBar` and `StanceBar` scenes (where they live, and whether the token's `HpBar`
  class becomes the shared one, is the build's first question: the class name is taken by
  `ui/battle/unit/hp_bar.gd`); `ui/battle/board/terrain_card.tscn`; the December 6 icons
  (`icons/battle/`) under `assets/icons/battle/` with P24 46's import settings; changed:
  `ui/battle/hud/` (`battle_hud.tscn`, `turn_track.*`, `hud_view_model.gd`, `event_log/`,
  `rune_bar.*`, `rune_slot_button.*`, `saved_chip.tscn`, `control_hint_bar.gd` labels),
  `ui/battle/battle_controller.gd` (the idle row, View toggling the Log),
  `ui/battle/unit/` (`unit_panel.*`, `hp_bar.*`, `stance_pips.*`, `unit_info.*`, `unit_band.gd`,
  `block_badge.*`), `ui/battle/objectives/` (the panel's details), `ui/theme/battle_theme.tres`
  and `ui/theme/ui_tokens.gd` (the new tokens, P24 201); deleted: `turn_track_cell.*`,
  `tile_info.*`, `tile_objective_line.*` once nothing uses them.
- Tests: bar cases (segments at 40 and 23 HP; 12 HP + 45 Block reads 57 without wrapping; each
  forecast state's flash; reduced motion still at 55%; chips centred in the 16 px slot); the
  turn panel's every state on HudScreen2TrackText; the unit panel's grid against the combat
  formulas for the Serjeant and the Militia; a terrain card per state, its values from
  `data/terrain/`, hints on and off; the Log's collapsed start and View toggle; the hint fit at
  884 (BUG-102) with the new idle row; contrast for each new token pair.
- Captures: `300_battle_start`, `499_worst_case_hud`, `499_hint_bars`, `310_battle_elite_board`,
  `315_battle_combat_feedback`, `336_battle_profile_marks`, `499_x_token_slots`,
  `499_unit_modifiers`, `499_keg_tiers`; new `499_ur14b_bars` (BarsReference's states) and
  `499_ur14b_terrain_cards`.
- Left to later steps, as the README orders them: ExchangeRow, the forecast and WeaponCompare
  (UR18; WeaponCompare whichever of UR12 and UR17 comes first); Combat options, Key mapping,
  Tile hints as a setting, the Log's start-open option and the HeirloomBar component with its
  key chip (UR20; Key mapping maybe its own step, P24 210); extended item details (UR19); the
  co-op aid boards (UR21). None needs to come earlier: UR14b reads Tile hints and the Log's start
  from exports, and the forecast keeps its rows until UR18 while the tokens flash on the new bars.
- Points still open:
  - The boards' sample values aren't the game's: HIT 92 and the Serjeant's CON 11
    (`decisions.md`, 67); the darkness turns at par 4 (P24 192); a Plain with no capsule and the
    "Castle", Fort and Ruins values (`decisions.md`, 82); "Brigand Captain · 1 of 2" on a leader
    map (review §6, CObjectives). Build from the data.
  - The keyboard bar's "T Hold: End turn" is "End turn" (P24 120).
  - Use objects: the lever and chest are used on their tile, and a lever never greys
    (`decisions.md`, 83).
  - The theme defines `StyleBoxFlat_ur14pe` twice (`ui/theme/battle_theme.tres:983, 1101`), so
    `TrackPhaseEnemy` or `TrackParEdge` draws the other's style; the track's cells go in this
    step, so check the enemy phase chip's style after.
- Built. The token's `HpBar` became the shared bar in `ui/common/bars/` beside the new
  `StanceBar` (P24 220); chip text 12, chips 17 tall in an 18-unit slot (P24 201). The turn
  panel is text, the Tile panel is `TerrainCard`, the columns hold Log left and Runes, unit
  panel, Tile panel and End Turn right; the Log starts collapsed, View opening and focusing it
  and collapsing it again, Back leaving it open (P24 204). Board values are the data's; levers
  and chests are used on their tile and only containers grey. BUG-108's duplicate style is gone
  (the enemy chip keeps its own). UR14b's own calls are P24 221 to 232, each built as its
  recommendation; 220 is answered. The forecast's rows, the radial menu, Combat options and the
  extended details stay with UR17 to UR21.

**UR15: map tokens and objectives.** high · 🟡 · depends on: UR14, UR2.
- Files: `ui/battle/unit/` (`unit_token.tscn`, `unit_info.tscn`, `hp_bar.tscn`, the marks),
  `ui/battle/objectives/` (every scene), `ui/battle/board/tile_info.tscn`.
- Features 11, 14, 20, 21, 22; `find_objective`. Review §6: MapScene7, MapUnits7*, CObjectives,
  CSeize, CDefend, CSurvive, CBoss, CTileOverlays.
- Captures: `310_battle_elite_board`, `315_battle_combat_feedback`, `336_battle_profile_marks`,
  `499_x_token_slots`, `499_unit_modifiers`, `499_keg_tiers`.
- Built. December 6 reworks its tokens, the Tile panel's objective line and the Objective panel;
  UR14b rebuilds them (P24 197 to 200 and 205 take up 182, 184, 186 and 189). Rows 180, 181, 183,
  185, 187 and 188 stand.

**UR15b: the weapon profile icons.** Lane B's slot · medium · 🔴 (`ProfileMark`'s exports) ·
depends on: UR15, UR14b, UR19, UR20.
- Boards: WeaponTypes (taken in from the user's zip, with LiveWeaponTypes), MapUnits7's tab.
- Built. The three WeaponTypes icons are white SVGs in `assets/icons/profiles/` (24-unit view,
  stroke 2), with heavier `_tab` forms (stroke 4.5) for the token's tab (P24 461), imported at
  4× with mipmaps and credited as the redesign's own art. `ProfileMark` draws them in place of
  RF-039's shapes: its `Look.ICON` beside a weapon's name, its `Look.TAB` the token's tab circle
  in the seat's or side's colour (gray while spent) with the icon in `combat_screen` (P24 460,
  468). None shows no icon anywhere, and no tab. The icon leads the weapon's name on the HUD unit
  panel (from the new `HudViewModel.UnitView.weapon_profile`) and the unit detail's gear cards,
  in the side's text colour, and WeaponCompare's Profile values in gold (P24 469). The board key
  is four rows of `ProfileKeyTile`s (40-unit chip tiles, the icon at 26, the name under it; None
  dashed, reading "none"), without its side rows (P24 462). The game keeps its words, "Weapon
  profiles" and "None". `ProfileMark`'s six shape-drawing exports are removed; its methods stay
  (P24 463). Rows 464 to 469 are open, each built as its recommendation; 466 asks whether the
  token needs a side cue that isn't colour.
- Captures: `336_battle_profile_marks`, `499_x_token_slots`, new
  `499_zzzzzzzzzz_profile_icons` (the tabs, the unit panel for each side, the gear cards, the key).

**UR16: intents.** medium · 🟡 · depends on: UR15.
- Files: `ui/battle/intents/` (`intent_display.tscn`, `intent_icon.tscn` loses its pixel art,
  `intent_line.tscn`, `intent_rule_tooltip.tscn`).
- RF-081: the description only while the mouse is over the icon, the tile still narrowing the
  lines; `intent_info` toggles it for the enemy under the cursor; the hint bar shows it. Feature 19
  as decided. Clouded Sight hides every chip, line and tooltip.
- Captures: `499_sapper_and_sticks`, `498_warcaller_song`, the intent hover shots.
- Revision 5 re-renders CIntents and CIntentIcons on the frame only; the review's points for them
  stay open. Depends on UR14b too, for the frame it draws on. The intent key I is live only in
  idle and move, so P24 211's I for Item in the action menu doesn't meet it.
- Built. Chips, lines and icons draw on the December 6 frame and tokens; the icons are vector
  glyphs on a chip, and the line takes its intent's kind colour, dashed only for a preview
  (P24 264). The description shows while the mouse is over a chip, or for the enemy under the
  cursor once `intent_info` (I, RT) opens it; it closes when the cursor reaches another enemy
  (P24 267). I and RT read `intent_info` in idle and move only, so fast forward isn't read there
  (P24 260); the hint bar shows "Intent" when the cursor is on an enemy with an intent (P24 266).
  Feature 19: the name heads the tooltip and the target rule is its last line; the order number,
  "Has Block N" and the pin are gone (P24 262, 263, 265). Clouded Sight hides every chip, line and
  tooltip and leaves `intent_info` dead. BUG-106: chips and song dots are clamped into the map
  area, and keep clear of the right-hand neighbour's badges and item slots (P24 261). Left open:
  the skull, Blood Scent's wording, per-name glyphs and the legend panel; P24 268 (fast forward
  pressed outside playback) goes to UR17.
- Revision 6's first hand-off (December 8) doesn't hold request 6 Part 3, CIntents and
  CIntentIcons redrawn to the build, nor the small-zoom question on a token's marks: `revision-6.md`
  says Parts 3 to 5 follow in its next update. The intake of that update checks them here. The
  enemy detail's Intent section (CUnitDetail6Enemy) already draws the description as built.

**UR17: the action menu and the pouch.** high · 🟡 · depends on: UR14, UR4.
- Files: `ui/battle/menus/action_menu.tscn` replaced by a radial menu (new scenes for the ring and
  a wedge), `menu_row.tscn` where still used, the pouch's swap and use panels, the item target
  pick.
- Feature 10; the peek on RT; settlements 7 and 8; the menu's own motion (`motion.md`, In battle).
- Captures: `340_battle_attack`, `345_battle_object_attack`.
- Boards wait for revision 6 (groups 12 and 14). December 6 already sets: wedge names inside the
  wedges with no readout, and keyboard hotkeys beside them (P24 211); CPouchSwap's compare is
  the shared `WeaponCompare`, compact (whichever of UR12 and UR17 comes first builds it);
  CPouchUse drops "Afterwards the pouch is empty."; Pouch items take the missing-art placeholder;
  HP bars on the shared `HpBar` (UR14b, so UR17 depends on it). CPouchSwap and CPouchUse still
  read "RS Danger zone", which is R3.
- Boards: [revision 6](../design/ui-redesign/revision-6.md), on the canvas's Revision 6 tab.
  CActionMenu6 with CActionMenu6Greyed, CActionMenu6Reasons (the drafted reasons), CActionMenu6Peek,
  CActionMenu6Staff and CActionMenu6After; CRadialMotion6; CPouchSwap6 with CPouchSwap6Refused;
  CPouchUse6 with CPouchUse6Target and CPouchUse6Spent; CPouchPassive6. The hint bars are
  `HudHints`' new stages (`menu`, `menuAfter`, `pouchSwap`, `pouchUse`, `pouchPassive`,
  `pouchTarget`). The game's answers to its questions are in `ui-redesign/decisions.md`,
  "Settled from the game's code (revision 6)".
- Fixed (request 6 Part 1 and review §6, CActionMenu and CRadialMotion, CPouchSwap, CPouchUse):
  wedge names inside the wedges, no readout; the letter keys beside the wedges, 1 to 8 gone (P24
  211); a greyed wedge's reason on pointing or on its key, and a reason drafted for every greyed
  action; Peek on hold RT (F) at 15%; the Staff wedge on A for Block and heal staves; the
  second-move state (no ring, moves left in blue, A waits or moves, W waits); the Rune wedge's
  reason after a move and Spark's; the Serjeant's Balance tab; Danger zone on R3. CPouchSwap6:
  "Swapping ends Serjeant's turn.", both refusals, the Sidearm note, the Ash Spear's values, the
  compact `WeaponCompare`. CPouchUse6: Heartbeet's text, 5 HP and 85% → 90%, uses left, "Using it
  ends Serjeant's turn.", the target pick, the spent state, no "Afterwards the pouch is empty.",
  the sample mark, the shared `HpBar`. CPouchPassive6: a trinket has no action.
- Not fixed, or new on the boards. The game's facts are in `ui-redesign/decisions.md`, "Settled
  from the game's code (revision 6)" (questions 108, 109, 111, 113, 114); our notes are
  `open-questions.md` 117 to 124 and 133; the calls are P24 360, 367 to 369:
  - The Staff wedge shares Attack's slot; today no unit has both (P24 360).
  - The reasons sheet misses refusals the game has: Shove on a foe that isn't Exposed, a unit
    already shoved this phase, an Unshovable one; a staff with no uses left; a Lockpick held by a
    unit that can't pick locks; a lock with nothing to open it reads "needs a key or a lockpick".
    A shove into a wall is refused, a shove into a unit bumps (122). The words are the wording
    pass's.
  - CActionMenu6Staff tints an ally two tiles away; Shelter's range is 1 (123).
  - CPouchSwap6: "the stowed weapon's weight counts too" is wrong, as only the held weapon's
    weight counts (P24 369); "Forecasts and the danger zone show the Ash Spear while this is open"
    can't hold, since swapping ends the turn; the Ash Spear is Nimble (117).
  - `WeaponCompare` labels the weapon's own Crit "Crit chance" ("0%") (P24 368).
  - CPouchUse6Target: the Militia's max HP is 23; "himself" and "him" for a unit (119).
  - CPouchUse6Spent: the "this run" case can't happen, since a per-run item leaves the Pouch when
    spent; the Potion is a real per-battle item (120).
  - CPouchPassive6: the Cleansed Goblet's text; the Key has two uses and the Lockpick is never
    spent (121).
  - The missing-art box reads "32²"; the build uses the `RewardIcon` "?" (P24 333).
  - CActionMenu6After shows Peek with no ring to fade (124).
  - The frame's Objective panel still reads "Brigand Captain · 1 of 2" (133).
- Shared with other steps: the target pick's reticle (CPouchUse6Target) and the selected-unit
  frame are December 7's, built by whichever of UR17 and UR18 comes first (P24 367; see UR18).
  `WeaponCompare` compact is built by whichever of UR12 and UR17 comes first, as before.
- Built. `ActionMenu` is the radial menu (`ActionRing`, eight `ActionWedge`s, `WedgeReason`):
  the ring sits on the unit, drawn over the screen, while the panel in the side slot holds focus.
  Wedge names and glyphs inside the wedges, no readout; the letter keys beside them, new input
  actions `menu_attack` A, `menu_use` U, `menu_wait` W, `menu_rune` V, `menu_item` I,
  `menu_shove` S, `menu_demolish` D, each acting at once, and Esc on Cancel; no number keys. The
  mouse points and clicks, the stick, d-pad and arrows point by direction snapped to 45° and A
  chooses. A greyed wedge shows its reason on pointing or on its letter; the reasons come from
  `TurnInputModel.refusals_at`, a read-only query over the game's own refusals (Shove's three,
  "No uses left.", "Can't pick locks.", "Needs a key or a lockpick."), with the board's drafts
  where the game words none (P24 421). Peek holds fast_forward (F, RT) to fade the ring to 15%;
  fast forward is otherwise read and listed only in playback and WALK, so a press elsewhere
  sends no co-op notice (P24 428). The Staff wedge takes A's slot while a Block or heal staff is
  held (Shelter's data already has range 1). The second move has no ring: moves left in blue,
  accept waits or moves, W waits, no Peek. The Pouch: `PouchSwapPanel` (compact `WeaponCompare`,
  "Attack Speed N → N", the turn line, the Sidearm note, the Refused state), `PouchUsePanel`
  (text, uses left, the turn line, takers' HP on the shared `HpBar`, the Spent state for
  per-battle items) and `PouchPassivePanel` (no action), with `PouchViewModel` reading the game;
  items with no art take the `RewardIcon` "?". `ItemTargetPicker` picks the user or an
  orthogonally adjacent ally under the new `TargetReticle` and `SelectedFrame` (both reusable by
  UR18); `tile_cursor.gd` says it draws under units. Hint stages: ACTION ("A U W V I S D Act at
  once"), MOVE_AFTER, POUCH_SWAP, POUCH_USE, POUCH_PASSIVE and POUCH_TARGET; danger zone on R3.
  Motion goes through `Motion` (normal, reduced, instant). Network: only the fast-forward
  notice is sent less, its format unchanged; no save change. Design calls are P24 420 to 437.
  Captures: `499_zzzzzzzzzz_action_menu`. Left: a Staff shot in the captures (the staged army
  has no staff user; cases cover it); the drafted reasons and Pouch lines for the wording pass;
  P24 420 to 437 answered.

**UR18: targeting and the forecast.** high · 🟡 · depends on: UR17.
- Files: `ui/battle/forecast/` (every scene), `ui/battle/input/target_picker.tscn`,
  `target_mark.tscn`.
- Docked in the right column, 330 wide; Strike, Counter, Bonus turn; every forecast state in
  review §6; feature 18; `forecast_details`.
- Captures: `340_battle_attack`, `499_zzz_rework_forecast`, `499_keg_tiers`.
- December 6 (depends on UR14b for the bars): the forecast's fixed rows so both columns line up;
  the crit line under your weapon ("Crit 50% · 54 dmg"); HP shown as HP + Block in one number with
  the current Block on the shield; no Armor row, no defeat banner, no counter heading (a 1 px
  divider, "Counter" kept for screen readers); every row an `ExchangeRow` (ExchangeRows), with
  the dealt-before-armor value at the tip and the HP lost on the breakdown; "can't counter" as a
  dashed grey row with its reason (P11E); no counter row for structures; the breakdown's "Turn N
  · strike N" steps and its bar as the target's `HpBar`. Other11, O11Ward, O11Shove and O11Rune
  use the heal, ward, neutral and harm rows; Shove lists the units it touches.
- Points still open (the review's, which December 6 didn't touch; Panel11's data feeds P11A to
  P11D and Other11): Iron weapons, a "Bandit", "Counter · if you miss", the bonus turn drawn
  above the counter, the Hedge Healer as the player's healer, and every value in review §6 for
  CTarget to O11Rune (`open-questions.md` 100). The forecast's Defeated chip carries the game's
  odds, which the forecast already computes ("defeated on hit, N%",
  `ui/battle/forecast/forecast_view_model.gd:64-67`). The chips' text size is P24 201.
- Revision 6 (December 7, [revision-6.md](../design/ui-redesign/revision-6.md)):
  - **The target reticle and the selected-unit frame** ("Adjustments from canvas comments"): the
    target cursor is four gold corner brackets just outside the tile with a tick at each side's
    middle, no outline; the selected unit has a solid 3 px gold frame, a 14% gold fill and a gold
    pointer above the tile; both have a thin dark edge. They replace built work: the tile cursor's
    outlined square in `danger` while a target is picked (UR15:
    `ui/battle/board/tile_cursor.gd:12-15`), and the current target's stronger outline
    (`ui/battle/input/target_mark.gd`); nothing marks the selected unit today. Which step builds
    them and what each replaces is P24 367 (recommended: the first of UR17, for its item pick,
    and UR18).
  - **`WeaponCompare` compact** (CPouchSwap6, CPouchSwap6Refused and the revision 5 CPouchSwap, in
    combat gold): no +/− column, the new value green or red, Crit as two rows. Built by the first
    of UR12 and UR17, as before. Its Crit row is P24 368.
  - `HpBar` and `StanceBar` changed in revision 6 (the track `combat_chip`, the chips 17 tall with
    12 px text, the 18 px slot) match what UR14b built (P24 201, 221, 222); the forecast's bars
    need nothing new from them.
  - The review's points above stay open: revision 6 doesn't redraw the forecast boards.
- Built. Targeting docks: while a target is picked and on its forecast the HUD's right column
  hides and the map narrows to 698 at 1280 (`BattleHud.set_docked`), the panel host's 330
  column in its place. `ForecastPanel` is two `ForecastSide` columns (name, weapon with its
  `ProfileMark`, the crit line "Crit N% · N dmg", HP as HP + Block with the Block on the shield,
  Stance, each on the shared bars; the Defeated chip with the game's odds), then `ExchangeRows`:
  every row an `ExchangeRow` (Strike, Counter, Bonus turn; the value dealt before armor at the
  tip), 1 px dividers named "Counter" for screen readers, the dashed "can't counter" row with its
  reason, no counter row for a structure, and the heal, ward, neutral and harm rows for staffs,
  Shove and runes, with every unit a shove or rune touches in a `ForecastUnitRow` list. No Armor
  row, defeat banner or counter heading. Details (a button, and the new `forecast_details` on
  Tab and Y) swaps in `ForecastBreakdown`: a `BreakdownStep` per strike ("Turn N · strike N",
  its stage groups, the HP it takes), each a focus stop so a pad walks a breakdown taller than
  the column, and the target's `HpBar`; stepping through strikes is gone. The hint bar has a
  FORECAST_DETAILS stage, and DETAIL reads Move · Explain · Prev / next unit (P24 406 (a)).
  Every pick (attack, staff, ward, shove, rune, object, item) shows UR17's `TargetReticle` on
  the current target through `TileCursor`, the `SelectedFrame` stays until the unit acts, and
  the outlines are one strength. No rules, save, network or snapshot change. Design calls are
  P24 470 to 481. Captures: `499_zzzzzzzzzz_forecast` (reticle, attack, breakdown, can't
  counter, heal, ward); `340_battle_attack` reads the strikes. Left: P24 470 to 481 answered;
  the drafted words for the wording pass; `forecast_row.*` is unused.

**UR19: unit detail.** medium · 🟢 · depends on: UR14.
- Files: `ui/battle/unit/unit_detail_panel.tscn` and its rows.
- Review §6: CUnitDetail (the Crit row, the enemy detail, Clouded Sight, Haunted),
  CUnitDetailBonus (three slots).
- Captures: `330_battle_details`, `335_battle_detail_keywords`, `499_stance_detail`,
  `499_zzzz_rule_keywords`.
- Boards wait for revision 6. December 6 already sets: CUnitDetailExtended, the detail with Item
  and trait details on Extended (P24 209); its HP and Stance on the shared bars, where today's
  header has a plain bar and Stance as text (`ui/battle/unit/detail/unit_detail_header.tscn:51`,
  `unit_detail_header.gd:55`), so UR19 depends on UR14b. The base stats live here once the panel
  shows the effective grid (P24 195).
- Boards: [revision 6](../design/ui-redesign/revision-6.md), on the canvas's Revision 6 tab:
  CUnitDetail6 (Short details), CUnitDetail6Extended, CUnitDetail6Bonus, CUnitDetail6Enemy,
  CUnitDetail6Clouded, CUnitDetail6States, with `BarsReference6` for the bars' two new states. The
  hint bar is `HudHints`' `detail` stage: LB / RB (Q / E) for the previous and next unit, A
  (Enter) to explain a cell.
- Fixed (request 6 Part 2, review §6 CUnitDetail and CUnitDetailBonus): the base stats in the
  game's order with growths, HP growth in the header; the effective grid as the HUD panel has it,
  counted as P24 196, each cell explained on A; Shove 1, carried weight against CON 13; the
  header on `HpBar` and `StanceBar` with the shield and count; the weapon line with range and the
  Default tag; the Pouch line marked "Sample"; Short and Extended; the Thief's base values,
  Opportunist "+15 Crit.", three slots and no Trinket slot, the dagger's Default tag and ×3 crits;
  the enemy detail with "Prefix: …", the Intent section as built, the signature move and active
  modifiers with live values; Clouded Sight's "Intent —"; Haunted's "Can't gain Block" and the ban
  mark; Stance past the maximum, "Stance 3 / 2 · 1 over".
- New in revision 6: the gear cards take the reward cards' rarity styling (December 7 canvas
  comment): a 3 px band, the art frame in the rarity colour (square for weapons, rounder for
  Equipment and Pouch items), the rarity written under the name, a gem from Uncommon, a hairline
  and glow from Rare, the type's faint glyph. Heirloom cards don't take it yet. Shared with UR13's
  `RewardCard` (P24 372).
- Not fixed, or new on the boards. The game's facts are in `ui-redesign/decisions.md`, "Settled
  from the game's code (revision 6)"; our notes are `open-questions.md` 125 to 129; the calls are
  P24 361 to 366:
  - Default weapons are Basic, not Common (P24 362); Unique items have no styling yet (P24 363);
    heirloom tiers (P24 364).
  - CUnitDetail6 and Extended: Discipline's text, War Ledger's ×2, Parade-Ground Lungs' tier, and
    Extended's "12 with the pouch" (125). Extended's rows are drafts for the wording pass.
  - CUnitDetail6Bonus: the Simple Dagger is Dmg 2, Hit 100, Rng 1–2; Mighty +3 MGT; the Band of
    Fortune's and the Iron Shield's real effects and weight, so Attack Speed 8; "Can pick locks."
    needs a Lockpick; the army's heirlooms and curses missing (126).
  - CUnitDetail6Enemy and Clouded: the Brigand Captain is a mini-boss, not a leader; Simple Axe;
    Stalwart's values; Bedrock is the Stonelet's (127). Clouded Sight hides the target rule, as
    built (P24 361).
  - CUnitDetail6States: the Militia's growths; Triage's source; Haunted's text (128).
  - The bars' new states (UR14b's `HpBar` and `StanceBar`): Stance past the maximum is already
    drawn, in #99F2FF, which P24 202 keeps, so the board's pale gold and `stance_over` don't come
    in. The ban mark beside the HP bar is new on panels; its colour is P24 365, and whether UR19
    also puts it on the HUD unit panel, built by UR14b with a "Can't gain Block" row and no mark
    (`ui/battle/unit/unit_panel.gd:50-53`), is P24 366 (recommended: yes).
- Built (December 8, 2026; P24 400 to 415): the detail on revision 6 in three columns (base stats
  with growths and gold or blue bonus chips, the effective grid with A explaining each cell, the
  facts line; the three gear cards and active modifiers; the enemy's Intent, target rule and
  signature move, then the prefix, trait and heirloom cards); the header on `HpBar` and
  `StanceBar` with HP growth and the ban mark's words; Previous and Next naming LB / RB and Q / E;
  Short and Extended, following Item and trait details unless set; the ban mark on the HUD unit
  panel too (366). The shared rarity piece is `ui/common/rarity/`: `RarityStyle` (looks on UR12's
  tokens), `RarityCardFrame` (the band, the Legendary gradient, the hairline, glow and faint
  glyph) and `RarityArtFrame`, which extends UR12's `ItemArtSlot` with the gem and glow; UR13's
  `RewardCard` reuses all three. Capture group `499_zzzzzzzzzz_unit_detail`.
- Points still open: Unique's look, 363 against 393 (P24 400); no type glyph art, so the item's
  icon stands in (409); the hint bar's detail labels are proposed, not built (406); heirloom cards
  take no look yet (415).

**UR20: heirloom bar, key, banners, pause and options.** high · 🟡 (settings) · depends on:
UR14, UR3.
- Files: `ui/common/heirlooms/` (the bar with its curse half and counters), `ui/battle/key/`,
  `ui/battle/hud/phase_banner.tscn`, the battle's pause and Combat options (a route to audio
  kept), a new all-controls overlay.
- Features 12 (overlay) and 17. Review §6: CHeirloomsKey, CBanners, CPause, CCombatOptions,
  WeaponTypes ("Weapon profiles", "None").
- Captures: `320_battle_heirloom_bar`, `350_battle_event_log`, `380_battle_pause`,
  `497_hover_and_key_tags`.
- December 6: CCombatOptions has two tabs, General and Key mapping (Q / E). General › Battle adds
  Tile hints (P24 208) and Item and trait details (P24 209), in the same settings bump as the log
  keys; Key mapping (CCombatOptionsKeys) is P24 210, recommended as its own step after this one.
  `HeirloomBar` is one component, in battle and in every run header, with its key chip ("RS ←" in
  battle, "R3" out of it); the run bar already holds the bar (`ui/host/run_bar.tscn:40`).
- Built (December 8, 2026; P24 300 to 318): settings schema 5 (the log's kinds and start-open,
  Playback mode, Tile hints, Item and trait details); Combat options beside the battle's pause
  (`ui/battle/options/`), Options kept as "Sound and display"; the log's Showing line in place of
  its filter row; the pause's battle look and its 520-wide questions; `HeirloomBar` on one pill
  with its key chip; "Weapon profiles" on the board key; the banners on Motion; the all-controls
  overlay (`ui/battle/controls/`, F1). Capture group `499_zzzzzzzzz_battle_options`.
- Points still open: the Opening swap row states the game's co-op rule rather than "solo battles
  only" (P24 301); the run header's chip reads "RS" on an Xbox pad (P24 308); Item and trait
  details are saved but read by nothing yet (P24 315); BUG-109 lies in `FocusRing` (P24 316).

**UR21: co-op battle.** high · 🟡 · depends on: UR14, UR15.
- Files: `ui/battle/coop/` (every scene), `ui/battle/menus/swap_window.tscn`.
- Feature 16; settlement 14; BUG-099; BUG-100 (the Maps panel's captions); Send units only after
  your map is won. Review §6: CCoopSwap, CCoopView, CCoopSend.
- Captures: `489_coop_battle`, `492_coop_battle_screen`, `499_coop_*`.
- Revision 5 draws the co-op bar as built (P24 125): HudScreen2Coop, HudScreen2CoopAid ("Maps ·
  Yours · Aid called"), HudScreen2CoopView ("Maps · Player 2", "Player 2's unit"),
  HudScreen2CoopRaised ("Lower the call"). December 6 adds CCoopSendSent: units already sent sit
  under "Already sent", dashed and greyed, "On Player 2's map" in that seat's colour; the header
  reads "1 picked · 2 away". It matches the game (`ui-redesign/decisions.md`, 84). The allies'
  reinforcements line on the turn panel is UR14b's (P24 194).
- Points still open: CCoopSend and CCoopSendSent still read "Only a frozen map can take units."
  (any map still fought can; review §6) and draw Y Send, which isn't built.
- Built (December 9, 2026; P24 520 to 534): the co-op bar as revision 5 draws it (the key chip,
  the owner's swatch, "Maps · Yours", "Maps · Player 2", the orange "· Aid called", "Lower the
  call" in the aid colours); the Maps panel as a strip of cards at the map's foot, each card's
  captions inside it (BUG-100); the Send panel in two columns, units with portraits and check
  boxes, "Your units · N picked · N away", units already sent under "Already sent", dashed and
  greyed, "On Player 2's map" in that seat's colour (`SentUnitRow`, `CoopViewModel.sent`), and the
  rule in the game's words; the opening swap window in the December 6 frame (`SwapIcon`); the
  wheel scrolling a tall panel and the scrollbar's room kept out of the 330 column (BUG-113,
  BUG-114); the dock and undock eased through Motion (BUG-115). `forecast_row.*` is deleted.
  BUG-099: the darkness overlay now redraws when it is given no layers, so a dry map viewed after
  a flooded one no longer keeps the old darkness on screen (P24 530). Cases `coop_frame_cases.gd` and `panel_frame_cases.gd`; capture group
  `499_zzzzzzzzzz_coop_battle`.
- Points still open after the build: Y Send is not built (P24 528, recommended not to); LB / RB,
  X Send and "Help Player 2" are not built (524); the arrival banner, feature 16, is left for a
  follow-up (533); BUG-099 wants a live two-machine check before it closes (530); the Send panel
  covers the Victory banner's foot at 720p (534).

**UR25: Key mapping in Combat options.** high · 🔴 (save format) · depends on: UR20.
- Files: `scripts/input/key_bindings.gd`, `scripts/save/settings_data.gd`, `ui/battle/options/`
  (the Key mapping tab and its parts), the readers of a binding (hint bars, key chips).
- P24 210. Review §6: CCombatOptionsKeys.
- Built (December 9, 2026; P24 540 to 556): the Key mapping tab in Combat options, its own scroll
  beside General's, Q / E between them; a Keyboard / Controller switch over the Action menu,
  Forecast and Map groups, one `KeyRebindRow` per action with its `KeyCap`, the protected rows
  muted, a `KeyGroupHeading` per group and the note on clashes; Accept on a row shows its
  `KeyListenPrompt`, the next key or button (by the tab) rebinds it, Esc or B or a click cancels;
  Reset to defaults at the footer's left asks first through a `MenuDialog` and clears the tab's
  family. `KeyBindings` holds the offered actions, the clash check and the repair: contexts are
  read at runtime from `BattleController.LIVE_ACTIONS`, `CoopBattle`'s rows and an out-of-battle
  set (540, 543); a clash within a context swaps the two rows, which flash; a protected action's
  input, or a swap that would clash elsewhere, is refused with a reason (549). Settings schema 6
  saves `key_bindings` per family (save-system.md, Settings), repaired on load and applied to the
  `InputMap` on load, at startup and on Apply; nothing is sent over the network. Hint bars, every
  `ActionKeyChip` (the wedges' letters, the heirloom chip, the options' tab keys) and the
  turn bar, unit panel, objective panel and co-op bar chips redraw on `KeyBindings.revision()`;
  the all-controls overlay reads the map as it opens. No gameplay default changed. Cases
  `key_mapping_cases.gd` (ui/input); capture group `499_zzzzzzzzzz_key_mapping`.
- Points still open after the build: every row from 540 to 556 waits on the user; the pad has no
  binding for the menu letters, End Turn or F1, so the Controller tab leaves them out (544); P24
  308 (the run header's chip on an Xbox pad) is untouched; the old options screen (Sound and
  display) has no Key mapping of its own.

**UR26: co-op follow-ups.** medium · 🟡 · depends on: UR21.
- Files: `ui/battle/hud/phase_banner.gd`, `ui/battle/hud/battle_hud.gd`, `ui/battle/coop/`
  (`coop_view_model.gd`, `coop_battle.gd`), `ui/battle/gameplay.tscn`,
  `ui/battle/battle_controller.gd`, `ui/theme/battle_theme.tres`.
- Feature 16 (P24 533), P24 534, BUG-116, BUG-117. Review §6: CBanners (Co-op).
- Built (December 9, 2026; P24 533, 534, 560 to 564): the arrival banner. A landing is the
  receiving map's Unit Spawned of a teammate's unit (a player unit of a seat the map isn't) as it
  plays on the map viewed, on a host and on a client's mirror alike; nothing new crosses the
  network. The HUD gathers a Phase Start's landings by sending seat and shows them after that
  Phase Start's banner, in its place, one banner per seat, each waiting for the one before; a
  delivery with no Phase Start shows as the board settles. "Player 2 sent help" ("You sent help"
  for the viewer's own units) over "Fighter arrives on your map" ("2 units arrive" for more; no
  "on your map" on a teammate's map), with the board's arrow, in the sender's seat colour
  (`PhaseBannerKindArrival0` to `3` and their Icon and Title types). It moves as the phase banner
  does: rise, hold and fade; fades only under reduced motion; ends at once under instant; a press
  skips it. A result drops the arrivals waiting. No banner shows on the sender's map, nor on a map
  not viewed as the units land. P24 534 as (a): a result banner hides while the Send panel is
  open and comes back fully shown as it closes (`CoopBattle.result_banner`,
  `PhaseBanner.set_covered`). BUG-116: the turn bar reads "Opening swap" on any map before turn 1,
  a teammate's still in its window included; the cause was general (the line asked whether this
  seat swaps there, not whether the map had started). BUG-117: no map ends before turn 1, since
  the objectives check doesn't run before it; "Victory on turn 0" came from the capture's staging,
  which now stamps the map's turn on its end, so the bug closes as staging. Cases
  `coop_arrival_cases.gd` (ui/input); capture group `499_zzzzzzzzzz_coop_battle` adds
  `coop_arrival_banner` and notes the covered Victory banner and the teammate's opening swap.
- Points still open after the build: every row from 560 to 564 waits on the user; other captures
  and test helpers still stage a map's end with no turn (`400_victory`, `492_coop_battle_screen`,
  `499_coop_seat_colours`, `coop_frame_cases.gd`'s `_win`); the arrival banner wants a live
  two-machine look, with BUG-099's (530).

**UR27: the Lane A sweep.** medium · 🟡 · depends on: UR26.
- Lane A's queued fixes and checks, and P24 301 as answered (user, December 9, 2026).
- Built (December 9, 2026; P24 580 to 583): the HUD unit panel's weapon line breaks only inside
  the weapon's name or after the " · " that follows it, so the stats go whole to line two, as
  HudScreen2 draws them, with the chip and mark top-aligned (580). BUG-120: "Waiting for the other
  maps" no longer shows on a viewed map while the seat can act or owes its End Turn there
  (`CoopViewModel.can_act_on`, 581). BUG-119: captures 400, 492 and 499_coop_seat_colours and
  `coop_frame_cases.gd`'s `_win` record the map's turn when they stage its end. At low zoom, with
  the item slots shown, the intent chip may move left of its tile's centre to clear a
  neighbour's slots (582); item slots alone move inside the map area at its edge (583). Removed:
  `EnemyBannerPanel`, `DarknessBannerPanel`, `PhaseBannerLabel` (battle theme), `IntentRuleLabel`
  (both themes) and `IntentViewModel.Entry.action_text`. P24 301: in co-op, every seat's Opening
  swap takes the host's own setting (`CampaignService._fill_seat_settings`); the client's
  seat-settings message is still sent but unread, for removal at BF37. P24 308 and 562 markers
  removed. Comments and lines over 100 columns fixed in the files it touched.
- Points still open after the build: rows 580 to 583 wait on the user; the board's weapon-line
  styling (the name bold at 13, the stats muted at 12) isn't built; the rune ✕'s 32 px hit area
  (230 (b)) isn't built; `ForecastViewModel.Flash` has no Block; literal colours in `ui/battle`
  listed for UR24 (P24 36, 37); `panel_host` keeps the 330 column, as P24 479 docks it.

### Finish

**UR22: the motion pass.** Lane C's slot · medium · 🟢 · depends on: UR13, UR20.
- Its sequences stay here, not folded into the screen steps (user, December 7, 2026).
- Each screen step builds its own enter, exit and stagger through Motion; the radial menu and the
  banners build theirs. UR22 builds the rest of `motion.md`'s table: the map's floor reveal, the
  stop press and route dash, the event pick, the Armory's buy and refusal, the Camp Feast, the
  victory sequence, the reward deal, the co-op vote, route draw and swap offer.
- Tests: each sequence completes under `instant` and turns to fades under `reduced`.
- Built (December 8, 2026; P24 500 to 519): the map's floor reveal, the stop press, route dash
  (`RouteDash`) and push in, the pull out on a return; the event pick's slide and gold flight;
  the Armory's pulse, icon flight and gold tick, and its refused shake; the Camp Feast's bar
  fills and "+N" (`FlyAmountLabel`); the victory ribbon's unfurl, the grade rows landing as the
  gold counts up and the level-up pop; the reward cards' deal and lift; the co-op vote pip's drop
  and line fade, the route draw's frame (`RouteDrawFrame`, steps from a seed every seat derives
  alike) and the swap offer's slide and pulse. `Motion` gains `unfurl()`, and `track()` ends a
  tween at once under `instant`; the flights go through `RunMotion` and the run bar's additive
  `get_value()` and `count_gold()`. Any press ends a sequence at its end and still acts; focus
  lands as without motion. Tests: `tests/motion/sequence_parts_cases.gd`,
  `tests/ui/campaign/screen_motion_cases.gd`. Capture group `499_zzzzzzzzzz_motion`.
- Points still open: HP doesn't fly on an event pick, as the run bar shows none; the swap offer
  is the map's swap status, with no card of its own (P24 516); the heal "+N" colour is set in
  code until a step owns both themes (518).

**UR28: the map and the enemy phase.** high · 🟡 · depends on: UR27. Lane A.
- The December 10 playtest's map, targeting and enemy-phase fixes (RF-088, RF-090, RF-092,
  RF-093, RF-095, BUG-124); UR28 was split from UR30, the panels (user, December 10, 2026).
- Built (December 10, 2026; P24 610 to 627): the right column 330 wide at all times, so docking
  only crossfades it with the forecast and the map keeps one size (`docked_map_right` removed);
  an Attack with one target goes straight to its forecast; a move hover shows the re-planned
  intents' damage on the HP bars (`MovePreview.intent_damage`); intent lines solid in each kind's
  colour, with no order number or dash, the arrowhead an `IntentLine.arrowhead` texture; in
  playback the acting enemy's defender is marked, a Block gain holds 0.25 s, each unit, item and
  army trigger gets a 0.4 s beat, a click or Accept skips to the result, and the enemy phase
  waits for its banner; Start on the turn bar during the swap, the swap window tucking off the
  map within one tile of the pointer or cursor (`SwapWindow.set_open`); the tile cursor and the
  move and attack tiles from Godot_FE's grid sprites (`assets/sprites/grid/`), animated at 5 fps.
- Points still open after the build: rows 612, 613, 616, 618, 619, 623 to 627 and 481 wait on
  the user; terrain fires no trigger fact, so it has no beat (618); the arrows wait for request 7.

**UR6g: army, gear and New Run's sizes.** high · 🟡 · depends on: UR6f. Lane B.
- RF-098, BUG-128 and P24 608 (answered December 10, 2026).
- Built (December 10, 2026; P24 630 to 632, 645, 646): the army view on the starting offer,
  Guildhall, Armory and placeholder screens (U, L3 or an Army button); Compare (`GearCompare`)
  and unit detail (`ArmyUnitDetail`) from the army view and re-gear; the stat change at the right
  of each row in "Where does it go"; fallen units out of re-gear, their items moved to the convoy
  at the combat's end, past its cap (the user's answer); the Camp's bars in the battle's ally
  colour; New Run and the lobby's picker on one layout (the hero column 400 at 96, the details
  672 at 560, the details' top at 83, 12-unit gaps, weight 600, `CommanderNameLabel`).
- Points still open after the build: rows 630 to 632, 645 and 646 wait on the user; the army
  view on Lane C's screens; game-vision.md's fallen-unit line to match the convoy rule.

**UR31: the post-combat screen, Treasure's chest and event keywords.** medium · 🟡 · depends on:
UR22. Lane C.
- RF-096 (one screen), RF-097 and BUG-130, the parts that don't wait for request 7.
- Built (December 10, 2026; P24 650 to 662): the victory on one screen, as Victory draws it, with
  the grades landing then the bars filling and one press ending the play; a level-up as a
  "Level N" chip and gains line on its unit's report card (`LevelUpCard` removed); the report two
  cards to a line, scrolling within its room; Treasure's chest shut on entry, a press revealing
  its contents locally and Take sending today's command, with one texture per look for the art
  to come; the event story, option and outcome texts through `EffectText`, the 11 events' data
  tagged with keyword markup.
- Points still open after the build: rows 652 to 658, 661 and 662 wait on the user; the ribbon's
  subtitle (656); the run-lost screen, the chest's art, event backgrounds and reward previews
  wait for request 7.

**UR32: map-search picks.** high · 🔴 · depends on: UR31. Lane B.
- RF-089 and BUG-125: each searched house or weapon rack adds a pick at the combat's end.
- Built (December 10, 2026; P24 710 to 719): a rack's weapon or a house's consumable becomes a
  `SearchPick`, three offers with the find first, after the combat's own rewards in the order
  searched, each named ("From the house", "From the weapon rack") and skippable; a take placed
  as the item pick, so a full convoy asks which item to scrap; house gold still paid at once;
  per seat in co-op. Save: `economy` 3 → 4 (`search_picks`). Network: `search_pick` command, no
  revision bump.
- Points still open after the build: rows 716 to 719 wait on the user; chests and shelves still
  lose a find to a full convoy (713); the HUD piece and the house art wait for request 7.

**UR33: level-up growths and the army view on Lane C's screens.** low · 🟡 · depends on: UR31,
UR6g. Lane C.
- RF-086's level-up growth % and RF-098's army view on the screens Lane C owns.
- Built (December 10, 2026; P24 690 to 693): each gained stat's growth % after its points on the
  victory card's level-up line; the army view on Treasure, the event screen (on the steps that
  show Team) and the results (Rewards only) by U, L3 or an Army button, through `ArmyViewLink`;
  the victory overlay drops to canvas layer 2 while the view shows, so unit detail opens over it.
- Points still open after the build: rows 690 to 693 wait on the user; `VictoryOverlay.ARMY_LAYER`
  goes once unit detail's pop-up sits above layer 5 (Lane A).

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
| `ui_cancel` loses Start | Input map | Esc, B, Start | Esc, B | Done (UR4) | every `ui_cancel` reader, hint bars | 🟡 |
| `end_turn`, `toggle_danger_zone`, `open_runes`, `event_log_focus` pad bindings | Input map | Y, View, R3, RS → | ☰ held, R3, X, View | Done (UR4) | battle controller, hint bar, co-op battle | 🟡 |
| New actions `open_menu`, `ally_maps`, `find_objective`, `forecast_details`, `intent_info`, `ready_toggle`, `team_panel`, `compare_item`, `open_army`, `open_heirlooms` | Input map | — | Added | Proposed (UR4, UR7, UR8, UR12, UR15, UR16, UR18) | `project.godot`, input blocks | 🟢 |
| `Motion` | Autoload | — | Added | Proposed (UR3) | `project.godot` | 🟡 |
| `SettingsData.SCHEMA_VERSION` | Save format | 3 | 4, then 5 | Proposed (UR3, UR20) | `save-system.md`, settings tests | 🟡 |
| `CampaignData.SCHEMA_VERSION` | Save format | 2 | 3 | Done (UR6) | `save-system.md`, summary tests, co-op fingerprint | 🔴 |
| Out-of-battle screens swapped by a host, not `change_scene` | Scene flow | scene change | host slot | Done (UR5) | router, captures, run screen tests | 🟡 |
| The Start screen | Scene flow | boot → Start → Save Select → Main | boot → Main, with the last chosen save file open; Save Select only when none can be opened, or from Main's Change save | Done (UR6) | router flow notes, `save-system.md` Layout, capture 100 | 🟡 |
| `action_menu.tscn` | Scene | a list | a radial menu | Proposed (UR17) | battle controller, captures | 🟡 |
| `intent_icon.tscn` | Scene | pixel art | SVG icons | Proposed (UR16) | intent display | 🟢 |
| The event option definition | Data | — | an optional outcome text `@export` | Done (UR9) | events data, content tests | 🟢 |
| `EventChooser`, `EventOptionCard`, `EventOutcomeSummary`, `EventStory` | Class, scenes | their own buttons, an HBox story | the shared pickers inside the chooser, re-signatured `show_entries`, `show_option`, `show_outcome` | Done (UR9) | event cases, `KeyRecruitPicker`, captures 450 to 503 | 🟡 |
| `HpBar` (`ui/battle/unit/hp_bar.gd`) | Class, exports | the token's bar, `block_style` (badge or segment), darkness stripes | the shared bar for every screen, Block after HP, no `block_style` (P24 197); moved to `ui/common/bars/`, a `Control` (P24 220) | Done (UR14b) | `unit_info`, forecasts, Camp, Victory, unit detail | 🟡 |
| `StancePips` | Class | the token's Stance | the token keeps it, its flash colour gone; the panel draws the new `StanceBar` | Done (UR14b) | `unit_info`, unit panel, unit detail | 🟡 |
| `TurnTrackCell`, `TurnTrack`'s cell and par exports | Class, scene, exports | the cell track | removed; the panel is text (P24 190) | Done (UR14b) | `battle_hud.tscn`, `hud_view_model.gd`, theme `TrackCell*` | 🟡 |
| `TileInfo`, `TileObjectiveLine` | Class, scene | the Tile panel and its objective line | replaced by `TerrainCard` (P24 199) | Done (UR14b) | `battle_hud.tscn`, battle HUD cases | 🟡 |
| `battle_hud.tscn` columns | Scene (structural) | Tile panel left, Log right | Log left, Tile panel right, Runes on top | Done (UR14b) | layout cases, captures | 🟡 |
| `event_log_focus` (View, L) | Input meaning | focuses the Log | opens and closes it, focusing it when open (P24 204) | Done (UR14b) | battle controller, hint bar | 🟢 |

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
