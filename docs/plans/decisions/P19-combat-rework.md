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
| 15 | CR1: `triangle_change.gd` was to be deleted, but Tactician's Manual's `.tres` (content, CR2's) loads it, so deleting it breaks the content load | Delete it and change the manual's data now / keep it inert (always 0) until CR2 retires the manual, then delete it | Keep it inert until CR2 | Open: built as recommended (CR1, `TOD-001` in the file) |
| 16 | CR1 (D10, E2): Block granted in the Before Combat window | Becomes armor for the exchange's two units, refused for any other unit / refused for everyone | Armor for the two units, refused for others: today's shields and Shield Up keep working as armor until CR2 moves them to "+armor" | Open: built as recommended (CR1) |
| 17 | CR1: Pure damage and "+armor" effects | Pure meets no armor at all / Pure meets "+armor" effects but no stat or tile bonus | No armor at all, as Pure skips Mitigation | Open: built as recommended (CR1) |
| 18 | CR1: a landed hit whose damage is 0 after stage 5 (a ×0 multiplier, a big Mitigation effect) | Slip and extra-loss effects still apply / they don't | They apply: the hit landed and didn't reach HP | Open: built as recommended (CR1) |
| 19 | CR1: what Steadfast's "per exchange" spans | Every Stance loss to the unit from Before Combat through After Combat's reactions (the Hexer's Curse included) / only the hits' own losses | Every loss from Before Combat through After Combat: a Steadfast target of the Curse loses only the hit's 1 | Open: built as recommended (CR1) |
| 20 | CR1: Smash's extra Block spend on the wire (Block loses 2 per point absorbed) | A `BLOCK_LOST` naming the attacker, `DAMAGE_TAKEN` keeping Block absorbed / `DAMAGE_TAKEN`'s `block_amount` as the Block lost | `BLOCK_LOST` naming the attacker; `CombatFact`'s `BLOCK_LOST` doc ("outside damage") to say so | Open: built as recommended (CR1) |
| 21 | CR1: a turn's attacks when an effect lowers AtkX below 1 | At least 1, the floor Parry's formula had / 0 attacks | At least 1 | Open: built as recommended (CR1) |
| 22 | CR1: a breakable map object as defender | Armor from its own DEF/RES, no tile bonus, as its mitigation was / no armor | Its own DEF/RES as armor | Open: built as recommended (CR1) |
