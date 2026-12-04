# P24 decisions: The UI redesign

Answered questions of [the UI redesign plan](../2026-12-03-ui-redesign.md). Rows 1 to 12 were
settled by the user before the plan was written (RF-083's scope answers). Open ones stay in the
plan's Open Questions until answered (13 to 35 open).

| # | Question | Options | Recommendation | Answer |
|---|----------|---------|----------------|--------|
| 1 | Army size on the army screens | Build for 8 / build for 4 to 8 | 4 to 8 | **Answered** (user, December 3, 2026): armies hold 4 at the start and up to 8 with enhancements (effects already raise the max army size); every army screen is built for 4 to 8 units. |
| 2 | The Army board carries a default weapon | Default weapons become movable / a default stays unmovable and the board is a design slip | Unmovable | **Answered** (user, December 3, 2026): a default weapon stays unmovable, as the default weapon plan built it. Design slips go back to the designer as a write-up (done: `docs/design/ui-redesign/review-2026-12-03.md`). |
| 3 | The battle font (`open-questions.md` 1) | Fira Sans for battle / Source Sans 3 everywhere | Fira Sans | **Answered** (user, December 3, 2026): Fira Sans for battle (SIL OFL), shipped with its licence. |
| 4 | The battle text floor (`open-questions.md` 2) | 11–12 / 14 everywhere | 12 | **Answered** (user, December 3, 2026): the battle text floor is 12; out of battle stays 14. Labels drawn at 11 go up to 12. |
| 5 | The screen host | A persistent host for out-of-battle screens / scene changes as today | The host | **Answered** (user, December 3, 2026): a persistent screen host for out-of-battle screens, in its own step; co-op route loads and Ready checks unchanged; no protocol change. |
| 6 | Shared motion | A `Motion` autoload / per-screen tweens | The autoload | **Answered** (user, December 3, 2026): a `Motion` autoload. |
| 7 | Reduced motion | An in-game setting / none | The setting | **Answered** (user, December 3, 2026): a reduced-motion setting, raising the settings save version. |
| 8 | UL28 (RF-081's text intent icons) | Build it before the redesign / drop it | Drop | **Answered** (user, December 3, 2026): UL28 dropped; the redesign's SVG intent icons replace the text icons, and RF-081's intent description folds into the intents step. |
| 9 | The redesign's pad bindings | Adopt / keep today's | Adopt | **Answered** (user, December 3, 2026): adopted in principle, with keyboard equivalents in the plan; each clash in the review's section 3 decided in the plan. |
| 10 | How the build is split | One UI track / two | Two | **Answered** (user, December 3, 2026): two UI tracks during the redesign: battle in Lane A, out of battle in Lane C's slot. |
| 11 | `open-questions.md` 7 to 16 | Settle in the plan / in each step | The plan | **Answered** (user, December 3, 2026): settled in the plan. New intent markers and the speed bonus come after the redesign. |
| 12 | Where the hand-off lives and how the plan is made | `docs/design/ui-redesign/`, planned with the user / elsewhere | As listed | **Answered** (user, December 3, 2026): the folder lives at `docs/design/ui-redesign/` (done), and the plan is written with the user in its own session. |
