# Design decisions

Agreed in design review on December 3, 2026, and revised on December 4 after the developer's
review (`revision-1.md` onward). They apply to every screen, including ones no board shows.

## Two styles, split by context

- **Out of battle** follows the game's `ui-style.md`, evolved: Alegreya Bold for titles and
  Source Sans 3 for everything else, the `bg` / `panel` / `accent` tokens, a 4-unit grid and a
  14-unit text minimum. See `tokens.json` → `outOfBattle`.
- **In battle** follows the v11 combat style: Fira Sans with Alegreya 800 titles, ally blue and
  enemy orange, 8-unit panel radius. The battle text floor is **12** (out of battle stays 14).
  Loss red as text on a chip or the enemy tint is `#FF8A8A`; labels on chips use the muted text
  colour `#B4BCC6`. See `tokens.json` → `combat`.
- Don't mix them. A battle overlay (pause, options, co-op panels) uses the combat style.

## Visual rules

- **No drop shadows anywhere.** Separate layers with the panel colour, a 1-unit border or a dim
  layer. Focus rings and background glows stay.
- **Background glow is a radial gradient, not a blur.** It's one `GradientTexture2D` (radial, two
  stops) behind the focal art. The recipe is in `ui-style-proposed-additions.md`.
- **Colour is never the only signal.** Every state pairs a colour with a shape, icon or word.
  That covers intents, objective tiles, seat colours, banners and Block.
- **Use art wherever a choice involves a unit, weapon, stop or heirloom.** Unit sprites appear in
  unit pickers, vote rows, swap chips, send lists and wielder lists. Weapons always show their
  32×32 art. Map stops and heirlooms show their icons.
- **Icons where they help.** Traits, heirlooms, menu actions, log types and objective lines carry
  an icon beside the text.

## Game facts the UI must hold

- Armies hold up to **8 units**.
- Weapons have **32×32 art**. Units have a Weapon, an Equipment slot and a **one-item Pouch**.
- A pouch holding a weapon offers **Swap weapon**, which ends the unit's turn. (The Sidearm trait's
  free swap is a weapon choice inside the attack forecast instead.)
- A pouch holding a usable item offers **Use item**, which ends the turn. It targets the user or an
  orthogonally adjacent ally through a target pick, and shows uses left ("no uses left" when
  spent). A **trinket in the Pouch is passive and has no Use.** Keys and lockpicks are spent
  through Use on a door or chest, not through the Pouch.

## Battle HUD

- **Turn and Darkness share one turn track.** Past turns are blue and the current turn is gold.
  Darkness turns are purple with a ☾ mark. Par has a gold right edge and a PAR label. The line
  below reads "N to par · Darkness turn X".
- On **Survive and Defend** maps the track marks the last turn END in teal, reads "N to hold",
  and the darkness counter reads "No darkness".
- **Targeting docks in the right column**, never floats. The forecast replaces Runes and Log, and
  the column widens to 330. With more than one target, "LB ‹ Target N of M in reach › RB" sits at
  the top of the panel.
- **The action menu is radial** and centred on the selected unit (CActionMenu). There are fixed
  directions: Attack up, Use top-right, Wait right, Rune bottom-right, Cancel down, Item
  bottom-left, Shove left, Demolish top-left, plus a **Staff** wedge for Block and heal staves
  (attack staves use Attack). Cancel stays in the ring.
  - Use covers doors, levers, chests, houses, shelves, braziers and passages. Debris and powder
    kegs are Demolish. Spark lights kegs from the rune bar.
  - After acting, a unit that can still move gets only Wait or a move.
  - Unavailable actions show greyed with a reason.
  - The centre stays clear and the unit keeps a gold outline.
  - Hold RT to fade the ring to 15% and see the map.
  - Attack is crossed swords, Demolish a pickaxe, Item a pouch, Use a hand.
- **Ally maps are on LT** (M on keyboard), co-op only and only with no unit selected. With a unit
  selected LT does nothing and its hint hides; in solo the hint never shows.
- **Log filtering lives in Combat options**, as checkboxes per type (Combat, Movement, Events,
  Effects), not as tabs on the log. The log shows "Showing … · Change in Combat options".
- **Banners fit on one line**, for example "1 still fighting".
- **The turn track** (component `TurnTrack`, every state on `HudScreen2TrackText`; text only since
  December 6, no cell track):
  - the heading "Turn N" with a phase chip: Player (blue), Enemy (orange), Darkness (purple);
  - before turn 1 the heading reads "Before turn 1" with a dark "Preparing" chip;
  - the par line reads "Par N", also past par (no red, no warning); a map with no par reads "No par";
  - the reinforcements line: "Player 2's reinforcements arrive in N turns" / "next turn" / "this turn";
  - the darkness line: "Darkness turn X", then "Next darkness wave in N turns" or "Next darkness
    wave at the end of this turn"; once the Darkness has arrived the whole panel turns purple
    (fill #28243A, border #7A5FBF);
  - hold maps read "N to hold" and "No darkness".
- **The HUD's columns** (canvas comments, December 4): the left column holds the turn track, the
  Objective panel, then the Log at the bottom. The right column holds Runes (one thin row of icon-only slots, up to six; past four they shrink from 28 to 20) on top,
  then the unit panel, the Tile panel and End Turn at the bottom. While targeting, the forecast
  takes the right column. **The Log is collapsible and starts collapsed**: a one-line bar showing
  the latest entry. View / L opens it, and Combat options can start it open. Its filter row stays
  at 12 px.
- **The unit panel** sits under Runes whenever a unit is selected or under the cursor. From the
  top:
  - the sprite (a redesign addition: the game shows none) and the name, with the state word on
    the same line, right-aligned. "Has acted" is the only state word. There is no class line;
  - an "Enemy" chip for an enemy, or the owner ("Player 2's unit") in co-op;
  - HP with `HpBar` (10-HP segments, Block after the HP, the shield and count beside the bar);
  - Stance with `StanceBar`, the same length and height as the HP bar, then "Stance 2 / 3";
  - the effective combat stats (DMG, HIT, CRIT, AS; DEF, RES, MOV), with weapon and bonuses
    applied (a canvas comment). The base stats (MGT, SPD, DEF, RES, CON, MOV, in the game's
    order) are on Unit detail only;
  - the weapon line, "Simple Lance · Dmg 7 · Hit 80 · Rng 1", with its Default tag. No weapon icon
    until weapon art exists;
  - "Stowed: …" and "Pouch: …" when the unit holds them;
  - "Haunted · Can't gain Block" when that applies;
  - Details (L3 / Ctrl), which opens Unit detail. Details never takes focus.
- **The Tile panel** is the `TerrainCard` component (every state on `TerrainCards`): the terrain's
  name from the data, then the objective or Use icon, with the occupant or "Empty" on the right;
  the terrain bonus as stat capsules (Avoid, DEF, RES; a stat at 0 gets none); then, while Combat
  options › Tile hints is on, a hint box led by the same icon with one line of rule. Use objects
  (levers, chests) are soft blue (#8FB8FF), grey once used.
- **The heirloom and curse bar** is one component (`HeirloomBar`), the same in battle and in every
  out-of-battle run header, where it reads "R3" (H). In battle it floats at the map's top-left: "RS ←" (H), heirlooms, a divider,
  then curses, square and purple, in and out of battle. Heirloom counters sit as a small badge on
  the icon (War Ledger "7"). **The Saved indicator** floats at the map's top-right, an opaque pill
  40 tall on the heirloom bar's line. A failed save shows "Save failed (‹reason›). Your last save
  is kept." in its own chip in the loss style, wrapping from 300 wide; it stays until the next
  good save.
- **The hint bar** shows the bindings as built, per stage (`HudScreen2Hints`), one hint per
  button. In idle and move, ☰ reads "Hold: End turn" (it fills while held, 600 ms) and B / Esc
  read "Pause"; there is no Menu hint. The idle row is Move, Select, Units (LB / RB), Hold: End
  turn, Pause, Runes, Info, Danger, Log, Heirlooms (RS ←), Scroll and Fast; Maps is added in
  co-op. The forecast row is A Confirm, X Weapon, LB / RB Target, B Back. The swap window reads
  ☰ "Hold: Start" (T "Start"). Short labels: Info, Danger, Target, Weapon, Fast, Skip, Start,
  Maps. At 884 the bar leaves hints out in the game's set order.
- **The co-op bar** sits right of the hint bar in co-op (372 wide; the hint bar keeps 884). It
  holds two buttons: "Maps · Yours" ("Maps · Player 2" on a teammate's map, with " · Aid called"
  while a teammate calls), and "Call for aid" ("Lower the call" once raised), shown only on your
  own map. Neither takes focus. Each map's state is on the Maps panel's rows.
- **The focus ring in battle** is a 2-unit `accent` border on the focused control, such as a rune
  slot. Details never takes focus.
- **End Turn** is written in capitals. It fills while ☰ is held and keeps "2 units can still
  act" under it (P24 question 126).
- **Colour tokens** for warnings: dark text on gold is `combat_screen`; a warning panel is the
  panel fill with a `combat_loss` border. (The turn track's cell tokens went with its cells.)
- **Floating layers:** the swap window and the battle message float over the map's top edge.
  While a panel is open, the panel area is 330 wide over the map's right edge.

## Units and detail

- **Block shows as a plain chip** ("Block 3"), option A. The map token shows Block as a pale shield
  badge, with a striped HP outline in the striped mode.
- **Empty slots are shown, not hidden.** For example "No prefix", an empty Equipment slot or an
  empty Pouch.
- The bonus view shows prefix bonuses in gold and gear bonuses in blue, on a fixed grid aligned
  with the base stats. The stance bar stays.

## Co-op seats

- Seat 1, the host, uses the blue combat palette. Joining players' units use seat colours:
  - seat 2 green #5BD98A / #8EE6AE
  - seat 3 pink #E486F5 / #EFA9FA
  - seat 4 yellow #F2E66B / #F7EE9A
- Out of battle uses the style guide's seat colours: #1f5ae0, #4be37a, #e486f5, #fff06a.

## Enemy intents

- There are **six intent icons**, from `enemy_intent.gd`: Attack (red ✕), Heal (green +), Guard
  (battlement, never the Block shield), Advance (»), Use object (hand) and Signature (gold
  four-point star; the bolt belongs to Bonus turn).
- The tooltip leads with the intent icon and action line. Extra lines stack below it: object
  glyph, "Also use ‹move›", "Sing ‹song›", "Could defeat …". The target rule comes last, in muted
  grey with its own glyph.
- The **turn-order number sits on the intent line**, not the chip, and intents with no line (Wait,
  Regroup, heal itself) have no number. Chip markers: song marker, move-preview tint and the
  "changed by your move" tint.
- Tooltips use the enemy's name as the heading and the target rule as the last line. No "Has
  Block N" line, no pin, no friendly-fire or plan-reason lines.
- The skull, double chevron and moon markers, and the speed bonus, come **after** this redesign.
  They live on a sheet titled "Later".

## Objectives and tiles

- The objective panel uses the **exact headings and lines from `objectives.gd`** for all six
  objectives, plus the reinforcement lines. Rout shows "Enemies left: N" with no pip bar.
- Tile overlays:
  - Seize: gold, solid edge, flag
  - Defend: teal, double edge, shield with a star
  - Defend with an enemy on it: red, with "!"
  - Reinforcement: orange hatch and a horn, with a "Turn N" chip when a wave is due
  - Closed reinforcement point: grey, struck through, reading "Closed" (never "Closed by ‹unit›")
- When a unit stands on a tile, the tile icon moves into the unit's badge column.
- Leaders get a gold outline and a crown. Bosses get a heavier double outline and a crown on dark
  red.
- The HUD's Tile panel names the objective tile under the cursor and its rule (the hover text
  that was missing).
- Draw order, bottom to top:
  1. terrain
  2. objective overlay
  3. move and attack range
  4. path and cursor
  5. units
  6. intents and floating text

## Rules from the developer's review (December 4)

These come from the game's code and data. Apply them on every board.

- **Exchange order:** the attacker's strike, then the defender's counter (if its weapon reaches and
  it isn't a staff; it comes whether the strike hit or missed, and is cancelled only when the
  defender is Exposed before its turn), then the faster unit's bonus turns. A second hit is
  usually a bonus turn, labelled "↳ Bonus turn", and needs an Attack Speed gap of 4 or more.
- **Armor is one pool per exchange.** Exposed allows crits; it doesn't remove armor.
- **Darkness damage skips Block,** crit and Mitigation, never costs Stance, and goes straight to HP.
- **One item pick per won combat,** drawn from Common, Uncommon and Rare only.
- **Enemies are never greyed in the player phase.** A unit greys as "has acted" only in its own
  side's phase.
- **Default weapons can't be moved.** They show greyed with a "Default" tag, and can't be carried,
  swapped, stowed or scrapped. A weapon placed over a default covers it.
- **Equipment fits any unit.** Only weapons are restricted by who can wield them.
- **The convoy is N / the army's max size** (one item per slot of the seat's max army size), so
  beside "Army 4 / 4" it reads "Convoy 3 / 4". Armies have 4 to 8 units; every army screen works at
  4 and at 8 rows.
- **Use the game's exact text,** capitals included ("Save & Quit", "Drink Deep", "Leave Match").
- **No Start screen.** The game boots to Main with the last save open. Main has Change save (opens
  Save Select) and Quit. On Save Select, B returns to Main while a save is open and asks to quit
  when none is. Save Select shows on its own only when no save can be opened.
- **Main shows Continue run and Abandon run while a solo run exists, New run only when none does,**
  and Resume Campaign / Abandon Multiplayer Campaign when the save hosts a co-op campaign.
- **B on Main opens Save Select,** as Change save does; Save Select's B comes straight back. B never
  quits and is never dead. Main's hint bar shows it as "B Change save" (Esc on the keyboard).
- **Dialog buttons name the action:** Keep run / Abandon run, Cancel / Delete, Cancel / Quit. Titles
  and questions are the game's: "Abandon Run", "Delete Save" ("Delete save N? This can't be
  undone."), "Quit the game?".
- **Continue after a failed load stays pressable,** with focus on it; some failures pass on a
  retry. The error line stays under the menu.
- **The hosted-campaign card** (Main and Save Select) lists each player's name and commander, and
  nothing more per teammate.
- **One Ready control everywhere:** a plain button in the button style, never a switch and never
  greyed (the co-op vote's "Ready (vote first)" is the one exception). It reads "Ready", then
  "Not ready" to take it back (Y, or R on the keyboard). The game moves on once everyone is Ready.
  Only solo Loading reads "Continue". Loading rows go "Loading 72%", "Done", "Ready".
- **Commanders can be shared.** More than one player can choose the same commander. The lobby's
  picker marks other players' choices (seat pip and name on the carousel card, "Also chosen by
  ‹name›" under the portrait) but never blocks them. With two or more choosers the card reads
  "N players" and the chip names each one.
- **Waiting for players:** each row reads "Waiting for ‹name› · m:ss". There is no separate
  Reconnecting row. The host gets one Remove button, for the player who has waited longest, once
  that player has waited 120 s. No note explains it: the button appearing is the signal. The host leaves with "Save & Quit"; a client with "Leave Match".
- **Campaign map floors:** floor 1 is Combat, 6 and 12 are all Key combat, 9 is all Treasure, 17 is
  Camp and 18 is the Boss. No Key combat comes before floor 6, a rolled Key combat never follows
  another, and none sits under a fixed Key floor, so floors 5, 7, 11 and 13 have none. Any
  example map follows this.
- **The host closing the lobby is a status line, not a dialog.** The screen returns to Host and
  Join, and its status line reads "The host closed the lobby."
- **The quiet road is its own screen,** with the run header and heirlooms, and Continue.
- **The Team panel lists teammates only** (not your own seat). Each row reads "Player 2 · Gold 138 ·
  Army 4 / 4", then that player's commander and army sprites, heirloom bar and note. Close is at
  the end.
- **Unknown stops** are usually an event, but can be a fight, a shop or a treasure, or a quiet road
  ("The road is quiet. Nothing happens here.").
- **Co-op vote:** players who haven't voted take the host's vote before the draw, so shares count
  every seat ("3 of 4 · 75%"). Non-voters read "hasn't voted · Ready, follows the host's vote".
  The host can't Ready before voting ("Ready (vote first)").
- **Co-op menu:** in co-op, ☰ opens "Menu" and the game keeps running. The host's Save & Quit
  asks first. A client gets Resume, Options, Leave Match and Forfeit. With no run, the last
  button reads "Quit to Menu".
- **Options:** volume plays as it changes but is kept only on Apply.

## Settled from the game's code (December 4, revisions 1 to 3)

These `open-questions.md` items are answered by the game as it is. Paths are inside
`bandit-bash/`. Where a string has a reason in brackets, the reason is Godot's own error text
(`error_string()`), such as "File corrupt", "End of file", "File already in use", "File:
Permission denied", "Can't open file" or "Can't write file".

- **Abandon run (5):** the dialog is titled "Abandon Run" and reads "Abandon this run? It counts
  as a loss and can't be undone." For the hosted campaign it reads "Abandon this multiplayer
  campaign? It counts as a loss for you, and nobody can resume it. This can't be undone."
  Afterwards the status line reads "Run abandoned and saved to the archive." ("Campaign …" for
  the hosted one), "Run abandoned. It couldn't be saved to the archive." or "Couldn't abandon it
  (…)." Source: `ui/screens/main_menu.gd:96-137`, `ui/screens/main_menu.tscn:100-102`. The
  buttons read Keep run and Abandon run (P24 question 87). This is the line to build: the
  MainAbandon board still shows Claude Design's own ("The Serjeant's run on floor 7 ends. It
  can't be continued."), which answers question 40.
- **Delete save buttons (7):** the dialog is titled "Delete Save" over "Delete save 2? This can't
  be undone." Source: `ui/screens/save_select_screen.gd:157`,
  `ui/screens/save_select_screen.tscn:61`. The game uses the engine's OK and Cancel; in the
  redesign the buttons name the action, Cancel and Delete (P24 question 87).
- **Error lines (8):** "Couldn't open save 1 (…).", "Couldn't delete save 2 (…).", "Couldn't
  load the run (…). You can abandon it.", "Couldn't load the campaign (…). You can abandon it."
  and "Couldn't start the run (…)." Source: `ui/screens/save_select_screen.gd:150, 166`,
  `ui/screens/main_menu.gd:87, 112`, `ui/screens/new_run_screen.gd:56`.
- **A solo run and a hosted campaign together (9):** yes. They are separate slots of one save
  file, so Main shows Continue Run and Abandon Run (no New Run) and also Resume Campaign and
  Abandon Multiplayer Campaign. Save Select's card lists both. Source:
  `ui/screens/main_menu.gd:71-78`, `scripts/autoload/save_service.gd:337-348`,
  `ui/screens/save_select_screen.gd:82-84`.
- **Host Resume Lobby (11):** it replaces Host Lobby. It is the same button, and in a resume
  lobby the code field and Friends' games are hidden. The title reads "Resume Campaign" and the
  status line reads "Host a lobby, then invite the campaign's players." A resume lobby opens only
  from Main's Resume Campaign. From Main's Multiplayer, a save that hosts a campaign greys Host
  Lobby with "This save file already hosts a campaign. Resume or abandon it from the Main Menu."
  Joining still works. Source: `ui/screens/lobby_screen.gd:157-172, 355-361, 381, 484-486`,
  `ui/screens/main_menu.gd:103-115`.
- **Lobby errors (12):** the version check reads "That lobby runs game version 0.1.1; you have
  0.1.0." A failed join reads "Could not join that lobby. Check the code and try again." (Steam
  reports a full lobby this way too.) A bad code reads "Enter a valid lobby code first." The
  host's refusals read "The host runs a different version of the game.", "The host runs a
  different build of the game.", "This campaign belongs to other players.", "You're already in
  this lobby." or "The host refused the join." When the host closes the lobby, the screen goes
  back to Host and Join and its status line reads "The host closed the lobby."; there is no
  dialog. Source: `ui/screens/lobby_screen.gd:199, 309-335`, `scripts/net/lobby_admission.gd:74-84`.
- **Steam not available (13):** "Steam is not available. Open Steam, then restart the game." It
  is the status line; Host Lobby and Join are greyed and Friends' games is hidden. Source:
  `ui/screens/lobby_screen.gd:352-361, 443-444`.
- **Resuming without everyone (14):** the host can't. Resume Campaign stays greyed until every
  player of the campaign has joined and everyone is Ready. The status line reads "Waiting for
  every player of the campaign to join." Source: `ui/screens/lobby_screen.gd:409-414, 487-492`.
- **The lobby's commander picker (15):** it is the same `CommanderPicker` scene as New Run, so it
  shows the same details; only its button reads "Choose". While you are Ready the commander
  can't change: "Take back Ready to change your commander". Source:
  `ui/screens/lobby_screen.tscn:8, 168-171`, `ui/screens/new_run_screen.tscn:41`,
  `ui/screens/lobby_screen.gd:58, 277-284`.
- **Waiting errors (16):** the host's Save & Quit failing reads "Couldn't save (…). The game was
  not closed." Remove failing reads "Couldn't remove Player 2 (…)." with the run's reason, or
  "Player 2 left the run but is still waited for." Source: `ui/net/seat_wait_overlay.gd:156-183`.
- **Waiting text (17):** "The game is paused until everyone is back." is the game's own line,
  shown to the host and clients alike, and under "Connection lost" too. Source:
  `ui/net/seat_wait_overlay.tscn:44-48`. The host's note about Remove is dropped: the Remove
  button appearing is the signal (P24 question 94).
- **Keyboard Pause out of battle (18):** Esc, with nothing to back out of, as in battle. Source:
  the plan's Bindings (`docs/plans/2026-12-03-ui-redesign.md`, Out of battle);
  `ui/common/pause_menu.gd:28-31`.
- **The quiet road (20):** its title is the stop's name, "Unknown", in the panel and the header.
  Its button reads "Continue" solo; in co-op it is the Ready toggle, with Team and each seat's
  Ready row. With the game's current events it never shows in play, because only the shrine has
  an eligibility rule. Source: `ui/campaign/node_placeholder_screen.gd:14-21, 82-95`,
  `ui/campaign/campaign_map_view.gd:36-45`.
- **"Voted, not Ready" (21):** there is no such string. A seat's line shows its vote alone ("Floor
  8 · Armory", or "hasn't voted"); a Ready seat adds "· Ready, locked" or "· Ready, follows the
  host's vote". After the draw, a follower's line reads "Floor 8 · Armory (followed the host)".
  Source: `ui/campaign/route_vote_status.gd:94-99, 124-128, 172-174`.
- **The Team panel (22):** it is titled "Team" and has one row per teammate; your own seat isn't
  listed. A row reads "Player 2 · Gold 138 · Army 4 / 4" (the army against its max), with that
  player's heirloom bar under it and a note: "No heirlooms yet.", "Not in this run." or the
  screen's own, such as their Camp choice. Close is at the end. Source:
  `ui/campaign/team_panel.gd:14-19`, `ui/campaign/teammate_row.gd:85-139`,
  `ui/campaign/team_panel.tscn:50, 62`. The game's rows show no commanders or sprites; the
  redesign adds the commander and army sprites to each row (P24 question 95).
- **Co-op menu wording (23):** the host's question reads "Save and end the match for everyone?
  Every player goes back to the main menu, and the run resumes from this save in the lobby." with
  Stay and Save & Quit. A client's Forfeit asks "Forfeit the run? You leave it for good and your
  units leave with you; the others play on. The run is archived as forfeited." with Stay and
  Forfeit. Once confirmed, the dialog closes: the menu's status line reads "Forfeiting..." with
  Forfeit greyed, or "Couldn't forfeit: ‹reason›." with the reason the host's refusal gives
  ("no run" when there is no session). A failed save reads "Couldn't save (…). The game was
  not closed." solo, and "Couldn't save (…). The match goes on." for the host after its
  question. Source: `ui/common/pause_menu.gd:85-87, 457-513`, `ui/common/pause_menu.tscn:88-99`,
  `ui/common/menu_confirm.gd:51`, `scripts/campaign/forfeit_command.gd:52-57`.

## Settled from the game's code (revision 4)

These answer `open-questions.md` 33 to 41 from the game as it is. Paths are inside
`bandit-bash/`. Where a Battle HUD rule above differs from the game, the game's version is here,
with the P24 question in `docs/plans/decisions/P24-ui-redesign.md` that decides the redesign.

- **Hint labels (33):** in idle and move, ☰ reads "Hold: End turn" and B (Esc) reads "Pause":
  one hint per button. In the swap window ☰ reads "Hold: Start" and T "Start". The other labels
  are "Info" (L3, Ctrl), "Danger zone" (R3, R), "Runes", "Log", "Heirlooms" (RS ←, H), "Scroll",
  "Units" (LB / RB in idle), "Target" (LB / RB while targeting), "Weapon", "Fast", "Skip",
  "Maps", "Move", "Select", "Confirm" and "Back". The idle row also lists Move, Select, Units,
  Heirlooms, Scroll and Fast. Menu has no keyboard key: Esc is Back, then Pause. Find and the
  forecast's Details aren't built yet. Source: `ui/battle/hud/control_hint_bar.gd:215-250`,
  `ui/battle/battle_controller.gd:440-451`, `project.godot` (`open_menu`, `ui_cancel`). The
  boards' "☰ Menu" and "Hold ☰ End turn" as two hints, "Esc Menu", "Detail", "Danger" and
  "Targets" are P24 question 120.
- **Turn track text (34):** "Before turn 1 · par N" is the game's. "Next darkness wave in 1
  turn" never shows: at 1 the line reads "Next darkness wave at the end of this turn" ("Darkness
  arrives at the end of this turn" before it arrives). The game's other lines are "Turn N of par
  P", "Turn N" on a map with no par, "Darkness arrives in N turns", "Next darkness wave in N
  turns" and "No darkness on this map". Past par the turn shows on the warning chip. "Par turn",
  "No par", "N over par" and "Darkness turn X" have no game string. Source:
  `ui/battle/hud/turn_counter.gd:25-31, 50-60`, `ui/battle/hud/darkness_counter.gd:25-37,
  45-54`. P24 question 121.
- **Curses and counters (35):** there are ten curses: Brittle Guard, Clouded Sight, Cursed Blood,
  Haunted, Heavy Pack, Hunted, Ill Omen, Leaden Boots, Shaken Footing and Short Wick. All ten
  share one stand-in icon, `assets/sprites/heirlooms/curse.svg`. The bar draws a curse as it
  draws an heirloom, on a circle, with its symbol in `danger`. An icon's badge is its count
  toward its period, else its uses left. War Ledger counts toward every 10th, so "7" is right.
  Source: `data/curses/*.tres`, `ui/common/heirlooms/heirloom_icon.gd:14-18, 81, 157`,
  `ui/common/heirlooms/heirloom_view_model.gd:105-111`, `data/heirlooms/war_ledger.tres`. The
  boards' square purple curse is P24 question 122.
- **The unit panel (36):** it shows the name; an "Enemy" chip for an enemy, or the owner ("Player
  2's unit") in co-op; "Has acted" once the unit has acted; "HP 32 / 40" with a bar; "Block 3 ·
  Stance 2 / 3", with " · Can't gain Block" added under Haunted; the stats in the order MGT,
  SPD, DEF, RES, CON, MOV; the weapon line "Simple Lance · Dmg 7 · Hit 80 · Rng 1" with its
  Default tag; "Stowed: …" and "Pouch: …" when the unit holds them; and Details. It shows no
  sprite, class line, level or XP. Details never takes focus, so A stays with the board. Source:
  `ui/battle/unit/unit_panel.gd:14-73, 128-149`, `ui/battle/unit/unit_panel.tscn:18-122`,
  `ui/battle/hud/hud_view_model.gd:28-35`. The boards' class line, state words and layout are P24
  question 123; the focus ring on Details is 124.
- **Terrain names (37):** the Tile panel's heading is the terrain's name from the data, in title
  case: Plain, Floor, Road, Short Grass, Castle Gate, Throne and so on. "Road" is one; "Gatehouse
  floor" and "Village square" are not. An objective tile is a mark over its terrain, so a Seize
  tile is headed by its terrain, such as "Floor". The bonus shows as capsules (December 6: Avoid,
  DEF, RES, zeros hidden), and an empty tile reads "Empty". Source: `data/terrain/*.tres` (`display_name`),
  `ui/battle/board/tile_info.gd:28-39`.
- **The co-op bar (38):** it holds two buttons. "Maps · Yours" names the map viewed ("Maps ·
  Player 2" on a teammate's), with " · Aid called" while a teammate calls for aid. "Call for aid"
  ("Lower the call" once raised) shows while the seat's own map is fought. Neither takes focus.
  Each map's state ("Turn N", "Won on turn N", "Frozen", "Calls for aid") is on the Maps panel's
  rows, not the bar. Source: `ui/battle/coop/coop_bar.gd:14-32, 55`,
  `ui/battle/coop/aid_button.gd:25-28`, `ui/battle/coop/map_status_row.gd:26-31, 123-130`. The
  boards' seat chips are P24 question 125.
- **The Team rows' note (39):** on the campaign map the note is the teammate's vote, "Voted for
  Floor 8 · Armory." or "Hasn't voted.", then any swap sentences ("Proposed their ‹unit› for
  ‹unit›.", "Swapping their ‹unit› for ‹unit› next combat."). "No heirlooms yet." comes first when
  they hold none, and a seat not in the run reads "Not in this run." Other screens pass their own
  note, such as the Camp's choice. The note holds no Ready state. Source:
  `ui/campaign/campaign_map_screen.gd:308-321`, `ui/campaign/swap_text.gd:147-164`,
  `ui/campaign/teammate_row.gd:83-106`, `ui/campaign/route_vote_status.gd:194-198`.
- **Abandon Run's line (40):** the game's, as in (5) above: "Abandon this run? It counts as a
  loss and can't be undone."
- **The Saved indicator (41):** it reads "Saved" for 2 seconds after each checkpoint save, then
  clears. In battle the checkpoint is the end of each player phase (and a frozen map's restart),
  so it shows as the enemy phase begins. A failed save reads "Save failed (‹reason›). Your last
  save is kept." and stays until the next good save. The 2 seconds is marked as an assumption in
  the code. Source: `ui/common/save_indicator.gd:13-41`, `ui/battle/battle_screen.gd:443-457`,
  `scripts/sessions/combat_encounter.gd:1560-1564`.
- **Where the rules above differ from the game:** the Battle HUD's hint labels (120), turn track
  lines (121), curses (122), unit panel (123), focus ring on Details (124), co-op bar (125) and
  the End turn button's fill (126). Also "The quiet road is its own screen … and Continue": its
  title is "Unknown", and in co-op it has the Ready toggle (20).

## Buttons

☰ is Menu on Xbox and Options on PlayStation. It is its own button, no longer Back. Every board
shows the Xbox hint bar in the frame and a keyboard hint bar under it.

**Battle**

| Action | Pad | Keyboard | When |
|---|---|---|---|
| Back | B | Esc | — |
| Pause | ☰ tap | Esc, with nothing to back out of | — |
| End turn | hold ☰ | T, or hold T to skip the question | idle; the hint fills while held |
| Start battle | hold ☰ | T | the swap window |
| Units / targets | LB / RB | Q / E | — |
| Find | Y | G | idle and move |
| Details | Y | Tab | the forecast |
| Runes | X | V | idle and move |
| Next weapon | X | C | the forecast |
| Unit detail | L3 | Ctrl | on the hint bar |
| Danger zone | R3 | R | — |
| Event log | View | L | — |
| Heirloom bar | RS ← | H | — |
| Log scroll | RS ↑ ↓ | PgUp / PgDn | — |
| Skip | LT | X | during playback |
| Ally maps | LT | M | co-op only, no unit selected; hidden in solo |
| Fast forward | hold RT | hold F | during playback |
| Peek | hold RT | hold F | in the action menu |
| Intent description | RT press | I | the enemy under the cursor |
| All controls | ☰, then Controls | F1 | — |

**Out of battle**

| Action | Pad | Keyboard | Where |
|---|---|---|---|
| Ready / Not ready | Y | R | co-op screens |
| Team | X | Tab | — |
| Compare | X | C | Armory, item pick; a screen never has both Team and Compare |
| Army | L3 | U | campaign map |
| Heirlooms | R3 | H | campaign map |
| Tabs and commander carousel | LB / RB | Q / E | — |
| Start run | ☰ tap | — | New Run |
| Apply | ☰ tap | — | Options |
| Pause | ☰ tap | — | run screens |

On Save Select, Main, Lobby and Loading, ☰ does nothing. Send units keeps A on its Send button.
Stops on the campaign map move with ◀ ▶ only. Event options have no number badges.

## Steam Deck (1280×800)

The UI is laid out on 1280×720. At 1280×800 the run bar and hint bar stay at the screen edges
and the extra 80 units go to the space between them; in battle the map shows 80 more units.
`png/deck-1280x800/` holds a render of each revised board at that size.

## Revision 5 (December 5)

**Events (group 4)**
- Event text is the game's: options read "Drink Deep", "Pour It Away", "Take a Volunteer", "Pay
  the Toll" and so on, with their own body lines. Options carry no number badges.
- An option that can't be chosen stays in the list, greyed, with its reason: "Can't choose: needs
  40 gold." In co-op the reason names the seat ("Can't choose: Player 3 needs 30 gold.").
- An option that needs a choice says which on its right: "Pick a unit", "Pick a weapon" or
  "Choose where it goes". The pick is its own step with Back.
- A new item goes where the player chooses: a unit's slot or the convoy. There is no "To convoy"
  chip.
- Default weapons are listed with their tag; Infuse can pick them.
- When every rune slot is full, the rune step reads "Every rune slot is full…".
- The outcome shows the option's own text for now, then what changed (stat changes, items and
  where they went, gold, curses, recruits). Keywords have tooltips. Solo ends with Leave, or Fight
  when a surprise combat is pending; co-op ends with the Ready button ("Ready to fight" before a
  fight).
- Co-op shows the vote shares as on CoopVote. After the draw it reads "The team drew Fight" and "2
  of 2 votes were for it"; the other options read "Can't choose: the team drew another option."
- A recruit into a full army asks who makes room, then hands over the leaving unit's items:
  Recruit, Convoy or Scrap for each, with Best fit, Confirm and Back. Recruit is greyed when the
  recruit can't use the item.
- The run header reads "Army N / M", "Convoy N / M" (its max is the army size) and "Co-op · N
  players" in co-op. Pad hints: ✥ Move, A Choose, R3 Heirlooms, ☰ Pause; co-op adds X Team and Y
  Ready.

**Out of battle**
- Main shows "Continue Run", "Abandon Run", "New Run", "Resume Campaign" and "Abandon Multiplayer
  Campaign". Save Select is titled "Select a Save", and its hints read Select and Main menu.
- Quit acts at once on Main and Save Select. Only B on Save Select with no save open asks "Quit
  the game?".
- Options has its own "Display" heading, with Reduced motion under it.
- A seat's line on CoopVote shows its vote and, when Ready, "· Ready, locked" as text, not chips.
  There is no "· host" suffix. When a floor has two stops of one type, each share row and its map
  stop carry a position cue ("left", "right").
- The quiet road (Unknown) in co-op has the Ready button, Team, and each seat's Ready row.
- In-battle waiting (SeatWait): focus starts on Save & Quit (a client's Leave Match), never on
  Remove. ☰ / Esc open the pause menu over it.
- **HP bars everywhere are split into 10-HP segments** (December 6): a divider every 10 HP of the
  unit's max HP, so a 40 HP unit has four segments and a 23 HP unit two and a bit. In the game,
  draw the dividers at multiples of 10 HP over the whole bar (fill and empty), in the panel's
  background colour, 2 px (1 px at token scale). XP bars are not split.
- **Block never wraps** (December 6): Block is drawn after HP on the same scale. The bar is max HP
  long, or HP + Block when that is larger; the 10-HP segments shrink to fit. Forecast numbers show
  HP + Block together ("30 → 22"), with the current Block on the shield beside "HP".
- **Forecast changes flash, never stripe** (December 6): the part of a bar a forecast changes (HP or
  Block lost, Block gained, Stance lost, Darkness damage) is drawn solid and pulses its opacity
  (1 → 0.25, 1 s loop); a Stance point a hit only may break pulses at 55%, 1.6 s. Reduced motion
  holds it still at 55%.
- **One HP bar and one Stance bar** (December 6): `HpBar` and `StanceBar` are the reference, drawn
  on `BarsReference`. The HUD uses them; the forecasts, tokens and Unit detail follow the same
  rules and move onto the components as they are next touched.

## Canvas comments (December 6)

The full list, board by board, is in `revision-5.md` › "Adjustments from canvas comments". The
rules that apply everywhere:

- **Chips go on the bar, not under it.** Defeated / Destroyed (red), Broken (amber, Stance bar)
  and Blocked (pale blue) are 15 px chips centred on their bar. In forecasts every bar sits in a
  16 px slot, so a chip never moves anything.
- **Forecast columns line up.** Every row above the bars has a fixed height, so the two units'
  HP and Stance bars are always level, whatever each column holds.
- **Forecast rows are `ExchangeRow`s:** arrow boxes pointing the way the action goes, no unit
  names, one effect pill at most, the value at the tip, content 24 px from both edges.
- **Panels don't flash numbers;** only the changed part of a bar flashes. Map tokens flash their
  expected HP number.
- **Tile hints are optional** (Combat options › General › Battle › Tile hints, default On). With
  hints off, the icon beside the terrain name still says what the tile is.
- **Prototypes on the Ideation page are not to be built** unless approved: the squares and dots
  turn tracks, the combined turn and objective panel, detailed map units.

## Settled from the game's code (revision 5)

These answer `open-questions.md` 56 to 85 where the answer is a fact about the game, checked when
revision 5 and its December 6 update were taken in (December 7). Paths are inside `bandit-bash/`.
Design and wording calls are P24 questions 190 to 217 in `docs/plans/decisions/P24-ui-redesign.md`.

**Events (56 to 65)**

- **Event bodies (56):** the Dark Goblet's reads in full "A goblet is resting on a stone pedestal,
  its surface pulsing with a faint crimson glow. As you draw near, a whisper curls through the air
  like smoke: “One sip, and strength beyond mortal limits will be yours.”" The Mercenary Camp's is
  "A band of sellswords for hire." and the Bandit Toll's "Brigands block the road." There is no
  Wayside Shrine or Forgotten Chapel. The 13 events are The Black Altar, Broken Shrine of Valor,
  Cavern of Echoing Steel, The Clockwork Hermit, Cursed Hoard, Dark Goblet, Festival of Embers,
  Frozen Armory, Ghastly Library, Mercenary Camp, Mirror of Doubt, The Whispering Oak and Bandit
  Toll. Source: `data/events/dark_goblet.tres:55-56`, `mercenary_camp.tres:63-64`,
  `bandit_toll.tres:50-51`.
- **Option texts (57):** Infuse: "A chosen weapon gains "Hit dealt: heal 2" and +2 weight."; Pour
  It Away: "Gain the Cleansed Goblet." (no "(unique trinket)"); Drink Deep: "A chosen unit gains +2
  MGT and loses 4 max HP, permanently."; Take a Volunteer: "Recruit a unit with no prefix, for
  free, and take a minor curse."; Pay the Toll: "Each player loses 30 gold."; Fight: "A surprise
  standard combat for the whole team, each on their own map, with normal rewards."; Intimidate:
  "The bandits flee and leave their loot: each player gains 40 gold and a minor curse."; Offer a
  Prayer (Broken Shrine of Valor): "One fallen unit returns at critical health (10% of max HP, at
  least 1)." There is no "Hire a Veteran": the Mercenary Camp's option is "Hire the Best" ("Pay 50
  gold: recruit a unit with a +1 or +2 prefix, at the army's average level."). Source:
  `data/events/dark_goblet.tres:23-24, 36-37, 46-47`, `mercenary_camp.tres:27-28, 38-39`,
  `bandit_toll.tres:20-21, 30-31, 40-41`, `broken_shrine_of_valor.tres:22-23`.
- **The steps' own lines (57):** the game has no "Pick a unit", "Pick a weapon" or "Choose where
  it goes" tags. The pick asks "Drink Deep: which unit?", "Infuse: which weapon?" or "Offer a
  Prayer: which fallen unit returns?", and placement asks "Where does it go?". Source:
  `ui/campaign/events/event_screen_model.gd:140-148`, `ui/campaign/placement_panel.gd:152`.
- **Keywords (59):** MGT's entry reads "Might: adds to weapon damage and to staff healing and
  Block." No key opens a keyword. A mouse hovering a keyword shows its tooltip; keyboard or pad
  focus on a card shows one column with every keyword on that card until focus leaves. Source:
  `data/keywords/keyword_glossary.tres:146-151`, `ui/common/text/effect_text.gd:18-24`. The
  boards' Y (K) Keyword is P24 question 213.
- **Infuse on a default (60):** the weapon pick lists a unit's default first, with its tag, and
  it can be chosen. Infusing it makes it a real item in the Weapon slot (an infused Basic
  weapon), so from then on it is an item like any other. The drafted note "They still can't be
  moved" is wrong. Source: `event_screen_model.gd:458-477`,
  `scripts/events/outcomes/item_modification_outcome.gd:14-24, 85-100`.
- **A full Pouch (61):** a unit is never greyed for a full slot. Placement offers "Equip on
  ‹unit›, replacing ‹item›", then asks "What happens to ‹item›?" with "Send ‹item› to the convoy
  (N / M)" or "Scrap ‹item› for N gold". A unit is greyed only when it can't wield the weapon
  ("(can't use it)"). Source: `scripts/campaign/item_placement.gd:17-18, 146-160, 236-249`,
  `placement_panel.gd:166-211`.
- **The rune discard (62):** the option card reads "Every rune slot is full: you discard one for
  it." and the step asks "Every rune slot is full. Which rune is discarded for the new one?", one
  "Discard ‹rune›" per slot. There is no way to keep the runes but Back, which returns to the
  options. A seat has exactly three rune slots, and nothing adds more. Source:
  `event_screen_model.gd:66, 362`, `ui/campaign/events/event_panel.gd:271-280, 556`,
  `scripts/campaign/seat_run.gd:29-30, 273-277`.
- **Hand-over (63):** the leaving unit's default weapon is no item, so it has no row and leaves
  with the unit, as drawn. Each item gets Recruit (Revived for a revive), Convoy or Scrap. Best
  fit puts an item on the recruit when the recruit can use it and the slot is empty, or when the
  item it displaces can still go to the convoy; then the convoy while it has room; then Scrap.
  Source: `scripts/content/unit_instance.gd:97-102`, `scripts/campaign/run_operations.gd:213-230`,
  `scripts/campaign/guildhall.gd:30-38`, `scripts/events/event_hand_over.gd:138-164`.
  EventRecruitHandover gives the Fighter an Ash Spear, but a Fighter wields only axes
  (`data/units/fighter.tres:48`); the example needs an axe or another unit. The Ash Spear's values
  on EventPickWeapon are right (`data/items/weapons/lance/ash_spear.tres:9-20`).
- **Revive (64):** the fallen are kept in the order they fell, with their items and level. The
  floor a unit fell on isn't kept. A revived unit returns at 10% of its max HP (at least 1), at
  its level. Source: `seat_run.gd:79-80`, `unit_instance.gd:38-88`,
  `scripts/events/outcomes/revive_outcome.gd:18, 28-32, 54-58`. "Fell on floor 4" and "They return
  with full HP" can't be built as drawn.
- **Co-op items (65):** a team choice applies to every seat, and each seat applies it to its own
  army, so each player places their own copy; rolled items can differ between seats. Today only
  the Bandit Toll is a team choice, and it grants no item. Source:
  `scripts/events/event_definition.gd:18-20`, `scripts/events/event_option_command.gd:18-22`,
  `scripts/events/event_draw.gd:21`.

**The battle HUD (66 to 70, 76 to 84)**

- **The hint bar's drop order (66):** first dropped to last: the save debug key, Log scroll up and
  down, Fast, Heirlooms, Log, Runes, Danger, Info. The gaps narrow first. Source:
  `ui/battle/hud/control_hint_bar.gd:191, 197-207`.
- **Combat formulas (67):**
  - damage: weapon damage + MGT, plus Attack effects;
  - Hit: weapon Hit plus effects, minus the defender's Avoid (terrain plus effects), held to 0 to
    100. **No SPD term**, so the board's "HIT = weapon Hit + 2 × SPD" is wrong;
  - Avoid: terrain plus effects; no stat feeds it;
  - crit: only against an Exposed defender (Stance 0): 25 + the weapon's Crit plus effects, ×2
    damage (×3 with a dagger);
  - Attack Speed: SPD − max(0, weight − CON), weight being the weapon's plus the Pouch's, plus
    Attack Speed effects; a gap of 4 or more gives bonus turns.

  Source: `scripts/combat/damage_pipeline.gd:28, 37-44, 65-70`,
  `scripts/combat/exchange_resolver.gd:31, 167-193, 246-255, 285-287`,
  `scripts/combat/combat_state.gd:160-174`. What the panel's grid counts is P24 196.
- **The Serjeant and the Militia (67):** Serjeant HP 40, MGT 5, SPD 6, DEF 5, RES 4, **CON 13** (the
  board has 11), MOV 3, Stance 3, Simple Lance. Militia HP 23, MGT 5, SPD 5, DEF 4, RES 0, CON 10,
  MOV 3, Stance 2, Simple Sword. No unit starts with a Pouch item, so "Pouch: Heartbeet" is a
  sample only. Source: `data/units/commanders/serjeant.tres:32-36`, `data/units/militia.tres:13-18`,
  `scripts/content/starting_army.gd:20-22`.
- **The sprite and the Enemy chip (68, 69):** UR14 built the panel's 40×40 sprite (P24 123) and
  the "Enemy" chip (`ui/battle/unit/unit_panel.tscn:28-35, 50-80`).
- **Save failed (70):** "File: Permission denied" is Godot's own text for a file without
  permission; the line is "Save failed (‹reason›). Your last save is kept." Source:
  `ui/common/save_indicator.gd:35`.
- **Find (76):** built (UR15) on Y and G, in idle and move, hidden where nothing is marked (Rout,
  Survive). It stays. Source: `project.godot:209-214`, `ui/battle/battle_controller.gd:184-191,
  1399-1407, 1811-1813`, `ui/battle/objectives/objective_finder.gd:12-20`.
- **Heartbeet (77):** an ingredient with one use for the whole run. Eaten, it heals **5 HP** (the
  board says 10) and gives **+5% HP growth, permanently**; cooked at a Camp Feast, it gives +2 HP
  on every living unit's next level-up. Its text is generated: "When eaten, heal the target for 5
  HP and permanently give the target +5% HP growth." The Serjeant's HP growth is 85%, so the
  board's "40% → 45%" reads "85% → 90%" on him. Source: `data/items/consumables/heartbeet.tres:13-49`,
  `scripts/content/consumable_definition.gd:41-55`, `tests/content/item_content_cases.gd:287-288`,
  `data/units/commanders/serjeant.tres` (`growths`).
- **Traits (78):** their texts are generated. Charge (Hakkapel): "+1 Attack × the tiles this unit
  moved this turn." Overwhelm (Shaman): "While this unit's Attack Speed is higher than its
  opponent's, +2 Attack." Opportunist (Thief): "+15 Crit." Upgraded, they give +2, +3 and +25.
  Both drafted lines are wrong. Source: `data/units/hakkapel.tres:9-38`, `shaman.tres:10-43`,
  `thief.tres:9-43`, `tests/content/m1_content_cases.gd:118-119`,
  `tests/content/roster_unit_cases.gd:112-113, 126-127`.
- **Allies' reinforcements (79):** the game knows the arrival turn when the units are sent: the
  receiving map's first player phase after the turn the sender's map was won on, and after its own
  turn now (`max(source turn + 1, target turn + 1)`); a frozen map takes them at once. Several sends
  can be on the way at once, and the Maps panel's row reads "N on the way". There is no allied
  "arrive in N turns" line yet. Source: `ui/battle/coop/coop_view_model.gd:228-238`,
  `scripts/sessions/combat_encounter.gd:127, 1062, 1114-1127`, `ui/battle/coop/send_panel.gd:266-274`,
  `ui/battle/coop/map_status_row.gd:96`. Its wording is P24 194.
- **Action menu keys (81):** the menu has no per-action keys today. While it is open the battle
  reads only up, down, accept, cancel, the danger zone, fast forward, Menu and the save debug key.
  A and D are the commander carousel's, U opens the army on the campaign map, V opens runes
  (outside the forecast it answers with a refusal message), and W, I, S and 1 to 8 are free in
  battle; I is planned for the intent description (idle and move, UR16). There is no WASD camera
  pan. Source: `ui/battle/menus/action_menu.gd:36-50`, `ui/battle/battle_controller.gd:131-137,
  483-486, 903-905`, `project.godot:145-150, 175-184, 197-202`. P24 211.
- **Terrain (82):** terrain gives Avoid, and adds to the unit's **armor**: `defense` against
  Physical damage, `resistance` against Magic. It never changes the DEF or RES stats, and no tile
  heals. The game's line is "Avoid 5 · +0 armor", or "Avoid N · +N armor, +N vs Magic" when the
  two differ. The card's Avoid / DEF / RES capsules map to `avoid`, `defense` and `resistance`.
  The data's values (Avoid, armor, vs Magic): Plain, Short Grass and Stairs 5/0/0; House 10/0/0;
  Ruins 15/0/0; Camp, Knoll and Thicket 15/1/1; Forest and Pillar 20/1/1; Fort 20/2/2; Wooded
  Knoll 25/1/1; Castle Gate and Throne 30/3/0; Mountain 30/1/1; Peak 40/2/2; Pit −5/0/0; Floor,
  Road, Bridge, Broken Wall and Spilled Oil nothing. There is no "Castle", and a Plain shows "Avoid
  +5" where the board shows none. Source: `scripts/map/terrain_definition.gd:58-71`,
  `scripts/combat/combat_grid.gd:130-142`, `data/terrain/*.tres`,
  `ui/battle/board/tile_info.gd:29, 34, 59-62`. P24 206.
- **Use objects (83):** chests, levers, houses, food and book shelves, weapon racks and passages
  are used **standing on their tile**; only doors and braziers are used from an orthogonally
  adjacent tile. Using one is the unit's action (a Sapper's first use each turn is free). A lever
  works every time it is pulled, toggling its doors; a chest opens once ("already opened"), a
  shelf is searched once. Debris and kegs are Demolish. The board notes the game shows: "open",
  "locked, needs a key", "opens and closes doors ‹N›", "lit" / "unlit", "opened" / "locked",
  "searched". Source: `scripts/map/map_layout.gd:50-75`, `scripts/map/map_objects.gd:113-130,
  263-264, 280-292, 304-305, 324-328, 942-954`, `ui/battle/board/board_view_model.gd:99-117`.
  "Use from next to it" is wrong for the lever and the chest, and a used lever never greys. P24 207.
- **Units already sent (84):** right as drawn: a unit on its way or already sent can't be sent
  again ("‹unit› is already on its way"). It comes back to its own map, unharmed, only if its
  target map ends first (or it can't land on a frozen map); after the battle it is in its owner's
  army as before. Source: `scripts/sessions/combat_encounter.gd:416-417, 957-999, 1141-1144`,
  `scripts/campaign/campaign_run_state.gd:815-818`.

**Out of battle (71 to 75)**

- **Two stops of one type (71):** share rows and seat lines name a stop "Floor N · ‹type›" and
  can't tell two alike apart; rows are sorted by map column. A floor holds up to six stops, and
  three or more of one type can happen (floors 6 and 12 are all Key combats, 9 all Treasure).
  Source: `ui/campaign/route_vote_status.gd:244-262, 276-281`,
  `data/campaign/campaign_map_rules.tres:7-9, 19-26`,
  `scripts/campaign/campaign_map_generator.gd:16-19, 210-225`. The cue is P24 215.
- **The hosted abandon dialog (72):** its title is "Abandon Run", as solo; its question is the
  game's (5); its buttons are Keep campaign and Abandon campaign. Source:
  `ui/screens/main_menu.gd:190-197`. Build the game's title.
- **Reduced motion's line (73):** the game's is "On: screens and panels fade in place instead of
  sliding or growing, and numbers show their final value at once. Off: the full motion." (P24 61).
  Source: `ui/screens/options_panel.tscn:61-62`.
- **The lobby code (74):** the join field's placeholder is "Lobby code"; in the lobby's Details
  panel, "Lobby code" is a label over the code. Source: `ui/screens/lobby_screen.tscn:107-112,
  129-132`.
- **Forfeit reasons (75):** "Couldn't forfeit: ‹reason›." carries "no run", "a solo run is
  abandoned, not forfeited", "the host abandons the run instead", "a battle is in progress",
  "paused" and others. Source: `ui/common/pause_menu.gd:98, 669`,
  `scripts/campaign/forfeit_command.gd:51-56`, `scripts/sessions/campaign_session.gd:432-436`.

**Where this hand-off disagrees with itself or with our records**

Each is settled as listed; where a P24 question is named, the user confirms it.

- **The weapon line:** `decisions.md` (unit panel) and HudScreen2Selected keep "Simple Lance · Dmg 7
  · Hit 80 · Rng 1"; `revision-4.md` › "Adjustments from canvas comments" swaps Dmg and Hit for the
  weapon type. Settled: Dmg, Hit and Rng, as the boards and P24 123.
- **The class line:** `decisions.md` says there is none; `revision-4.md`'s adjustments keep one
  under the name. Settled: none, as the boards and P24 123.
- **Block on the unit panel:** "Block shows as a plain chip" (`decisions.md`, Units and detail)
  and `revision-4.md`'s Block chip beside the HP numbers, against December 6's shield and count
  beside `HpBar`. Settled: December 6 (P24 195).
- **Base or effective stats:** `revision-5.md` (Unit panel, Fixed) lists the base stats in the
  game's order, and its "Kept from canvas comments" says the boards show both; its December 6
  adjustments and question 67 say the effective grid only. Settled: the grid only, the base stats
  on Unit detail (P24 195).
- **Rune slots:** `revision-4.md`'s adjustments draw three slots with icon and name and a dashed
  "Empty"; December 6 draws icon-only slots up to six. Settled: icon only, three slots (P24 203).
- **The turn track:** `decisions.md`'s first Battle HUD bullet (blue past cells, PAR label, "N to
  par · Darkness turn X") and the 19-wide cells of `revision-4.md` and `revision-5.md`, against
  December 6's text-only panel. Settled: text only (P24 190).
- **Where targeting docks:** `decisions.md` says the forecast replaces Runes and the Log; the Log
  now sits in the left column. Settled: the forecast takes the right column (Runes, unit panel,
  Tile panel); the Log stays left.
- **Block on map tokens:** "a pale shield badge, with a striped HP outline in the striped mode"
  (`decisions.md`, Units and detail) against December 6's Block after HP and no stripes. Settled:
  December 6 (P24 197).
- **The focus ring's colour:** `decisions.md` keeps `accent`; P24 130 chose `combat_gold` for the
  whole battle screen, as built. Settled: P24 130.
- **The log's filters:** `decisions.md` keeps the filter row at 12 px; HudScreen2LogOpen draws the
  "Showing All · Combat options" line in its place. Settled: the row stays until Combat options
  takes the filters (P24 133, UR20).
- **The Tile panel's rule:** "names the objective tile under the cursor and its rule"
  (`decisions.md`, Objectives and tiles) against December 6's rule only while Tile hints is on.
  Settled: December 6 (P24 199, 208).
- **Past par:** the review lists the warning once par has passed as a state the game has
  (revision 4, 34 above); December 6 drops it. P24 191.
- **Terrain names and values** on TerrainCards ("Castle", Fort "+20 / +2", Ruins "+10", a Plain
  with none) against the data (82 above). Settled: the data's.
- **Heartbeet** "Restores 10 HP" (`revision-5.md`, Out of battle) against 5 HP (77). Settled: 5.
- **Use objects** "from next to it" and "grey once used" against the game (83). Settled: the
  game's.
- **Map token badges:** MapUnits7 puts the crown and badges top-left and the intent top-right;
  UR15 built the badge column top-right from MapUnits7Detailed (P24 184), now tabled. P24 198.
- **The hint bar's drop order:** `decisions.md` says the game's order, question 66 a stand-in.
  Settled: the game's (66 above).
- **The keyboard's End turn:** the keyboard bars read "T Hold: End turn"; T is a tap that asks and
  a hold that doesn't, labelled "End turn" (P24 120). Settled: the game's.

## Settled from the game's code (revision 6)

These answer `open-questions.md` 108 to 116 where the answer is a fact about the game, checked when
revision 6 was taken in (December 8). Paths are inside `bandit-bash/`. Design and wording calls are
P24 questions 360 to 372 in `docs/plans/decisions/P24-ui-redesign.md`; our notes on the boards are
`open-questions.md` 117 to 133.

**The action menu (108, 111, 113, 114)**

- **Staff beside Attack (108):** the menu builds Attack and Staff as two actions
  (`ui/battle/input/turn_input_model.gd:388-404`). Staff uses only a Block or heal staff in the
  Weapon slot; an attack staff uses Attack (`scripts/combat/staff_resolver.gd:62-67`,
  `scripts/combat/unit_turn_command.gd:19-20, 44-46`). Attack offers the stowed weapon only with
  Sidearm, a free swap (`turn_input_model.gd:724-726`), and Sidearm comes only from an upgrade that
  adds a weapon type (`scripts/content/unit_type_definition.gd:98-100, 157-159`,
  `scripts/content/unit_instance.gd:197`). The Battle Medic is the only unit that holds staves
  (dagger and staff), and its upgrade adds none (`data/units/battle_medic.tres:51, 61`). So today a
  unit holding a Block or heal staff never has Attack as well. Whether Staff keeps Attack's slot is
  P24 360.
- **Moving after acting (111):** the unit moves with the movement it has left, not a fresh move
  (`scripts/combat/unit_turn_command.gd:22-25`, `scripts/combat/combat_state.gd:501-508`). It is
  only a move; staying put is a Wait (`turn_input_model.gd:376-386`). Freewing's trait Skirmisher
  grants it ("After each exchange, may move after acting until Phase End."), and so does the
  heirloom Bloodhound's Collar, which is no item ("Whenever one of your units defeats an enemy,
  that unit may move after acting until Phase End.") (`data/units/freewing.tres:46`,
  `data/heirlooms/bloodhounds_collar.tres:30-34`).
- **Shove (113):** refused when nothing would happen. A wall, a door, an object, the map's edge or
  a tile the target can't stand on stops it at once, so the shove is refused. Into a unit it is
  allowed: a bump, 2 damage to each (`scripts/combat/shove_resolver.gd:14-26, 31-46, 112-114`). Its
  other refusals: "not adjacent", "a foe must be Exposed", "already shoved this phase", "can't be
  shoved" (the Unshovable trait) (`:99-111`).
- **Shelter's reach (114):** range 1. It is a Block staff giving 3 + MGT Block, with unlimited
  uses, weight 0, no profile, Basic (`data/items/weapons/staff/shelter.tres:9-20`). A staff reaches
  its range; a range-0 staff targets its user (`unit_turn_command.gd:25-26`). Other staves have uses
  that refill each combat (Minor Heal 3, Harm 2, Sanctuary 2; Everbloom, Everwall, Recover and Ruin
  1; `data/items/weapons/staff/*.tres`, `scripts/content/staff_definition.gd:17-20, 41-43`), so a
  staff can be refused "no uses left", and a heal staff "not damaged"
  (`scripts/combat/staff_resolver.gd:76-80`).

**The Pouch (109, 112)**

- **Uses (109):** a consumable's uses refill per combat (at the start of every battle) or per run
  (never) (`scripts/content/consumable_definition.gd:41-48`). Per combat: the Potion and Potion+
  (1 each), Guard Tonic and Guard Tonic+ (1 each), Large Potion and Large Potion+ (2 each) and the
  Emberglass Vial (2) (`data/items/consumables/potion.tres` and its siblings). Every other
  consumable is per run, Heartbeet included (one use). A per-run item leaves the Pouch when its
  last use is spent, so "No uses left this run" never shows. A per-combat item stays, refused "no
  uses left" until the next battle (`scripts/combat/item_use_resolver.gd:20-22, 49-52, 84`).
- **Keys and lockpicks:** both are Pouch consumables, used through Use on a locked chest or door,
  never through Use item (refused "opens a lock, used on a chest or door",
  `item_use_resolver.gd:79-82`). The Key has two uses for the run ("Open a chest or door.") and
  leaves the Pouch when spent. The Lockpick is never used up ("Open a chest or door. Lock pickers
  only.") (`data/items/consumables/key.tres:12, 17-20`, `lockpick.tres:12, 17-20`,
  `scripts/map/map_objects.gd:915-925`). A lock opens with a Key, with a Lockpick held by a unit
  that can pick locks, or with a charge of the Burglar's Roll heirloom; with none of these it
  refuses "needs a key or a lockpick", and a Lockpick in other hands "can't pick locks"
  (`map_objects.gd:862-878`). The Thief's lock picking is an innate grant, "Can pick locks."
  (`data/units/thief.tres:31-39`, `tests/content/roster_unit_cases.gd:114`), so the Thief still
  needs a Lockpick.
- **Values (112):** the Simple Lance is Dmg 7, Hit 80, Crit 0, Rng 1, Wt 12, Balance: the board's 12
  is right (`data/items/weapons/lance/simple_lance.tres:9-20`). The Ash Spear is Nimble (Slip),
  Common (`ash_spear.tres:9-20`). The Simple Dagger is Dmg 2, Hit 100, Crit 0, Rng 1–2, Wt 3,
  Nimble (`dagger/simple_dagger.tres:9-20`): the board's Dmg 4, Hit 90 and Rng 1 are wrong, Wt 3 is
  right. Heartbeet weighs nothing: Pouch items are weightless
  (`scripts/content/item_definition.gd:46-49`).
- **Carried weight (67, read again):** Attack Speed counts the held weapon's weight, the
  Equipment's, and the Pouch's weight per item, which is 0 unless a curse sets it (Heavy Pack: 2
  for each item, a stowed weapon included), plus effects (`scripts/combat/combat_state.gd:171-174`,
  `scripts/combat/combat_unit_state.gd:112-115, 161-162`, `scripts/content/loadout.gd:393`). A
  stowed weapon's own weight never counts. "The Pouch's" weight in 67 above is that per-item
  weight, and a swap changes Attack Speed by the difference between the two weapons' weights.

**The bars (115)**

- **Stance above its maximum (115):** the game already draws it, on the token's pips and on the
  shared `StanceBar`, in the theme's `overflow_color`, #99F2FF (pale cyan)
  (`ui/theme/battle_theme.tres:2099, 2358`, `ui/common/bars/stance_bar.gd:15-16, 189-194`,
  `ui/battle/unit/stance_pips.gd:16, 39-40, 298-310`). P24 202 chose the token's colour, so
  `BarsReference6`'s pale gold #FFE08A and the `stance_over` token become #99F2FF. Triage is the
  Battle Medic's trait: "Whenever this unit uses a staff on an ally, give the other unit 1 Stance,
  even above its maximum." (2 once upgraded; `data/units/battle_medic.tres:22, 49`,
  `tests/content/m1_content_cases.gd:110-117`). The Brigand Captain's Command also lifts its
  allies past their maximum.
- **The Block ban:** Haunted is a minor curse: "At Phase Start, a random one of your units can't
  gain Block until the end of the next phase." (`data/curses/haunted.tres:38`). Anything that
  denies Block gain shows the same mark. On a token the mark is a red "no" sign over the Block
  shield (`ui/battle/unit/block_ban_mark.gd:14-21`, `ui/theme/battle_theme.tres:1580-1584`). The
  unit panel names the ban in a "Can't gain Block" row under the weapon and draws no mark
  (`ui/battle/unit/unit_panel.gd:17, 50-53`). The mark's colour is P24 365, and where the panel's
  mark is built is P24 366.

**Rarity and rewards (116)**

- **Default weapons (116):** they are Basic, a rarity of their own: "Starting gear, recruits' gear
  and enemy-only weapons: never loot, stock or sold" (`scripts/content/item_definition.gd:28-41`).
  The Simple Lance, Simple Dagger, Simple Sword and Shelter are Basic. The game's rarities are
  Basic, Common, Uncommon, Rare, Legendary and Unique; Unique items come only from events and other
  unique sources (the Cleansed Goblet). How Basic and Unique show is P24 362 and 363.
- **What a combat reward offers:** one item pick per won Standard or Key combat, none after a
  Boss: three offers of one slot kind, weapons (staves included), equipment, or Pouch items
  (`scripts/campaign/item_pick.gd:14, 27-34, 103-108`). It draws Common, Uncommon and Rare only;
  Legendary items come only from Treasure's Large chest (`scripts/content/item_pools.gd:17-31`). A
  Key combat adds an heirloom pick and a free recruit pick
  (`ui/campaign/victory/victory_rewards.gd:15`, `key_recruit_reward.gd:25-28`); runes aren't
  rewarded yet (`victory_rewards.gd:22`). The pick reads "Item pick", "Choose a weapon, or skip"
  (equipment, a pouch item) (`ui/campaign/victory/item_pick_reward.gd:24-26, 36`); there is no
  "Reward 1 of 2".
- **Heirlooms** have no item rarity, only a tier: common, uncommon, rare, shop, starting or
  commander (`scripts/content/heirloom_definition.gd:28`, `scripts/content/content_ids.gd:259-266`).
  P24 364.

**The boards' content (for 117 to 133)**

- **Prefixes:** Mighty is +3 MGT (+25% MGT growth); Stalwart is +3 DEF and +2 RES
  (`data/prefixes/units/mighty.tres:7-9`, `stalwart.tres:7-9`). A Guildhall re-rolls the prefixes of
  living units other than commanders (`scripts/campaign/guildhall.gd:22-24`).
- **Items:** the Band of Fortune is an Uncommon trinket, "+5 Crit and +5 Hit."; the Iron Shield a
  Common shield, weight 4, "+2 DEF and +1 armor."; the Cleansed Goblet a Unique trinket, "+20%
  healing received."; Brawn Prawn an Uncommon ingredient, "When eaten, heal the target for 10 HP
  and permanently give the target +10% MGT growth." (`data/items/trinkets/band_of_fortune.tres:28`,
  `data/items/equipment/iron_shield.tres:28-30`, `data/items/trinkets/cleansed_goblet.tres:23`,
  `tests/content/item_content_cases.gd:234, 250, 260, 305-307`). There is no Phoenix Feather,
  Warden's Plate, Iron Axe or Bloodlust. Steadfast is the Balance profile's rule, not a trait.
- **Weapons:** the Arming Sword is 8 / 80 / 0 / 1 / Wt 13, Nimble, Uncommon; the Bearded Axe
  15 / 70 / 0 / 1 / Wt 20, Power, Uncommon; the Abyss Typhoon 8 Magic / 85 / 25 / 1–2 / Wt 14,
  Power, Legendary, 3 attacks, "+5 MGT."; the Halberd 12 / 70 / 0 / 1 / Wt 20, Balance, Uncommon,
  effective against mounted units; the Throwing Hatchet 6 / 75 / 0 / 1–2 / Wt 10, Power, Common
  (Dmg / Hit / Crit / Rng; `data/items/weapons/<type>/<name>.tres:9-20`). The profiles' rules are
  Power "Smash", Nimble "Slip", Balance "Steadfast" (`ui/battle/unit/profile_mark.gd:40-63`).
- **Heirlooms:** Parade-Ground Lungs (commander tier), "After Combat: if Your Unit has 0 Stance, it
  gains 1 Stance."; War Ledger (uncommon), "Every 10th time one of your units attacks this run, ×2
  damage for that attack.", counted for the whole army over the run; Shoving Pole (common),
  "Whenever one of your units shoves a unit, give that unit 2 Block."; Merchant's Ledger (shop),
  "+1 Armory item." (`data/heirlooms/parade_ground_lungs.tres:38, 42`,
  `war_ledger.tres:14-15, 34`, `tests/content/heirloom_content_cases.gd:135, 147-148, 192`).
- **Spark:** "A powder keg anywhere on the map explodes." (`data/runes/spark.tres:19`,
  `tests/content/item_content_cases.gd:61`).
- **Units:** the Serjeant's growths are HP 85, MGT 55, SPD 40, DEF 35, RES 15, and his trait
  Discipline reads "Before Combat: +armor equal to this unit's level."
  (`data/units/commanders/serjeant.tres:23, 27, 36`); a level takes 100 XP
  (`data/campaign/combat_rewards.tres:20`). The Militia's growths are HP 55, MGT 21, SPD 17, DEF 9,
  RES 10 (`data/units/militia.tres:14-18`); the Thief's 65, 30, 65, 25, 20 (`thief.tres:49-52`).
  The Battle Medic starts with Shelter (`battle_medic.tres:55`).
- **The Brigand Captain** is a key combat's mini-boss, not a leader
  (`data/enemies/packs/brigand_captain_escort.tres:7, 11`): HP 23, MGT 7, SPD 4, DEF 2, RES 2, CON
  12, MOV 3, a Simple Axe (10 / 70 / 0 / 1, Wt 15, Power), the trait Cleave, level the step's + 2
  (`data/enemies/brigand_captain.tres:72-79`, `scripts/enemies/enemy_setup.gd:357-358`). Its
  signature Command gives its allies 1 Stance, even above their maximum, every third enemy Phase
  Start (`brigand_captain.tres:36-70`). Bedrock is a trait of the Stonelet and the Stone Golem:
  "+2 DEF × this unit's current Stance and +1 Attack × this unit's current Stance."
  (`data/enemies/stonelet.tres:35`, `tests/content/roster_enemy_cases.gd:91-92`).
- **Unit detail as built** lists the army's heirlooms and curses on every player unit, and none on
  enemies (`ui/battle/unit/unit_detail_view_model.gd:140-141, 359`). An enemy's target rule hides
  with its intent, under Clouded Sight too (`:161-165`).
- **Keys:** the danger zone is R and R3 (`project.godot:92-97`).

**Where this hand-off disagrees with itself or with our records**

- **Stance above the maximum:** `BarsReference6` and `tokens.json`'s `stance_over` (#FFE08A)
  against the token's built colour and P24 202. Settled: #99F2FF (115 above).
- **Carried weight:** revision 6 (CPouchSwap6, CUnitDetail6Extended) reads 67's "the Pouch's" as
  the stowed weapon's own weight. Settled: the per-item weight (67, read again, above).
- **"Question 86":** `revision-5.md` › "Reward cards" cites question 86 for the rarity ladder and
  the kinds, and `RewardCards` cites it for rune and unit rewards; our 86 is the TerrainCards
  note, and no question on file asks about rarities. The rewards are settled above; their calls
  are P24 362 to 364 and 370.
- **Heartbeet** "Restores 10 HP" on `RewardCards` against 5 (77). Settled: 5, in the game's text.
