# Revision 5: events, the battle HUD as built, out-of-battle touch-ups

December 5, 2026. Group 4 (Event, EventOutcome, EventRecruit, CoopEvent) and the points back from
request 5 (Part 4). Groups 12 and 14 (the action menu, Pouch and Unit detail) follow as revision 6.

The changes asked for in canvas comments on December 4 stay in every board drawn from now on.
Where one differs from the game, it is kept and listed under "Kept from canvas comments" below.

All revised boards are 1280×768: the screen with its Xbox hint bar, then the keyboard hint bar.
Each out-of-battle board also has a 1280×800 render in `png/deck-1280x800/`. State boards are named
after their parent. Battle boards sit on `HudScreen2`, with the keyboard bar on.

Question numbers point to `open-questions.md`.

## Group 4: events

### Event (`Event`, `EventLocked`, `EventPickUnit`, `EventPickWeapon`, `EventPlace`, `EventRuneDiscard`)

- **Fixed:**
  - The Dark Goblet uses the game's text: "Drink Deep" ("A chosen unit gains +2 MGT and loses 4
    max HP, permanently."), "Pour It Away", and a body that starts "A goblet is resting on a stone
    pedestal…".
  - No number badges on options. Pad hints: ✥ Move, A Choose, R3 Heirlooms, ☰ Pause.
  - Run header: "Army 4 / 4", "Convoy 3 / 4", heirlooms, then one square purple curse.
  - `EventLocked`: a greyed option reads "Can't choose: needs 40 gold."; "Take a Volunteer" stays
    choosable.
  - `EventPickUnit`: Drink Deep's unit pick, with a preview on the focused unit ("MGT 5 → 7 · Max
    HP 23 → 19"). The Serjeant can be picked.
  - `EventPickWeapon`: Infuse's weapon pick. The default Simple Lance and Simple Sword are listed
    greyed with their Default tag, and the focused Simple Lance can be picked. The Ash Spear is the
    real item: Lance, Dmg 4, Hit 85, Crit 0, Rng 1, Wt 8 (please check the values).
  - `EventPlace`: "Choose where it goes" for the Cleansed Goblet: each unit's Pouch, or the convoy
    ("3 / 4 · room for 1 more"). There is no "To convoy" chip.
  - `EventRuneDiscard`: "Every rune slot is full…", with the three slots and the new rune.
- **Not fixed:** event art other than the Dark Goblet is a placeholder box.
- **New questions:** 56, 57, 60, 61, 62.

### EventOutcome (`EventOutcome`, `EventOutcomeSolo`, `EventOutcomeLines`, `EventOutcomeRecruit`, `EventOutcomeFight`)

- **Fixed:**
  - Co-op (`EventOutcome`): "The team drew it with 2 of 2 votes.", the item shown where it was
    placed ("On Militia · Pouch"), each seat's line, and the Ready button.
  - Solo (`EventOutcomeSolo`): Leave, a stat-change line ("MGT 5 → 7 · Max HP 23 → 19") and a
    keyword tooltip on MGT.
  - `EventOutcomeLines`: one sample outcome line, marked "Placeholder"; a gold line; the Heavy
    Pack curse line, which goes to the curse bar.
  - `EventOutcomeRecruit`: "Sellsword joins your army.", who left, and where their item went.
  - `EventOutcomeFight`: a surprise combat is pending, so the button reads Fight.
- **Not fixed:** the outcome shows the option's own text, as asked; there are no outcome lines yet.
- **New questions:** 58, 59, 65.

### EventRecruit (`EventRecruit`, `EventRecruit8`, `EventRecruitHandover`, `EventRecruitRevive`)

- **Fixed:**
  - The partner is a plain Fighter ("Fighter · 25 / 25"). The Serjeant is greyed: "Commander ·
    never leaves".
  - The army at 4 rows and at 8 (`EventRecruit8`).
  - `EventRecruitHandover`: titled "Fighter leaves for Sellsword". Each item gets Recruit, Convoy
    or Scrap. Recruit is greyed on the Ash Spear: "the recruit can't use it". Confirm, Best fit and
    Back.
  - `EventRecruitRevive`: Offer a Prayer asks first which fallen unit returns.
- **New questions:** 63, 64.

### CoopEvent (`CoopEvent`, `CoopEventDrawn`, `CoopEventTeam`, `CoopEventRefusal`, `CoopEvent4`)

- **Fixed:**
  - Vote shares as on CoopVote ("1 of 2 · 50%"), the seat lines, and the plain Ready / Not ready
    button. X (Tab) opens Team; Y (R) is Ready.
  - `CoopEventDrawn`: "The team drew Fight", "2 of 2 votes were for it". The other cards read
    "Can't choose: the team drew another option." Under Not ready: "Player 2 hasn't taken Fight
    yet."
  - `CoopEventTeam`: the Team panel, rows as on CoopVoteTeam.
  - `CoopEventRefusal`: three seats; "Can't choose: Player 3 needs 30 gold."
  - Two seats (`CoopEvent`), three (`CoopEventRefusal`) and four (`CoopEvent4`, seat lines in two
    columns).
- **New questions:** 57, 65.

## Part 4: the battle HUD as built

Shared component `HudScreen2`, so every battle board was re-rendered. New state boards:
`HudScreen2SaveFailed`, `HudScreen2CoopAid`, `HudScreen2CoopView`, `HudScreen2CoopRaised`.

### Hint bar (`HudHints`, `HudScreen2Hints`; P24 question 120)

- **Fixed:** one hint per button. ☰ reads "Hold: End turn"; B and Esc read "Pause"; there is no
  Menu hint. The forecast row gains A Confirm. Short labels: Info, Danger, Target, Weapon, Fast,
  Skip, Start, Maps. The idle row lists Move, Select, Units (LB / RB), Heirlooms (RS ←), Scroll and
  Fast. The swap window reads ☰ "Hold: Start" and T "Start". The waiting bar gains ☰ Pause. Find
  and the forecast's Details are gone (not built).
- **Not fixed:** at 884 the bar drops hints in a stand-in order (question 66).

### Unit panel (`HudScreen2Selected`, `HudScreen2Hover`; P24 questions 123, 124)

- **Fixed:** no class line; "Has acted" is the only state word. The base stats in the game's order
  (MGT, SPD, DEF, RES, CON, MOV). The weapon line "Simple Lance · Dmg 7 · Hit 80 · Rng 1" with its
  Default tag, and no weapon icon. "Pouch: Heartbeet" on the Serjeant. "Player 2's unit" on a
  teammate's unit (`HudScreen2CoopView`). The Militia now has the game's values (HP 23, MGT 5, SPD
  5, DEF 4, RES 0, CON 10, MOV 3, Stance 2, Simple Sword Dmg 5 Hit 80); there is no Iron Sword.
  The focus ring is on a rune slot; Details never takes focus.
- **Not fixed:** the Enemy chip (revision 6, with the enemy detail).
- **New questions:** 67, 68, 69.

### Tile panel (`HudScreen2Tile`) (superseded on December 6: see "Battle HUD" under "Adjustments from canvas comments")

- **Fixed:** the heading is the terrain ("Floor"); the rule line reads "End a unit's turn on one to
  win"; the bonus line reads "Avoid 5 · +0 armor"; an empty tile reads "Empty".

### Co-op bar (`HudScreen2Coop`, `HudScreen2CoopAid`, `HudScreen2CoopView`, `HudScreen2CoopRaised`; P24 question 125)

- **Fixed:** two buttons in the 372 bar: "Maps · Yours" ("Maps · Player 2" on a teammate's map,
  plus " · Aid called"), and "Call for aid" ("Lower the call" once raised), shown only on your own
  map. Seat states move to the Maps panel.

### Saved (`HudScreen2SaveFailed`)

- **Fixed:** the Saved chip is opaque. A failed save shows "Save failed (‹reason›). Your last save
  is kept." in its own chip in the loss style, wrapping from 300 wide.
- **New questions:** 70.

### Other HUD points

- **End Turn** is in capitals; the fill while held and "2 units can still act" stay.
- **Curses** stay square and purple, in and out of battle.
- **Colour tokens and floating layers** are written into `decisions.md` (Battle HUD).
- **New questions:** 76.

## Part 4: out of battle

| Board | Fixed |
|---|---|
| `SeatWaitBattle`, `SeatWait`, `SeatWaitError` | Focus starts on Save & Quit, never on Remove. The bars gain ☰ / Esc Pause. Error lines are the game's: "Player 2 left the run but is still waited for." and "Couldn't save (Can't write file). The game was not closed." |
| `CampaignMapQuiet` | Header and title read "Unknown"; eyebrow "Floor 8 · Unknown" in sentence case; no Army hint. |
| `CampaignMapQuietCoop` (new) | Co-op: the Ready button, Team, and each seat's Ready row. |
| `CoopVote`, `CoopVoteHost`, `CoopVoteResult` | Seat lines read "Floor 8 · Armory" and "· Ready, locked" as text, not chips; no "· host". After the draw a follower reads "Floor 8 · Armory (followed the host)". |
| `CoopVoteSameType` (new) | Two Armories on floor 8: the share rows, seat lines and map stops read "left" and "right" (question 71). |
| `CoopVoteTeam` | Notes read "Voted for Floor 8 · Unknown." or "Hasn't voted.", then the swap sentence ("Proposed their Fighter for Militia."). No Ready state, no "Co-op · 4 players", names in the normal text colour with the seat colour on the edge. |
| `LobbyStart`, `LobbyClosed`, `LobbyJoinError`, `LobbyNoSteam` | "Lobby", "Host a lobby, or join one with a lobby code or from a friend's game.", "Lobby code". The game's join and Steam lines; with Steam missing, Host Lobby and Join are greyed and Friends' games is hidden. |
| `LobbyStartResume`, `LobbyStartHosts` (new) | From Resume Campaign: titled "Resume Campaign", Host Resume Lobby only, "Host a lobby, then invite the campaign's players." From Multiplayer while the save hosts a campaign: Host Lobby greyed with the game's line. |
| `LobbyResume`, `Lobby` | "Waiting for every player of the campaign to join."; "Take back Ready to change your commander". |
| `MainAbandon`, `MainAbandonCoop` (new) | "Abandon this run? It counts as a loss and can't be undone." Hosted: the game's line, with Keep campaign and Abandon campaign. |
| `Main`, `MainNoRun`, `MainCoop`, `MainLoadError` | "Continue Run", "Abandon Run", "New Run". |
| `SaveSelect` and its states | Titled "Select a Save"; hints read Select and Main menu. Quit acts at once; only B with no save open asks "Quit the game?" (`SaveSelectQuit`). |
| `Pause` | Options has its own "Display" heading with Reduced motion. |
| `PauseCoopHost` | The game's question: "Every player goes back to the main menu, and the run resumes from this save in the lobby." |
| `PauseForfeitAsk` (new), `PauseForfeit`, `PauseForfeitError` | Forfeit asks "Forfeit the run?" with Stay and Forfeit. Once confirmed, the menu shows status lines, not a dialog: "Forfeiting..." with Forfeit greyed, or "Couldn't forfeit: no run." |
| `PauseNoRun` | Drawn over a battle opened with no campaign loaded, not over Main. |

**New questions:** 72, 73, 74, 75.

## Kept from canvas comments

These follow the December 4 comments, which you asked to keep. They differ from the game:

- **Effective combat stats** on the unit panel (DMG, HIT, CRIT, AS; DEF, RES, MOV). The game shows
  base stats only; the boards now show both (question 67).
- **Stance as bars** with "Stance 2 / 3", where the game writes "Block 3 · Stance 2 / 3".
- **The state word on the name's line**, right-aligned. Only "Has acted" is used now.
- **The HUD's columns:** Runes as one thin row, then the unit panel, the Tile panel and End Turn on
  the right; the turn track, Objective and Log on the left.
- **The Log is collapsed at the start** of a battle.
- **The Saved pill is 40 tall**, on the heirloom bar's line.
- **Turn cells are at least 19 wide**; longer tracks clip and scroll.
- **The unit sprite** on the panel (the game has none; question 68).

## Adjustments from canvas comments (December 6)

Everything below was asked for in canvas comments after this revision was first sent. It describes
the boards as they are now, grouped by area; where a comment changed an earlier comment's result,
only the final result is listed. Boards and components are named in backticks.

### Shared components (new)

Build these once and reuse them. Each has a reference board.

| Component | Reference board | What it is |
|---|---|---|
| `HpBar` | `BarsReference` | HP bar: 10-HP segments, Block after HP, forecast states and the three chips (Defeated, Destroyed, Blocked) |
| `StanceBar` | `BarsReference` | Stance bar, one segment per point, with the Broken chip |
| `ExchangeRow` | `ExchangeRows` | One forecast row (attack, counter, heal, ward, status, move, bump, blast, can't counter) |
| `TerrainCard` | `TerrainCards` | The HUD's Tile panel: terrain, mark icon, terrain bonus capsules, optional hint |
| `HeirloomBar` | (on every run header and the HUD) | Heirloom and curse pill, in battle and out of battle |
| `WeaponCompare` | `Armory`, `CPouchSwap` | Now-vs-new weapon table |
| `TurnTrack` | `HudScreen2TrackText` | Turn panel, now text only (see Battle HUD) |

### Bars (`HpBar`, `StanceBar`, `BarsReference`; used by the HUD, forecasts, tokens, Unit detail, Pouch, Camp)

- **10-HP segments:** a divider every 10 HP of max HP, over fill and empty track alike, in the
  panel's background colour: 2 px on panels, 1 px on map tokens. XP bars are not split.
- **Block never wraps:** Block is drawn after HP on the same scale. The bar is max HP long, or
  HP + Block when that is larger, and the segments shrink to fit.
- **Forecast changes flash:** HP lost, Block lost or gained, Stance lost and Darkness damage are
  solid in their colour and pulse (opacity 1 → 0.25 → 1, 1 s loop). Stance a hit only *may* break
  pulses at 55%, 1.6 s. Reduced motion: held still at 55%.
- **Chips sit on the bar, centred,** never under it. In forecasts every HP and Stance bar sits in a
  fixed 16 px slot, chip or not, so nothing moves when a chip appears.
  - **Defeated:** red chip (#B8323A, white text), skull icon, one line: "DEFEATED · 90%". The HP lost
    turns red (#FF5A5A) and the bar glows red, pulsing with the flash. Objects read "DESTROYED"
    with a crumbling-wall icon (path in `Panel11`).
  - **Broken:** amber chip (#B5651D) on the Stance bar with a cracked-shield icon: "BROKEN · 80%"
    (the hit chance of the attack that takes the last point). The bar glows amber (#F0963C).
  - **Blocked:** pale-blue chip (#CFE3F7, dark text, no glow), shield icon, "BLOCKED": the hit takes
    no HP.
- **Numbers:** forecast panels do not flash their numbers; map tokens do flash the expected HP
  number (and turn it green for a heal).

### Forecast and breakdown (`Panel11`, `PanelBreakdown11`, `P11A`–`P11E`, `B11A`–`B11D`)

- **Fixed rows, so both columns line up:** name 20 px, weapon 20 px, crit line 14 px, HP header
  18 px, bar slot 16 px, Stance header 18 px, bar slot 16 px. Each bar is centred between its header
  and the next (11.5 px above and below). Both units' bars are always at the same height.
- **Crit line under your weapon:** "Crit 50% · 54 dmg" (chance and the calculated crit damage),
  11 px #9AA3AE. The target's column keeps an empty line of the same height.
- **HP shows HP + Block as one number** ("30 → 22"); the shield beside "HP" shows the current
  Block. The Stance block mirrors the HP block ("Stance" left, value right, full-width bar).
- **No Armor row, no defeat banner, no counter heading.** Your rows and the counter row are
  split by a 1 px divider (#3A424D); screen readers still hear "Counter".
- **Exchange rows** are `ExchangeRow`s (below). The number at each row's tip is the damage dealt
  before armor and Block; the HP actually lost is on the breakdown.
- **Can't counter:** a unit that can't fight back gets a dashed grey "none" row with the reason
  (`P11E`: "Hedge Healer can't counter: a staff has no attack"). Structures get no counter row.
- **Breakdown:** steps read "Turn 1 · strike 1", "Turn 2 of 3", Previous / Next turn. Its bar is
  the target's HP bar (segments, flashing loss, Block after HP).

### Exchange rows (`ExchangeRow`, `ExchangeRows`)

- **Shape:** an arrow box 44 px tall, a 16 px tip. Attacks point right, counters left; every
  themed row (heal, ward, status, harm, neutral) points right. A row that only happens on a miss
  has a dashed edge.
- **Alignment:** content sits 24 px from both outer edges whichever way the row points; leads
  share a 46 px column, values one right edge, so a stack of rows lines up (see "Stacked").
- **Contents:** hit chance at the lead, an optional step label ("Bonus turn"), at most one effect
  pill, and the value at the tip. No unit names, no crit pill, no armor or Block detail, no
  Exposed, no amounts in pills.
- **Effect pills** only when a hit effect fires: Smash (gold, with the Power profile symbol;
  Steadfast would show Balance), Lifesteal (green), a curse (purple, curse icon), an heirloom
  (gold, heirloom star, e.g. "War Ledger").
- **Themes:** heal green (lead "HP", tip "+5"), ward Block blue (lead shield icon, "+4"), status
  purple (lead status icon, name pill, the effect's weight at the tip; the description shows only
  while the row is highlighted, which also gives it a gold edge), harm red (Bump: lead "HP", tip
  "−2"), neutral grey (Blast: lead "Blast", damage in red at the tip).

### Staff, Shove and Rune (`Other11`, `O11Ward`, `O11Shove`, `O11Rune`)

- Heal and ward use the heal and ward rows; Blast the neutral row; Bump the harm row.
- **Shove** lists the units it touches ("Units affected · 2 units": Bandit 15 → 13, Brute
  22 → 20), each with its HP bar preview, like the rune blast.

### Map tokens (`MapUnits7`, `MapUnits7Stripes`, `MapScene7`)

- Block after HP, no Block ring. A Block-only hit keeps HP whole and flashes the Block spent; the
  shield shows the Block left.
- **Defeat:** the tile glows red and a skull sits over the sprite, pulsing with the flash.
- **Support:** a heal flashes the HP gained in green and turns the HP number green; gained Block
  flashes after the HP and the shield shows the new total.
- The striped board differs only in its profile badge and swapped sides (`swapSides`).

### Battle HUD (`HudScreen2` and every board on it)

- **Turn panel is text only** (`TurnTrack`, default `cellStyle="text"`; `HudScreen2TrackText`):
  heading "Turn 2" with a phase chip, then "Par 4", the reinforcements line, the Darkness line.
  No cell track. Over par it still reads "Par 4" in the normal colour (no red, no warning). Phase
  chip: Player blue, Enemy orange (#2D2622 / #F6A979), Darkness purple (#3A2F55 / #D9C7FF);
  before turn 1 the heading is "Before turn 1" with a dark "Preparing" chip (#1C2026 / #D4D9E0).
  Once the Darkness has arrived the panel turns purple (fill #28243A, border #7A5FBF).
- **Reinforcements line:** "Player 2's reinforcements arrive in 2 turns" / "arrive next turn" /
  "arrive this turn" (question 79).
- **Objective panel:** no "End a unit's turn on one to win", "Outlined on the map" or "Defend
  tiles: 3…" lines; segments fill from the left; the Find row shows only when there is something
  to find (not on Survive).
- **Tile panel** (`TerrainCard`, `TerrainCards`, the hover row on `CTileOverlays`):
  - Heading: the terrain name (Plain, Fort, Castle, Ruins), then the mark's icon, then who stands
    there on the right.
  - Terrain bonus as capsules in the unit display's stat style (grey label, bold value, 12/14 px):
    [Avoid +15] [DEF +1] [RES +1]. A stat at 0 gets no capsule; a Plain shows none. The values are
    placeholders (question 82).
  - The hint: a tinted box led by the mark's icon (no title), one line of rule, e.g. "Enemies
    arrive at the end of turn 4. End a unit's turn here to close it for XP." Shown only while
    **Tile hints** is on.
  - **Use objects** (levers, chests) in soft blue (#8FB8FF): "Use from next to it: opens the east
    gate." Grey once used (question 83).
- **Runes** are icon-only slots (`HudScreen2Runes`), up to six; past four they shrink 28 → 20.
- **The unit panel** keeps the effective stat grid only and uses `HpBar` / `StanceBar`.

### Combat options (`CCombatOptions`, `CCombatOptionsKeys`)

- Two tabs, **General** and **Key mapping** (Q / E).
- General › Battle: **Tile hints** On / Off (new, default On; sits beside "Show inventory on
  units"), and **Item and trait details** Short | Extended (`CUnitDetailExtended` shows Extended).
- Key mapping: Keyboard / Controller switch; Action menu, Forecast and Map groups; select a row
  and press a key to rebind; a clash swaps the two; Reset to defaults.

### Action menu (`CRadialMotion`)

- Action names sit inside the wedges; no readout box.
- Keyboard hotkeys shown beside each wedge: Attack A, Use U, Wait W, Rune V, Cancel Esc, Item I,
  Shove S, Demolish D; 1–8 clockwise from Attack (question 81).

### Co-op

- **Send units, some already sent** (`CCoopSendSent`): units on another player's map sit under
  "Already sent", dashed and greyed, "On Player 2's map" in that seat's colour; they can't be
  picked. The header reads "1 picked · 2 away"; the map row "2 of yours" (question 84).

### Out of battle

- Trinkets and Pouch items use the missing-art placeholder until sprites exist.
- Heartbeet: "Restores 10 HP. Raises HP growth by 5%, permanently." (question 77).
- The Main run card drops the heirlooms line.
- One `HeirloomBar` in every run header ("R3" out of battle, "RS ←" in battle).
- The Key combat icon is redrawn; swap chips name the player ("Player 3's Fighter").
- Guildhall shows each trait's effect line (question 78).
- Armory: items use the 44 px art slot; profile values use the profile icons; the compare table
  is `WeaponCompare` (also used by `CPouchSwap`, compact, combat gold). The compare table shows no +/−
  amounts: the new value itself is green (#7fbe89, bold) when it is better and red (#f4978e, bold)
  when it is worse; unchanged values stay plain. The change is in the value's tooltip. Crit is two rows:
  "Crit chance" ("0%") and "Crit ×" (the multiplier, "×2").
- `CPouchUse` drops "Afterwards the pouch is empty."

### Reward cards (December 7; `RewardCard`, `RewardCards`, `ItemPick`)

- Every reward pick is one component, `RewardCard`, pulled out of the reward screen for a
  redesign pass. `ItemPick` now uses it and looks the same.
- `RewardCards` shows every kind: weapons in each rarity (with focus, "No wielder" and Skip),
  equipment, trinkets and consumables (with a Rare equipment and a Legendary trinket as clipping
  checks), heirlooms in each rarity, runes (own row) and units.
- Rarity shows three ways on each card: the top band, the art frame and the written sub-line
  ("Rare · axe"). Ladder and kinds: question 86.
- **Type flavour**, independent of rarity, so kinds read at a glance: the art frame's shape (weapon
  and unit square, equipment and items soft square, heirloom circle, rune octagon), a large faint glyph of the type behind the card (sword, shield, pouch, crown, bust,
  rune mark; 7% opacity), and a background tint for heirlooms (warm #2d2a25), units (cool #252c35)
  and runes (violet #29273a).
- Heirlooms use the same rarity ladder as everything else ("Rare · heirloom"); there is no separate
  gold Heirloom tier. Heirloom and rune cards have no footer: lasting the run, and the rune slot,
  are implied.
- **Slot.** Weapons show a "Weapon slot" pill (sword icon) under the name, since their footer says
  who can wield them. Items show the slot in the footer instead of "Can carry it": the slot's
  icon on the left, then its name ("Equipment" with a shield, "Pouch" with the pouch icon for
  trinkets and consumables); no "Slot" label. A spare weapon can also go in a Pouch; players know this, so the card doesn't say it.
- **Unit cards show the whole stat block** in Unit detail's order, two rows of four: HP, Stance,
  MGT, SPD / DEF, RES, CON, MOV (12 px labels, 17 px values).
- **Weapon and trait rows** under the stat block, styled like Unit detail's Gear and Trait rows
  (30 px tall, #1f242b): the weapon's art in a small square, its name, "Weapon" on the right; the
  trait's icon in a blue circle, its name, "Trait" on the right. The trait's text is on hover.
- Unit footers are one line in one style: "Army 5 / 8 · joins now", 14 px grey (#a6afb9). When the army is full the footer is a red
  "Army full" chip (#9e352e, the same as "No wielder") with "Then choose who leaves".
- **Worst-case fit** (`recruit_legend`, "Vengeful Berserker", Legendary): a two-line name, three
  changed stats, a Legendary weapon and a trait all fit the 270 × 360 card with the Legendary
  frame; the footer keeps its 22 px from the bottom.
- **Prefixed units** (`recruit_prefix`, `recruit_prefix2`): the prefix word leads the name in
  prefix gold (#ffd45c), e.g. "Mighty Fighter"; there is no separate prefix line. In the
  stat block each stat the prefix raises shows its total in green (#7fbe89) and each it lowers in red
  (#f4978e); the amounts are hidden (tooltip only), and so is the prefix tier ("(+1)"). Prefix
  names and values are examples (questions 1 and 86).
- **Runes have no rarity**: a neutral slate band and frame (#6b7480), no gem, and the sub-line reads
  just "Rune".
- **Fanfare by rarity.** Common stays plain. Uncommon gets a small blue gem on the top edge and a
  faint glow on the art frame. Rare adds a teal gem on the top edge with a soft glow, an inner hairline frame (6 px
  in from the edge, corners thickened on the frame itself, a small curl inside each corner; the
  card content sits 19 px in, so nothing touches the frame), a soft teal glow and a glowing art frame.
  Legendary adds a gold-set purple gem on the top edge that flares as the light sweep crosses it (no wings), a purple-to-gold band, gold filigree, a
  purple glow and a light sweep across the card, all on one 3.6 s cycle: the sweep crosses the
  gem at about 24%, where the gem flares and the glow peaks and six twinkling sparkles
  round the edge; the name gets a warm glow and the rarity reads in bold. **Art-frame frills:** Rare
  gets four small teal diamond studs on the frame's edges; Legendary gets gold studs with purple
  cores and gold corner brackets round the frame (no rays). Reduced motion stops the
  loops and keeps everything else. Suggested for the build: a short reveal flourish (a flash and a
  sound) when a Legendary card is first dealt.

### Not for building (Ideation page)

On the canvas these sit on the Ideation page, not on the Live pages. Their source is included for
reference only:
`HudScreen2Track` (squares turn track, replaced by text only), `HudScreen2TrackDots` (dots
prototype, not chosen), `HudScreen2Combined`, `CTurnObjective` and `TurnObjective` (turn and
objective in one panel, a prototype awaiting a decision, question 85) and `MapUnits7Detailed`
(tabled).
