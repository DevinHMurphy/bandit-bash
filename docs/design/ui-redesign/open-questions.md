# Open questions

The developer's answers so far (December 4, and request 4) are in `decisions.md`. What's left below
still needs an answer. Each `revision-<n>.md` also lists the questions raised by that group.

## Placeholders still on the boards

1. **Unit detail with bonuses** (CUnitDetailBonus): the "Mighty (+1)" prefix and the gear bonuses
   are example values. (The Thief's real stats come in group 14.)
2. **Pouch** (CPouchSwap, CPouchUse): the Ash Spear's stats and profile, and Heartbeet's effect,
   are example values until group 12 uses real items.
3. **Event art**, commander portraits and unit sprites are art from the current build.

## Not covered by request 4

These were all answered from the game's code when revisions 1 to 3 were taken in. Request 4 didn't
repeat them, so they are moved out here. See `decisions.md`, "Settled from the game's code
(December 4, revisions 1 to 3)", under the same number.

- 8, error reasons: the game's lines, with Godot's own error text as the reason.
- 9, a solo run and a hosted campaign together: yes; Main shows both.
- 11, Host Resume Lobby: it replaces Host Lobby.
- 12, join errors: the game's lines.
- 13, Steam not available: "Steam is not available. Open Steam, then restart the game."
- 14, resuming without everyone: the host can't; Resume Campaign stays greyed.
- 15, the lobby's commander picker: the same scene as New Run's.
- 16, SeatWait errors: the game's lines.
- 18, keyboard Pause out of battle: Esc.
- 20, the quiet road's title: "Unknown", in the panel and the header, not "A quiet road".
- 21, "voted, not Ready": no such string; a seat's line shows its vote alone.
- 23, co-op menu wording: the game's questions and lines.

## Raised in revision 4 (the battle HUD, and the answers)

Questions 37, 39, 40 and 41 are answered from the game's code: see `decisions.md`, "Settled from
the game's code (revision 4)". So are parts of 33 to 36 and 38. What the code leaves open, or where
a board proposes a change from the game, is a P24 decision row (in
`docs/plans/decisions/P24-ui-redesign.md`), named on each question left.

33. **Short hint labels:** the built labels are in `decisions.md` (33). The boards' "☰ Menu" and
    "Hold ☰ End turn" as two hints, "Esc Menu", "Detail", "Danger" and "Targets" differ. P24
    question 120.
34. **Turn track strings:** "Before turn 1 · par N" is the game's, and "in 1 turn" never shows.
    "Par turn", "No par", "N over par" and "Darkness turn X" have no game string. P24 question
    121.
35. **Curses on the bar:** the ten curses and the counters are in `decisions.md` (35). The game
    draws a curse on a circle in `danger`; the boards draw it square and purple. P24 question
    122.
36. **Unit panel lines:** the game's lines are in `decisions.md` (36). It shows no class line,
    level or XP, and its only state word is "Has acted". P24 question 123 (the panel), 124 (the
    focus ring on Details).
38. **The co-op bar:** the game's bar holds Maps and Call for aid, not seat chips
    (`decisions.md`, 38). P24 question 125.

## Raised at intake (December 4, revision 4)

Checked against the game's code when revision 4 was taken in. Paths are inside `bandit-bash/`.
These change boards; none was redrawn.

42. **The hint bar** (HudScreen2 and its states, HudScreen2Hints): ☰ is drawn as two hints, where
    the game has one per button, with B as Pause. The keyboard's "Esc Menu" should be Pause: Esc
    is Back, then Pause, and Menu has no key. The built idle row also lists Move, Select, Units
    (LB / RB), Heirlooms (RS ←), Scroll and Fast; at 884 the bar leaves hints out in a set order
    (`ui/battle/hud/control_hint_bar.gd:196-206`), so the co-op fit is checked with them in. The
    forecast row has no A Confirm (`control_hint_bar.gd:263`). P24 question 120.
43. **The unit panel's values** (HudScreen2Hover): the Militia's aren't the game's. It has HP 23,
    MGT 5, SPD 5, DEF 4, RES 0, CON 10, MOV 3 and Stance 2, and starts with a Simple Sword (Dmg 5,
    Hit 80) (`data/units/militia.tres:13, 17`). There is no Iron Sword. The Serjeant's values
    match. On both boards the weapon line has no range, the Stowed and Pouch line is missing and
    the stats run MOV before CON. P24 question 123.
44. **The focus ring** (HudScreen2Selected) sits on Details, which never takes focus in the game
    (`ui/battle/unit/unit_panel.tscn:121`). P24 question 124.
45. **The Tile panel** (HudScreen2Tile): "Gatehouse floor" isn't a terrain. The heading is the
    terrain's name, such as "Floor" (`decisions.md`, 37). The rule line "End a unit's turn here to
    win." is new text; the objective panel's is "End a unit's turn on one to win"
    (`ui/battle/objectives/seize_objective.gd:24`).
46. **The curse half of the bar:** square and purple, where the game uses a circle in `danger`.
    P24 question 122.
47. **The End turn button:** the game's reads "End Turn" (`ui/battle/hud/turn_bar.tscn:48`). The
    boards fill the button while ☰ is held and add "2 units can still act" under it. In the game
    only the hint fills, and the count is in End Turn's question ("2 units can still act. End the
    turn?", `ui/battle/battle_controller.gd:1534`). P24 question 126.
48. **The Saved indicator** has no failed state on the boards. "Save failed (‹reason›). Your last
    save is kept." stays on screen until the next good save (`decisions.md`, 41), so it needs
    room beside or in place of the "Saved" chip.
49. **The co-op bar** (HudScreen2Coop): seat chips, with no Maps or Call for aid. P24 question
    125.
50. **SeatWaitBattle:** focus is drawn on Remove Player 2. The game's focus starts on Save & Quit
    (a client's Leave Match) and never on Remove (`ui/net/seat_wait_overlay.gd:106-108,
    120-126`). The Paused bar has no ☰ Pause, though ☰ and Esc open the pause menu over it
    (`seat_wait_overlay.gd:17-18`).
51. **CampaignMapQuiet:** the header reads "Quiet road" and the title "A quiet road". The game's is
    "Unknown" in both (`decisions.md`, 20).
52. **CoopVoteTeam:** each row's note shows the vote and Ready state ("Voted Unknown · Ready,
    locked"). The game's note is "Voted for Floor 9 · Unknown." or "Hasn't voted.", then any swap
    sentences, with no Ready state (`decisions.md`, 39). P24 question 95 keeps the game's rows.
53. **LobbyClosed** carries LobbyStart's text: "Multiplayer", "Host a lobby or join one", "Join
    with a code", "Code". The game's are "Lobby", "Host a lobby, or join one with a lobby code or
    from a friend's game." and "Lobby code" (`ui/screens/lobby_screen.gd:381, 486`).
54. **MainAbandon:** the line is still Claude Design's. The game's is in `decisions.md` (5).
55. **PauseNoRun** is now drawn over Main, which has no pause menu: ☰ does nothing there. A menu
    with no run shows only on a run screen opened with no campaign loaded, such as a battle
    started from the editor (`ui/common/pause_menu.gd:215-218`). The state is right; only the
    background isn't one the game shows.

Revision 5 redraws the boards for 42 to 55; see `revision-5.md`. Where a board keeps a canvas
comment's change over the game's version, it is listed there under "Kept from canvas comments".

## Raised in revision 5 (events, HUD as built, out-of-battle touch-ups)

Strings marked "drafted" are Claude Design's, not the game's.

56. **Event bodies:** only "A goblet is resting on a stone pedestal…" is the game's. What follows
    the ellipsis, and the Mercenary Camp, Bandit Toll, Wayside Shrine and Forgotten Chapel lines,
    are drafted. The boards show the start of each body only.
57. **Option texts:** Infuse ("A chosen weapon gains "Hit dealt: heal 2" and +2 weight."), Pour It
    Away ("Gain the Cleansed Goblet (unique trinket)."), Hire a Veteran, Intimidate, Fight and
    Offer a Prayer are drafted, as are the step names "Pick a unit", "Pick a weapon" and "Choose
    where it goes" as option tags.
58. **A sample outcome line** (EventOutcomeLines) is marked as a placeholder. Should each option
    get its own outcome line, or does the outcome keep showing the option's text?
59. **Keyword tooltips:** the text ("MGT · Might: Adds to the damage of every strike.") and the
    binding (Y on pad, K on keyboard) are drafted. Which button opens a keyword?
60. **Infuse on a default weapon:** the note "Default weapons can be infused. They still can't be
    moved." is drafted.
61. **Placement:** a unit whose Pouch is full is greyed ("Pouch full"). Can a new item replace what
    is there instead, sending the old item to the convoy?
62. **The rune discard:** the rest of the line after "Every rune slot is full…", and "Keep my
    runes" as the way to decline, are drafted.
63. **Hand-over:** the leaving unit's default weapon is drawn as leaving with it. Is that right? Is
    Best fit's rule "recruit if it can use it, else the convoy, else scrap"?
64. **Revive (Offer a Prayer):** the list of fallen units, "Fell on floor 4 · Lv 2" and "They
    return with full HP, at the level they fell." are drafted.
65. **Co-op outcome:** when the team draws an item, does each player place their own copy
    ("Choosing where it goes" on Player 2's row)? "The team moves on when everyone is Ready." is
    drafted (also on the co-op quiet road).
66. **The hint bar's drop order at 884:** the boards drop Scroll, Fast, Heirlooms, Units, Select,
    then Move. The game's order (`control_hint_bar.gd:196-206`) should replace it. The pad's Scroll
    is drawn as RS ↕ and the keyboard's as PgUp PgDn, from the Log scroll binding; Fast in idle is
    Hold RT / Hold F.
67. **Effective stats:** the panel shows the canvas comment's effective grid only (the base stats
    line was cut on December 6). The Militia's effective values are worked out here as DMG
    = MGT + weapon Dmg (10), HIT = weapon Hit + 2 × SPD (90), CRIT 0, AS = SPD (5). Please check
    the formulas. The Serjeant's base line (MGT 5 · SPD 6 · DEF 5 · RES 4 · CON 11 · MOV 3) and
    "Pouch: Heartbeet" are sample values to check against `data/units/`.
68. **The unit sprite on the panel:** the game's panel has none. Keep the redesign's sprite?
69. **The Enemy chip** isn't drawn on a HUD board yet. It comes with the enemy Unit detail in
    revision 6.
70. **Save failed reason:** the boards use "File: Permission denied" as the sample reason.
71. **Two stops of one type on a floor** (CoopVoteSameType): the cue is "left" and "right" on the
    share row, the seat lines and the map. With three, would "left / middle / right" do, or a
    column number? The game's vote rows would need this added.
72. **Hosted abandon dialog:** its title is drawn as "Abandon Multiplayer Campaign", taken from
    the menu item. Is that the dialog's title?
73. **Reduced motion's description** ("Shortens or stills moves, flashes and screen shake.") is
    drafted.
74. **The lobby code field:** "Lobby code" is drawn as the field's placeholder, with no label
    above it. Is it a placeholder or a label?
75. **Forfeit failed reason:** the sample reads "Couldn't forfeit: no run."
76. **The Objective panel** still shows "Y Find", which isn't built. Hide it until it is?
77. **Heartbeet's growth increase** (CPouchUse): which growth, by how much, and is it
    permanent? The board shows "HP growth 40% → 45%" as an example.
78. **Trait effect text** (Guildhall): Charge ("Moves 3 or more tiles before attacking: +3
    damage.") and Overwhelm ("Breaking a foe's Stance deals +2 damage.") are drafted. What do they
    do? Opportunist's line is from the Thief's data.
79. **Allied support on the turn track:** the line now reads "Player 2's reinforcements arrive in
    2 turns" ("arrive next turn", "arrive this turn"). Does the game know the arrival turn when
    units are sent, and can several sends be on the way at once (one line each, or one summed)?

## Later

These come after this redesign: the skull ("could defeat"), double-chevron and moon intent
markers, and the Survive/Defend speed bonus.

80. **Extended item details: where else?** In scope now: Unit detail, Pouch, forecast details.
    Should the Armory, Guildhall and reward screens follow the same option (it's a combat
    option today), or should it move to the main Options?

81. **Menu hotkeys while pointing.** Should a hotkey choose instantly (as mocked) or point at the
    wedge first and need Enter? Instant is faster; point-first is safer for Cancel and Wait.

82. **Terrain table.** The tile card's terrains and bonuses are placeholders: Plain (none), Fort
    Avoid +20 DEF +2, Castle Avoid +15 DEF +1 RES +1, Ruins Avoid +10. The game's data names
    Plain, Floor, Road, Short Grass, Castle Gate, Throne (decisions, terrain names 37) and its
    bonus is armor; the comments asked for DEF and RES. Use the data's names; which stats does
    terrain change (Avoid, DEF, RES), and with what values?

83. **Use objects.** Levers and chests are mocked as "Use from next to it" (any neighbouring
    tile, using the unit's action). Is that the rule? Does a lever work more than once, and what
    other Use objects are planned (doors, braziers…)?

84. **Units already sent in co-op.** `CCoopSendSent` assumes a unit on another player's map can't
    be sent again until it returns. Is that right, and when does it come back (when that map is
    won, or at the end of the battle)?

85. **Turn and objective in one panel?** `HudScreen2Combined` shows the turn panel and the
    objective merged into one card (Ideation page). Build the two panels (current boards) unless
    this is approved.

## Raised at intake (December 7, revision 5 and the December 6 update)

Checked against the game's code when revision 5 was taken in. Paths are inside `bandit-bash/`.
The answers to 56 to 85 are in `decisions.md`, "Settled from the game's code (revision 5)"; the
calls are P24 questions 190 to 217. None was redrawn.

86. **TerrainCards' terrains and values:** "Castle" isn't a terrain (Castle Gate is), Fort is Avoid
    20 with armor 2 and 2 vs Magic, Ruins Avoid 15, and a Plain gives Avoid 5, so it has a capsule
    (`decisions.md`, 82). The capsules show armor, not the DEF and RES stats. P24 206.
87. **Use objects:** the lever and the chest are used standing on their tile, not from next to it;
    a lever works every time, so it never greys (`decisions.md`, 83). P24 207.
88. **Heartbeet** heals 5 HP, not 10 (`decisions.md`, 77).
89. **The unit panel's values** (HudScreen2Selected): HIT 92 uses a SPD term the game doesn't have
    (the Simple Lance's Hit is 80); CRIT counts only against an Exposed foe; the Serjeant's CON is
    13 (`decisions.md`, 67). P24 196.
90. **Rune slots:** a seat has three, and nothing adds more (`scripts/campaign/seat_run.gd:29-30,
    273-277`); HudScreen2Runes draws six. P24 203.
91. **The turn panel's samples** (HudScreen2TrackText): at par 4 the darkness line reads "Darkness
    turn 6" on turns 2 and 4 and "Darkness turn 7" on turn 6; one turn's arrival gives one number
    (P24 129, 192). Hold maps drop the par line the game has ("Turn N of par 5"). P24 193.
92. **The Objective panel's sample** (HudScreen2 and its states) is still "Brigand Captain",
    "Marked left 1 of 2": a leader map has one leader, a pack leader with a prefix, and the
    Brigand Captain is a key combat's mini-boss (review, CObjectives).
93. **The event boards' names:** there is no Wayside Shrine, Forgotten Chapel or "Hire a Veteran"
    (it is "Hire the Best"); the pick and placement steps ask "‹Option›: which unit?" and "Where
    does it go?" (`decisions.md`, 56 and 57).
94. **EventPlace** greys a unit whose Pouch is full; the game offers to replace the item and asks
    where the old one goes (`decisions.md`, 61).
95. **EventRuneDiscard** has "Keep my runes"; the game has no way to decline but Back
    (`decisions.md`, 62).
96. **EventRecruitRevive:** a revived unit returns at 10% HP (at least 1), and the floor it fell
    on isn't kept (`decisions.md`, 64).
97. **EventRecruitHandover:** the Fighter can't carry the Ash Spear (axes only). The board adds a
    Best fit binding (Y, F) the plan doesn't have. P24 214.
98. **EventPickWeapon's note:** an infused default becomes a real item, so "They still can't be
    moved" is wrong (`decisions.md`, 60).
99. **EventOutcomeSolo** adds a Keyword binding (Y, K); the game opens keywords by focus and hover
    (`decisions.md`, 59). P24 213.
100. **The forecast boards** (Panel11's data, so P11A to P11D and Other11) still carry the review's
     points: Iron weapons, a "Bandit", "Counter · if you miss", the bonus turn above the counter,
     and the Hedge Healer as the healer (review §6).
101. **CCoopSendSent** still reads "Only a frozen map can take units." (any map still fought can)
     and draws Y Send, which isn't built (review §6, CCoopSend).
102. **The bars' chips** use 10 px text, under the battle's 12 floor (P24 question 4). P24 201.
103. **StanceBar** has no state for Stance above its maximum (Triage), which tokens draw today
     (review §6, MapUnits7). P24 202.
104. **CCombatOptions:** the Opening swap line still doesn't say it covers solo battles only (review
     §6, CCombatOptions).
105. **Guildhall's hint** reads "RS Heirlooms"; out of battle the heirlooms are on R3.
106. **The keyboard hint bars** read "T Hold: End turn"; T is "End turn" (a tap asks, a hold
     doesn't; P24 120).
107. **Two stops of one type:** a floor can hold up to six stops, and floor 9 is all Treasure, so
     "left" and "right" can't name them all (`decisions.md`, 71). P24 215.

## Revision 6 (December 7): new questions

The full context for each is in `revision-6.md`.

108. **The Staff wedge** takes Attack's slot and the A key whenever the held weapon is a Block or
     heal staff. Can a staff wielder also have an attack in the menu (a weapon stowed in the
     Pouch, say)? If so, Staff needs its own slot.
109. **Uses per battle:** which real item refills its uses each battle? `CPouchUse6Spent` uses a
     placeholder. Can a per-run item stay in the Pouch with no uses ("No uses left this run")?
110. **Clouded Sight in Unit detail:** we hide the target rule along with the intent. Should the
     target rule stay, since it's a fact about the enemy rather than its plan?
111. **Moving after acting:** does the unit move with the moves it had left, or a fresh move? The
     board shows moves left (2).
112. **Values we made up:**
     - the Simple Lance's weight (12);
     - the Ash Spear's profile;
     - the Simple Dagger's Hit (90) and weight (3);
     - the Heartbeet's weight, read as 0 for Attack Speed.
113. **Shove's second reason**, "No room to push them": does the game refuse a shove into a
     blocked tile, or does it allow it and do nothing?
114. **Shelter's reach:** the board tints one ally two tiles away. What is a staff's reach?
115. **Stance over its maximum:** we chose pale gold #FFE08A behind a gold tick. If map tokens
     already use another colour for it, tell us which and we'll match it.
116. **Default weapons' rarity:** Unit detail writes the Simple Lance and the other default
     weapons as Common. Do they have a rarity in the data, or should the line show only the
     weapon type?

## Raised at intake (December 8, revision 6)

Checked against the game's code when revision 6 was taken in. Paths are inside `bandit-bash/`. The
answers to 108 to 116 are in `decisions.md`, "Settled from the game's code (revision 6)"; the calls
are P24 questions 360 to 372. None was redrawn.

117. **CPouchSwap6 and CPouchSwap6Refused:** "Attack Speed doesn't change: the stowed weapon's
     weight counts too" is wrong: only the held weapon's weight counts, so a swap changes Attack
     Speed by the two weights' difference (`decisions.md`, 112, and 67 read again). "Forecasts and
     the danger zone show the Ash Spear while this is open" doesn't hold either: swapping ends the
     turn, so no forecast follows, and the danger zone is the enemies'. The Ash Spear's profile is
     Nimble (Slip), not "?" (112). P24 369.
118. **WeaponCompare** (all three uses): "Crit chance 0%" is the weapon's own Crit, not a chance
     (P24 368). The Throwing Hatchet's range is 1–2, not 2.
119. **CPouchUse6Target:** the Militia's max HP is 23, so 17 → 22 / 23; its HP growth is 55%. The
     note "Serjeant himself" and "next to him" names a unit with a gendered pronoun; the game's
     texts say "it" and "this unit".
120. **CPouchUse6Spent:** the "this run" case can't happen: a per-run item leaves the Pouch when
     spent. A real per-battle item for the board is the Potion (1 use) or the Large Potion (2)
     (109).
121. **CPouchPassive6:** the Cleansed Goblet is a Unique trinket, "+20% healing received.". Keys
     and lockpicks aren't "Spent by using a locked door or chest": the Key has two uses for the
     run, and the Lockpick is never spent and works only for a unit that can pick locks (109).
122. **CActionMenu6Reasons:** the sheet misses refusals the game has: Shove on a foe that isn't
     Exposed, on a unit already shoved this phase, on an Unshovable one; a staff with no uses
     left; a Lockpick with a unit that can't pick locks. A locked chest or door with nothing to
     open it reads "needs a key or a lockpick", not "needs a key". A shove into a wall is refused,
     and a shove into a unit bumps both (113). The sheet's words wait for the wording pass.
123. **CActionMenu6Staff:** Shelter's range is 1, so the ally tinted two tiles away is out of reach
     (114).
124. **CActionMenu6After** shows Hold RT Peek with no ring to fade.
125. **CUnitDetail6 and CUnitDetail6Extended:** the Simple Lance is Basic, not Common (116;
     P24 362). Discipline's text is the game's: "Before Combat: +armor equal to this unit's
     level.". War Ledger gives ×2 damage, not +2, and Parade-Ground Lungs is a commander heirloom.
     Extended's "12 with the pouch" counts no Pouch weight (112); its drafted rows wait for the
     wording pass.
126. **CUnitDetail6Bonus:** the Simple Dagger is Dmg 2, Hit 100, Rng 1–2 (112); Mighty is +3 MGT;
     the Band of Fortune is "+5 Crit and +5 Hit."; the Iron Shield is "+2 DEF and +1 armor.",
     weight 4, so Attack Speed is 8, not 9. "Picks locks" is the game's "Can pick locks.", and the
     Thief still needs a Lockpick (109). The army's heirlooms and curses are missing: Unit detail
     lists them on every player unit.
127. **CUnitDetail6Enemy and CUnitDetail6Clouded:** the Brigand Captain is a key combat's mini-boss,
     not a leader, so neither the "Leader" chip nor "Defeat it to win this map" applies (92). Its
     weapon is a Simple Axe (there is no Iron Axe) and its base DEF is 2. Stalwart is +3 DEF and +2
     RES. Bedrock is the Stonelet's and Stone Golem's trait, not the Captain's. Command gives its
     allies 1 Stance, even past their maximum, every third enemy Phase Start.
128. **CUnitDetail6States:** the Militia's growths are missing (HP 55, MGT 21, SPD 17, DEF 9, RES 10).
     Triage is the Battle Medic's trait, so it reaches the Militia from a Medic's staff. Haunted's
     text is the curse's, which lasts until the end of the next phase. The overflow colour is
     #99F2FF (115), and the ban mark's colour is P24 365.
129. **BarsReference6:** the "Over its maximum" rows and the Haunted mark take the colours above
     (115; P24 365).
130. **ItemPick** (review §5) still offers a Legendary (Abyss Typhoon) and reads "Reward 1 of 2":
     reward picks never draw a Legendary, and a combat gives one pick. Placement after Take and a
     non-weapon pick are still missing.
131. **RewardCards:** Heartbeet "Restores 10 HP" (5, in the game's text); the Band of Fortune
     "+10 crit chance"; the Iron Shield Wt 6 and "Starts each battle with 2 Block"; Brawn Prawn
     "+2 MGT for the next battle"; Spark "Deals 4 damage to one enemy in range 2"; the Bearded Axe
     10 / 75 / 10 (15 / 70 / 0); War Ledger "+2 damage" (×2); the Shoving Pole's and Merchant's
     Ledger's effects; the Fighter's "Iron Axe". There is no Phoenix Feather, Warden's Plate, Iron
     Axe or Bloodlust, and Steadfast isn't a trait. The game's texts are in
     `decisions.md` (revision 6, the boards' content). Which kinds a reward offers is P24 370;
     heirloom tiers are P24 364.
132. **Armory** (UR12; review §5) takes `WeaponCompare` at full size; the review's other points stay
     open: the Short Quiver greyed as "No bow users" (equipment fits any unit), heirlooms reading
     "Whole army" (the game gives the tier with the price), comparing against a default, the detail
     panes, a full convoy, not enough gold, co-op "bought by", and "RS Heirlooms" (105).
133. **The frame** on every revision 6 board keeps "Brigand Captain · 1 of 2" on the Objective panel
     (92).
