# Proposed additions to `ui-style.md`

**Not applied.** Review these and merge the ones you want into `ui-style.md` by hand.

## Depth: no drop shadows

Separate layers with the panel colour, a 1-unit border or a dim layer behind a panel (60% for
pause, 85% for victory). Don't use drop shadows. Focus outlines and background glows are fine.

## Background glow

One radial gradient behind the focal art, drawn under all other content, with no blur and no
shader.

- Godot: a `TextureRect` with a `GradientTexture2D` (fill: radial, two stops: colour at alpha →
  alpha 0). Use `modulate` for strength and `mouse_filter = Ignore`, and make it the screen's
  first child.
- Event: the event's glow colour, or else the art's brightest warm hue sampled once at import.
  Centre at 30% / 45% of the screen, fading to 0 at 55%, alpha 0.10. The goblet gives red
  `#c8463c`.
- Map: gold `#d9b45a` at 0.06. Treasure: gold at 0.16. Camp: fire `#d98c3c` at 0.16. Main menu
  adds violet `#6b4fa0` at 0.10.

## Art in choices

Wherever the player picks a unit, weapon, map stop or heirloom, show its art beside the name:

- unit sprites in unit rows and chips
- 32×32 weapon art in weapon rows and slots
- the stop icon in vote rows
- heirloom icons in lists

## Icons beside text

Traits, heirlooms, menu actions, log types and objective lines carry a 16–24 unit icon. This
backs up the existing rule that colour is never the only signal.

## Empty slots

Show empty slots with a muted label ("No prefix", "Empty"). Don't hide them, so the layout and
the player's sense of what is possible stay stable.

## Battle style

Battle screens use the combat tokens in `tokens.json` (`combat`). Before merging, settle the
font and minimum-size questions in `open-questions.md` (1 and 2).
