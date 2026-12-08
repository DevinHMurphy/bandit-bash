# Motion

Every transition is a Tween on `modulate`, a `ProgressBar` value or a Control's offset transform,
built for **Godot 4.7.1**. The board `png/out-of-battle/Motion.png` is the full spec. This file is
its text plus the in-battle motion.

## Tokens

| Token | Duration | Use |
|---|---|---|
| Instant | 100 ms | Presses, focus moving, hint bar swaps |
| Panel | 150 ms | Panels, tooltips, rows entering |
| Stage | 250 ms | Steps in a sequence, banners, ribbon |
| Screen | 400 ms | Screen to screen: 200 out, overlapping 200 in |
| Reveal | 600 ms | Bars filling and numbers counting up |

| Ease | Godot | Use |
|---|---|---|
| Enter | `TRANS_CUBIC`, `EASE_OUT` | Anything arriving |
| Exit | `TRANS_QUAD`, `EASE_IN` | Anything leaving |
| Move | `TRANS_SINE`, `EASE_IN_OUT` | Focus outline, map view, draw frame |
| Settle | `TRANS_BACK`, `EASE_OUT` | Rewards, level-ups, ribbon, pips. Use rarely. |

## Rules

- **Never block input.** A press during a transition jumps it to its end state. Only a 100 ms
  press animation ignores input.
- **Focus first.** Focus lands on its target when the enter starts, not when it ends.
- **One speed setting.** Every sequence follows the battle playback speed and skip.
- **Reduced motion** is an in-game option, because Godot can't read the system setting. It turns
  every move and scale into a 100 ms fade and shows numbers at their final value.
- **Chrome holds still.** The run bar and hint bar never animate in or out between screens; only
  their values change.
- **Co-op never waits on motion.** Your transitions run on your screen alone.

## Godot setup

- **One screen host.** A persistent scene holds RunBar, ScreenSlot, HintBar, FlyLayer and
  FocusRing. Out-of-battle screens are instanced into ScreenSlot, so old and new can overlap.
  Never `change_scene_to_file()` between out-of-battle screens.
- **A `Motion` autoload** holds the durations and eases, applies playback speed and reduced
  motion, and skips:
  `Motion.tween(node)` wraps `create_tween().set_speed_scale(Motion.speed)`, and
  `Motion.skip(t)` calls `t.custom_step(999.0)`.
- **Container children:** never tween `position` or `scale` inside a Container. Animate the
  offset transform instead (`offset_transform_enabled = true`,
  `offset_transform_pivot_ratio = Vector2(0.5, 0.5)`). Moves are 24 units at most.
- **One focus ring:** a Panel on the overlay with the 2-unit accent border. It tweens to the
  focused control's rect on `gui_focus_changed`. Clear the theme's focus stylebox.
- **Input during motion:** Godot doesn't block input while tweening, so accept or cancel during a
  sequence calls `Motion.skip()`. Set `mouse_filter = IGNORE` on controls at zero alpha.
- **Pixel art:** keep `TEXTURE_FILTER_NEAREST`. Fading a parent shows overlapping children through
  each other briefly; at 150–250 ms that reads fine, so no CanvasGroup is needed.

## Screen by screen (out of battle)

| Moment | What moves | Total | Built |
|---|---|---|---|
| Boot → main menu | Title fades up 8; menu rows stagger (40 ms); run card slides in from the right 24 | 400 ms | |
| Main menu → new run | Menu slides left 24 and fades; portrait fades in; stat tiles stagger | 400 ms | |
| Change commander (LB/RB) | Portrait crossfades and slides 16 in the direction of travel; stats tick; focus glides | 150 ms | |
| Start run → map | Stops appear floor by floor from the bottom, 30 ms per floor; the view eases to the current floor | 600 ms | UR22 |
| Choose a stop | Stop presses (0.95 → 1.08); route draws a dash (Stage); push in | 650 ms | UR22 |
| Enter event, camp, armory, guildhall, treasure | Run bar title crossfades; content rises 16 and fades; rows stagger (40 ms) | 250 ms | |
| Event: pick an option | Others fade to 40% and collapse; the pick slides to the top; the outcome fades in; gold and HP fly to the run bar | 500 ms | UR22; gold only, as the run bar shows no HP |
| Armory: buy | Tile pulses (1 → 1.04 → 1, Settle); icon flies to the unit or convoy; gold ticks down. Refused: 4-unit shake twice, reason below | 250 ms | UR22 |
| Camp: Feast | HP bars fill 80 ms apart; "+N" floats up and fades | 600 ms | UR22 |
| Battle won → victory | Board dims to 85%; ribbon unfurls (scale X, Settle); grade rows land; XP fills; level-up chip pops; rewards slide in last | 2.4 s | UR22, on UR13's fades, XP fill and rewards; each stage still moves on by press |
| Reward pick | Cards deal in from below, 60 ms apart; the chosen card lifts 8; the others fade | 400 ms | UR22 |
| Co-op: teammate votes | Their pip drops in (Settle); their chip fades | 150 ms | UR22; the chip is the seat's line in the vote status |
| Co-op: route draw | A frame steps through the voted stops, slowing over 1.2 s, from the shared seed; the winner pulses | 1.6 s | UR22; the seed is derived alike on every seat, nothing sent |
| Co-op: swap offer | Offer card slides in from the right 24 with one gold border pulse; it never takes focus | 150 ms | UR22, on the map's swap status |
| Leave a screen → map | Pull out: content fades, map scales 1.08 → 1 | 400 ms | UR22 |
| Pause | Screen dims to 60%; panel scales 0.98 → 1 and fades. `get_tree().paused`; pause UI uses `TWEEN_PAUSE_PROCESS` | 150 ms | |

**Built** names the step that built a row's sequence through `Motion`. A blank row is its screen
step's (its entry in the [plan](../../plans/2026-12-03-ui-redesign.md)) or not built yet. The
values UR22 chose where this table gives none are P24 500 to 519.

`png/out-of-battle/TransitionsPlay.png` is the first frame of an interactive prototype on the
canvas (slow-motion and reduced-motion switches included).

## In battle

The same tokens, eases and rules apply. The battle playback speed and skip already govern
everything.

| Moment | What moves | Total |
|---|---|---|
| Phase and result banners | 250 ms in, 900 ms hold, 250 ms out, over the map centre. Any press skips | 1.4 s |
| Radial menu: open | The plate grows from 60% (180 ms, Enter). Wedges pop out clockwise from Attack, 20 ms apart (160 ms, Settle). The readout rises 8 (140 ms) | 300 ms |
| Radial menu: point | The new wedge slides out 6 and turns gold (90 ms); the notch turns to it (120 ms, Move). No input delay | 90–120 ms |
| Radial menu: choose (A) | Others fade (100 ms); the chosen wedge swells to 108%, then the ring folds into the unit (160 ms, Exit) | 260 ms |
| Radial menu: cancel (B) | Everything folds into the unit at once (Exit); the unit slides back | 140 ms |
| Radial menu: peek (hold RT) | The ring fades to 15% while held | 120 ms |
| Defend tile in danger | The red edge pulses (600 ms, sine) until the enemy moves off | loop |
| Reinforcement point closes | Fades to grey; the log adds "‹Unit› closes the reinforcement point at ‹tile›" | 250 ms |
| Move preview | Intents re-plan for the hovered tile and tint light blue; a changed intent gets its own tint | Instant |

For the radial menu, use one Tween per wedge with `set_delay(i * 0.02)`, `TRANS_BACK` to open
and `TRANS_CUBIC` `EASE_IN` to close. Pivot each wedge at the ring centre. Choose by the
`Input.get_vector` angle snapped to 45°. Reduced motion turns it into fades only (100 ms).
`png/combat/CRadialMotion.png` is the first frame of an interactive demo on the canvas.
