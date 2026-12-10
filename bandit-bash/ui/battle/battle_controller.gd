# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     battle_controller.gd
# Author:
# Created:  November 4, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name BattleController
extends HintSource
## Turns the player's input on the battle screen into commands (Godot_FE's player FSM): the tile
## cursor, selecting a unit, its move and attack tiles and path, the action menu, the target
## picker, confirm, End Turn, the opening swap window and Start. It never changes combat state:
## what it offers comes from [TurnInputModel], whose actions already passed their commands' own
## validation; confirming submits that command to the encounter for the seat, and a rejection
## shows its reason in the [BattleMessage]. Panels go through one [PanelHost]: each stage that
## opens one pushes it, and cancel pops exactly one.[br]
## Picking another tile walks the token there locally first ([method BattleView.stage_walk]).
## Targets are one [TargetList], however picked; an attack, a staff or a shove confirms on a
## [ForecastPanel]. Move previews run on a worker thread, sweeping the seat's move tiles so a
## hover is a lookup ([method run_preview_frame]). [BattleScreen] binds it ([method bind]); the
## blocks below give every binding and stage, and [constant LIVE_ACTIONS] each stage's hints.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

# ============================================================
# INPUT MAP SETUP (Project Settings -> Input Map; ui_* are Godot's built-in actions). Each action
# lists its key, then its joypad binding in Xbox names (PlayStation in brackets); joypad buttons
# act on press exactly as the key does, except where noted:
#   "ui_up" / "ui_down" /   -> arrow keys;    (IDLE, MOVE, SWAP, SWAP_PICKED: move the cursor one
#   "ui_left" / "ui_right"     d-pad, left       tile. In a panel the focused row takes them first
#                              stick (built-in   and moves focus instead. A held d-pad direction or
#                              defaults, as      stick push repeats through pad_repeat, the keys
#                              Godot_FE's)       through the system's key echo)
#   (mouse motion)                            (IDLE, MOVE, TARGET, PAIR_TARGET, SWAP, SWAP_PICKED:
#                                                the cursor follows the mouse over the board. In
#                                                TARGET and PAIR_TARGET, over a listed target it
#                                                makes that target current)
#   "ui_accept"             -> Enter, Space;  (on the board: confirm the cursor's tile; in MOVE on
#                              A [Cross]         another move tile that starts the walk there
#                                                (WALK). In a panel the focused row takes it first
#                                                and is pressed; in TARGET and PAIR_TARGET that row
#                                                is the current target's. While playback runs it
#                                                skips it, as skip_playback does)
#   (Left Mouse Button)                       (confirm the tile under the mouse; on a panel row the
#                                                row takes the click. In TARGET and PAIR_TARGET a
#                                                click on any listed target picks it, as its row
#                                                would; for a rune, a click elsewhere says why
#                                                nothing there can be picked. While playback runs
#                                                a click on the board skips it, as skip_playback
#                                                does; a HUD control takes its own click first)
#   "target_next"           -> E; RB [R1]     (TARGET, PAIR_TARGET, CONFIRM: the next target,
#                                                wrapping, keeping the weapon where it can; in
#                                                CONFIRM the forecast
#                                                or question follows. IDLE: the cursor and camera
#                                                go to the next of the seat's units that can act.
#                                                DETAIL: the detail shows the next unit of its
#                                                side, wrapping (Godot_FE's details screen did).
#                                                Deliberate reuse by stage, as Godot_FE's bumpers.
#                                                Harmless elsewhere and with one target)
#   "target_prev"           -> Q; LB [L1]     (as target_next, backwards)
#   "ui_cancel"             -> Escape;        (step back one stage. Read in _input, before the
#                              B [Circle]        pause menu's _unhandled_input, and only consumed
#                                                when there is a stage to step back from: in IDLE
#                                                and SWAP, and while input is ignored (below, WALK
#                                                included), it is left to open the pause menu --
#                                                deliberate reuse of one key by stage. From ACTION
#                                                it snaps the walked token back. B is Godot_FE's
#                                                back and acts as Escape does)
#   "open_menu"             -> no key;        (a tap, acting on release, opens the pause menu in
#                              Menu [Options]    every stage: the pause menu reads it, never this
#                                                node. SWAP, SWAP_PICKED, IDLE, MOVE: held for the
#                                                hold length it acts once, as end_turn held does,
#                                                and its release is taken here in _input so the
#                                                menu doesn't open; let go sooner it is a tap)
#   (Right Mouse Button)                      (SWAP, SWAP_PICKED, IDLE, MOVE on a unit, no HUD
#                                                control under the mouse: opens its detail
#                                                (DETAIL), the selection kept. Elsewhere: step
#                                                back one stage, as
#                                                ui_cancel; nothing in IDLE, SWAP and WALK)
#   "end_turn"              -> T; no pad      (IDLE, MOVE: a tap, acting on release, is End Turn,
#                              binding (the      asking first while units can act; held for the
#                              pad holds         hold length it ends the turn with no question.
#                              open_menu)        SWAP, SWAP_PICKED: a tap or a hold is Start --
#                                                deliberate reuse, as the turn bar's button
#                                                reads Start there. Harmless elsewhere)
#   (the hold)                                (end_turn and open_menu: a press in SWAP,
#                                                SWAP_PICKED, IDLE or MOVE starts it; it acts once,
#                                                when it has been held Motion's Reveal length
#                                                (600 ms); a release before is a tap. It is dropped,
#                                                and its release then acts as nothing more than a
#                                                tap of open_menu, when input stops being taken,
#                                                the stage leaves those four or moves between the
#                                                swap window and the turn, or the tree pauses.
#                                                Its hint fills as it goes: get_hold_progress())
#   "fast_forward"          -> F (hold);      (a press is read only while playback runs and in
#                              RT [R2] (hold)    WALK; elsewhere it holds nothing and sends no
#                                                co-op notice, and only a release is read (RT is
#                                                intent_info in IDLE and MOVE; in ACTION the menu
#                                                reads it as its peek, ActionMenu). While
#                                                held, the board plays its waits and animations,
#                                                WALK's walk
#                                                included, BattleView.fast_forward_speed times
#                                                faster, in order, and while playback runs Motion's
#                                                speed is that multiplier; released, normal speed.
#                                                The trigger counts as held past halfway. A key
#                                                moment (a player unit's defeat, an attack with
#                                                the Boss) lets the hold go until it is released
#                                                and pressed again, solo and co-op: only the
#                                                released-to-pressed edge is a press, so a held
#                                                trigger's motion events, like a key's echo, turn
#                                                nothing back on. Co-op: on a map other
#                                                players have units on, fast only while each of
#                                                them holds too (their NetRelay FAST_FORWARD
#                                                notices))
#   "skip_playback"         -> X; LT [L2]     (read only while playback runs: the board skips it
#                                                behind a fade to black, BattleView.skip_playback,
#                                                stopping before a key moment, which then plays
#                                                at normal speed. Harmless during a skip, so a
#                                                trigger's stream of motion events is too. LT is
#                                                ally_maps once playback settles)
#   "ally_maps"             -> M; LT [L2]     (not read here: CoopBattle reads it in a co-op
#                                                battle, on a press begun once playback settled,
#                                                with no unit selected or picked)
#   "toggle_danger_zone"    -> R; RS press    (any stage, even during playback, while a session is
#                              [R3]              bound and still fought: shows or hides the danger
#                                                zone. It changes no state, so it isn't held back)
#   "cycle_weapon"          -> C; X [Square]  (FORECAST, the forecast panel open in CONFIRM: the
#                                                forecast and the command move to the target's next
#                                                weapon, wrapping. Harmless elsewhere, and with one
#                                                weapon; Q / E are targets, not weapons, unlike
#                                                Godot_FE. X is open_runes in every other stage)
#   "forecast_details"      -> Tab; Y         (FORECAST, FORECAST_DETAILS: swaps an exchange's
#                              [Triangle]        forecast for its breakdown and back, as the
#                                                panel's Details does; cancel in the breakdown
#                                                shows the forecast again. Read in _input, before
#                                                the GUI takes Tab as ui_focus_next. Harmless with
#                                                no breakdown (a staff, a shove, a rune) and
#                                                elsewhere, where Y is find_objective)
#   "toggle_save_debug"     -> F3; no pad     (read by the save debug panel, in debug builds; not
#                              binding           read here. The panel is a developer's tool, and
#                                                the bar hides its hint on a pad)
#   "open_runes"            -> V; X [Square]  (IDLE, MOVE: focuses the rune bar (RUNE_SLOTS) on its
#                                                first rune that can be cast. RUNE_SLOTS: closes
#                                                it, as cancel does. Anywhere else but FORECAST, or
#                                                while the bar is refused (rune_bar_reason), the
#                                                message says why and nothing changes, playback
#                                                included. Not read in FORECAST, where X is
#                                                cycle_weapon)
#   (Left Mouse Button on the rune bar)       (a rune: as accept on it in RUNE_SLOTS, from IDLE,
#                                                MOVE or RUNE_SLOTS; its corner X: the discard
#                                                question. Refused, the message says why. A click
#                                                on the board in RUNE_SLOTS closes the bar)
#   ui_left / ui_right /    in RUNE_SLOTS     (GUI focus moves inside the bar: left and right
#   ui_up / ui_down                              between runes, wrapping; down to a rune's Discard,
#                                                up back. The bar's own focus links; never read
#                                                here)
#   "unit_detail"           -> Ctrl; LS [L3]  (SWAP, SWAP_PICKED, IDLE, MOVE: opens the detail of
#                                                the unit under the cursor, else of the selected
#                                                or picked one (DETAIL); with
#                                                neither, harmless. DETAIL: closes it, as Back
#                                                does. Godot_FE's "details" key; its Square went
#                                                to cycle_weapon. A right click on a unit and the
#                                                unit panel's Details button are the mouse's ways
#                                                in, Right Mouse Button its way out, as everywhere)
#   ui_up / ui_down in DETAIL                 (scroll the detail's body while it overflows; the
#                                                Close button keeps focus. Harmless otherwise)
#   "event_log_focus"       -> L; View        (IDLE, MOVE: opens the event log and focuses it
#                              [Create]          (EVENT_LOG) on its header. EVENT_LOG: leaves,
#                                                collapsing it if this opened it; cancel leaves it
#                                                open. Harmless elsewhere)
#   "heirloom_bar_focus"    -> H; RS pushed   (IDLE, MOVE: focuses the heirloom bar (HEIRLOOM_BAR)
#                              left [R stick]    on its last focused icon. HEIRLOOM_BAR: closes it,
#                                                as cancel does. Harmless elsewhere and with no
#                                                icons. The stick counts only when its horizontal
#                                                push is past the deadzone and larger than its
#                                                vertical one, so a slanted scroll never grabs
#                                                focus; once per push, until it is let back. Pushed
#                                                right it does nothing: RS right is unbound)
#   ui_left / ui_right in   HEIRLOOM_BAR      (GUI focus moves between the icons, wrapping; up and
#                                                down stay. The bar's own focus links; never read
#                                                here. Hovering an icon shows its tooltip anywhere)
#   "event_log_scroll_up" / -> PageUp /       (any stage, even during playback, while the log shows:
#   "event_log_scroll_down"    PageDown; RS      open and no panel over it. One page up or down; a
#                              up / down         key repeats by its echo, the stick by pad_repeat's
#                              [R stick]         delays while held, counted only while its vertical
#                                                push is the larger. Back at the bottom, the log
#                                                follows new lines again. Harmless while it fits)
#   ui_up / ui_down         in EVENT_LOG      (scroll the log a line, read in _input before the
#                                                GUI; accept presses its header, the one control
#                                                it focuses: its filters are Combat options')
#   (mouse on the event log)                  (the wheel scrolls it, its header collapses or opens
#                                                it, "↓ N new" returns to the newest line: the
#                                                GUI's own, in any stage. A click on the board in
#                                                EVENT_LOG closes it)
#   "find_objective"        -> G; Y           (IDLE, MOVE: the cursor and camera go to what the
#                              [Triangle]        objective marks, the next one from a marked tile,
#                                                wrapping (ObjectiveFinder): the marked enemies
#                                                left, or the seize or defend tiles. MOVE keeps the
#                                                selection and draws the path there. Rout and
#                                                Survive mark nothing: harmless, its hint hidden.
#                                                Y is forecast_details on the forecast)
#   "intent_info"           -> I; RT [R2]     (IDLE and MOVE, the hint contexts, not a forecast's:
#                              pressed           opens the description of the enemy under the
#                                                cursor, or closes it. It closes when the cursor
#                                                leaves that enemy. Harmless on an enemy with no
#                                                intent shown, its hint hidden. The trigger counts
#                                                once per push past halfway, as fast_forward's)
#   "menu_attack" ...       -> A U W V I S D   (ACTION: read by the radial menu (ActionMenu's own
#   "menu_demolish"            (keys only)       block), each acting on its wedge at once. In
#                                                MOVE with a second move pending (MOVE_AFTER),
#                                                menu_wait (W) waits where the unit stands. Not
#                                                read anywhere else, so V and I stay open_runes
#                                                and intent_info there)
#   ui_up / ui_down /       in ACTION         (the menu points at a wedge, snapped to 45°; the
#   ui_left / ui_right                           left stick too. Read by ActionMenu, never here)
# Bindings follow the redesign's Bindings table (the P24 plan). X (open_runes, cycle_weapon), LT
# (skip_playback, ally_maps) and RT (fast_forward, intent_info) each carry two actions, read by
# stage as LB and RB are: each stage
# reads only its own (LIVE_ACTIONS' rows), so the chain in _unhandled_input checks the stage
# before the action wherever a button is shared. Every other pad input is bound to one action.
# While a command's playback runs, the token walks to its picked tile (WALK), the map's combat is
# over, or the seat has no turn, every input but fast_forward, skip_playback (and accept and a
# board click, which skip as it does while playback runs), toggle_danger_zone,
# the event log's scrolling, open_runes (which only says why it can't) and open_menu's tap (the
# pause menu's) is ignored: that guard is deliberate, not a missing check (Godot_FE took no input
# until a walk arrived either). skip_playback does nothing in WALK, as no fact plays.
# pad_repeat still sees the d-pad and stick then, so a direction released during playback stops
# repeating.
# Control hints: LIVE_ACTIONS (below the state block) lists, per stage, the actions above that act
# there, with the panels' focus moves, the pause menu's Esc and open_menu and the save debug
# panel's F3; the hint bar shows them with their keys or glyphs, filling the held one's. A binding
# whose meaning or stage changes here changes that table in the same edit.
# ============================================================

# --- Turn input stage (meaningful once bind() has a session) -------------------------------
# INACTIVE:    nothing to do: unbound, the combat is over, the seat has no turn (another phase,
#              or it ended its turn), or a sent command's playback is running. Input is ignored
#              and the board shows no selection.
# SWAP:        the opening swap window, before the seat's Start. Cursor free. Accept on one of
#              the seat's units that has a swap partner, or a swap visitor that has a free
#              deployment tile, picks it (SWAP_PICKED). end_turn (tapped or held), open_menu
#              held or the window's Start sends StartCommand. Cancel is left to the pause menu.
#              No intents
#              exist yet; the danger zone shows unless toggled off, and goes off at Start.
#              unit_detail or a right click on a unit opens its detail (DETAIL), as in IDLE.
# SWAP_PICKED: a unit picked to swap; its partners' tiles, or a visitor's free deployment tiles
#              (TurnInputModel.opening_moves), show on the move overlay. Accept on one sends the
#              swap or the move (UnitTurnCommand OPENING_SWAP) with no confirm; accept
#              elsewhere is inert. unit_detail opens the detail of the unit under the cursor,
#              else the picked one, a right click on a unit that unit's (DETAIL), the pick and
#              its partners' tiles kept. Cancel -> SWAP.
# IDLE:        the seat's player phase, nothing selected. Cursor free. Accept on a unit that can
#              act selects it (MOVE); on an enemy toggles its range on the enemy range overlays,
#              red for what it could attack and purple for what it could support (Godot_FE
#              toggle_selected_unit); elsewhere inert -- Godot_FE's game menu on an empty tile is
#              not ported, End Turn has its own key and button. Q / E move the cursor and camera
#              to the next or previous of the seat's units that can act (cycle_unit), selecting
#              nothing; find_objective to what the objective marks (find_objective). In every
#              stage the cursor on an enemy narrows the intent lines to its own; intent_info
#              opens its description (the mouse over its chip shows it wherever chips show).
# MOVE:        a unit selected: its move, attack (red) and support (purple) tiles drawn, and the
#              path to the cursor while
#              the cursor is on a move tile, with that tile's move preview (requested on each
#              hover and drawn on the next frame when the sweep has done it, else started on the
#              worker thread by run_preview_frame and drawn when it finishes; cleared off a move
#              tile and on leaving for any stage but WALK to CONFIRM; one still running finishes
#              into the sweep's done ones); the intent display shows the preview's intents,
#              previewed, and the live ones until one is drawn and once it clears, and the HP
#              bars pulse what those intents would take (BattleView.show_preview_damage) until
#              the forecast opens. The danger zone stays the board's here.
#              Accept on another move tile walks the token there (WALK); on its own tile it opens
#              the action menu at once (ACTION); elsewhere inert. With a second move pending (the
#              MOVE_AFTER hint context) there is no menu: accept on its own tile, or W, sends Wait;
#              on another move tile the walk (WALK) sends the move once it arrives.
#              find_objective moves the cursor as in IDLE, the selection kept. Either way the
#              picked tile's preview is kept (below). Cancel -> IDLE.
# WALK:        the token walks the path to the picked tile at the playback walk speed
#              (BattleView.stage_walk), locally: the session is untouched. No overlay; the path
#              and cursor stay. Every input is ignored, as in playback, but is_settled() holds, so
#              the hint context is WALK, not PLAYBACK. On arrival (staged_walk_finished) the action
#              menu opens: ACTION, with MOVE, not WALK, as the stage Cancel returns to.
# ACTION:      the radial action menu (ActionMenu) on top of PanelHost, its ring on the unit; the
#              token stands on the picked tile and the cursor on it, and board clicks and hovers
#              are inert. A greyed wedge shows the game's reason (TurnInputModel.refusals_at). An
#              action with targets opens the target picker (TARGET), but Attack with one target
#              opens its forecast at once (CONFIRM), nothing to pick; Rune opens the rune menu
#              (RUNE); Item opens the Pouch (POUCH); Wait sends at once, as Godot_FE's Wait does.
#              Holding fast_forward peeks. Cancel -> MOVE, the token snapped back to its tile at
#              once (Godot_FE walked it back; question 34 (3) snaps).
# POUCH:       the Pouch's panel for its item (PouchViewModel): Use (POUCH_USE) opens the item
#              target pick (TARGET, the POUCH_TARGET context, the cursor a crosshair), where a row,
#              accept or a click on a taker sends the use with no confirm; Swap (POUCH_SWAP) sends
#              the swap; a trinket, key or lockpick (POUCH_PASSIVE) offers only Back. Cancel ->
#              ACTION.
# RUNE:        the unit menu's rune menu, on the unit's own tile only: one row per rune that can be
#              cast on that unit (TurnInputModel.runes_for_unit), the focused one's text under
#              them. Board clicks and hovers are inert. A unit rune's row opens its confirm on the
#              unit (CONFIRM); Recall's opens the unit's partners (PAIR_TARGET). Cancel -> ACTION.
# RUNE_SLOTS:  the rune bar focused by open_runes from IDLE or MOVE (the selection, its overlays
#              and the cursor kept, the hover preview and path dropped). The arrows move focus in
#              the bar; accept on a rune opens the target picker on its targets (TARGET), on a
#              Discard the discard question (DISCARD_CONFIRM). Board clicks close it, as cancel
#              and open_runes do -> the stage it was opened from.
# DISCARD_CONFIRM: the confirm dialog before a rune is discarded, from the bar: Confirm sends
#              DiscardRuneCommand. Cancel or Back -> the stage it was asked from (IDLE, MOVE or
#              RUNE_SLOTS).
# TARGET:      the action's TargetList, built once when it was chosen, and the target picker
#              listing it. Every target is outlined (TargetMark) and its tile drawn, purple for
#              Staff, Item and a player-side rune, the move colour for Recall, red for the rest;
#              every outline at one strength, the current target's row focused and the cursor,
#              shown as the crosshair (TileCursor.is_reticle), on it. Q / E, a focused row and
#              the mouse over a target move the current target; the cursor follows the mouse
#              elsewhere. The panels dock in the right column's place (is_docked); the map keeps its
#              size. A row, accept, or a click on a target's tile opens the confirm for that target
#              (CONFIRM); Recall's opens its partners (PAIR_TARGET). A rune's picker lists its
#              refused units greyed, with why, after its targets; a click on any tile that isn't a
#              target puts the rune's refusal in the message (TurnInputModel.rune_refusal). Spark's
#              current keg, and Demolish's current target when it is a powder keg, also draw the
#              keg's whole chain of blasts (its preview's tiles). Attack lists only enemies;
#              Demolish lists standing debris and kegs, which take marks, clicks and Q / E as units
#              do, drawn red as Attack's.
#              Cancel -> ACTION, or for a rune from
#              the bar the stage the bar was used from (IDLE, MOVE or RUNE_SLOTS), cursor back.
# PAIR_TARGET: Recall's second unit: as TARGET, on the first unit's partners, with the first unit
#              outlined as picked (TargetMark.Spec.is_picked). A row, accept or a click on a
#              partner opens the confirm (CONFIRM). Cancel -> TARGET, on the first unit; RUNE when
#              the unit menu's Recall picked the unit itself.
# CONFIRM:     Attack, Demolish, Staff, Shove, Rune: the forecast panel (forecast_panel_scene set),
#              whose Confirm sends the command of the weapon shown; cycle_weapon and Next weapon
#              move to the target's next weapon. While it is open the board flashes the HP and
#              Stance its forecast predicts on every unit it changes, following each target and
#              weapon change, cleared when it closes; a rune's also draws the tiles its cast acts
#              on, Spark's chain included, and an exchange's the blasts of every keg it sets off.
#              Item, or no forecast scene: the confirm dialog, whose
#              Confirm sends the command. Q / E move to the next target and the panel follows; the
#              outlines and the crosshair stay. The panel docks in the right column's place
#              (is_docked), the map keeping its size. forecast_details (Details) swaps the forecast
#              for its breakdown and back; cancel with the breakdown open shows the forecast again,
#              staying in CONFIRM. Cancel or Back -> TARGET (PAIR_TARGET for Recall), on the target
#              shown, back to its first weapon; RUNE for the unit menu's unit rune; ACTION for a
#              one-target attack, the cursor back on the unit.
# END_CONFIRM: End Turn's question while units can still act: Confirm sends EndTurnCommand.
#              Cancel or Back -> the stage it was asked from (IDLE or MOVE).
# DETAIL:      a unit's detail panel (UnitDetailPanel) over SWAP, SWAP_PICKED, IDLE or MOVE, for
#              the unit under the cursor, else the selected one, either side. The board is inert:
#              no cursor, no clicks, the swap window hidden; MOVE's overlays and path and
#              SWAP_PICKED's partners stay drawn, MOVE's hover preview is dropped and asked again
#              on return. Up and down step focus from its Close through its rows with
#              text, each showing its keywords, and scroll it past either end; accept closes it
#              from any of them; Q / E, the shoulder buttons and its Previous and Next show its
#              side's other units. Cancel,
#              Close or unit_detail -> the stage it was opened from, with its selection and cursor
#              as they were, whichever unit it ended on. Opened through _history like any panel,
#              so it is never left open by a command (none can be sent from it).
# EVENT_LOG:   the event log opened and focused by event_log_focus from IDLE or MOVE (the selection,
#              its overlays, path and cursor kept, the hover preview dropped and asked again on
#              return). event_log_focus leaves it as it found it, collapsed if it opened it; any
#              other way out leaves it open, for the scroll actions.
#              Up and down scroll it a line; accept presses its header. The board is inert; a
#              click on it, cancel or event_log_focus -> the stage it was opened from. No command
#              is sent from it.
# HEIRLOOM_BAR: the heirloom bar focused by heirloom_bar_focus from IDLE or MOVE (kept and dropped
#              as EVENT_LOG keeps and drops them). Left and right move focus between its icons,
#              each showing its tooltip; accept does nothing. The board is inert; a click on it,
#              cancel or heirloom_bar_focus -> the stage it was opened from. No command is sent.
# While a unit is selected its tile shows the selected frame (TileCursor.show_selected), on the
# picked tile once the token stands there.
# There is no separate forecast stage: the forecast is CONFIRM's panel, as Godot_FE's forecast
# took the confirm. The walk before the action menu is the board's alone: the move and the action
# are still one command, so the session changes only on Confirm, and its playback finds the token
# already on its tile and doesn't walk it again (BattleView._on_unit_moved). Another seat's screen
# never staged it, so a co-op partner sees the walk in that playback. From WALK to CONFIRM the
# intents, the danger zone and the darkness number are the picked tile's move preview's
# (question 35 (1)), still running on its worker when the pick comes before it finished, so no
# intent line points at the tile the unit left; the board's show until it is drawn. Cancel's snap
# back to MOVE clears it, and the session's return. The forecast walks the command's path itself.
# Cycling changes no state: each weapon has its own command (TargetOption.commands),
# where Godot_FE equipped the weapon on the unit at each step and left it equipped on Back. Q / E
# are inert in SWAP, SWAP_PICKED, MOVE, WALK, ACTION, RUNE, END_CONFIRM, RUNE_SLOTS,
# DISCARD_CONFIRM, EVENT_LOG and HEIRLOOM_BAR: cycling units there would drop the selection or
# the panel under way. In DETAIL they step the detail through its side, as Godot_FE's details
# screen did.

# The rune bar (RuneBar) casts any held rune at any point of the player phase, outside the action
# economy: from IDLE and MOVE, by a click on a rune or by open_runes then accept, with no unit
# needed and after every unit has acted. Elsewhere (WALK to CONFIRM, END_CONFIRM, DETAIL, a rune
# under way) it is refused, as in another phase, during playback and with no runes; the bar dims
# and says why (rune_bar_reason). A rune from the bar or a discard returns, once its playback
# settles, to the stage it was used from: IDLE, or MOVE with the same unit selected while it can
# still act, the cursor where it was. A cast changes no unit's acted state (CastRuneCommand).
# The event log (EventLog) shows whenever no panel is open (set_covered) and scrolls by
# event_log_scroll_* in any stage it shows in, playback included; it takes focus only in EVENT_LOG.
# Global: cancel pops exactly one stage (_history), and one panel with it; WALK is never on
# _history. While a co-op panel holds input (set_held()) the stage is rebuilt with nothing
# selected and nothing is read but fast_forward; releasing rebuilds it again. Sending a command
# flushes every panel, stage and mark but leaves a staged token where it stands, hides the
# intents, and waits in INACTIVE; when its playback settles (on a client's mirror, once the host
# has also settled it: CampaignService.combat_settled) the stage, the
# danger zone and the intents are rebuilt from the session, a staged walk still standing (the
# command rejected) snapping back: a rejection's reason shows and the flow returns to IDLE, a unit
# with a second move pending reopens MOVE on its new tile, and otherwise IDLE, SWAP or INACTIVE as
# the session stands.
# Hint contexts (LIVE_ACTIONS, get_hint_context()) are these stages' names, POUCH split by panel
# (POUCH_USE, POUCH_SWAP, POUCH_PASSIVE), MOVE_AFTER for MOVE with a second move pending,
# POUCH_TARGET for TARGET on the Pouch item, and three more:
# FORECAST is CONFIRM on the forecast panel (FORECAST_DETAILS with its breakdown open, a fourth,
# where cancel shows the forecast again, up and down walk its steps, and accept, left and right
# act only from its buttons); PLAYBACK is any stage while a command's playback runs
# (only fast_forward, skip_playback, toggle_danger_zone and the pause menu's Esc and open_menu
# act, accept and a board click skipping as skip_playback does), the final playback after the
# battle is decided included, until it settles and the end
# banner shows; PAUSED is the pause menu open over any stage, where this node is paused and the
# menu takes the arrows, accept, Esc and open_menu; BOARD_KEY is PAUSED with the menu's board key
# shown, where up and down step through its rule rows and accept and Esc go back to the menu. In
# multiplayer the menu doesn't pause, so neither ever comes. With nothing bound, or the combat
# over and its playback settled, there is no context.
## The steps of turn input; see the block above.
enum Stage {
	## Nothing to do; input is ignored.
	INACTIVE = 0,
	## The opening swap window, nothing picked.
	SWAP = 1,
	## The opening swap window, one unit picked.
	SWAP_PICKED = 2,
	## The player phase, nothing selected.
	IDLE = 3,
	## A unit selected, picking its tile.
	MOVE = 4,
	## The action menu.
	ACTION = 5,
	## The target picker.
	TARGET = 6,
	## The confirm dialog before a targeted action is sent.
	CONFIRM = 7,
	## End Turn's question while units can still act.
	END_CONFIRM = 8,
	## The token walking to the picked tile before the action menu opens.
	WALK = 9,
	## A unit's detail panel, opened from SWAP, SWAP_PICKED, IDLE or MOVE.
	DETAIL = 10,
	## The rune menu, opened by the action menu's Rune.
	RUNE = 11,
	## Recall's second unit, picked after its first.
	PAIR_TARGET = 12,
	## The rune bar focused by open_runes, from IDLE or MOVE.
	RUNE_SLOTS = 13,
	## The question before a rune is discarded from the bar.
	DISCARD_CONFIRM = 14,
	## The event log focused by event_log_focus, from IDLE or MOVE.
	EVENT_LOG = 15,
	## The heirloom bar focused by heirloom_bar_focus, from IDLE or MOVE.
	HEIRLOOM_BAR = 16,
	## The Pouch's panel, opened by the action menu's Item.
	POUCH = 17,
}

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY

# --- Live actions by hint context: the hint bar's one source ---------------------------------
# Each row is what acts in that context, read from the state and input blocks above: the arrows
# where they move the cursor or a panel's focus (a menu's and the picker's rows go up and down
# only; the forecast's and the dialogs' buttons sit side by side), Q / E in IDLE, DETAIL, TARGET,
# PAIR_TARGET and CONFIRM, accept wherever it picks, presses or confirms, cycle_weapon on the
# forecast only, open_runes in IDLE, MOVE and RUNE_SLOTS. ui_cancel is the pause menu's in SWAP,
# IDLE, PLAYBACK and INACTIVE (this node leaves Esc to it there), open_menu's tap is its in every
# row (its hold End Turn's or Start's in SWAP, SWAP_PICKED, IDLE and MOVE), and toggle_save_debug
# is the save debug panel's. A pad button shared by stage (X, LT) has only one of its actions in
# any row. Order is the bar's display order (HudScreen2 for IDLE and MOVE): open_menu stands after
# end_turn, whose pad hint it is, and after ui_cancel elsewhere. find_objective's key shows on the
# Objective panel's Find row, not the bar ([member ControlHintBar.panel_actions]).
# get_live_actions() leaves out what a row lists but can do nothing now (question 31 (a)): Q / E
# with one target and C with one weapon in TARGET, PAIR_TARGET, CONFIRM and FORECAST, end_turn
# where no Start or End Turn would be accepted (a co-op map with none of the seat's units), the
# danger zone in the final playback, unit_detail in SWAP, SWAP_PICKED, IDLE and MOVE with no unit
# to show, RUNE's up
# and down with one rune, FORECAST's up and down with no Details or Next weapon (a staff, a
# shove, a rune) and its forecast_details with no breakdown, DETAIL's up and down while its body fits and its Q / E while its side has one
# unit, open_runes in IDLE and MOVE while the
# bar is refused, RUNE_SLOTS' left and right with one rune held, the event log's scrolling (and
# EVENT_LOG's up and down) while it fits or doesn't show, event_log_focus with no log shown,
# heirloom_bar_focus with no icon shown,
# HEIRLOOM_BAR's left and right with one icon, and find_objective where the objective marks
# nothing (Rout, Survive). The scroll actions are in exactly the rows
# where no panel covers the log.
# tests/ui/hint_bar_cases.gd presses every action in every context it
# reaches, by key and by pad, and fails when one acts outside its row or a listed one does
# nothing; change a row with the blocks above.
# ASSUMPTION: (P24 428) fast_forward is listed only in PLAYBACK and WALK, the only contexts its
# press is read in, and in ACTION as the menu's peek; skip_playback only in PLAYBACK, as it is
# harmless otherwise. The menu letters are ACTION's alone, and menu_wait MOVE_AFTER's.
## The actions live in each hint context ([method get_hint_context]), as [StringName]s in the
## order the [ControlHintBar] shows them; see [method get_live_actions].
const LIVE_ACTIONS: Dictionary[StringName, Array] = {
	&"SWAP": [
		&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"unit_detail", &"end_turn",
		&"open_menu", &"event_log_scroll_up", &"event_log_scroll_down", &"toggle_danger_zone",
		&"ui_cancel", &"toggle_save_debug",
	],
	&"SWAP_PICKED": [
		&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"ui_cancel", &"unit_detail",
		&"end_turn", &"open_menu", &"event_log_scroll_up", &"event_log_scroll_down",
		&"toggle_danger_zone", &"toggle_save_debug",
	],
	&"IDLE": [
		&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"target_prev",
		&"target_next", &"end_turn", &"open_menu", &"open_runes", &"unit_detail", &"intent_info",
		&"toggle_danger_zone", &"event_log_focus", &"heirloom_bar_focus", &"event_log_scroll_up",
		&"event_log_scroll_down", &"find_objective", &"ui_cancel", &"toggle_save_debug",
	],
	&"MOVE": [
		&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"ui_cancel", &"end_turn",
		&"open_menu", &"open_runes", &"unit_detail", &"intent_info", &"toggle_danger_zone",
		&"event_log_focus", &"heirloom_bar_focus", &"event_log_scroll_up",
		&"event_log_scroll_down", &"find_objective", &"toggle_save_debug",
	],
	&"RUNE_SLOTS": [
		&"ui_left", &"ui_right", &"ui_up", &"ui_down", &"ui_accept", &"ui_cancel", &"open_runes",
		&"event_log_scroll_up", &"event_log_scroll_down", &"toggle_danger_zone",
		&"open_menu", &"toggle_save_debug",
	],
	&"EVENT_LOG": [
		&"ui_up", &"ui_down", &"ui_accept", &"ui_cancel",
		&"event_log_focus", &"event_log_scroll_up", &"event_log_scroll_down",
		&"toggle_danger_zone", &"open_menu", &"toggle_save_debug",
	],
	&"HEIRLOOM_BAR": [
		&"ui_left", &"ui_right", &"ui_cancel", &"heirloom_bar_focus", &"event_log_scroll_up",
		&"event_log_scroll_down", &"toggle_danger_zone", &"open_menu",
		&"toggle_save_debug",
	],
	&"DISCARD_CONFIRM": [
		&"ui_left", &"ui_right", &"ui_accept", &"ui_cancel", &"toggle_danger_zone",
		&"open_menu", &"toggle_save_debug",
	],
	&"DETAIL": [
		&"ui_up", &"ui_down", &"target_prev", &"target_next", &"ui_accept", &"ui_cancel",
		&"unit_detail", &"toggle_danger_zone", &"open_menu", &"toggle_save_debug",
	],
	# ASSUMPTION: (P24 437) the second move keeps MOVE's actions, open_runes among them.
	&"MOVE_AFTER": [
		&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"menu_wait", &"ui_cancel",
		&"end_turn", &"open_menu", &"open_runes", &"unit_detail", &"intent_info",
		&"toggle_danger_zone", &"event_log_focus", &"heirloom_bar_focus", &"event_log_scroll_up",
		&"event_log_scroll_down", &"find_objective", &"toggle_save_debug",
	],
	&"ACTION": [
		&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"menu_attack", &"menu_use",
		&"menu_wait", &"menu_rune", &"menu_item", &"menu_shove", &"menu_demolish", &"ui_cancel",
		&"toggle_danger_zone", &"fast_forward", &"open_menu", &"toggle_save_debug",
	],
	&"POUCH_USE": [
		&"ui_left", &"ui_right", &"ui_accept", &"ui_cancel", &"toggle_danger_zone", &"open_menu",
		&"toggle_save_debug",
	],
	&"POUCH_SWAP": [
		&"ui_left", &"ui_right", &"ui_accept", &"ui_cancel", &"toggle_danger_zone", &"open_menu",
		&"toggle_save_debug",
	],
	&"POUCH_PASSIVE": [
		&"ui_accept", &"ui_cancel", &"toggle_danger_zone", &"open_menu", &"toggle_save_debug",
	],
	&"POUCH_TARGET": [
		&"ui_up", &"ui_down", &"target_prev", &"target_next", &"ui_accept", &"ui_cancel",
		&"toggle_danger_zone", &"open_menu", &"toggle_save_debug",
	],
	&"RUNE": [
		&"ui_up", &"ui_down", &"ui_accept", &"ui_cancel", &"toggle_danger_zone",
		&"open_menu", &"toggle_save_debug",
	],
	&"TARGET": [
		&"ui_up", &"ui_down", &"target_prev", &"target_next", &"ui_accept", &"ui_cancel",
		&"toggle_danger_zone", &"open_menu", &"toggle_save_debug",
	],
	&"PAIR_TARGET": [
		&"ui_up", &"ui_down", &"target_prev", &"target_next", &"ui_accept", &"ui_cancel",
		&"toggle_danger_zone", &"open_menu", &"toggle_save_debug",
	],
	&"FORECAST": [
		&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"forecast_details",
		&"target_prev", &"target_next", &"cycle_weapon", &"ui_cancel", &"toggle_danger_zone",
		&"open_menu", &"toggle_save_debug",
	],
	&"FORECAST_DETAILS": [
		&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"forecast_details",
		&"target_prev", &"target_next", &"cycle_weapon", &"ui_cancel", &"toggle_danger_zone",
		&"open_menu", &"toggle_save_debug",
	],
	&"CONFIRM": [
		&"ui_left", &"ui_right", &"ui_accept", &"target_prev", &"target_next", &"ui_cancel",
		&"toggle_danger_zone", &"open_menu", &"toggle_save_debug",
	],
	&"END_CONFIRM": [
		&"ui_left", &"ui_right", &"ui_accept", &"ui_cancel", &"toggle_danger_zone",
		&"open_menu", &"toggle_save_debug",
	],
	&"WALK": [
		&"event_log_scroll_up", &"event_log_scroll_down", &"toggle_danger_zone", &"fast_forward",
		&"ui_cancel", &"open_menu", &"toggle_save_debug",
	],
	&"PLAYBACK": [
		&"fast_forward", &"ui_accept", &"skip_playback", &"event_log_scroll_up",
		&"event_log_scroll_down",
		&"toggle_danger_zone", &"ui_cancel", &"open_menu", &"toggle_save_debug",
	],
	&"INACTIVE": [
		&"event_log_scroll_up", &"event_log_scroll_down", &"toggle_danger_zone",
		&"ui_cancel", &"open_menu", &"toggle_save_debug",
	],
	&"PAUSED": [&"ui_up", &"ui_down", &"ui_accept", &"ui_cancel", &"open_menu"],
	# Up and down listed for the board key's rule rows, labelled as PAUSED's.
	&"BOARD_KEY": [&"ui_up", &"ui_down", &"ui_accept", &"ui_cancel", &"open_menu"],
}

# ASSUMPTION: the wordings of the rune bar's refusals and of the discard question; no design doc
# words them.
## Why the rune bar is refused once the battle is over.
const RUNES_BATTLE_OVER: String = "The battle is over."

## Why the rune bar is refused before the seat's Start (the opening swap window).
const RUNES_BEFORE_START: String = "Not before Start."

## Why the rune bar is refused outside the player phase.
const RUNES_ENEMY_PHASE: String = "Not in the enemy phase."

## Why the rune bar is refused once the seat has ended its turn.
const RUNES_TURN_ENDED: String = "Your turn has ended."

## Why the rune bar is refused while a command's playback runs.
const RUNES_PLAYING: String = "Wait for the board to finish."

## Why the rune bar is refused with every slot empty.
const RUNES_NONE: String = "You hold no runes."

# ASSUMPTION: the wording; the rules give a seat's runes to its own map only (Begin's runes).
## Why the rune bar is refused on a co-op teammate's map: a seat's runes are only on its own map.
const RUNES_OWN_MAP: String = "Your runes act on your own map only."

## Why the rune bar is refused while a unit's action is under way (WALK to CONFIRM).
const RUNES_UNIT_BUSY: String = "Finish or cancel this unit's action first."

## Why the rune bar is refused while End Turn's question or a unit's detail is open.
const RUNES_PANEL_OPEN: String = "Close this panel first."

## Why the rune bar is refused while a rune from it is being aimed or discarded.
const RUNES_RUNE_BUSY: String = "Finish or cancel this rune first."

## The discard question: [code]%s[/code] the rune's name.
const DISCARD_QUESTION: String = "Discard %s? It is gone for good."

# The board input's sounds (Godot_FE's CController): the cursor stepping to a new tile, a unit
# picked, a move tile accepted, and a staged move snapped back by Cancel.
const _CURSOR_CUE: StringName = &"move_tile"
const _SELECT_CUE: StringName = &"unit_select"
const _CONFIRM_CUE: StringName = &"unit_confirm"
const _RETURN_CUE: StringName = &"unit_return"

# A seat holding fast-forward on no map, and a notice kind the relay doesn't have.
const _NO_MAP: int = -1
const _NO_KIND: int = -1

# The stages a unit's detail opens from (DETAIL): the opening swap window's and the player phase's
# free-cursor stages.
# ASSUMPTION: in the swap stages any unit on the board shows, enemies too, as in IDLE.
const _DETAIL_FROM: Array[Stage] = [Stage.SWAP, Stage.SWAP_PICKED, Stage.IDLE, Stage.MOVE]

# The stages a hold of end_turn or open_menu acts from: the swap window's, where it is Start, and
# the turn's, where it is End Turn with no question (the input block).
const _SWAP_HOLD_FROM: Array[Stage] = [Stage.SWAP, Stage.SWAP_PICKED]
const _TURN_HOLD_FROM: Array[Stage] = [Stage.IDLE, Stage.MOVE]

# Preloaded script used as a type (gdscript.md, Naming): the hold's length is its Reveal duration.
const MotionScript = preload("res://scripts/autoload/motion.gd")

@export_group("Panels")

## The action menu scene ([ActionMenu]), the radial menu on the unit.[br]
## [b]Unset:[/b] picking a tile opens nothing and an error is reported.
@export var action_menu_scene: PackedScene = null

## The Pouch's consumable panel ([PouchUsePanel]), opened by the menu's Item.[br]
## [b]Unset:[/b] Item opens nothing for a consumable and an error is reported.
@export var pouch_use_scene: PackedScene = null

## The Pouch's trinket, key or lockpick panel ([PouchPassivePanel]).[br]
## [b]Unset:[/b] Item opens nothing for one and an error is reported.
@export var pouch_passive_scene: PackedScene = null

## The Pouch's stowed weapon panel ([PouchSwapPanel]).[br]
## [b]Unset:[/b] Item opens nothing for a stowed weapon and an error is reported.
@export var pouch_swap_scene: PackedScene = null

## The Pouch item's target pick ([ItemTargetPicker]).[br]
## [b]Unset:[/b] Use picks on the plain [member target_picker_scene], rows showing names alone.
@export var item_target_picker_scene: PackedScene = null

## The target picker scene ([TargetPicker]).[br]
## [b]Unset:[/b] actions with targets open nothing and an error is reported.
@export var target_picker_scene: PackedScene = null

## The confirm dialog scene ([ConfirmDialog]), for targeted actions and End Turn.[br]
## [b]Unset:[/b] no confirm opens and an error is reported.
@export var confirm_dialog_scene: PackedScene = null

## The forecast panel scene ([ForecastPanel]), the confirm of an attack, a staff, a shove or a
## rune.[br]
## [b]Unset:[/b] those confirm on the confirm dialog, with no forecast.
@export var forecast_panel_scene: PackedScene = null

## The rune menu scene ([RuneMenu]), opened by the unit menu's Rune.[br]
## [b]Unset:[/b] Rune opens nothing and an error is reported.
@export var rune_menu_scene: PackedScene = null

## The unit detail panel scene ([UnitDetailPanel]), opened by unit_detail or the unit panel's
## Details button.[br]
## [b]Unset:[/b] unit_detail opens nothing and an error is reported.
@export var unit_detail_scene: PackedScene = null

@export_group("Widgets")

## The board: its cursor, overlays and path, and the playback input waits on.[br]
## [b]Unset:[/b] [method bind] reports an error and turn input stays off.
@export var view: BattleView = null

## The panel stack the menu, picker and dialogs open on.[br]
## [b]Unset:[/b] [method bind] reports an error and turn input stays off.
@export var panel_host: PanelHost = null

## The status line and End Turn button, which is Start in the opening swap.[br]
## [b]Unset:[/b] no status shows; the end_turn action still works.
@export var turn_bar: TurnBar = null

## The opening swap window's panel.[br]
## [b]Unset:[/b] no hint shows; the turn bar's Start and the end_turn action still start.
@export var swap_window: SwapWindow = null

## Where rejection reasons show.[br]
## [b]Unset:[/b] rejections are only logged by the session.
@export var message: BattleMessage = null

## The move preview on the board, a child of [member view].[br]
## [b]Unset:[/b] no move preview's damage shows; with [member intent_display] also unset, no
## preview is requested or run.
@export var move_preview_marks: MovePreviewMarks = null

## The enemies' intents on the board, a child of [member view].[br]
## [b]Unset:[/b] no intents, lines or target rules show.
@export var intent_display: IntentDisplay = null

## The seat's rune slots, which cast any held rune or discard one at any point of the player
## phase.[br]
## [b]Unset:[/b] runes are cast only from the unit menu, and open_runes does nothing.
@export var rune_bar: RuneBar = null

## Repeats a held d-pad direction or stick push as cursor steps.[br]
## [b]Unset:[/b] each joypad direction event is read as a press, so a held d-pad steps once and a
## stick push steps once per motion event past the deadzone.
@export var pad_repeat: PadRepeat = null

## The battle's event log, which EVENT_LOG focuses and the scroll actions move; it hides while a
## panel is open.[br]
## [b]Unset:[/b] event_log_focus and the scroll actions do nothing.
@export var event_log: EventLog = null

## The seat's heirloom bar, which HEIRLOOM_BAR focuses.[br]
## [b]Unset:[/b] heirloom_bar_focus does nothing.
@export var heirloom_bar: HeirloomBar = null

@export_group("Danger zone")

# ASSUMPTION: question 12's "the window shows the danger zone" read as on by default in the window,
# R still toggling it, and back off at Start (question 10's default for the player phase).
## Whether the danger zone shows when the opening swap window opens (plan, question 12). It goes
## off at Start whatever its state, as toggle_danger_zone's default is off.[br]
## [b]Off:[/b] the swap window follows toggle_danger_zone too, starting hidden.
@export var shows_danger_in_swap_window: bool = true

@export_group("")

## The run's units by instance id, so the unit detail shows a player unit's level, XP and
## growths; [BattleScreen] fills it from the seat's roster. [b]Empty:[/b] the detail shows none.
var run_units: Dictionary[String, UnitInstance] = {}

var _encounter: CombatEncounter = null
var _session: CombatSession = null
var _seat: int = -1

var _stage: Stage = Stage.INACTIVE

# The turn bar's status while playback plays a phase: each side's Phase Start and each darkness
# phase as it plays; cleared when the board settles. Empty: the status comes from state.
# _is_played_darkness: the phase playing is a darkness phase, so the bar shows its chip.
var _played_status: String = ""
var _is_played_darkness: bool = false

# The stage to return to from each stage entered by a step forward; cancel pops one.
var _history: Array[Stage] = []

var _cursor: Vector2i = CombatFact.NO_TILE

# The selection, filled as the flow steps forward and cleared as it steps back.
var _unit_id: String = ""
var _move_tiles: Array[Vector2i] = []
var _attack_tiles: Array[Vector2i] = []
var _support_tiles: Array[Vector2i] = []
var _is_move_tile: Dictionary[Vector2i, bool] = {}
var _end_tile: Vector2i = CombatFact.NO_TILE
var _path: Array[Vector2i] = []
var _action: TurnInputModel.ActionOption = null

# In TARGET, PAIR_TARGET and CONFIRM, the action's targets (in PAIR_TARGET, the partners); its
# current target and weapon are what CONFIRM shows and sends. Null elsewhere.
var _targets: TargetList = null

# From TARGET to CONFIRM, the rune picked in RUNE; null for any other action.
var _rune: TurnInputModel.RuneOption = null

# In PAIR_TARGET and the CONFIRM after it, Recall's first-unit list and its picker, whose current
# target is the unit picked; null elsewhere.
var _first_targets: TargetList = null
var _first_picker: TargetPicker = null

# In TARGET for Spark, or an Attack on a powder keg, the current keg's preview, whose tiles draw
# its chain of blasts; null elsewhere.
var _target_preview: ForecastViewModel = null

# The panel open in CONFIRM: the forecast panel, or the confirm dialog; null outside CONFIRM.
var _forecast_panel: ForecastPanel = null
var _confirm_dialog: ConfirmDialog = null

# The target picker open in TARGET and PAIR_TARGET and under CONFIRM; null elsewhere.
var _picker: TargetPicker = null

# The unit detail panel open in DETAIL; null elsewhere.
var _detail_panel: UnitDetailPanel = null

# Whether unit_detail had a unit to show when the hints were last told, so a cursor move that
# changes it tells them again.
var _has_detail_unit: bool = false

# Whether intent_info had an enemy to describe when the hints were last told, as _has_detail_unit.
var _has_info_enemy: bool = false

# In WALK, the action menu's rows for the picked tile, opened on arrival; empty elsewhere.
var _walk_options: Array[TurnInputModel.ActionOption] = []

# From ACTION on, the legal actions the menu was opened with, which the Pouch reads; empty
# elsewhere. The Pouch's view from POUCH on; null elsewhere.
var _menu_options: Array[TurnInputModel.ActionOption] = []
var _pouch: PouchViewModel = null

# The newest hover's move preview, waiting for run_preview_frame, the one on a worker thread, and
# the sweep's done ones.
var _previews: MovePreview.Queue = MovePreview.Queue.new()

# The units the sweep previews, in order, and the board, selection and cursor's unit they were read
# for (_sweep_order).
var _sweep_units: PackedStringArray = []
var _sweep_read_at: String = ""

# What accept on a tile picks in SWAP_PICKED: the partners.
var _targets_by_tile: Dictionary[Vector2i, TurnInputModel.TargetOption] = {}

# The enemies whose range is toggled on, in the order they were toggled.
var _shown_enemies: PackedStringArray = []

# A command was sent and its playback hasn't settled.
var _is_waiting: bool = false

# A command sent from a client's mirror waits for the host's settle too, which comes after its
# batches; false on the host and in solo.
var _is_awaiting_settle: bool = false

# The unit the command being waited on acted for; empty for none.
var _sent_unit_id: String = ""

# The rejection of the command last sent; empty when it resolved.
var _rejection: String = ""

# Whether event_log_focus opened the log it focused, so its second press collapses it again.
var _is_log_opened_by_focus: bool = false

# Whether the danger zone is toggled on, and the zone drawn (the board at the last settle) with
# its support tiles.
var _is_danger_shown: bool = false
var _danger: DangerZone = null
var _danger_support: Array[Vector2i] = []

# Whether the stage was last rebuilt in the swap window, so leaving it turns the danger zone off.
var _was_swapping: bool = false

# While a rune from the bar is under way (RUNE_SLOTS, its TARGET to CONFIRM, DISCARD_CONFIRM): the
# stage it was used from, IDLE or MOVE, and the cursor then; INACTIVE and NO_TILE otherwise.
var _bar_origin: Stage = Stage.INACTIVE
var _bar_cursor: Vector2i = CombatFact.NO_TILE

# The rune last aimed from the bar, whose slot RUNE_SLOTS focuses again on return.
var _bar_rune_id: String = ""

# In DISCARD_CONFIRM, the command its Confirm sends; null elsewhere.
var _discard: DiscardRuneCommand = null

# Where a rune sent from the bar returns once its playback settles: the unit to select again
# (empty from IDLE) and the cursor; NO_TILE when the command came from elsewhere.
var _resume_unit_id: String = ""
var _resume_cursor: Vector2i = CombatFact.NO_TILE

# The seat's runes as the bar shows them, and the session seq they were read at; read again when
# a fact has been recorded since, outside playback.
var _held: Array[TurnInputModel.HeldRune] = []
var _held_seq: int = -2

# The right stick as the event log's actions last reported it, from their motion events alone, so
# events pushed into a viewport count: x the focus push, y the scroll push.
var _log_stick: Vector2 = Vector2.ZERO

# Whether the stick's sideways push has focused or closed the log and not yet been let back.
var _is_log_focus_latched: bool = false

# The page the held stick scrolls (-1 up, 1 down, 0 none), and seconds to its next repeat.
var _log_scroll_held: int = 0
var _log_scroll_left: float = 0.0

# Fast-forward (the input map block): whether this player holds it; each other seat's hold, from
# its notices, as the session id of the map it holds on; the relay's FAST_FORWARD notice kind,
# read in _ready(), _NO_KIND without a relay.
var _is_forward_held: bool = false
var _forward_holds: Dictionary[int, int] = {}
var _forward_kind: int = _NO_KIND

# Whether the hold is Playback mode's Fast, taken at an enemy or darkness phase's start and let
# go at the player phase's (_follow_playback_mode()); a press or release of the key ends it.
var _is_forward_auto: bool = false

# Whether the fast_forward input is down (as its last non-echo event said), which a key moment
# leaves as it is: only a change of it is a press or a release (_read_fast_forward).
var _is_forward_down: bool = false

# Whether the trigger was past intent_info's deadzone at its last motion, for its edge.
var _is_info_down: bool = false

# Whether a co-op panel holds turn input off (set_held()); kept across bind() and unbind().
var _is_held: bool = false

# The hold (the input block): the action held toward it, empty for none; the seconds it has been
# held and its length; whether it began in the swap window (Start) rather than the turn (End
# Turn); and whether it has acted or been dropped, after either of which its release is no tap.
var _hold_action: StringName = &""
var _hold_seconds: float = 0.0
var _hold_length: float = 0.0
var _is_swap_hold: bool = false
var _is_hold_acted: bool = false
var _is_hold_dropped: bool = false


func _ready() -> void:
	_show_widgets(false)
	if turn_bar != null:
		turn_bar.end_turn_pressed.connect(_on_turn_bar_end_turn_pressed)
	if pad_repeat != null:
		pad_repeat.stepped.connect(_on_pad_repeat_stepped)
	if rune_bar != null:
		rune_bar.rune_pressed.connect(_on_rune_bar_rune_pressed)
		rune_bar.discard_pressed.connect(_on_rune_bar_discard_pressed)
	if event_log != null:
		event_log.scroll_range_changed.connect(_on_event_log_scroll_range_changed)
	var relay: Node = _net_relay()
	if relay != null:
		_forward_kind = _relay_notice_kind(relay, &"FAST_FORWARD")
		relay.connect(&"notice_received", _on_net_relay_notice_received)
		relay.connect(&"seat_dropped", _on_net_relay_seat_dropped)
	get_viewport().gui_focus_changed.connect(_on_viewport_gui_focus_changed)


func _exit_tree() -> void:
	unbind()
	if get_viewport().gui_focus_changed.is_connected(_on_viewport_gui_focus_changed):
		get_viewport().gui_focus_changed.disconnect(_on_viewport_gui_focus_changed)
	var relay: Node = _net_relay()
	if relay != null and relay.is_connected(&"notice_received", _on_net_relay_notice_received):
		relay.disconnect(&"notice_received", _on_net_relay_notice_received)
		relay.disconnect(&"seat_dropped", _on_net_relay_seat_dropped)
	# Every WorkerThreadPool task must be waited for; unbind dropped its result already.
	_previews.wait()
	_set_motion_speed(1.0)


func _input(event: InputEvent) -> void:
	if event.is_action(&"open_menu") and not event.is_echo():
		_read_menu_hold(event)
		return
	if _is_held:
		return
	if _stage == Stage.EVENT_LOG and is_accepting_input() and _take_log_arrow(event):
		get_viewport().set_input_as_handled()
		return
	if _opens_detail_by_click(event):
		get_viewport().set_input_as_handled()
		return
	# Tab is ui_focus_next too, so forecast_details is read before the GUI moves focus with it.
	if (
			_is_forecast_open() and is_accepting_input()
			and event.is_action_pressed(&"forecast_details")
	):
		if toggle_forecast_details():
			get_viewport().set_input_as_handled()
		return
	if not _is_cancel(event) or not is_accepting_input():
		return
	# Cancel with the breakdown open shows the forecast again, staying in CONFIRM.
	if _is_forecast_open() and _forecast_panel.is_breakdown_showing():
		toggle_forecast_details()
		get_viewport().set_input_as_handled()
		return
	if step_back():
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	# RT is intent_info in IDLE and MOVE, fast_forward elsewhere (the input block); its event still
	# reaches fast_forward there, which reads only its release, so a hold carried in lets go.
	if event.is_action(&"intent_info") and _reads_intent_info():
		_read_intent_info(event)
		if not event.is_action(&"fast_forward"):
			return
	if event.is_action(&"fast_forward") and not event.is_echo():
		_read_fast_forward(event)
		return
	if _session == null:
		return
	if _is_held:
		return
	if event.is_action(&"end_turn") and not event.is_echo():
		_read_end_turn(event)
		return
	# X and LT are shared by stage (the input block): each branch below reads only its stage's.
	if _is_playing() and (
			event.is_action_pressed(&"skip_playback") or _is_skip_press(event)
	):
		view.skip_playback()
		return
	if event.is_action_pressed(&"toggle_danger_zone"):
		toggle_danger_zone()
		return
	if not _is_forecast_open() and event.is_action_pressed(&"open_runes"):
		request_runes()
		return
	if _take_log_input(event):
		return
	if event.is_action_pressed(&"heirloom_bar_focus"):
		request_heirloom_bar()
		return
	if is_instance_valid(pad_repeat) and pad_repeat.take(event):
		return
	if not is_accepting_input():
		return
	var mouse: InputEventMouse = event as InputEventMouse
	if mouse != null:
		_read_mouse(mouse)
	elif event.is_action_pressed(&"ui_accept"):
		confirm_tile(_cursor)
	elif event.is_action_pressed(&"unit_detail"):
		if _stage == Stage.DETAIL:
			step_back()
		else:
			request_unit_detail()
	elif _is_forecast_open() and event.is_action_pressed(&"cycle_weapon"):
		cycle_weapon()
	elif event.is_action_pressed(&"find_objective"):
		find_objective()
	elif event.is_action_pressed(&"menu_wait") and get_hint_context() == &"MOVE_AFTER":
		_wait_in_place()
	elif event.is_action_pressed(&"target_next"):
		_cycle(true)
	elif event.is_action_pressed(&"target_prev"):
		_cycle(false)
	elif event.is_action_pressed(&"ui_up", true):
		_step_cursor(Vector2i.UP)
	elif event.is_action_pressed(&"ui_down", true):
		_step_cursor(Vector2i.DOWN)
	elif event.is_action_pressed(&"ui_left", true):
		_step_cursor(Vector2i.LEFT)
	elif event.is_action_pressed(&"ui_right", true):
		_step_cursor(Vector2i.RIGHT)


func _process(delta: float) -> void:
	run_preview_frame()
	_repeat_log_scroll(delta)
	advance_hold(delta)
	_follow_fast_forward_speed()


# Pausing the tree (the solo pause menu) keeps releases from this node, so a hold is dropped; and
# Motion's speed goes back to 1.0 for the menu's own motion.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_drop_hold()
		_set_motion_speed(1.0)


## Takes turn input for [param seat] on [param session], a map of [param encounter], and shows the
## widgets; its playback's [member FactPlayback.pause_hook] marks the key moments, so a skip stops
## before them until [method unbind]. Binding again replaces the map.
func bind(encounter: CombatEncounter, session: CombatSession, seat: int) -> void:
	unbind()
	if view == null or panel_host == null:
		push_error("BattleController: the view and the panel host must be set")
		return
	_encounter = encounter
	_session = session
	_seat = seat
	_is_awaiting_settle = false
	var service: Node = _campaign_service()
	if service != null:
		service.connect(&"combat_settled", _on_campaign_service_combat_settled)
	_session.command_rejected.connect(_on_session_command_rejected)
	_session.intents_changed.connect(_on_session_intents_changed)
	_session.bus.flow.phase_started.connect(_on_flow_phase_started)
	_session.bus.fact_played.connect(_on_bus_fact_played)
	_session.playback.pause_hook = _stops_fast_forward
	view.settled.connect(_on_view_settled)
	view.staged_walk_finished.connect(_on_view_staged_walk_finished)
	view.darkness_phase_started.connect(_on_view_darkness_phase_started)
	_played_status = ""
	_show_widgets(true)
	_was_swapping = TurnInputModel.is_swapping(session, seat)
	_is_danger_shown = _was_swapping and shows_danger_in_swap_window
	_danger = null
	_held_seq = -2
	var units: PackedStringArray = TurnInputModel.acting_units(session, seat)
	if units.is_empty():
		for unit_id: String in session.state.units_of(PLAYER):
			if session.state.seat_of(unit_id) == seat:
				units.append(unit_id)
	if units.is_empty():
		# A co-op teammate's map with none of the seat's units: its own players' first.
		units = session.state.units_of(PLAYER)
	move_cursor(session.state.tile_of(units[0]) if not units.is_empty() else Vector2i.ZERO)
	_rebuild()


## Stops taking input and hides the widgets. Does nothing when nothing is bound.
func unbind() -> void:
	if _session == null:
		return
	var service: Node = _campaign_service()
	if service != null and service.is_connected(
			&"combat_settled", _on_campaign_service_combat_settled
	):
		service.disconnect(&"combat_settled", _on_campaign_service_combat_settled)
	_is_awaiting_settle = false
	if _session.command_rejected.is_connected(_on_session_command_rejected):
		_session.command_rejected.disconnect(_on_session_command_rejected)
	if _session.intents_changed.is_connected(_on_session_intents_changed):
		_session.intents_changed.disconnect(_on_session_intents_changed)
	if _session.bus.flow.phase_started.is_connected(_on_flow_phase_started):
		_session.bus.flow.phase_started.disconnect(_on_flow_phase_started)
	if _session.bus.fact_played.is_connected(_on_bus_fact_played):
		_session.bus.fact_played.disconnect(_on_bus_fact_played)
	if _session.playback.pause_hook == _stops_fast_forward:
		_session.playback.pause_hook = Callable()
	# Let go while the map is still known, so teammates hear the release for it.
	_is_forward_auto = false
	if _is_forward_held:
		_is_forward_held = false
		_send_fast_forward()
	if (
			is_instance_valid(view)
			and view.darkness_phase_started.is_connected(_on_view_darkness_phase_started)
	):
		view.darkness_phase_started.disconnect(_on_view_darkness_phase_started)
	if view != null and view.settled.is_connected(_on_view_settled):
		view.settled.disconnect(_on_view_settled)
	if (
			is_instance_valid(view)
			and view.staged_walk_finished.is_connected(_on_view_staged_walk_finished)
	):
		view.staged_walk_finished.disconnect(_on_view_staged_walk_finished)
	if is_instance_valid(view):
		view.set_fast_forward(false)
		view.unstage_walk()
	if panel_host != null:
		panel_host.flush()
	if is_instance_valid(pad_repeat):
		pad_repeat.release_all()
	if is_instance_valid(event_log):
		event_log.set_navigable(false)
		event_log.set_covered(false)
	if is_instance_valid(heirloom_bar):
		heirloom_bar.set_navigable(false)
	_log_stick = Vector2.ZERO
	_is_log_focus_latched = false
	_log_scroll_held = 0
	_is_played_darkness = false
	_clear_hold()
	_session = null
	_encounter = null
	_danger = null
	_set_stage(Stage.INACTIVE)
	_draw_target_marks()
	_draw_danger_zone()
	_show_intents()
	_show_widgets(false)


## The stage turn input is at.
func get_stage() -> Stage:
	return _stage


## The unit selected; empty when none is.
func get_selected_unit() -> String:
	return _unit_id


## The tile the cursor is on.
func get_cursor_tile() -> Vector2i:
	return _cursor


## The seats this player's held fast-forward waits on, ascending: each other seat with units on
## the bound map not holding there too. Empty while this player doesn't hold, when it has no units
## there (it decides alone), and when nobody is waited on, so the board plays fast.
func get_forward_waits() -> PackedInt32Array:
	var waits: PackedInt32Array = []
	if not _is_forward_held or _session == null:
		return waits
	var here: PackedInt32Array = PhaseRunner.seats_with_units(_session)
	if not here.has(_seat):
		return waits
	for seat: int in here:
		var held_on: int = _forward_holds.get(seat, _NO_MAP)
		if seat != _seat and held_on != _session.session_id:
			waits.append(seat)
	return waits


## The walk the selected unit would be sent with: to the hovered tile in MOVE, to the picked tile
## after (the walk WALK shows); empty for none or its own tile.
func get_walk() -> Array[Vector2i]:
	return _path.duplicate()


## The enemies whose range is toggled on.
func get_shown_enemies() -> PackedStringArray:
	return _shown_enemies.duplicate()


## The hint context the screen is in, a key of [constant LIVE_ACTIONS]: PAUSED while the tree is
## paused (BOARD_KEY while a [BoardKey] shows then), PLAYBACK while a command plays (the battle's
## final playback included), FORECAST in CONFIRM on the forecast panel (FORECAST_DETAILS with its
## breakdown open), else the stage's name; empty while nothing is bound, or once the combat is
## over and its playback has settled. Cheap enough to poll.
func get_hint_context() -> StringName:
	if _session == null:
		return &""
	var is_playing: bool = _is_playing()
	if _session.is_finished and not is_playing:
		return &""
	if is_inside_tree() and get_tree().paused:
		return &"BOARD_KEY" if BoardKey.is_open_in(get_tree()) else &"PAUSED"
	if is_playing:
		return &"PLAYBACK"
	if _is_forecast_open():
		return &"FORECAST_DETAILS" if _forecast_panel.is_breakdown_showing() else &"FORECAST"
	match _stage:
		Stage.MOVE when TurnInputModel.is_second_move(_session, _unit_id):
			return &"MOVE_AFTER"
		Stage.POUCH:
			return _pouch_context()
		Stage.TARGET when _is_item_pick():
			return &"POUCH_TARGET"
	return StringName(Stage.find_key(_stage) as String)


## The actions live now: [constant LIVE_ACTIONS]' row for [method get_hint_context], less what
## can do nothing now (question 31 (a)): target_prev and target_next with one target and
## cycle_weapon with one weapon while targeting, toggle_danger_zone once the combat is over, and
## toggle_save_debug outside debug builds, where the save debug panel removes itself. Empty while
## there is no context.
func get_live_actions() -> Array[StringName]:
	var actions: Array[StringName] = []
	var context: StringName = get_hint_context()
	if context.is_empty():
		return actions
	for action: StringName in LIVE_ACTIONS.get(context, []):
		if _can_act_now(context, action):
			actions.append(action)
	return actions


## The action held toward its hold, end_turn or open_menu (the input block), while it is held and
## has neither acted nor been dropped; empty otherwise.
func get_hold_action() -> StringName:
	return _hold_action if _is_holding() else &""


## How far the hold of [method get_hold_action] has gone, 0.0 to 1.0; 0.0 with none.
func get_hold_progress() -> float:
	if not _is_holding():
		return 0.0
	if _hold_length <= 0.0:
		return 1.0
	return clampf(_hold_seconds / _hold_length, 0.0, 1.0)


## Steps the hold by [param delta] seconds. Once held its length it acts, once: Start in the
## swap window, else End Turn with no question; dropped (the input block) it never does.
## [method Node._process] calls it each frame; tests call it to stand for frames. Returns whether
## it acted now.
func advance_hold(delta: float) -> bool:
	if not _is_holding():
		return false
	if not _can_hold(_is_swap_hold):
		_drop_hold()
		return false
	_hold_seconds += delta
	if _hold_seconds < _hold_length:
		return false
	_is_hold_acted = true
	if _is_swap_hold:
		request_start()
	else:
		_end_turn_unasked()
	return true


## Whether input is taken now: a session is bound and still fought, input isn't held
## ([method set_held]), no command's playback is running, no token walks to its picked tile
## (WALK), and the seat has something to do ([enum Stage] isn't INACTIVE).
func is_accepting_input() -> bool:
	return (
			_session != null
			and not _is_held
			and not _session.is_finished
			and not _is_waiting
			and view.is_settled()
			and _stage != Stage.INACTIVE
			and _stage != Stage.WALK
	)


## Holds turn input off while [param is_held], as a co-op panel ([CoopBattle]) takes the keys:
## holding drops the selection and any panel, as sending a command does, and nothing but
## fast_forward is read until released; releasing rebuilds the stage from the session. Kept
## across [method bind] and [method unbind].
func set_held(is_held: bool) -> void:
	if _is_held == is_held:
		return
	_is_held = is_held
	if _session != null:
		_rebuild()
	live_actions_changed.emit()


## Whether turn input is held off ([method set_held]).
func is_held() -> bool:
	return _is_held


## Whether a co-op battle's maps panel may open now (the [CoopBar]'s Maps button, and
## [CoopBattle]'s ally_maps in the stages of these with nothing selected): not held, and nothing
## bound, or settled with no command waiting in SWAP, SWAP_PICKED, IDLE, MOVE or INACTIVE.
func can_open_maps() -> bool:
	if _is_held:
		return false
	if _session == null:
		return true
	if _is_waiting or not view.is_settled():
		return false
	return _stage in [Stage.SWAP, Stage.SWAP_PICKED, Stage.IDLE, Stage.MOVE, Stage.INACTIVE]


## Moves the cursor to [param tile] when it is on the map, redrawing the path in MOVE and asking
## for the tile's move preview there. Returns whether it moved.
func move_cursor(tile: Vector2i) -> bool:
	if _session == null or not _is_on_map(tile):
		return false
	if tile != _cursor:
		Sound.play(_CURSOR_CUE)
	_cursor = tile
	view.get_cursor().show_at(tile, view.tile_to_position(tile))
	if _stage == Stage.MOVE:
		_path = TurnInputModel.path_to(_session, _unit_id, tile)
		_draw_path()
		_request_preview(tile)
	if is_instance_valid(intent_display):
		intent_display.set_hovered(_hovered_enemy())
	var has_detail_unit: bool = not detail_unit().is_empty()
	if has_detail_unit != _has_detail_unit:
		_has_detail_unit = has_detail_unit
		live_actions_changed.emit()
	_tell_info_enemy()
	return true


## Opens or closes the description of the enemy under the cursor (intent_info); false, changing
## nothing, when it has no intent shown or there is no intent display.
func toggle_intent_info() -> bool:
	if not is_instance_valid(intent_display):
		return false
	return intent_display.toggle_info(_hovered_enemy())


## The unit unit_detail would show now: the one under the cursor, else the selected one (in
## SWAP_PICKED, the one picked); empty for none, or outside SWAP, SWAP_PICKED, IDLE and MOVE.
func detail_unit() -> String:
	if _session == null or _stage not in _DETAIL_FROM:
		return ""
	var occupant: String = _unit_at(_cursor)
	return occupant if not occupant.is_empty() else _unit_id


## unit_detail, or the unit panel's Details button: opens [param unit_id]'s [UnitDetailPanel]
## (DETAIL) over SWAP, SWAP_PICKED, IDLE or MOVE; with none given, [method detail_unit]'s.
## Returns false, opening nothing, in any other stage, while input isn't taken, or for a unit not
## on the map.
func request_unit_detail(unit_id: String = "") -> bool:
	if not is_accepting_input() or _stage not in _DETAIL_FROM:
		return false
	var shown: String = unit_id if not unit_id.is_empty() else detail_unit()
	var detail: UnitDetailViewModel = _detail_view(shown)
	if detail == null:
		return false
	var panel: BattlePanel = _open_panel(Stage.DETAIL, unit_detail_scene, detail)
	if panel == null:
		return false
	_detail_panel = panel as UnitDetailPanel
	panel.cancelled.connect(_on_panel_cancelled)
	if _detail_panel != null:
		_detail_panel.scroll_range_changed.connect(_on_detail_panel_scroll_range_changed)
		_detail_panel.step_requested.connect(step_unit_detail)
	_redraw()
	return true


## target_next / target_prev in DETAIL, or the pop-up's Next and Previous: shows the next (or
## previous, [param forward] false) unit of the shown unit's side, in the order the state lists
## them, wrapping, without closing. Returns false, changing nothing, outside DETAIL or with one.
func step_unit_detail(forward: bool) -> bool:
	if _stage != Stage.DETAIL or not is_instance_valid(_detail_panel):
		return false
	var shown: UnitDetailViewModel = _detail_panel.get_view()
	if shown == null:
		return false
	var units: PackedStringArray = _session.state.units_of(shown.side)
	if units.size() < 2:
		return false
	var at: int = maxi(units.find(shown.unit_id), 0)
	var next: int = posmod(at + (1 if forward else -1), units.size())
	var view: UnitDetailViewModel = _detail_view(units[next])
	if view == null:
		return false
	_detail_panel.show_detail(view)
	live_actions_changed.emit()
	return true


## The unit detail panel open in DETAIL; null elsewhere.
func get_detail_panel() -> UnitDetailPanel:
	return _detail_panel if _stage == Stage.DETAIL else null


## toggle_danger_zone: shows or hides every tile an enemy could attack next turn, and the doors a
## Sapper's lever could move ([method DangerZone.compute], on the board as it last settled).
## Returns whether it now shows;
## false, doing nothing, while nothing is bound or the combat is over.
func toggle_danger_zone() -> bool:
	if _session == null or _session.is_finished:
		return false
	_is_danger_shown = not _is_danger_shown
	_draw_danger_zone()
	return _is_danger_shown


## Whether the danger zone is toggled on.
func is_danger_zone_shown() -> bool:
	return _is_danger_shown


## Whether enemy intents are hidden from this seat (Clouded Sight): its sheet allows
## [constant CampaignValue.Permission.INTENTS_HIDDEN]. Read on every draw, so it follows the
## seat's curses as they stand; false while unbound.
func are_intents_hidden() -> bool:
	if _session == null or _seat < 0:
		return false
	var sheet: StatSheet = _session.engine.stats(InstanceIdAllocator.seat_subject_id(_seat))
	return sheet.is_allowed(CampaignValue.Permission.INTENTS_HIDDEN)


## Weapon cycling in the forecast (cycle_weapon, Next weapon): shows the target's next weapon's
## forecast, wrapping, and makes its command the one Confirm sends. Returns false, doing nothing,
## outside CONFIRM's forecast panel or with one weapon.
func cycle_weapon() -> bool:
	if _stage != Stage.CONFIRM or _forecast_panel == null or _targets == null:
		return false
	if not _targets.next_weapon():
		return false
	_forecast_panel.show_forecast(_forecast_model())
	_draw_forecast_preview()
	return true


## forecast_details and the forecast's Details: swaps the forecast for its breakdown, or back.
## Returns false, doing nothing, outside CONFIRM's forecast panel or for a forecast with no
## breakdown (a staff's, a shove's, a rune's).
func toggle_forecast_details() -> bool:
	if not _is_forecast_open() or not _forecast_panel.can_show_breakdown():
		return false
	_forecast_panel.toggle_breakdown()
	return true


## Whether targeting docks in the right column's place now ([BattleHud]), the map keeping its
## size: while a target is picked (TARGET, PAIR_TARGET) and on its confirm (CONFIRM).
func is_docked() -> bool:
	return _session != null and (_is_targeting(_stage) or _stage == Stage.CONFIRM)


## The command Confirm would send now: in CONFIRM, the current target's with the weapon shown;
## null elsewhere.
func get_confirm_command() -> Command:
	if _stage != Stage.CONFIRM or _targets == null:
		return null
	return _targets.command()


## The chosen action's targets, in TARGET, PAIR_TARGET (Recall's partners) and CONFIRM; null
## elsewhere.
func get_target_list() -> TargetList:
	return _targets


## The rune picked in the rune menu, from TARGET to CONFIRM; null for any other action.
func get_rune() -> TurnInputModel.RuneOption:
	return _rune


## target_next / target_prev while targeting: makes the next ([param forward]) or previous target
## current, wrapping, with the cursor, outlines and focused row on it; in CONFIRM the panel shows
## it. Returns false, doing nothing, outside TARGET, PAIR_TARGET and CONFIRM or with one target.
func cycle_target(forward: bool) -> bool:
	if not is_accepting_input() or _targets == null:
		return false
	if not _is_targeting(_stage) and _stage != Stage.CONFIRM:
		return false
	var moved: bool = _targets.next_target() if forward else _targets.previous_target()
	if moved:
		_show_current_target()
	return moved


## target_next / target_prev in IDLE: moves the cursor and the camera to the next
## ([param forward]) or previous of the seat's units that can act, from the unit under the cursor
## ([method TurnInputModel.cycle_unit]). Returns that unit; empty, doing nothing, outside IDLE or
## when none can act.
func cycle_unit(forward: bool) -> String:
	if not is_accepting_input() or _stage != Stage.IDLE:
		return ""
	var unit_id: String = TurnInputModel.cycle_unit(
			_session, _seat, _session.state.occupant_at(_cursor), forward
	)
	if unit_id.is_empty():
		return ""
	var tile: Vector2i = _session.state.tile_of(unit_id)
	move_cursor(tile)
	view.focus_tile(tile)
	return unit_id


## find_objective in IDLE and MOVE: moves the cursor and the camera to what the objective marks,
## the next one when the cursor is on one ([method ObjectiveFinder.next_tile]); MOVE keeps its
## selection. Returns that tile; [constant CombatFact.NO_TILE], doing nothing, in any other stage,
## while input isn't taken, or when the objective marks nothing.
func find_objective() -> Vector2i:
	if not is_accepting_input() or _stage not in [Stage.IDLE, Stage.MOVE]:
		return CombatFact.NO_TILE
	var tile: Vector2i = ObjectiveFinder.next_tile(_session, _cursor)
	if tile == CombatFact.NO_TILE:
		return tile
	move_cursor(tile)
	view.focus_tile(tile)
	return tile


## Draws the hovered tile's move preview once it is done: its damage, and its intents as
## previewed (from WALK to CONFIRM, its danger zone too). Every frame, in any stage, playback
## included, the queue also starts the next preview when none runs: the hover's, else the sweep's
## next tile, the selected unit's first, then the cursor's unit's, then the seat's other units'
## ([method MovePreview.Queue.run_pending]). [method Node._process] calls it once a frame; tests
## call it to stand for a frame, and [method MovePreview.Queue.wait] for the worker. Returns
## whether a preview was drawn.
func run_preview_frame() -> bool:
	if _session == null or not _has_preview_widgets():
		return false
	var preview: MovePreview = _previews.run_pending(_session, _sweep_order())
	if preview == null or not _keeps_preview(_stage):
		return false
	if move_preview_marks != null:
		move_preview_marks.show_preview(preview, view.tile_to_position(preview.tile))
	_show_intents()
	if _stage != Stage.MOVE:
		_draw_danger_zone()
	return true


## The move preview queue, for tests and benchmarks that count the previews run.
func get_preview_queue() -> MovePreview.Queue:
	return _previews


## Accept on [param tile]: what it does depends on the stage (see the state block). Ignored while
## input isn't taken.
func confirm_tile(tile: Vector2i) -> void:
	if not is_accepting_input() or not _is_on_map(tile):
		return
	var occupant: String = _session.state.occupant_at(tile)
	match _stage:
		Stage.SWAP:
			if not occupant.is_empty() and _session.state.seat_of(occupant) == _seat:
				Sound.play(_SELECT_CUE)
				_pick_swap_unit(occupant)
		Stage.SWAP_PICKED:
			if _targets_by_tile.has(tile):
				_send(_targets_by_tile[tile].command)
		Stage.IDLE:
			if occupant.is_empty():
				return
			if (
					_session.state.seat_of(occupant) == _seat
					and TurnInputModel.can_act(_session, occupant)
			):
				Sound.play(_SELECT_CUE)
				_select(occupant)
			elif _session.state.side_of(occupant) == ENEMY:
				_toggle_enemy_range(occupant)
		Stage.MOVE:
			if _is_move_tile.has(tile):
				Sound.play(_CONFIRM_CUE)
				_pick_tile(tile)
		Stage.TARGET, Stage.PAIR_TARGET:
			var index: int = _targets.index_at(tile)
			if index >= 0:
				_pick_target(index)
			elif _rune != null and message != null:
				message.show_message(TurnInputModel.rune_refusal(_rune, tile))


## Cancel: steps back exactly one stage, closing the panel that stage opened; out of ACTION, or of
## WALK (which input never steps back from, but a caller may), the token snaps back to its tile.
## Returns false, doing nothing, where there is nothing to step back from (INACTIVE, SWAP, IDLE).
func step_back() -> bool:
	if _history.is_empty():
		return false
	var opened_panel: Array[Stage] = [
		Stage.ACTION, Stage.RUNE, Stage.TARGET, Stage.PAIR_TARGET, Stage.CONFIRM,
		Stage.END_CONFIRM, Stage.DETAIL, Stage.DISCARD_CONFIRM, Stage.POUCH,
	]
	if _stage in opened_panel:
		panel_host.back()
	var leaving: Stage = _stage
	var previous: Stage = _history.pop_back()
	_set_stage(previous)
	match leaving:
		Stage.SWAP_PICKED, Stage.MOVE:
			_clear_selection()
		Stage.ACTION, Stage.WALK:
			Sound.play(_RETURN_CUE)
			view.unstage_walk()
			_walk_options.clear()
			_menu_options = []
			_action = null
			_end_tile = CombatFact.NO_TILE
			move_cursor(_cursor)
			# The snap back clears the picked tile's preview, so the session's intents and zone
			# return (question 35 (1)).
			# The cursor stays on the picked tile and its hover preview isn't asked again until
			# the cursor moves, so the session's intents stay shown after Cancel.
			_clear_preview()
		Stage.RUNE:
			_action = null
		Stage.POUCH:
			_pouch = null
			_action = null
		Stage.TARGET:
			_targets = null
			_picker = null
			_rune = null
			_target_preview = null
			move_cursor(_end_tile)
		Stage.PAIR_TARGET:
			_targets = _first_targets
			_picker = _first_picker
			_first_targets = null
			_first_picker = null
			_show_current_target()
		Stage.CONFIRM:
			_forecast_panel = null
			_confirm_dialog = null
			if _stage == Stage.ACTION:
				# A one-target attack opened its forecast from the menu: back to the menu.
				# ASSUMPTION: (P24 612) cancel goes back to the menu, there being no pick to keep.
				_targets = null
				_picker = null
				move_cursor(_end_tile)
			else:
				_targets.reset_weapon()
				_show_current_target()
		Stage.DETAIL, Stage.EVENT_LOG, Stage.HEIRLOOM_BAR:
			_detail_panel = null
			# Asks MOVE's hover preview again, which DETAIL, EVENT_LOG and HEIRLOOM_BAR dropped.
			move_cursor(_cursor)
		Stage.DISCARD_CONFIRM:
			_discard = null
	if _stage == Stage.RUNE:
		# The unit menu's rune skipped the picker: nothing of its targeting is left to step to.
		_drop_rune_targeting()
		move_cursor(_end_tile)
	_return_from_bar_use()
	_redraw()
	return true


## End Turn, from a tap of end_turn or the turn bar's button: in the swap it is Start; in IDLE or
## MOVE it sends [EndTurnCommand], asking first while any of the seat's units can still act. Ignored
## elsewhere. A hold ends the turn with no question ([method advance_hold]).
func request_end_turn() -> void:
	if not is_accepting_input():
		return
	if _stage == Stage.SWAP or _stage == Stage.SWAP_PICKED:
		request_start()
		return
	if _stage != Stage.IDLE and _stage != Stage.MOVE:
		return
	var command: EndTurnCommand = TurnInputModel.end_turn_command(_session, _seat)
	if command == null:
		return
	var left: int = units_left_to_act()
	if left == 0:
		_send(command)
		return
	var dialog: BattlePanel = _open_panel(Stage.END_CONFIRM, confirm_dialog_scene, (
			"%s. End the turn?" % [TurnBar.units_left_text(left)]
	))
	if dialog != null:
		dialog.confirmed.connect(_on_end_turn_dialog_confirmed)
		dialog.cancelled.connect(_on_panel_cancelled)


## How many of the seat's units can still act this turn: End Turn's question asks while any can,
## and the [TurnBar] shows the same count under its button. 0 with no battle bound.
func units_left_to_act() -> int:
	if _session == null:
		return 0
	return TurnInputModel.acting_units(_session, _seat).size()


## Start in the opening swap window ([StartCommand]). Ignored outside it.
func request_start() -> void:
	if not is_accepting_input():
		return
	if _stage != Stage.SWAP and _stage != Stage.SWAP_PICKED:
		return
	var command: StartCommand = TurnInputModel.start_command(_session, _seat)
	if command != null:
		_send(command)


## open_runes: from IDLE or MOVE focuses the rune bar on its first rune that can be cast
## (RUNE_SLOTS); in RUNE_SLOTS closes it, as cancel does. Refused ([method rune_bar_reason]), the
## message says why and nothing changes. Returns whether the bar opened or closed.
func request_runes() -> bool:
	if _session == null or _session.is_finished or rune_bar == null:
		return false
	if _stage == Stage.RUNE_SLOTS and is_accepting_input():
		return step_back()
	var reason: String = rune_bar_reason()
	if not reason.is_empty():
		_refuse_runes(reason)
		return false
	_begin_bar_use()
	_advance(Stage.RUNE_SLOTS)
	rune_bar.focus_rune(_bar_rune_id)
	_redraw()
	return true


## event_log_focus: from IDLE or MOVE opens the event log and focuses its header (EVENT_LOG); in
## EVENT_LOG leaves as cancel does, collapsing it again if it opened it, so a second press undoes
## the first. Returns false, doing nothing, elsewhere, while input isn't taken, or with no log
## showing (unset, hidden or under a panel).
func request_event_log() -> bool:
	if not is_accepting_input() or not _can_focus_log():
		return false
	if _stage == Stage.EVENT_LOG:
		if _is_log_opened_by_focus:
			event_log.set_open(false)
		return step_back()
	if _stage != Stage.IDLE and _stage != Stage.MOVE:
		return false
	_is_log_opened_by_focus = not event_log.is_open()
	event_log.set_open(true)
	_advance(Stage.EVENT_LOG)
	_redraw()
	return true


## heirloom_bar_focus: from IDLE or MOVE focuses the heirloom bar on its last focused icon
## (HEIRLOOM_BAR); in HEIRLOOM_BAR closes it, as cancel does. Returns false, doing nothing,
## elsewhere, while input isn't taken, or with no bar or no icon showing.
func request_heirloom_bar() -> bool:
	if not is_accepting_input() or not _can_focus_heirlooms():
		return false
	if _stage == Stage.HEIRLOOM_BAR:
		return step_back()
	if _stage != Stage.IDLE and _stage != Stage.MOVE:
		return false
	_advance(Stage.HEIRLOOM_BAR)
	heirloom_bar.focus_icon()
	_redraw()
	return true


## The scroll actions: moves the event log [param pages] pages down (up when negative), in any
## stage while it shows ([method EventLog.is_shown]), playback included. Returns whether it moved.
func scroll_event_log(pages: int) -> bool:
	if _session == null or event_log == null or not event_log.is_shown():
		return false
	var before: int = event_log.get_scroll()
	event_log.scroll_pages(pages)
	return event_log.get_scroll() != before


## A held rune picked on the bar (a click, or accept in RUNE_SLOTS): opens the target picker on its
## targets (TARGET) from IDLE, MOVE or RUNE_SLOTS. Refused, or [param rune_id] with no target now,
## the message says why. Returns whether the picker opened.
func pick_rune(rune_id: String) -> bool:
	if _session == null or _session.is_finished:
		return false
	var reason: String = rune_bar_reason()
	if not reason.is_empty():
		_refuse_runes(reason)
		return false
	var held: TurnInputModel.HeldRune = _held_rune(rune_id)
	if held == null:
		return false
	if held.option == null:
		_show_message("%s: %s." % [held.label, held.reason])
		return false
	var is_new_use: bool = _stage != Stage.RUNE_SLOTS
	if is_new_use:
		_begin_bar_use()
	_bar_rune_id = rune_id
	_rune = held.option
	var list: TargetList = TargetList.new(_rune.targets)
	if not _open_picker(Stage.TARGET, _rune.title, list, _rune.refused):
		_rune = null
		_targets = null
		if is_new_use:
			_bar_origin = Stage.INACTIVE
		return false
	_redraw()
	_show_current_target()
	return true


## A held rune's Discard on the bar: asks first (DISCARD_CONFIRM), whose Confirm sends
## [DiscardRuneCommand]; from IDLE, MOVE or RUNE_SLOTS. Refused, the message says why. Returns
## whether the question opened.
func request_discard(rune_id: String) -> bool:
	if _session == null or _session.is_finished:
		return false
	var reason: String = rune_bar_reason()
	if not reason.is_empty():
		_refuse_runes(reason)
		return false
	var held: TurnInputModel.HeldRune = _held_rune(rune_id)
	if held == null or held.discard == null:
		return false
	var is_new_use: bool = _stage != Stage.RUNE_SLOTS
	if is_new_use:
		_begin_bar_use()
	_bar_rune_id = rune_id
	var dialog: BattlePanel = _open_panel(
			Stage.DISCARD_CONFIRM, confirm_dialog_scene, DISCARD_QUESTION % [held.label]
	)
	if dialog == null:
		if is_new_use:
			_bar_origin = Stage.INACTIVE
		return false
	_discard = held.discard
	dialog.confirmed.connect(_on_discard_dialog_confirmed)
	dialog.cancelled.connect(_on_panel_cancelled)
	_redraw()
	return true


## Why the rune bar can't be used now, as the bar and the message show it; empty when it can:
## in IDLE, MOVE or RUNE_SLOTS of the seat's player phase on its own map, settled, with a rune
## held. The phase cases follow [method CommandValidator.player_phase_reason].
func rune_bar_reason() -> String:
	if _session == null or _session.is_finished:
		return RUNES_BATTLE_OVER
	if _is_waiting or not view.is_settled():
		return RUNES_PLAYING
	if not CommandValidator.player_phase_reason(_session, _seat).is_empty():
		# NOTE: the same three cases as CommandValidator.player_phase_reason(); keep them in step.
		var state: CombatState = _session.state
		if state.map.opening_swap_open:
			return RUNES_BEFORE_START
		if state.ended_seats.has(_seat) and state.phase_side == PLAYER:
			return RUNES_TURN_ENDED
		return RUNES_ENEMY_PHASE
	if not _session.seats.has(_seat):
		return RUNES_OWN_MAP
	if get_held_runes().is_empty():
		return RUNES_NONE
	match _stage:
		Stage.IDLE, Stage.MOVE, Stage.RUNE_SLOTS:
			return ""
		Stage.END_CONFIRM, Stage.DETAIL, Stage.EVENT_LOG, Stage.HEIRLOOM_BAR:
			return RUNES_PANEL_OPEN
	if _bar_origin != Stage.INACTIVE:
		return RUNES_RUNE_BUSY
	return RUNES_UNIT_BUSY


## The seat's runes as the bar shows them ([method TurnInputModel.held_runes]), read again once a
## fact has been recorded since, outside playback, which shows the runes as they were before it.
## Empty while unbound.
func get_held_runes() -> Array[TurnInputModel.HeldRune]:
	if _session == null:
		return []
	var seq: int = _session.last_seq()
	if seq != _held_seq and not _is_waiting and view.is_settled():
		_held = TurnInputModel.held_runes(_session, _seat)
		_held_seq = seq
	return _held


func _read_mouse(mouse: InputEventMouse) -> void:
	var local: InputEventMouse = view.make_input_local(mouse) as InputEventMouse
	var tile: Vector2i = view.tile_at(local.position)
	var button: InputEventMouseButton = mouse as InputEventMouseButton
	if button != null:
		if not button.pressed:
			return
		# A HUD button clicked earlier keeps keyboard focus, and would take ui_accept from the
		# board; a panel's rows keep theirs.
		if panel_host.depth() == 0:
			get_viewport().gui_release_focus()
		var is_focused_away: bool = (
				_stage in [Stage.RUNE_SLOTS, Stage.EVENT_LOG, Stage.HEIRLOOM_BAR]
		)
		if button.button_index == MOUSE_BUTTON_LEFT and is_focused_away:
			step_back()
		elif button.button_index == MOUSE_BUTTON_LEFT and _follows_mouse():
			move_cursor(tile)
			confirm_tile(tile)
		return
	if _follows_mouse() and tile != _cursor:
		move_cursor(tile)
		if _is_targeting(_stage) and _targets.select(_targets.index_at(tile)):
			_show_current_target()


# Whether action, listed in context's row, can do anything now (see get_live_actions()).
func _can_act_now(context: StringName, action: StringName) -> bool:
	match action:
		&"toggle_save_debug":
			return OS.is_debug_build()
		&"toggle_danger_zone":
			return not _session.is_finished
		&"end_turn":
			# On a co-op teammate's map with none of the seat's units, neither Start nor End Turn
			# is accepted; with units, as in solo, one always is.
			if context == &"SWAP" or context == &"SWAP_PICKED":
				return TurnInputModel.start_command(_session, _seat) != null
			if context in [&"IDLE", &"MOVE", &"MOVE_AFTER"]:
				return TurnInputModel.end_turn_command(_session, _seat) != null
		&"cycle_weapon":
			return _targets != null and _targets.weapon_count() > 1
		&"forecast_details":
			return _is_forecast_open() and _forecast_panel.can_show_breakdown()
		&"target_prev", &"target_next":
			if context == &"IDLE":
				return true
			if context == &"DETAIL":
				var shown: UnitDetailViewModel = (
						_detail_panel.get_view() if is_instance_valid(_detail_panel) else null
				)
				return shown != null and shown.side_count > 1
			return _targets != null and _targets.targets().size() > 1
		&"unit_detail":
			if context == &"DETAIL":
				return true
			return unit_detail_scene != null and not detail_unit().is_empty()
		&"open_runes":
			return context == &"RUNE_SLOTS" or (rune_bar != null and rune_bar_reason().is_empty())
		&"event_log_focus":
			return _can_focus_log()
		&"heirloom_bar_focus":
			return _can_focus_heirlooms()
		# ASSUMPTION: on a map that marks nothing (Rout, Survive) Find hides and does nothing.
		&"find_objective":
			return not ObjectiveFinder.targets(_session).is_empty()
		# ASSUMPTION: (P24 266) hidden unless the enemy under the cursor has a chip.
		&"intent_info":
			return _has_info_enemy_now()
		&"event_log_scroll_up", &"event_log_scroll_down":
			return event_log != null and event_log.can_scroll()
		&"ui_accept":
			if context == &"ACTION":
				var menu: ActionMenu = panel_host.top() as ActionMenu
				return menu != null and menu.get_pointed() >= 0
			if context == &"FORECAST_DETAILS":
				# A breakdown step takes focus to scroll; only a button acts on accept.
				return get_viewport().gui_get_focus_owner() is BaseButton
		&"ui_left", &"ui_right":
			if context == &"FORECAST_DETAILS":
				return _is_focus_in_button_pair()
			if context == &"POUCH_USE" or context == &"POUCH_SWAP":
				return _pouch != null and (
						_pouch.use_option != null or _pouch.swap_option != null
				)
			if context == &"RUNE_SLOTS":
				return get_held_runes().size() > 1
			if context == &"HEIRLOOM_BAR":
				return heirloom_bar != null and heirloom_bar.get_icons().size() > 1
		&"ui_up", &"ui_down":
			if context == &"EVENT_LOG":
				return event_log != null and event_log.can_scroll()
			if context == &"DETAIL":
				return is_instance_valid(_detail_panel) and (
						_detail_panel.can_scroll() or not _detail_panel.get_focus_rows().is_empty()
				)
			if context == &"RUNE":
				return _action != null and _action.runes.size() > 1
			if context == &"POUCH_TARGET":
				return _targets != null and _targets.targets().size() > 1
			if context == &"FORECAST" or context == &"FORECAST_DETAILS":
				# Up and down reach the Details and Next weapon row, which only an exchange or a
				# second weapon shows.
				var model: ForecastViewModel = (
						_forecast_panel.get_model() if is_instance_valid(_forecast_panel) else null
				)
				return (
						model != null
						and (model.kind == ForecastViewModel.Kind.EXCHANGE or model.can_cycle())
				)
	return true


# A rune from the bar starts in IDLE or MOVE: remembers that stage and the cursor to return to,
# and drops MOVE's hover preview and path, which the bar's stages don't show.
func _begin_bar_use() -> void:
	_bar_origin = _stage
	_bar_cursor = _cursor
	if _stage == Stage.MOVE:
		_clear_preview()
		_path.clear()
		_draw_path()


# Back in the stage a rune from the bar was used from (cancel): the cursor returns, and the use
# ends unless that stage is the bar itself.
func _return_from_bar_use() -> void:
	if _bar_origin == Stage.INACTIVE:
		return
	if _stage == Stage.RUNE_SLOTS:
		move_cursor(_bar_cursor)
		rune_bar.focus_rune(_bar_rune_id)
	elif _stage == Stage.IDLE or _stage == Stage.MOVE:
		move_cursor(_bar_cursor)
		_bar_origin = Stage.INACTIVE
		_bar_cursor = CombatFact.NO_TILE


# The held rune rune_id as the bar shows it; null when it isn't held.
func _held_rune(rune_id: String) -> TurnInputModel.HeldRune:
	for held: TurnInputModel.HeldRune in get_held_runes():
		if held.rune_id == rune_id:
			return held
	return null


func _refuse_runes(reason: String) -> void:
	_show_message("Runes: %s" % [reason])


func _show_message(text: String) -> void:
	if message != null:
		message.show_message(text)


# Whether event_log_focus can focus or close the log: set, in the tree and under no panel.
func _can_focus_log() -> bool:
	return (
			event_log != null
			and event_log.is_visible_in_tree()
			and not event_log.is_covered()
	)


# Whether heirloom_bar_focus can focus or close the bar: set, shown and holding an icon.
func _can_focus_heirlooms() -> bool:
	return heirloom_bar != null and heirloom_bar.is_visible_in_tree() and heirloom_bar.has_icons()


# The event log's actions and the right stick's pushes (heirloom_bar_focus sideways, the log's
# scrolling up and down), in any stage (see the input block); true when event was one of them.
# Their stick motion goes to _read_log_stick(), so a push counts once, not per motion event.
func _take_log_input(event: InputEvent) -> bool:
	var actions: Array[StringName] = [
		&"heirloom_bar_focus", &"event_log_scroll_up", &"event_log_scroll_down",
	]
	var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	if motion != null:
		for action: StringName in actions:
			if motion.is_action(action):
				_read_log_stick(motion, action == &"heirloom_bar_focus")
				return true
		return false
	if event.is_action_pressed(&"event_log_scroll_up", true):
		scroll_event_log(-1)
		return true
	if event.is_action_pressed(&"event_log_scroll_down", true):
		scroll_event_log(1)
		return true
	if event.is_action_pressed(&"event_log_focus"):
		request_event_log()
		return true
	return false


# The stick's push on one axis: sideways (is_focus) once per push while it is past the deadzone
# and larger than the vertical push, focusing or closing the heirloom bar when pushed left and
# doing nothing when pushed right (unbound); up or down, while the larger, scrolls a page and
# repeats as pad_repeat's directions do (_repeat_log_scroll()).
func _read_log_stick(motion: InputEventJoypadMotion, is_focus: bool) -> void:
	var deadzone: float = InputMap.action_get_deadzone(&"heirloom_bar_focus")
	if is_focus:
		_log_stick.x = motion.axis_value
	else:
		_log_stick.y = motion.axis_value
	var across: float = absf(_log_stick.x)
	var along: float = absf(_log_stick.y)
	if across < deadzone:
		_is_log_focus_latched = false
	elif across > along and not _is_log_focus_latched:
		_is_log_focus_latched = true
		if _log_stick.x < 0.0:
			request_heirloom_bar()
	var held: int = 0
	if along >= deadzone and along >= across:
		held = 1 if _log_stick.y > 0.0 else -1
	if held == _log_scroll_held:
		return
	_log_scroll_held = held
	if held != 0:
		_log_scroll_left = pad_repeat.first_delay if is_instance_valid(pad_repeat) else INF
		scroll_event_log(held)


# Repeats the held stick's page scroll at pad_repeat's interval; never without a pad_repeat.
func _repeat_log_scroll(delta: float) -> void:
	if _log_scroll_held == 0 or not is_instance_valid(pad_repeat):
		return
	_log_scroll_left -= delta
	if _log_scroll_left > 0.0:
		return
	_log_scroll_left = pad_repeat.repeat_interval
	scroll_event_log(_log_scroll_held)


# EVENT_LOG's up and down, before the GUI's focus moves: a line each, a key by its echo, a pad's
# d-pad or stick through pad_repeat (its steps reach _on_pad_repeat_stepped()). True when event
# was one, pressed or not, so the GUI never moves focus up or down out of the log.
func _take_log_arrow(event: InputEvent) -> bool:
	if not event.is_action(&"ui_up") and not event.is_action(&"ui_down"):
		return false
	var is_pad: bool = event is InputEventJoypadButton or event is InputEventJoypadMotion
	if is_pad and is_instance_valid(pad_repeat):
		pad_repeat.take(event)
	elif event.is_action_pressed(&"ui_up", true):
		event_log.scroll_lines(-1)
	elif event.is_action_pressed(&"ui_down", true):
		event_log.scroll_lines(1)
	return true


func _follows_mouse() -> bool:
	return (
			_stage in [Stage.SWAP, Stage.SWAP_PICKED, Stage.IDLE, Stage.MOVE]
			or _is_targeting(_stage)
	)


# Whether stage picks from a target list on the board: TARGET, or Recall's PAIR_TARGET.
func _is_targeting(stage: Stage) -> bool:
	return stage == Stage.TARGET or stage == Stage.PAIR_TARGET


# target_next / target_prev: units in IDLE, the detail's unit in DETAIL, targets in TARGET and
# CONFIRM (see the input block).
func _cycle(forward: bool) -> void:
	if _stage == Stage.IDLE:
		cycle_unit(forward)
	elif _stage == Stage.DETAIL:
		step_unit_detail(forward)
	else:
		cycle_target(forward)


# The unit on tile that has a detail; empty for none. A standing breakable occupies its tile too,
# but it is on neither side and has no detail.
func _unit_at(tile: Vector2i) -> String:
	var occupant: String = _session.state.occupant_at(tile)
	if occupant.is_empty() or _session.state.side_of(occupant) == CombatFact.CombatSide.NONE:
		return ""
	return occupant


# unit_id's detail: the session's view, its run record's level, XP and growths, and its intent
# unless the seat's intents are hidden. Null for a unit not on the map.
func _detail_view(unit_id: String) -> UnitDetailViewModel:
	var record: UnitInstance = run_units.get(unit_id, null) as UnitInstance
	return UnitDetailViewModel.build(_session, unit_id, record, not are_intents_hidden())


# A right click on a unit in SWAP, SWAP_PICKED, IDLE or MOVE opens its detail, keeping the
# selection, and returns true; anywhere else (a HUD control under the mouse, an empty tile,
# another stage) it stays Back.
func _opens_detail_by_click(event: InputEvent) -> bool:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_RIGHT:
		return false
	if not is_accepting_input() or _stage not in _DETAIL_FROM:
		return false
	if get_viewport().gui_get_hovered_control() != null:
		return false
	var local: InputEventMouse = view.make_input_local(button) as InputEventMouse
	var unit_id: String = _unit_at(view.tile_at(local.position))
	return not unit_id.is_empty() and request_unit_detail(unit_id)


func _step_cursor(direction: Vector2i) -> void:
	if _stage in [Stage.SWAP, Stage.SWAP_PICKED, Stage.IDLE, Stage.MOVE]:
		move_cursor(_cursor + direction)


func _is_cancel(event: InputEvent) -> bool:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null:
		return button.pressed and button.button_index == MOUSE_BUTTON_RIGHT
	return event.is_action_pressed(&"ui_cancel")


func _select(unit_id: String) -> void:
	_unit_id = unit_id
	_move_tiles = TurnInputModel.move_tiles(_session, unit_id)
	_attack_tiles = TurnInputModel.attack_tiles(_session, unit_id)
	_support_tiles = TurnInputModel.support_tiles(_session, unit_id)
	_is_move_tile.clear()
	for tile: Vector2i in _move_tiles:
		_is_move_tile[tile] = true
	_advance(Stage.MOVE)
	move_cursor(_session.state.tile_of(unit_id))
	_redraw()


# Accept on a move tile: another tile walks the token there first (WALK), its own opens the menu.
func _pick_tile(tile: Vector2i) -> void:
	_end_tile = tile
	_path = TurnInputModel.path_to(_session, _unit_id, tile)
	var options: Array[TurnInputModel.ActionOption] = TurnInputModel.actions_at(
			_session, _unit_id, _path
	)
	if options.is_empty():
		return
	# Kept from here to CONFIRM; a request already shown or running for the tile is reused.
	if _has_preview_widgets():
		_previews.request(_unit_id, tile)
	var is_after: bool = TurnInputModel.is_second_move(_session, _unit_id)
	if not view.stage_walk(_unit_id, _path):
		# A second move has no menu (CActionMenu6After): its own tile waits at once.
		if is_after:
			_send(options[0].command)
		else:
			_open_action_menu(options)
	else:
		_walk_options = options
		_advance(Stage.WALK)
		_redraw()
	_show_intents()
	_draw_danger_zone()


# Opens the radial menu on options, stepping forward into ACTION: centred on the unit's tile on
# screen, each greyed wedge with the game's reason.
func _open_action_menu(options: Array[TurnInputModel.ActionOption]) -> void:
	var request: ActionMenu.Request = ActionMenu.Request.new()
	request.options = options
	request.refusals = TurnInputModel.refusals_at(_session, _unit_id, _path, options)
	request.is_staff_held = not TurnInputModel.support_ranges(_session, _unit_id).is_empty()
	var unit: CombatUnitState = _session.state.unit(_unit_id)
	request.is_pouch_filled = (
			not unit.pouch_item_id.is_empty() or not unit.stowed_weapon_id.is_empty()
	)
	var tile: Vector2i = _end_tile if _end_tile != CombatFact.NO_TILE else unit.tile
	request.anchor = view.get_global_transform_with_canvas() * view.tile_to_position(tile)
	request.has_anchor = true
	_menu_options = options
	var menu: BattlePanel = _open_panel(Stage.ACTION, action_menu_scene, request)
	if menu == null:
		_menu_options = []
		return
	menu.confirmed.connect(_on_action_menu_confirmed)
	menu.cancelled.connect(_on_panel_cancelled)
	menu.highlighted.connect(_on_action_menu_highlighted)
	_redraw()


# The Pouch's panel for its item (POUCH): Use, Swap, or a passive item's note.
func _open_pouch() -> void:
	_pouch = PouchViewModel.build(_session, _unit_id, _path, _menu_options, run_units)
	var scene: PackedScene = null
	match _pouch.kind:
		PouchViewModel.Kind.USE:
			scene = pouch_use_scene
		PouchViewModel.Kind.SWAP:
			scene = pouch_swap_scene
		PouchViewModel.Kind.PASSIVE:
			scene = pouch_passive_scene
	var panel: BattlePanel = null
	if _pouch.kind != PouchViewModel.Kind.EMPTY:
		panel = _open_panel(Stage.POUCH, scene, _pouch)
	if panel == null:
		_pouch = null
		return
	panel.confirmed.connect(_on_pouch_confirmed)
	panel.cancelled.connect(_on_panel_cancelled)
	_redraw()


# The hint context of POUCH: its panel's.
func _pouch_context() -> StringName:
	if _pouch != null and _pouch.kind == PouchViewModel.Kind.SWAP:
		return &"POUCH_SWAP"
	if _pouch != null and _pouch.kind == PouchViewModel.Kind.PASSIVE:
		return &"POUCH_PASSIVE"
	return &"POUCH_USE"


# Whether the targets being picked are the Pouch item's takers.
func _is_item_pick() -> bool:
	return (
			_rune == null and _action != null
			and _action.kind == TurnInputModel.ActionKind.ITEM
	)


# W in MOVE_AFTER: the second move ends where the unit stands.
func _wait_in_place() -> void:
	var stay: Array[Vector2i] = []
	var options: Array[TurnInputModel.ActionOption] = TurnInputModel.actions_at(
			_session, _unit_id, stay
	)
	if not options.is_empty():
		_send(options[0].command)


# Picks unit_id in the swap window: its partners' tiles, or a swap visitor's free deployment tiles.
func _pick_swap_unit(unit_id: String) -> void:
	var partners: Array[TurnInputModel.TargetOption] = TurnInputModel.swap_partners(
			_session, unit_id
	)
	partners.append_array(TurnInputModel.opening_moves(_session, unit_id))
	if partners.is_empty():
		return
	_unit_id = unit_id
	_targets_by_tile.clear()
	for partner: TurnInputModel.TargetOption in partners:
		_targets_by_tile[partner.tile] = partner
	_advance(Stage.SWAP_PICKED)
	_redraw()


# The step between the target and the command: the forecast panel for an attack, a staff, a
# shove or a rune, the confirm dialog for the rest (see the state block).
func _open_confirm() -> void:
	_forecast_panel = null
	_confirm_dialog = null
	var turn: UnitTurnCommand = _targets.current().command as UnitTurnCommand
	var is_cast: bool = _targets.current().command is CastRuneCommand
	# ASSUMPTION: the forecast takes the confirm dialog's place (Confirm on it sends), as Godot_FE's
	# forecast took ui_confirm; a second question after the forecast would ask twice.
	var has_forecast: bool = is_cast or (turn != null and turn.needs_fresh_forecast())
	if forecast_panel_scene != null and has_forecast:
		var panel: ForecastPanel = (
				_open_panel(Stage.CONFIRM, forecast_panel_scene, _forecast_model()) as ForecastPanel
		)
		if panel == null:
			return
		_forecast_panel = panel
		panel.confirmed.connect(_on_confirm_dialog_confirmed)
		panel.cancelled.connect(_on_panel_cancelled)
		panel.weapon_cycle_requested.connect(_on_forecast_panel_weapon_cycle_requested)
		panel.breakdown_toggled.connect(_on_forecast_panel_breakdown_toggled)
		_redraw()
		return
	var dialog: BattlePanel = _open_panel(Stage.CONFIRM, confirm_dialog_scene, _confirm_question())
	if dialog == null:
		return
	_confirm_dialog = dialog as ConfirmDialog
	dialog.confirmed.connect(_on_confirm_dialog_confirmed)
	dialog.cancelled.connect(_on_panel_cancelled)
	_redraw()


# The confirm dialog's question for the current target: a rune's names the rune, and Recall's
# both its units.
func _confirm_question() -> String:
	if _rune == null:
		return "%s %s?" % [_action.label, _targets.current().label]
	var aimed: String = _targets.current().label
	if _first_targets != null:
		aimed = "%s ↔ %s" % [_first_targets.current().label, aimed]
	return "%s %s?" % [_rune.label, aimed]


# The forecast of the current target with the weapon shown; a rune's cast preview for a rune.
func _forecast_model() -> ForecastViewModel:
	var cast: CastRuneCommand = _targets.command() as CastRuneCommand
	if cast != null:
		return ForecastViewModel.build_rune(_session, cast, "" if _rune == null else _rune.text)
	var command: UnitTurnCommand = _targets.command() as UnitTurnCommand
	return ForecastViewModel.build(
			_session, command, _targets.weapon_index(), _targets.weapon_count()
	)


# Puts the cursor, the outlines and the picker's focus on the target list's current target, and
# in CONFIRM shows it on the open panel. In TARGET, Spark's current keg, or Demolish's, has its
# chain of blasts redrawn.
func _show_current_target() -> void:
	if _targets == null or _targets.is_empty():
		return
	move_cursor(_targets.current().tile)
	_draw_target_marks()
	live_actions_changed.emit()
	if is_instance_valid(_picker) and _is_targeting(_stage):
		_picker.focus_row(_targets.current_index())
	if _stage == Stage.TARGET and _rune != null and _rune.target_kind == ContentIds.RUNE_OBJECT:
		_target_preview = _forecast_model()
		_redraw()
	elif _stage == Stage.TARGET and _rune == null and _is_demolishing_keg():
		_target_preview = _forecast_model()
		_redraw()
	elif _stage == Stage.TARGET and _target_preview != null:
		_target_preview = null
		_redraw()
	if _stage != Stage.CONFIRM:
		return
	if is_instance_valid(_forecast_panel):
		_forecast_panel.show_forecast(_forecast_model())
		_redraw()
	elif is_instance_valid(_confirm_dialog):
		_confirm_dialog.open_with(_confirm_question())


# Opens the confirm for target index of the list; for Recall's first unit, its partners instead.
func _pick_target(index: int) -> void:
	if not _is_targeting(_stage) or _targets == null:
		return
	_targets.select(index)
	_show_current_target()
	if _stage == Stage.TARGET and _rune != null and _rune.target_kind == ContentIds.RUNE_PAIR:
		_open_partners()
		return
	# ASSUMPTION: (P24 429) the item target pick sends the use on the taker picked, unconfirmed:
	# its rows already show what it does, and the Use panel said it ends the turn.
	if _stage == Stage.TARGET and _is_item_pick():
		_send(_targets.current().command)
		return
	_open_confirm()


# Recall's first unit is picked: its partners open on a second picker (PAIR_TARGET), the first
# list kept to step back to.
func _open_partners() -> void:
	var first: TurnInputModel.TargetOption = _targets.current()
	var list: TargetList = TargetList.new(first.partners)
	var previous_targets: TargetList = _targets
	var previous_picker: TargetPicker = _picker
	var empty: Array[TurnInputModel.TargetOption] = []
	if not _open_picker(
			Stage.PAIR_TARGET, "%s: %s ↔ …" % [_rune.label, first.label], list, empty
	):
		_targets = previous_targets
		_picker = previous_picker
		return
	_first_targets = previous_targets
	_first_picker = previous_picker
	_redraw()
	_show_current_target()


# Opens the target picker on list for stage, with title and refused's greyed rows, making list
# the controller's targets. Returns whether it opened.
func _open_picker(
		stage: Stage,
		title: String,
		list: TargetList,
		refused: Array[TurnInputModel.TargetOption]
) -> bool:
	var request: TargetPicker.Request = TargetPicker.Request.new()
	request.title = title
	request.targets = list.targets()
	request.refused = refused
	_targets = list
	var picker: BattlePanel = _open_panel(stage, target_picker_scene, request)
	if picker == null:
		return false
	_picker = picker as TargetPicker
	picker.confirmed.connect(_on_target_picker_confirmed)
	picker.highlighted.connect(_on_target_picker_highlighted)
	picker.cancelled.connect(_on_panel_cancelled)
	return true


# Outlines every target of the list by its side, all at one strength (the crosshair marks the
# current one), and Recall's first unit as picked once its partner is being chosen; none outside
# TARGET, PAIR_TARGET and CONFIRM.
func _draw_target_marks() -> void:
	if not is_instance_valid(view):
		return
	var marks: Array[TargetMark.Spec] = []
	if _targets != null and (_is_targeting(_stage) or _stage == Stage.CONFIRM):
		var options: Array[TurnInputModel.TargetOption] = _targets.targets()
		for i: int in options.size():
			var spec: TargetMark.Spec = TargetMark.Spec.new()
			spec.tile = options[i].tile
			spec.side = _session.state.side_of(options[i].target_id)
			spec.is_current = i == _targets.current_index()
			marks.append(spec)
		if _first_targets != null and _first_targets.current() != null:
			var picked: TargetMark.Spec = TargetMark.Spec.new()
			picked.tile = _first_targets.current().tile
			picked.side = _session.state.side_of(_first_targets.current().target_id)
			picked.is_picked = true
			marks.append(picked)
	view.show_target_marks(marks)


# Asks for tile's move preview while it is one of the selected unit's move tiles, else clears it.
func _request_preview(tile: Vector2i) -> void:
	if not _has_preview_widgets():
		return
	if _is_move_tile.has(tile):
		_previews.request(_unit_id, tile)
		return
	_clear_preview()


# Drops the preview, its damage, its intents and its danger zone; the display and the zone fall
# back to the session's.
func _clear_preview() -> void:
	var had_preview: bool = _previews.shown() != null
	_previews.clear()
	# The widgets can be freed first when the screen is torn down; unbind() still calls this.
	if is_instance_valid(move_preview_marks):
		move_preview_marks.clear()
	if had_preview:
		_show_intents()
		_draw_danger_zone()


func _has_preview_widgets() -> bool:
	return move_preview_marks != null or intent_display != null


# The units the move preview queue sweeps, in order: the selected one, the one under the cursor,
# then the seat's other units that can act, in state order. Read again only when the board, the
# selection or the cursor's unit changed since.
func _sweep_order() -> PackedStringArray:
	var under: String = _unit_at(_cursor)
	var read_at: String = "%d %d %d %s %s" % [
		_session.get_instance_id(), _seat, _session.last_seq(), _unit_id, under,
	]
	if read_at == _sweep_read_at:
		return _sweep_units
	_sweep_read_at = read_at
	_sweep_units = PackedStringArray()
	var acting: PackedStringArray = TurnInputModel.acting_units(_session, _seat)
	for first: String in [_unit_id, under]:
		if acting.has(first) and not _sweep_units.has(first):
			_sweep_units.append(first)
	for unit_id: String in acting:
		if not _sweep_units.has(unit_id):
			_sweep_units.append(unit_id)
	return _sweep_units


# Whether stage shows a move preview: MOVE the hovered tile's, and WALK to CONFIRM the picked
# tile's, kept from the pick until Cancel snaps the token back (question 35 (1)); the rune stages
# are part of the action.
func _keeps_preview(stage: Stage) -> bool:
	return stage in [
		Stage.MOVE, Stage.WALK, Stage.ACTION, Stage.RUNE, Stage.TARGET, Stage.PAIR_TARGET,
		Stage.CONFIRM,
	]


# The move preview the board shows now: the queue's in MOVE; from WALK to CONFIRM only the picked
# tile's; null elsewhere, or while it is still on its worker thread.
func _shown_preview() -> MovePreview:
	if not _keeps_preview(_stage):
		return null
	var preview: MovePreview = _previews.shown()
	if preview == null or _stage == Stage.MOVE:
		return preview
	return preview if preview.unit_id == _unit_id and preview.tile == _end_tile else null


# Draws the intents that apply now on the intent display: the shown move preview's
# (_shown_preview()), else the session's, while they are current (no newer fact), the board is
# settled and no command is waited on; otherwise none, so no icon stands where a token is still
# walking. None at all while are_intents_hidden(): the previews still run, for the danger zone.
func _show_intents() -> void:
	if not is_instance_valid(intent_display):
		return
	var shown: Intents = null
	var is_preview: bool = false
	var changed: PackedStringArray = []
	if (
			_session != null
			and not _session.is_finished
			and not _is_waiting
			and view.is_settled()
			and not are_intents_hidden()
	):
		var seq: int = _session.last_seq()
		var preview: MovePreview = _shown_preview()
		if preview != null and preview.intents != null and preview.based_on_seq == seq:
			shown = preview.intents
			is_preview = true
			changed = preview.changed_enemies
		elif _session.intents != null and _session.intents.based_on_seq == seq:
			shown = _session.intents
	_show_preview_damage(shown if is_preview else null)
	if shown == null:
		intent_display.clear()
		_tell_info_enemy()
		return
	var model: IntentViewModel = IntentViewModel.build(_session, shown, is_preview, changed)
	intent_display.show_intents(model, view.tile_to_position)
	intent_display.set_hovered(_hovered_enemy())
	_tell_info_enemy()


# ASSUMPTION: (P24 613) the hover's damage shows with the preview's intents, from MOVE to the
# target pick; on the forecast (CONFIRM) the forecast's own flash has the bars.
# Pulses on the HP bars the damage of the move preview whose intents (previewed) show; none
# while previewed is null or the forecast is open.
func _show_preview_damage(previewed: Intents) -> void:
	if not is_instance_valid(view):
		return
	var preview: MovePreview = null
	if previewed != null and _stage != Stage.CONFIRM:
		preview = _shown_preview()
	view.show_preview_damage(preview)


# Whether intent_info is read now: in IDLE and MOVE (MOVE_AFTER too), the hint contexts.
func _reads_intent_info() -> bool:
	var context: StringName = get_hint_context()
	return context == &"IDLE" or context == &"MOVE" or context == &"MOVE_AFTER"


# An intent_info event: a key or button press, or the trigger crossing its deadzone (a held
# trigger's stream of motion presses once), toggles the description.
func _read_intent_info(event: InputEvent) -> void:
	if event.is_echo():
		return
	var is_down: bool = event.is_action_pressed(&"intent_info")
	if event is InputEventJoypadMotion:
		var is_edge: bool = is_down != _is_info_down
		_is_info_down = is_down
		if not is_edge:
			return
	if is_down and is_accepting_input():
		toggle_intent_info()


# Whether the enemy under the cursor has an intent shown to describe.
func _has_info_enemy_now() -> bool:
	return is_instance_valid(intent_display) and intent_display.has_entry(_hovered_enemy())


# Tells the hints again when intent_info gains or loses an enemy to describe.
func _tell_info_enemy() -> void:
	var has_info_enemy: bool = _has_info_enemy_now()
	if has_info_enemy != _has_info_enemy:
		_has_info_enemy = has_info_enemy
		live_actions_changed.emit()


# The enemy under the cursor; empty for none.
func _hovered_enemy() -> String:
	if _session == null or _cursor == CombatFact.NO_TILE:
		return ""
	var occupant: String = _session.state.occupant_at(_cursor)
	if occupant.is_empty() or _session.state.side_of(occupant) != ENEMY:
		return ""
	return occupant


# Draws the danger zone (red), its support tiles (purple) and the doors a Sapper's lever could move
# (outlined) while it is toggled on: from WALK to CONFIRM the picked tile's move preview's zone once
# it is drawn, else the board's as it stands, computed when none is kept; clears all three
# otherwise. The preview's support tiles are the board's reach less what its zone threatens:
# support reach isn't re-planned for the move.
func _draw_danger_zone() -> void:
	# The board can be freed first when the screen is torn down; unbind() still calls this.
	if not is_instance_valid(view) or view.get_danger_overlay() == null:
		return
	var overlay: TileOverlay = view.get_danger_overlay()
	var support: TileOverlay = view.get_danger_support_overlay()
	var doors: TileOverlay = view.get_door_overlay()
	if not _is_danger_shown or _session == null or _session.is_finished:
		overlay.clear()
		support.clear()
		doors.clear()
		return
	var zone: DangerZone = _picked_danger()
	var support_tiles: Array[Vector2i] = []
	# A kept preview with no zone of its own falls back to the board's, as before it was drawn.
	if zone != null:
		support_tiles = TurnInputModel.danger_support_tiles(_session, zone)
	else:
		if _danger == null:
			_danger = DangerZone.compute(_session.engine)
			_danger_support = TurnInputModel.danger_support_tiles(_session, _danger)
		zone = _danger
		support_tiles = _danger_support
	var tiles: Array[Vector2i] = []
	tiles.assign(zone.combined.keys())
	tiles.sort_custom(MapLayout.is_before)
	overlay.show_tiles(tiles)
	support.show_tiles(support_tiles)
	var door_tiles: Array[Vector2i] = []
	door_tiles.assign(zone.doors.keys())
	door_tiles.sort_custom(MapLayout.is_before)
	doors.show_tiles(door_tiles)


# The danger zone of the picked tile's move preview, from WALK to CONFIRM while it is current; null
# in MOVE (whose zone stays the board's) and elsewhere.
func _picked_danger() -> DangerZone:
	if _stage == Stage.MOVE:
		return null
	var preview: MovePreview = _shown_preview()
	if (
			preview == null
			or preview.intents == null
			or preview.based_on_seq != _session.last_seq()
	):
		return null
	# Null when the preview kept the session's own intents (the unit's own tile) and they hold none.
	return preview.intents.danger


# Recomputes the danger zone from the board that just settled and redraws it, turning it off when
# the swap window has closed since the last rebuild.
func _refresh_danger_zone() -> void:
	_danger = null
	if _session != null:
		var is_swapping: bool = TurnInputModel.is_swapping(_session, _seat)
		if _was_swapping and not is_swapping:
			_is_danger_shown = false
		_was_swapping = is_swapping
	_draw_danger_zone()


func _toggle_enemy_range(enemy_id: String) -> void:
	var at: int = _shown_enemies.find(enemy_id)
	if at >= 0:
		_shown_enemies.remove_at(at)
	else:
		_shown_enemies.append(enemy_id)
	_draw_enemy_ranges()


# Opens scene on the panel host for stage, stepping forward into it; null when it didn't open.
func _open_panel(stage: Stage, scene: PackedScene, payload: Variant) -> BattlePanel:
	var panel: BattlePanel = panel_host.open(scene, payload)
	if panel != null:
		_advance(stage)
	return panel


func _advance(stage: Stage) -> void:
	_history.append(_stage)
	_set_stage(stage)


func _set_stage(stage: Stage) -> void:
	var was_confirm: bool = _stage == Stage.CONFIRM
	_stage = stage
	if not _keeps_preview(stage):
		_clear_preview()
	elif was_confirm != (stage == Stage.CONFIRM):
		# The forecast takes the HP bars from the hover's damage, and gives them back.
		_show_intents()
	if view != null and view.get_cursor() != null:
		view.get_cursor().is_targeting = _is_targeting(stage) or stage == Stage.CONFIRM
		# ASSUMPTION: (P24 481) every target pick and its forecast show the crosshair, as the item
		# pick does; the confirm dialog (Item, no forecast scene) too, its target still marked.
		view.get_cursor().is_reticle = _is_targeting(stage) or stage == Stage.CONFIRM
	_refresh_widgets()
	live_actions_changed.emit()


func _clear_selection() -> void:
	_unit_id = ""
	_move_tiles.clear()
	_attack_tiles.clear()
	_support_tiles.clear()
	_is_move_tile.clear()
	_end_tile = CombatFact.NO_TILE
	_path.clear()
	_action = null
	_targets = null
	_rune = null
	_first_targets = null
	_first_picker = null
	_target_preview = null
	_forecast_panel = null
	_confirm_dialog = null
	_picker = null
	_detail_panel = null
	_walk_options.clear()
	_menu_options = []
	_pouch = null
	_targets_by_tile.clear()
	_discard = null
	_bar_origin = Stage.INACTIVE
	_bar_cursor = CombatFact.NO_TILE


# Sends command for the seat and resolves it, through CampaignService.submit_combat() when the
# battle is the run's (the one route, host and client) and on the encounter for one outside any
# run (a test's); input waits, with the board's marks cleared, until its playback settles, and on
# a client's mirror the host's settle too. A staged token stays where it walked.
func _send(command: Command) -> void:
	panel_host.flush()
	_history.clear()
	_sent_unit_id = _unit_id
	_resume_cursor = _bar_cursor if _bar_origin != Stage.INACTIVE else CombatFact.NO_TILE
	_resume_unit_id = _unit_id if _bar_origin == Stage.MOVE else ""
	_clear_selection()
	_rejection = ""
	_is_waiting = true
	_set_stage(Stage.INACTIVE)
	_redraw()
	_show_intents()
	var service: Node = _campaign_service()
	var run: CampaignSession = null
	if service != null:
		run = service.get(&"session") as CampaignSession
	if run == null or run.encounter != _encounter:
		_encounter.submit(command, _session.session_id)
		_encounter.resolve_queued()
	else:
		_is_awaiting_settle = run.is_mirror
		service.call(&"submit_combat", command, _session.session_id)
	if view.is_settled() and not _is_awaiting_settle:
		_after_playback()


# The CampaignService autoload, reached as a node, since this script also compiles in --script
# runs (the capture tool, the test suites) before autoload names exist. Null outside the tree.
func _campaign_service() -> Node:
	return get_node_or_null(^"/root/CampaignService") if is_inside_tree() else null


func _net_relay() -> Node:
	return get_node_or_null(^"/root/NetRelay") if is_inside_tree() else null


# Whether a command's playback runs: one sent and not yet settled, or the board still playing.
func _is_playing() -> bool:
	return _is_waiting or not view.is_settled()


# Whether event skips playback besides skip_playback: an accept press, or a left click the GUI
# left to the board.
func _is_skip_press(event: InputEvent) -> bool:
	if event.is_echo():
		return false
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null:
		return click.pressed and click.button_index == MOUSE_BUTTON_LEFT
	return event.is_action_pressed(&"ui_accept")


# Whether CONFIRM shows the forecast panel (the FORECAST hint context), where X is cycle_weapon.
func _is_forecast_open() -> bool:
	return _stage == Stage.CONFIRM and is_instance_valid(_forecast_panel)


# Whether the focused control is a button beside another shown one in its row, so left and right
# move between them.
func _is_focus_in_button_pair() -> bool:
	var focused: Control = get_viewport().gui_get_focus_owner()
	if not focused is BaseButton or not focused.get_parent() is HBoxContainer:
		return false
	for sibling: Node in focused.get_parent().get_children():
		if sibling != focused and sibling is BaseButton and (sibling as Control).visible:
			return true
	return false


# open_menu's press and release, read in _input before the pause menu's: a press where a hold can
# act starts one; the release after the hold has acted is taken, so the menu doesn't open. Any
# other release is a tap, left to the pause menu.
func _read_menu_hold(event: InputEvent) -> void:
	if event.is_action_pressed(&"open_menu"):
		_start_hold(&"open_menu")
		return
	if _hold_action != &"open_menu":
		return
	var has_acted: bool = _is_hold_acted
	_clear_hold()
	if has_acted:
		get_viewport().set_input_as_handled()


# end_turn's press and release: a press where a hold can act starts one; its release, before the
# hold has acted or been dropped, is a tap (request_end_turn()).
func _read_end_turn(event: InputEvent) -> void:
	if event.is_action_pressed(&"end_turn"):
		_start_hold(&"end_turn")
		return
	if _hold_action != &"end_turn":
		return
	var is_tap: bool = _is_holding()
	_clear_hold()
	if is_tap:
		request_end_turn()


# Starts action's hold where one can act (the swap window's stages, or IDLE and MOVE), replacing
# any other; returns whether it started.
func _start_hold(action: StringName) -> bool:
	var is_swap: bool = _stage in _SWAP_HOLD_FROM
	if not _can_hold(is_swap):
		return false
	_hold_action = action
	_hold_seconds = 0.0
	_hold_length = _hold_length_now()
	_is_swap_hold = is_swap
	_is_hold_acted = false
	_is_hold_dropped = false
	return true


# Whether a hold begun in the swap window (is_swap) or in the turn can go on: input is taken, the
# tree runs, and the stage is still one of that hold's.
func _can_hold(is_swap: bool) -> bool:
	if not is_accepting_input() or (is_inside_tree() and get_tree().paused):
		return false
	return _stage in (_SWAP_HOLD_FROM if is_swap else _TURN_HOLD_FROM)


func _is_holding() -> bool:
	return not _hold_action.is_empty() and not _is_hold_acted and not _is_hold_dropped


# Stops the hold without acting; its release, still awaited, is then no tap of end_turn.
func _drop_hold() -> void:
	if _is_holding():
		_is_hold_dropped = true


func _clear_hold() -> void:
	_hold_action = &""
	_hold_seconds = 0.0
	_is_hold_acted = false
	_is_hold_dropped = false


# A hold's End Turn: sent at once, with no question.
func _end_turn_unasked() -> void:
	var command: EndTurnCommand = TurnInputModel.end_turn_command(_session, _seat)
	if command != null:
		_send(command)


# The hold's length: Motion's Reveal duration. 0.0 with no Motion (a --script run), so a hold
# there acts on its first step.
func _hold_length_now() -> float:
	var motion: Node = _motion()
	if motion == null:
		return 0.0
	var length: float = motion.call(&"seconds", MotionScript.Duration.REVEAL)
	return length


# Motion's speed follows the fast-forward: the board's multiplier while it plays fast during a
# command's playback, else 1.0. Each frame; a tween keeps the speed it was built with.
func _follow_fast_forward_speed() -> void:
	var is_fast: bool = _session != null and _is_fast_forward() and _is_playing()
	_set_motion_speed(view.fast_forward_speed if is_fast else 1.0)


# Sets Motion's speed, only on a change; nothing with no Motion.
func _set_motion_speed(speed: float) -> void:
	var motion: Node = _motion()
	if motion == null:
		return
	var current: float = motion.get(&"speed")
	if current != speed:
		motion.set(&"speed", speed)


# The Motion autoload, reached as a node as _net_relay() is; null outside the tree.
func _motion() -> Node:
	return get_node_or_null(^"/root/Motion") if is_inside_tree() else null


# A non-echo fast_forward event. A key or button sends one only when it changes, so each is an
# edge; the trigger sends motion all the while it is held, so only crossing the action's deadzone
# is. Only an edge holds or lets go, so a hold a key moment let go stays let go while the input
# stays down. Read unbound too, so an input held into a battle needs a new press there.
func _read_fast_forward(event: InputEvent) -> void:
	var is_down: bool = event.is_action_pressed(&"fast_forward")
	var is_edge: bool = not (event is InputEventJoypadMotion) or is_down != _is_forward_down
	_is_forward_down = is_down
	if not is_edge or _session == null:
		return
	# ASSUMPTION: (P24 428) a press is read only while playback runs and in WALK: elsewhere it
	# holds nothing, so no co-op notice is sent for it; ACTION's peek is the menu's own.
	if is_down and not _is_playing() and _stage != Stage.WALK:
		return
	_is_forward_auto = false
	_hold_fast_forward(is_down)


# This player's fast-forward hold is now is_held: the other players hear a change, and the board
# plays fast by _is_fast_forward().
func _hold_fast_forward(is_held: bool) -> void:
	var is_changed: bool = is_held != _is_forward_held
	_is_forward_held = is_held
	if is_changed:
		_send_fast_forward()
	_apply_fast_forward()


func _apply_fast_forward() -> void:
	if _session != null and is_instance_valid(view):
		view.set_fast_forward(_is_fast_forward())


# Whether the board plays fast: this player holds and, on a map other players have units on, so
# does each of them (get_forward_waits() is the one rule). A player with no units here decides
# alone, for their own view.
func _is_fast_forward() -> bool:
	if not _is_forward_held or _session == null:
		return false
	return get_forward_waits().is_empty()


# Tells the other players this player's hold on the bound map. The relay sends nothing in solo.
func _send_fast_forward() -> void:
	var relay: Node = _net_relay()
	if relay == null or _session == null or _forward_kind == _NO_KIND:
		return
	relay.call(&"send_notice", _forward_kind, [_session.session_id, _is_forward_held])


# Whether fact is a key moment (game-vision.md, fast-forward): a player unit defeated, or an
# attack the Boss makes or takes (a unit Objectives.marked_ids() lists on a Defeat the Boss map).
# The one rule for both stops: the bound playback's pause_hook (a skip stops before it) and the
# held key (_on_bus_fact_played lets go once it plays). Every attack of a Boss exchange matches;
# the first stops either, so a re-press or a second skip mid-exchange stops at the next.
func _stops_fast_forward(fact: CombatFact) -> bool:
	if _session == null:
		return false
	match fact.kind:
		CombatFact.Kind.DEFEATED:
			return _session.state.side_of(fact.actor_id) == PLAYER
		CombatFact.Kind.ATTACK_MADE:
			if _session.setup.map.objective != CombatMapDefinition.Objective.DEFEAT_BOSS:
				return false
			var bosses: PackedStringArray = Objectives.marked_ids(_session)
			return bosses.has(fact.actor_id) or bosses.has(fact.target_id)
	return false


# Rebuilds the stage from the session once a command's playback has settled (see the state block).
func _after_playback() -> void:
	_is_waiting = false
	var acted_id: String = _sent_unit_id
	_sent_unit_id = ""
	var resume_unit_id: String = _resume_unit_id
	var resume_cursor: Vector2i = _resume_cursor
	_resume_unit_id = ""
	_resume_cursor = CombatFact.NO_TILE
	_rebuild()
	if resume_cursor != CombatFact.NO_TILE and _stage == Stage.IDLE:
		_resume_after_bar(resume_unit_id, resume_cursor)
		return
	# ASSUMPTION: after a rejection the flow starts over at IDLE, not at the stage it was sent from.
	if not _rejection.is_empty():
		return
	if (
			_stage == Stage.IDLE
			and not acted_id.is_empty()
			and TurnInputModel.is_second_move(_session, acted_id)
			and TurnInputModel.can_act(_session, acted_id)
	):
		_select(acted_id)


# After a rune from the bar, or a discard, resolved: back to MOVE with unit_id selected while it
# is still on the map and can act (Recall may have moved it, so MOVE starts from its tile), else
# IDLE; the cursor on the tile it was on. A rejection, too, keeps the cursor and comes back to
# IDLE, as any rejected command does.
func _resume_after_bar(unit_id: String, cursor: Vector2i) -> void:
	if (
			_rejection.is_empty()
			and not unit_id.is_empty()
			and _session.state.has_unit(unit_id)
			and TurnInputModel.can_act(_session, unit_id)
	):
		_select(unit_id)
	move_cursor(cursor)


# The stage the session allows with nothing selected, with every panel and selection dropped and a
# staged walk its command didn't play (a rejection) snapped back.
func _rebuild() -> void:
	view.unstage_walk()
	panel_host.flush()
	_history.clear()
	_clear_selection()
	var stage: Stage = _base_stage()
	var kept: PackedStringArray = []
	for enemy_id: String in _shown_enemies:
		if _session != null and _session.state.has_unit(enemy_id):
			kept.append(enemy_id)
	_shown_enemies = kept
	_set_stage(stage)
	if _session != null:
		move_cursor(_cursor)
	_redraw()
	_refresh_danger_zone()
	_show_intents()


# The stage the session allows with nothing selected: SWAP in the seat's swap window, IDLE in its
# player phase, else INACTIVE.
func _base_stage() -> Stage:
	if _session == null or _session.is_finished:
		return Stage.INACTIVE
	if TurnInputModel.is_swapping(_session, _seat):
		return Stage.SWAP
	if CommandValidator.player_phase_reason(_session, _seat).is_empty():
		return Stage.IDLE
	return Stage.INACTIVE


# The selected frame on the selected unit's tile, or on the picked one once its token stands
# there; hidden with nothing selected.
func _draw_selected_frame() -> void:
	var cursor: TileCursor = view.get_cursor()
	if cursor == null:
		return
	if _unit_id.is_empty() or not _session.state.has_unit(_unit_id) or _stage == Stage.SWAP_PICKED:
		cursor.hide_selected()
		return
	var tile: Vector2i = _session.state.unit(_unit_id).tile
	if _end_tile != CombatFact.NO_TILE and _stage != Stage.MOVE and _stage != Stage.WALK:
		tile = _end_tile
	cursor.show_selected(view.tile_to_position(tile))


# Draws the overlays, path and cursor colour for the stage and the selection.
func _redraw() -> void:
	if view == null or _session == null:
		return
	var move: TileOverlay = view.get_move_overlay()
	var attack: TileOverlay = view.get_attack_overlay()
	var support: TileOverlay = view.get_support_overlay()
	move.clear()
	attack.clear()
	support.clear()
	# A detail opened over a picked swap unit keeps its partners' tiles drawn, with no path.
	var is_over_swap_pick: bool = (
			_stage == Stage.DETAIL and not _history.is_empty()
			and _history.back() == Stage.SWAP_PICKED
	)
	match _stage:
		Stage.SWAP_PICKED, Stage.DETAIL when _stage == Stage.SWAP_PICKED or is_over_swap_pick:
			var partners: Array[Vector2i] = []
			partners.assign(_targets_by_tile.keys())
			move.show_tiles(partners)
		Stage.MOVE:
			move.show_tiles(_move_tiles)
			attack.show_tiles(_attack_tiles)
			support.show_tiles(_support_tiles)
		Stage.TARGET, Stage.PAIR_TARGET, Stage.CONFIRM:
			var tiles: Array[Vector2i] = []
			for option: TurnInputModel.TargetOption in _targets.targets():
				tiles.append(option.tile)
			if _rune != null:
				_draw_rune_tiles(tiles)
			elif TurnInputModel.is_support_action(_action.kind):
				support.show_tiles(tiles)
			else:
				attack.show_tiles(_with_preview_tiles(tiles))
		Stage.END_CONFIRM, Stage.DETAIL, Stage.RUNE_SLOTS, Stage.DISCARD_CONFIRM, Stage.EVENT_LOG, \
				Stage.HEIRLOOM_BAR:
			if not _unit_id.is_empty():
				move.show_tiles(_move_tiles)
				attack.show_tiles(_attack_tiles)
				support.show_tiles(_support_tiles)
	if (
			_stage in [Stage.MOVE, Stage.END_CONFIRM, Stage.DETAIL] and not _unit_id.is_empty()
			and not is_over_swap_pick
	):
		_path = TurnInputModel.path_to(_session, _unit_id, _cursor)
	_draw_path()
	_draw_target_marks()
	_draw_enemy_ranges()
	_draw_selected_frame()
	_draw_forecast_preview()
	# Again here, as a stage's panel is kept only after _set_stage() runs (see get_hint_context()).
	live_actions_changed.emit()


# A rune's tiles, on its overlay (RuneOption.is_support purple, Recall the move colour, else red):
# its targets' tiles, Recall's first unit's, and the tiles its preview acts on (Spark's chain).
func _draw_rune_tiles(target_tiles: Array[Vector2i]) -> void:
	var overlay: TileOverlay = view.get_attack_overlay()
	if _rune.target_kind == ContentIds.RUNE_PAIR:
		overlay = view.get_move_overlay()
	elif _rune.is_support:
		overlay = view.get_support_overlay()
	var tiles: Array[Vector2i] = []
	tiles.assign(target_tiles)
	if _first_targets != null and _first_targets.current() != null:
		tiles.append(_first_targets.current().tile)
	overlay.show_tiles(_with_preview_tiles(tiles))


# target_tiles with the tiles the shown preview acts on (a keg's chain of blasts), each once, in
# row-major order: the confirm's preview in CONFIRM, the current target's in TARGET, none in
# PAIR_TARGET.
func _with_preview_tiles(target_tiles: Array[Vector2i]) -> Array[Vector2i]:
	var shown: Dictionary[Vector2i, bool] = {}
	for tile: Vector2i in target_tiles:
		shown[tile] = true
	var preview: ForecastViewModel = _target_preview
	if _stage == Stage.CONFIRM and is_instance_valid(_forecast_panel):
		preview = _forecast_panel.get_model()
	if preview != null and _stage != Stage.PAIR_TARGET:
		for tile: Vector2i in preview.tiles:
			shown[tile] = true
	var tiles: Array[Vector2i] = []
	tiles.assign(shown.keys())
	tiles.sort_custom(MapLayout.is_before)
	return tiles


# Whether the chosen action is Demolish and its current target a standing powder keg.
func _is_demolishing_keg() -> bool:
	if _action == null or _action.kind != TurnInputModel.ActionKind.DEMOLISH or _targets == null:
		return false
	var target: TurnInputModel.TargetOption = _targets.current()
	if target == null:
		return false
	var placed: MapState.ObjectState = _session.state.map.object(target.target_id)
	return placed != null and placed.kind == MapLayout.ObjectKind.POWDER_KEG


func _draw_path() -> void:
	var points: PackedVector2Array = []
	for tile: Vector2i in _path:
		points.append(view.tile_to_position(tile))
	view.get_path_preview().show_path(_path, points)


# The toggled enemies' ranges, red where one could attack and purple where one could only
# support, and the range-tracked icon on their tokens.
func _draw_enemy_ranges() -> void:
	var covered: Dictionary[Vector2i, bool] = {}
	var supported: Dictionary[Vector2i, bool] = {}
	for enemy_id: String in _shown_enemies:
		for tile: Vector2i in TurnInputModel.enemy_range_tiles(_session, enemy_id):
			covered[tile] = true
		for tile: Vector2i in TurnInputModel.enemy_support_tiles(_session, enemy_id):
			supported[tile] = true
	for tile: Vector2i in covered:
		supported.erase(tile)
	var tiles: Array[Vector2i] = []
	tiles.assign(covered.keys())
	tiles.sort_custom(MapLayout.is_before)
	view.get_enemy_range_overlay().show_tiles(tiles)
	var support_tiles: Array[Vector2i] = []
	support_tiles.assign(supported.keys())
	support_tiles.sort_custom(MapLayout.is_before)
	view.get_enemy_support_overlay().show_tiles(support_tiles)
	view.show_range_tracked(_shown_enemies)


# The HP and Stance the forecast panel's action would change, flashed on the board while it is
# open in CONFIRM; nothing otherwise (questions 29 (3) and 34 (1)).
func _draw_forecast_preview() -> void:
	if not is_instance_valid(view):
		return
	var model: ForecastViewModel = null
	if _stage == Stage.CONFIRM and is_instance_valid(_forecast_panel):
		model = _forecast_panel.get_model()
	view.show_forecast_preview(model)


func _show_widgets(is_shown: bool) -> void:
	if turn_bar != null:
		turn_bar.visible = is_shown
	if swap_window != null:
		swap_window.visible = false
	if panel_host != null:
		panel_host.visible = is_shown
	if rune_bar != null:
		rune_bar.visible = is_shown
		if not is_shown:
			rune_bar.set_navigable(false)
	if view != null and view.get_cursor() != null and not is_shown:
		view.get_cursor().visible = false


# The status line, End Turn's state, the swap window with its hint, and the rune bar.
func _refresh_widgets() -> void:
	if _session == null:
		return
	if rune_bar != null:
		rune_bar.set_navigable(_stage == Stage.RUNE_SLOTS)
		rune_bar.show_runes(get_held_runes(), rune_bar_reason())
	if is_instance_valid(event_log):
		# Every stage that opens a panel pushes it before its stage is set, so depth is current.
		event_log.set_covered(panel_host.depth() > 0)
		event_log.set_navigable(_stage == Stage.EVENT_LOG)
	if is_instance_valid(heirloom_bar):
		heirloom_bar.set_navigable(_stage == Stage.HEIRLOOM_BAR)
	var is_swapping: bool = TurnInputModel.is_swapping(_session, _seat)
	if swap_window != null:
		# A unit's detail over the swap hides the window.
		# ASSUMPTION: hidden rather than shown inert; no design doc places it under a panel.
		swap_window.visible = (
				is_swapping and not _session.is_finished and _stage != Stage.DETAIL
		)
		# ASSUMPTION: the visitor's hints' wording; no design doc words them.
		if _stage == Stage.SWAP_PICKED and not _session.seats.has(_seat):
			swap_window.show_hint("Pick a free tile to move to.")
		elif _stage == Stage.SWAP_PICKED:
			swap_window.show_hint("Pick the unit to trade tiles with.")
		elif not _session.seats.has(_seat):
			swap_window.show_hint("Your unit visits here: move it to a free tile, then Start.")
		else:
			swap_window.show_hint("Pick two of your units to trade tiles, then Start.")
	if turn_bar == null:
		return
	# In the swap the button is Start, live while the seat can start.
	var is_start: bool = _stage == Stage.SWAP or _stage == Stage.SWAP_PICKED
	turn_bar.set_is_start(is_start)
	if is_start:
		turn_bar.set_can_end_turn(
				not _is_waiting and TurnInputModel.start_command(_session, _seat) != null
		)
	else:
		turn_bar.set_can_end_turn(
				(_stage == Stage.IDLE or _stage == Stage.MOVE)
				and not _is_waiting
				and TurnInputModel.end_turn_command(_session, _seat) != null
		)
	turn_bar.show_units_left(units_left_to_act())
	turn_bar.show_status(_status_text())
	turn_bar.show_darkness(_is_played_darkness)


# The turn bar's status: the opening swap, the battle's end, the phase playing, else state's phase.
# Before turn 1 a map is in its opening swap whether or not this seat swaps there: a teammate's
# map in its window, or a seat that has started while others haven't, has no phase to name.
func _status_text() -> String:
	# "Opening swap" on any map before turn 1, a teammate's included, as the turn panel reads
	# "Preparing" there.
	if _session.state.turn < 1 and not _session.is_finished:
		return "Opening swap"
	if _session.is_finished:
		return "Won" if _session.is_won else "Lost"
	if not _played_status.is_empty():
		return _played_status
	return _phase_status(_session.state.turn, _side_name(_session.state.phase_side))


# The turn bar's status for turn's phase called phase_name ("player", "enemy", "darkness").
func _phase_status(turn: int, phase_name: String) -> String:
	return "Turn %d · %s phase" % [turn, phase_name]


func _side_name(side: CombatFact.CombatSide) -> String:
	return (CombatFact.CombatSide.find_key(side) as String).to_lower()


func _is_on_map(tile: Vector2i) -> bool:
	return _session.state.grid.step(tile, Vector2i.ZERO) != CombatFact.NO_TILE


func _on_action_menu_confirmed(result: Variant) -> void:
	var option: TurnInputModel.ActionOption = result
	if not option.has_targets():
		# ASSUMPTION: an action with no target (Wait, Swap) is sent when picked, as Godot_FE's
		# Wait is; the confirm stage is for targeted actions, where UI3's forecast goes.
		_send(option.command)
		return
	_action = option
	if option.kind == TurnInputModel.ActionKind.ITEM:
		_open_pouch()
		if _stage != Stage.POUCH:
			_action = null
		return
	if option.kind == TurnInputModel.ActionKind.RUNE:
		var menu: BattlePanel = _open_panel(Stage.RUNE, rune_menu_scene, option.runes)
		if menu == null:
			_action = null
			return
		menu.confirmed.connect(_on_rune_menu_confirmed)
		menu.cancelled.connect(_on_panel_cancelled)
		_redraw()
		return
	var list: TargetList = TargetList.build(option)
	# An attack with one target has nothing to pick: its forecast opens at once.
	if option.kind == TurnInputModel.ActionKind.ATTACK and list.targets().size() == 1:
		_targets = list
		_picker = null
		move_cursor(list.current().tile)
		_open_confirm()
		if _stage != Stage.CONFIRM:
			_action = null
			_targets = null
			move_cursor(_end_tile)
		return
	var empty: Array[TurnInputModel.TargetOption] = []
	if not _open_picker(Stage.TARGET, option.label, list, empty):
		_action = null
		_targets = null
		return
	_redraw()
	_show_current_target()


# A rune picked in the unit menu's rune menu, already narrowed to the unit
# (TurnInputModel.runes_for_unit): a unit rune's confirm opens on it (CONFIRM), Recall's partners
# for it (PAIR_TARGET), with no picker.
# The menu pointed at another wedge: whether accept chooses anything may have changed.
func _on_action_menu_highlighted(_result: Variant) -> void:
	live_actions_changed.emit()


# The Pouch panel's action: Swap sends the swap; Use opens the target pick on its takers.
func _on_pouch_confirmed(result: Variant) -> void:
	var pouch: PouchViewModel = result as PouchViewModel
	if _stage != Stage.POUCH or pouch == null:
		return
	if pouch.kind == PouchViewModel.Kind.SWAP and pouch.swap_option != null:
		_send(pouch.swap_option.command)
		return
	if pouch.use_option == null:
		return
	var previous: TurnInputModel.ActionOption = _action
	_action = pouch.use_option
	var request: ItemTargetPicker.ItemRequest = ItemTargetPicker.ItemRequest.new()
	request.pouch = pouch
	if not _open_item_picker(request):
		_action = previous
		_targets = null
		return
	_redraw()
	_show_current_target()


# Opens the item target pick (TARGET) on the Pouch item's takers, on item_target_picker_scene, or
# the plain picker without it. Returns whether it opened.
func _open_item_picker(request: ItemTargetPicker.ItemRequest) -> bool:
	var list: TargetList = TargetList.build(_action)
	request.title = _pouch.item_name if _pouch != null else _action.label
	request.targets = list.targets()
	_targets = list
	var scene: PackedScene = item_target_picker_scene
	if scene == null:
		scene = target_picker_scene
	var picker: BattlePanel = _open_panel(Stage.TARGET, scene, request)
	if picker == null:
		return false
	_picker = picker as TargetPicker
	picker.confirmed.connect(_on_target_picker_confirmed)
	picker.highlighted.connect(_on_target_picker_highlighted)
	picker.cancelled.connect(_on_panel_cancelled)
	return true


func _on_rune_menu_confirmed(result: Variant) -> void:
	var rune: TurnInputModel.RuneOption = result
	if _stage != Stage.RUNE or rune == null or rune.targets.is_empty():
		return
	_rune = rune
	_targets = TargetList.new(rune.targets)
	_picker = null
	if rune.target_kind == ContentIds.RUNE_PAIR:
		_open_partners()
	else:
		_open_confirm()
	if _stage == Stage.RUNE:
		_drop_rune_targeting()


# Clears a rune's targeting: its rune, targets, Recall's first pick and Spark's preview.
func _drop_rune_targeting() -> void:
	_rune = null
	_targets = null
	_picker = null
	_first_targets = null
	_first_picker = null
	_target_preview = null


func _on_target_picker_confirmed(result: Variant) -> void:
	var option: TurnInputModel.TargetOption = result
	if _targets != null:
		_pick_target(_targets.targets().find(option))


func _on_target_picker_highlighted(result: Variant) -> void:
	var option: TurnInputModel.TargetOption = result
	if not _is_targeting(_stage) or _targets == null:
		return
	if _targets.select(_targets.targets().find(option)):
		_show_current_target()
	else:
		move_cursor(option.tile)


func _on_confirm_dialog_confirmed(_result: Variant) -> void:
	var command: Command = get_confirm_command()
	if command != null:
		_send(command)


func _on_forecast_panel_weapon_cycle_requested() -> void:
	cycle_weapon()


# Details and forecast_details change the hint context (FORECAST, FORECAST_DETAILS).
func _on_forecast_panel_breakdown_toggled(_is_open: bool) -> void:
	live_actions_changed.emit()


# In the breakdown, accept and left and right act only from some focused controls (_can_act_now).
func _on_viewport_gui_focus_changed(_control: Control) -> void:
	if _is_forecast_open() and _forecast_panel.is_breakdown_showing():
		live_actions_changed.emit()


func _on_discard_dialog_confirmed(_result: Variant) -> void:
	if _stage == Stage.DISCARD_CONFIRM and _discard != null:
		_send(_discard)


func _on_rune_bar_rune_pressed(rune_id: String) -> void:
	pick_rune(rune_id)


func _on_rune_bar_discard_pressed(rune_id: String) -> void:
	request_discard(rune_id)


func _on_end_turn_dialog_confirmed(_result: Variant) -> void:
	if _stage != Stage.END_CONFIRM:
		return
	var command: EndTurnCommand = TurnInputModel.end_turn_command(_session, _seat)
	if command != null:
		_send(command)


func _on_panel_cancelled() -> void:
	step_back()


# The detail's body grew or shrank past the panel: whether up and down scroll it may have changed.
func _on_detail_panel_scroll_range_changed() -> void:
	live_actions_changed.emit()


# The host settled the command this client's mirror sent from this map: its batches have
# arrived, so the stage rebuilds once their playback settles; a refusal shows as a rejection.
func _on_campaign_service_combat_settled(session_id: int, reason: String) -> void:
	if not _is_awaiting_settle or _session == null or session_id != _session.session_id:
		return
	_is_awaiting_settle = false
	if not reason.is_empty():
		_on_session_command_rejected(_seat, CombatSession.NO_ARRIVAL, reason)
	if _is_waiting and view.is_settled():
		_after_playback()


func _on_session_command_rejected(seat: int, _arrival: int, reason: String) -> void:
	if seat != _seat:
		return
	_rejection = reason
	if message != null:
		message.show_message("Can't do that: %s" % [reason])


# Playback this controller didn't start (a command from elsewhere) can change what the seat may do:
# with no flow under way the stage follows the session; a flow under way is left to its command,
# which the session checks when it is sent.
func _on_view_settled() -> void:
	_played_status = ""
	_is_played_darkness = false
	if _is_waiting and not _is_awaiting_settle:
		_after_playback()
		return
	if _stage in [Stage.INACTIVE, Stage.SWAP, Stage.IDLE] and _base_stage() != _stage:
		_rebuild()
		return
	_refresh_widgets()
	_refresh_danger_zone()
	_show_intents()


# The turn bar follows the phases as they play, so the enemy and darkness phases show on it.
func _on_flow_phase_started(fact: CombatFact) -> void:
	_is_played_darkness = false
	_show_played_status(_phase_status(fact.amount, _side_name(fact.side)))
	_follow_playback_mode(fact.side == CombatFact.CombatSide.ENEMY)


# The darkness phase's status also takes the bar's darkness chip, until the next phase or settle.
func _on_view_darkness_phase_started(turn: int) -> void:
	_is_played_darkness = true
	_show_played_status(_phase_status(turn, "darkness"))
	_follow_playback_mode(true)


# Playback mode (SettingsData.playback_mode, read as each phase starts): an enemy or darkness
# phase (is_theirs) plays as if fast forward were held (Fast, which in co-op counts as this
# seat's hold) or is skipped to its result as the skip key does (Skip); a key moment stops either,
# as it stops the key. The player's phase lets Fast's hold go.
func _follow_playback_mode(is_theirs: bool) -> void:
	# ASSUMPTION: (P24 304) Fast and Skip reuse the hold and the skip, key-moment stops included.
	if not is_theirs:
		if _is_forward_auto:
			_is_forward_auto = false
			_hold_fast_forward(_is_forward_down)
		return
	match _playback_mode():
		SettingsData.PlaybackMode.FAST:
			if not _is_forward_held:
				_is_forward_auto = true
				_hold_fast_forward(true)
		SettingsData.PlaybackMode.SKIP:
			if is_instance_valid(view):
				view.skip_playback()


# The playback mode of the settings in effect; Normal with no save service (a --script run).
func _playback_mode() -> SettingsData.PlaybackMode:
	var service: Node = get_node_or_null(^"/root/SaveService") if is_inside_tree() else null
	if service == null:
		return SettingsData.PlaybackMode.NORMAL
	var settings: SettingsData = service.get(&"settings")
	if settings == null:
		return SettingsData.PlaybackMode.NORMAL
	return settings.playback_mode


func _show_played_status(status: String) -> void:
	_played_status = status
	if turn_bar != null and _session != null:
		turn_bar.show_status(_status_text())
		turn_bar.show_darkness(_is_played_darkness)


# WALK's walk arrived: the action menu opens with MOVE, not WALK, as the stage Cancel returns to.
# A menu that fails to open leaves MOVE, the token snapped back.
func _on_view_staged_walk_finished(unit_id: String) -> void:
	if _stage != Stage.WALK or unit_id != _unit_id:
		return
	var options: Array[TurnInputModel.ActionOption] = _walk_options.duplicate()
	_walk_options.clear()
	var previous: Stage = _history.pop_back()
	_set_stage(previous)
	# A second move has no menu: it is sent once the token arrives (CActionMenu6After).
	if TurnInputModel.is_second_move(_session, _unit_id) and not options.is_empty():
		_send(options[0].command)
		return
	_open_action_menu(options)
	if _stage != Stage.ACTION:
		view.unstage_walk()
		_end_tile = CombatFact.NO_TILE
		_redraw()


# New intents reach the display only once the board has settled (see _show_intents()).
func _on_session_intents_changed(_intents: Intents) -> void:
	_show_intents()


func _on_turn_bar_end_turn_pressed() -> void:
	request_end_turn()


# A held d-pad direction or stick push stepped, or repeated: moves the cursor as an arrow key
# would, while input is taken.
func _on_pad_repeat_stepped(direction: Vector2i) -> void:
	if not is_accepting_input():
		return
	if _stage == Stage.EVENT_LOG:
		if direction.x == 0 and is_instance_valid(event_log):
			event_log.scroll_lines(direction.y)
		return
	_step_cursor(direction)


# Whether the log can scroll, or whether it shows, changed: its actions' hints follow.
func _on_event_log_scroll_range_changed() -> void:
	live_actions_changed.emit()


# While this player holds fast-forward, solo and co-op: a key moment lets the hold go, so it
# plays at normal speed until the key is pressed again; in co-op any other fact may change who
# has units here.
func _on_bus_fact_played(fact: CombatFact) -> void:
	if not _is_forward_held:
		return
	if _stops_fast_forward(fact):
		_is_forward_auto = false
		_hold_fast_forward(false)
	else:
		_apply_fast_forward()


# Another player's fast-forward hold changed; the relay checked the data's shape.
func _on_net_relay_notice_received(seat: int, kind: int, data: Array) -> void:
	if kind == _NO_KIND or kind != _forward_kind:
		return
	var is_held: bool = data[1]
	if is_held:
		_forward_holds[seat] = data[0] as int
	else:
		_forward_holds.erase(seat)
	_apply_fast_forward()


# A dropped seat holds nothing until it is back and presses again.
func _on_net_relay_seat_dropped(seat: int) -> void:
	if _forward_holds.erase(seat):
		_apply_fast_forward()


# The value of relay's NoticeKind named kind_name, from its script's constants, so this file
# names no autoload; _NO_KIND when it has none.
static func _relay_notice_kind(relay: Node, kind_name: StringName) -> int:
	var script: Script = relay.get_script() as Script
	if script == null:
		return _NO_KIND
	var kinds: Dictionary = script.get_script_constant_map().get(&"NoticeKind", {})
	# By text, since an enum's keys may be Strings or StringNames.
	for key: Variant in kinds:
		if str(key) == kind_name:
			return kinds[key]
	return _NO_KIND
