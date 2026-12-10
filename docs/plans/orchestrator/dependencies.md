# Orchestrator: dependencies and gates

What each plan and step needs before it can start. Part of the [orchestrator](../game-orchestrator.md). Check a step's row in Gates before sending its prompt.

## Dependency graph

Two views, both updated with every status change: plans (edges follow the registry's *Depends on*
column) and the build steps of the plans in progress. Colors: **green** implemented · **blue** in
progress · **yellow** ready to start (or to draft) · **grey** waiting · **white** post-MVP or not
yet planned.

### Plans

Dotted edges are P13's streams: every plan that rolls draws through them.

```mermaid
flowchart LR
  P00[P00 Save ✅] --> P01[P01 Event bus]
  P00 --> P13[P13 RNG streams]
  P00 --> P10[P10 Net transport]
  P01 --> P02[P02 Combat core]
  P01 --> P03[P03 Content catalog]
  P01 --> P04[P04 Combat map]
  P02 --> P04
  P02 --> P05[P05 Enemies + AI]
  P04 --> P05
  P02 --> P06[P06 Darkness]
  P04 --> P06
  P02 --> P07[P07 Combat UI]
  P04 --> P07
  P05 --> P07
  P01 --> P08[P08 Campaign + run flow]
  P03 --> P08
  P01 --> P09[P09 Events + curses]
  P03 --> P09
  P08 --> P09
  P01 --> P10
  P01 --> P11[P11 Co-op combat]
  P02 --> P11
  P04 --> P11
  P08 --> P11
  P10 --> P11
  P01 --> P12[P12 Stats + war table]
  P08 --> P12
  P13 -.-> P01
  P13 -.-> P02
  P13 -.-> P04
  P13 -.-> P05
  P13 -.-> P06
  P13 -.-> P08
  P13 -.-> P09
  P13 -.-> P11

  classDef done fill:#c8e6c9,stroke:#2e7d32,color:#1b1b1b
  classDef active fill:#bbdefb,stroke:#1565c0,color:#1b1b1b
  classDef ready fill:#fff3c4,stroke:#b8860b,color:#1b1b1b
  classDef waiting fill:#e0e0e0,stroke:#757575,color:#1b1b1b
  class P00,P13 done
  class P01,P02,P03,P04,P05,P06,P07,P08 active
  class P09 active
  class P10 active
  class P11,P12 waiting
```

### Build steps in progress

Docs steps (EB8, CC9, MP9, R7) are left out. An edge from outside a plan's box is a gate in
[Gates](dependencies.md#gates).

```mermaid
flowchart LR
  subgraph P13[P13 RNG streams]
    R1 --> R2 --> R3
    R1 --> R4
    R5[R5 rng sections]
    R6[R6 injection]
  end
  subgraph P01[P01 Event bus]
    EB1 --> EB2 --> EB3 --> EB4
    EB4 --> EB6[EB6 sessions + fix-ups]
    EB6 --> EB7[EB7 serialization, rejoin]
    EB4 --> EB9[EB9 bench]
    EB5[EB5 catalog]
    EB4 --> EBF[exit-crash fix-up]
  end
  subgraph P02[P02 Combat core]
    CC1 --> CC2 --> CC3
    CC3 --> CC4
    CC3 --> CC5
    CC6[CC6 turn loop]
    CC7[CC7 forecast]
    CC8[CC8 save section]
    CC6 --> CC7
  end
  subgraph P04[P04 Combat map]
    MP1 --> MP2 --> MP3
    MP3 --> MP3F[MP3 fix-ups]
    MP3F --> CC6
    MP2 --> MP4[MP4 objectives]
    MP4 --> MP5[MP5 M1 map + check]
    MP2 --> MP6[MP6 map objects]
    MP5 --> MP6
    MP8 --> MP10[MP10 M2 map set] --> MP11[MP11 map authoring toolkit]
    MP10 --> MP12[MP12 reachable maps]
    MP6 --> MP7[MP7 reinforcements]
    MP8[MP8 save sections]
  end
  subgraph P03[P03 Content catalog]
    CT1[CT1 definitions, layout]
    CT2[CT2 instances, loadout] --> CT3[CT3 M1 content]
    CT2 --> CT6[CT6 target shapes] --> CT7[CT7 runes]
    CT3 --> CT13[CT13 unit roster] --> CT13F[CT13F Skirmisher+ Block]
    CT3 --> CT3F[CT3F M1 content fix-up]
    CT3 --> CT4[CT4 weapons, staves]
    CT6 --> CT4
    CT3 --> CT5[CT5 equipment, consumables] --> CT10[CT10 modified prices]
    CT4 --> CT8[CT8 unit prefixes, pools]
    CT5 --> CT8
    CT8 --> CT12[CT12 weapon prefixes]
    CT4 --> CT12
    EV1[P09 EV1 outcomes] --> CT12
    EV1 --> EV1F[P09 EV1F run-operation blocks]
    EV1 --> EV2[P09 EV2 draw and state]
    EV2 --> EV3[P09 EV3 screen]
    EV2 --> EV5[P09 EV5 team choice]
    EV3 --> EV4[P09 EV4 the 13 events]
    RN6[P08 RN6 run start] --> EV1F
    EV1F --> EV1G[P09 EV1G replace pick on the event screen]
    RN6 --> RN7[P08 RN7 Treasure and Camp]
    RN7 --> RN8[P08 RN8 Armory]
    RN7 --> RN9[P08 RN9 Guildhall]
    RN9 --> RN10[P08 RN10 Unknown]
    RN10 --> RN11[P08 RN11 full run] --> RN12[P08 RN12 docs]
    CT2 --> CT9[CT9 heirlooms, curses]
  end
  subgraph P05[P05 Enemies and AI]
    EN1[EN1 enemy data] --> EN2[EN2 setup step 4]
    EN1 --> EN3[EN3 AI core] --> EN4[EN4 intents, danger zone]
    EN5[EN5 M1 enemies]
    EN5 --> EN6[EN6 roster] --> EN7[EN7 elites, bosses] --> EN8[EN8 mini-bosses]
    EN6 --> EN9[EN9 map-object AI]
    EN7 --> EN11[EN11 Powder Baron]
    EN8 --> EN18[EN18 Shieldbearer rework]
    EN9 --> EN11
    EN2 --> EN10[EN10 reinforcement groups]
    EN6 --> EN17[EN17 pack pools] --> EN7
    EN10 --> EN17
  end
  CT8 --> EN7
  EN1 --> EN5
  EN5 --> EN4
  EN2 --> EN4
  CT3 --> EN5
  EN1 --> CT3F
  EN3 --> EN3F[EN3F AI fix-up]
  EN3F --> EN4
  CT1 --> EB5
  EB5 --> CT2
  R3 --> EB4
  EB1 --> CC1
  EB4 --> CC3
  CC3 --> EB9
  CC5 --> MP2
  EB6 --> CC6
  CC6 --- MP4
  EB6 --> R5
  EB4 --> R6
  EB6 --> R6
  EB7 --> CC8
  EB7 --> MP8
  CC8 --> MP8
  MP8 --> CC10[CC10 battle resume]
  subgraph P06[P06 The darkness]
    DK1[DK1 state, flow] --> DK2[DK2 setup, map rule] --> DK3[DK3 darkness step] --> DK4[DK4 damage, readers]
    DK5[DK5 save section]
    DK6[DK6 docs]
  end
  DK4 --> DK5
  MP8 --> DK5
  EN10 --> MP10
  DK2 --> DK6
  EN4 --> EN4F[EN4F intents fix-up]
  subgraph P07[P07 Combat UI]
    UI1[UI1 battle scene, board] --> UI2[UI2 turn input] --> UI2F[UI2F debug panel, fast-forward]
    UI2 --> UI3[UI3 forecast, move preview] --> UI3F[UI3F preview speed]
    UI2 --> UI4[UI4 intents, danger zone]
    UI4 --> UI3F
    UI2 --> UI5[UI5 HUD, M1 build] --> UI5F[UI5F playtest fix-up]
    UI5F --> UI6[UI6 targeting model] --> UI7[UI7 unit display, art]
    UI6 --> UI8[UI8 control hints]
    UI7 --> UI7F[UI7F unit display, round two] --> UI9[UI9 controller]
    UI8 --> UI9
    UI9 --> UI10[UI10 exchange feedback] --> UI11[UI11 rest of M2 UI]
  end
  DK4 --> UI3
  EN4F --> UI4
  CT9 --> UI12[UI12 curse display, trigger wording]
  UI4 --> UI12
  EN9 --> UI12
  UI12 --> UI13[UI13 rune casting]
  UI13 --> UI14[UI14 runes at any time]
  CT7 --> UI13
  subgraph P15[P15 UI lift]
    UL0[UL0 style guide] --> UL1[UL1 shared theme]
    UL1 --> UL1F[UL1F darkness phase on the theme]
    UL1 --> UL3[UL3 HUD, unit detail]
    UL1 --> UL4[UL4 event log]
    UL1 --> UL5[UL5 victory sequence]
    UL1 --> UL7[UL7 campaign, menus]
    UL1 --> UL8[UL8 heirloom bar]
    UL5 --> UL9[UL9 reward cards]
    UL1 --> UL2[UL2 board art] --> UL6[UL6 combat feedback]
  end
  subgraph P16[P16 Audio]
    AU1[AU1 audio foundation] --> AU2[AU2 sound design]
  end
  UI14 --> UL1
  DK4 --> DK7[DK7 darkness phase]
  DK7 --> UL1F
  UL1 --> AU1
  AU1 --> UL6
  AU1 --> UL7
    NT3[P10 NT3 campaign wire] --> NT4[P10 NT4 relay] --> NT5[P10 NT5] --> NT6[P10 NT6 pause and rejoin] --> NT7[P10 NT7 size and ENet] --> NT8[P10 NT8 live matrix]
    CO13 --> NT8
    CO16 --> NT8
    CO1[P11 CO1 every map completed] --> CO2[P11 CO2 sending, aid, v4] --> CO3[P11 CO3 units on a partner's map]
    CO4[P11 CO4 darkness on mirrors]
    CO1 --> CO8[P11 CO8 battle end, rewards]
    CO2 --> CO8
    CO5[P11 CO5 swaps] --> CO8
    CO10[P11 CO10 campaign screens, own seat] --> CO11[P11 CO11 co-op campaign map]
    CO5 --> CO11
    CO6[P11 CO6 route votes] --> CO11
    CO7[P11 CO7 unique claims]
    CO9[P11 CO9 team choices per seat] --> CO12[P11 CO12 event screen]
    CO10 --> CO12
    CO2 --> CO13[P11 CO13 co-op battle screen]
    CO8 --> CO14[P11 CO14 forfeit rules, save] --> CO18[P11 CO18 forfeit on the net] --> CO19[P11 CO19 co-op pause menu]
    NT4 --> CO15[P11 CO15 settings, fast-forward]
    NT5 --> CO16[P11 CO16 clients: campaign, events]
    CO11 --> CO16
    CO12 --> CO16
    NT5 --> CO17[P11 CO17 clients: battles]
    CO13 --> CO17
    NT6 --> CO18
    CO14 --> CO23[P11 CO23 a unit leaving a map in play] --> CO18
    CO14 --> CO22[P11 CO22 resume after a forfeit]
    NT8 --> CO21[P11 CO21 live co-op check]
    CO16 --> CO21
    CO17 --> CO21
    CO19 --> CO21

  classDef done fill:#c8e6c9,stroke:#2e7d32,color:#1b1b1b
  classDef active fill:#bbdefb,stroke:#1565c0,color:#1b1b1b
  classDef ready fill:#fff3c4,stroke:#b8860b,color:#1b1b1b
  classDef waiting fill:#e0e0e0,stroke:#757575,color:#1b1b1b
  class R1,R2,R3,R4,R5,R6,EB1,EB2,EB3,EB4,EB6,EB9,CC1,CC2,CC3,CC4,CC5,CC6,CC7,MP1,MP2,MP3,MP3F,MP4,MP5,MP6,MP7,CT1,CT2,EB5,EB7,EBF,EN1,CT3,EN2,EN3,CC8,CT3F,EN3F,EN4,EN5,MP8,DK1,EN4F,DK2,DK3,UI1,DK4,UI2,UI2F,UI3,UI4,UI3F,UI5,UI5F,CC10,UI6,UI7,UI7F,UI8,UI9,UI10,UI11,DK5,CT6,CT5,EN6,CT13,CT9,CT13F,CT4,EN10,EN9,CT8,UI12,CT7,EN17,MP10,CT10,UI13,EN7,MP12,EN8,UI14,UL0,EN18,DK7,UL1,EN11,UL1F,UL4,UL5,UL3,UL8,AU1,EV1,UL2,UL7,EV2,EV5,UL6,RN6,EV3,RN7 done
  class DK6 done
  class RN8 done
  class RN9 done
  class RN10 done
  class RN11 done
  class RN12 done

  class CT12,MP11,AU2 waiting
  class EV1F done
  class EV4,EV1G done
  class EV6,UL9 done
  class NT3,NT4,NT5,NT6 done
  class CO13 done
  class NT8 ready
  class CO21 waiting
  class CO17 done
  class CO18 done
  class CO19 done
  class CO22 done
  class NT7 done
  class CO9,CO10,CO1,CO6,CO12,CO2,CO7,CO5,CO11,CO4,CO8,CO3,CO14,CO15,CO16 done
  class CO23 done

```

`CC6 --- MP4`: built together; MP4's objective checks run on CC6's `AFTER_STEP` hook.

## Concurrency lanes

Adopted November 19, 2026 (user). Up to **four builds** run at once, **one per lane**, plus any
number of Lane F sessions (docs and plans, no full test run). Every prompt names its lane, the
files it owns, the shared files it may only append to, and what it must not touch.

| Lane | Owns | Steps |
|------|------|-------|
| **A** Battle UI | `ui/battle/**`, `battle_controller.gd`, `battle_screen.gd`, the hint bar, `gameplay.tscn` | UL2, UL6 |
| **B** Campaign and run | `scripts/campaign/`, `campaign_session.gd`, `ui/campaign/` (not `events/`), `SceneRouter` | RN6, UL7, RN7, RN8, RN9, RN10, RN11 |
| **C** Events | `scripts/events/`, `data/events/`, `ui/campaign/events/`, `tests/events/` | EV1–EV6 |
| **D** Engine, AI, content | `scripts/enemies/`, `scripts/effects/`, `data/` content | EN13–EN16, CT12 |
| **E** Network | the net scripts and `SteamNetwork` | P10 |
| **G** Audio and tooling | `scripts/audio/`, `data/audio/`, `tools/`, the runner | AU1, P14 O8 |
| **H** Art | `assets/sprites/`, `assets/icons/`, the art tables (`unit_sprites.tres`, `commander_portraits.tres`, the glyph tables), items' and events' art fields, [art-needs.md](../../design/art-needs.md) rows (December 10, 2026, user) | one art step per batch of art the user hands over |
| **F** Docs and plans | `docs/` only | the M2 docs batch, plans (P10, P11, P12), ideation |

**Shared, append only:** `project.godot` (input actions, autoloads), `save-system.md` rows. Since
O8 (November 19, 2026) no build edits a suite's `run_all.gd`: a new case file declares
`const SUITE`. Since O8b (November 19, 2026) no build edits `capture_screens.gd`: a UI step adds
its own `tools/captures/<number>_<name>.gd` group.

**Process rules:**

- **Records are the orchestrator's.** Build agents don't edit `game-orchestrator.md`,
  `orchestrator/*`, the bug tracker, `rebalance-and-features.md` or `ui-lift.md`; they put proposed
  entries in their report. A prompt that expects a decision row assigns its question number.
- **Agents merge `dev` into their branch** before their final full run and resolve their own
  conflicts; the orchestrator's full run at merge stays the gate.
- **Shared cores (16):** while iterating, agents run only the suites they touch. The final full
  run uses `JOBS=8 SUITE_TIMEOUT=450` while other builds are active.
- **Merges** go one at a time, in the order reports arrive.
- **Art** (Lane H): when the user hands over art, the orchestrator moves its rows in
  [art-needs.md](../../design/art-needs.md) to Delivered and queues an art step; the user's review
  of the step's captures marks them Approved. Code never records art picks; art-needs.md does.

## Gates

Implementation steps that must wait for another plan. A gate opens when its condition is met;
mark it **Open** here.

| Step | Waits for | Why | Status |
|------|-----------|-----|--------|
| P01 EB1 Facts and buses | P01 approved | — | **Open** October 26, 2026; implemented |
| P01 EB2–EB4 Values, blocks, engine | P02 drafted and approved ✅ (October 26, 2026); P01 amended with P02's needs N1–N10 ([combat core plan](../2026-10-26-combat-core.md#what-p02-needs-from-p01-eb2eb4)): exact float values, `EffectContext` fields, inline flags, permissions, expiry boundaries, per-map charges, 2RN and one-roll methods on roll sources, a sandbox hook for `CombatState`. The phase-side gap is settled by P02 step CC1. P01 amended ✅ (October 26, 2026; [Amendments from P02 and P13](../2026-10-23-event-bus-and-effects.md#amendments-from-p02-and-p13), P01 questions 17–18) | Damage stages, stat sheets, forecasts, rolls and AI simulation sit on both sides | **Open** October 26, 2026 (EB2 and EB3 built; EB4 also needed the live-rolls row below, now open) |
| P01 EB5 Catalog and content tests | P03 CT1 merged (the definition classes and the `res://data/` layout; P03 approved October 29, 2026) | The catalog's typed lookups and layout follow the content kinds | **Open** October 29, 2026 (CT1 merged); implemented October 29, 2026 |
| P01 EB4 live rolls (within EB2–EB4) | P13 approved ✅ (October 26, 2026); P13 R1–R3 implemented ✅ (`RngStream` is what `LiveRolls` wraps); P01 amended with P13's needs R-N1 and R-N2 ✅ (October 26, 2026) ([RNG plan](../2026-10-26-rng-streams.md#what-p13-needs-from-other-plans)) | Real resolution and P02's golden-log tests need seeded streams | **Open** October 26, 2026 (R1–R3 built) |
| P01 EB6 Sessions, encounter, bridge | P04 approved ✅ (October 27, 2026; including P13 need R-N5: stable container indices); P08 question 1 (`CampaignSession` owner) answered ✅ (October 27, 2026: `CampaignService`); P13 approved and P01 amended with R-N3 ✅ (the encounter draws the whole setup once; sessions get their own streams) | Sessions carry turns, deployment, commands and the RNG injection point | **Open** October 27, 2026; implemented with fix-ups October 28, 2026 |
| P01 EB7 Serialization, rejoin | EB6; P01 amended with P13 need R-N4 ✅ (run seed, build and live stream states in snapshots and repro dumps) | — | **Open** October 28, 2026 (EB6 implemented); implemented October 30, 2026 |
| P02 implementation (CC2–CC7; CC6 waits on EB6) | P01 EB4 implemented ✅ (October 26, 2026); EB6 implemented ✅ (October 28, 2026), so CC6 may start | Combat rules are effect-engine consumers | **Open** October 26, 2026; CC2–CC5 built October 27, 2026; CC6 built October 28, 2026, so CC7 may start; CC7 built October 29, 2026 |
| P01 EB9 Benchmark | P02 CC3 (a real `CombatState` and exchange to measure) | Sandbox creation cost means little on the fake test state; the numbers decide copy on write and the AI's branch budget | **Open** October 27, 2026 (CC3 built); implemented October 27, 2026 |
| P02 CC8 Save section | P01 EB7 ✅ (October 30, 2026) | `combat_state` capture builds on EB7's capture and restore helpers | **Open** October 30, 2026 |
| P13 R5 `rng` save sections | P08 question 1 ✅; P01 EB6 implemented ✅ (October 28, 2026; `CampaignService` registers them) | The sections belong to the autoload that owns the streams | **Open** October 28, 2026; implemented October 29, 2026 |
| P03 CT1 Definitions and layout | P03 approved ✅ (October 29, 2026) | — | **Open** October 29, 2026; implemented October 29, 2026 |
| P03 CT2 onward | P01 EB5 implemented ✅ (October 29, 2026) | Content is catalog data; the loadout reads the catalog | **Open** October 29, 2026 |
| P05 EN1–EN4 | P05 approved ✅ (October 30, 2026); P02 and P04 implemented for M1 ✅ | The AI plays P02's commands on P04's maps | **Open** October 30, 2026 |
| P05 EN5 M1 enemies | P05 EN1; P03 CT3 (the Simple Axe, Simple Bow and Minor Heal as data) | Enemies carry the player's generic weapons | **Open** October 30, 2026 (CT3 merged) |
| P06 DK1–DK4 | P06 approved ✅ (November 3, 2026); P02 and P04 implemented for M1 ✅ | The darkness plugs into P02's hooks and P04's map | **Open** November 3, 2026 |
| P06 DK5 Save section | P06 DK4 ✅ (November 4, 2026); P04 MP8 ✅ (November 3, 2026); P02 CC10 ✅ (November 5, 2026) | Built on MP8's section pattern | **Open** November 5, 2026; DK5 built ✅ (November 7, 2026) |
| P07 UI1–UI5 | P07 approved ✅ (November 4, 2026); P02, P04 and P05 implemented for M1 ✅; DK4 for UI3's darkness preview | The UI reads the session and issues commands | **Open** November 4, 2026; UI1–UI5F built ✅ (November 5, 2026) |
| P07 UI6–UI11 (M2) | P07 M1 part built ✅ (November 5, 2026); questions 20–26 answered ✅ (November 5, 2026) | Built in order: UI6's target list first, so controller support (UI9) stays small | **Open** November 5, 2026; UI6 built ✅ (November 5, 2026); UI7, UI7F and UI8 built ✅ (November 6, 2026); UI9, UI10 and UI11 built ✅ (November 7, 2026): M2's part done |
| P14 O3 UI layout | P14 O2 done; no open feature branches or worktrees; a clean tree | About 165 files move, so any open branch would conflict | **Open** November 9, 2026; built ✅ (November 9, 2026) |
| P14 O4 Tests | P14 O3 ✅ (November 9, 2026); no open branch touching `tests/` or `tools/run_tests.sh` | Test files move and the runner changes | **Open** November 9, 2026; built ✅ (November 12, 2026) |
| P08 RN1–RN5 Run loop | P08 approved ✅ (November 12, 2026); built in order | Runs on M1's data; RN2 and RN3 change the save format | **Open** November 12, 2026; RN1 built ✅ (November 12, 2026); RN2 built ✅ (November 13, 2026); RN3 built ✅ (November 13, 2026); RN4 built ✅ (November 14, 2026); RN5 built ✅ (November 15, 2026) |
| P08 RN6–RN11 Nodes and full run | RN5 ✅ (November 15, 2026); **RN6 ✅** (merged November 19, 2026: the starting heirloom offer, the seven starting heirlooms, `RunOperations`). **RN7 ✅** (merged November 19, 2026: Treasure, Camp (Feast, cooking, Train, re-gear), the army view (view-and-scrap from the map on `unit_detail`, re-gear at a Camp, "Army n / max"), the key combat's heirloom, co-op gifting at Camps headless; `Screen.TREASURE = 14`, `CAMP = 15`; `CampaignFact.Kind` 25–26; P08 questions 34–42). **RN8 ✅** (merged November 20, 2026: the Armory, its rolled and saved stock in `run_flow.shop_stock`, buying onto a unit with trade-in, the shop keys read, co-op headless; `Screen.ARMORY = 16`; `CampaignFact.Kind` 27–28 and `FLAG_BOUGHT = 1`; `FactCueMap.Shape.BOUGHT = 8`; P08 questions 43–54). **RN9 ✅** (merged November 20, 2026, 7,170 cases: the Guildhall (3 recruits, 2 runes, prefix re-rolls, the hand-over), BUG-014 fixed (runes carried into battles and written back); `Screen.GUILDHALL = 17`; `CampaignFact.Kind` 29–31; `FactCueMap.Shape.GUILDHALL_NODE = 9`; `CampaignSession.Army.rune_slots`, `BattleResult.runes`; P08 questions 55–63). **RN10 ✅** (merged November 20, 2026, 7,215 cases: the Unknown rolled on entry at the vision's rising odds, saved in `run_flow.unknown` and `unknown_odds`; each outcome plays as its real node through `CampaignRunState.node_type()`; `CampaignFact.Kind` 32; the placeholder kept only as the fallback for an event with nothing eligible; P08 questions 64–67). **RN11 issued** November 20, 2026 (Lane B), before NT3 (user). RN7's Train is `RunOperations.upgrade`; RN9 closes `campaign_run_state.gd` TOD-001's recruit grants with `RunOperations.recruit`, and is the first place a raised max army size (Muster Roll, Abundance's +1) can be filled after run start (user noticed Muster Roll has no visible effect, November 19, 2026; RN7's army view shows "Army n / max"); RN7 and RN8 read `SCRAP_PERCENT` and the shop keys on the campaign layer (docs batch: today they're read only in battle); RN10 calls `EventNode.open()` when the Unknown roll is an event and falls back to the placeholder on a rejection (EV2); the M2 content each row of P08's Work Breakdown names (CT4, CT5, CT7, CT8, CT9, CT13, and CT13F ✅ (November 15, 2026) before RN7; RN11 also EN7, EN8, EN11 and P04 MP10, the M2 map set). **RN11 ✅** (merged November 20, 2026, 7,241 cases: a seeded solo run played headless to the Boss and resumed at every stop matches the straight run (`tests/ui/campaign/full_run_cases.gd`); every pool and pack checked over a run; heirloom and curse carriers made at each Begin and dropped at the battle's end (BUG-031); P08 questions 68–70) | Offers need real pools | **Done**; RN12 ✅ (merged November 21, 2026: campaign-run.md, save-system.md's run state, BUG-029; P08 question 71): P08 complete |
| P03 CT14 Vanguard rework | The user's change (November 19, 2026; RF-030) | A new `LevelOf` value source (`subject`, `per_level`); `SandboxState.level_of()`; the Drengr's data | **Done**: merged November 19, 2026 (P03 question 34 answered: the "×" text and the `per_level` name) |
| P05 EN13 Preview: measure | move-preview.md adopted ✅ (November 12, 2026) | Benchmarks and the equality suite only; no behavior change | **Done**: merged November 20, 2026: the bench (debug and release), the profile, the `enemies/preview` equality part (10 seeded boards, 812 tiles), `Intents.is_checking`; P05 question 47. The 50 ms target holds only on M1 turn 1 (hover p95: key board 528 ms, boss board 2,331 ms in debug); attack forecasts are 85–99% of a decision and nothing is reused on 9-enemy boards |
| P05 EN14–EN16 Preview re-architecture | EN13; EN6 ✅ (November 13, 2026; Guard and Skirmisher, which the zones must cover); in order, EN15 and EN16 after EN14 | The cache and zones must cover every behavior; EN15 also stops re-planning the Shieldbearer on every move preview (EN6 report) | **EN19 ✅** (merged November 23, 2026, 8,649 cases: a stale preview is cancelled, `stale_cancelled` counted apart (P05 questions 57–58); the boss board's command-end-to-sweep p95 226 → 91 ms in debug with the refresh still on the main thread; with BUG-041 and BUG-045). **EN14 ✅** (merged November 20, 2026, 7,260 cases): the forecast cache (`EnemyAI.ForecastStore`, `Forecasts`; one store per computation of the intents, previews add up to 2,000; P05 question 48) and a lighter sandbox copy (`StatSheet.copy_for`). Hover p95 in debug: M1 engaged 107 → 46 ms, key 503 → 300 ms, boss 1,860 → 970 ms: the 50 ms target holds on the M1 boards, not on the 9-enemy ones, where the decisions and their floods now cost most. **EN15 ✅** (merged November 21, 2026, 7,472 cases): preview zones (layer 3, `EnemyAI.Footprint`; changed tiles found by comparing facts) and the incremental danger zone (layer 4). Hover p95 in debug: key 384 → 296 ms, boss 1,043 → 956 ms; the zones keep few decisions on engaged boards (3–15% on a first step), so the sweep must carry the hover target. P05 questions 49–51 open. **EN17 ✅** (merged November 23, 2026, 8,127 cases: `PreviewJob.cancel()`; a hover during a sweep cancels the running sweep preview, boss board debug 932 → 543 ms median; P05 questions 56–57 open). **EN16 ✅** (merged November 22, 2026, 7,686 cases: the sweep, a swept hover is a lookup under 0.3 ms; the 50 ms target still missed unswept on 9-enemy boards; BUG-035's debug part; P05 questions 52–55 open) (Lane A: it changes `ui/battle/board/move_preview.gd` and the battle controller); BUG-035 goes with it |
| P09 EV1 Outcomes | P09 approved ✅ (November 12, 2026); P08 RN2 | Outcomes apply to `CampaignRunState` | **Done**: merged November 19, 2026 (13 outcome blocks with the CT12 weapon-prefix block, `EventRequirements`, `EventResolver`; `CampaignFact.Kind` 10–15 appended, P09 question 7) |
| P09 EV1F Recruit, upgrade and max army size blocks | EV1 ✅; P08 RN6 (builds those run operations in `scripts/campaign/`, and the army-size read; P08 question 29). EV1F also adds the saved seat-level value changes for event army-size changes (Company Charter): a list in the `heirlooms` section, version 1 → 2 with a no-op migration (🔴 save) | Both lanes needed the same operations. EV1 left four TOD-001 markers: the three blocks (`event_outcome.gd`), a revive into a full army (`revive_outcome.gd`, needs RN6's replace-a-unit), the per-seat max army size behind the Charter requirement (`event_requirements.gd`), the healing-received percent handed in (`event_context.gd`; EV2 passes 100, so Cursed Blood doesn't halve event heals until the campaign layer reads heirloom values) | **Done**: merged November 20, 2026 (6,893 cases): the recruit, upgrade and max army size blocks; `EventChoice.replaced_id` for a recruit or revive into a full army; event heals read `RunOperations.healing_received_percent` (Cursed Blood halves them); `heirlooms` v2 with `SeatRun.value_changes`, which `max_army_size` reads (so RN9's room check sees event growth); P09 questions 37–42 |
| P09 EV1G Replace pick on the event screen | EV1F ✅; EV3 ✅ | EV1F added `EventChoice.replaced_id` but the screen has no "which unit leaves?" step: a recruit into a full army is refused with its reason, and the fallen chooser greys every unit while the army is full (question 35) | **Done**: merged November 20, 2026: `EventPanel.Step.LEAVING = 8`, reusing `EventChooser`; a revive picks the fallen unit, then the one that leaves; unsaved, like placements; P09 questions 60–62 |
| P09 EV2, EV3, EV5 | EV1 ✅ (November 19, 2026); P08 RN5 ✅; **EV2 ✅** (merged November 19, 2026: the `events` section, CAMPAIGN v1; `EventNode.open()` for RN10, `EventNode.view()` / `open_chooser()` / `choose()` for EV3; `CampaignFact.Kind` 16–18) | EV2 adds the `events` save section; it fills `EventRolls.curse_id` (the tier draw) and the rare heirloom, saves `EventRolls`, and calls `EventResolver.roll` when the event is made (EV1 report) | **Open**: EV5 ✅ (merged November 19, 2026: votes, the weighted TEAM_CHOICE draw, every-seat requirements; `EventNode.vote()`, the view's `is_team_vote`, `votes`, `drawn`, `vote_count`; `CampaignFact.Kind` 19–20). **EV3 ✅** (merged November 19, 2026: the event screen, `Screen.EVENT = 13`, the routing gaps closed; P09 questions 27–36). **EV4 ready** (Lane C): an option's `text` is what its card shows as its outcomes. EV3 also routes an open event to the event screen in `run_screen.gd` (today both go to the placeholder), and takes `ui/campaign/run_screen.gd`'s routing of an Unknown node with a pending surprise combat to the battle screen (EV2 estimate) |
| P09 EV4 Content, EV6 Docs | EV3; P03 CT4, CT5, CT8, CT9 (curse copies must stack), CT13 | The events name real items, prefixes, curses and units | **EV4 ✅** (merged November 20, 2026, 7,038 cases: the 13 events in `data/events/`, `goblet_infusion.tres` (BUG-021), nine Godot_FE backgrounds, `EffectCatalog` skips `data/events/`; P09 questions 43–50). **EV6 ✅** (merged November 20, 2026: events.md's ids and rule readings, save-system.md's events and heirlooms rows, the 450 capture group on real events; P09 questions 63–65). **P09 complete.** |
| P09 EV7 The hand-over at events (RF-033) | CO12 ✅ | Reuses the Guildhall's `HandOverRow` | **Done** (merged November 23, 2026, 8,085 cases: the hand-over step after "which unit leaves?", the event choice's 6th wire field, Mercenary Camp's recruit rolled at event creation (`rolls.prefixes`, `events` still v1), the outcome summary's keyword column on focus, the hint on Team; P09 questions 66–71) |
| P03 CT12 Weapon modifications | P09 EV1 (the outcome blocks); P03 question 33 | Weapons never generate with a prefix; only events and later run sources apply one | Waiting on EV1 |
| P02 CC10 Battle resume | P02 CC8 ✅; P04 MP8 ✅ | Restores the saved sections into a rebuilt battle | **Open** November 3, 2026; built ✅ (November 5, 2026) |
| P04 MP1–MP3, MP6 | P04 approved ✅ (October 27, 2026) | — | **Open** October 27, 2026; MP1–MP3 built October 28, 2026; MP6 built October 29, 2026, so MP7 may start; MP7 built October 29, 2026 |
| P04 MP4 Objectives | P02 CC6 (the `AFTER_STEP` hook) | The checks run on the turn loop's hook; built with CC6 | **Open** October 28, 2026 (EB6 implemented, so CC6 may start); implemented with CC6 October 28, 2026, so MP5 may start |
| P04 MP8 Save sections | P01 EB7, P02 CC8 | `entities` and `combat_map` follow the session snapshot and `combat_state` | **Open** October 31, 2026 (CC8 merged) |
| P10 NT1–NT8 Net transport | P10 approved ✅ (November 19, 2026); in order NT1, then NT2 and NT3 in parallel, then NT4–NT8 | Cross-lane edits per the plan's "Other lanes' files" column (P10 question 12): NT3 touches Lanes B and C, NT5 `battle_controller.gd` (Lane A), NT6 `scene_router.gd` (Lane B); schedule each when those lanes are quiet | **Open**: BF11 ✅ (merged November 23, 2026, 8,636 cases: the pair case's stall limits and failure report, BUG-042; the lobby's ENet status; `tools/run_enet_pair.sh` / `.cmd`, two windows with their own user folders, untried by hand; BUG-044; P10 questions 51–54; BUG-046 found, the pair case pinned to a good seed until it's fixed). NT8 after BUG-046. NT7 ✅ (merged November 23, 2026, 8,505 cases: `_sync` and `_campaign_batch` each send one zstd-packed `PackedByteArray` with a size and an MD5; the largest message measured, a 4-seat boss rejoin `_sync`, is 332 KB unpacked and 11 KB as sent, under Steam's 524,288-byte limit; sends over 523,264 B are refused; the fingerprint now covers RPC arguments; one `NetLog` line per relay message; the debug-only ENet dev transport, `--enet-host=` / `--enet-join=`, with two instances on one machine playing a battle to its end; P10 questions 47–50; BUG-042 found). NT8 after CO13 and CO16 (its matrix rows L5 and L6 need spectating and a client's results), live with the user. NT6 ✅ (merged November 23, 2026, 8,359 cases: a drop keeps the seat and pauses the run, the wait overlay, reconnect every 1.0 s, rejoin from a fresh snapshot, `remove_seat()` after 120 s, admission mid-run for the run's own players, run traffic to seated peers only, clients' own seats, the `ROUTE` notice; P10 questions 39–46). NT5 ✅ (merged November 23, 2026, 8,119 cases: `ClientMirror`, the battle mirror by snapshot, `_request_sync` / `_sync`, gap repair, hash-mismatch resync; the battle screen's co-op placeholder gone, a co-op host plays its own map and saves on any map's phase end; P10 questions 31–38; 39 open; captures not run). NT6 ready; CO13 unblocked. NT4 ✅ (merged November 23, 2026, 8,037 cases: the `NetRelay` autoload, `CampaignService.submit_combat()`, a client's commands sent to the host, `HostFill` rebuilding arrived campaign commands (P10 question 25 (b), standing in for P11 question 4's `complete_on_host`), batches down, settle, notices; P10 questions 25–30; untested live until NT8). NT5 ready. NT1 ✅ (merged November 19, 2026: `NetGate`, `NetContract` (the build fingerprint, about 164 ms at boot), `BUILD_MISMATCH = 3`, `SeatDirectory`, the `tests/net/` suite; P10 questions 15–18). NT2 ✅ (merged November 19, 2026: the loopback harness, `tests/net/harness/net_harness.gd`, plus one ENet case; P10 questions 19–21 answered as recommended). NT3 ✅ (merged November 21, 2026, 7,405 cases: wire forms for all 22 campaign and event commands and `CampaignBatch`, the fingerprint covers their names; P10 questions 22–24). NT4 ready (Lane E): P11 question 4 answered (user, November 21, 2026): its host route calls `complete_on_host(session)` on each decoded campaign command, each command filling its own host-side objects (NT3 found no such path today). P11 question 1 also answered: NT5 binds the battle and campaign map screens to a client's own seat. Before NT3: NT3 gives every campaign and event command a wire form; EV4 is event data and EV1G event UI, neither edits commands); NT4 needs NT3 |
| P11 CO1–CO14 | P11 approved ✅ (user, November 20, 2026); every question answered (1–41 and 50–52, user, November 20–22, 2026); no NT step (CO10 and CO12 rely on P11 questions 2 and 3 (a)) | Lane plan: D CO1 → CO2 → CO3, CO4 any time; B CO10 → CO5 → CO7 → CO8 → CO11 → CO14; C CO9 → CO6 → CO12 (CO6 moved to Lane C, user); A CO13 after CO2 | **Open**: CO9 ✅ (merged November 21, 2026: each seat applies a team option with its own picks; BUG-025; P11 questions 50–52 answered November 22, 2026; the `team_choices` removal goes in CO6); CO1 ✅ (merged November 22, 2026, 7,568 cases: in co-op a fallen commander's map plays on, an empty map freezes at its next player Phase Start, `CombatEncounter.is_frozen()`, `is_run_lost()`, `PhaseRunner.resume()`; questions 53–55 (a); BUG-036 for CO2); CO2 ✅ (merged November 22, 2026, 7,915 cases: `SendUnitsCommand`, `CallForAidCommand`, the battle clock, returns, senders, aid, `combat_state` v4, the any-map phase-end save; BUG-036; BUG-037 and BUG-038 found); CO7 ✅ (merged November 22, 2026: unique heirloom claims, `UniqueClaims`, `HEIRLOOM_OFFER_REPLACED = 34`, the expected-heirloom slot; questions 85–89); CO17 ✅ (merged November 23, 2026, 8,809 cases: `tests/net/coop_battle_cases.gd`, co-op battles with clients acting through their mirrors; `BattleView.mismatches()` compares a token's ProfileMark; `CastRuneCommand`'s and `CombatEncounter.submit()`'s docs say a rune acts on its own map only (questions 136 and 170)). CO19 building (Lane B). CO18 ✅ (merged November 23, 2026, 8,749 cases: a client's `ForfeitCommand` runs `forfeit_seat()` on the host, then `_forfeit_record` sends the leaver its archive record before the seat is marked `REMOVED`; `left_run` on the client; the host's Remove on the wait overlay after 120 s (TOD-001 closed); BUG-047 fixed; `SaveService.archive_forfeit_record()`; questions 160–163). CO19 ready. CO23 ✅ (merged November 23, 2026, 8,689 cases: `UNIT_LEFT = 51` takes a forfeiter's units off teammates' maps in play with their effects and modifiers; `PhaseRunner.after_seat_left()` moves those maps on; a forfeit with a unit on a teammate's map is no longer refused; `is_run_lost()` ignores a forfeited seat's units; BUG-043 fixed with `TURN_ENDED = 52` and `SEAT_STARTED = 53` on every map; BUG-046 closed as the ENet test's driver; CO3's and CO14's markers out; questions 145–149; question 156 open). CO17 and CO18 ready. CO22 ✅ (merged November 23, 2026, 8,633 cases: a mid-battle forfeit or removal sets the seat's entry aside (`CampaignData.departed`, still saved) until the battle ends; a resume sets the combat file's `forfeited` seats aside again, admission refuses the forfeiter, and the battle rebuilds with its maps as saved; an old-shape save still retries; no format change; the stale co-op docs in `scene_router.gd` and `run_screen.gd`; questions 150–152 open, built on the recommendations; BUG-047 found, for CO18). CO13 ✅ (merged November 23, 2026, 8,595 cases: the send panel, call for aid, viewing any map (your own units playable wherever they stand), the frozen and waiting banners, a co-op battle to the combat results screen with "Map lost" for a failed seat, the lost-run banner and `end_battle()`, the visitor's opening move; a co-op host keeps saving at other maps' phase ends after its own map ends (question 71); runes stay on the seat's own map (question 136 open); questions 130–135; BUG-044 and BUG-045 found; captures FAIL only on group 491, BUG-044). CO16 ✅ (merged November 23, 2026, 8,569 cases: 2- and 4-seat harness runs where clients act through their mirrors with equal campaign hashes after every batch; the run capture carries `events` and the open swap proposals; the battle-end message carries its facts; the fingerprint covers the events section's version; BUG-034 fixed; BUG-043 found (mirrors diverge on a shared map), for CO17; questions 140–142 open, built on the recommendations). CO23 building (Lane D). CO14 ✅ (merged November 23, 2026, 8,493 cases: `ForfeitCommand`, `SEAT_FORFEITED = 38`, `forfeit_seat()` for a forfeit and a removal alike, the forfeited map in battle, archive schema 2; BUG-039 (solo lost all map loot) and BUG-040 fixed; questions 115–122, 121 done at merge). CO3 ✅ (merged November 23, 2026, 8,423 cases: timed modifiers travel, the owner's Your Unit heirlooms and curses follow their units, Commander's Standard counts Your Units only, BUG-038; questions 110–113 open, built on the recommendations). CO8 ✅ (merged November 23, 2026, 8,359 cases: per-seat `COMBAT_ENDED`, results once every map has ended, a failed seat's empty results, a visitor's shared XP only from a won map, a lost co-op run ended for every seat; questions 104–108; BUG-039 and BUG-040 found); CO14 ready; CO3 building. CO4 ✅ (merged November 23, 2026, 8,276 cases: `DARKNESS_WAVE_SPREAD = 50`, one per tile a wave enters; mirrors follow reach and entered tiles; `state_hash()` covers them; questions 100–101); CO3 ready. CO11 ✅ (merged November 23, 2026, 8,254 cases: route votes and the draw on the map, the swap panel, swap status, teammates' notes; questions 96–99); CO8 and CO16 ready; M4's network steps spread across idle lanes (user, November 23, 2026): CO16 in Lane C, CO15 in Lane G after NT6, CO17 in Lane D after CO3. CO5 ✅ (merged November 22, 2026, 7,999 cases: `ProposeSwapCommand`, `AnswerSwapCommand`, `WithdrawSwapCommand`, `UnitSwap`, `run_flow` v2, `SWAP_*` 35–37, the visitor in `battle_request()` and its opening-window move; BUG-037; questions 90–95); CO3, CO4, CO8 and CO11 ready; NT4 building; CO13 ready (NT5 merged November 23, 2026); CO10 ✅ (merged November 22, 2026, 7,504 cases: every campaign screen and the victory sequence act for `CampaignService.local_seat()` through `CampaignLink`; `TeamPanel`; a co-op host routes like solo; BUG-032; question 48 answered (a) November 22, 2026); CO4 (D), CO5, CO7 (B), CO6 ✅ (merged November 22, 2026, 7,649 cases: route votes, `RouteVoteCommand`, the weighted `ROUTE_DRAW` draw, `campaign_map` v2, `ROUTE_VOTED = 33`, `route_vote` on the wire; a co-op `ChooseNodeCommand` is refused until CO11; `team_choices` removed; questions 58–63); CO12 ✅ (merged November 22, 2026, 7,726 cases: the event screen for its own seat, teammates' votes and choices, per-seat apply, keyword text; BUG-026; questions 75–77 open); CO13 after CO2 |
| P11 CO15 | P10 NT4 | Seat settings and fast-forward on the network (Lane G, user November 23, 2026) | **CO15 ✅** (merged November 23, 2026: `_seat_settings`, `NoticeKind.FAST_FORWARD = 2`, every player on a shared map must hold; TOD-003 closed; questions 125–129) |
| P11 CO16, CO17 | P10 NT5 | Clients in the harness: campaign and events (CO16), battles (CO17) | Closed |
| P11 CO18, CO19 | P10 NT6 | Forfeit and removal on the network; the co-op pause menu | Closed |
| P11 CO22, CO23 | P11 CO14; P11 questions 115 (b) and 116 (a) (user, November 23, 2026) | Resume a battle after a forfeit (Lane B); a unit leaving a map in play (Lane D), before CO18 | Closed |
| P11 CO21 | P10 NT8; CO16–CO19 | The live co-op check (M4) | Closed |
| P24 UR1, UR2, UR3 (tokens, icons and credits, Motion) | P24 approved ✅ (user, December 3, 2026) | Board-independent foundations; UR2 takes the Lane G credits tidy-up | **Open** December 3, 2026; UR2 and UR3 merged December 3, 2026; UR1 merged December 4, 2026 |
| P24 UR4 bindings, UR5 screen host | UR1 ✅ (UR4, lane order); UR3 ✅ (UR5) | UR5 keeps the router's API and the co-op ready gate; no protocol change | **Open** December 4, 2026; UR5 and UR4 **merged** December 4, 2026 (the screen host, `ui/host/`; the bindings, `open_menu`) |
| P24 UR6–UR13 (out of battle), UR14–UR21 (battle) | The foundations each step names; **its boards revised by Claude Design** and taken in by a Lane F step (the plan's Boards and revisions table) | The review's points must be fixed on the boards first; UR6 bumps the campaign schema (🔴) | UR6–UR8's boards taken in (URB1, revisions 1–3); UR6 **ready** once P24 89 is answered; UR6 merged December 4, 2026 (campaign schema 3); UR7 **ready**; UR8 merged December 4, 2026; UR9 waits on revision 5's group 4. UR14 merged December 4, 2026 (the HUD frame); UR15 merged December 6, 2026. URB3 merged December 7, 2026 (revision 5): UR14b (Lane A) reworks the HUD and tokens to the December 6 frame and waits on P24 190-207; UR16, UR17, UR18 and UR19 depend on UR14b; UR17 and UR19 wait on revision 6's boards; UR9 is ready; UR10 to UR13 and UR18 to UR21 have revision 5's boards. UR6c, UR16, UR10 and UR6d merged December 7, 2026; UR11, UR20, UR12, UR19, UR17, UR15b, UR13, UR6e, UR18 and UR22 merged December 8, 2026 (UR20: settings schema 5); UR21 merged December 9, 2026, the last of UR14–UR21; UR25 (Key mapping, P24 210) merged the same day (settings schema 6); UR26 (the co-op follow-ups) merged the same day; UR27 (the Lane A sweep) and UR6f (New Run's board elements) merged December 10, 2026; URB4 merged December 8, 2026 (revision 6: UR17 and UR19 revised, UR12's WeaponCompare and UR13's reward cards; UR16's redraw waits on revision 6's next update); Claude Design request 6 (groups 12 and 14) sent the same day |
| P24 UR22 motion pass | UR13, UR20 | — | Merged December 8, 2026 |
| P24 UR23 recaptures, UR24 docs | Every step above; the capture-fix step (BUG-086, 096 to 098; done: BF39 merged December 7, 2026); UR24 after UR23 | — | Waiting |

## Unowned and cross-cutting dependencies

Things more than one plan needs that no plan clearly owns yet. Each needs an owner before the first
plan that depends on it is approved.

| Dependency | Needed by | Candidate owner | Status |
|------------|-----------|-----------------|--------|
| `CampaignSession` ownership and lifecycle | P01 EB6, P08, P11, P12 | P08 (question 1): the `CampaignService` autoload, built in P01 EB6 | **Owned** October 27, 2026 |
| RNG streams manager (reserved `rng` save keys in campaign and combat) | P01 EB4/EB6, P02, P04–P06, P08, P09, P11 | **P13** (its own plan; answers P08 question 2) | Owned October 26, 2026, not started |
| Modified-item price and scrap formula (from deltas) | P03, P08, P09 | **P03** (P03 question 8; step CT10) | **Owned** October 29, 2026 |
| Exit crash and leak around the effects engine (found building P03 CT1; fixed October 29, 2026). **Cause:** Godot engine issue godotengine/godot#117975: `GDScriptLanguage::finish()` reads an already-freed script at exit (access violation, exit 139), fixed by PR #117991 in 4.8 only; 4.7.2 still has it (#124935). Blocks reading `EffectDefinition`'s enums and helpers triggered it, not the reference cycle as such (still 16 scripts). **Fix:** P01 amendment F18 moves those into the `EffectTerms` leaf (31 scripts naming `EffectDefinition` → 6): 0 crashes in 50 `--check-only` runs on each of two scripts that crashed 30–45% before, 0/20 content-suite runs, no leak | Every step's verification: a crashing run still exits 139 after a failed check, so verification reads the output for errors, not only the exit code | P01 (question 51): new code names `EffectTerms`; revisit only if a 4.8 upgrade is chosen | **Resolved** October 29, 2026 |
| Per-map battle save format (one battle state per map) | P11 | P11 CO2 (`combat_state` 3 → 4; P11 questions 15 and 40): the battle save already holds every map's units, turn and phase | Owned, not started |
| Forfeit save change (a campaign's player count can shrink) | P10, P11 | P11 CO14 and CO18; the archive bump to schema 2 is ordered with P12's planned bump | Owned, not started |
| Archive record gains run score and ladder level (schema bump and migration) | P12, P20 | P12 (score), P20 (ladder) | Owned, not started |
| Map authoring checks (≥ 8 deployment tiles, ≥ 2 darkness source candidates, ≤ 3 powder kegs) | P04, P06 | P04 (P06 adds its check) | Owned, not started |
| Design-doc updates from P01 (EB8: Campaign triggers, Block gained, inline windows) | P01 | P01 EB8 | Owned (per-map phases already written into the design docs October 24, 2026) |

