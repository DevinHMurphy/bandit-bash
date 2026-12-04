# Open questions

Settle these with the developer before building on them. A guess here becomes a bug later.

## Conflicts with the current style guide

1. **Combat font.** The battle boards use **Fira Sans**; `ui-style.md` uses Source Sans 3
   everywhere. Add Fira Sans (SIL OFL) for battle, or rebuild the combat boards in Source Sans 3?
2. **Combat text size.** Battle labels go down to 11–12 units; the style guide sets 14 as the
   minimum. Keep the smaller battle labels (the HUD needs the room), or raise them to 14 and
   accept tighter panels?

## Placeholders on the boards

3. **Unit detail with bonuses** (CUnitDetailBonus): the "Mighty (+1)" prefix, the Thief's stats
   and the gear bonuses are example values.
4. **Pouch** (CPouchSwap, CPouchUse): the Ash Spear's stats, its "Power" profile and Heartbeet's
   "Restores 10 HP" are example values. In the current build, Brawn Prawn's text heals "the
   target", which suggests items can be used on others.
5. **Event art**, commander portraits and unit sprites are art from the current build (placeholder).
6. **Heirloom counter** (CHeirloomsKey): "10 attacks this run · fires again on the 20th" assumes
   War Ledger counts attacks across the whole run.

## Rules the design needs

7. **Pouch:** does swapping a weapon or using an item end the unit's action, or can it still
   attack afterwards? Can an item target an adjacent ally? If it can, add a target pick like the
   attack forecast.
8. **Radial menu:** Cancel (down) does the same as B. Keep it in the ring for mouse players, or
   leave the slot empty? Use (top-right) is greyed when nothing usable is adjacent; confirm Use
   covers every map object (lever, chest, shelves, brazier, keg, passage).
9. **LT for ally maps:** does pressing LT while a unit is selected cancel the selection, or keep it?
10. **Enemy intent markers marked "Proposed"** on CIntentIcons are not in the game yet. Add them?
    - a skull for "could defeat"
    - a double chevron for a Sapper's two actions
    - a moon when the Darkness has the enemy chasing
11. **Not shown yet, per the intent code notes:** an enemy's own friendly fire and the reason it
    chose its plan. Design them, or leave them out?
12. **Enemies ignore defend tiles** and don't contest seize tiles, so Defend may be too easy.
    That's an AI decision, not a UI one, and it needs the developer's call first.

## Not designed yet

13. Standalone "Pick a unit" and "Pick a weapon" pickers (the event and reward boards show them
    inside their screens only).
14. CCoopView still shows units in the host's blue. It should use the viewed player's seat colour.
15. Block on the Camp and Victory HP bars.
16. Survive and Defend early finish: the speed bonus isn't shown anywhere in the HUD or on the
    victory screen yet.
