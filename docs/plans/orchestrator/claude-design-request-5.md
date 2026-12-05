# Revision 5 request: the event screens, and three battle groups

December 4, 2026. For Claude Design, from the developer. Revision 4 has been taken in and the HUD
frame is being built. Thank you. This request asks for more than one group at once, so the
battle steps can run side by side once the HUD frame lands.

## Before you start: use the attached files

Your copies of `decisions.md` and `open-questions.md` were older than ours last time. That's
why questions 8 to 23 looked unanswered (see Part 5). Please start from the copies attached to
this request:
- `decisions.md` holds both "Settled from the game's code" sections, for revisions 1 to 3 and for
  revision 4;
- `open-questions.md` holds intake items 42 to 55.

Number new questions from 56.

## What this revision covers

| Part | Your group | Boards |
|---|---|---|
| 1 | 4, the event screens | Event, EventOutcome, EventRecruit, CoopEvent |
| 2 | 10, map tokens and objectives | MapScene7, MapUnits7, MapUnits7Detailed, MapUnits7Stripes, CObjectives, CSeize, CDefend, CSurvive, CBoss, CTileOverlays |
| 3 | 12, the action menu and the pouch | CActionMenu, CActionMenuRadial, CRadialMotion, CPouchSwap, CPouchUse |
| 4 | 14, unit detail | CUnitDetail, CUnitDetailBonus |
| 5 | Points back from revision 4's intake, and from the menus as built | as listed |

If all four groups are too much for one revision, send group 4 as revision 5 and groups 10, 12
and 14 as revision 6, whichever is ready first.

Keep the format of revision 4:
- boards at 1280×768 with both hint bars (Xbox in the frame, keyboard under it);
- a 1280×800 render for each out-of-battle board; for battle, the Deck rule is already shown;
- a `revision-5.md` with Fixed, Not fixed and New questions for each board;
- state boards named after their parent.

Battle boards now sit on the revised HudScreen2 frame with its keyboard bar (`kb` on). Their hint
bars follow the labels as built (P24 120): one hint per button, ☰ "Hold: End turn", B and Esc
"Pause", and short labels ("Info", "Danger", "Target", "Weapon", "Fast", "Skip", "Start",
"Maps").

---

## Part 1: group 4, the event screens

Start from `review-2026-12-03.md` §5 (Event, EventOutcome, EventRecruit, CoopEvent). The rules
already decided:
- **The game's text,** exactly: "Drink Deep", "Pour It Away", "Take a Volunteer", "Pay the Toll",
  and the option and body lines as the data has them (the review quotes them).
- **No number badges** on options. ☰ taps Pause; X (Tab) opens Team in co-op.
- **Ready** is the plain Ready / Not ready button (Y, R), as on the vote boards.
- **The run bar** reads "Army N / M", "Convoy N / M" (the army's max size) and, in co-op, "Co-op
  · N players".
- **Outcome text:** each option gains an optional outcome line. The lines come later in a wording
  pass, so for now the outcome shows the option's own text. Draw it that way, and draw one board
  with a sample outcome line marked as a placeholder.
- **Vote shares** on CoopEvent, as on CoopVote: "2 of 2 votes were for it".

What each board needs (the review's points):
- **Event:**
  - A greyed option: "Can't choose: needs 40 gold."
  - The steps after a choice:
    - the unit or weapon pick, which lists a default weapon greyed with its tag (Infuse can
      pick it);
    - placement: a new item opens placement, "Choose where it goes" (a unit or the convoy),
      never a fixed "To convoy" chip;
    - the rune discard: "Every rune slot is full…".
- **EventOutcome:**
  - The solo variant: "Leave", or "Fight" when a surprise combat is pending.
  - Co-op reads "Ready" or "Ready to fight".
  - The curse, recruit and stat-change lines.
  - Keyword tooltips.
  - "The team drew it with 2 of 2 votes."
  - An item shows wherever the player placed it.
- **EventRecruit:**
  - "Fighter · 25 / 25" (a plain Fighter).
  - The hand-over step: for each item the player picks Recruit, Convoy or Scrap. Recruit is
    greyed with "the recruit can't use it". The step offers Best fit, Confirm and Back, and
    names the swap: "Fighter leaves for Sellsword".
  - The revive variant: Offer a Prayer first asks which fallen unit returns.
  - Draw the army at 4 rows and at 8.
- **CoopEvent:**
  - After the vote: "The team drew Fight", "2 of 2 votes were for it". The other cards read
    "Can't choose: the team drew another option." Add "Player 2 hasn't taken Fight yet."
  - The Team panel: the rows as on CoopVoteTeam.
  - A co-op refusal that names the seat failing the requirement.
  - Layouts for 2, 3 and 4 seats.

---

## Part 2: group 10, map tokens and objectives

Start from `review-2026-12-03.md` §6 (MapScene7 to CTileOverlays) and §2 items 7 to 9.
Decided:
- **Find (Y / G)** jumps the cursor to the objective's marked enemy or tile, cycling. Show it on
  CObjectives.
- **The darkness damage preview** on tokens, HP only: Block stays whole, and only HP takes the
  purple stripes (MapUnits7Stripes).
- **The Tile panel** names the terrain ("Castle Gate", "House"). On an objective tile, the mark
  and its rule sit under the terrain name, above Avoid and Armor. The armor line is split:
  "Avoid 30 · +3 armor, +0 vs Magic".
- **Reinforcement points:**
  - an open point carries a "Turn N" chip;
  - a closed point is drawn grey, struck through, reading "Closed";
  - there is no "Closed by ‹unit›";
  - a point closes after its last wave, when the darkness arrives, or when a Rout win cancels
    the waves.
- **Leader and boss styles** are separate: leaders have a gold outline and a crown; bosses a
  heavier double outline and a crown on dark red. On key maps the leader slot is always the
  mini-boss.
- **No Rout pips:** Rout reads "Enemies left: N".

Fix on the boards:
- **Enemies are never greyed in the player phase.** A unit with a move left after acting stays in
  colour.
- **Clouded Sight** hides every intent chip, line and tooltip. Draw one board with it.
- **Token marks:**
  - the Block ban (Haunted: a slashed shield);
  - a new elite mark for prefixed enemies (today's crown collides with the leader crown);
  - the range-tracked icon;
  - the modifier row under the pips;
  - Stance above max (Triage's overflow colour);
  - a keg's fuse badge and tier.
- **Real values:**
  - the Gatehouse's par is 7, with one seize tile and one reinforcement point at the end of
    turn 3;
  - the Village has one defend tile and points at turns 2 and 4;
  - the Hilltop's points are at turns 2 and 4;
  - hold maps read "Turn N of par 5" and "No darkness on this map";
  - Powder Keep's par is 14, and its boss is "Stalwart Powder Baron", 31 / 31 HP;
  - a standard map's leader is a pack leader with a prefix ("Sturdy Warcaller"), and leader maps
    have exactly one;
  - no Rout map has reinforcement points; the Hall's boss map has one at turn 3.
- **The turn track** is revision 4's TurnTrack with its lines (P24 121).
- **Log strings:** "Battle resumed", "The darkness arrives", "A darkness wave rises",
  "Reinforcements at (x, y) in N turns", and moves in the present tense.

---

## Part 3: group 12, the action menu and the pouch

Start from `review-2026-12-03.md` §6 (CActionMenu, CRadialMotion, CPouchSwap, CPouchUse).
Decided:
- **Greyed actions show a reason.** Draft each reason; they go to the wording pass.
- **Peek:** hold RT (F) in the action menu to fade the ring to 15%.

Fix on the boards:
- **A Staff wedge** for Block and heal staves (attack staves use Attack). The Battle Medic starts
  with Shelter, a Block staff.
- **The second-move state:** after acting, a unit with move-after-acting (Freewing, Bloodhound's
  Collar) gets only Wait or a move.
- **The Rune wedge's reason:** a rune is offered only before the unit moves, on its own tile.
  Spark is cast only from the rune bar.
- **The Serjeant's token** shows the Balance tab: the Simple Lance is Balance.
- **Swap weapon** ends the unit's turn: "Swapping ends Serjeant's turn". Its refusals are "no
  stowed weapon" and "already acted". The Sidearm trait's free swap is a weapon choice inside
  the attack forecast, not this panel.
- **Use item:**
  - it ends the turn;
  - it targets the user or an orthogonally adjacent ally, through a target pick;
  - it shows uses left, per battle or per run, with "no uses left" when spent.
- **A trinket in the Pouch is passive:** no Use item. Keys and lockpicks are spent through Use on
  a door or chest, not through the Pouch.
- **Real items:** the pouch boards' example items are placeholders (your question 2). Use a real
  one and mark its values for us to check: the Ash Spear is Dmg 4, Hit 85, Crit 0, range 1,
  weight 8, a lance.

---

## Part 4: group 14, unit detail

Start from `review-2026-12-03.md` §6 (CUnitDetail, CUnitDetailBonus).
- **CUnitDetail:**
  - the Serjeant's Shove is 1;
  - a Crit row under Combat;
  - the enemy detail: "Prefix: …", Intent, Target rule, Signature move, and Active modifiers
    with live values ("Now: +6 DEF");
  - Clouded Sight's "Intent: —";
  - Haunted's "Can't gain Block".
- **CUnitDetailBonus:**
  - units have three slots, Weapon, Equipment and Pouch, with no Trinket slot (a trinket goes in
    the Pouch);
  - the default Simple Dagger carries its Default tag.
- **The Thief's real values** (your question 1): HP 24, MGT 3, SPD 9, DEF 2, RES 1, CON 6, MOV 4,
  Stance 2, starting with a Simple Dagger. Its trait is Opportunist (+15 crit chance), and it
  picks locks.
- **The battle HUD's unit panel** opens this screen through Details (L3 / Ctrl). Keep the two
  consistent: the game's stat order, the weapon's range, and the Stowed and Pouch line.

---

## Part 5: points back

### From revision 4's intake (`open-questions.md` 42 to 55)

- **Your questions 8 to 23 were already settled.** The "Settled from the game's code (revisions 1
  to 3)" section answers them; your copy didn't have it. Request 4's items 24 to 32 were our own
  intake numbers, which is why the numbers didn't line up.
- **Your questions 33 to 41** are answered in "Settled from the game's code (revision 4)" and P24
  rows 120 to 126. Apply them to the HUD boards:
  - **The hint bar** (P24 120): one hint per button. ☰ reads "Hold: End turn", B and Esc read
    "Pause", and there is no Menu hint (Menu has no key). The forecast row gains A Confirm.
  - **The unit panel** (P24 123): the boards' layout and sprite with the game's lines. That means
    no class line, "Has acted" as the only state word, the weapon's range, the Stowed and Pouch
    line, and the game's stat order.
  - **The focus ring** (P24 124): Details never takes focus. Show the ring on a control that does,
    such as a rune slot.
  - **The co-op bar** (P24 125): the game's two buttons, "Maps · ‹whose map›" and "Call for aid",
    in your 372-wide bar. Seat states stay on the Maps panel.
  - **End Turn** (P24 126): your fill and "2 units can still act" are kept. Use the capitals
    "End Turn".
  - **Curses** (P24 122): your square and purple are kept, in and out of battle.
  - **The Militia** on HudScreen2Hover: HP 23, MGT 5, SPD 5, DEF 4, RES 0, CON 10, MOV 3,
    Stance 2, starting with a Simple Sword (there is no Iron Sword).
  - **The Tile panel's heading** is a terrain name ("Floor", not "Gatehouse floor").
  - **The Saved indicator** needs a failed state: "Save failed (‹reason›). Your last save is
    kept." stays on screen until the next good save.
- **Out-of-battle touch-ups:**
  - SeatWaitBattle: focus starts on Save & Quit (a client's Leave Match), never on Remove. The
    Paused bar gains ☰ Pause.
  - CampaignMapQuiet: the header and title read "Unknown". Add a co-op board with the Ready
    button, Team and each seat's Ready row.
  - CoopVoteTeam: each note reads "Voted for Floor 9 · Unknown." or "Hasn't voted.", then any
    swap sentences, with no Ready state.
  - LobbyClosed and LobbyStart: the game's text is "Lobby", "Host a lobby, or join one with a
    lobby code or from a friend's game." and "Lobby code".
  - MainAbandon: the game's line, "Abandon this run? It counts as a loss and can't be undone."
  - PauseNoRun: the no-run menu shows only on a run screen opened with no campaign loaded.
    Draw it over a run screen, not over Main.

### From the HUD frame as built (UR14)

The HUD frame is built. Please draw the battle boards on it as it is:
- **Colours are tokens.** The frame maps each of your one-off colours to a combat token:
  - a future cell is `combat_inset`;
  - a past-par cell is `combat_enemy_tint`;
  - a darkness cell is the inset fill with a `combat_dark` border;
  - dark text on gold is `combat_screen`;
  - the warning panel is the panel fill with a `combat_loss` border.
  Use the tokens in new boards.
- **The Saved chip** is opaque, not see-through.
- **The hint bar** keeps the game's form (one hint per button, P24 120).
- **Stance** on the unit panel is a text line ("Stance 2 / 3"), not pips.
- **The swap window and the battle message** float over the map's top edge; there is no top
  strip.
- **The log's filter row** stays, at 12 px, until Combat options' filters and the "Showing …"
  line replace it.
- **The weapon icon** on the unit panel is left out until weapon art exists.
- **While a panel is open,** the panel area is 330 wide over the map's right edge, until the
  forecast docks (your group 13).
- **A failed save** shows in its own chip where Saved shows, in the loss style, wrapping from
  300 wide. Please draw it.

### From the campaign map, vote and pause as built (UR8)

Where the build kept the game's text or form, please match the boards to it:
- The quiet road's eyebrow is "Floor 8 · Unknown", in sentence case, not uppercase.
- The Team panel has no "Co-op · 4 players" tag; the run bar already says it.
- Teammates' names are in the normal text colour. The row's edge carries the seat colour.
- The quiet road has no Army hint.
- A seat line has no "· host" suffix.
- "Voted" and "Ready, locked" are text on the seat's line, not chips.
- **A question for the vote boards:** the share rows can't tell apart stops of the same type on
  one floor. Four rows can read "Floor 1 · Combat". Please add a cue, such as the stop's column
  or position, and draw it.

### From the menus as built (UR6)

The menu screens are built. Where the game's text differs from the boards, the game's text
stands; please match it on the boards:
- Save Select's title is "Select a Save".
- Buttons keep the game's capitals: "Continue Run", "Abandon Multiplayer Campaign".
- Save Select's hint labels read "Select" and "Main menu".
- The hosted campaign's abandon question uses the buttons "Keep campaign" and "Abandon campaign".
- Quit on Main and Save Select acts at once. Only B on Save Select, with no save open, asks
  "Quit the game?".
- Options puts Reduced motion under its own "Display" heading.
