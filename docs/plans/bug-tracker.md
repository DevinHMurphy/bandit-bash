# Bug Tracker

**Created:** November 6, 2026. **Last updated:** November 30, 2026.

Every known defect in `bandit-bash/`, from playtests, build reports and reviews. It works under the
[orchestrator](game-orchestrator.md): the orchestrator session triages new rows, batches them into
fix steps, issues the prompts and closes rows on merge. Missing features and design changes go in
the plans and the orchestrator's Design items, not here.

## How it works

- **Adding a bug:** anyone (the user, the orchestrator, a build agent's report) adds a row to
  [Open bugs](#open-bugs) with status **New** and a details section below it. IDs are `BUG-NNN`,
  the next free number, never reused or renumbered.
- **Triage** (orchestrator): set the severity and the area (plan), check the expected behaviour
  against `game-vision.md` and the plan, and either assign the bug to a fix step or ask the user.
  A bug whose expected behaviour the vision doesn't settle is **Needs decision** until the user
  answers (CLAUDE.md §1: never silently fix, never silently port).
- **Fixing:** a fix step names its bugs (for example *BF1: BUG-002, BUG-004*). Every fixed bug gets
  a regression test that fails before the fix. A build agent that finds a bug outside its step
  reports it ("found, not fixed"); the orchestrator adds the row.
- **Closing:** on merge the orchestrator sets **Fixed** with the merge commit and moves the row to
  [Closed bugs](#closed-bugs). The user may mark a fixed bug **Verified** after a playtest, or reopen
  it.

**Severity**

| Level | Meaning |
|-------|---------|
| S1 | Crash, a soft-lock, a corrupted or lost save, or a rule broken so a fight can't be played fairly |
| S2 | A wrong rule, number or preview the player acts on (the forecast, ranges, intents) |
| S3 | Wrong or missing feedback; a workaround exists |
| S4 | Cosmetic, docs or text |

**Status:** New · Needs decision · Assigned (step) · Fixed (commit) · Verified · Won't fix · Can't reproduce ·
Not a bug.

## Open bugs

| ID | Title | Area | Sev | Status | Found | Fix step |
|----|-------|------|-----|--------|-------|----------|
| [BUG-002](#bug-002-the-forecasts-crit-chance-ignores-current-stance) | The forecast's crit chance ignores current Stance | P02 / P07 | S2 | Fixed (BF1 merge, November 19, 2026) | November 6, 2026, user playtest | BF1 |
| [BUG-003](#bug-003-save-systemmd-says-a-battle-retry-repeats-ids) | save-system.md says a battle retry repeats ids | P00 / P02 | S4 | Fixed (CC9, dfad90b, merged November 19, 2026) | November 5, 2026, CC10 report | CC9 |
| [BUG-004](#bug-004-an-enemy-with-an-attack-intent-moves-and-doesnt-attack) | An enemy with an attack intent moves and doesn't attack; the next enemy hits its target | P05 / P07 | S2 | Tabled (user, November 18, 2026; not in BF1) | November 6, 2026, user playtest | — |
| [BUG-005](#bug-005-unit-detail-shows-the-type-id-not-its-name) | Unit detail shows the type id, not its name | P07 | S4 | Fixed (UL3 merge, November 19, 2026) | November 7, 2026, UI11 report | UL3 |
| [BUG-006](#bug-006-netlog-raises-an-engine-error-once-the-peer-is-cleared) | NetLog raises an engine error once the peer is cleared | P00 / P10 | S3 | Fixed (BF1 merge, November 19, 2026) | November 9, 2026, O3 report | BF1 |
| [BUG-008](#bug-008-a-mirror-keeps-a-used-up-consumable) | A mirror keeps a used-up consumable, so its hash differs from the host's | P02 / P11 | S2 | Fixed (BF1 merge, November 19, 2026) | November 13, 2026, CT5 report | BF1 |
| [BUG-012](#bug-012-loading-the-map-pools-in-a-test-leaks-resources) | Loading `CombatMapPools.load_default()` inside the board suite's route case leaves 74 objects and 58 resources in use at exit | P04 (map pools) / tests | S4 | Fixed (BF29 merge, December 1, 2026: the engine leaks compiling the suite's script; the test's pool check restored) | November 16, 2026, MP10a report | BF29 (Lane C) |
| [BUG-014](#bug-014-a-runs-runes-never-reach-the-battle) | A run's runes never reach the battle, and a cast or discard never reaches the run | P08 (battle bridge) | S2 (latent: no run grants runes yet) | Fixed (RN9 merge, November 20, 2026) | November 18, 2026, UI14 report | RN9 |
| [BUG-015](#bug-015-the-unit-panels-details-button-cant-be-clicked) | The unit panel's Details button can't be clicked: the panel follows the hovered unit, so moving the mouse to it changes or hides the panel | P07 (unit panel) | S2 | Fixed (UL3 merge, November 19, 2026) | November 18, 2026, user playtest | UL3 (ui-lift.md) |
| [BUG-016](#bug-016-steamnetworklocal_peer_id-errors-once-the-peer-is-cleared) | `SteamNetwork.local_peer_id()` errors once the peer is cleared | P10 | S4 | Fixed (NT1 merge, November 19, 2026) | November 19, 2026, BF1 report | P10 NT1 |
| [BUG-017](#bug-017-choosing-a-map-node-by-keyboard-logs-a-grab_focus-error) | Choosing a map node by keyboard logs `grab_focus: !is_inside_tree()` | P08 (campaign map) | S4 | Fixed (RN7 merge, November 19, 2026) | November 19, 2026, UL7 report | — |
| [BUG-018](#bug-018-fact-playback-holds-the-next-batch-for-the-last-facts-full-wait) | Fact playback holds the next batch for the last fact's full wait | P07 (playback) | S3 | Fixed (BF3 merge, November 19, 2026) | November 19, 2026, UL6 report | BF3 |
| [BUG-019](#bug-019-player-units-cant-attack-breakable-map-objects) | Player units can't attack breakable map objects (debris, powder kegs) | P07 (target list) | S2 | Fixed (BF4 merge, November 20, 2026) | November 19, 2026, user | BF4 |
| [BUG-020](#bug-020-a-broken-breakables-token-stayed-on-the-board) | A broken breakable's token stayed on the board | P07 (board) | S3 | Fixed (BF4 merge, November 20, 2026) | November 19, 2026, BF4 report | BF4 |
| [BUG-021](#bug-021-an-infused-basic-weapon-scraps-for-0-gold) | An Infused Basic weapon scraps (and trades in) for 0 gold | P08 (prices) | S3 | Fixed (EV4 merge, November 20, 2026) | November 20, 2026, RN8 report | EV4 (note sent November 20, 2026) |
| [BUG-022](#bug-022-an-enemys-second-move-ending-in-a-wait-crashes-the-enemy-phase) | An enemy's second move ending in a Wait crashes the enemy phase (the Bloodhound after a kill) | P05 (enemy plans) | S2 | Fixed (BF5 merge, November 20, 2026) | November 20, 2026, EN13 report | BF5 |
| [BUG-023](#bug-023-an-untyped-empty-literal-from-a-ternary-fails-in-a-typed-slot) | An untyped `[]` from a ternary fails at runtime in a typed Array slot (three latent places) | P01 / P08 / tests | S3 (latent) | Fixed (BF8 merge, November 22, 2026) | November 20, 2026, BF5 report | EN14 fixed effect_engine.gd; BF7 fixed the victory test (merged November 22, 2026); BF8 `starting_offer_view.gd` |
| [BUG-024](#bug-024-battles-dont-save-at-the-end-of-a-player-phase) | Battles don't save at the end of a player phase: a crash loses every move since Begin | P00 / P07 (battle checkpoints) | S2 | Fixed (BF6 merge, November 20, 2026) | November 20, 2026, P11 plan report | BF6 |
| [BUG-025](#bug-025-openeventcommand-accepts-an-unknown-that-rolled-a-shop) | `OpenEventCommand` accepts an Unknown that rolled a shop, Treasure or combat | P09 (event commands) | S3 (latent) | Fixed (CO9 merge, November 21, 2026) | November 20, 2026, RN10 report | a Lane C step (CO9) |
| [BUG-026](#bug-026-the-event-panels-deferred-focus-has-no-in-tree-guard) | The event panel's deferred focus has no in-tree guard (BUG-017's pattern) | P09 (event screen) | S4 | Fixed (CO12 merge, November 22, 2026) | November 20, 2026, RN10 report | a Lane C step (CO12) |
| [BUG-027](#bug-027-burglars-roll-shows-no-effect-text) | Burglar's Roll shows no effect text, only "(1 use this combat)" | P03 / P07 (effect text) | S3 | Fixed (TX1 merge, November 20, 2026) | November 20, 2026, user | TX1 |
| [BUG-028](#bug-028-a-weapons-own-effects-dont-show-in-unit-detail) | A weapon's own effects (lifesteal, extra strikes) don't show in unit detail's gear row | P07 (unit detail) | S3 | Can't reproduce (TX1, November 20, 2026: the gear row already shows a weapon's effect lines and AtkX; regression cases added) | November 20, 2026, user | TX1 |
| [BUG-029](#bug-029-the-node-placeholder-says-this-node-isnt-built-yet) | The node placeholder says "This node isn't built yet", but now shows only for an Unknown with no event to draw | P08 (campaign UI) | S4 | Fixed (RN12 merge, November 21, 2026) | November 20, 2026, BF6 report | RN12 |
| [BUG-030](#bug-030-the-save-debug-panels-doc-calls-its-end-player-phase-the-only-battle-save) | The save debug panel's doc calls its End Player Phase the only battle save besides Begin | P00 (debug panel) | S4 | Fixed (BF7 merge, November 22, 2026) | November 20, 2026, BF6 report | BF7 |
| [BUG-031](#bug-031-a-continued-runs-instance-ids-drift-from-an-uninterrupted-ones) | A continued run's instance ids drift from an uninterrupted one's, so heirloom reactions can fire in another order after a quit | P08 / P01 (campaign session) | S2 | Fixed (RN11 merge, November 20, 2026) | November 20, 2026, RN11 | RN11 |
| [BUG-032](#bug-032-the-campaign-maps-class-doc-says-every-non-combat-node-goes-to-the-placeholder) | The campaign map's class doc says a non-combat node goes to the placeholder | P08 (campaign UI) | S4 | Fixed (CO10 merge, November 22, 2026) | November 21, 2026, RN12 report | the next Lane B step touching `ui/campaign/` (CO10) |
| [BUG-033](#bug-033-event-busmd-lists-only-five-campaign-commands) | event-bus.md lists only five campaign commands; about 20 more exist | P01 / P08 (docs) | S4 | Fixed (CO20, November 23, 2026) | November 21, 2026, RN12 report | — |
| [BUG-034](#bug-034-leavenodecommand-doesnt-wait-for-an-open-events-seats) | `LeaveNodeCommand` doesn't wait for an open event's seats to choose; leaving after a pending Fight skips the surprise combat | P08 / P09 (leave rules) | S3 (latent) | Fixed (CO16 merge, November 23, 2026: Leave at an open event is refused until every seat chose and any surprise combat was fought) | November 21, 2026, CO9 report | CO16 (Lane C) |
| [BUG-035](#bug-035-the-intents-refresh-after-each-player-action-blocks-the-main-thread) | The intents refresh after every player action blocks the main thread: 0.78 s (release) and 6.3 s (debug) on the boss board | P05 (intents) | S3 | Part fixed (EN16 merge, November 22, 2026: debug 6.1 → 1.1 s on the boss board) | November 21, 2026, EN15 report | the release part (0.25 s key, 0.83 s boss, main thread): EN18, after CO2 (P05 question 53 (a)) |
| [BUG-036](#bug-036-a-resumed-frozen-maps-turn-cant-end) | A resumed frozen map's turn can't end: `PhaseRunner.seats_with_units` counts only the map's own seats, not a sender's unit on it | P11 (co-op battles) | S2 (latent: only tests send) | Fixed (CO2 merge, November 22, 2026) | November 22, 2026, CO1 report | CO2 (Lane D) |
| [BUG-037](#bug-037-a-map-that-received-units-keeps-its-speed-bonus) | A co-op map that received units keeps its speed bonus: `SeatOutcome.has_received_units` is never set | P11 (co-op rewards) | S3 (latent: co-op battles show the placeholder) | Fixed (CO5 merge, November 22, 2026) | November 22, 2026, CO2 report | CO5 (Lane B, owns `campaign_session.gd`) |
| [BUG-038](#bug-038-a-unit-sent-to-a-frozen-map-with-no-free-tile-never-lands) | A unit sent to a frozen map with no free tile never lands, so the run waits forever | P11 (co-op battles) | S2 (latent) | Fixed (CO3 merge, November 23, 2026); decided (user, November 22, 2026): the unit returns to its sender's map and the frozen map counts as unreachable, so `is_run_lost()` can end the run | November 22, 2026, CO2 report | CO3 (Lane D) |
| [BUG-039](#bug-039-loot-found-on-a-map-never-reaches-the-run) | Loot found on a battle map (`MapState.found`) is never given to the run at the battle's end, and is filed under the looting unit's seat rather than the map owner's | P04 / P08 (map loot, battle end) | S2 (solo too: confirmed by CO14, all map loot was lost) | Fixed (CO14 merge, November 23, 2026) | November 23, 2026, CO8 report | Lane B (with CO14) |
| [BUG-040](#bug-040-a-1-seat-multiplayer-run-that-loses-never-ends) | A 1-seat multiplayer run that loses its battle never ends | P11 (run end) | S4 | Fixed (CO14 merge, November 23, 2026) | November 23, 2026, CO8 report | Lane B (with CO14) |
| [BUG-041](#bug-041-skipping-playback-never-stops-for-key-moments) | Skipping playback never stops for key moments: `FactPlayback.pause_hook` is never set, though `battle_view.gd`'s skip doc says the skip stops for them | P07 (playback) | S3 | Fixed (EN19 merge, November 23, 2026: the controller sets `pause_hook` to CO15's stop rule, shared; skip and hold stop in solo and co-op) | November 23, 2026, CO15 report | EN19 (Lane A) |
| [BUG-042](#bug-042-the-enet-pair-case-times-out-under-full-run-load) | The ENet pair case ("two instances on one machine play a battle to its end") times out at its 150 s step limit during a full run while other builds run on the machine; it passes alone | P10 (tests) | S4 (test only) | Fixed (BF11 merge, November 23, 2026: a 60 s no-progress limit per instance, 270 s in all, a 300 s backstop; a failure names the step, each map's last fact, the seed and both logs' tails) | November 23, 2026, NT7 merge | BF11 (Lane E) |
| [BUG-043](#bug-043-mirrors-diverge-on-a-map-two-seats-share) | Mirrors diverge on a map two seats share (a swap's visitor, a landed send): `PhaseRunner.start()` drops a seat from `seats_to_start` and `end_turn()` adds it to `ended_seats` without recording a fact, so after the first seat's Start or End Turn every mirror's state differs from the host's | P11 / P10 (co-op battles on mirrors) | S2 (latent until clients play co-op battles live) | Fixed (CO23 merge, November 23, 2026: `TURN_ENDED = 52` and `SEAT_STARTED = 53` on every map, solo too; CO16's 4-seat case keeps its swap) | November 23, 2026, CO16 report | CO23 (Lane D) |
| [BUG-044](#bug-044-capture-group-491-fails-every-capture-run) | Capture group 491 (NT6's) logs "No multiplayer peer is assigned" from `net_relay.gd:505` since NT7 and CO15, so every capture run reports FAIL at every size though the shots are fine | P10 / P14 (captures) | S3 (every UI step's capture verdict is FAIL) | Fixed (BF11 merge, November 23, 2026: group 491 gives its calls Godot's offline peer; no game change) | November 23, 2026, CO13 report | BF11 (Lane E) |
| [BUG-045](#bug-045-the-intent-rule-tooltip-draws-off-the-top-edge) | The intent rule tooltip on a unit in the map's top row draws off the screen's top edge | P07 (battle HUD) | S4 | Fixed (EN19 merge, November 23, 2026: flips below, clamped on both axes, re-placed as the camera moves) | November 23, 2026, CO13 report | EN19 (Lane A) |
| [BUG-046](#bug-046-a-co-op-battle-stalls-after-one-map-ends) | A co-op battle can stall after one map ends: the other map's enemy phase ends, the darkness advances, then no player phase starts and the map never finishes | P11 (co-op battles) | S2 (a co-op battle can't finish; about half of BF11's full runs) | Closed, not an engine bug (CO23 merge, November 23, 2026): on both seeds one map was won and the other froze when its last player unit fell, which is correct; the pair's test driver never sent to the frozen map or played units on a teammate's map. CO23 fixed the driver, unpinned the seed and added both seeds as harness cases | November 23, 2026, BF11 report | Lane D (CO23 if noted) |
| [BUG-047](#bug-047-a-client-mirror-loses-its-battle-at-a-forfeit) | Two `ClientMirror` gaps at a forfeit: any accepted campaign batch during a battle closes the mirror's battle, so a forfeit closes every client's battle; after the battle ends a mirror keeps the forfeited seat, so the host's next capture is refused ("a capture for seats") | P10 / P11 (mirrors) | S2 (latent until clients play live) | Fixed (CO18 merge, November 23, 2026: only the battle-end batch closes a mirror's battle; a mirror accepts a capture without a seat that left; no mirror calls `forfeit()`) | November 23, 2026, CO22 report (P11 question 152) | CO18 (Lane E) |
| [BUG-048](#bug-048-a-client-leaving-an-individual-event-is-sometimes-refused) | Intermittent: CO16's "a client leaves the individual event on every mirror" (`tests/net/coop_campaign_cases.gd`) is sometimes refused with "seat 0 hasn't chosen at the event", and the battle-hash case after it then checks nothing | P11 / P10 (events on mirrors) | S3 (a test flake, or a real ordering race in BUG-034's Leave rule) | Fixed (BF12 merge, November 23, 2026): a test bug. A full convoy refused the host seat's event choice, so none was sent; the choice now falls back to scrapping the new item, and a seat with no valid choice fails a check | November 23, 2026, BF11 report | Lane C |
| [BUG-049](#bug-049-a-held-pad-trigger-turns-fast-forward-back-on-after-a-stop) | After a key-moment stop, a pad trigger (RT) held past halfway may turn fast-forward straight back on: `_unhandled_input` counts every non-echo `fast_forward` event with `is_pressed()` as a press, and a held trigger keeps sending motion events | P07 / P11 (fast-forward) | S3 (by reading, not reproduced; in co-op since CO15) | Fixed (UL12 merge, November 23, 2026: a press counts only on the up-to-down edge, for keys, buttons and the trigger) | November 23, 2026, EN19 report | Lane A |
| [BUG-050](#bug-050-the-enet-pair-hosts-battle-stops-moving-in-full-runs) | The ENet pair case's host stops moving for 60 s mid-battle in some full runs (`PAIR FAILED host: nothing moved for 60 s, at step PLAY`); the client then loses the host and fails as "the run's session ended". Passes with `net` alone | P10 (tests, or a real stall) | S2 until shown to be the test | Fixed (BF13, November 23, 2026): the test's driver | November 23, 2026, UL12 report and the UL12 and CO17 merge | — |
| [BUG-051](#bug-051-netlog-calls-get_unique_id-on-a-closed-peer) | When an ENet client loses its host, `NetLog.info` in `steam_network.gd`'s disconnect handler calls `multiplayer.get_unique_id()` on a peer that is set but closed; the engine prints "ERROR: The multiplayer instance isn't currently active" | P10 | S4 | Fixed (BF15, November 24, 2026) | November 23, 2026, BF13 report | — |
| [BUG-052](#bug-052-co-op-starting-heirloom-route-loop-locks-the-host-out) | Co-op starting heirloom: once one player picks, the host's screen reloads every frame and that player is locked out; the client sends a route notice in a loop | P08 / P11 | S1 | Fixed (BF14's loop fix, then P18 RC1, November 24, 2026: one routing authority, the team waits on the offer) | November 23, 2026, the user's live network test | — (live recheck at NT8b) |
| [BUG-053](#bug-053-cleave-splashes-the-unit-it-struck) | Cleave's 2 splash damage also hits the unit the attack struck, so that unit takes the hit plus 2 (Brute, Brigand Captain, Powder Baron) | P01 / P05 (effects, content) | S2 | Fixed (BF16, November 25, 2026) | November 24, 2026, the user's playtest | — |
| [BUG-054](#bug-054-starting-heirloom-tags-cover-the-other-choices) | On the starting heirloom screen, a card's keyword tags cover the other choices | P07 / P08 (UI) | S3 | Fixed (UL13, November 29, 2026) | November 24, 2026, the user's playtest | — |
| [BUG-055](#bug-055-editor-resaves-change-the-build-fingerprint) | An editor resave of a map or data file (an added `uid`, a scene given a random `uid`) or a different line-ending checkout changes the build fingerprint, so two machines running the same commit are refused as a build mismatch | P10 | S2 | Fixed (BF15, November 24, 2026) | November 23–24, 2026, the user's two-machine test | — |
| [BUG-056](#bug-056-the-boss-s-end-in-co-op-strands-clients) | In co-op the Boss's End run checks only that the Boss is beaten, routes only the host, and leaves clients on a dead victory overlay | P08 / P11 | S1 | Fixed (P18 RC4, November 29, 2026) | November 24, 2026, P18 inventory | — |
| [BUG-057](#bug-057-a-refused-leave-gives-up-unclaimed-rewards) | On the co-op results overlay, a Leave the rules refuse still sends that seat's skip commands first, giving up its unclaimed rewards | P08 / P11 | S2 | Fixed (P18 RC4, November 29, 2026) | November 24, 2026, P18 inventory | — |
| [BUG-058](#bug-058-a-co-op-start-can-read-as-a-rejoin) | Over ENet a normal co-op start can read as a rejoin: the run's data can reach a client before the route to Loading, so the client opens its offer alone | P11 | S2 | Fixed (P18 RC1, November 24, 2026) | November 24, 2026, BF14 report (P11 question 193) | — |
| [BUG-059](#bug-059-an-attacker-is-caught-in-its-own-area) | An attacker next to its target is caught in its own target-centered area: a Raider at range 1 takes its own 3 Trample splash, a Hexer or Hex Matron at range 1 loses 1 Stance to its own Curse | P01 / P05 (effects, content) | S2 | Fixed (BF16, November 25, 2026) | November 24, 2026, BF16 report (P01 question 89) | — |
| [BUG-060](#bug-060-charge-no-longer-triggers-at-mov-4) | On `map_gameplay_rework`, the Hakkapel's Charge ("while this unit moved 4+ tiles this turn: +2 damage") no longer triggers now that Mounted units have MOV 4 (RF-054); other movement-dependent effects may be hit too | P03 / P01 (content, effects) | S2 | Fixed (BF17, November 29, 2026, on `map_gameplay_rework`) | November 29, 2026, the user's playtest | — |
| [BUG-061](#bug-061-tiles-moved-carry-into-the-other-sides-phase) | A unit's tiles moved this turn lasted until its own side's next Phase Start, so Charge and Trample fired on counters in the other side's phase and Steady Aim was lost on counters after a move | P01 / P03 (effects, content) | S2 | Fixed (BF17 on the rework, November 29, 2026; on dev with BF21 the same day) | November 29, 2026, BF17 report (P01 question 91) | — |
| [BUG-062](#bug-062-key-heirloom-picker-tags-may-cover-choices) | The victory screen's key heirloom picker (`KeyHeirloomPicker`) shows cards in a row like the starting offer, so its keyword tags very likely cover the other choices (BUG-054's cause) | P15 (UI) | S3 | Can't reproduce (BF18, November 29, 2026: one card with Back below; the column beside it covers nothing) | November 29, 2026, UL13 report (P07 question 49) | — |
| [BUG-063](#bug-063-the-enemy-hover-tooltip-goes-under-the-hud) | The enemy hover tooltip is kept inside the window, not the board's area, so near the board's left or right edge the HUD's columns cover it (capture 204); the captures' issue scan doesn't detect a tooltip over a sibling | P15 (UI) | S3 | Fixed (BF18, November 29, 2026) | November 29, 2026, UL13 report (P07 question 49) | — |
| [BUG-064](#bug-064-co-op-seeded-battles-stall-in-the-enemy-phase) | On `map_gameplay_rework`, some co-op seeded battles stop with a map unfinished in the enemy phase: both maps (seeds C, D, 12, 16, 1A, 9E37-79B9-7F4A-7), or s0 right after seat 1 sends (seeds 6, 8, B, 5D, 77, F). Not known whether the engine or the test driver stalls | P11 (co-op) | S2 | Not a bug (BF19, November 29, 2026: lost co-op runs; the test text read like a stall) | November 29, 2026, CT16 reports | — |
| [BUG-065](#bug-065-key-heirloom-picker-column-opens-in-the-wrong-place) | When the key heirloom picker opens, it focuses the card before its layout settles, so the card's keyword column shows at the window's top right instead of level with the card (BF18 capture 216); it covers no choice | P15 (UI) | S3 | Fixed (BF20, November 29, 2026) | November 29, 2026, BF18 report (P07 question 51) | — |
| [BUG-066](#bug-066-the-battle-hint-bar-clips-its-last-hint) | The battle hint bar's last hint is cut off ("… B Pa"), and it writes pad keys as text ("D-pad up/D-pad down/…") where the victory bar shows button glyphs (captures 207, 217; already in 497's shots). The capture scan doesn't flag a clipped hint | P15 (UI) | S3 | Fixed (BF22, November 29, 2026) | November 29, 2026, UL15 report | — |
| [BUG-067](#bug-067-several-hints-share-one-stick-glyph) | Several hints share one pad glyph, so a player can't tell them apart by their key: on Xbox, Runes, Log, Heirlooms and Scroll all read "RS"; on PlayStation, Log, Heirlooms and Scroll draw the same stick glyph | P15 (UI) | S3 | Fixed (UL16, November 29, 2026) | November 29, 2026, BF22 report | — |
| [BUG-068](#bug-068-the-hint-bar-cuts-its-glyphs) | Every hint bar cuts its key glyphs top and bottom: its text box is 16 px tall (40 px bar, 12 px margins) against 20 px glyphs, 5 px too tall at every size (TL3's scan; shot 04, the Enter glyph's top edge missing) | P15 (UI) | S3 | Fixed (UL17, November 29, 2026) | November 29, 2026, TL3 report | — |
| [BUG-069](#bug-069-an-abandoned-threaded-route-load-is-never-collected) | When a newer co-op route wins mid-load, the abandoned threaded load is never collected with `load_threaded_get`, so it leaks a little until that path is requested again | P10 (routing) | S4 | Fixed (RC6, November 30, 2026) | November 29, 2026, RC3 report | — |
| [BUG-070](#bug-070-a-client-sends-the-host-only-roll-command) | On a client, Treasure, Armory and Guildhall send the host-only roll command; the host refuses it ("already rolled") once per visit | P11 (co-op campaign) | S4 | Fixed (BF23 merge, December 1, 2026) | November 30, 2026, RC6 report | Lane B follow-up |
| [BUG-071](#bug-071-the-enet-real-screen-pair-sometimes-fails-under-full-run-load) | The ENet real-screen pair (RC6's two cases) sometimes fails in full runs, both cases at once: the event's battle is lost so the route can't go on, or both maps end and then nothing moves for 60 s at step RUN. Also fails with `net` alone (TL4: 3 of 3), though the orchestrator's `net` reruns passed 3 of 3 | P10 (tests, or a real stall) | S2 | Fixed (BUG-071 merge, December 1, 2026): the test's random seed; its two stalls are BUG-073 and BUG-076 | November 30, 2026, UL19 report and the UL19 merge | Lane E |
| [BUG-072](#bug-072-the-content-fingerprint-differs-between-windows-and-macos) | Windows and Mac builds of the same commit refuse each other (BUILD_MISMATCH): the content digest lists files with `DirAccess.get_files_at`, which skips dotfiles as hidden on macOS but not on Windows, so Windows hashes the 37 `.gitkeep` files under `data/` and `maps/` and the Mac doesn't | P10 (net transport) | S1 (co-op between Windows and Mac can't start) | Fixed (BUG-072 merge, November 30, 2026) | November 30, 2026, the user's live test (NT8b) | Lane E |
| [BUG-073](#bug-073-a-co-op-battle-hangs-at-its-end-gate-after-a-unit-is-sent) | A co-op client never sends Ready at a battle's end gate when the battle ends on a map it isn't viewing (its copy fires no `batch_resolved`), so every seat waits; the live hang (seen once, the host viewing a teammate's map) and the ENet pair's "nothing moved for 60 s" | P11 (co-op battles) / P18 (ready gates) | S2 (a co-op soft-lock) | Fixed (BF24 merge, December 1, 2026) | November 30, 2026, the user's live test (NT8b) | Lane E (BF24) |
| [BUG-074](#bug-074-a-kegs-forecast-hp-after-isnt-0-when-its-own-blast-breaks-it) | `CombatForecast.UnitOutcome.hp_after` for a keg broken by its own reaction reads its HP after the hit (2 from a 5-damage hit on 10 HP), not 0, though `is_defeated` is true and its doc says "0 when defeated"; the forecast panel showed "10 → 2 (defeated)" and the board's HP flash drained to 2 | P02 (forecast) | S4 (display only; players saw it) | Fixed (BUG-074 merge, November 30, 2026) | November 30, 2026, MP14 report | Lane D |
| [BUG-075](#bug-075-a-steam-name-could-be-read-as-bbcode) | A Steam name with "[" in it may be read as BBCode where `CampaignLink.name_seats` text reaches a rich-text label (an event option's refusal), so it could show wrongly or restyle the line; unconfirmed | P11 (co-op names) | S4 (display only) | Fixed (BF28 merge, December 1, 2026) | November 30, 2026, UL22 report | Lane E (BF28) |
| [BUG-076](#bug-076-a-routes-background-scene-load-can-hang-forever) | A route's background scene load sometimes stays in progress forever with its progress frozen (0.4 on STARTING_HEIRLOOM, 0.4375 on GAMEPLAY) while the game runs, so that machine stays on the old screen and its gate never loads; seen only with many instances running | P14 (SceneRouter) | S2 (a soft-lock) | Fixed (BF25 merge, December 1, 2026: an engine deadlock, godotengine/godot#120827; one low-priority pool slot) | December 1, 2026, BUG-071 report | Lane B (BF25) |
| [BUG-077](#bug-077-the-huds-left-column-overflows-a-720-high-window-on-a-key-battle) | The battle HUD's left column runs above the top of a 720-high window on a Key battle with a reinforcement point (the Gatehouse, the Hall) with the cursor on a player unit, cutting off the turn counter; the Gatehouse also at 1920x1080 | P15 (HUD) | S3 (layout; the turn counter hidden) | Fixed (BF27 merge, December 1, 2026) | December 1, 2026, MP15 report | Lane A (BF27) |
| [BUG-078](#bug-078-a-forfeit-that-ends-the-battle-may-not-reach-the-end-gate) | When a player forfeits and that ends the last map still being fought, the battle screen may never re-check the battle's end: a forfeit sends only an encounter batch, and the screen checks the end on map batches and when its board settles; found by reading, not reproduced | P18 (end gate) | S2 (a co-op soft-lock; reproduced by BF26) | Fixed (BF26 merge, December 1, 2026) | December 1, 2026, BF24 report | Lane E (BF26) |
| [BUG-079](#bug-079-a-mirror-loses-a-landing-when-a-forfeit-arrives-with-it) | A client's mirror loses a unit's landing on a teammate's map when that seat's forfeit arrives in the same frame: `apply_batch()` follows the seat's `UNIT_LEFT` first, and `_leave_battle()` drops the landed unit's way before `_drop_landed()` records the landing | P11 (co-op battles on mirrors) | S3 (a debug build resyncs; a release build keeps a wrong senders list until the next snapshot) | Fixed (BF30 merge, December 1, 2026) | December 1, 2026, BF26 report | Lane E (BF30) |
| [BUG-080](#bug-080-a-clients-run-restore-warns-after-a-forfeit) | At every 3- or 4-seat battle end after a forfeit, a client's `ClientMirror._restore_run()` logs "RunSaveSections: the save holds N of the run's M parts; the run can't load"; the cases still pass | P11 / P00 (mirrors, run saves) | S4 (until checked) | New | December 1, 2026, BF26 report | Lane E, a look later |
| [BUG-081](#bug-081-haunteds-block-line-pushed-the-huds-left-column-over-the-map) | With Haunted's ban the unit panel's Block line (" · Can't gain Block") was 262 units wide, so the HUD's left column covered the map area's left 46 units at every size | P15 (HUD) | S3 (layout) | Fixed (BF27 merge, December 1, 2026) | December 1, 2026, BF27 report | Lane A (BF27) |
| [BUG-082](#bug-082-a-failed-route-load-cant-recover) | When a route's threaded load fails outright, `SceneRouter._poll_route()`'s plain load joins the failed load (a FAILED task stays registered while its request is uncollected), and `_stop_route_load()` never collects a FAILED request | P14 (SceneRouter) | S4 (found by reading the engine source; not seen in a run) | Fixed (BF34 merge, December 2, 2026) | December 1, 2026, BF25 report | Lane B (BF34) |
| [BUG-087](#bug-087-an-abandoned-route-load-that-fails-is-never-collected) | `SceneRouter._collect_abandoned()` dropped an abandoned route load that later failed without collecting it, so a later plain load of that path joined the failure | P14 (SceneRouter) | S4 (found by reading the engine source; not seen in a run) | Fixed (BF34 merge, December 2, 2026) | December 2, 2026, BF34 report | Lane B (BF34) |
| [BUG-083](#bug-083-the-lobby-list-shows-unknown-for-a-late-steam-name) | The lobby member list shows Steam's "[unknown]" or a blank for a joiner whose name hasn't arrived, until the member list or a Ready flag changes (`ui/screens/lobby_screen.gd` `_rebuild_member_list`) | P10 / P11 (co-op names) | S4 (display only) | Fixed (BF31 merge, December 1, 2026) | December 1, 2026, BF28 report | Lane E (BF31) |
| [BUG-084](#bug-084-the-forecasts-counter-note-can-describe-a-counter-that-cant-happen) | `ForecastViewModel.CounterRolls` forces the attacker's hits to miss even at 100 Hit, so the "If X misses, Y counters" note can describe a counter that can't happen | P07 (forecast) | S3 (a misleading forecast note) | Fixed (BF32 merge, December 2, 2026) | December 1, 2026, CR3 report | Lane A (BF32) |
| [BUG-085](#bug-085-a-resume-lobby-never-lists-missing-players) | A resume lobby never lists the campaign's players who haven't rejoined: since UL25 (`28926ba0`) the loop drawing "<name> · missing" sits after a `return` in `lobby_screen.gd`, so it never runs, though the status line still says it is waiting | P11 / P15 (lobby) | S3 | Fixed (BF33 merge, December 2, 2026) | December 1, 2026, BF31 report | Lane E (BF33) |
| [BUG-088](#bug-088-the-maps-node-inspect-handler-reads-a-run-that-may-be-gone) | `campaign_map_screen.gd` `_on_map_view_node_inspected` reads `session.run` without a null check; play can't reach it (ending a run routes away from the map), only capture staging did | P08 (campaign map) | S4 | Fixed (DW2 merge, December 2, 2026) | December 2, 2026, BF32 report | DW2 |
| [BUG-089](#bug-089-a-co-op-clients-battle-ui-shows-bare-ids-for-player-items) | A co-op client's battle UI shows a bare id and no icon for every player item (defaults included): its labels load on a throwaway allocator | P10 / P11 (co-op battle) / P07 | S3 | Fixed (DW4 and BF35 merges, December 2, 2026) | December 2, 2026, DW1 report | DW4, BF35 |
| [BUG-090](#bug-090-a-co-op-client-has-no-labels-for-the-hosts-enemies) | A co-op client has no labels for the host's enemy units (its own enemy setup minted other ids), so a prefixed enemy shows its type name only | P10 / P11 (co-op battle) | S4 | Fixed (BF35 merge, December 2, 2026) | December 2, 2026, DW4 report | BF35 |
| [BUG-091](#bug-091-map-loot-is-labelled-by-content-id) | Map loot is labelled by its content id (`campaign_run_state.gd:742`, `ids.next_item_id(definition_id)`), so a map-loot Equipment or Pouch item shows `iron_cloak` and no icon in battle | P08 (campaign run) | S3 | New | December 2, 2026, DW4 report | Any small Lane B step |
| [BUG-092](#bug-092-a-wide-tag-tooltip-on-the-starting-offers-middle-card-covers-the-next-card) | On the starting offer, a 5-column tag tooltip on the middle card covers the next card (x 428–748 against the next card at 732.5) at all three window sizes; the Serjeant's seed-0 Ancestral Weapon offer (Tomahawk, Dark Sword, Spear) shows it | P15 (UI) | S3 | Fixed (SA1 merge, December 2, 2026) | December 2, 2026, SA1 report | SA1 |
| [BUG-093](#bug-093-a-level-only-per-amount-shows-a-permanent-modifier-row) | `ModifierViewModel._is_conditional` treats any `per` amount as reading the board, so an amount that reads only the unit's level would show a permanent modifier row; nothing shows it today (P23 35 built the Serjeant's trait as a Block grant) | P07 / P15 (UI) | S4 | Fixed (UR15 merge, December 6, 2026: a `per` amount that reads only the unit's level is not conditional) | December 2, 2026, SA1 report | UR15 (Lane A; folded December 4, 2026) |
| [BUG-094](#bug-094-some-runes-are-labelled-by-content-id-on-the-host) | A rune minted by a battle grant, map loot or an event is labelled by its content id on the host (`campaign_run_state.gd:520`, `:739`; `rune_outcome.gd:79`), so the battle rune picker shows "mend", not "Mend" | P08 / P09 | S3 | New | December 2, 2026, BF35 report (by reading) | With BUG-091's Lane B step |
| [BUG-095](#bug-095-a-co-op-clients-unit-detail-showed-the-hosts-commander-sprite) | On a co-op client's combat unit detail panel, the text was right but the sprite showed the host's commander, and the item icons showed the host's items (user, seen on dev before BF35) | P10 / P11 / P07 | S3 | New: re-check in the playtest build | December 2, 2026, user playtest | Re-check after BF35; then a Lane E step if it persists |
| [BUG-096](#bug-096-capture-group-485-cant-skip-a-co-op-starting-offer) | Capture group 485_coop_screens can't skip a co-op starting offer ("veteran_company can still be taken, so the offer can't be skipped"), then calls `get_army_button` on the starting heirloom screen (`tools/captures/485_coop_screens.gd:101`); also on plain dev | P14 (captures) | S4 | Fixed (UR10 merge, December 7, 2026: group 485 takes a co-op starting offer and runs to its end) | December 2, 2026, DW3 report | UR10 (Lane C; folded December 7, 2026: UR10 rebuilds the starting heirloom screen and captures 485) |
| [BUG-097](#bug-097-capture-group-499-looks-for-units-the-new-armies-dont-hold) | Capture group 499_worst_case_hud looks for a Hakkapel or Drengr on `maps/key/gatehouse.tres` and `hall.tres`, which SA1's starting armies no longer hold | P14 (captures) | S4 | Fixed (UR14 merge, December 4, 2026: the group shoots the unit with the longest weapon name and another that can move, whatever the army holds) | December 2, 2026, DW3 report | The capture-fix step, with BUG-086 and BUG-096 (Lane G) |
| [BUG-098](#bug-098-capture-group-150-names-its-first-shot-for-the-drengr) | Capture group 150_commander_select names its first shot `new_run_commander_drengr`, but since SA1 it shows the Serjeant (`tools/captures/150_commander_select.gd`) | P14 (captures) | S4 | Fixed (UR7 merge, December 6, 2026: the shot is `new_run_commander_serjeant`; 150's "equal" shot now sets the host's pick, so the picks are equal) | December 2, 2026, SA3 report | UR7 (Lane C) |
| [BUG-099](#bug-099-the-darkness-shows-on-an-allys-map-as-if-it-were-your-own) | In co-op, viewing an ally's map shows darkness as if it were your own: it appeared on the ally's board where it shouldn't be present | P10 / P11 (co-op battle) / P07 (board) | S3 | Fixed, to confirm live (UR21 merge, December 9, 2026: `DarknessOverlay.show_layers` always redraws, so a dry map viewed after a flooded one clears; close after a live two-machine check, P24 530) | December 2, 2026, user playtest at ca2f6f0c | UR21 (co-op battle; the user, December 4, 2026: UI first) |
| [BUG-100](#bug-100-the-maps-panels-captions-read-as-headings-for-the-row-below) | In the co-op Maps panel, the status captions ("Your units can act", "Viewing") sit under the row they describe, so they read as headings for the next row (`ui/battle/coop/maps_panel.tscn`) | P11 (co-op battle) | S4 | Fixed (UR21 merge, December 9, 2026: each Maps card holds its own captions) | November 30, 2026, UL22 captures (orchestrator) | UR21 (rebuilds `ui/battle/coop/`) |
| [BUG-101](#bug-101-a-leader-map-whose-pack-fields-no-leader-can-never-be-won) | A Defeat the leader map whose pack fields no leader at that step leaves the leader slot empty, and the map can then never be won (`enemy_setup.gd:145-148`, `objectives.gd:157-162`); not yet shown that any pack draws that way | P05 (enemy packs) / P04 (objectives) | S1 if reachable | New | December 3, 2026, design review (orchestrator) | Lane D check, after the playtest |
| [BUG-102](#bug-102-the-hint-fit-cases-miss-the-co-op-bars-width) | The hint fit cases check the co-op rows at the default 316 px right margin, but the gameplay screen's co-op hint bar is narrower beside the CoopBar, so an overflow reaches the captures before a test fails (`tests/ui/battle/hud/hint_fit_cases.gd`) | P24 / P11 (co-op HUD), tests | S4 | Fixed (UR14 merge, December 4, 2026: `hint_fit_cases.gd` fits the co-op rows at gameplay's 884) | December 4, 2026, UR4 report | UR14 (the HUD frame) |
| [BUG-103](#bug-103-the-battles-pause-and-options-lose-their-focus-outline) | Since UR6 cleared `game_theme.tres`'s focus-box borders (the FocusRing draws the outline out of battle), the battle's pause menu and its Options show only the fill on focus, and an HSlider or LineEdit there shows nothing | P24 (focus ring) | S3 (a pad player can lose focus in the battle's pause) | Fixed (UR14 merge, December 4, 2026: a gold FocusRing on layer 11 in `gameplay.tscn`, above the pause menu, running while paused) | December 4, 2026, UR6 report | UR14 (the focus ring in battle) |
| [BUG-104](#bug-104-capture-group-503-ends-the-capture-run) | Capture group 503_key_recruit_pick ends the capture run: 500 ends the campaign, so `campaign()` is null in 503, its `_back_to_map` hands the map a null session, the map routes to GAMEPLAY and `run()` returns false, so 600 and 700 never run (700's run-end shot is never taken); also on dev | P14 (captures) | S3 (every capture run loses its last groups) | Fixed (BF38 merge, December 5, 2026: 503 returns to the Main Menu once the run has ended; 600 and 700 run and the run-end shot is taken) | December 4, 2026, UR8 report | BF38 (Lane G), with BUG-105 |
| [BUG-105](#bug-105-the-capture-tool-flags-battle-text-under-14) | The capture tool applies its 14 px text floor (`tools/capture_screens.gd:37`, `MIN_FONT_SIZE`) to every screen, but the battle's floor is 12 (`docs/design/ui-style.md:362`, P24's tokens), so since UR14 every battle shot reports its 12 and 13 px text: about 5,000 issues per size | P14 (captures), P24 | S3 (it hides real layout issues behind false ones, and every battle UI step's capture verdict fails) | Fixed (BF38 merge, December 5, 2026: the floor is read from the control's nearest theme, 12 under the battle theme, 14 elsewhere; 0 text-size issues at all three sizes) | December 4, 2026, UR14 report | BF38 (Lane G) |
| [BUG-106](#bug-106-song-markers-over-top-row-enemies-leave-the-window) | Since UR14 the map starts at y 8, and `IntentDisplay`'s SongMarkers over enemies on the map's top row draw above the window at 1280x720 and 1920x1080 (18 issues per size: warcaller_song, keg_tier and sapper shots; 5 more per size in UR15's 499_zzzzzz_map_tokens Crossroads and Bandit Camp shots) | P24 (intents) | S4 | Fixed (UR16 merge, December 7, 2026: the chip and song dot clamped inside the map area; 0 SongMarker issues at three sizes) | December 4, 2026, UR14 report | UR16 (intents): frame or clamp the marks |
| [BUG-107](#bug-107-a-leaving-lobby-tries-to-move-focus) | Going from the lobby to the Main Menu logs "This control can't grab focus" from `lobby_screen.gd` `_keep_focus`: a deferred call from the lobby's last `_refresh` runs after `ScreenSlot._retire` turned its focus off | P24 (screen host) | S4 (a warning only) | New | December 6, 2026, UR7 report | [after P24], or any step that touches `lobby_screen.gd` |
| [BUG-108](#bug-108-a-battle-theme-style-defined-twice) | `battle_theme.tres` defines the sub-resource `StyleBoxFlat_ur14pe` twice (`:983` and `:1101`); `TrackPhaseEnemy` (`:2067`) and `TrackParEdge` (`:2115`) both point at it, so one draws the other's style | P24 (battle theme) | S3 (a wrong style) | Fixed (UR14b merge, December 7, 2026: each StyleBoxFlat has its own id; the enemy phase chip checked) | December 7, 2026, URB3 report | UR14b (Lane A) |
| [BUG-109](#bug-109-a-focus-ring-drawn-off-any-control-in-the-profile-marks-shot) | In capture `40_battle_profile_marks` a gold focus ring draws at about (955, 260)–(1260, 293), off any control; it should sit on the focused control. Already there before UR14b (capture run mibvQI) | P24 (focus ring in battle) | S3 (a stray ring) | Fixed (UR6e merge, December 8, 2026: `FocusRing` checks `is_instance_valid` and loses a freed target) | December 7, 2026, UR14b report | UR6e (Lane B; cause found by UR20, December 8, 2026) |
| [BUG-110](#bug-110-the-phase-banner-covers-the-top-row-in-496s-intent-hover-shots) | In capture `496_playtest_ui_fixes`, the phase banner covers the top row in the `intent_hover_*` shots (220 to 230), across part of a top-row chip's line | P14 (captures) | S4 | New | December 7, 2026, BF39 report | UR23 (hide the banner as 498 and 499_sapper_and_sticks do) |
| [BUG-111](#bug-111-capture-459-mints-pouch-item-ids-from-the-definition-id) | Capture `459_event_hand_over`'s `_give_pouch` mints item ids from the definition id, so the battle and screens it stages show "potion" in lower case with no art; the game mints ids from the display name | P14 (captures) | S4 | New | December 8, 2026, UR17 report | UR23 (Lane C's capture group) |
| [BUG-112](#bug-112-the-potions-text-repeats-its-name) | The Potion's text reads "Potion: Heal the target for 8 HP. Potion: (once per combat). (1 left)", its name given twice (`ItemSlotViewModel.tip_body`) | P24 (wording) | S4 | New | December 8, 2026, UR17 report | The wording pass |
| [BUG-113](#bug-113-the-panel-hosts-scroll-ignores-the-mouse-wheel) | The battle panel host's `%Scroll` has `mouse_filter = 2` and the panels stop the wheel, so a forecast breakdown taller than the column can't be wheel-scrolled (the pad reaches every step through focus) | P24 (battle panels) | S3 | Fixed (UR21 merge, December 9, 2026: the wheel scrolls an overflowing panel, an eighth of the area per notch) | December 8, 2026, UR18 report | UR21 (Lane A) |
| [BUG-114](#bug-114-the-battle-panel-shifts-8-px-left-when-the-hosts-scrollbar-shows) | The panel host's `%Scroll` is 330 wide; a 330-minimum panel plus a vertical bar widens it leftward, so the breakdown at 720p touches the map's edge | P24 (battle panels) | S4 | Fixed (UR21 merge, December 9, 2026: the bar's room is reserved in the screen margin; panels stay 330 wide) | December 8, 2026, UR18 report | UR21 (Lane A) |
| [BUG-115](#bug-115-the-battle-view-snaps-when-the-forecast-docks) | Starting an attack (or any target pick) snaps the view: the docked forecast column (330) is wider than the map view's right column (250), and `BattleHud.set_docked` moves the map's right edge to -346 and swaps the columns in one frame, with no motion; undocking snaps back | P24 (battle panels; UR18) | S3 (a jarring jump on every attack) | Fixed (UR21 merge, December 9, 2026: the map's edge and both columns ease over Panel with the Move ease; reduced fades, instant snaps; P24 531) | December 9, 2026, user | UR21 (Lane A) |
| [BUG-116](#bug-116-a-teammates-map-reads-turn-0-none-phase-before-it-starts) | On a teammate's map that hasn't started, the turn bar reads "Turn 0 · none phase" instead of the preparing state's line (capture 465, `coop_bar_teammate_aid`; the turn bar is UR14b's) | P24 (turn bar, co-op) | S4 | Fixed (UR26 merge, December 9, 2026: the turn bar asked whether the viewer's seat was swapping, not whether the map had started; any map before turn 1 now reads "Opening swap", P24 562) | December 9, 2026, UR21 report | UR26 (Lane A) |
| [BUG-117](#bug-117-the-log-reads-victory-on-turn-0) | The log reads "Victory on turn 0" for a map ended before its first turn (staged shots 472 to 474); may be the staging only, since the shot ends the map before a turn is played | P24 (event log) | S4 | Closed as staging (UR26, December 9, 2026: the win check never runs before turn 1, so no real map ends on turn 0; the capture's staged end now records the turn) | December 9, 2026, UR21 report | UR26 (Lane A) |
| [BUG-118](#bug-118-an-option-choice-keeps-two-segments-lit) | `OptionChoice.choose()` set the new segment pressed without a signal and never released the others, so the button group kept two lit: UR20's General page showed two playback segments chosen after Fast, Back and reopening | P24 (Combat options) | S4 | Fixed (UR25 merge, December 9, 2026: `choose()` releases the other segments) | December 9, 2026, UR25 report | UR25 (Lane A) |
| [BUG-119](#bug-119-more-staged-map-ends-record-no-turn) | Captures `400_victory`, `492_coop_battle_screen` and `499_coop_seat_colours`, and `coop_frame_cases.gd`'s `_win` helper, stage a map's end with no turn, as BUG-117's capture did, so their logs can read "Victory on turn 0" | P14 (captures) / P24 (tests) | S4 | Fixed (UR27 merge, December 10, 2026: each staged end records the map's turn, as UR26's capture does) | December 9, 2026, UR26 report | UR27 (Lane A) |
| [BUG-120](#bug-120-waiting-for-the-other-maps-while-a-landed-unit-can-act) | On a teammate's map, "Waiting for the other maps" shows while a unit the viewer just sent there can still act (capture 475, Player 3's map); possibly misleading | P24 (co-op battle) | S4 | Fixed (UR27 merge, December 10, 2026: no wait on a viewed map while the seat can act or still owes its End Turn there, P24 581) | December 9, 2026, UR26 report | UR27 (Lane A) |
| [BUG-121](#bug-121-greyed-action-wedges-dont-read-as-greyed) | A refused wedge keeps the active fill and an undimmed key chip, with a dashed muted outline on every greyed wedge (`action_wedge.gd:104-108, 151-152, 211-213`); CActionMenu6Greyed draws resting greyed wedges and their chips at 45% opacity, the dashed outline only on the pointed one. Also: in the second move `refusals_at` returns nothing, so those wedges grey with no reason (`turn_input_model.gd:520-521`) | P24 (action menu) | S3 | New | December 10, 2026, the user's playtest | UR30 (Lane A) |
| [BUG-122](#bug-122-an-enemys-unit-detail-says-enemy-twice) | The header's Enemy chip, then the summary line "Brigand Captain · Enemy · Lv 3" (`unit_detail_header.gd:145, 205-216`); CUnitDetail6Enemy has the chip only | P24 (unit detail) | S4 | New | December 10, 2026, the user's playtest | UR30 (Lane A) |
| [BUG-123](#bug-123-the-objective-panel-misses-the-hud-frame-style) | `objective_panel.tscn`'s root PanelContainer has no `theme_type_variation`, so it draws the default panel, and its heading is `HudNote`; the other HUD panels use `HudFramePanel` with a `HudHeading` (boards CObjectives, Objective, HudScreen2) | P24 (HUD) | S3 | New | December 10, 2026, the user's playtest | UR30 (Lane A) |
| [BUG-124](#bug-124-enemy-moves-start-under-the-phase-banner) | `BattleView._on_flow_phase_started` (`battle_view.gd:1526-1531`) sets no hold, so the first enemy move plays under the 1.4 s banner (`phase_banner.gd:101-110`) | P24 (playback) | S3 | Fixed (UR28 merge, December 10, 2026: the enemy phase's first move waits for the phase banner, P24 621) | December 10, 2026, the user's playtest | UR28 (Lane A) |
| [BUG-125](#bug-125-map-search-loot-is-never-shown) | A searched house or weapon rack gives its loot only after the battle (`campaign_session.gd:1032-1035` → `campaign_run_state.gd:712-760`) and no screen names it; the log says only "searches House" (`event_log_writer.gd:482-491`). With a full convoy the item is dropped with a `push_warning` only. The house draws a "?" placeholder (`map_object_mark.gd:45-47`) | P24 / P02 (map objects) | S2 (an item lost without a word) | Fixed for houses and racks (UR32 merge, December 10, 2026: each find a named pick at the combat's end, placed as the item pick, so a full convoy asks which item to scrap; P24 710-719). Left: a chest's item, a food shelf's food and a book shelf's rune are still lost to a full convoy or full rune slots (P24 713) | December 10, 2026, the user's playtest | UR32 (Lane B); the rest a later Lane B step |
| [BUG-126](#bug-126-the-detail-level-setting-reaches-only-unit-detail) | P24 209 has the Pouch and the forecast read "Item and trait details" too; only unit detail does, and `settings_data.gd:183` still says nothing reads it | P24 (settings) | S4 | New | December 10, 2026, the user's playtest | UR30 (Lane A), with RF-086 |
| [BUG-127](#bug-127-keyword-columns-open-on-their-own) | Many screens show their keyword details as they open and block other panels for mouse and keyboard; likely `EffectText`'s focus column opening on a screen's first `grab_focus` | P24 (tooltips) | S3 | New | December 10, 2026, the user's playtest | UR29 (with RF-087's pop-up setting) |
| [BUG-128](#bug-128-the-camps-hp-bar-has-another-colour) | The HP bar on the Camp screen isn't the battle's colour | P24 (Camp) | S4 | Fixed (UR6g merge, December 10, 2026: the Camp's bars fill with the battle's ally colour, `COMBAT_ALLY`; reverses P24 285) | December 10, 2026, the user's playtest | UR6g (Lane B) |
| [BUG-129](#bug-129-swords-showing-smash) | The user saw "random swords got Smash". The data matches `weapons.md` (only the Zweihander and Dark Sword are Smash; the triage checked every weapon); not yet checked: prefixes that change a profile, and how each screen shows it | P19 (weapons) | S3 | New | December 10, 2026, the user's playtest | The user's example first |
| [BUG-130](#bug-130-event-keywords-not-coloured) | Event texts show keywords without their colour or tooltip | P24 (events) | S3 | Fixed (UR31 merge, December 10, 2026: event story, option and outcome texts through `EffectText`, the 11 events' data tagged with `[kw=id]`; P24 660-662) | December 10, 2026, the user's playtest | Lane C's playtest step |
| [BUG-131](#bug-131-the-army-gear-capture-presses-treasures-open-once) | Capture group `499_zzzzzzzzzz_army_gear.gd` FAILs at line 173 at every size ("Open on the weapon didn't ask where it goes"): its `_treasure_preview` presses Open once, which since UR31 (RF-097) only opens the chest | P14 (captures) / P24 | S3 (capture tools only; the game passes every test) | New | December 10, 2026, UR33 and UR32 reports | Lane B (its next step) |
| [BUG-086](#bug-086-two-capture-groups-fail-on-combat_rework) | On `combat_rework`, capture group 490_coop_map is refused at "skip starting heirloom" ("mercenary_contract can still be taken") and then calls `get_army_button` on the starting heirloom screen; group 496 finds no seed whose starting offer has keywords on its first and middle cards. Likely cause: CR2 removed Tactician's Manual, changing every seed's starting offer | P14 (captures) / P19 | S3 (capture tools only; the game passes every test) | Fixed (BF39 merge, December 7, 2026: 496 takes each tag shot from a seed with War Chest in that place; 490 passes since UR10) | December 1, 2026, CR7 report | BF39 (Lane G) |

### BUG-001 No Block at the start of combat

- **Reported:** no unit gets any natural Block at the start of combat.
- **What the vision says:** Block's base value is **0 for every unit**; all Block comes from
  phase-tied effect text (traits, weapons, equipment, heirlooms), refreshed at the side's Phase
  Start (game-vision.md, Block). In M1 the only Phase Start source is the Drengr's **Vanguard**
  ("Phase Start, while no ally is closer to an enemy: +3 Block"); the Battle Medic's Shelter staff
  gives Block as an action. So zero Block on turn 1 is the vision's rule unless Vanguard should
  have fired.
- **To check:** whether the first player Phase Start (after the opening swap window and Start)
  applies Phase Start effects at all. UI7's windowed run showed the Drengr's 3 Block only at the
  turn 2 player phase.
- **Decided** (user, November 7, 2026): no base Block. Vanguard fires at the first player Phase
  Start when its condition holds, as at every other. The current playtest doesn't reproduce the
  report, so it is closed as **Can't reproduce**; reopen it if a turn 1 Vanguard is seen missing.

### BUG-002 The forecast's crit chance ignores current Stance

- **Reported:** critical chance in the preview isn't populated dynamically from current Stance.
- **Expected** (game-vision.md, the damage stages and Stance and Exposure): a hit can crit only if
  the defender's Stance was 0 before that hit; a hit that gets real damage through lowers Stance
  by 1. So the forecast's crit line follows each strike: shown for a defender already Exposed,
  shown from the strike that breaks the last Stance onward in a multi-strike exchange, and absent
  while Stance remains.
- **Fixed** in BF1 (668da72, merged November 19, 2026): the Crit cell and each "Hit N" section read that strike's own rolled crit ("25%", "— · 25%", "—"). Regression: forecast cases for an Exposed defender, Stance 1 hit twice and Stance 2 hit once.
- **To check:** `CombatForecast` (`defender_exposed`, the side's `crit_chance`, -1 when not
  rolled) and how `forecast_view_model.gd` shows it.

### BUG-003 save-system.md says a battle retry repeats ids

- **Found:** CC10's report. A `BATTLE_RETRY` restart repeats the rolls but not the instance ids,
  because the campaign file keeps the counter after Begin minted the army and setup. Nothing
  reads ids for meaning.
- **Recommended fix** (P02 question 22): correct the doc in CC9.
- **Fixed** in CC9 (dfad90b, merged November 19, 2026): save-system.md's Instance ids section says a restarted battle mints new ids from the counter Begin saved after minting; only the rolls repeat. `InstanceIdSaveSection`'s class doc and the P01 plan (about line 516) still say "mints from Begin's value", true only read as "after minting".

### BUG-004 An enemy with an attack intent moves and doesn't attack

- **Reported:** the intents showed two enemy attacks. In the enemy phase the first enemy moved but
  didn't attack, and the second enemy attacked the first enemy's intended target.
- **Run:** solo, seed `52FC-D7F9-0BD5-D`, `m1_greybox`, resumed battle (floor 1, node 1); most
  likely the turn 2 enemy phase (`s0#56`–`s0#95`, the only enemy phase with a long run of steps).
- **Log gap:** the log has no line per enemy action, so it shows neither the plans nor a rejection.
  `EnemyAI.next_command` turns a plan that fails `UnitTurnCommand.validate` into a Wait and
  records the diagnostic "*X*'s *kind* plan rejected - *reason*; it waits"; that line isn't in the
  log, so either the plan wasn't rejected or the diagnostic isn't reaching the log.
- **Expected** (game-vision.md, Enemy intentions; `intents.gd` class doc): intents aren't
  committed tiles, and the real phase decides again after each action, so a *miss* can change
  what *later* enemies do. The first enemy to act has had nothing change since the intents were
  computed, so it should carry out the attack its intent showed (a move and attack, hit or miss).
  A move with no attack from the first actor is a bug unless something on its board differed.
- **To check:**
  - whether the first enemy's real plan was rejected and became a Wait (the move then belongs to
    a path the validator refused partway, or the walk and the attack disagree on the end tile or
    range); `EnemyAI.next_command`, `UnitTurnCommand.validate`, `Intents._carry_out`
  - whether the real phase picks the same first actor as `Intents._play` (the NOTE there: same
    enemies, order and tie rule as `EnemyAI.next_plan`); a different first actor with stale
    intents on screen would look like this report
  - whether the board `Intents.compute` reads matches the real enemy phase start (player Phase
    End, darkness, enemy Phase Start effects crossed the same way)
  - why the diagnostic, if raised, isn't in the playtest log
- **Asked the user:** each enemy's class, the second enemy's own intent target, and where the
  first enemy ended (in range of its target or not).

### BUG-005 Unit detail shows the type id, not its name

- **Found:** UI11's report. The unit detail panel shows the type as the id capitalised
  (`unit_detail_view_model.gd`: `unit.unit_type.capitalize()`), on the reading that content has
  no display names.
- **Expected:** every definition carries `display_name` (P01's `EffectCarrierDefinition`), and
  the M1 data fills it ("Battle Medic", "Brute"). The detail looks the type up in the content
  catalog and shows that; the capitalised id is only a fallback for a missing definition.
- **Also check:** the weapon type line (`held.weapon_type.capitalize()`) and any other id shown
  as text in the battle UI.

### BUG-006 NetLog raises an engine error once the peer is cleared

- **Found:** O3's windowed run logs "No multiplayer peer is assigned" from `net_log.gd` on most
  logged events once the menus start. O3 didn't touch that file.
- **Likely cause** (read, not run): `SteamNetwork.leave_lobby()` sets
  `multiplayer.multiplayer_peer = null`, and `NetLog._log` calls `multiplayer.get_unique_id()` on
  every line. Its comment says that returns 1 with no peer, which holds only for the default
  offline peer. `SceneRouter` calls `leave_lobby()` on entering the start, save select and main
  menu screens, so every solo session reaches this.
- **Expected:** logging is silent with no peer and shows peer 1, as in solo play.
- **Fixed** in BF1 (668da72, merged November 19, 2026) by a guard in NetLog (logging only; restoring an offline peer would change `is_server()` and `get_unique_id()` for every caller). Regression: a logging case after `leave_lobby()` reads `[peer 1]` with no engine error.
- **To check:** whether `leave_lobby()` should restore an offline peer rather than null, or NetLog
  should guard the call. `steam_network.gd` guards on `multiplayer_peer != null` elsewhere.

### BUG-008 A mirror keeps a used-up consumable

- **Found:** CT5's report (read, not run in multiplayer). On a client mirror, a consumable whose
  last use is spent stays in the Pouch, so the mirror's state hash differs from the host's.
- **Cause:** `CombatState._is_used_up` (`combat_state.gd:747`) returns false at the first effect
  with no charges; the host's check skips such effects instead. It hits every consumable whose uses
  the loadout counts: the Elixir, stat boosters, ingredients and the Key.
- **Expected:** host and mirror drop the item at the same use, and the hashes match.
- **Fix:** `return false` becomes `continue`, with a regression test comparing the mirror's hash
  after an Elixir's last use (CT5's Hit-booster test compares only Hit).
- **Fixed** in BF1 (668da72, merged November 19, 2026). Regression: the mirror's hash matches the host's after an Elixir's last use; with the fix reverted, the mirror refuses the batch and keeps the Elixir.

### BUG-009 A second copy of a heirloom never reaches the battle

- **Found:** RN2's report (read, not run). `CampaignSession._add_heirlooms` dedups carriers by
  `"seat:content id"`, so a seat holding a curse twice brings only one copy into battle.
- **Expected:** curses may repeat and copies stack (P09 question 3); `SeatRun.heirlooms` already
  saves copies. Each copy becomes its own carrier; how copies stack is CT9's.
- **Fix in RN3,** which rebuilds the battle bridge, with a regression test bringing a curse held
  twice into a battle.
- **Fixed** in RN3 (9e34098, merged November 13, 2026). Each copy becomes its own carrier
  (`seat:id:copy index`), and each copy's campaign-lane counters write back to its own saved
  entry. Regression: "curse twice: two carriers in battle…" and "…each copy's lane is written back
  to its own entry".

### BUG-010 Save Select shows a stale floor

- **Found:** RN2's report. `CampaignData.floors_climbed`, shown on Save Select, doesn't follow
  `CampaignRunState.floor_number`.
- **Expected:** Save Select shows the run's current floor.
- **Fix in RN3,** with a test that choosing a node updates what Save Select reads.
- **Fixed** in RN3 (9e34098, merged November 13, 2026): every save `CampaignService` makes sets
  `floors_climbed` to the run's floor. Regression: "choosing a node moves Save Select's floor to
  the run's (BUG-010)".

### BUG-011 A test run deletes another run's override

- **Found:** merging RN4 in the main checkout. A run cut off at 16:02 left `bandit-bash/override.cfg`
  behind (the next run refused to start, as designed). Once removed, a new run started, and the cut-off
  run, still alive in the background, finished and ran its `end_run()`, which deleted the new run's
  override. The later user-folder suites then had no test folder: ui/display and ui/input skipped 3
  screen cases ("needs a test user folder") and still reported PASS. Rerun alone, both were clean.
- **Cause** (read): `tools/run_tests.sh` `end_run()` does `rm -f "$OVERRIDE"` without checking the
  file names this run's folder (`custom_user_dir_name="$TEST_DIR_NAME"`).
- **Harm seen:** only Godot log files reached the real user folder; saves were untouched. The guards in
  the UI and sessions suites did their job, so this is lost coverage, not lost data.
- **Expected:** a run removes `override.cfg` only when it still names this run's folder; a suite that
  skips because the folder went missing makes the run fail, not pass.
- **Workaround:** one runner per checkout at a time; after an interrupted run, wait for its Godot
  processes to exit before starting another.
- **Priority:** low (user, November 14, 2026): fix when a runner step or a free slot comes up.
- **Fixed** in O6 (`feature/O6`, not yet merged, November 16, 2026). The runner writes no
  `override.cfg` at all: each suite's Godot gets its own user folder through its own `APPDATA`
  (`XDG_DATA_HOME` on Linux, `HOME` on macOS; both unchecked), in the run's log folder, so no run
  can delete or block another's. The ui and sessions guards read the folder Godot resolved
  (`OS.get_user_data_dir()`) instead of the project setting, and the runner fails any suite that
  prints "needs a test user folder". Regression: a copy of the runner with the per-suite folder
  switched off makes `sessions` FAIL on its skipped cases instead of PASS; two full runs at once,
  in one checkout and in two worktrees, both pass.

### BUG-007 Test runs in two worktrees share one user folder

- **Found:** CT6's report. On a clean `dev`, `sessions` failed `_test_service_rng_campaign_streams`
  once while RN1's worktree was also running tests; it passed on a rerun.
- **Cause** (read, not run): `tools/run_tests.sh` writes an `override.cfg` with
  `config/custom_user_dir_name="bandit_bash_tests"`, a fixed name, so every worktree's run uses
  the same `user://` folder. O4 serialised the suites that use it within one run, but two runs at
  once still collide.
- **Expected:** each run gets its own test user folder, removed when the run ends, so parallel
  build agents never interfere.
- **Workaround until fixed:** a `sessions` or `save` failure during another worktree's run is
  rerun once before it counts.
- **Seen again:** RN1's report: `ui/board` failed 3 save cases ("Already exists") while CT6's worktree ran; it passed alone and on a rerun. So any suite that writes to `user://` is affected.
- **Fixed** in BF2 (76774d4, merged November 12, 2026). Each run names its folder
  `bandit_bash_tests_<pid>_<random>` and prints it. It deletes only that folder, at the end and on
  interrupt, after copying its `logs/` into the run's log folder. The ui and sessions guards accept
  the `bandit_bash_tests` prefix. Regression: with the old runner, concurrent runs collided in 2 of 3
  rounds; with the fix, none did. The old folders `%APPDATA%\bandit_bash_tests` and
  `bandit_bash_tests_r5` are left for the user to delete.

## Closed bugs

| ID | Title | Area | Sev | Closed as | Verified |
|----|-------|------|-----|----------|----------|
| [BUG-001](#bug-001-no-block-at-the-start-of-combat) | No unit has Block at the start of combat | P01 / P02 / P03 | S2 | Can't reproduce (November 7, 2026; no base Block, Vanguard fires on turn 1) | — |
| [BUG-007](#bug-007-test-runs-in-two-worktrees-share-one-user-folder) | Test runs in two worktrees share one user folder | P14 (runner) | S3 | Fixed (BF2, 76774d4, November 12, 2026) | — |
| [BUG-009](#bug-009-a-second-copy-of-a-heirloom-never-reaches-the-battle) | A second copy of a heirloom or curse never reaches the battle | P08 / P09 | S2 | Fixed (RN3, 9e34098, November 13, 2026) | — |
| [BUG-011](#bug-011-a-test-run-deletes-another-runs-override) | A test run's cleanup deletes another run's `override.cfg` in the same checkout | P14 (runner) | S3 | Fixed (O6, 57e51eb, November 16, 2026: no `override.cfg` at all; a missing-folder skip fails the suite) | Two runs at once in one checkout, both ALL PASS |
| [BUG-010](#bug-010-save-select-shows-a-stale-floor) | Save Select's floor doesn't follow the run's floor | P08 | S4 | Fixed (RN3, 9e34098, November 13, 2026) | — |
| [BUG-013](#bug-013-a-map-can-need-a-door-no-one-can-open) | A map can put a required route behind a door the army can't open | P04 (maps, map check) | S2 | Fixed (MP12, 419ec4a, November 18, 2026: doors, levers and every map object are drawn on the board; two levers added inside rooms; the map check proves every map reachable) | The user's playtest, pending |

### BUG-012 Loading the map pools in a test leaks resources

- **Found:** MP10a's report. Calling `CombatMapPools.load_default()` inside the ui/board suite's
  route case leaves 74 objects and 58 resources in use at exit. The battle screen's own call to the
  same function doesn't.
- **Cause:** not investigated. MP10a worked around it in the test.
- **Expected:** loading the pools from a test frees everything at exit, as the battle screen does.
- **Harm seen:** an exit warning only; no wrong result.
- **Fixed** in BF29 (merged December 1, 2026; P04 question 48). **Cause:** Godot leaks while
  compiling `tests/ui/board/run_all.gd`, not while loading the pools: `--check-only` on the suite,
  with no case run, leaked the same 74/58 (about 57 combat-core class scripts and one preloaded
  shape; nothing from the pools). One line naming `CombatMapPools.load_default()` in a function that
  never runs set it off, depending on the rest of the file's text; UL8's suite edit (9d471a56)
  ended it on dev. Possibly godotengine/godot#123883 (unconfirmed). `CombatMapPools` holds nothing.
  The route case checks the battle's map against floor 1's Standard pool again; the runner fails
  any suite whose log shows an exit leak, so a return shows as a FAIL. No upstream report for now.

### BUG-013 A map can need a door no one can open

- **Found:** the user's playtest (November 18, 2026): maps have doors with no lever and no key to
  open them, so the map can't be finished.
- **Read so far:** every door on the M2 maps has a lever in its group except the Hall's (a key
  door to its chest room, which is optional loot): `old_mill`, `watch_post` (the leader behind a
  lever door) and `gatehouse` (two levers). So the likely cause is a lever that can only be
  reached through its own door, or a lever the player can't find. `MapCheck` checks no
  reachability at all, so nothing caught it. Which map the user saw is not yet known.
- **Expected** (the user's rule): every required tile (objectives, the leader slot, the deployment
  zone's way out, every enemy slot an objective needs) is reachable without a key. Only optional
  content, such as shortcuts and loot, sits behind a key-only door. Every lever door's lever is
  reachable from the player's side without passing that door.
- **Fix in P04 MP12:** the map check enforces the rule, every map passes it, and the rule is
  written into map-objects.md.
- **Cause (MP12, November 18, 2026):** no door truly lacked a lever. The battle board drew only terrain: a door looked like an open gap units couldn't enter, and its lever, and every chest, searchable, passage and brazier, was invisible. Two maps also had traps: on `watch_post` and `old_mill` the only lever stood outside its door, so an enemy could shut units in (on a Rout map with every survivor inside, the battle could never end).
- **Fixed in MP12** (merged November 18, 2026): each map object is drawn (`map_object_mark.tscn`, placeholder symbols, dimmed once spent, a tag linking levers to doors and passage ends) and named with its state in the tile panel; a second lever inside each trap room, (4,1) on `watch_post` and (2,3) on `old_mill`; `MapCheck.Rule.REACHABILITY` fails any map whose required tiles or levers can't be reached without a key, or whose lever-door room has no lever inside; map-objects.md's "Reachable maps" states the rule. **Verify:** the user's next playtest.

### BUG-014 A run's runes never reach the battle

- **Found:** UI14's report (November 18, 2026). Nothing copies a run's runes into
  `CombatState.rune_slots` when a battle starts, and nothing writes them back when it ends. In a
  real run the rune bar shows three empty slots, and a cast or discard in battle doesn't reach the
  run's runes. Battles built by tests fill the slots directly, so every case passes.
- **Harm today:** none seen. No node grants runes yet; the Guildhall (P08 RN9) is their first
  source.
- **Expected:** the battle bridge (RN3's `BattleRequest`) carries the player's runes in, and the
  battle's end writes the remaining runes back, in the save order RN3 set.
- **Fix in P08 RN9.**
- **Fixed** in RN9 (merged November 20, 2026): `CampaignSession.Army.rune_slots` carries the run's
  runes into `CombatState.rune_slots` at Begin, and `BattleResult.runes` writes the remaining ones
  back before grants apply; a cast or discarded rune is gone from the run, and a discard survives
  a quit mid-battle (`rune_bridge_cases`, `rune_resume_cases`).

### BUG-015 The unit panel's Details button can't be clicked

- **Found:** the user's playtest (November 18, 2026): the mouse can't reach the Details button on
  the left unit panel, because the panel shows whichever unit the mouse hovers; leaving the unit
  to reach the button changes or hides the panel.
- **Where:** `ui/battle/unit/unit_panel.gd` (the `# ASSUMPTION` at its Details button: Godot_FE had
  no mouse way to its details screen) and the hover path in `battle_controller.gd`. The key and pad
  binding (`unit_detail`) works.
- **Expected:** a mouse user opens a unit's detail. Proposed in
  [ui-lift.md](../design/ui-lift.md#unit-detail-pop-up): right-click a unit opens it, and the panel
  stops following hover while the mouse is over it.
- **Fix in UL3** (the UI lift's HUD and unit detail step).

### BUG-016 SteamNetwork.local_peer_id() errors once the peer is cleared

- **Found:** BF1's report (read, not run). After `leave_lobby()` sets the peer to null,
  `local_peer_id()` returns 0 with an engine error, while its doc says 1 in solo play: the same flaw
  as BUG-006. The kit's NetLog template carries the same wrong comment.
- **Harm today:** none. It is only called inside a lobby.
- **Expected:** 1 with no error when there is no peer, or a guard at the call.
- **Fix in P10 NT1** (net transport's contract and seats step), which owns `SteamNetwork`.
- **Fixed** in P10 NT1 (merged November 19, 2026): the guard is in `local_peer_id()`. Regression: `tests/net/gate_cases.gd`; after `leave_lobby()`, `local_peer_id()` returns 1 with no engine error; with the fix reverted it returns 0 with the error.

### BUG-017 Choosing a map node by keyboard logs a grab_focus error

- **Found:** UL7's report, confirmed on clean `dev` before UL7. The campaign walk logs
  `grab_focus: !is_inside_tree()` once when the keyboard chooses a node.
- **Harm seen:** none: an engine error line; the choice goes through.
- **Likely cause** (not checked): focus is asked of a control that is leaving or not yet in the
  tree as the screen changes.
- **Fix:** with the next campaign-map step (RN7 or RN10), or a bug-fix step.
- **Fixed** in RN7 (merged November 19, 2026): `PauseMenu.open()` queued a focus grab that ran after the scene change had taken the menu out of the tree; the grab now does nothing unless the menu is still open and in the tree. Regression: a logger in the campaign walk fails on any `grab_focus` error. `node_placeholder_screen.gd` has the same deferred pattern (a design item).

### BUG-018 Fact playback holds the next batch for the last fact's full wait

- **Found:** UL6's report (read, outside its lane). `scripts/sessions/fact_playback.gd` counts a
  wait down only while facts are queued, so the wait after a batch's last fact runs only once the
  next batch arrives, and holds that batch's first fact for the full time however long the player
  took.
- **Harm:** playback feels laggy after every command; UL6's 1.0 s strike beats (RF-027) make it
  plain, and it would skew the exit playtest's pacing judgement.
- **Expected:** a wait counts down in real (playback) time whether or not more facts are queued.
- **Fix in BF3,** a small fix step before the M2 exit playtest.
- **Fixed** in BF3 (8a0c59b, merged November 19, 2026): `FactPlayback.advance()` counts the wait down before checking the queue, so the last fact's wait runs out while nothing is queued; a batch arriving mid-wait waits only what is left. Regression: `tests/sessions/playback_wait_cases.gd` (7 cases failed on the old code).

### BUG-019 Player units can't attack breakable map objects

- **Reported** (user, November 19, 2026): kegs and walls aren't targetable.
- **Cause** (read): the rules support it. `ExchangeResolver` takes a map object as the defender
  (no counter, Stance or crit; `MapObjects.broken`), and the validator accepts "the defender an
  enemy or a map object". But `ui/battle/input/turn_input_model.gd` builds the Attack option's
  targets from `state.units_of(ENEMY)` only, so standing debris and powder kegs never appear.
  Enemies attack kegs through EN9's AI. "Walls" here are debris (breakable walls were folded into
  it); spiked walls are terrain and never breakable.
- **Expected** (map-objects.md, Rules): breaking an object is an attack on it; the attacker hits
  its Defense or Resistance, the object never counters, and splash damages it.
- **Fix in BF4,** before the M2 exit playtest.
- **Fixed** in BF4 (merged November 20, 2026), with the user's choice (P07 question 42): breakables have their own **Demolish** action (after Staff in the menu; red tiles; the forecast titled "Demolish <object>", with no counter, crit or Stance, and a keg's blast and splash previewed). Attack lists only enemies. Demolish sends the same attack command, so the rules, save and network are unchanged. Regression: `tests/ui/battle/input/object_attack_cases.gd`.

### BUG-020 A broken breakable's token stayed on the board

- **Found and fixed** in BF4 (merged November 20, 2026): breaking debris or a keg left its token
  drawn on the board after the object was gone from the map. It now fades out with the
  `defeat_time` fade (a marked assumption).

### BUG-021 An Infused Basic weapon scraps for 0 gold

- **Reported** by RN8 (unconfirmed): in the Armory captures, the starting "Infused Simple Sword"
  (Basic) traded in for 0 gold.
- **Expected** (items.md, Rarity and prices): a modified item's price is its base price plus net
  points × the kind's step value, and it scraps at 20% of that. Infuse is 0.5 points, so an
  Infused Basic weapon is priced 10 and scraps for 2.
- **Likely cause** (RN8's guess): the infusion's `item_points` is 0 or unset, in RN7's scrapping
  or the event data, not in the Armory. Confirm with a case on `Prices.item_scrap_value` first.
- **Orchestrator check** (November 20, 2026): `Prices.modification_points` sums stat deltas plus
  each granted effect's `EffectDefinition.item_points`, and no `.tres` in `data/` sets
  `item_points`, so every granted effect counts 0 points. An infusion that grants an effect is
  therefore worth its base price (0 for Basic). Fix in data: each effect an infusion or event can
  grant carries its hand-set points (items.md, Points). EV4 sets them for the effects its events
  grant, where items.md gives a value, and asks for the rest.
- **Fixed** in EV4 (merged November 20, 2026): Infuse's "Hit dealt: heal 2" is now its own effect,
  `data/effects/goblet_infusion.tres`, with `item_points` 1 (items.md). It is the only effect an
  event grants to an item; the other examples are whole-option totals that Prices works out from
  the stat deltas. A case in `tests/events/content_cases.gd` checks an Infused Basic weapon scraps
  for 2, Upgrade Gear for 5 and Forge Resonance for 8.

### BUG-022 An enemy's second move ending in a Wait crashes the enemy phase

- **Found** by EN13 on the Hall key board during an enemy phase: `EnemyPlan.to_command()`
  (`scripts/enemies/enemy_plan.gd`, the `is_second_move` branch) passes an untyped `[]` as the
  path when the second move is a Wait. `UnitTurnCommand.new` expects a typed path, so it raises a
  script error, returns null, and `next_command` crashes.
- **Who hits it:** any enemy with a second move whose second move ends in a Wait; the Bloodhound
  after a kill. The key combat's mini-boss, so it can occur in the M2 exit playtest.
- **Fix in BF5,** before the exit playtest, with a regression case.
- **Fixed** in BF5 (merged November 20, 2026): `to_command()` builds a second move's path as a
  typed `Array[Vector2i]`, filled only for a Move. Before the fix the phase still ended, but the
  enemy never took its Wait: a null command reads as "every enemy has acted". Severity lowered to
  S2 for that reason. Regression: `mini_boss_cases.gd` `_test_blood_scent_wait` and
  `_test_second_move_commands`. BF5 also fixed the same pattern in `boss_cases.gd`.

### BUG-023 An untyped empty literal from a ternary fails in a typed slot

- **Found** by BF5 (tested on 4.7.1): an untyped `[]` or `{}` coming out of a ternary fails at
  runtime when the empty branch is taken and the result goes into a typed Array or Dictionary (a
  typed argument, a typed variable's initial value or a typed return). `PackedStringArray`
  targets convert fine.
- **Latent places,** each behind a null guard:
  - `scripts/effects/effect_engine.gd:1124` (a missing effect instance; Lane D);
  - `ui/campaign/starting_offer_view.gd:210` (no offer; Lane A or B);
  - `tests/ui/victory/victory_cases.gd:96` (a null model shows as a script error, not a failed check).
- **Fix:** a typed local, assigned in an `if`, as BF5 did. `effect_engine.gd` goes in EN14; UL10
  left the other two unchanged, so they go in BF7. EN14 fixed `effect_engine.gd` (merged November
  20, 2026).

### BUG-024 Battles don't save at the end of a player phase

- **Found** by the P11 plan session, confirmed by the orchestrator: save-system.md's checkpoint
  table lists "Battle: end of each player phase" (`save_checkpoint()`), but in real play only
  Begin and Save & Quit (`ui/common/pause_menu.gd`) write a battle. The end-of-phase checkpoint
  is called only from the debug panel (`save_debug_panel.gd`). A crash mid-battle loses every
  move since Begin, solo included.
- **Fix in BF6** before M3 (a solo run must be resumable): save at the end of each player phase.
  P11 CO2 then extends it to co-op, where each map checkpoints at the end of its own player phase
  (P11 question 39).
- **Fixed** in BF6 (merged November 20, 2026): the battle screen saves (`save_checkpoint()`) as
  the batch holding the player side's Phase End resolves, before its playback. That batch also
  holds the enemy phase and the next player Phase Start, so a resume opens at the start of the next
  player phase and re-runs nothing. A phase end that finishes the battle is saved by the battle's
  end instead. Regression: `tests/ui/battle/phase_save_cases.gd`. P00 questions 30–32 hold the
  defaults, to confirm.

### BUG-025 OpenEventCommand accepts an Unknown that rolled a shop

- **Found** by RN10: `OpenEventCommand.validate` (`scripts/events/`) checks only the map's node
  type, not `CampaignRunState.node_type()`, so it would accept an Unknown that rolled an Armory,
  a Guildhall, a Treasure or a combat. Only the routing keeps it from being sent. Latent; on the
  network (NT3 onward) a forged command could reach it.
- **Fix:** validate against `node_type()`, with a case.
- **Fixed** in CO9 (merged November 21, 2026): `OpenEventCommand.validate` also checks
  `CampaignRunState.node_type()`; regression in `tests/events/team_apply_cases.gd`.

### BUG-026 The event panel's deferred focus has no in-tree guard

- **Found** by RN10's walk: `event_panel.gd` calls `focus_first.call_deferred()` without checking
  it is still in the tree (BUG-017's pattern), so leaving in the same frame the outcome shows logs
  a `grab_focus` error. The walk now defers its press. Fix as BUG-017 was.

### BUG-027 Burglar's Roll shows no effect text

- **Reported** by the user (heirloom bar tooltip): "Always: (1 use this combat)", so the player
  can't tell what it does.
- **Cause:** its effect (`burglar`) has charges and no operations; `map_objects.gd` reads it by id
  to open a chest or door without a Key or Lockpick. `describe()` builds text from operations, so
  only the charge note is left.
- **Expected** (heirlooms.md): "Once per combat, Your Unit can open a chest or door without a Key
  or Lockpick (still its action)".
- **Fixed** in TX1 (merged November 20, 2026): `EffectDefinition.written_text` replaces the built
  text when set; Burglar's Roll, the Key and the Lockpick use it (P01 questions 64 and 68).
  Regression: `tests/effects/effect_text_cases.gd` and `tests/content/effect_text_content_cases.gd`.

### BUG-028 A weapon's own effects don't show in unit detail

- **Reported** by the user: a weapon's specials (lifesteal, multiple strikes) aren't on the unit
  detail panel. `DetailGearRow` shows a weapon's profile *or* an item's effect text, so a weapon's
  effects never show. Check that a weapon's strike count (AtkX) is in its profile as well.
- **Can't reproduce** (TX1, November 20, 2026; P01 question 70): `DetailGearRow` already shows a
  weapon's effect lines and its AtkX. Regression: `tests/ui/battle/unit/gear_row_cases.gd` and
  capture 415 (unit detail with Life Tap). Reopen it if a weapon's special is seen missing.

### BUG-029 The node placeholder says "This node isn't built yet"

- **Found** by BF6: since RN10 and RN11 the placeholder (`ui/campaign/`) shows only for an Unknown
  that rolled an event with none to draw, so its copy is stale. It should say what happened (no
  event this time) and let the player go on.
- **Fixed** in RN12 (merged November 21, 2026): the note reads "The road is quiet. Nothing happens
  here." (P08 question 71, to confirm), and Continue goes back to the map. Regression:
  `tests/ui/campaign/unknown_screen_cases.gd` by key, mouse and pad.

### BUG-030 The save debug panel's doc calls its End Player Phase the only battle save

- **Found** by BF6: `save_debug_panel.gd`'s class doc says its End Player Phase is "the only battle
  save point besides Begin". Since BF6 the battle screen saves at every player phase end.

### BUG-031 A continued run's instance ids drift from an uninterrupted one's

- **Found and fixed** by RN11 (merged November 20, 2026): heirloom and curse carriers lived only
  in `CampaignSession`, made at the run's first battle. After Save & Quit and Continue, the new
  session's next battle made them again, so every later instance id was off by one per held
  heirloom effect. The engine breaks ties between same-rank reactions by instance id, so two
  heirlooms could fire in another order after a quit.
- **Fix:** the carriers are made at each Begin from the run's saved heirloom lanes and dropped at
  the battle's end (`campaign_session.gd`). Regression: the 8 resume checks in
  `tests/ui/campaign/full_run_cases.gd` fail without it.

### BUG-032 The campaign map's class doc says every non-combat node goes to the placeholder

- **Found** by RN12: `ui/campaign/campaign_map_screen.gd`'s class doc says choosing sends the run
  to "the battle for a combat node, the placeholder for any other". Since RN7–RN10 every node
  type has its own screen, and the placeholder shows only for an Unknown with no event to draw.

### BUG-033 event-bus.md lists only five campaign commands

- **Found** by RN12: `docs/design/event-bus.md`, Sessions and commands, lists `ChooseNodeCommand`,
  `LeaveNodeCommand`, `ItemPickCommand`, `OpenEventCommand` and the event commands. About 20
  more campaign commands exist; `docs/design/campaign-run.md` lists them all. Link to it or list
  them.

- **Fixed** in CO20 (November 23, 2026): event-bus.md lists all 36 campaign commands and every
  fact kind with what records it. campaign-run.md lists commands by node and isn't a full list.

### BUG-034 LeaveNodeCommand doesn't wait for an open event's seats

- **Found** by CO9: `LeaveNodeCommand` (`scripts/campaign/`) doesn't check that every seat has
  chosen at an open event. Over the network a teammate's Leave would skip a seat that hasn't
  applied, and leaving after a pending Fight puts the run back on the map without the surprise
  combat. Today only the event panel's disabled Leave button prevents it. Latent until clients
  send commands (NT4, NT5).
- **Fix:** refuse Leave at an event until every seat has chosen and any pending combat has run,
  with a case.

### BUG-035 The intents refresh after each player action blocks the main thread

- **Found** by EN15, measured on the bench boards: after every player action the battle
  recomputes the enemy intents on the main thread. That takes 0.33 s on the key board and 0.78 s
  on the boss board in release, and 1.5 s and 6.3 s in debug. The debug time is inflated because
  the refresh's sandbox keeps verify mode on, while previews turn it off.
- **Fix:** EN16 (layer 5) decides whether the refresh moves to the preview worker or is split
  across frames, and whether the refresh's sandbox needs verify mode. Measure the boss board in
  release before and after.

### BUG-036 A resumed frozen map's turn can't end

- **Found** by CO1: after a frozen map resumes on an arrival, the rule that waits for every seat
  to end its turn (`PhaseRunner.seats_with_units`, `scripts/combat/phase_runner.gd`) counts only
  the seats in the map's `session.seats`. A unit sent from another seat isn't in it, so the
  visiting unit can act but no seat can end the turn. Latent: nothing but tests calls
  `send_unit()` until CO2.
- **Fix:** CO2 makes the receiving map count the sender's seat (for its turn and End Turn), with
  a case where a frozen map resumes and the visitor's seat ends the turn.

### BUG-037 A map that received units keeps its speed bonus

- **Found** by CO2: the receiving map records each sender (`CombatEncounter.senders_of()`), but
  `CampaignSession._collect_seat()` never sets `SeatOutcome.has_received_units`, so the map keeps
  its speed bonus. `campaign_session.gd` belonged to CO7 while CO2 built.
- **Fix:** in `_collect_seat()`, set `outcome.has_received_units` to
  `encounter != null and not encounter.senders_of(map.session_id).is_empty()`, update that
  member's doc, and add a case where a received map loses the bonus.

### BUG-038 A unit sent to a frozen map with no free tile never lands

- **Found** by CO2: a unit with no free tile waits for the target's next Phase Start (P11
  question 12), but a frozen map never reaches one, so the unit never lands, the map never
  resumes and the run waits forever. CO1's behaviour, not changed by CO2.
- **Fix** (decided by the user, November 22, 2026): an arrival that finds no free tile on a frozen
  map returns to its sender's won map, and that frozen map counts as one no unit can reach, so
  `is_run_lost()` can end the run instead of waiting; with a case. Lane D, with CO3.

### BUG-039 Loot found on a map never reaches the run

- **Found** by CO8: `map_objects.gd` records what a unit loots from a map object in
  `MapState.found`, under the looting unit's seat, but nothing applies it to the run when the
  battle ends. Co-op rules (P11 question 25) give loot to the map's owner.
- **Fix:** confirm whether solo applies found loot by another path; then apply `MapState.found` at
  the battle's end to the map owner's run state (pouch, convoy or gold as each kind says), with a
  solo and a co-op case.

### BUG-040 A 1-seat multiplayer run that loses never ends

- **Found** by CO8: a multiplayer session with one seat is neither solo nor co-op for the run-end
  path, so a lost battle leaves it on its map. It predates CO8.
- **Fix:** treat a 1-seat multiplayer run's loss as a solo loss (`SaveService.end_run(false)`), with
  a case.

### BUG-041 Skipping playback never stops for key moments

- **Found** by CO15: `FactPlayback.pause_hook` is never set anywhere, so skipping a phase's
  playback never stops for a key moment (a boss combat, a player unit's death), although
  `battle_view.gd`'s skip doc says it does.
- **Fix:** decide which (set the hook for the key moments the vision names, or correct the doc),
  then build it with a case; solo and co-op alike.

### BUG-042 The ENet pair case times out under full-run load

- **Found** at NT7's merge: in the full run (every suite in parallel, with two other builds running
  on the machine), `enet_dev_cases.gd`'s two headless instances reached the PLAY step but neither
  ended within 150 s. The net suite run alone passed, 264 cases. A known flake until fixed: rerun
  `net` alone.
- **Fix:** make the case hold under load (a limit that scales or a longer one, kept under the
  suite's 450 s), and report the step reached when it fails; no change to the game.

### BUG-043 Mirrors diverge on a map two seats share

- **Found** by CO16: in its 4-seat harness run, a battle with an accepted swap's visitor desynced
  every mirror after the first seat's Start. `PhaseRunner.start()` removes the seat from
  `seats_to_start`, and `end_turn()` records the seat in `ended_seats`, with no combat fact, so a
  mirror following facts never learns either. Any map two seats share hits it: a swap's visitor
  or a landed send. CO16's 4-seat case withdraws the swap before the battle (a NOTE in
  `tests/net/coop_campaign_cases.gd`) until the fix.
- **Fix:** record the per-seat Start and End Turn so mirrors follow them (a fact kind or an
  existing one's field, per the network contract), restore the swap in CO16's 4-seat case and
  remove its NOTE; harness cases with a shared map at 2 and 4 seats.

### BUG-044 Capture group 491 fails every capture run

- **Found** by CO13: since NT7 and CO15 merged, group 491 (`tools/captures/491_*`, NT6's) logs
  "No multiplayer peer is assigned" from `net_relay.gd:505`, four errors per size, so
  `run_captures.sh` reports FAIL at every size. Plain `dev` fails the same way; the shots
  themselves are fine and there are 0 layout issues.
- **Fix:** find which send runs with no peer in the capture (guard it in `net_relay.gd`, or give
  the group the peer it needs), so a clean capture run passes again; no game change.

### BUG-045 The intent rule tooltip draws off the top edge

- **Found** by CO13 (pre-existing): the intent rule tooltip on a unit in the map's top row opens
  above the unit and leaves the screen. CO13 stopped a viewed map's cursor from starting there.
- **Fix:** keep the tooltip inside the viewport (flip below, or clamp), with a case.

### BUG-046 A co-op battle stalls after one map ends

- **Found** by BF11's stricter ENet pair case (two instances, a 2-seat Standard battle): in two of
  four full runs one map ended, and the other, down to a Battle Medic that only waits, finished
  its enemy phase, advanced the darkness and changed objects, then started no player phase and
  never ended. Not load: a pinned seed reproduces it with the net suite alone, failing in 22.6 s.
  In both, the other map had already ended; BF11's unconfirmed guess is that the next round
  waits on a finished map.
- **Seeds:** `9456-F0E2-B5D2-6` (s0, the host's map, last fact #905) and `B072-5FA4-D5CB-1` (s1,
  the client's, last fact #1014). Reproduce by adding `"--run-seed=<seed>"` after `flag` in
  `_launch`'s arguments in `tests/net/enet_dev_cases.gd`.
- **Fix:** find why the round doesn't start on the remaining map (the per-map phase loop and how
  it treats an ended map; related to BUG-043's per-seat Start and End Turn), fix it, and add both
  seeds as pinned headless cases; the pair case goes back to random seeds after.

### BUG-047 A client mirror loses its battle at a forfeit

- **Found** by CO22 (P11 question 152), with or without a resume, in `scripts/net/client_mirror.gd`:
  - any accepted campaign batch during a battle closes the mirror's battle, so the
    `SEAT_FORFEITED` batch closes every client's battle;
  - after the battle ends a mirror still holds the forfeited seat, so the host's next capture is
    refused ("a capture for seats") until the mirror resyncs.
  CO22's harness case works around both (mirrors ask for a fresh sync after the forfeit, and new
  mirrors are built after the battle).
- **Fix:** in CO18, with P11 question 122 (a) (`forfeit()` on every mirror): a mid-battle
  campaign batch keeps the mirror's battle, and the mirror drops a departed seat at the battle's
  end; remove CO22's workarounds from `tests/net/forfeit_resume_cases.gd`.

### BUG-048 A client leaving an individual event is sometimes refused

- **Found** by BF11: in one of three net-suite runs, CO16's case "a client leaves the individual
  event on every mirror" was refused with "seat 0 hasn't chosen at the event" (CO16's BUG-034
  rule), and the battle-hash case that follows checked 0 hashes. Both passed in the other runs and
  in BF11's and the merge's full runs.
- **Fix:** find whether the case sends Leave before the host has applied seat 0's choice (a test
  ordering race: wait for the settle) or the host can take a Leave ahead of an earlier choice
  (a real race over the network), fix whichever, and make the follow-on hash case fail rather
  than pass with 0 checked.
- **Cause** (BF12): `_event_choice` returned null when seat 0's convoy was full (seed
  `13DE-42A0-8D33-4`, 2 seats), and `_send` only logged it. Not a network race: the relay
  resolves commands as they arrive, and a client's Leave is enabled only after its copy of the run
  shows every seat chose. The follow-on battle-hash case already failed with 0 checked.

### BUG-049 A held pad trigger turns fast-forward back on after a stop

- **Found** by EN19, by reading `battle_controller.gd`: `_unhandled_input` treats every non-echo
  `fast_forward` event with `is_pressed()` as a press, and RT (axis 5) keeps sending motion
  events while held, so after a key-moment stop lets go of the hold the next motion turns it back
  on. Not reproduced; it has applied in co-op since CO15 and in solo since EN19.
- **Fix:** count a press only on the trigger's released-to-pressed edge, with a case; also bring
  `battle_controller.gd`'s two lines over 100 characters (24 and 313) to budget if touched.

### BUG-050 The ENet pair host's battle stops moving in full runs

- **Found** in UL12's full run and again in the UL12 and CO17 merge run (November 23, 2026), each
  time under a full run while other builds ran. The host reached PLAY at 3.9 s, then nothing moved
  for 60 s with both maps mid-battle (`s0#359`, `s1#307`); its last lines were the client's
  attack accepted (`s1 CMD arrival 23 seat 1 unit:12 ... -> OK`), the batch and settle sent.
  The host then left the lobby, so the client failed as "the run's session ended". Message counts
  matched both ways. `net` alone passed twice right after. Seed `4EC9-C868-1610-B`.
- **Unknown yet:** whether a seed stalls on its own (as BUG-046's did: a driver that waits on
  something it never does), or load starves an instance for 60 s.
- **Fix:** pin `4EC9-C868-1610-B` and see if it stalls alone; if so, find what the host or the
  driver waits on and fix it; if not, make the no-progress limit hold under load. Add the seed as a
  harness case either way.
- **Fixed** in BF13 (November 23, 2026). The cause was the test's driver, not load, the game or
  the network code. On this seed both maps freeze with nothing to send, so the run is lost
  (`CombatEncounter.is_run_lost()`), and the driver waited for every map to end. The host's battle
  screen ends a lost run, but the host reaches it only if the client's campaign map routes
  everyone (21 of 48 earlier pair logs), so whether the run ended was timing. The seed stalled
  4 of 4 times alone. `PairPeer` now treats a lost run as an end (the host's screen or the driver
  calls `CampaignService.end_battle()`); the seed is a harness case in
  `coop_seeded_battle_cases.gd` (`LOST_SEEDS`). P10 question 55.

### BUG-051 NetLog calls get_unique_id() on a closed peer

- **Found** by BF13 (November 23, 2026): when an ENet client loses its host,
  `steam_network.gd`'s disconnect handler calls `leave_lobby()`, whose `NetLog.info` line calls
  `multiplayer.get_unique_id()` on a peer that is set but already closed. The engine prints
  "ERROR: The multiplayer instance isn't currently active". Seen only on the host-dropped path;
  nothing else goes wrong.
- **Fix:** in `NetLog._log`, also check the peer's connection status before asking its id.
- **Fixed** in BF15 (November 24, 2026): NetLog asks for the id only of a peer that isn't
  disconnected; a closed peer's lines read `[peer 1]`. Regression case in `gate_cases.gd`.

### BUG-052 Co-op starting heirloom route loop locks the host out

- **Found** in the user's live network test (November 23, 2026). The client takes its starting
  heirloom; its screen calls `RunScreen.go()`, which sends `NetRelay.NoticeKind.ROUTE`. The host
  answers with `RunScreen.go()` too, but `RunScreen.of()` reads the local seat's offer, and the
  host's is still open, so it routes everyone to `STARTING_HEIRLOOM` (its own screen reloads,
  resetting its choice). The client's screen opens with its offer closed, so its `_ready()` calls
  `RunScreen.go()` again: a ROUTE and a reload every frame ("NetRelay: received notice, 32 B" then
  "Entered screen STARTING_HEIRLOOM", repeating). Either seat picking first can start it.
- **Cause:** the starting heirloom is a per-seat screen (P11 question 61 lets one seat be on the
  map while a teammate's offer is open), but leaving it is a move for everyone, chosen by the
  host's own seat. The harness takes starting heirlooms by command, never through the screen.
- **Wider than the heirloom** (P18 inventory, November 24, 2026): any client screen whose
  `RunScreen.of()` disagrees with the host's re-routes from `_ready()` and loops the same way (a
  mirror not built yet at LOADING, one that missed a batch); every client following a teammate's
  batch sends its own ROUTE, so the host reloads everyone 1 + N times. Fixed by P18 RC1 (one
  routing authority), which takes over BF14.
- **Loop fixed** in BF14 (November 24, 2026). The new ENet offer pairs reproduced it on the old
  code: host first, the host's map reloaded 1046 times and the client sent 1047 route requests;
  client first, 30 requests and 29 entries on each side. BF14 makes leaving the offer a local
  move, has the host route by the run (`RunScreen.go_for_everyone()`), and lands each machine on
  its own seat's screen (`RunScreen.for_local_seat()`). It built the older choice (a seat that
  picked waits on the map); P18 question 1 has the team wait on the offer instead, which RC1
  builds on BF14. P11 questions 191–194.
- **Fixed** by P18 RC1 (merged November 24, 2026). Clients never route: no client sends a ROUTE
  notice, the host routes Loading, the offer and the map once each, and a seat that picks first
  waits on its offer ("Waiting for Player N.") until every offer is taken. RC1 removed BF14's
  `RunScreen.go_for_everyone()` and `RunScreen.for_local_seat()` and kept BF14's ENet offer pairs
  (both pick orders) on the new expectations. The live recheck is NT8b's.

### BUG-053 Cleave splashes the unit it struck

- **Found** in the user's playtest (November 24, 2026): the unit a Cleave attack strikes also
  takes Cleave's 2 splash damage. enemy-roster.md says "every other unit adjacent to the Brute";
  the user confirms the struck unit is meant to be spared.
- **Cause:** each Cleave (`data/enemies/brute.tres`, `brigand_captain.tres`, `powder_baron.tres`)
  selects with `Area` (`scripts/effects/blocks/selectors/area.gd`) centered on its owner over
  `data/shapes/adjacent.tres`, side any; the selector has no way to leave out the hit's target,
  which is always adjacent to a melee attacker.
- **Fixed** in BF16 (November 25, 2026): a new `Area.is_fact_target_excluded` on the three Cleaves
  leaves the struck unit out; the forecast, AI and intent area agree; the text says "every other
  adjacent unit". P01 questions 86–88. Still on the old Cleave, both on purpose or harmless:
  `tests/effects/golden_cases.gd` (its "deepest chain" case needs the struck unit splashed) and
  `tests/bench/forecast_bench.gd`.

### BUG-054 Starting heirloom tags cover the other choices

- **Found** in the user's playtest (November 24, 2026): on the starting heirloom screen
  (`ui/campaign/starting_offer_view.gd`, `heirloom_offer_card.gd`), a card's keyword tags draw
  over the other selections. The captures pass with 0 layout issues, so the layout check misses
  an overlap between siblings or a tooltip-like tag box.
- **Fixed** in UL13 (November 29, 2026): each card's keyword column opens under the card, else over
  it (`EffectText.tooltip_placement`), never over another choice; checked at 1280×720, 1920×1080
  and 1280×800 by key, pad and mouse (`starting_tags_cases.gd`). The key heirloom picker likely
  needs the same (BUG-062).

### BUG-055 Editor resaves change the build fingerprint

- **Found** in the user's two-machine test (November 23, 2026): a build mismatch between two
  Windows machines on the same commit. `NetContract.content_digest()` hashes the raw bytes of every
  file under `res://data/` and `res://maps/`. Opening the project in the editor resaves
  `maps/greybox_tile_set.tres` (adds an `ext_resource` uid) and `maps/standard/bandit_camp.tscn`
  (gives the scene a **random** uid, different on each machine). A checkout with other line endings
  (`core.autocrlf`; a Mac) differs too. The user keeps those resaves uncommitted (editor
  configuration), so the digest must not depend on them.
- **Fix (BF15):** hash content that ignores editor-only differences (uid attributes, line
  endings), and log each fingerprint part at boot so a mismatch says which part differs.
- **Fixed** in BF15 (November 24, 2026): `.tres` and `.tscn` files hash with CRLF as LF and without
  `uid="uid://..."` on the header and `ext_resource` lines. A clean checkout, one with the two
  resaves and an all-CRLF copy of 89ada1c all booted with fingerprint -8390548712162848460; before
  the fix the main checkout and a clean one differed. `bandit-bash/.gitattributes` already forces
  LF in every git checkout, so line endings only differ outside git. P10 questions 56–60.

### BUG-056 The Boss's end in co-op strands clients

- **Found** by the P18 inventory (November 24, 2026): `CampaignService.end_won_run()` checks only
  that the Boss is beaten (`campaign_service.gd:377-384`), not every seat's picks; the overlay's End
  run routes only the local machine (`victory_overlay.gd:425-432`). The host's end sends
  `_client_run_ended`, which drops each client's replica and mirror, and the clients stay on the
  overlay until they press End run again. Not yet reproduced live.
- **Fix:** P18 RC4: the Boss's end is a ready gate; the host ends the run and routes everyone.

### BUG-057 A refused Leave gives up unclaimed rewards

- **Found** by the P18 inventory (November 24, 2026): the victory overlay's Leave sends the seat's
  skip commands before `LeaveNodeCommand` (`victory_overlay.gd:424-440`); when Leave is refused
  because a teammate hasn't picked (`:462-468`), the skips have already gone through.
- **Fix:** P18 RC4, with question 5's confirm.

### BUG-058 A co-op start can read as a rejoin

- **Found** by BF14 (November 24, 2026; P11 question 193): `CampaignService` marks a client to
  move on its next sync when its mirror gets a run while it isn't on a run screen
  (`campaign_service.gd:720-731`). Over ENet the run's data can arrive before the host's route to
  Loading, so a normal start takes that path and the client opens its own offer alone. The test
  host avoids it by routing to Loading one frame before starting the run.
- **Fixed** by P18 RC1 (merged November 24, 2026). The host's route to Loading always goes out
  before the host could have heard the client's sync request, so it arrives first. A client that
  started in the lobby and is no longer there when its sync lands was already routed by the host:
  it is a new run, stays put, and logs "A new run: the host's route to LOADING came before its
  state; staying." A real join from the lobby and a reconnect move as before. Nothing new crosses
  the network. The test host no longer routes first, so both offer pairs exercise the race
  (`routing_cases.gd` `_test_new_run`).

### BUG-059 An attacker is caught in its own area

- **Found** by BF16 (November 24, 2026; P01 question 89): an `Area` centered on the hit's target
  includes the attacker when it attacks from an adjacent tile. A Raider (Javelin, range 1–2)
  striking at range 1 takes its own 3 Trample splash; a Hexer or Hex Matron (Simple Dark, range
  1–2) at range 1 loses 1 Stance to its own Curse.
- **Decided** (user, November 25, 2026): spare the attacker. Fix in BF16, beside BUG-053.
- **Fixed** in BF16 (November 25, 2026): a new `Area.is_owner_excluded` on the Raider's Trample,
  the Hexer's Curse and the Hex Matron's Curse and Hex Storm curse; the forecast, AI and intent
  area agree; the text adds ", except this unit". The Warcaller's War Horn ("this unit and units
  within 2 tiles") includes itself on purpose and doesn't set it. P01 question 89.

### BUG-060 Charge no longer triggers at MOV 4

- **Found** in the user's playtest of `map_gameplay_rework` (November 29, 2026): the Hakkapel's
  Charge (unit-roster.md: "While this unit moved 4+ tiles this turn: +2 damage"; Charge+ +4)
  never triggers since RF-054 cut Mounted units from MOV 7 to 4 (CT15). Only on the rework
  branch; dev still has MOV 7.
- **Unknown:** whether it can't trigger at all (the count of tiles moved, or a full 4-tile move
  that still ends short of an attack) or only rarely (4 of 4 MOV used before attacking).
- **Other movement-dependent content to check** (`while_position_condition.gd`'s
  `MOVED_AT_LEAST` and `HAS_NOT_MOVED`, used by `hakkapel.tres`, `raider.tres` (Trample, 3+ at
  MOV 4), `archer.tres`, `crossbowman.tres`, `brothers_in_arms.tres`, `fletchers_kit.tres`,
  `simple_quiver.tres`), plus anything else that reads tiles moved, MOV or path length: shoves,
  the AI's reach and threat, Mobile access.
- **Fix (BF17):** investigate and fix any counting bug; thresholds that no longer fit MOV by type
  are a value change for the user.
- **Decided** (user, November 29, 2026): Charge is reworked rather than re-thresholded: +1 damage
  per tile moved this turn, Charge+ +2 per tile (RF-062), built in BF17.
- **Fixed** in BF17 (November 29, 2026, on `map_gameplay_rework`): not a counting bug. Charge
  counted correctly but needed all of Mounted MOV 4 on cost-1 tiles. Reworked per RF-062 with a new
  `TilesMoved` value block (P01 question 90). Found on the way: BUG-061.

### BUG-061 Tiles moved carry into the other side's phase

- **Found** by BF17 (November 29, 2026): `CombatUnitState`'s tiles moved lasted until the unit's
  own side's next Phase Start, so a Hakkapel that charged kept Charge on its enemy-phase counters,
  a Raider that moved 3+ Trampled on its player-phase counters, and a Crossbowman that had walked
  lost Steady Aim on its counters.
- **Fixed** on `map_gameplay_rework` in BF17: `CombatState.tiles_moved()` returns 0 outside the
  unit's own side's phase (P01 question 91); the saved field is unchanged. **dev still has it**:
  the fix reaches dev with the rework's merge, or is ported if the rework is cut.

### BUG-062 Key heirloom picker tags may cover choices

- **Found** by UL13 (November 29, 2026; P07 question 49): `KeyHeirloomPicker` on the victory screen
  lays heirloom cards in a row like the starting offer. Not yet reproduced. **Fix:** the same one
  line as BUG-054 (`EffectText.tooltip_placement` under, else over), with a case and captures.
- **Not reproduced** in BF18 (November 29, 2026): the picker shows one card with Back below it, so
  the column beside the card covers no choice; opening it under the card would cover Back. Picker
  unchanged; `key_heirloom_tags_cases.gd` covers every key-drawable heirloom with keywords at three
  sizes by key, pad and mouse. Found on the way: BUG-065.

### BUG-063 The enemy hover tooltip goes under the HUD

- **Found** by UL13 (November 29, 2026; P07 question 49): the hover tooltip is clamped to the
  window, not `BattleView.map_area`, so near the board's edges the HUD columns cover it (capture
  204). The old rule tooltip had the same problem. **Fix:** clamp it to the map area. The captures'
  layout scan doesn't catch a tooltip drawn over a sibling; a check for that would have.
- **Fixed** in BF18 (November 29, 2026): `IntentRuleTooltip` keeps the tip inside its `BattleView`'s
  `map_area`, flipping below on the top row and sliding sideways at the edges; checked at the four
  edges and corners at three sizes (`map_area_tooltip_cases.gd`, fails before the fix).

### BUG-064 Co-op seeded battles stall in the enemy phase

- **Found** by CT16's seed probes on `map_gameplay_rework` (November 25–29, 2026), with the
  driver of `tests/net/coop_seeded_battle_cases.gd`: on some seeds a map stops unfinished in the
  enemy phase, turns 10–15. Both maps on C, D, 12, 16, 1A and (after EN22) 9E37-79B9-7F4A-7; only
  s0, right after seat 1 sends, on 6, 8, B, 5D, 77 and F. The first group already stalled on the
  rework branch without CT16. Not checked on dev.
- **Unknown:** whether it is the battle engine (an enemy phase that never ends), the co-op freeze
  and send, or the test driver (BUG-050 was the driver). About 1 seed in 10 freezes a map at all.
- **Next:** reproduce one seed of each group on the rework branch and on dev, and say which layer
  stops. A network-lane investigation (Lane E is free).

### BUG-065 Key heirloom picker column opens in the wrong place

- **Found** by BF18's captures (November 29, 2026; P07 question 51): `KeyHeirloomPicker.open()`
  focuses the card before the modal lays out, so the keyword column is placed against the card's
  old position and shows at the window's top right (capture 216). Hovering a keyword places it
  correctly (capture 217). It covers only the dimmed background.
- **Fix:** focus the card one frame later in `open()` (`key_heirloom_picker.gd`), with a case that
  goes through `open()`.
- **Closed, not a bug** (BF19, November 29, 2026): every seed ends a lost co-op run.
  `is_run_lost()` is true, each unfinished map is frozen (held at the enemy side's ended phase,
  which the detail printed as `side 2`), the client equals the host, and the driver stops because
  no seat can act. Six of the twelve seeds are `watch_post`, whose last enemy waits in a vault
  behind a lever door at (4, 2) that the test driver never opens (lever at (7, 3)); the rest are
  ordinary defeats. It predates the rework (9 of 12 also lose on dev). The case now prints
  `frozen` and `run lost`; seed C joins `LOST_SEEDS` and seed 6 starts `SENT_LOST_SEEDS`. For
  MP13: watch_post's vault enemy only comes out if someone opens the door.
- **Fixed** in BF20 (November 29, 2026), differently from the suggested fix: `KeyHeirloomPicker`
  places the card's column again whenever its panel or the card moves (`item_rect_changed` →
  `place_tooltips`), as the guildhall and purchase panels do. Focus stays in `open()`, because the
  card moves more than once as the panel centres and the text wraps. `key_heirloom_open_cases.gd`
  opens the picker through `open()` for every key-drawable heirloom with a keyword at three sizes
  and fails before the fix; capture 216 shows the column level with the card.

### BUG-066 The battle hint bar clips its last hint

- **Found** by UL15's captures (November 29, 2026): the battle hint bar's last hint is cut off
  ("… B Pa") and its pad keys are written as text ("D-pad up/D-pad down/…") where the victory
  bar draws button glyphs (shots 207 and 217; 497's shots show it too, so it predates UL15). The
  captures' layout scan doesn't detect a clipped label.
- **Fix (BF22):** glyphs as the victory bar does, no clipping at the three capture sizes, and a
  check that would catch a clipped hint.
- **Fixed** in BF22 (November 29, 2026): unnamed pads read as the "other pad" family, which had
  no glyphs, and the full IDLE and MOVE rows were too wide on every family (979–1002 px of 932).
  Other pads now draw the Xbox glyph where theirs has none; a row that doesn't fit narrows its gaps,
  then leaves hints out in a set order (P07 56–57). Every battle row fits on every family at three
  sizes (`hint_fit_cases.gd`); captures 222–231. Found on the way: BUG-067.

### BUG-067 Several hints share one stick glyph

- **Found** by BF22 (November 29, 2026): on Xbox, Runes, Log, Heirlooms and Scroll all read "RS";
  on PlayStation, Log, Heirlooms and Scroll draw the same stick glyph. Those actions are probably
  stick directions or a stick press plus direction; the hint shows the stick alone.
- **Fix (UL16):** show each action's own direction or chord, so no two hints on one row read the
  same.
- **Fixed** in UL16 (November 29, 2026): the bindings never collided; the bar now adds each stick
  push's direction from its binding ("RS →" Log, "RS ←" Heirlooms, "RS ↑/RS ↓" Scroll; the stick
  glyph then the arrow on PlayStation; the press stays "RS" / R3). `hint_distinct_cases.gd` checks
  every battle row on four device families and fails before the fix. Captures 232, 235, 236.

### BUG-068 The hint bar cuts its glyphs

- **Found** by TL3's clipped-label scan (November 29, 2026): every `ControlHintBar`'s text box is
  16 px tall (a 40 px bar less 12 px top and bottom margins) while its key glyphs draw 20 px
  (`glyph_height`), so 235 of 237 shots clip 5 px; shot 04 shows the Enter glyph's top edge
  missing. BF22's fit case measured width only. Held on `KNOWN_CLIPS` in `capture_screens.gd`.
- **Fix (UL17):** raise the bar's height, trim its vertical margins or shrink `glyph_height`
  (Lane A's call); then remove the `KNOWN_CLIPS` entry and fill in that file's TOD-001.
- **Fixed** in UL17 (November 29, 2026): the bar has its own panel style in `battle_theme.tres`,
  the plain panel's look with 8 px top and bottom margins, so its 21 px line fits a 24 px text
  box; the bar stays 40 px (P07 63). `KNOWN_CLIPS` is empty and its TOD-001 removed; captures pass
  with 0 issues and 0 known clips at three sizes; `hint_fit_cases.gd` checks height too.

### BUG-069 An abandoned threaded route load is never collected

- **Found** by RC3 (November 29, 2026): `SceneRouter` loads co-op team routes on a thread; when a
  newer route arrives mid-load it wins, but the older load is never collected with
  `ResourceLoader.load_threaded_get`, so its resource lingers until that path is requested again.
  Small; no gameplay effect. **Fix:** collect (or ignore and release) the abandoned request.
- **Fixed** in P18 RC6 (November 30, 2026): a route given up mid-load is collected once its load
  finishes, in a later frame, so the main thread never waits on it; `routing_cases.gd` covers it.

**BUG-056 and BUG-057, fixed by P18 RC4 (November 29, 2026):** the Boss's End run is a ready gate;
once every seat has pressed it, the host calls `end_won_run()` and routes everyone to Results
(`coop_gate_cases.gd`'s boss case). A Ready with rewards open asks "Skip your unclaimed rewards:
…?", nothing is skipped until it is confirmed, and a teammate can no longer refuse it (P18
question 5; the results and unclaimed-chest cases).

### BUG-070 A client sends the host-only roll command

- **Found** by P18 RC6 (November 30, 2026): on a client, the Treasure, Armory and Guildhall
  screens send the roll command only the host should send (`treasure_screen.gd:104`,
  `armory_screen.gd:96-97`, `guildhall_screen.gd:101`). It reaches the host after the host's own
  roll and is refused ("already rolled") once per visit. Harmless, but each visit costs a message
  and a warning.
- **Fix (Lane B):** only the machine that routes sends the roll (`ScreenGate.routes_here()`), with
  a case that a client's visit sends none.

- **Fixed in BF23** (merged December 1, 2026): Treasure, Armory and Guildhall send their roll on entry only
  where `ScreenGate.routes_here()` (solo and the co-op host); a case in `coop_gate_cases.gd`.
### BUG-071 The ENet real-screen pair sometimes fails under full-run load

- **Found** by P15 UL19 (November 30, 2026), and again in the orchestrator's full run of the UL19
  merge: the two cases in `tests/net/enet_dev_cases.gd` that share one real-screen pair run
  ("two instances take their starting heirlooms on the real screens, the host first (BUG-052)"
  and "two instances play a run through the real screens, Ready on both at each hand-off") fail
  together. Seen on an untouched `4213c570` (UL19) and on the merge; the orchestrator's own full
  run of `4213c570` passed, and `run_tests.sh net` alone passed 3 of 3 on the merge.
- **TL4 (November 30, 2026)** saw it 3 times out of 3, twice on its branch and once on a clean
  dev worktree with `run_tests.sh net` alone, always "the event's battle lost the run". So it
  isn't only full-run load; other builds running at the same time may be what matters.
- **Seen again** in UL21's, CT17's and MP14's full runs (November 30, 2026); `net` alone passed each
  time. RN15's full run (`JOBS=8`, four builds running, November 30, 2026) hit a third symptom, the
  client-first starting heirloom pair: `PAIR FAILED host: the offers didn't settle on the map in
  45 s`, the client's session ending at step OFFER after 45.4 s; `net` alone then passed 542/542. RN15's merge run hit the first symptom on both pair
  cases ("the event's battle lost the run", at step RUN); `net` alone passed again. MP16's merge
  run hit the same symptom on the same two cases, and `net` alone passed. Four full runs in a row
  have now failed on it, each with three or four builds running on the machine.
  BUG-072's session saw both pair cases fail twice while exports ran beside the tests (the
  offers not settling in 45 s; the event's battle lost the run); CT19's and BUG-072's merge runs passed. UL23's
  first full run and one `net` rerun failed it too ("nothing moved for 60 s at step RUN"; offers not settling). UL24's
  full run failed both pair cases again ("the event's battle lost the run"); `net` alone passed.
- **Fixed** (BUG-071, merged December 1, 2026): symptom 1 was the test, whose every run drew a new
  random seed (11 of 57 seeds lost the floor-5 event fight; CT19 changed nothing, the driver uses
  no items); the pair now runs on a pinned seed with the client's map played after the host's, and
  `net` alone went from 8 of 10 to 10 of 10. Symptom 2 is BUG-073's cause; symptom 3 is BUG-076.
- **Worse after CT19 and RC9 (November 30, 2026):** at UL24's merge `net` alone failed too, and on dev
  at `89e16267` (RC9, before UL24) in a clean scratch worktree it failed twice more with nothing else
  running: both pair cases each time ("the event's battle lost the run", at step RUN), once also the
  client-first offer pair ("the offers didn't settle on the map in 45 s"). The battle's batch counts
  differ between runs (`s0#859 s1#808`, `s0#979 s1#596`), so the pair's event battle doesn't play
  the same way twice. A lead to check: CT19 took every army's Potion, Guard Tonic and Minor Heal, so
  that battle may now be lost far more often. Raised to S2: it hides real `net` failures at every merge.
- **Two symptoms:** (UL19) `PAIR FAILED host: the event's battle lost the run, so the route can't
  go on, at step RUN`; (merge) `PAIR FAILED host: nothing moved for 60 s, at step RUN after 72.7 s,
  maps s0#599 ended s1#208 ended`, the client then losing the host. The route had reached GAMEPLAY
  through the Unknown's `bandit_toll` event both times.
- **Expected:** the staged route goes on to Results in every run. Like BUG-050, find whether the
  driver loses the battle or misses a hand-off under load, or the game stalls after both maps end
  (the second symptom would be a real co-op stall).
- **Seen again** (BF29's full run, December 1, 2026, five builds running, on a branch without
  BF25's fix): the client-first pair, "the offers didn't settle on the map in 45 s"; `net` alone
  passed. Consistent with BUG-076, which BF25 fixed; watch for it on runs after BF25.

### BUG-072 The content fingerprint differs between Windows and macOS

- **Found** in the user's live test, Windows against a Mac (November 30, 2026): both on dev at
  `45b0ff91` with clean `data/` and `maps/`, both format `e0198ba37c36d0638cd241e18bba279b`, but
  content `484bc2a176ee880139379227e65b474c` on Windows and `ce78229399f1ae162b3e17f455511199`
  on the Mac, so the host refused the client as `BUILD_MISMATCH`.
- **Cause:** `NetContract._digest_folder` (`scripts/net/net_contract.gd`) lists files with
  `DirAccess.get_files_at`, which leaves out hidden files. macOS treats a dotfile as hidden;
  Windows only a file with the hidden attribute. Windows hashed 468 files, the Mac 431: the
  difference is the 37 empty `.gitkeep` files. Recomputing on Windows without them gives the
  Mac's digest exactly. An exported build may differ from an editor run the same way, if the
  export leaves the `.gitkeep` files out.
- **Workaround (live test):** the 37 `.gitkeep` files under `bandit-bash/data` and
  `bandit-bash/maps` were marked hidden on the Windows machine (a file attribute; git doesn't
  see it), so both compute `ce78229…`. Undo with
  `attrib -h` on each, once the fix is in.
- **Fixed in BUG-072** (merged November 30, 2026): the digest lists hidden entries and drops every name
  starting with "." on every platform, and `project.godot` sets
  `editor/export/convert_text_resources_to_binary=false` (P10 question 61), so an export hashes the
  same text as an editor run; a net case guards the setting. Windows editor run and Windows export
  agree at `03329ee6` (content `4bb85fe6…`, fingerprint `4255587163135189950`); a Mac export is
  unverified (no macOS template on the Windows machine). The `.gitkeep` workaround no longer matters.
- **Fix (Lane E):** the digest skips dotfiles on every platform and doesn't depend on what the
  OS calls hidden; a case that a dotfile changes no digest, and one that an exported build and
  an editor run agree. The fingerprint is computed, so no protocol bump.

### BUG-073 A co-op battle hangs at its end gate after a unit is sent

- **Cause found** by BUG-071 (December 1, 2026): a client's copy of the battle emits no
  `batch_resolved` when a batch arrives (`scripts/sessions/combat_session.gd:489`), so the client
  re-runs `BattleScreen._ready_at_end()` (`ui/battle/battle_screen.gd:356`) only when the map it
  views settles. If the client's own map ends first and the last batch lands on a map it isn't
  viewing, it sends `seat_loaded` but never `seat_ready`, and the host's gate waits forever
  (`GAMEPLAY #33 ready [0]`). Reproduced 2 of 2 with the ENet pair on its pinned seed with the
  host's map played last; it matches the live host log. S2. **Fix:** BF24 (Lane E), with a focused
  case; then the pair's map order (`enet_dev_cases.gd`, the client's map last) can flip back.
- **BF23 (December 1, 2026)** confirmed the gate side works: a client's end-gate `ScreenGate` takes a gate
  reopened at the start gate's key whether it is made before or after the reopen ("coop gates end
  key"); the hang is only `_ready_at_end()` never running on the client.

- **Stub** (user, November 30, 2026): seen once in the live test, Windows host against a Mac, on
  dev `45b0ff91`, map `bandit_camp`, run seed `0F87-8DA4-45AE-3`; the user isn't sure of the order
  of events or that it can be repeated. Revisit it if a playtest shows it again; no step is queued.
- **What the user saw:** both players waiting for the battle to resolve and go to the rewards
  screen, the map showing and nothing happening. The host was viewing a teammate's map; viewing
  its own map again got everyone moving.
- **The host log:** seat 1 (the Mac) won its map and sent its Drengr to seat 0's map; seat 0's
  map then ended in its enemy phase (batch `s0#119-s0#152` stops after the enemy Phase Start).
  The end gate opened (GAMEPLAY at `#11`, the start gate's key) and the client sent `seat_loaded`
  but no `seat_ready` before the log ends.
- **A likely cause, unconfirmed:** a map's facts play on the board only while it is viewed
  (UL18), and the battle's end waits for this machine's board to settle
  (`BattleScreen._hold_end` / `_ready_at_end`, `battle_screen.gd:339-365`), so a host watching a
  teammate's map may hold the end until it views its own. The end gate reusing the start gate's
  key is a second thing to check.
- **If it recurs:** note which map each machine was viewing when the last map ended, and save
  both machines' logs.

- **Fixed in BF24** (merged December 1, 2026): a client's map copy emits `CombatSession.batch_applied`
  after `apply_batch()` queues a host batch, and `BattleScreen` re-checks the end on it for every
  map (still after the viewed board settles). `coop_end_gate_cases.gd` covers the orders; the ENet
  pair now plays the host's map last; `net` alone passed 5 of 5. The next live test checks it by
  hand: the Mac wins its map first and stays on it while the host is still fighting.
### BUG-074 A keg's forecast HP after isn't 0 when its own blast breaks it

- **Found** by P04 MP14 (November 30, 2026): forecast a 5-damage sword attack on a 10 HP powder
  keg. `CombatForecast.UnitOutcome.hp_after` reads 2, the HP after the hit, though the keg's own
  reaction breaks it and `is_defeated` is true; the field's doc says "0 when defeated". The
  forecast panel shows "10 → 0 (defeated)", so no player sees it.
- **Lives in** `scripts/combat/combat_forecast.gd`. Fix: a defeated outcome's `hp_after` is 0, with
  a case.
- **Correction:** the panel was wrong too: it showed "10 → 2 (defeated)" and the board's HP flash
  drained to 2 (both read `hp_after`).
- **Fixed in BUG-074** (merged November 30, 2026): `UnitOutcome.finish()` gives a defeated unit 0;
  `CombatState.defeat()` keeps a broken object's HP by design (map objects break with HP left), so
  the fix stays in the forecast. Objects broken without damage (a chained keg, a lever's target) now
  forecast "N → 0 (defeated)" too (P02 question 23).

### BUG-075 A Steam name could be read as BBCode

- **Found** by P15 UL22 (November 30, 2026) as a risk, not seen: `CampaignLink.seat_name` now
  returns Steam names, which players choose freely. `name_seats` puts them into rules text, and
  where that text reaches a `RichTextLabel` with BBCode on (an event option's refusal, for one), a
  name such as "[b]Sam" or "[url=...]" would be parsed as markup.
- **Fix:** escape the name (`[` as `[lb]`) wherever seat names enter BBCode text, with a case using
  a staged name (`CampaignLink.staged_names`). First confirm which labels parse BBCode.
- **Fixed** in BF28 (merged December 1, 2026; P11 questions 209 to 213). Every seat-name label is
  plain text except the event outcome summary's "Waiting for <names> to choose." line, an
  `EffectText`, which already escaped BBCode; the gap was its keyword markup ("[kw=xp]Sam[/kw]"
  drew as the XP keyword). `EffectTerms.escape()` writes "[" as `[lb]` there and the marked-text
  readers read it back. BF28 also redraws late Steam names (`SteamNetwork.member_name_changed`,
  `CampaignLink.follow_names`) on the ready rows, the co-op bar, Maps rows, send panel, the
  "Viewing" chip, the unit panel and the unit detail; the rest is BUG-083's follow-up.

### BUG-076 A route's background scene load can hang forever

- **Found** by BUG-071 (December 1, 2026): `SceneRouter._load_route()` and `_poll_route()`
  (`scripts/autoload/scene_router.gd:377`, `404`) stay at `THREAD_LOAD_IN_PROGRESS` with the
  progress frozen (0.4 on STARTING_HEIRLOOM, 0.4375 on GAMEPLAY) while the main loop runs; the
  machine stays on the old screen and its gate never loads. Seen on hosts and clients for
  STARTING_HEIRLOOM, CAMPAIGN_MAP and GAMEPLAY, only with many instances running: 1 load in 16 and
  1 in 40 in two experiments, stuck over 360 s while the other 671 loads took at most 3.6 s.
- **Not found:** whether it is SceneRouter or Godot 4.7.1's threaded loader. Options: a watchdog
  that falls back to a plain scene change after no progress; the engine's threaded-load issues.
- **Fix:** BF25 (Lane B), investigation first. The ENet pairs keep their 45 s and 60 s limits and
  name a stuck load's status and progress when they fail (P10 question 64).
- **Seen again** (BF26 report, December 1, 2026): the ENet pair's two cases failed once with
  `screens: host (none)` in a `net` run without BF26's fix; they didn't recur in five later runs.
  Possibly this load.
- **Fixed** in BF25 (merged December 1, 2026; P14 questions 8 to 10). **Cause:** Godot 4.7.1's
  loader, open issue godotengine/godot#120827. A route's threaded load compiles a screen's script
  holding GDScript's cache lock; a `preload()` of a scene in that script (33 such lines in UI
  scripts) becomes a new pool task, and under CPU contention a second pool thread can start it and
  wait on the same lock forever. A 40-instance stress stalled 48 of 200 instances with BUG-076's
  frozen progress; a synchronous fallback froze the main loop in 12 of 12. **Fix:**
  `project.godot` `[threading] worker_pool/low_priority_thread_ratio=0.0` (one low-priority slot,
  the engine's default on 6 threads or fewer): 0 stalls in 240 instances, loads no slower. A load
  with no progress for 15 s logs one warning (`SceneRouter.stall_warning_seconds`) and goes on.
  Four cases in `tests/net/route_stall_cases.gd`. **Revisit** the setting at the Godot upgrade
  that fixes #120827; work moved onto the pool later (EN20's intents, P05 question 17) runs at
  high priority or revisits it.

### BUG-077 The HUD's left column overflows a 720-high window on a Key battle

- **Found** by MP15's capture group `499_wall_joins` (December 1, 2026): a Key combat on the Gatehouse or
  the Hall at 1280x720 with the cursor on a player unit puts `LeftColumn` at y −5.5 to −7 (683 to
  686 tall), so the turn counter is cut off at the top; the Gatehouse showed it at 1920x1080 too.
- **Cause:** the objective panel's reinforcement lines, the tile panel and the unit panel together.
- **Lives in** `ui/battle/hud/` (Lane A). The capture group now rests the cursor on an empty tile
  for its Key and boss shots, so the captures don't show it; a fix needs its own shot.
- **Fixed** in BF27 (merged December 1, 2026; P15 questions 73 to 75). Measured at 1280x720: the
  column has 656 units of room and reached 783 at its tallest (a Hakkapel with every unit panel
  row); the whole HUD scales to 1280x720 at 1080 too. Now the reinforcement status is one line
  ("Reinforcements: end of turn N"), the tile info gives way only while the column can't hold it
  (it always shows at 1280x800), and the column grows only downward, so the turn counter and
  objective always show. 22 cases in `ui/display` (`left_column_fit_cases.gd`); capture group
  `499_worst_case_hud` (shots 282 to 284). Not measured: co-op's owner line (about 23 units; about 1
  spare at the tallest).

### BUG-078 A forfeit that ends the battle may not reach the end gate

- **Found** by BF24, by reading only (December 1, 2026): `CombatEncounter.forfeit()` sends only an
  encounter batch when the leaving seat has no units on a teammate's map still in play.
  `BattleScreen` checks the battle's end on map batches (the host's `batch_resolved`, a client's
  `batch_applied`) and when its board settles. If the forfeited map was the last one still being
  fought, neither machine may check again unless it was viewing that map (CoopBattle then moves
  the view).
- **Expected:** the battle ends and every seat reaches the end gate. **Possible actual:** a stall
  like BUG-073.
- **Fix:** BF26 (Lane E): reproduce it with a case first; then also re-check the end on the
  encounter's batches (`ui/battle/battle_screen.gd`). S2 if real.
- **Fixed** in BF26 (merged December 1, 2026). Reproduced in-process: without the fix the host held
  nothing and a staying client never sent Ready. `BattleScreen` now re-checks the end on the
  encounter's batches too: the host's `CombatEncounter.batch_resolved` and a client's new
  `CombatEncounter.batch_applied`, still after the viewed board settles (P18 questions 56 and 57).
  Four cases in `tests/net/coop_end_gate_cases.gd`; `net` alone passed 3 of 3. The next live test
  checks a forfeit by hand (the Mac forfeits with no unit sent; with a unit sent; quits while its
  map is the last being fought, then the host's Remove).

### BUG-079 A mirror loses a landing when a forfeit arrives with it

- **Found** by BF26 (December 1, 2026) while building its "unit away" cases.
- **Steps:** a seat's unit lands on a teammate's map; that seat forfeits; a client hears both
  batches with no frame between them.
- **Cause** (read and seen in a case): `CombatEncounter.apply_batch()` follows the seat's
  `UNIT_LEFT` first, and `_leave_battle()` drops the landed unit's way before `_drop_landed()`
  records the landing (`_arrived_on`, `_senders`).
- **Expected:** the mirror's encounter matches the host's. **Actual:** a debug build logs
  `mirror hash mismatch` and resyncs; a release build keeps a different senders list until the
  next snapshot. In play it needs both batches in one frame. BF26's cases settle the landing first,
  as `CoopBattle.refresh()` does each frame.
- **Fix:** Lane E after BF28 (`scripts/sessions/combat_encounter.gd`, `apply_batch()`). May touch
  the same function as the combat rework on `combat_rework`.
- **Fixed** in BF30 (merged December 1, 2026; P11 question 214): a mirror's `apply_batch()` settles
  any pending landing before following facts. Reproduced in-process at 2 and 4 seats (senders `[]`
  against the host's `[1]`; `[2]` against `[1, 2]`) and over the loopback. The host can't reach the
  order: `_arrive()` records the landing as it places the unit, and a forfeit is a command of its
  own. Nine cases in `net` (`landing_forfeit_cases.gd`, two no-frame variants in
  `coop_end_gate_cases.gd`, whose forfeit cases now fail on a logged mirror hash mismatch). Live
  test: the Mac sends a unit, it lands, the Mac forfeits; then again with the forfeit before it
  lands. No "mirror hash mismatch" in either log.

### BUG-080 A client's run restore warns after a forfeit

- **Found** by BF26 (December 1, 2026): `ClientMirror._restore_run()` (`client_mirror.gd:306`)
  pushes "RunSaveSections: the save holds N of the run's M parts; the run can't load" at every 3- and
  4-seat battle end after a forfeit. Also on dev before BF26, in `forfeit_network_cases.gd` and
  `forfeit_resume_cases.gd`. Every case passes.
- **Not checked:** whether a staying client's run state misses a part after a seat leaves (which
  could matter at a rejoin) or only the warning is wrong.
- **Fix:** a Lane E look later; S4 until checked.

### BUG-081 Haunted's Block line pushed the HUD's left column over the map

- **Found** by BF27 (December 1, 2026) while measuring the left column: with Haunted's ban the unit
  panel's Block line ("Block N · Can't gain Block", UI12's line in `ui/battle/unit/unit_panel.tscn`)
  was 254 to 262 units wide, which widened the HUD's left column over about 46 units of the map
  area at every size.
- **Fixed** in BF27 (merged December 1, 2026; P15 question 75): the line wraps; the fit cases check
  the column stays left of the map area.

### BUG-082 A failed route load can't recover

- **Found** by BF25 (December 1, 2026) reading Godot 4.7.1's source, not seen in a run: a FAILED
  threaded load stays registered while its request is uncollected (`resource_loader.cpp:769-777`,
  `226-248`), so `SceneRouter._poll_route()`'s "a failed load loads at once" path, which calls
  `goto_screen()`, joins the failed load. The request is never collected either:
  `_stop_route_load()` only gives up loads that are IN_PROGRESS or LOADED.
- **Expected:** a failed route load is collected and the plain load really starts again (or the
  failure is shown).
- **Fix:** Lane B after RC8; S4.

### BUG-083 The lobby list shows "[unknown]" for a late Steam name

- **Found** by BF28 (December 1, 2026): the lobby member list (`ui/screens/lobby_screen.gd`
  `_rebuild_member_list`) draws Steam's "[unknown]" or a blank for a joiner whose name hasn't
  arrived, and redraws only when the member list or a Ready flag changes.
- **Fix:** the late-names follow-up (P11 question 213): the lobby list and the other screens BF28
  didn't reach call `CampaignLink.follow_names`. Lane E after BUG-079; S4.
- **Fixed** in BF31 (merged December 1, 2026; P11 questions 215 to 219): lobby rows and the title
  use `CampaignLink.shown_name` ("Player N" by seat until Steam has the name, never "[unknown]")
  and rebuild on `member_name_changed`; the route vote, Camp and event team statuses, the event
  vote status and waiting line, the swap panel and picker and the Team view rows follow names
  while in the tree. The rest (the vote badge tooltip, the starting heirloom's waiting line, event
  card refusals, Team view notes, swap status lines, the Armory and Guildhall "bought by" lines)
  and `CampaignLink.unfollow_names` for BF28's five are BF33.

### BUG-084 The forecast's counter note can describe a counter that can't happen

- **Found** by CR3 (December 1, 2026, on `combat_rework`; the code is the same on dev):
  `ForecastViewModel.CounterRolls` forces the attacker's hits to miss to preview the counter, even
  when the attacker's Hit is 100, so the "If X misses, Y counters" note can describe a counter that
  can't happen. CR3 avoids it only for counters Off-balance cancels for certain.
- **Expected:** the note shows only when the attacker can miss (Hit below 100), or says the counter
  can't happen.
- **Fix:** a Lane A step on dev; the fix reaches `combat_rework` at the next dev merge. S3.
- **Fixed** in BF32 (December 2, 2026): `CounterRolls` forces a miss only on a strike that can miss;
  certain hits land, and no note shows when they defeat the target (P07 question 68).
  Regression: `tests/ui/battle/forecast/forecast_cases.gd`.

### BUG-085 A resume lobby never lists missing players

- **Found** by BF31 (December 1, 2026): since UL25 (`28926ba0`), the loop in
  `ui/screens/lobby_screen.gd` that draws a "<name> · missing" row for each campaign player not yet
  rejoined sits after `_can_focus_own_pick()`'s `return`, so it never runs. The status line still
  says the lobby is waiting.
- **Expected:** one row per campaign player not yet joined, named as the run names them.
- **Fix:** BF33 (Lane E, P11 question 218); S3.
- **Fixed** in BF33 (December 2, 2026): `_rebuild_member_list` lists a missing line per campaign
  player not admitted, named by seat; a joiner's row replaces it (P11 questions 218 and 222).
  Regression: `tests/ui/menus/lobby_missing_cases.gd`.

### BUG-086 Two capture groups fail on combat_rework

- **Found** by CR7's capture run (December 1, 2026), on `combat_rework` at ad853df7 and after: group
  490_coop_map's seat 1 is refused at "skip starting heirloom" ("mercenary_contract can still be
  taken"), then the group calls `get_army_button` on the starting heirloom screen
  (`SCRIPT ERROR`); group 496_playtest_ui_fixes fails "no seed's starting offer has keywords on
  its first and middle cards". Every size's capture verdict reads FAIL; the layout scan is clean.
- **Likely cause:** CR2 removed Tactician's Manual (the pool is 6), so each seed's starting offer
  changed and the groups' seeds and staging no longer fit. Not checked on dev.
- **Fix:** re-pick the two groups' seeds and staging on the branch; with the rework's join to dev,
  after the playtest (user, December 1, 2026). S3. On dev since the join (December 2, 2026);
  queued in Lane G.
- **Fixed** by BF39 (December 7, 2026): only War Chest's text among the 6 starting heirlooms has a
  keyword, so no seed puts keywords on both the first and middle cards. 496 now takes each tag shot
  from its own seed (51A87, War Chest first; 51A86, War Chest in the middle). 490 passes with no
  change since UR10 mended the co-op starting offer.

### BUG-087 An abandoned route load that fails is never collected

- **Found** by BF34 (December 2, 2026) reading Godot 4.7.1's source, not seen in a run:
  `_collect_abandoned()` collected only LOADED loads and dropped FAILED ones from its list without
  calling `load_threaded_get`, so the loader kept the failed task registered and a later plain
  load of that path joined the failure.
- **Fixed** in BF34 (BUG-082's step): abandoned FAILED loads are collected too. S4.

### BUG-088 The map's node-inspect handler reads a run that may be gone

- **Found** by BF32 (December 2, 2026): `campaign_map_screen.gd:513`, `_on_map_view_node_inspected`,
  reads `session.run` without a null check. Ending a run routes away from the map, so play can't
  reach it; capture group 501 did, after group 500 ended the run (it now releases focus first).
- **Expected:** the handler returns when the session has no run.
- **Fix:** folded into DW2 (user, December 2, 2026). S4.
- **Fixed** in DW2 (December 2, 2026): the handler returns when the session or its run is gone.
  Regression: `tests/ui/campaign/node_screen_cases.gd`.

### BUG-089 A co-op client's battle UI shows bare ids for player items

- **Found** by DW1 (December 2, 2026), predating it: on a co-op client, a unit's detail and token
  tooltip show a player item's bare instance id and no icon, defaults included.
  `CampaignSession._relink_battle` loads on a throwaway allocator, and `ClientMirror._build_battle`
  carries no labels into `BattleText`.
- **Expected:** the item's name and icon, as on the host.
- **Worth checking:** a client's own enemy setup mints ids into its allocator, so one could clash with
  a host player item's id. Not observed.
- **Fix:** DW4, `BattleText` falls back to the weapon record's label (P22 question 18). S3.
- **Partly fixed** in DW4 (December 2, 2026): `BattleText` reads a weapon's record label first (P22
  question 19), so every weapon shows its name and icon on a client. The clash is real: a client's
  `_set_up_battle` runs `EnemySetup` on a fresh allocator, so its enemy weapons take `item:2`,
  `item:5`…, the host's early player item ids (the host's Simple Sword read "Simple Axe").
  Equipment and Pouch items have no record and still show the client's label. **Rest:** a Lane E
  step carries the host's item labels to the client mirror (user, December 2, 2026).
- **Fixed** in BF35 (December 2, 2026): `ClientMirror` labels every player unit, item and rune from
  the mirror run and every map's units and weapons from the battle state, after each build and batch,
  over the client's own labels. No wire change. Regression: `tests/net/client_label_cases.gd`.

### BUG-090 A co-op client has no labels for the host's enemies

- **Found** by DW4 (December 2, 2026): a client's labels for the host's enemy units are missing,
  since its own enemy setup minted other ids, so a prefixed enemy's name falls back to its type.
- **Fix:** with BUG-089's Lane E label step. S4.
- **Fixed** in BF35 (December 2, 2026): the client labels enemy units from the battle state, class
  and prefix, as `EnemySetup` does. Regression: `tests/net/client_label_cases.gd`.

### BUG-091 Map loot is labelled by content id

- **Found** by DW4 (December 2, 2026): `CampaignRunState` labels map loot with
  `ids.next_item_id(definition_id)` (`scripts/campaign/campaign_run_state.gd:742`), not its display
  name. Weapons show correctly in battle through their record; a map-loot Equipment or Pouch item
  shows its content id (`iron_cloak`) and no icon.
- **Expected:** the item's display name, as for every other item.
- **Fix:** any small Lane B step. S3.

### BUG-092 A wide tag tooltip on the starting offer's middle card covers the next card

- **Found** by SA1 (December 2, 2026): run seed 0 with the Serjeant, whose Ancestral Weapon offer is
  the Tomahawk, Dark Sword and Spear. The middle card's tag tooltip is 5 columns wide (x 428–748) and
  the next card starts at 732.5, at 1280x720, 1920x1080 and 1280x800. The same placement as BUG-054,
  in `ui/campaign/starting_offer_view`. Three ui/campaign cases fail on it.
- **Expected:** the tooltip column covers no other card, Choice or Back.
- **Fix:** SA1, approved outside its lane (user, December 2, 2026; P23 question 45). S3.
- **Fixed** in SA1 (December 2, 2026): `_space_for_tags()` widens the gap between cards until a
  full-width tag column clears both neighbours (28 px at today's sizes; three cards and Back still fit
  at 1280). Regression: the three `tags:` cases in ui/campaign.

### BUG-093 A level-only per amount shows a permanent modifier row

- **Found** by SA1 (December 2, 2026): `ModifierViewModel._is_conditional` treats any `per` amount
  as board-reading, so an amount that reads only the unit's level (fixed for a battle) would show a
  modifier row all battle and take the unit detail's opening focus. Nothing shows it today: the
  Serjeant's trait is a Before Combat Block grant (P23 question 35).
- **Fix:** UR15, which rebuilds the modifier row (folded December 4, 2026). S4.
- **Fixed** by UR15 (December 6, 2026): `ModifierViewModel._is_conditional` no longer counts a
  "per own level" amount as reading the board; covered in `modifier_row_cases.gd`.

### BUG-094 Some runes are labelled by content id on the host

- **Found** by BF35 (December 2, 2026), by reading: `campaign_run_state.gd:520` (a battle grant),
  `:739` (map loot) and `rune_outcome.gd:79` (an event) mint `next_rune_id(definition_id)`, so the
  host's battle rune picker shows "mend". `guildhall_stock.gd:140` labels a rune by its display name.
- **Expected:** "Mend". The client already shows the display name (BF35, P11 question 225).
- **Fix:** with BUG-091's Lane B step. S3.

### BUG-095 A co-op client's unit detail showed the host's commander sprite

- **Found** by the user (December 2, 2026, two machines on dev before BF35): on the client's combat
  unit detail panel the text was right, but the sprite showed the host's commander and the item
  icons the host's items.
- **Likely:** the item icons are BUG-089's (icons are found by label, and the client's labels
  clashed with the host's ids), fixed by BF35. The sprite isn't explained by labels: the detail
  header takes it from the unit's type (`UnitSpriteTable.sprite_for(view.type_id)`).
- **Next:** re-check in the playtest build (user, December 2, 2026); if it persists, a Lane E step
  reproduces it with a client mirror. S3.

### BUG-096 Capture group 485 can't skip a co-op starting offer

- **Found** by DW3's capture run (December 2, 2026), also on plain dev at 490d6756: the rules refuse
  to skip a co-op starting offer ("veteran_company can still be taken, so the offer can't be
  skipped"), so the group never reaches the map and calls `get_army_button` on the starting
  heirloom screen (`tools/captures/485_coop_screens.gd:101`).
- **Fix:** one Lane G capture-fix step with BUG-086 and BUG-097 (user, December 2, 2026). S4.
  Folded into UR10 (December 7, 2026), which rebuilds the starting heirloom screen and needs 485's
  shots; BUG-086 and BUG-097 stay with the capture-fix step.
- **Fixed** by UR10 (December 7, 2026): group 485 takes a co-op starting offer and runs to its
  end (shots 133 to 150).

### BUG-097 Capture group 499 looks for units the new armies don't hold

- **Found** by DW3's capture run (December 2, 2026), after SA1: 499_worst_case_hud fails "no
  hakkapel or drengr" on `maps/key/gatehouse.tres` and `hall.tres`; SA1's starting armies hold
  neither.
- **Fix:** with BUG-096. S4.
- **Fixed** by UR14 (merged December 4, 2026): the group now shoots the player unit with the
  longest weapon name and another unit that can move, whatever the army holds.

### BUG-098 Capture group 150 names its first shot for the Drengr

- **Found** by SA3 (December 2, 2026): `tools/captures/150_commander_select.gd` names its first shot
  `new_run_commander_drengr`, but since SA1 the default commander is the Serjeant.
- **Fix:** the capture-fix step, with BUG-086, BUG-096 and BUG-097. S4.
- **Fixed** by UR7 (December 6, 2026): the first shot is renamed `new_run_commander_serjeant`. UR7
  also found 150's "equal" shot set Player 2 to the Drengr against the host's Serjeant; it now
  sets the host's pick.

### BUG-099 The darkness shows on an ally's map as if it were your own

- **Found** by the user (December 2, 2026, the two-machine playtest at `ca2f6f0c`): viewing an ally's
  map, the darkness drew on its board as if it were the viewer's own map, where it shouldn't be.
- **Where to look:** `BattleView` draws the layers from the viewed session's board model
  (`_darkness.show_layers(model.darkness)`, `battle_view.gd:361`) and each deepening tile from a
  `DARKNESS_ADVANCED` fact (`_on_world_darkness_advanced`, `:1705`). A darkness fact from the
  viewer's own map playing while the board shows the ally's, or layers not redrawn on the switch,
  would draw it. Not yet reproduced.
- **The viewer was the client** (user, December 4, 2026). So the client's mirror of the ally's
  map is the suspect: its darkness layers, or a darkness fact relayed for another map.
- **Confirmed** (user, December 4, 2026): the darkness display didn't update on switching to the
  ally's map, so the ally's board showed the viewer's own darkness progress. The layers aren't
  redrawn from the viewed map's model on the switch.
- **Fix:** UR21 (co-op battle), which rebuilds the map switching: redraw the darkness layers from
  the viewed session's model on every switch, on the client too. S3.
- **Fixed** by UR21 (December 9, 2026), to confirm live: `DarknessOverlay.show_layers` returned
  early when given no layers, so a dry map viewed after a flooded one kept the old darkness on
  screen while the data was right (which is why tests reading the data missed it). It now always
  redraws; UR21's shots show the switch fixed. Close after a live two-machine check (P24 530).

### BUG-100 The Maps panel's captions read as headings for the row below

- **Found** by the orchestrator in UL22's captures (November 30, 2026); older than UL22: in the co-op
  Maps panel the status captions ("Your units can act", "Viewing") sit under the row they describe,
  so "Viewing" seems to label the next player's map.
- **Fix:** UR21, which rebuilds every scene in `ui/battle/coop/` (user, December 4, 2026). The
  caption belongs on, or beside, its own row. S4.
- **Fixed** by UR21 (December 9, 2026): the Maps panel is a strip of cards, each with its title, a
  state pill, its turn line and its own captions inside it (P24 523).

### BUG-101 A leader map whose pack fields no leader can never be won

- **Found** by the orchestrator in the P24 design review (December 3, 2026); not reproduced.
- **What the code does:** setup places the leader only if the pack's drawn classes include its
  `leader_class_id`; otherwise it records `no_leader` and the slot stays empty, with a diagnostics
  line (`EnemySetup.draw`, `scripts/enemies/enemy_setup.gd:145-148`; `place()`, `:271-274`). Defeat
  the leader and Defeat the boss are won when every enemy that appeared on a leader slot is
  defeated, and never when none did (`Objectives._marked_enemies_defeated`,
  `scripts/map/objectives.gd:157-162`). With no leader placed and no reinforcement onto the slot
  (Bandit Camp and Watch Post have no reinforcement points), the map can't be won; clearing every
  enemy doesn't end it.
- **To check (Lane D, after the playtest; user, December 4, 2026):** whether any pack used on a
  leader map can draw a step without its leader (pack data in `data/`, `tests/enemies/`). If one
  can, the expected behaviour needs a decision before the fix: always field the leader, or fall
  back to Rout. S1 if reachable; Not a bug if no pack can.

### BUG-102 The hint fit cases miss the co-op bar's width

- **Found** by UR4 (December 4, 2026): "Pause, hold End turn" and "Ally maps" overflowed the co-op
  hint bar by 21 px in the captures while `tests/ui/battle/hud/hint_fit_cases.gd` passed: it fits the
  co-op rows at the default 316 px right margin, but beside the CoopBar the bar is narrower. UR4
  shortened the labels.
- **Fix:** UR14, which rebuilds the HUD frame and the hint bar: fit-check the co-op rows at the
  co-op bar's real width, 884 (revision 4's HudScreen2Coop), counting every idle and move action
  (`ui-redesign/open-questions.md` 42; URB2). S4 (a test gap).
- **Fixed** by UR14 (merged December 4, 2026): `hint_fit_cases.gd` reads gameplay's co-op margin
  and fits the co-op rows at 884, in the bar's drop order.

### BUG-103 The battle's pause and options lose their focus outline

- **Found** by UR6 (December 4, 2026): UR6 cleared the out-of-battle theme's focus-box borders
  (fill kept), as P24 planned, because the host's FocusRing draws the outline out of battle. The
  battle's pause menu and its Options use that theme but have no ring yet, so focus shows only the
  fill, and an HSlider or LineEdit shows nothing. Expected: an outline on the focused control.
- **Fix:** UR14 places the focus ring in battle, menus and panels included (`ui/common/pause_menu.*`
  is UR8's file while it runs: place the ring from the battle's side). S3.
- **Fixed** by UR14 (merged December 4, 2026): `gameplay.tscn` holds a gold FocusRing on canvas
  layer 11, above the pause menu's 10, and it runs while paused, so it follows focus through the
  pause menu, Options and their sliders; `battle_focus_cases.gd` covers it. No change to
  `pause_menu.*`.

### BUG-104 Capture group 503 ends the capture run

- **Found** by UR8 (December 4, 2026): 500 ends the campaign, so `campaign()` is null when 503
  runs. 503's `_back_to_map` then hands the map a null session, the map routes to GAMEPLAY, and
  `run()` returns false, which stops the capture run. Nothing after 503 runs, on dev too, so 600
  and 700 (and 700's run-end shot) are never taken. Expected: every group runs.
- **Where:** `tools/captures/503_key_recruit_pick.gd:36-41, 131-134` (SA3's group).
- **Fix:** BF38 (Lane G), with BUG-105: stage 503's own campaign, or run it before 500. S3.
- **Fixed** by BF38 (December 5, 2026): `_home_screen()` returns the map while the throwaway run
  lasts, else the Main Menu, and `_back_home` goes there after each shot; `run()` succeeds on that
  screen. 600's three sheets and 700's `362_run_end` are taken at every size.

### BUG-105 The capture tool flags battle text under 14

- **Found** by UR14 (December 4, 2026): `tools/capture_screens.gd:37` applies `MIN_FONT_SIZE` 14 to
  every screen. The battle's text floor is 12 (`docs/design/ui-style.md:362`; P24's combat tokens),
  and UR14's frame draws battle text at 12 and 13, so every battle shot reports it: about 5,000
  issues per size, which bury any real layout issue. Expected: 12 for controls under the battle
  theme, 14 elsewhere.
- **Fix:** BF38 (Lane G): read the floor from the control's theme (battle or out of battle). S3,
  since every battle UI step's capture verdict now fails on it.
- **Fixed** by BF38 (December 5, 2026): `_font_floor_of` finds the nearest theme on the control or
  a Control or Window ancestor; the battle theme's floor is `BATTLE_MIN_FONT_SIZE` 12, any other
  (or none) `MIN_FONT_SIZE` 14. Issues per size fell from about 5,000 to 18 (BUG-106's song
  markers). The check reads the theme's `font_size`, not a Label's `LabelSettings` (BF38's
  follow-up, queued in Lane G [after P24]).

### BUG-106 Song markers over top-row enemies leave the window

- **Found** by UR14 (December 4, 2026): the map area now starts at y 8 (it started at 72 under the
  old top strip), so `IntentDisplay`'s SongMarkers over enemies on the map's top row draw above
  the window at 1280x720 and 1920x1080: 18 issues per size (the warcaller_song, keg_tier and
  sapper shots). Expected: the marks stay on screen. UR15 (December 6, 2026) adds 5 more per size
  in its `499_zzzzzz_map_tokens` Crossroads and Bandit Camp shots (23 per size).
- **Fix:** UR16 (intents): frame the view so the top row's marks fit, or clamp the marks. S4.
- **Fixed** by UR16 (December 7, 2026): `IntentIcon.place` clamps the chip and its song dot inside
  the map area; 0 SongMarker issues at 1280x720, 1920x1080 and 1280x800.

### BUG-107 A leaving lobby tries to move focus

- **Found** by UR7 (December 6, 2026): going from the lobby to the Main Menu logs "This control
  can't grab focus" from `lobby_screen.gd`'s `_keep_focus`. A deferred call from the lobby's last
  `_refresh` runs after `ScreenSlot._retire` turned the screen's focus off. Harmless; it predates
  UR7.
- **Fix:** return early from `_keep_focus` while `focus_behavior_recursive` is DISABLED. [after
  P24], or any step that touches `lobby_screen.gd`. S4.

### BUG-108 A battle theme style defined twice

- **Found** by URB3 (December 7, 2026): `battle_theme.tres` declares `[sub_resource type="StyleBoxFlat"
  id="StyleBoxFlat_ur14pe"]` at `:983` and again at `:1101`. `TrackPhaseEnemy/styles/panel` (`:2067`)
  and `TrackParEdge/styles/panel` (`:2115`) both reference it, so one of them draws the other's
  style. Confirmed on dev at 7ac4025c.
- **Fix:** give each its own id and check both styles against the boards. [UR14b], which reworks
  the turn track. S3.
- **Fixed** by UR14b (December 7, 2026): each `StyleBoxFlat` in `battle_theme.tres` has its own id;
  the enemy phase chip was checked after the track cells went.

### BUG-109 A focus ring drawn off any control in the profile marks shot

- **Found** by UR14b (December 7, 2026): in capture `40_battle_profile_marks` a gold focus ring draws
  at about (955, 260)–(1260, 293), over no control. It shows the same in capture run mibvQI, before
  UR14b, so UR14b didn't cause it.
- **Fix:** find which control the ring follows in that shot and why its rect is stale. Any Lane A
  step that touches the focus ring in battle. S3.
- **Seen again** by BF39 (December 7, 2026): in 496's battle shots (`220_intent_hover_regroup`,
  1280x720) a gold ring draws at about (1005, 45)–(1068, 80), across the Runes panel's edge and on
  no control; 498's shots of the same staged battle don't show it. Folded into UR20.
- **Cause** (UR20, December 8, 2026): `FocusRing` keeps drawing after the control it outlines is
  freed while focused. `_process` hides the ring only while `_target != null`, and a freed object
  compares equal to null in Godot 4, so `_lose_target()` never runs. In both sightings no control
  had focus and the ring's target was a freed object.
- **Fix:** `is_instance_valid(_target)` in `FocusRing._process`. Lane B's focus-ring step, with P24 345.
- **Fixed** by UR6e (December 8, 2026): the ring hides and `get_target()` returns null once its
  target is freed, mid-glide too; the new cases fail on the old ring. Both shots checked by hand.

### BUG-110 The phase banner covers the top row in 496's intent hover shots

- **Found** by BF39 (December 7, 2026): in `496_playtest_ui_fixes`, the `intent_hover_*` shots (220
  to 230) still show the phase banner, which covers part of the line from a top-row chip.
- **Fix:** hide the banner after Start, as 498 and 499_sapper_and_sticks do since BF39. UR23. S4.

### BUG-111 Capture 459 mints Pouch item ids from the definition id

- **Found** by UR17 (December 8, 2026): `tools/captures/459_event_hand_over.gd`'s `_give_pouch` mints
  each item's id from its definition id. The battle and screens it stages read the lower-case id
  ("potion") and find no art; the game mints ids from the display name. UR17's own group minted its
  potion the game's way.
- **Fix:** mint the ids as the game does. UR23 (Lane C's capture group). S4.

### BUG-112 The Potion's text repeats its name

- **Found** by UR17 (December 8, 2026): the Pouch's Use panel shows "Potion: Heal the target for 8 HP.
  Potion: (once per combat). (1 left)". The text comes from `ItemSlotViewModel.tip_body`.
- **Fix:** the wording pass. S4.

### BUG-113 The panel host's scroll ignores the mouse wheel

- **Found** by UR18 (December 8, 2026): `ui/battle/menus/panel_host.tscn`'s `%Scroll` has
  `mouse_filter = 2`, and the panels stop the wheel. A mouse user can't wheel-scroll a forecast
  breakdown taller than the column (at 720p); the pad still reaches every step through focus.
- **Fix:** let the wheel reach the scroll. UR21. S3.
- **Fixed** by UR21 (December 9, 2026): the wheel over a panel taller than its area scrolls it, an
  eighth of the area per notch (P24 532).

### BUG-114 The battle panel shifts 8 px left when the host's scrollbar shows

- **Found** by UR18 (December 8, 2026): `panel_host.tscn`'s `%Scroll` is 330 wide. A panel at its
  330 minimum plus a vertical bar widens it leftward, so the breakdown at 720p touches the map's
  edge.
- **Fix:** keep room for the bar inside the column. UR21. S4.
- **Fixed** by UR21 (December 9, 2026): the bar's room is reserved and taken from the screen margin,
  so panels stay 330 wide (P24 532).

### BUG-115 The battle view snaps when the forecast docks

- **Found** by the user (December 9, 2026): initiating combat snaps the view, because the combat
  preview (the docked forecast) is wider than the basic map view's right column.
- **Cause:** UR18's docking (P24 132, 479). `BattleHud.set_docked`
  (`ui/battle/hud/battle_hud.gd:224`) sets `_map_area.offset_right` to `docked_map_right` (-346)
  and hides the 250 right column for the panel host's 330 column in one frame, with no `Motion`;
  undocking snaps back the same way.
- **Fix:** ease the dock and undock through `Motion` (the map's edge and the two columns together,
  motion.md's Panel token and Move ease; a fade under reduced, at once under instant), or keep the
  map's width fixed across the dock. Which one is a row for the fixing step; easing keeps P24
  132's 698. UR21. S3.
- **Fixed** by UR21 (December 9, 2026): `set_docked` eases the map's edge, the right column and the
  panel column together over Panel with the Move ease; under reduced motion the edge moves at once
  and only the fades play, under instant everything happens at once; undocking fades the right
  column back in. Eased, not a fixed map width (P24 531).

### BUG-116 A teammate's map reads "Turn 0 · none phase" before it starts

- **Found** by UR21 (December 9, 2026): in capture 465 (`coop_bar_teammate_aid`), viewing a
  teammate's map that hasn't started, the turn bar reads "Turn 0 · none phase". It should show the
  preparing state's line. The turn bar is UR14b's code.
- **Fix:** a Lane A co-op follow-up step, with P24 533 and 534. S4.
- **Fixed** by UR26 (December 9, 2026): the cause was general. The turn bar asked whether the
  viewer's own seat was swapping on that map, not whether the map had started; any map before
  turn 1 now reads "Opening swap" (P24 562). Shot 465 shows it on Player 2's unstarted map.

### BUG-117 The log reads "Victory on turn 0"

- **Found** by UR21 (December 9, 2026): in the staged shots 472 to 474, the log reads "Victory on
  turn 0" for a map ended before its first turn. It may be the staging only: the shot ends the map
  before a turn is played.
- **Fix:** first check whether a real map can end on turn 0 (a map won during placement or by a
  send); if not, close it as staging. The Lane A co-op follow-up step. S4.
- **Closed as staging** by UR26 (December 9, 2026): the win check doesn't run before turn 1, so a
  real map can't end on turn 0. The capture's staged end now records the map's turn; shot 472's
  log reads "Victory on turn 1". The same staging elsewhere is BUG-119.

### BUG-118 An option choice keeps two segments lit

- **Found** by UR25 (December 9, 2026): `OptionChoice.choose()` (`ui/battle/options/option_choice.gd`)
  set the new segment pressed without a signal and never released the others, so the button group
  kept the old one lit too. In UR20's General page: click Fast, press Back, reopen, and two playback
  segments show chosen; with Key mapping's two tabs, Q / E left both tabs looking chosen.
- **Fixed** by UR25 (December 9, 2026): `choose()` releases the other segments. S4.

### BUG-119 More staged map ends record no turn

- **Found** by UR26 (December 9, 2026): captures `400_victory`, `492_coop_battle_screen` and
  `499_coop_seat_colours`, and the `_win` helper in `tests/ui/battle/coop/coop_frame_cases.gd`,
  end a map without recording its turn, the staging behind BUG-117. Their logs can read "Victory
  on turn 0", which no real map shows.
- **Fix:** record the map's turn when staging the end, as UR26 did in
  `499_zzzzzzzzzz_coop_battle.gd`. UR23 for the captures; the test helper with it, or the next
  step touching `coop_frame_cases.gd`. S4.
- **Fixed** by UR27 (December 9, 2026): the three captures and the test helper record the map's
  turn when they stage its end, so their logs read the turn it ended on.

### BUG-120 "Waiting for the other maps" while a landed unit can act

- **Found** by UR26 (December 9, 2026): in capture 475 (`coop_arrival_banner`), Player 3's map
  shows "Waiting for the other maps" while the host's newly landed unit can still act there.
  Possibly misleading: the viewer has a unit to move on that map.
- **Fix:** check which seats the line considers; it should not read as waiting while the viewer
  has a unit that can act on the viewed map. The proposed Lane A sweep step, or after P24. S4.
- **Fixed** by UR27 (December 9, 2026): `CoopBattle` shows the wait only once the seat's own map
  has ended and the seat has no part left on the map viewed (`CoopViewModel.can_act_on`: a unit
  there that can act, or its End Turn there still owed), P24 581. Case in
  `tests/ui/battle/coop/coop_screen_cases.gd`.

### BUG-121 Greyed action wedges don't read as greyed

- **Found** in the user's playtest (December 10, 2026): playtest note 12 ("Radial menu needs inactive state for buttons that cannot be used"). Item stays active while the Pouch holds anything, usable now or not (P24 433, answered).
- **What:** A refused wedge keeps the active fill and an undimmed key chip, with a dashed muted outline on every greyed wedge (`action_wedge.gd:104-108, 151-152, 211-213`); CActionMenu6Greyed draws resting greyed wedges and their chips at 45% opacity, the dashed outline only on the pointed one. Also: in the second move `refusals_at` returns nothing, so those wedges grey with no reason (`turn_input_model.gd:520-521`).
- **Fix:** draw greyed wedges as the board does; give the second move's greyed wedges their reason. UR30. S3.

### BUG-122 An enemy's unit detail says "Enemy" twice

- **Found** in the user's playtest (December 10, 2026): playtest note 13.
- **What:** The header's Enemy chip, then the summary line "Brigand Captain · Enemy · Lv 3" (`unit_detail_header.gd:145, 205-216`); CUnitDetail6Enemy has the chip only.
- **Fix:** drop the side from `_summary_of` for enemies. UR30. S4.

### BUG-123 The objective panel misses the HUD frame style

- **Found** in the user's playtest (December 10, 2026): playtest note 31 ("looks like that pass missed").
- **What:** `objective_panel.tscn`'s root PanelContainer has no `theme_type_variation`, so it draws the default panel, and its heading is `HudNote`; the other HUD panels use `HudFramePanel` with a `HudHeading` (boards CObjectives, Objective, HudScreen2).
- **Fix:** the HUD frame and heading types, as the boards draw. UR30. S3.

### BUG-124 Enemy moves start under the phase banner

- **Found** in the user's playtest (December 10, 2026): playtest note 44.
- **What:** `BattleView._on_flow_phase_started` (`battle_view.gd:1526-1531`) sets no hold, so the first enemy move plays under the 1.4 s banner (`phase_banner.gd:101-110`).
- **Fix:** hold the enemy Phase Start's fact for the banner's time (reduced motion and instant keep their own times). UR28. S3.

### BUG-125 Map search loot is never shown, and a full convoy loses it silently

- **Found** in the user's playtest (December 10, 2026): playtest notes 8 and 21 ("Houses do nothing"). The rules match game-vision.md (a house: 15-25 gold or a consumable; a rack: a weapon); only the feedback is missing.
- **What:** A searched house or weapon rack gives its loot only after the battle (`campaign_session.gd:1032-1035` → `campaign_run_state.gd:712-760`) and no screen names it; the log says only "searches House" (`event_log_writer.gd:482-491`). With a full convoy the item is dropped with a `push_warning` only. The house draws a "?" placeholder (`map_object_mark.gd:45-47`).
- **Fix:** with RF-089's design: name the loot as it's found and at the combat's end, and never drop an item without asking (the convoy-full scrap ask). S2.

### BUG-126 The detail-level setting reaches only unit detail

- **Found** in the user's playtest (December 10, 2026): the playtest triage (note 2).
- **What:** P24 209 has the Pouch and the forecast read "Item and trait details" too; only unit detail does, and `settings_data.gd:183` still says nothing reads it.
- **Fix:** the Pouch and forecast read the setting, with RF-086's Short rule; the stale comment fixed. S4.

### BUG-127 Keyword columns open on their own as screens load (to confirm)

- **Found** in the user's playtest (December 10, 2026): playtest note 43. Not yet confirmed in code.
- **What:** Many screens show their keyword details as they open and block other panels for mouse and keyboard; likely `EffectText`'s focus column opening on a screen's first `grab_focus`.
- **Fix:** confirm the cause; no column opens on a screen's opening focus, only on a later move or the info key. S3.

### BUG-128 The Camp's HP bar is a different colour (to confirm)

- **Found** in the user's playtest (December 10, 2026): playtest note 42. Not yet confirmed in code.
- **What:** The HP bar on the Camp screen isn't the battle's colour.
- **Fix:** use the shared HpBar's colours. S4.

### BUG-129 Swords showing Smash (to confirm)

- **Found** in the user's playtest (December 10, 2026): playtest note 47 ("This needs my look over").
- **What:** The user saw "random swords got Smash". The data matches `weapons.md` (only the Zweihander and Dark Sword are Smash; the triage checked every weapon); not yet checked: prefixes that change a profile, and how each screen shows it.
- **Fix:** the user names a sword and where it showed Smash; then check its prefix and the screen. S3.
- **Checked** (December 10, 2026; the user named the Dark Sword): neither the data nor the display is broken. `dark_sword.tres` has `profile = 2` (Power, shown as Smash), as `docs/design/weapons.md:208` sets it (the Zweihander too). If the Dark Sword shouldn't be Power, that's a change to weapons.md's table: the user's call.
- **Folded** (user, December 10, 2026) into RF-103's weapon audit (WA1), which checks every weapon's profile with its other stats.

### BUG-130 Event keywords not coloured or missing (to confirm)

- **Found** in the user's playtest (December 10, 2026): playtest note 27. Not yet confirmed in code.
- **What:** Event texts show keywords without their colour or tooltip.
- **Fix:** event texts through `EffectText`'s keyword markup. S3.

### BUG-131 The army gear capture presses Treasure's Open once

- **Found** in UR33's capture run (December 10, 2026), at 1280x720, 1920x1080 and 1280x800.
- **What:** `bandit-bash/tools/captures/499_zzzzzzzzzz_army_gear.gd`'s `_treasure_preview` expects one Open press to reach the placement panel. Since UR31 (RF-097) the chest stays shut until a press reveals it, so the first press only opens the chest and the group FAILs at line 173 ("Open on the weapon didn't ask where it goes").
- **Fix:** press Open twice (reveal, then take), then check the placement panel. Lane B's file. S3.
