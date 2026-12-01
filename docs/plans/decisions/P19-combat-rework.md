# P19 decisions: Combat rework

Answered questions of [the combat rework plan](../2026-12-01-combat-rework.md). Open ones stay in
the plan's Open Questions until answered.

| # | Question | Options | Recommendation | Answer |
|---|----------|---------|----------------|--------|
| 1 | Where the rework goes, given the standing order that reworks wait behind the engine list | Now beside BF24/BF25 / now before everything / plan now, build later | Now, beside BF24 and BF25 | **Answered** (user, December 1, 2026): **plan now, build later**: CR1 waits behind the engine list unless the user moves it ahead. **Moved ahead** (user, December 1, 2026): CR1 builds now, beside BF25, BF26 and BF27, since it lives on `combat_rework` and can't disturb `dev`. |
| 2 | E8: do build steps branch off `combat_rework` and merge into it, for a playtest before it joins `dev`? | Yes, the `map_gameplay_rework` pattern / straight on `dev` | Yes | **Answered** (user, December 1, 2026): yes, on `combat_rework`. |
| 3 | E1: how armor is held | An `ARMOR` combat value with a per-exchange tracker, never saved | As listed | **Answered** (user, December 1, 2026): as recommended. |
| 4 | E2: Before Combat Block grants | Content uses "+armor"; the engine converts or refuses Block granted at Before Combat | As listed | **Answered** (user, December 1, 2026): as recommended. |
| 5 | E3: per-weapon `crit_x` and prefix `crit_x_delta` | Keep / derive from the weapon type and remove both with a migration | Remove | **Answered** (user, December 1, 2026): as recommended. |
| 6 | E4: where the `Profile` enum lives once `WeaponTriangle` goes | A small `WeaponProfile` class | As listed | **Answered** (user, December 1, 2026): as recommended. |
| 7 | E5: battles saved before the rework | Resume under the new rules / refuse | Resume | **Answered** (user, December 1, 2026): as recommended. |
| 8 | E6: `CombatValue.Key.PARRY` (3) | Delete / reserve the number forever | Reserve | **Answered** (user, December 1, 2026): as recommended. |
| 9 | E7: the Stance floor | Data with a content test / a rule clamp | Data | **Answered** (user, December 1, 2026): data, and **the floor of 2 is for player units only; enemies may keep 1 Stance**. The content test fails any player unit type below 2 except the Berserker; D7 and the design docs are amended. |
| 10 | Six details settled at the write-up: Smash's half and spend-2; Split armor rounded half up; the Iron Viper's Exposed hits ignore armor and Block; Breaker's Maul loses "extra"; Loaded Die's ×1.5 on daggers; the four strong tiles keep today's DEF/RES as armor | Accept / change | Accept all six | **Answered** (user, December 1, 2026): accept all six. |
