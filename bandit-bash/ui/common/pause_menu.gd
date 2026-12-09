# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     pause_menu.gd
# Author:
# Created:  October 14, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name PauseMenu
extends CanvasLayer
## The in-game menu, under the run's seed, by [enum Role]. [b]Solo[/b] pauses the tree: Resume,
## Options, Save & Quit. [b]Co-op[/b] never pauses, and the hint bar shows the menu's own set
## ([method get_hint_context]). The host's Save & Quit asks first and ends the match for everyone;
## a client has Leave Match (a drop it can rejoin) and Forfeit, which asks first and sends a
## [ForfeitCommand], the host's word doing the rest. A Steam invite in a solo run asks "Save &
## Quit and join?".[br]
## [b]Looks:[/b] out of battle a panel at the left over a dim layer, Options beside it, a question
## a dialog over it. In battle ([member board_key_scene] set) the battle theme: the buttons
## centred with a note each, moving left for Combat options or Options; Board Key in their place;
## a question 520 wide.[br]
## [b]Focus:[/b] while open something of its own always has focus; on close the control focused
## before it opened has it again.

# ============================================================
# INPUT MAP SETUP (ui_cancel built in, overridden in project.godot's [input] for its pad button):
#   "ui_cancel"  -> Escape; pad B [Circle]    (opens the menu; while open steps back one part, in
#                                              solo as in co-op: a question, the options or the
#                                              board key go back to the buttons, else it closes)
#   "open_menu"  -> no key; Menu [Options]    (a tap, acting on release: opens the menu; while
#                                              open closes it from the buttons or the board key,
#                                              and does nothing in a question. In the options and
#                                              Combat options the panel reads it first, in its
#                                              _input, and a tap presses its Apply. A release
#                                              whose press this menu
#                                              never saw does nothing, so the battle's held Menu,
#                                              which takes its release, never opens it)
#   "ui_up" / "ui_down" / "ui_left" /         (not read here: the GUI moves focus between the
#   "ui_right" / "ui_accept"                   buttons and presses the focused one, by key, d-pad,
#                                              stick or A [Cross])
# Solo reads ui_cancel and open_menu in _unhandled_input, the tree paused beneath; with the options
# or Combat options shown, their Back's ui_cancel shortcut takes it first, to the same end
# (close_options, close_combat_options). While the all-controls overlay shows over the menu it
# reads every key first (AllControls), and the menu leaves focus to it. Co-op
# reads both in _input while open, before the screen's own handlers (this node is last in each
# screen), and takes every other press and mouse motion in _unhandled_input, so the screen beneath
# acts on none; releases pass, so a key held before opening (fast_forward) lets go.
# On the battle screen, Esc is shared with turn input by stage (deliberate reuse of one key):
# BattleController reads ui_cancel in _input, before this _unhandled_input, and takes it while
# there is a stage to step back from (a unit selected, a menu, picker or dialog open, a swap
# pick): there Esc steps back one stage and this menu doesn't open. It opens from idle (nothing
# selected) or the opening swap window, and while turn input is off (playback running, no turn).
# Right-click steps back the same way but never opens this menu. A Menu tap opens it from every
# stage; Menu held to its length is the battle's (BattleController), which then takes the release.
# ============================================================

## Who the menu is for, which decides its buttons and whether it pauses.
enum Role {
	## No session: pauses the tree.
	SOLO = 0,
	## The host of a co-op session: the game goes on.
	HOST = 1,
	## A co-op client, in a session or reconnecting to its host: the game goes on.
	CLIENT = 2,
}

## The group every pause menu joins, so a [ControlHintBar] finds one open in co-op and shows its
## hints ([method get_hint_context]); the bar names the group itself, so keep the two equal.
const GROUP: StringName = &"pause_menu"

## The hint contexts while open in co-op, and the options' in solo too
## ([method get_hint_context]), each a key of [constant LIVE_ACTIONS]; [ControlHintBar] names what
## each action does in them.
const HINT_MENU: StringName = &"COOP_MENU"
const HINT_BOARD_KEY: StringName = &"COOP_BOARD_KEY"
const HINT_OPTIONS: StringName = &"COOP_OPTIONS"
const HINT_CONFIRM: StringName = &"COOP_CONFIRM"
const HINT_COMBAT_OPTIONS: StringName = &"COMBAT_OPTIONS"
const HINT_COMBAT_OPTIONS_KEYS: StringName = &"COMBAT_OPTIONS_KEYS"
const HINT_COMBAT_OPTIONS_LISTEN: StringName = &"COMBAT_OPTIONS_LISTEN"

## The actions live in each co-op hint context, in the order the hint bar shows them.
const LIVE_ACTIONS: Dictionary[StringName, Array] = {
	HINT_MENU: [&"ui_up", &"ui_down", &"ui_accept", &"ui_cancel", &"open_menu"],
	# Up and down listed for the board key's rule rows, labelled as the menu's.
	HINT_BOARD_KEY: [&"ui_up", &"ui_down", &"ui_accept", &"ui_cancel", &"open_menu"],
	HINT_OPTIONS: [
		&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"open_menu", &"ui_cancel",
	],
	HINT_CONFIRM: [&"ui_left", &"ui_right", &"ui_accept", &"ui_cancel"],
	HINT_COMBAT_OPTIONS: [
		&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"open_menu", &"ui_cancel",
	],
	HINT_COMBAT_OPTIONS_KEYS: [
		&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"open_menu", &"ui_cancel",
	],
	HINT_COMBAT_OPTIONS_LISTEN: [&"ui_cancel"],
}

# The title by role: solo pauses; in co-op the game goes on, so it isn't "Paused".
const _SOLO_TITLE: String = "Paused"
const _COOP_TITLE: String = "Menu"

const _FORFEITING_TEXT: String = "Forfeiting..."
const _FORFEIT_REFUSED_TEXT: String = "Couldn't forfeit: %s."

# The line under the seed, out of battle: the run's floor, or that there is no run. Drafts for the
# wording pass, as the boards word them.
const _WHERE_FORMAT: String = "Floor %d / %d · progress saves at each stop"
const _NO_RUN_TEXT: String = "No run in progress."

# The battle's look: its theme, the buttons' width, where they move with a panel beside them, the
# questions' width (MenuDialog.WIDE_WIDTH, the boards' dialogs) and the floor line.
const _BATTLE_THEME: Theme = preload("res://ui/theme/battle_theme.tres")
const _BATTLE_PANEL_WIDTH: float = 320.0
const _BATTLE_BESIDE_POSITION: Vector2 = Vector2(112.0, 90.0)
const _BATTLE_DIALOG_WIDTH: float = 520.0
const _BATTLE_WHERE_FORMAT: String = "Floor %d / %d"

## The board key Board Key opens ([BoardKey]); the battle screen sets it, which also keeps the
## battle's centred look (class doc).[br]
## [b]Unset:[/b] no Board Key button, and the out-of-battle look (every screen but the battle's).
@export var board_key_scene: PackedScene = null

## Combat options ([CombatOptions]), built beside the buttons for Combat options to open; the
## battle screen sets it.[br]
## [b]Unset:[/b] no Combat options button.
@export var combat_options_scene: PackedScene = null

## The all-controls overlay Controls opens; the battle screen sets it.[br]
## [b]Unset:[/b] no Controls button.
@export var all_controls: AllControls = null

# The role the menu last opened as; it holds until the next open.
var _role: Role = Role.SOLO

# The control that had focus when the menu opened, given it back on close; null for none.
var _focus_before: Control = null

# The key built from board_key_scene, in the panel beside the column; null with none.
var _board_key: BoardKey = null

# Combat options built from combat_options_scene, in CombatSide; null with none.
var _combat_options: CombatOptions = null

# Whether an open_menu press reached this menu and its release hasn't yet: only then is a release
# a tap. A hold the battle took (its release handled) leaves it set until the next press.
var _is_menu_down: bool = false

# A forfeit sent and not yet refused; its refusal comes on this session's command_rejected.
var _is_forfeiting: bool = false
var _followed_session: CampaignSession = null

# Whether the menu keeps the battle's centred look: set once in _ready() from board_key_scene.
var _is_battle_look: bool = false

@onready var _root: Control = %Root
@onready var _dim: ColorRect = %Dim
@onready var _panel: Control = %Panel
@onready var _column: Control = %Column
@onready var _title_label: Label = %Title
@onready var _board_key_button: Button = %BoardKeyButton
@onready var _divider: Control = %Divider
@onready var _status_label: Label = %Status
@onready var _note_label: Label = %Note
@onready var _seed_label: Label = %Seed
@onready var _where_label: Label = %Where
@onready var _side: Control = %Side
@onready var _dialog_dim: ColorRect = %DialogDim
@onready var _dialog: Control = %Dialog
@onready var _resume_button: Button = %ResumeButton
@onready var _options_button: Button = %OptionsButton
@onready var _combat_options_button: Button = %CombatOptionsButton
@onready var _controls_button: Button = %ControlsButton
@onready var _combat_side: Control = %CombatSide
@onready var _dialog_panel: Control = %DialogPanel
@onready var _save_quit_button: Button = %SaveQuitButton
@onready var _leave_button: Button = %LeaveButton
@onready var _forfeit_button: Button = %ForfeitButton
@onready var _options: OptionsPanel = %Options
@onready var _save_quit_confirm: MenuConfirm = %SaveQuitConfirm
@onready var _forfeit_confirm: MenuConfirm = %ForfeitConfirm
@onready var _invite_dialog: ConfirmationDialog = %InviteDialog


func _ready() -> void:
	add_to_group(GROUP)
	_root.visible = false
	_dim.color = UiTokens.with_alpha(UiTokens.BG, UiTokens.DIM_PAUSE_ALPHA)
	_dialog_dim.color = UiTokens.with_alpha(UiTokens.BG, UiTokens.DIM_PAUSE_ALPHA)
	if board_key_scene != null:
		_apply_battle_look()
	# Every part but the buttons starts hidden, so nothing reads the options or a question as open.
	_show_part(_column)
	_resume_button.pressed.connect(close)
	_options_button.pressed.connect(open_options)
	_save_quit_button.pressed.connect(_on_save_quit_button_pressed)
	_leave_button.pressed.connect(_on_leave_button_pressed)
	_forfeit_button.pressed.connect(_on_forfeit_button_pressed)
	_options.back_pressed.connect(close_options)
	_save_quit_confirm.confirmed.connect(_on_save_quit_confirm_confirmed)
	_save_quit_confirm.cancelled.connect(_on_confirm_cancelled.bind(_save_quit_button))
	_forfeit_confirm.confirmed.connect(_on_forfeit_confirm_confirmed)
	_forfeit_confirm.cancelled.connect(_on_confirm_cancelled.bind(_forfeit_button))
	_build_board_key()
	_build_combat_options()
	if all_controls != null:
		_controls_button.visible = true
		_controls_button.pressed.connect(all_controls.open)
	_invite_dialog.confirmed.connect(_on_invite_dialog_confirmed)
	_invite_dialog.canceled.connect(_on_invite_dialog_canceled)
	SceneRouter.invite_confirmation_requested.connect(
			_on_scene_router_invite_confirmation_requested
	)


func _exit_tree() -> void:
	# A scene change while open must not leave the next screen paused.
	if _root.visible:
		get_tree().paused = false
	_follow_rejections(null)


func _process(_delta: float) -> void:
	keep_focus()


func _input(event: InputEvent) -> void:
	if not _is_coop_open():
		return
	if event.is_action(&"open_menu") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_read_menu_tap(event)
		return
	if not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	step_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action(&"open_menu") and not event.is_echo() and not _is_coop_open():
		if _read_menu_tap(event):
			get_viewport().set_input_as_handled()
		return
	if _is_coop_open():
		if event.is_pressed() or event is InputEventMouseMotion:
			get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _root.visible:
		step_back()
	else:
		open()


## Shows the menu for this machine's [method role_now].
func open() -> void:
	open_as(role_now())


## Shows the menu as [param role]: its buttons, and in solo the tree paused. Tests and captures
## open a co-op role without a session. The control focused before it gets focus back when it
## closes ([method close]), so a pad user can carry on where they were.
func open_as(role: Role) -> void:
	if not _root.visible:
		var focused: Control = _root.get_viewport().gui_get_focus_owner()
		_focus_before = null if focused != null and _root.is_ancestor_of(focused) else focused
	_role = role
	var is_coop: bool = role != Role.SOLO
	var is_client: bool = role == Role.CLIENT
	_status_label.text = _FORFEITING_TEXT if _is_forfeiting else ""
	_title_label.text = _COOP_TITLE if is_coop else _SOLO_TITLE
	var has_run: bool = SaveService.campaign != null
	_save_quit_button.visible = has_run and not is_client
	_leave_button.visible = not _save_quit_button.visible
	_leave_button.text = "Leave Match" if is_client else "Quit to Menu"
	_forfeit_button.visible = is_client
	_forfeit_button.disabled = _is_forfeiting
	var run: CampaignData = SaveService.multiplayer_replica if is_client else SaveService.campaign
	_seed_label.visible = run != null
	if run != null:
		_seed_label.text = "Seed %s" % [RunSeed.format(run.run_seed)]
	if not _is_battle_look:
		_note_label.visible = is_coop
	_where_label.text = _where_text(run)
	_where_label.visible = not _where_label.text.is_empty()

	_show_part(_column)
	_root.visible = true
	if not is_coop:
		get_tree().paused = true
	_link_focus()
	_focus_first_button.call_deferred()


## Hides the menu and unpauses, giving focus back to the control that had it when it opened.
## Every part closes with it (an unapplied option is dropped), so it opens on its buttons next.
func close() -> void:
	if _options.visible:
		_options.discard()
	if all_controls != null and all_controls.is_open():
		all_controls.close()
	_show_part(_column)
	_root.visible = false
	get_tree().paused = false
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	_focus_before = null


## Goes back one part, as ui_cancel does: a question is declined, the options or the board key
## give way to the buttons, else the menu closes.
func step_back() -> void:
	if _save_quit_confirm.visible:
		_save_quit_confirm.cancel()
	elif _forfeit_confirm.visible:
		_forfeit_confirm.cancel()
	elif _options.visible:
		close_options()
	elif is_combat_options_open():
		close_combat_options()
	elif is_board_key_open():
		close_board_key()
	elif _root.visible:
		close()


## Whether the menu shows.
func is_open() -> bool:
	return _root.visible


## Whether the buttons are what the menu shows and reads: no options, question or board key open.
func is_on_buttons() -> bool:
	return (
			_root.visible and _column.visible and not _options.visible
			and not _save_quit_confirm.visible and not _forfeit_confirm.visible
			and not is_board_key_open() and not is_combat_options_open()
	)


## Whether the menu has the battle's look (class doc).
func is_battle_look() -> bool:
	return _is_battle_look


## The line under the seed out of battle: the run's floor, or no run; empty while it is hidden.
## For tests.
func get_where_text() -> String:
	return _where_label.text if _where_label.visible else ""


## Whether the co-op note, that the game keeps running, shows. For tests.
func is_note_shown() -> bool:
	return _note_label.visible


## The role the menu last opened as.
func get_role() -> Role:
	return _role


## While the menu is open and neither its invite question nor the all-controls overlay is, gives
## the part shown focus when nothing of the menu's has it: the first button, the board key's Back,
## the options' first slider, Combat options' first row or a question's cancel.
## [method Node._process] calls it each frame; tests call it to stand for one. Returns whether it
## moved focus.
func keep_focus() -> bool:
	if not _root.visible or _invite_dialog.visible:
		return false
	if all_controls != null and all_controls.is_open():
		return false
	var focused: Control = _root.get_viewport().gui_get_focus_owner()
	if focused != null and _root.is_ancestor_of(focused):
		return false
	if _save_quit_confirm.visible:
		_save_quit_confirm.focus_first()
	elif _forfeit_confirm.visible:
		_forfeit_confirm.focus_first()
	elif _options.visible:
		_options.focus_first()
	elif is_combat_options_open():
		_combat_options.focus_first()
	elif is_board_key_open():
		_board_key.focus_first()
	else:
		_first_button().grab_focus()
	return true


## Shows the board key in the buttons' place, focus on its Back; nothing without a key or while
## the menu is closed.
func open_board_key() -> void:
	if _board_key == null or not _root.visible:
		return
	_show_part(_board_key)
	_board_key.focus_first()


## Shows the buttons again in the board key's place, focus on Board Key.
func close_board_key() -> void:
	if not is_board_key_open():
		return
	_show_part(_column)
	_board_key_button.grab_focus()


## Whether the board key shows.
func is_board_key_open() -> bool:
	return _board_key != null and _board_key.visible and _root.visible


## The board key built from [member board_key_scene]; null with none.
func get_board_key() -> BoardKey:
	return _board_key


## Shows the options in the buttons' place, editing the settings in effect, focus on the first
## slider; nothing while the menu is closed.
func open_options() -> void:
	if not _root.visible:
		return
	_options.reload()
	_show_part(_options)
	_options.focus_first()


## Shows the buttons again in the options' place, an unapplied change dropped, focus on Options.
func close_options() -> void:
	if not _options.visible:
		return
	_options.discard()
	_show_part(_column)
	_options_button.grab_focus()


## Whether the options show.
func is_options_open() -> bool:
	return _options.visible and _root.visible


## Shows Combat options beside the buttons, editing the settings in effect, focus on its first
## row; nothing without them or while the menu is closed.
func open_combat_options() -> void:
	if _combat_options == null or not _root.visible:
		return
	_combat_options.reload()
	_show_part(_combat_options)
	_combat_options.focus_first()


## Hides Combat options, an unapplied change dropped, focus on Combat options.
func close_combat_options() -> void:
	if not is_combat_options_open():
		return
	_show_part(_column)
	_combat_options_button.grab_focus()


## Whether Combat options show.
func is_combat_options_open() -> bool:
	return _combat_options != null and _combat_options.visible and _root.visible


## Combat options built from [member combat_options_scene]; null with none.
func get_combat_options() -> CombatOptions:
	return _combat_options


## The options panel, for tests and captures.
func get_options_panel() -> OptionsPanel:
	return _options


## The host's Save & Quit question, for tests and captures.
func get_save_quit_confirm() -> MenuConfirm:
	return _save_quit_confirm


## The client's Forfeit question, for tests and captures.
func get_forfeit_confirm() -> MenuConfirm:
	return _forfeit_confirm


## The status line's text: a failed save, a forfeit on its way or refused; empty for none.
func get_status_text() -> String:
	return _status_label.text


## The seed line's text, for tests; empty while it is hidden.
func get_seed_text() -> String:
	return _seed_label.text if _seed_label.visible else ""


## The hint context while open, a key of [constant LIVE_ACTIONS], by the part shown: in co-op every
## part's, in solo only the options' ([constant HINT_OPTIONS]) and Combat options' (its tab's, a
## key's listen or its Reset question, [method CombatOptions.get_hint_context]), as the screen's
## PAUSED set names Esc Resume and has no volume step. Empty while closed, or in solo elsewhere,
## where the screen's own hints show (PAUSED with the tree paused).
func get_hint_context() -> StringName:
	if not _root.visible:
		return &""
	if is_combat_options_open():
		return _combat_options.get_hint_context()
	if _role == Role.SOLO:
		return HINT_OPTIONS if _options.visible else &""
	if _save_quit_confirm.visible or _forfeit_confirm.visible:
		return HINT_CONFIRM
	if _options.visible:
		return HINT_OPTIONS
	if is_board_key_open():
		return HINT_BOARD_KEY
	return HINT_MENU


## The actions live in [method get_hint_context], in the order the hint bar shows them; empty for
## none.
func get_live_actions() -> Array[StringName]:
	var live: Array[StringName] = []
	for action: StringName in LIVE_ACTIONS.get(get_hint_context(), []):
		live.append(action)
	return live


# Reads an open_menu press or release: a release after a press seen here is a tap, which opens
# the menu, or closes it from the buttons or the board key. Returns whether the tap acted.
func _read_menu_tap(event: InputEvent) -> bool:
	if event.is_action_pressed(&"open_menu"):
		_is_menu_down = true
		return false
	if not _is_menu_down:
		return false
	_is_menu_down = false
	if _invite_dialog.visible:
		return false
	if not _root.visible:
		open()
		return true
	if is_on_buttons() or is_board_key_open():
		close()
		return true
	return false


# Whether the menu is open over a co-op game, which goes on beneath it.
func _is_coop_open() -> bool:
	return _root.visible and _role != Role.SOLO


# Focuses the first button, deferred from open_as() so the button is laid out first; by then the
# menu may be closed again or its screen gone (change_scene_to_file takes the old scene out of the
# tree at once), and then it does nothing.
func _focus_first_button() -> void:
	if not is_inside_tree() or not is_on_buttons():
		return
	_first_button().grab_focus()


# The button focused when the menu opens: in solo Save & Quit when shown, else Resume; in co-op
# Resume, since the game goes on and getting back matters most.
# ASSUMPTION: co-op opens on Resume; no design doc says which button.
func _first_button() -> Button:
	if _role == Role.SOLO and _save_quit_button.visible:
		return _save_quit_button
	return _resume_button


# Links the visible buttons as one column, so up and down stop at its ends and never reach a
# widget under the menu; left and right stay put.
func _link_focus() -> void:
	var column: Array[Button] = []
	for button: Button in _buttons():
		if button.visible:
			column.append(button)
	for i: int in column.size():
		var button: Button = column[i]
		var above: Button = column[maxi(i - 1, 0)]
		var below: Button = column[mini(i + 1, column.size() - 1)]
		button.focus_neighbor_top = button.get_path_to(above)
		button.focus_neighbor_bottom = button.get_path_to(below)
		button.focus_neighbor_left = button.get_path_to(button)
		button.focus_neighbor_right = button.get_path_to(button)
		button.focus_previous = button.focus_neighbor_top
		button.focus_next = button.focus_neighbor_bottom


# Builds the key from board_key_scene into the panel, hidden, and shows Board Key for it.
func _build_board_key() -> void:
	if board_key_scene == null:
		return
	_board_key = board_key_scene.instantiate() as BoardKey
	if _board_key == null:
		push_error("PauseMenu: board_key_scene is no BoardKey - %s" % [
			board_key_scene.resource_path,
		])
		return
	_board_key.visible = false
	_panel.add_child(_board_key)
	_board_key.back_pressed.connect(close_board_key)
	_board_key_button.visible = true
	_board_key_button.pressed.connect(open_board_key)


# Builds Combat options from combat_options_scene into CombatSide, hidden, and shows its button.
func _build_combat_options() -> void:
	if combat_options_scene == null:
		return
	_combat_options = combat_options_scene.instantiate() as CombatOptions
	if _combat_options == null:
		push_error("PauseMenu: combat_options_scene is no CombatOptions - %s" % [
			combat_options_scene.resource_path,
		])
		return
	_combat_options.visible = false
	_combat_side.add_child(_combat_options)
	_combat_options.back_pressed.connect(close_combat_options)
	_combat_options_button.visible = true
	_combat_options_button.pressed.connect(open_combat_options)


# Every button, top to bottom, shown or not.
func _buttons() -> Array[Button]:
	return [
		_resume_button, _board_key_button, _combat_options_button, _controls_button,
		_options_button, _save_quit_button, _leave_button, _forfeit_button,
	]


# Shows the part the menu reads: the buttons' column, the board key, the options, Combat options
# or a question. The buttons stay in sight (but for the board key, shown in their place), the
# options beside them and a question over them, and take no focus or clicks meanwhile. The
# battle's look moves them left while a panel shows beside them.
func _show_part(shown: Control) -> void:
	var is_question: bool = shown == _save_quit_confirm or shown == _forfeit_confirm
	_options.visible = shown == _options
	_side.visible = _options.visible
	if _combat_options != null:
		_combat_options.visible = shown == _combat_options
	_combat_side.visible = _combat_options != null and _combat_options.visible
	if _board_key != null:
		_board_key.visible = shown == _board_key
	_column.visible = _board_key == null or not _board_key.visible
	_save_quit_confirm.visible = shown == _save_quit_confirm
	_forfeit_confirm.visible = shown == _forfeit_confirm
	_dialog.visible = is_question
	_dialog_dim.visible = is_question
	var is_buttons: bool = shown == _column
	_column.focus_behavior_recursive = (
			Control.FOCUS_BEHAVIOR_INHERITED if is_buttons else Control.FOCUS_BEHAVIOR_DISABLED
	)
	_column.mouse_behavior_recursive = (
			Control.MOUSE_BEHAVIOR_INHERITED if is_buttons else Control.MOUSE_BEHAVIOR_DISABLED
	)
	if _is_battle_look:
		_place_battle_panel(_side.visible or _combat_side.visible)


# The line under the seed for run, the campaign file the menu opened over: the session's floor
# (in battle the floor alone, as saving waits for the battle's checkpoints), else nothing; "No
# run in progress." with no run.
func _where_text(run: CampaignData) -> String:
	if run == null:
		return _NO_RUN_TEXT
	var session: CampaignSession = CampaignService.session
	if session == null or session.run == null or session.run.graph == null:
		return ""
	var where: String = _BATTLE_WHERE_FORMAT if _is_battle_look else _WHERE_FORMAT
	return where % [session.run.floor_number, session.run.graph.get_floor_count()]


# The battle's look (class doc): the battle theme on the buttons, Combat options and the questions
# (the audio options keep the menus' theme); no dim, so the board stays in sight; the status under
# the title; a note beside each button; the options' battle rows left to Combat options.
func _apply_battle_look() -> void:
	_is_battle_look = true
	_dim.visible = false
	for part: Control in [_panel, _combat_side, _dialog]:
		part.theme = _BATTLE_THEME
	_panel.custom_minimum_size = Vector2(_BATTLE_PANEL_WIDTH, 0.0)
	# ASSUMPTION: (P24 306) the game's labels and title stay; the CPause board is unrevised.
	_title_label.theme_type_variation = &"OptionsTitle"
	for label: Label in [_status_label, _seed_label, _where_label]:
		label.custom_minimum_size = Vector2.ZERO
		label.theme_type_variation = &"CombatSmall"
	_column.move_child(_status_label, 1)
	_note_label.visible = false
	for button: Button in _buttons():
		button.theme_type_variation = &"MenuItemButton"
		var item: PauseMenuItem = button as PauseMenuItem
		if item != null:
			item.is_note_shown = true
	_options.is_battle_section_shown = false
	_dialog_panel.theme_type_variation = &"PauseDialogPanel"
	_dialog_panel.custom_minimum_size = Vector2(_BATTLE_DIALOG_WIDTH, 0.0)
	var padding: float = _dialog_panel.get_theme_stylebox(&"panel").get_minimum_size().x
	for confirm: MenuConfirm in [_save_quit_confirm, _forfeit_confirm]:
		confirm.custom_minimum_size = Vector2(_BATTLE_DIALOG_WIDTH - padding, 0.0)
	_place_battle_panel(false)


# Centres the buttons' panel, or moves it to the left while a panel shows beside it.
func _place_battle_panel(is_beside: bool) -> void:
	_panel.reset_size()
	if is_beside:
		_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE)
		_panel.position = _BATTLE_BESIDE_POSITION
		_panel.grow_horizontal = Control.GROW_DIRECTION_END
		_panel.grow_vertical = Control.GROW_DIRECTION_END
		return
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH


# Follows session's rejections for a forfeit's refusal, letting go of the one followed before.
func _follow_rejections(session: CampaignSession) -> void:
	if _followed_session == session:
		return
	if is_instance_valid(_followed_session):
		_followed_session.command_rejected.disconnect(_on_session_command_rejected)
	_followed_session = session
	if session != null:
		session.command_rejected.connect(_on_session_command_rejected)


# Solo saves and leaves at once; the co-op host asks first, as it ends the match for everyone.
func _on_save_quit_button_pressed() -> void:
	if _role == Role.HOST:
		_status_label.text = ""
		_show_part(_save_quit_confirm)
		_save_quit_confirm.focus_first()
		return
	var err: Error = SaveService.save_checkpoint()
	if err != OK:
		_status_label.text = "Couldn't save (%s). The game was not closed." % [error_string(err)]
		return
	close()
	SceneRouter.goto_screen(SceneRouter.Screen.MAIN_MENU)


# The host saves, tells every client the match is over, then leaves; a failed save keeps the
# match going.
func _on_save_quit_confirm_confirmed() -> void:
	_show_part(_column)
	var err: Error = SaveService.save_checkpoint()
	if err != OK:
		_status_label.text = "Couldn't save (%s). The match goes on." % [error_string(err)]
		_save_quit_button.grab_focus()
		return
	NetRelay.end_match()
	close()
	SceneRouter.goto_screen(SceneRouter.Screen.MAIN_MENU)


# Leaving is a drop for a client (the host and teammates wait, and it can rejoin), and the main
# menu leaves the lobby.
func _on_leave_button_pressed() -> void:
	close()
	SceneRouter.goto_screen(SceneRouter.Screen.MAIN_MENU)


func _on_forfeit_button_pressed() -> void:
	_status_label.text = ""
	_show_part(_forfeit_confirm)
	_forfeit_confirm.focus_first()


# Sends the local seat's forfeit; the host's word does the rest (NetRelay.left_run), and a
# refusal comes back on the session's command_rejected.
func _on_forfeit_confirm_confirmed() -> void:
	_show_part(_column)
	var session: CampaignSession = CampaignService.session
	if session == null:
		_status_label.text = _FORFEIT_REFUSED_TEXT % ["no run"]
		_forfeit_button.grab_focus()
		return
	_follow_rejections(session)
	_is_forfeiting = true
	_forfeit_button.disabled = true
	_status_label.text = _FORFEITING_TEXT
	_resume_button.grab_focus()
	CampaignService.submit_command(ForfeitCommand.new(CampaignService.local_seat()))


func _on_confirm_cancelled(opener: Button) -> void:
	_show_part(_column)
	opener.grab_focus()


func _on_session_command_rejected(seat: int, _arrival: int, reason: String) -> void:
	if not _is_forfeiting or seat != CampaignService.local_seat():
		return
	_is_forfeiting = false
	_forfeit_button.disabled = false
	_status_label.text = _FORFEIT_REFUSED_TEXT % [reason]


func _on_scene_router_invite_confirmation_requested() -> void:
	open()
	_invite_dialog.popup_centered()


func _on_invite_dialog_confirmed() -> void:
	var err: Error = SaveService.save_checkpoint()
	if err != OK:
		SteamNetwork.take_pending_invite()
		_status_label.text = "Couldn't save (%s), so the invite was declined." % [error_string(err)]
		return
	close()
	SceneRouter.accept_pending_invite()


func _on_invite_dialog_canceled() -> void:
	SteamNetwork.take_pending_invite()


## This machine's role now: a client in a session, or reconnecting to its host, is
## [constant Role.CLIENT]; the host of a session [constant Role.HOST]; else
## [constant Role.SOLO].
static func role_now() -> Role:
	# ASSUMPTION: a client reconnecting to its host (no session meanwhile) is still a client, so
	# the menu never pauses its tree, which would stop SteamNetwork's reconnect clock.
	if SteamNetwork.is_reconnecting():
		return Role.CLIENT
	if not SteamNetwork.has_active_session():
		return Role.SOLO
	return Role.HOST if SteamNetwork.is_authoritative() else Role.CLIENT
