# Keywords

How effect text marks its game terms, colours them by meaning and explains them in a tooltip, in
the manner of Slay the Spire's card text: a keyword ("Block") is coloured, and a box beside the
card names it in that colour, then says what it does in one plain sentence.

**Status:** built (TX3, November 22, 2026). The colour mapping, the text tints and every
explanation are drafts for the user to confirm (P01 questions 72 onward); the **Your wording**
column below is for the user's pass.

## Markup

- **Tags in the text.** The generator (`EffectTerms`, every block's `describe`) and
  `EffectDefinition.written_text` mark each keyword as `[kw=<id>]Word[/kw]`. The id is stable
  (`EffectTerms.KEYWORD_IDS`); the shown word may change ("heals", a translation) and stays
  marked.
- **Marked and plain text.** `EffectDefinition.describe_marked()` and
  `EffectCarrierDefinition.describe_marked()` give the tagged text for an `EffectText`;
  `describe()` gives the same words with the tags removed (`EffectTerms.plain_text`), for logs,
  plain labels and tests. `EffectTerms.describe_modifier()` is plain too (the battle log reads
  it); the generator uses `describe_modifier_marked()`.
- **The content test** (`tests/content/keyword_cases.gd`) fails a catalog line whose tags are
  unbalanced or name an unknown id, a keyword left unmarked, and a plain line that isn't its
  marked line's words. "armor", "damage", "heal" (and heals, healed, healing) and "darkness"
  count in any case; every other keyword in its own spelling, so the plain words attack, hit,
  crit and range stay unmarked. Armor is written lower case in effect text, as damage is
  ("ignores armor and Block", "+1 armor"); its tooltip names it "Armor".

## The glossary

`data/keywords/keyword_glossary.tres` (`KeywordGlossary`) holds one `KeywordEntry` per id: its
id, the name its tooltip shows, its colour group and its explanation. The content test fails a
missing, incomplete or extra entry.

## Colours

A keyword takes the colour the UI already uses for its idea, through its entry's **colour
group**, never a colour per scene (user, November 21, 2026). Each group is a colour of the
`EffectText` theme type, and each is a token readable as text on panels (ui-style.md, Colour
tokens): `danger` and `darkness` fail as text on `panel` (2.79:1 and 2.06:1), and `block` and
`heal` fail on `panel_raised` (3.78:1 and 3.71:1), so those groups use lighter tints of the
same hues. `tests/ui/theme/` measures every group on both.

| Group | Colour | On `panel` | On `panel_raised` |
|-------|--------|-----------|-------------------|
| Danger | `danger_text` `#f4978e` | 6.12:1 | 4.62:1 |
| Block | `block_text` `#89b4df` | 6.12:1 | 4.62:1 |
| Heal | `heal_text` `#7fbe89` | 6.10:1 | 4.61:1 |
| Accent | `accent` `#d9b45a` | 6.73:1 | 5.08:1 |
| Darkness | `darkness_text` `#bba5ea` | 6.14:1 | 4.63:1 |

Where the UI already gives a keyword its own colour, that colour wins over the starting mapping:
**Stance** is accent (the Stance pips are accent), **Movement** is block (the move overlay) and
**Range** is danger (the attack and enemy range overlays). Colour is never the only signal: the
word itself names the term, and its tooltip explains it.

## Tooltips

- **`EffectText`** (`ui/common/text/effect_text.tscn`), a RichTextLabel, draws each tag in its
  group's colour and the rest plain. Hovering a keyword shows its `KeywordTooltip`; leaving it
  hides it.
- **`KeywordTooltip`** (`ui/common/text/keyword_tooltip.tscn`): the name in the keyword's
  colour (Alegreya), the explanation below; a style guide tooltip, at most 320 units wide.
  Several stack in a column beside the card, kept inside the screen: right of the card, else
  left of it. A card in a row of choices (the starting heirloom offer's rows) opens its column
  under itself, else over itself, so it covers no other choice (`EffectText.tooltip_placement`,
  BUG-054). When that spot would still cover another choice, the card's other sides are tried
  (`EffectText.tooltip_avoid`, which the starting offer sets to its other cards; P19 question 47).
- **Keyboard and controller.** Key or pad focus on the card holding the text (its nearest
  focusable ancestor) shows one tooltip per distinct keyword of every `EffectText` on that card,
  in one column on the card's first text; focus leaving hides them. While it shows, hovering a
  keyword in any text on the card adds no second column. Mouse focus shows none. No input action
  is added.
- **Unit detail** (BF10): up and down step focus from Close through the rows that show text (each
  gear row with text under its name, an enemy's signature move, each trait, heirloom and curse
  row), the body following, so each focused row is a card showing its keywords; past the last row
  and above Close they scroll the body, and accept on a row closes the detail as Close does. The
  focused row draws the theme's focus look on its edge, its contents 4 units inside (the style
  guide's row gap), so the outline never touches the text. The mouse never focuses a row.
- **The rune menu** (BF10), like the shop panels (BF9): while one of its rows holds key or pad
  focus, the focused rune's keywords show as one column beside the menu.
- **The HUD rune bar** (UL12): the pointed rune's line under the slots is an `EffectText`. While
  a rune's circle is pointed at, by key or pad focus or by the mouse, its keywords show as one
  column beside the bar, as the heirloom bar's tooltip does: the line hides as the mouse leaves
  the circle, so the mouse can't reach it. Discard, an empty slot and the bar's refusals (such as
  "Your runes act on your own map only.") are plain words with no column.
- **The heirloom bar's tooltip** shows its keywords' tooltips whenever it opens, by hover or
  focus: the mouse can't reach it (pointing away hides it).
- **Surfaces:** the item offer card, the heirloom offer card, the Armory and Guildhall stock
  cards (an heirloom's or rune's details and an item's effect lines), the purchase and Guildhall
  panels' details, unit detail's trait rows, gear rows and an enemy's signature move, the battle's
  rune menu and HUD rune bar, the heirloom bar's tooltip, and the event screen: the story's text
  and its "You chose" line (tooltips under the text), each option card's text, gains and curse,
  and the outcome's line, text and changes. Event texts carry their tags in `data/events/`
  (BUG-130). No focusable control holds the outcome summary, so key or pad focus on Leave, Fight
  or Team shows all of its keywords as one column. The battle log stays plain.

## Glossary entries

| Keyword | Id | Colour | Draft explanation | Your wording |
|---------|----|--------|-------------------|--------------|
| Block | `block` | Block | Absorbs damage after armor, before HP. Clears when its side's phase starts. | |
| Armor | `armor` | Block | Gained at the start of each exchange: DEF against Physical, RES against Magic, plus terrain. Absorbs damage first; gone when the exchange ends. | |
| Stance | `stance` | Accent | Each hit whose damage reaches HP removes 1; at 0 the unit is Exposed. Refills at Phase Start. | |
| Exposed | `exposed` | Danger | Has no Stance left: it can be crit and shoved, and it can't counterattack. | |
| Smash | `smash` | Danger | Power weapons: Block and armor count half against this unit's hits. | |
| Slip | `slip` | Danger | Nimble weapons: once per exchange, a hit costs Stance even when it doesn't reach HP. | |
| Steadfast | `steadfast` | Block | Loses at most 1 Stance per exchange. Balance weapons give it. | |
| Mitigation | `mitigation` | Block | Subtracted from each hit's damage by effects ("take 5 less damage"). DEF and RES are armor. | |
| Phase Start | `phase_start` | Accent | A side's turn begins: its Block clears and its Stance refills, then effects apply. | |
| Phase End | `phase_end` | Accent | A side's turn ends. Effects that last until Phase End stop. | |
| Attack | `attack` | Danger | A hit's damage before Mitigation: weapon damage plus MGT and bonuses. | |
| Attack Speed | `attack_speed` | Accent | SPD minus any weight over CON. Being 4 or more faster gives extra turns in an exchange. | |
| AtkX | `atk_x` | Danger | How many attacks the unit makes each turn of an exchange. | |
| Hit | `hit` | Accent | The chance an attack lands, lowered by the target's Avoid. | |
| Avoid | `avoid` | Accent | Lowers the Hit of attacks against this unit. Comes from terrain and effects. | |
| Crit | `crit` | Danger | The chance a hit is critical. Only Exposed units can be crit. | |
| CritX | `crit_x` | Danger | How much a critical hit multiplies the attack: ×2, or ×3 with a dagger. | |
| Movement | `movement` | Block | How many tiles a unit can move each turn. | |
| Range | `range` | Danger | How many tiles away a weapon can attack or counter. | |
| HP | `hp` | Heal | Health. A unit at 0 HP is defeated. HP carries over between combats. | |
| MGT | `mgt` | Accent | Might: adds to weapon damage and to staff healing and Block. | |
| SPD | `spd` | Accent | Speed: the base of Attack Speed. | |
| DEF | `def` | Block | The unit's armor against Physical damage in each exchange. | |
| RES | `res` | Block | The unit's armor against Magic damage in each exchange. | |
| CON | `con` | Accent | How much weight a unit carries before it loses Attack Speed. | |
| Gold | `gold` | Accent | Earned in combats and events; spent at the Armory and Guildhall. | |
| XP | `xp` | Heal | Earned mostly at the end of each combat. Enough XP levels a unit up. | |
| Pouch | `pouch` | Accent | Holds one consumable, trinket or spare weapon. Using it takes the unit's action. | |
| Armory | `armory` | Accent | A shop for weapons, equipment, Pouch items and heirlooms. | |
| Guildhall | `guildhall` | Accent | A shop for recruits, runes and prefix re-rolls. | |
| Magic | `magic` | Accent | A damage type, met by armor from RES. | |
| Physical | `physical` | Accent | A damage type, met by armor from DEF. | |
| damage | `damage` | Danger | Lowers armor first (in an exchange), then Block, then HP. | |
| heal | `heal` | Heal | Restores HP, up to its maximum. | |
| Darkness | `darkness` | Darkness | Spreads across the map as turns pass. Units in it lose HP each turn; Block doesn't stop it. | |

The drafts come from game-vision.md (Combat, Stats, Run-wide resources, the darkness) and
the-darkness.md. Two points the sources leave open: the darkness's damage values are still to be
tuned in playtesting (game-vision.md), so its sentence names no number; and "Hit" is both the
accuracy value (the keyword) and a successful roll ("a hit", plain), so the tooltip explains the
value.

**Combat rework (December 1, 2026):** Armor, Smash, Slip and Steadfast are new drafts, and Block,
Stance, Exposed, Mitigation, CritX, DEF, RES, Magic, Physical and damage were redrafted for
[profiles-and-defense.md](profiles-and-defense.md); Parry was retired. The game's glossary data
(`data/keywords/keyword_glossary.tres`) holds these entries as listed.
