# Plan: Default weapon (RF-080)
**Date:** December 2, 2026
**Status:** Approved December 2, 2026 (user: "approve"). Orchestrator ID **P22**; build after
`combat_rework` joins `dev`. Decisions in [P22-default-weapon.md](decisions/P22-default-weapon.md)

## Problem

Every new unit carries a real Basic item as its weapon, and an empty Weapon slot leaves a unit
unable to attack.

- **Starting units and commanders** get one minted item each: `StartingArmy._add_armed_unit`
  mints the type's `starting_weapon_id` (`scripts/content/starting_army.gd:91`, field at
  `scripts/content/unit_type_definition.gd:57`).
- **Recruits** get one too (`scripts/campaign/recruit_offer.gd:92-98`), so the Guildhall's
  hand-over lists the recruit's own weapon beside the leaving unit's items
  (`scripts/campaign/guildhall.gd:204-213`).
- **They are worth nothing.** Twelve player-usable weapons are Basic (`rarity = 0`): the nine simple
  weapons, Shelter, the Sapper's Wrench and the War Lute (`data/items/weapons/`). Fangs and Stone
  Fists are Basic too but enemy-only. Basic has no price and scraps for 0 (`scripts/content/prices.gd:148`,
  `:161`), and no pool ever draws one (`scripts/content/item_pools.gd:93`).
- **Moving them is most of inventory work.** Every screen that replaces a weapon asks where the
  old one goes: the placement panel's displaced step (convoy or scrap for 0), the Armory's trade-in
  or send-to-convoy (`scripts/campaign/armory.gd:141-166`), both hand-overs, and dismissals, which
  send every item to the convoy and need room for it (`scripts/campaign/run_operations.gd:192-228`).
- **Re-gearing can leave a unit unarmed** (`scripts/campaign/regear.gd:22`), and Loadout skips an
  empty slot (`scripts/content/loadout.gd:214`), so the unit has no weapon in battle and
  `ExchangeResolver.check` refuses its attacks with "no weapon"
  (`scripts/combat/exchange_resolver.gd:111` on `dev`, `:125-127` on `combat_rework`).

## Open Questions

None. Questions 6 to 13 were answered on December 2, 2026, each as recommended. They are rows 6
to 13 of the [decisions file](decisions/P22-default-weapon.md), and their outcomes are in the
Approach.

## Scope

**In scope.** RF-080 as decided (decisions 1 to 5) and the answers to questions 6 to 13:

- The default in battle: Loadout, its id, the swap, saves, mirrors and sends.
- Units, recruits and commanders starting with the slot empty.
- Event modification of a default.
- The Pouch rule.
- A content test for starting weapons.
- The slot display and choices on every screen.
- `PROTOCOL_REVISION`.
- The tests and captures that assume starting Basic items.
- The design doc updates (Lane F).

**Out of scope:**

- Enemies. `EnemySetup._load` mints a real starting weapon item for every enemy
  (`scripts/enemies/enemy_setup.gd:449-456`), and Loadout fills only a player unit's empty slot.
- Converting saves (decision 4).
- A UI for co-op gifting: `GiftItemCommand` has none, and the default never enters a convoy.
- Weapon prefix pricing (P03 question 15).
- New events, and test helpers that mint a starting weapon item themselves. A real Basic item still
  loads as before, so they keep working.

## Design Basis

- **[game-vision.md](../design/game-vision.md), Units: Inventory.** The Weapon slot is "the unit's
  weapon or tool"; there is no stash, and reserve items live in the convoy.
- **game-vision.md, Weapons and equipment:** Basic is "starting gear and recruits' gear only, never
  loot or stock"; weapons are modified only by events.
  - These sections differ on `combat_rework` only in the crit multiplier and profile-rule text, not
    in inventory.
- **[items.md](../design/items.md):**
  - **Scrapping:** pickup, the Armory's trade-in or convoy choice, and convoy scrapping.
  - **Modified items:** a Basic base price of 0. Infuse is 0.5 points, so 10 gold; Upgrade Gear is
    1.25 points, 25 gold; Forge Resonance is 2 points, 40 gold. Scrap is 20% of that.
- **[unit-roster.md](../design/unit-roster.md):**
  - **Upgrades: Stowed weapons and Sidearm:** any unit may stow a weapon, and Sidearm makes the
    swap free.
  - **Recruiting and item transfer:** "one simple weapon for the unit's role", the hand-over, and
    the Starting weapons table.
- **[master-ideation.md](../design/living-labyrinth/master-ideation.md):** Inventory, Army
  Additions & Replacements, Death & Resurrection, Weapon Durability and Convoy. It is silent on a
  default or an unarmed unit.
- **The vision is silent too.** The basis is RF-080 (user, December 2, 2026; decisions 1 to 5).
  The doc changes are DW5's (Lane F).
- **Not a basis:** the "Cleric" in decision 1. There is no Cleric type; the Battle Medic is the
  staff unit, and its default is Shelter.

## Legacy Behavior (ports from Godot_FE only)

`Godot_FE/` was read at the checkout beside the repo (the worktree has none). Its `project.godot`
says 4.7 now; it started on 4.3. Nothing in it is a default or unarmed mode.

| Godot_FE file | Behavior | Keep / Change / Drop | Reason |
|---------------|----------|----------------------|--------|
| `scripts/combat/controllers/combat_exchange.gd:314-323`, `:357-364`; `scripts/Unit/unit.gd:368-414` | An unarmed unit can't attack or counter; its attack, hit and crit are 0 | Change | RF-080: an empty slot holds the default |
| `unit drafting/Unit_Commander Draft/unit_draft_selector.gd:390-428` | Starting units and recruits got one basic item per usable weapon type, and commanders a signature weapon and a potion, all ordinary items | Change | One default per unit, not an item (RF-080); RF-071's one-weapon start kept |
| `resources/definitions/items/weapons/fists/iron_fist.tres:33-39` and the other starter items | Starters were Common, unbreakable, worth 400 and sellable | Drop | Already Basic and worth 0 in bandit-bash; now not items at all |
| `scripts/Unit/inventory.gd:170-182`, `combat_exchange.gd:166-171` | A broken weapon is removed; the unit equips its next real weapon or stays unarmed | Change | Nothing breaks in bandit-bash; uses are per map (question 9) |
| `campaign_map/treasure/treasure.gd:20`, `:111` | A blacklist of starter items by name keeps them out of rewards | Keep (by rarity) | `ItemPools.DRAWN_RARITIES` already excludes Basic |

No tuning values are carried over.

## Approach

### The default in battle (DW1)

1. **Its id** (question 6): `InstanceIdAllocator.default_weapon_id(unit_id)`, a static, derived
   id, `default:<unit id>`.
   - Combat names weapons by item instance id: the records (`CombatState._weapons`),
     `equipped_weapon_id`, a turn command's `weapon_id`, the effect owner, and the battle UI's name
     and icon (from the allocator's label, `ui/battle/battle_text.gd:32-50`).
   - Like `object_id` and `seat_subject_id`, the id is never minted and never parsed. Code finds a
     default's unit by comparing this id for each candidate unit, never by taking the id apart.
   - It is the same on every load, on the resume's scratch load (so `LoadedUnit.relink` matches
     it), on every mirror and after a cross-map send. It can be named before a battle, in event
     choices and the UI.
2. **Its weapon:** `UnitInstance.default_weapon(catalog)` returns the type's starting
   `WeaponDefinition` (null when it names none). The default shows while `weapon_id` is empty.
   - Sidearm doesn't change it (decision 3): `upgrade_weapon_types` adds what the unit can wield,
     not its default.
   - Final names are the build's.
3. **Loadout:** a player unit's empty Weapon slot loads its default.
   - The weapon record takes the default's id; `equipped_weapon_id` names it; its effects (none in
     today's content, kept so by question 11) are owned by that id.
   - It gets a throwaway counter home: there is no instance to write back to.
   - The id is labelled with the weapon's display name, so the battle UI's name and icon lookups
     (`BattleText`) and `CombatSession.describe` work.
   - A slot holding an item that doesn't fit is still reported and left empty: that is bad data,
     not an empty slot (`tests/content/loadout_cases.gd`, `_test_bad_data_reported`).
4. **Combat itself doesn't change.** The default's record lives in `CombatState` by id like any
   other, so these carry it:
   - `capture`/`restore`;
   - the client mirror's snapshot (`scripts/net/client_mirror.gd:346`);
   - spawn records (`CombatSession._capture_spawn`);
   - cross-map sends (`CombatEncounter._take_from`);
   - the forecast's Sidearm cycle;
   - the enemy AI and danger zone, which read records.

   `AutoDeploy.role_of` reads it, so a Mage on its default deploys as ranged. "no weapon" stays
   only for units whose type names none (test-built units, map objects).
5. **The swap** (question 7): a unit on its default with a weapon stowed swaps as today
   (`scripts/combat/weapon_swap.gd`).
   - The default moves to the Pouch for the rest of the battle and can swap back, Sidearm's free
     swap included.
   - A battle never writes slots back to the run (`CampaignSession._collect_unit`). So after it,
     the unit is on its default again, with its weapon still stowed.
   - A unit holding a real weapon can't reach its default in battle: the default only fills an
     empty slot.
6. **Uses** (question 9): no change. Nothing removes a weapon from a slot.
   - Staff uses are per map (`Loadout._item_uses`, combat lane). A spent staff stays in hand
     ("no uses left", `exchange_resolver.gd:130`), and the default doesn't take over; the stowed
     weapon is the way out.
   - Only used-up Pouch consumables leave (`CombatState.follow`, `ITEM_USED`).
   - Every limited-use player weapon is a staff: Everbloom, Everwall, Harm, Minor Heal, Recover,
     Ruin and Sanctuary.
7. **Battles saved before P22** (question 12): a unit unarmed in the snapshot resumes unarmed
   until that battle ends and has its default from the next one. The snapshot is left as saved.
8. **The content test** (question 11), in `tests/content/content_rules.gd`. It fails a player unit
   type whose `starting_weapon_id` is:
   - empty, unknown or not Basic;
   - not of a type in its `weapon_types`;
   - a monster weapon (already checked);
   - a weapon with any effect: the default has no item to keep counters or charges on.

   All 17 player types pass today (the 14 roster types and the 3 commanders), and no Basic weapon
   has an effect.
9. **`PROTOCOL_REVISION` +1:** an empty slot now loads a weapon, and a turn command's `weapon_id`
   may name a default.

### Units start on their defaults (DW2)

1. **Nothing new is minted.** `StartingArmy` and `RecruitOffer.make` no longer mint a weapon:
   units, recruits and commanders start with the slot empty (decision 1).
2. **Every rule that moves items already treats the default's slot as empty**
   (`ItemPlacement.item_in`). What each place does when the slot holds the default:

   | Place | Rule with the default in the slot | Choice the UI drops (DW3) |
   |-------|-----------------------------------|---------------------------|
   | Item pick, Treasure, Ancestral Weapon, event grants (`ItemPlacement`) | Equipping fills the slot; nothing is displaced, so no convoy room is needed | The displaced step (convoy or scrap) |
   | Armory (`Armory.purchase_problem`) | Bought onto the slot; no trade-in, no convoy | Trade-in and send-to-convoy; one "Buy for N gold" |
   | Re-gearing (`Regear`) | A weapon moved in covers the default and nothing goes back; moving it out shows the default; the default can't be picked up | "That slot is empty" becomes the default's note |
   | Guildhall recruits | The recruit joins on its default with no items of its own | The recruit's own hand-over rows; the hand-over step when the leaving unit carries nothing, as the event panel already does (`ui/campaign/events/event_panel.gd:513`) |
   | Starting offer (Ancestral Weapon, Mercenary Contract) | As placement; a leaving unit sends only its items | The displaced step; "Its items go to the convoy" when it carries none |
   | Event hand-overs (`EventHandOver`) | Only items are listed; a weapon handed to the newcomer covers its default | Already skipped when nothing is carried |
   | Dismiss and replace (`RunOperations`) | Nothing to send; no convoy room needed for it | — |
   | Fallen units | Nothing to take | — |
   | Co-op gifts (`GiftItemCommand`), scrapping | The default is never in a convoy | — |
   | Co-op unit swaps (`CampaignRunState._lend`) | The default comes with the unit's type on the host's map | — |
3. **Modifying the default** (decision 2, question 10).
   - The weapon picker lists every weapon item on a living unit or in the convoy
     (`ItemModificationOutcome.chosen_weapon`). It also lists each showing default: "Simple Sword
     (default), on Sellsword".
   - Only a showing default (an empty slot) is offered. A covered one isn't, because its modified
     copy would have to push out the weapon in hand.
   - `EventChoice.weapon_id` may name a showing default by its id.
   - The outcome finds the unit whose default id it is and mints a real `ItemInstance` of that
     starting weapon with `EventContext.ids`, on the host. It puts the item in the Weapon slot,
     then applies the modification.
   - Facts: `GAINED`, `ITEM_EQUIPPED` (naming the unit) and `ITEM_MODIFIED`, as for any item placed
     in a slot. Nothing reacts to `GAINED` today: it is vocabulary only (event-bus.md).
   - Values per items.md: Infuse 10 (scrap 2), Upgrade Gear 25 (scrap 5), Forge Resonance 40
     (scrap 8).
   - `WeaponPrefixOutcome` shares `chosen_weapon`, so it follows; no event uses it yet.
4. **The Pouch rule** (decision 3, question 8): `Regear.fit_problem` refuses every Basic weapon in
   the Pouch, modified copies included.
   - `Loadout` still loads one that an old save already has there (decision 4). Once moved out, it
     can't go back.
   - A Battle Medic that takes a real dagger can't use Shelter any more. It needs a Common or
     better Block staff for that.
5. **`PROTOCOL_REVISION` +1:** an event choice may name a default, and a synced roster's empty slot
   means the default.

### Screens (DW3, DW4)

The default's look (question 13):

- **Campaign screens** (Army view and re-gear rows, Armory, placement, recruit card and Guildhall
  header, event picker): the weapon's icon and name greyed, with a "Default" tag. Focusable, with a
  tooltip, drafted as: "Default weapon: in hand whenever the slot is empty. It can't be moved,
  scrapped or traded."
- **Battle** (token slot tooltip, unit detail weapon row, HUD unit panel): the default is in hand
  and fights at full strength, so it shows at full colour with the "Default" tag.
- **The forecast** shows its name only, with no tag: its column has no room (P19 question 64).
- **The Armory compare** compares against the default's numbers, headed "Simple Sword (default)".
- **No price or scrap line** for a default.

How they're built:

- Each new element gets its own `.tscn`: the "Default" tag, and a default slot entry where a row
  shows one.
- Every surface works by keyboard and controller. A default entry is focusable for its tooltip and
  has no item actions; accept on it says why.
- The surfaces are listed in the steps below, from the UI sweep of `dev` and `combat_rework`.

### Rejected

- **Auto-scrapping 0-cost weapons** (decision 1).
- **A combat-only item minted per battle** (question 6): it moves the run's counter and adds a
  saved label every battle. The resume's scratch load mints a different id, so the relink can't
  match it, and nothing can name the default outside a battle.
- **The unit's own id as the default's** (question 6): the unit's effects and its weapon's would
  share an owner (`EffectEngine.is_dormant`, `CombatSession._holder_of`).
- **A spent staff falling back to the default** (question 9): a new rule for the forecast, the AI
  and the swap.
- **Stowing modified Basic copies, or real Basic items** (question 8): two rules where one by
  rarity does.
- **A covered default in the event picker** (question 10): its modified copy would displace the
  weapon in hand.
- **Adding the default to a battle saved before P22** (question 12): it changes a saved state,
  and the mirrors would have to agree on it.
- **The default as a hidden real item:** it would be an item again, with every save, convoy and
  gift edge case that brings.
- **Filling an empty slot for enemies too:** they always hold a minted weapon, and limiting the
  fill to player units keeps them untouched by construction.

### Order

The build waits for `combat_rework` to join `dev` (decision 5). Every step branches off `dev` after
the join.

```
join ──> DW1 Loadout and combat (D) ──┬──> DW2 run and campaign (B) ──┬──> DW3 campaign screens (A)
                                      └──> DW4 battle marks (A) ───────┘
                                                                DW2 ──> DW5 docs (F)
```

- DW1 goes first. It is harmless on its own: units still carry real Basic items, and only a slot
  emptied by re-gearing gets a default.
- DW2 must follow it, since otherwise new units would fight unarmed.
- DW4 needs only DW1.
- DW3 needs DW2 (the event picker names defaults) and runs after DW4 (one Lane A build at a time).

## Save Impact

No new saved state, and no section version changes.

- **`roster`** (version 1, per player): same shape. An empty `weapon_id` now means "on its default"
  (it meant "unarmed").
  - Old saves keep their Basic items, which work as before (decision 4).
  - A unit an old save left unarmed has its default from its next battle.
  - A Guildhall stock or a starting offer saved mid-node holds recruits with real Basic weapons;
    they join with them.
- **`combat_state`** (version 4): same shape. A battle saved under P22 holds a weapon record whose
  id is `default:<unit id>`; `restore` only checks that each unit's weapon ids have records
  (`combat_state.gd:415`). A battle saved before P22 with an unarmed unit resumes with it unarmed
  (question 12).
- **`instance_ids`:** the default ids' labels join the allocator's labels. Same shape; they are the
  same text on every load.
- **No data file changes**, so the content fingerprint doesn't move.
- **Network:**
  - `PROTOCOL_REVISION` rises by one at DW1's merge and again at DW2's (`dev` is at 7,
    `combat_rework` at 8: take the current value plus one at each merge).
  - Every peer must agree that an empty Weapon slot holds the type's starting weapon, that a
    default's id is `default:<unit id>`, and that a turn command's or an event choice's `weapon_id`
    may name one.
  - No new command, RPC, fact kind or wire shape. Clients mirror battles from the host's snapshots,
    so the default's record reaches them. Their campaign screens derive the default from the
    synced roster and their own content.

## Work Breakdown

Every step branches off `dev` after the join and merges back with a full run.

### DW1: The default in battle (Lane D, Expected Effort medium) 🔴

- **Files:**
  - `scripts/sessions/instance_id_allocator.gd`: `default_weapon_id()`.
  - `scripts/content/unit_instance.gd`: `default_weapon()`; `weapon_id`'s doc.
  - `scripts/content/unit_type_definition.gd`: `starting_weapon_id`'s doc, "the default".
  - `scripts/content/loadout.gd`: the empty slot, the label.
  - `scripts/map/auto_deploy.gd` and `scripts/combat/exchange_resolver.gd`: docs only.
  - `scripts/net/net_contract.gd`: the bump.
  - `tests/content/content_rules.gd`, with a fixture for each failure.
  - A new case file, `tests/content/default_weapon_cases.gd` (with `SUITE`, a group clock and the
    suite's description).
  - `tests/content/loadout_cases.gd`: the Thief, Brute and Hedge Healer loads gain records.
    `_test_bad_data_reported` is unchanged.
- **Tests:**
  - A defaulted unit attacks and counters with its starting weapon's numbers, and the forecast
    equals execution.
  - Sidearm swaps from the default and back, on the host and a mirror.
  - Mid-battle save and resume: the record, the relink (the same id on the scratch load), and a
    legacy Basic item in the slot.
  - A version 4 snapshot with an unarmed unit resumes unarmed.
  - A cross-map send carries the default.
  - Enemy loads are unchanged (ids minted as before).
  - The default's name and icon show on a mirror.
  - The content test's fixtures.
- **Order:** first, after the join.

### DW2: Units start on their defaults (Lane B, Expected Effort high) 🔴

- **Files:**
  - `scripts/content/starting_army.gd` (outside Lane B's folders: the run's side of content).
  - `scripts/campaign/recruit_offer.gd` and `scripts/campaign/regear.gd` (the Pouch rule, docs).
  - `scripts/events/outcomes/item_modification_outcome.gd`; `weapon_prefix_outcome.gd` (docs).
  - Docs only: `scripts/campaign/item_placement.gd`, `armory.gd`, `guildhall.gd`,
    `run_operations.gd`, `starting_offer.gd`, `scripts/events/event_hand_over.gd`.
  - `scripts/net/net_contract.gd`: the bump.
- **Tests:** about 60 cases assume starting Basic items (the test sweep's list).
  - **Starting gear:** expectations change in `content/commander_cases.gd`,
    `content/m1_content_cases.gd`, `campaign/starting_offer_cases.gd` (Abundance's recruit),
    `campaign/guildhall_cases.gd` (`_test_stock`) and `events/run_operation_cases.gd`.
  - **Cases about moving an item:** they stage a real weapon on the unit. That covers the
    re-gear, placement, Armory, hand-over, battle-bridge and run-state cases;
    `events/content_cases.gd`, `outcome_cases.gd`, `weapon_prefix_cases.gd` and
    `requirement_cases.gd`; `ui/events/hand_over_cases.gd`, `leaving_cases.gd` and
    `panel_cases.gd`; `ui/campaign/armory_screen_cases.gd`, `guildhall_screen_cases.gd` and
    `node_screen_cases.gd`; and `net/campaign_wire_cases.gd` and `coop_campaign_cases.gd`.
  - **Cases that pass but no longer test anything** get a staged item:
    `campaign/node_sound_cases.gd`, `campaign/swap_battle_cases.gd`.
  - **New cases:**
    - Units, recruits and commanders start empty and hold no items.
    - Placement, the Armory, dismissal and both hand-overs onto a default.
    - Re-gearing reveals and covers the default.
    - A Basic weapon is refused in the Pouch.
    - Old Basic items load and move as before.
    - Infuse, Upgrade Gear and Forge Resonance on a default: the new id, slot, facts, price and
      scrap.
    - A co-op event choice naming a default is validated on the host.
  - **Seeds:** fewer minted ids shift later ids, and the enemy AI breaks ties by id
    (`scripts/enemies/enemy_plan.gd:265-269`). Re-check `net/coop_seeded_battle_cases.gd`'s
    seeds, `enemies/m1_battle_cases.gd`'s `HOLD_UNTIL` and `map_set/map_set_battle_cases.gd`.
    Re-pick any whose outcome changed, as P19 question 37 did, and record them as a decision row.
- **Order:** after DW1. Fixing UI and net test files is outside Lane B: the report names them.

### DW3: The default on campaign screens (Lane A, Expected Effort high) 🟡

- **Files** (from the UI sweep), in `ui/campaign/` unless named:
  - **The tag:** a new "Default" tag scene (`ui/common/`), and the default entry's look (question
    13).
  - **Re-gear and Army view** (`unit_gear_row.gd`/`.tscn`, `army_view.gd`): the default entry,
    focusable. A weapon dropped on it covers it, and picking it up is refused with its note.
  - **Armory:**
    - `purchase_panel.gd`: "Onto X, covering its default Simple Sword", and one "Buy for N gold".
    - `armory_model.gd`, `item_comparison.gd`: compare against the default.
  - **Placement** (`placement_panel.gd`): "Equip on X, covering its default Simple Sword", with no
    displaced step.
  - **Recruits:** `recruit_offer_card.gd` ("Brings Simple Sword (default)"); `guildhall_panel.gd`
    and `guildhall_model.gd` (the header, no recruit's own rows, the hand-over step skipped when
    nothing is carried).
  - **Starting offer** (`starting_offer_view.gd`): Mercenary Contract's line.
  - **Event picker** (`events/event_screen_model.gd`, `event_chooser.gd`): the showing defaults.
  - **Captures:** re-stage 455, 459, 460, 470 and 480 so each shows what it was for. Add shots of
    a gear row, the Armory compare and the event picker on a default.
- **Tests:** a case per surface, by mouse, key and pad; no scrap line for a default; the hint bar's
  contexts.
- **Order:** after DW2 and DW4.

### DW4: The default in battle UI (Lane A, Expected Effort low) 🟢

- **Files:**
  - `ui/battle/unit/item_slot_view_model.gd` and `unit_info_layer.gd` (the token tooltip).
  - `ui/battle/unit/unit_detail_view_model.gd`, `detail/detail_gear_row.gd` (the tag).
  - `ui/battle/unit/unit_panel.gd`.
  - A unit's weapon is its default when the record's id is `default_weapon_id(unit)`.
- **Tests:** the tag shows on the host and a mirror, after a swap and back; the forecast shows the
  default's name.
- **Order:** after DW1, before DW3.

### DW5: Design docs (Lane F, Expected Effort low) 🟢

- **Files:** game-vision.md (Units: Inventory, Weapons and equipment), items.md (Scrapping,
  Modified items), unit-roster.md (Stowed weapons and Sidearm, Recruiting and item transfer),
  save-system.md (`roster`), content-authoring.md (the starting weapon test), event-bus.md
  (`ITEM_MODIFIED` on a default).
- **Order:** after DW2, as CR8 followed CR1 to CR4.

## Breaking Changes

| Change | Kind | Current | Proposed | Status | Places to check | Risk |
|--------|------|---------|----------|--------|-----------------|------|
| `UnitInstance.weapon_id` empty | Changed meaning | Unarmed | On its default | Proposed (DW1) | Every reader of `weapon_id` and `item_in(..., WEAPON)` | 🔴 |
| Loadout's empty Weapon slot | Rules contract | No weapon | The default's record | Proposed (DW1) | Combat, the AI, the forecast, deployment | 🔴 |
| `InstanceIdAllocator.default_weapon_id()` | New public static method | — | `default:<unit id>` | Proposed (DW1) | `instance_id_allocator.gd` | 🟡 |
| `UnitInstance.default_weapon()` | New public method | — | The type's starting weapon | Proposed (DW1) | `unit_instance.gd` | 🟡 |
| `UnitTurnCommand.weapon_id`, `EventChoice.weapon_id` | Network meaning | An item id | An item id or a default's id | Proposed (DW1, DW2) | `net_contract.gd` | 🔴 |
| `StartingArmy.build`, `RecruitOffer.make` | Behavior | Mint a Basic weapon | Mint none | Proposed (DW2) | The tests listed in DW2 | 🟡 |
| `Regear.fit_problem` | Rule | Any wieldable weapon in the Pouch | No Basic weapon | Proposed (DW2) | `camp_cases.gd`, the re-gear screen | 🟡 |
| `PROTOCOL_REVISION` | Network contract | 8 after the join | +1 at DW1, +1 at DW2 | Proposed | `net_contract.gd` | 🔴 |

## Verification

- A unit with an empty Weapon slot fights with its type's starting weapon: forecast equals
  execution, on the host and a mirror, through a swap, a send, and a mid-battle save and resume
  (DW1).
- New runs, recruits and commanders hold no Basic items. Every move in the table above works with
  a default in the slot. Infuse on a default makes a real item worth 10 (DW2).
- Old saves: Basic items load, equip, scrap and fight as before. An old unarmed unit gets its
  default from its next battle (DW1, DW2).
- Every screen shows the default as question 13 settles, by mouse, key and pad, with captures at
  1280x720, 1920x1080 and 1280x800 (DW3, DW4).
- `sh bandit-bash/tools/run_tests.sh` passes after each step, and the seeded co-op cases are
  re-checked (DW2).

## Rollback

- Each step reverts alone, in reverse order.
- Reverting DW2 brings back minted starting weapons, but units saved after DW2 keep empty slots.
- Reverting DW1 as well makes those units unarmed again: re-gear a weapon onto them, or write a
  one-off migration that mints each empty-slot unit's starting weapon. Saves are dev-only so far.
- No saved shape changes either way.
