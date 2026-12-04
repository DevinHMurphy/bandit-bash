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
- **The turn track** (component `TurnTrack`, every state on `HudScreen2Track`):
  - before turn 1 the heading reads "Before turn 1 · par N" and there is no phase chip;
  - a map with no par has no PAR mark and reads "No par";
  - past par is the warning style: a red panel edge, red cells past par, the current cell red, a
    warning icon and "N over par";
  - once darkness has arrived, the darkness line reads "Next darkness wave in N turns", or "Next
    darkness wave at the end of this turn"; the next wave's cell carries ☾;
  - hold maps keep the teal END mark, "N to hold" and "No darkness";
  - past 10 cells (par 14 and up) only the current cell keeps its number; PAR and ☾ still mark
    their cells, and the heading carries the turn number.
- **The unit panel** sits at the top of the right column, above Runes, whenever a unit is
  selected or under the cursor; the Log shrinks to make room. With no unit, the panel isn't
  drawn and the Log takes the space. It holds the sprite, name and class line, HP, a Block chip,
  Stance, six stats, the weapon (greyed with "Default" when it's the default), "Haunted · Can't
  gain Block" when that applies, and a Details button (L3 / Ctrl), which opens Unit detail.
- **The Tile panel** names the terrain under the cursor; on an objective tile the mark and its rule
  sit under the terrain name, above Avoid and Armor.
- **The heirloom and curse bar** floats at the map's top-left: "RS ←" (H), heirlooms, a divider,
  then curses (square, purple). Heirloom counters sit as a small badge on the icon (War Ledger
  "7"). **The Saved indicator** floats at the map's top-right.
- **The hint bar** shows the bindings as built, per stage (`HudScreen2Hints`): idle, unit
  selected, forecast, playback and the swap window. Hold actions read "Hold ☰" and fill while held
  (600 ms). Labels are one short word where they can be, to fit beside the co-op bar: Menu, End
  turn, Find, Runes, Detail, Danger, Log, Maps; Details, Weapon, Targets, Back; Skip, Fast; Start.
- **The co-op bar** sits right of the hint bar in co-op (372 wide; the hint bar keeps 884): one
  chip per seat in its seat colour, with the seat number, name and state ("Turn 2", "Frozen",
  "Won").
- **The focus ring in battle** is a 2-unit `accent` border on the focused control, as on the unit
  panel's Details button.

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
  tile is headed by its terrain, such as "Floor". The bonus line reads "Avoid 5 · +0 armor", and
  an empty tile reads "Empty". Source: `data/terrain/*.tres` (`display_name`),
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
