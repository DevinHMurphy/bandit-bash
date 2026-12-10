# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     control_hint_bar.gd
# Author:
# Created:  November 6, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name ControlHintBar
extends PanelContainer
## A screen's control hints: the keys of the actions live now, with what each does
## ("T End turn · R Danger · Q/E Target"), built from action names, not a per-screen enum.
##
## [b]Which actions:[/b] [method HintSource.get_live_actions] of [member controller], or a co-op
## [PauseMenu]'s while one is open, less any unbound in the family in use; this bar adds none.
## Neighbours that share a label show as one hint, their keys joined ("Q/E").[br]
## [b]Keys:[/b] read from the [InputMap] at each draw, for [member device]'s family: the first key
## on keyboard and mouse, the first joypad event on a pad, as [member glyphs]' glyph or as text; a
## stick push adds its direction's arrow ("RS ←"), so no two stick actions read alike.[br]
## [b]When it draws:[/b] it polls [method HintSource.get_hint_context] and
## [method KeyBindings.revision] once a frame, as the pause menu pauses the tree silently and a
## rebinding changes no context; at once on [signal HintSource.live_actions_changed] and
## [signal InputDeviceAdapter.family_changed] and on a resize. It runs while paused.[br]
## [b]Hold:[/b] while [method HintSource.get_hold_action] is held toward its hold, its hint's
## label fills with the key colour from the left as [method HintSource.get_hold_progress] rises.[br]
## [b]Layout:[/b] one line along a screen edge (the Position exports; the battle's runs under its
## whole frame, beside the [CoopBar] in co-op). A line wider than the bar narrows its gaps
## ([member compact_separator]), then leaves out hints in [member drop_order]'s order until it fits.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

# ============================================================
# INPUT MAP SETUP: none read. The bar takes no input (mouse_filter ignore) and only reads the
# bindings of the actions its controller lists, from the InputMap: on keyboard and mouse the first
# keyboard event of each, its physical key shown in the keyboard's own layout outside headless
# runs; on a pad the first joypad button or axis event of each, a stick axis with the arrow of the
# direction it is bound to (heirloom_bar_focus: RS left, "RS ←"; event_log_scroll_up / _down: RS
# up and down). The triggers (LT: skip_playback, ally_maps; RT: fast_forward, intent_info) draw no
# arrow.
# ============================================================

## The screen edge the bar runs along.
enum Edge {
	## Along the top of the screen.
	TOP = 0,
	## Along the bottom of the screen.
	BOTTOM = 1,
}

## Key names shortened for the bar, by [method OS.get_keycode_string]'s name. Only how a key is
## written: which key an action has always comes from the [InputMap].
const SHORT_KEY_NAMES: Dictionary[String, String] = {
	"Escape": "Esc",
	"PageUp": "PgUp",
	"PageDown": "PgDn",
	"Up": "↑",
	"Down": "↓",
	"Left": "←",
	"Right": "→",
}

## The key text of an action with no binding for the family in use.
const UNBOUND_KEY: String = "(unbound)"

# The arrow after a stick push's glyph or label, by JoyAxis and the sign it is pushed to: a stick
# shares one glyph and label for its four directions. Triggers (axes 4, 5) have none.
const _STICK_ARROWS: Dictionary[String, String] = {
	"0-": "←",
	"0+": "→",
	"1-": "↑",
	"1+": "↓",
	"2-": "←",
	"2+": "→",
	"3-": "↑",
	"3+": "↓",
}

# ASSUMPTION: the co-op menu's labels; no design doc words them. Close, not Resume: nothing paused.
## What each action does while the pause menu is open over a co-op game ([PauseMenu]'s hint
## contexts), and in its options and Combat options in solo too, by [code]CONTEXT/action[/code].
## The menu's set replaces the screen's hints and is never PAUSED's. A screen's own
## [member labels] entry wins.
const COOP_MENU_LABELS: Dictionary[String, String] = {
	"COOP_MENU/ui_up": "Choose",
	"COOP_MENU/ui_down": "Choose",
	"COOP_MENU/ui_accept": "Select",
	"COOP_MENU/ui_cancel": "Close",
	"COOP_MENU/open_menu": "Close",
	"COOP_BOARD_KEY/ui_up": "Choose",
	"COOP_BOARD_KEY/ui_down": "Choose",
	"COOP_BOARD_KEY/ui_accept": "Back",
	"COOP_BOARD_KEY/ui_cancel": "Back",
	"COOP_BOARD_KEY/open_menu": "Close",
	"COOP_OPTIONS/ui_up": "Move",
	"COOP_OPTIONS/ui_down": "Move",
	"COOP_OPTIONS/ui_left": "Volume",
	"COOP_OPTIONS/ui_right": "Volume",
	"COOP_OPTIONS/ui_accept": "Select",
	"COOP_OPTIONS/open_menu": "Apply",
	"COOP_OPTIONS/ui_cancel": "Back",
	"COOP_CONFIRM/ui_left": "Choose",
	"COOP_CONFIRM/ui_right": "Choose",
	"COOP_CONFIRM/ui_accept": "Select",
	"COOP_CONFIRM/ui_cancel": "Back",
	"COMBAT_OPTIONS/ui_up": "Move",
	"COMBAT_OPTIONS/ui_down": "Move",
	"COMBAT_OPTIONS/ui_left": "Move",
	"COMBAT_OPTIONS/ui_right": "Move",
	"COMBAT_OPTIONS/ui_accept": "Toggle",
	"COMBAT_OPTIONS/open_menu": "Apply",
	"COMBAT_OPTIONS/ui_cancel": "Back",
	# ASSUMPTION: (P24 548) Key mapping's hints: Rebind on a row, Cancel while it listens.
	"COMBAT_OPTIONS_KEYS/ui_up": "Move",
	"COMBAT_OPTIONS_KEYS/ui_down": "Move",
	"COMBAT_OPTIONS_KEYS/ui_left": "Move",
	"COMBAT_OPTIONS_KEYS/ui_right": "Move",
	"COMBAT_OPTIONS_KEYS/ui_accept": "Rebind",
	"COMBAT_OPTIONS_KEYS/open_menu": "Apply",
	"COMBAT_OPTIONS_KEYS/ui_cancel": "Back",
	"COMBAT_OPTIONS_LISTEN/ui_cancel": "Cancel",
}

# The group every pause menu joins (PauseMenu.GROUP); a name, so this bar needn't load PauseMenu.
const _PAUSE_MENU_GROUP: StringName = &"pause_menu"

## Whose live actions the bar shows: the battle's [BattleController], another screen's
## [ScreenHints].[br]
## [b]Unset:[/b] the bar stays hidden.
@export var controller: HintSource = null:
	set(value):
		_disconnect_controller()
		controller = value
		_connect_controller()

@export_group("Glyphs")

## Reports the device family in use, whose glyphs and labels the bar draws.[br]
## [b]Unset:[/b] the bar draws for keyboard and mouse.
@export var device: InputDeviceAdapter = null:
	set(value):
		_disconnect_device()
		device = value
		_connect_device()

## The glyph and label of each input per family
## ([code]assets/sprites/controls/control_glyphs.tres[/code]).[br]
## [b]Unset:[/b] keys show their names and pad inputs their table ids ([code]button:3[/code]).
@export var glyphs: ControlGlyphTable = null

# ASSUMPTION: no basis in Godot_FE (its ControlsUI drew its 256 px icons scaled by its layout);
# sized to sit inside the bar beside its 13 px text (the battle's 30 px bar leaves 22 for it).
## How tall a glyph is drawn in the bar; its width follows its own proportions.[br]
## [b]Units:[/b] pixels at the base size.
@export_range(8, 64, 1) var glyph_height: int = 20

@export_group("Position")

## The screen edge the bar runs along, at [member edge_margin] from it.
@export var edge: Edge = Edge.BOTTOM:
	set(value):
		edge = value
		_apply_position()

## The gap between the bar and [member edge].[br]
## [b]Units:[/b] pixels at the base size. [b]Default tuned for:[/b] the turn bar's 8 px.
@export_range(0.0, 200.0, 1.0) var edge_margin: float = 8.0:
	set(value):
		edge_margin = value
		_apply_position()

## The gap between the bar and the screen's left edge.[br]
## [b]Units:[/b] pixels at the base size.
@export_range(0.0, 2000.0, 1.0) var left_margin: float = 8.0:
	set(value):
		left_margin = value
		_apply_position()

## The gap between the bar and the screen's right edge. The battle sets 8, under its whole frame,
## and co-op widens it for the [CoopBar] ([member CoopBattle.hint_bar_right_margin]); screens
## out of battle set 8.[br]
## [b]Units:[/b] pixels at the base size. [b]0:[/b] the bar runs to the right edge.
@export_range(0.0, 2000.0, 1.0) var right_margin: float = 316.0:
	set(value):
		right_margin = value
		_apply_position()

## The bar's height. With [member edge_margin] it must stay within the strip a screen leaves along
## that edge, or it covers what is there: the battle sets 30, its frame's hint row, inside the
## 46 px [code]battle_hud.tscn[/code]'s map area leaves at the bottom.[br]
## [b]Units:[/b] pixels at the base size. [b]Default tuned for:[/b] screens out of battle.
@export_range(16.0, 200.0, 1.0) var height: float = 40.0:
	set(value):
		height = value
		_apply_position()

@export_group("Text")

## What stands between two hints.
@export var separator: String = "  ·  "

## What joins the keys of neighbouring actions that share a label ("Q/E").
@export var key_joiner: String = "/"

# ASSUMPTION: (P24 436) the letters read "A U W V I S D Act at once", no "·" before the label.
## The joiner for one label's keys in place of [member key_joiner], by label: the radial menu's
## letters read "A U W V I S D Act at once".[br]
## [b]Empty:[/b] every label's keys take [member key_joiner].
@export var label_key_joiners: Dictionary[String, String] = {"Act at once": " "}

## The actions a HUD panel shows the key of itself, left off the bar though live: Find, on the
## [ObjectivePanel]'s row. Their keys are still drawn for the panel ([method key_markup]).[br]
## [b]Empty:[/b] every live action shows on the bar.
@export var panel_actions: Array[StringName] = [&"find_objective"]

## What stands between two hints when the line is wider than the bar with [member separator].[br]
## [b]Same as [member separator]:[/b] the gaps never narrow.
@export var compact_separator: String = " · "

## The actions whose hints are left out, first to last, while the line, its gaps narrowed, is still
## wider than the bar. A hint goes only once all its actions may; one with an unlisted action
## always shows.[br]
## [b]Empty:[/b] nothing is left out, and a line too long is cut off at the bar's edge.
@export var drop_order: Array[StringName] = [
	&"toggle_save_debug",
	&"event_log_scroll_up",
	&"event_log_scroll_down",
	&"fast_forward",
	&"heirloom_bar_focus",
	&"event_log_focus",
	&"open_runes",
	&"toggle_danger_zone",
	&"intent_info",
	&"unit_detail",
]

# ASSUMPTION: no design doc words Debug, Move, Select, Back, Units, Choose, Confirm, Pick, Swap,
# Pick tile, Runes, Discard, Log, Scroll (the log's), Toggle, Heirlooms or co-op panels' Close.
# ASSUMPTION: (P24 427) the menu's Point, Choose and Peek and the Pouch stages' hints are drafts;
# Act at once, Wait or move here, Wait and Use on them are the boards'.
# ASSUMPTION: (P24 471) the forecast's Details and the breakdown's Forecast are drafts. DETAIL's
# Move, Explain and Prev / next unit are the HudHints board's.
## What each action does, by action name, or by [code]CONTEXT/action[/code] where a context
## ([method HintSource.get_hint_context]) gives it another meaning; the context's key wins.
## [b]Missing:[/b] the action's own name shows.
@export var labels: Dictionary[String, String] = {
	"ui_up": "Move",
	"ui_down": "Move",
	"ui_left": "Move",
	"ui_right": "Move",
	"ui_accept": "Select",
	"ui_cancel": "Back",
	"end_turn": "End turn",
	"toggle_danger_zone": "Danger",
	"cycle_weapon": "Weapon",
	"forecast_details": "Details",
	"fast_forward": "Fast",
	"skip_playback": "Skip",
	"toggle_save_debug": "Debug",
	"unit_detail": "Info",
	# ASSUMPTION: (P24 266) intent_info's hint reads "Intent"; TX2 words it.
	"intent_info": "Intent",
	"find_objective": "Find",
	"open_runes": "Runes",
	"event_log_focus": "Log",
	"heirloom_bar_focus": "Heirlooms",
	"open_menu": "Pause",
	"ally_maps": "Maps",
	"event_log_scroll_up": "Scroll",
	"event_log_scroll_down": "Scroll",
	"target_prev": "Target",
	"target_next": "Target",
	"SWAP/ui_accept": "Pick",
	"SWAP/end_turn": "Start",
	"SWAP/ui_cancel": "Pause",
	"SWAP/open_menu": "Hold: Start",
	"SWAP_PICKED/ui_accept": "Swap",
	"SWAP_PICKED/end_turn": "Start",
	"SWAP_PICKED/open_menu": "Hold: Start",
	"IDLE/target_prev": "Units",
	"IDLE/target_next": "Units",
	"IDLE/ui_cancel": "Pause",
	"IDLE/open_menu": "Hold: End turn",
	"MOVE/ui_accept": "Pick tile",
	"MOVE/open_menu": "Hold: End turn",
	"ACTION/ui_up": "Point",
	"ACTION/ui_down": "Point",
	"ACTION/ui_left": "Point",
	"ACTION/ui_right": "Point",
	"ACTION/ui_accept": "Choose",
	"ACTION/menu_attack": "Act at once",
	"ACTION/menu_use": "Act at once",
	"ACTION/menu_wait": "Act at once",
	"ACTION/menu_rune": "Act at once",
	"ACTION/menu_item": "Act at once",
	"ACTION/menu_shove": "Act at once",
	"ACTION/menu_demolish": "Act at once",
	"ACTION/fast_forward": "Peek",
	"MOVE_AFTER/ui_accept": "Wait or move here",
	"MOVE_AFTER/menu_wait": "Wait",
	"MOVE_AFTER/open_menu": "Hold: End turn",
	"POUCH_USE/ui_left": "Choose",
	"POUCH_USE/ui_right": "Choose",
	"POUCH_SWAP/ui_left": "Choose",
	"POUCH_SWAP/ui_right": "Choose",
	"POUCH_PASSIVE/ui_accept": "Back",
	"POUCH_TARGET/ui_up": "Choose",
	"POUCH_TARGET/ui_down": "Choose",
	"POUCH_TARGET/ui_accept": "Use on them",
	"RUNE/ui_up": "Choose",
	"RUNE/ui_down": "Choose",
	"TARGET/ui_up": "Choose",
	"TARGET/ui_down": "Choose",
	"PAIR_TARGET/ui_up": "Choose",
	"PAIR_TARGET/ui_down": "Choose",
	"FORECAST/ui_up": "Choose",
	"FORECAST/ui_down": "Choose",
	"FORECAST/ui_left": "Choose",
	"FORECAST/ui_right": "Choose",
	"FORECAST/ui_accept": "Confirm",
	"FORECAST_DETAILS/ui_up": "Choose",
	"FORECAST_DETAILS/ui_down": "Choose",
	"FORECAST_DETAILS/ui_left": "Choose",
	"FORECAST_DETAILS/ui_right": "Choose",
	"FORECAST_DETAILS/ui_accept": "Confirm",
	"FORECAST_DETAILS/forecast_details": "Forecast",
	"FORECAST_DETAILS/ui_cancel": "Forecast",
	"CONFIRM/ui_left": "Choose",
	"CONFIRM/ui_right": "Choose",
	"CONFIRM/ui_accept": "Confirm",
	"END_CONFIRM/ui_left": "Choose",
	"END_CONFIRM/ui_right": "Choose",
	"END_CONFIRM/ui_accept": "Confirm",
	"PLAYBACK/ui_accept": "Skip",
	"PLAYBACK/ui_cancel": "Pause",
	"INACTIVE/ui_cancel": "Pause",
	"WALK/ui_cancel": "Pause",
	"PAUSED/ui_up": "Choose",
	"PAUSED/ui_down": "Choose",
	"PAUSED/ui_cancel": "Resume",
	"PAUSED/open_menu": "Resume",
	"BOARD_KEY/ui_up": "Choose",
	"BOARD_KEY/ui_down": "Choose",
	"BOARD_KEY/ui_accept": "Back",
	"BOARD_KEY/ui_cancel": "Back",
	"BOARD_KEY/open_menu": "Resume",
	"DETAIL/ui_up": "Move",
	"DETAIL/ui_down": "Move",
	"DETAIL/ui_accept": "Explain",
	"DETAIL/ui_cancel": "Close",
	"DETAIL/unit_detail": "Close",
	"DETAIL/target_prev": "Prev / next unit",
	"DETAIL/target_next": "Prev / next unit",
	"RUNE_SLOTS/ui_left": "Choose",
	"RUNE_SLOTS/ui_right": "Choose",
	"RUNE_SLOTS/ui_up": "Discard",
	"RUNE_SLOTS/ui_down": "Discard",
	"RUNE_SLOTS/ui_accept": "Pick",
	"RUNE_SLOTS/ui_cancel": "Close",
	"RUNE_SLOTS/open_runes": "Close",
	"DISCARD_CONFIRM/ui_left": "Choose",
	"DISCARD_CONFIRM/ui_right": "Choose",
	"DISCARD_CONFIRM/ui_accept": "Confirm",
	"EVENT_LOG/ui_up": "Scroll",
	"EVENT_LOG/ui_down": "Scroll",
	"EVENT_LOG/ui_accept": "Toggle",
	"EVENT_LOG/ui_cancel": "Close",
	"EVENT_LOG/event_log_focus": "Close",
	"HEIRLOOM_BAR/ui_left": "Choose",
	"HEIRLOOM_BAR/ui_right": "Choose",
	"HEIRLOOM_BAR/ui_cancel": "Close",
	"HEIRLOOM_BAR/heirloom_bar_focus": "Close",
	"WAITING/ui_cancel": "Pause",
	"MAPS/ui_up": "Choose",
	"MAPS/ui_down": "Choose",
	"MAPS/ui_left": "Choose",
	"MAPS/ui_right": "Choose",
	"MAPS/ui_cancel": "Close",
	"SEND/ui_up": "Choose",
	"SEND/ui_down": "Choose",
	"SEND/ui_left": "Choose",
	"SEND/ui_right": "Choose",
	"SEND/ui_accept": "Pick",
	"SEND/ui_cancel": "Close",
	"SEND_CONFIRM/ui_left": "Choose",
	"SEND_CONFIRM/ui_right": "Choose",
	"SEND_CONFIRM/ui_accept": "Confirm",
}

@export_group("")

# The context and actions last drawn; _is_drawn is false until the first draw.
var _context: StringName = &""
var _actions: Array[StringName] = []
var _is_drawn: bool = false
# The held action and how many of its hint's label characters the fill covered when last drawn.
var _hold_action: StringName = &""
var _hold_filled: int = 0
# KeyBindings.revision() when last drawn: a rebinding redraws the keys.
var _bindings_seen: int = -1

@onready var _text: RichTextLabel = %Text


func _ready() -> void:
	_apply_position()
	visible = false
	resized.connect(_on_resized)


func _exit_tree() -> void:
	_disconnect_controller()
	_disconnect_device()


func _process(_delta: float) -> void:
	if not is_instance_valid(controller):
		if visible:
			visible = false
		return
	var context: StringName = _shown_context()
	if (
			not _is_drawn or context != _context or _hold_changed(context)
			or KeyBindings.revision() != _bindings_seen
	):
		_draw_hints(context)


## Redraws now, reading the keys again: after a rebinding, or in tests standing for a frame.
func refresh() -> void:
	if not is_node_ready():
		return
	var context: StringName = &""
	if is_instance_valid(controller):
		context = _shown_context()
	_draw_hints(context)


## The hint context last drawn; empty for none.
func get_context() -> StringName:
	return _context


## The actions last drawn, in order, less any left out to fit ([member drop_order]); empty while
## hidden.
func get_shown_actions() -> Array[StringName]:
	return _actions.duplicate()


## Whether [param action] has a binding in the family in use, so the bar can show it.
func is_bound(action: StringName) -> bool:
	return key_text(action) != UNBOUND_KEY


## The hints as shown, without markup or glyphs ("T End turn  ·  R Danger zone").
func get_text() -> String:
	return _text.get_parsed_text()


## The hints' BBCode as drawn, glyphs as [code][img][/code] tags.
func get_markup() -> String:
	return _text.text


## The label, for tests that measure whether its line fits.
func get_text_label() -> RichTextLabel:
	return _text


## The device family the bar draws for: [member device]'s, else keyboard and mouse.
func get_family() -> InputDeviceAdapter.Family:
	if is_instance_valid(device):
		return device.get_family()
	return InputDeviceAdapter.Family.KEYBOARD_MOUSE


## What [param action] does in [param context]: [member labels]' [code]CONTEXT/action[/code]
## entry, else [constant COOP_MENU_LABELS]', else its action entry, else the action's name.
func label_for(context: StringName, action: StringName) -> String:
	var key: String = "%s/%s" % [context, action]
	if labels.has(key):
		return labels[key]
	if COOP_MENU_LABELS.has(key):
		return COOP_MENU_LABELS[key]
	var label: String = labels.get(String(action), String(action))
	return label


## The bar's markup for [param action]'s binding in the family in use ([method get_family]): its
## glyph from [member glyphs] as an image [param height] tall ([member glyph_height] at 0), a
## stick push's arrow after it, else [method key_text] escaped for BBCode. The one place a binding
## becomes what the bar, and the HUD's key chips, draw.
func key_markup(action: StringName, height: int = 0) -> String:
	var glyph: Texture2D = glyph_of(action)
	if glyph == null:
		return _escape(key_text(action))
	var shown_height: int = glyph_height if height <= 0 else height
	var markup: String = "[img height=%d]%s[/img]" % [shown_height, glyph.resource_path]
	var arrow: String = _arrow_of(action)
	return markup if arrow.is_empty() else "%s %s" % [markup, arrow]


## The glyph drawn for [param action] in the family in use; null where it shows as text.
func glyph_of(action: StringName) -> Texture2D:
	if glyphs == null:
		return null
	var id: String = _glyph_id(action)
	if id.is_empty():
		return null
	return glyphs.glyph_for(get_family(), id)


## [param action]'s binding as text in the family in use: on keyboard and mouse its
## [method key_name]; on a pad its first joypad event's label in [member glyphs], else that
## event's table id, a stick push's arrow after it ("RS ←"). [constant UNBOUND_KEY] when the
## family has no binding for it.
func key_text(action: StringName) -> String:
	var family: InputDeviceAdapter.Family = get_family()
	if family == InputDeviceAdapter.Family.KEYBOARD_MOUSE:
		return key_name(action)
	var event: InputEvent = pad_event(action)
	if event == null:
		return UNBOUND_KEY
	var id: String = ControlGlyphTable.input_id(event)
	var text: String = id if glyphs == null else glyphs.label_for(family, id)
	var arrow: String = _arrow_of(action)
	return text if arrow.is_empty() else "%s %s" % [text, arrow]


# The arrow of the direction action's pad binding pushes a stick ([constant _STICK_ARROWS]); empty
# on keyboard and mouse, and for a button or a trigger.
func _arrow_of(action: StringName) -> String:
	if get_family() == InputDeviceAdapter.Family.KEYBOARD_MOUSE:
		return ""
	var motion: InputEventJoypadMotion = pad_event(action) as InputEventJoypadMotion
	if motion == null:
		return ""
	var arrow: String = _STICK_ARROWS.get(
			"%d%s" % [motion.axis, "-" if motion.axis_value < 0.0 else "+"], ""
	)
	return arrow


# The table id of action's binding in the family in use: its first key, named as the keyboard
# labels it, or its first joypad event; empty with none.
func _glyph_id(action: StringName) -> String:
	if get_family() != InputDeviceAdapter.Family.KEYBOARD_MOUSE:
		var event: InputEvent = pad_event(action)
		return "" if event == null else ControlGlyphTable.input_id(event)
	var key: InputEventKey = _first_key(action)
	if key == null:
		return ""
	var code: Key = _display_code(key)
	return "" if code == KEY_NONE else "key:%s" % [OS.get_keycode_string(code)]


# The context the bar shows: the open pause menu's while it has one (_coop_menu()), else the
# controller's. Polled each frame: one group lookup, as BoardKey.is_open_in() is.
func _shown_context() -> StringName:
	var menu: Node = _coop_menu()
	if menu != null:
		return menu.call(&"get_hint_context")
	return controller.get_hint_context()


# The open pause menu whose hints replace the screen's: any in co-op, solo's while its options
# show; null when none is. Called untyped: PauseMenu names autoloads, and this bar must compile
# before they exist (test suites).
func _coop_menu() -> Node:
	if not is_inside_tree():
		return null
	for node: Node in get_tree().get_nodes_in_group(_PAUSE_MENU_GROUP):
		if node.has_method(&"get_hint_context") and node.call(&"get_hint_context") != &"":
			return node
	return null


# Whether the hold or its fill moved since the last draw: polled each frame, as context is.
func _hold_changed(context: StringName) -> bool:
	var action: StringName = _held_action()
	return action != _hold_action or _filled_of(label_for(context, action), action) != _hold_filled


# The action the controller holds toward its hold; empty with none, or with a co-op menu open.
func _held_action() -> StringName:
	if not is_instance_valid(controller) or _coop_menu() != null:
		return &""
	return controller.get_hold_action()


# How many characters of label the fill covers for action: none unless it is the one held.
func _filled_of(label: String, action: StringName) -> int:
	if action.is_empty() or action != _held_action():
		return 0
	return roundi(clampf(controller.get_hold_progress(), 0.0, 1.0) * label.length())


# Draws the hints for context, leaving out the actions the family in use can't press and those a
# panel shows (panel_actions); then, while the line is wider than the bar, narrows its gaps and
# leaves out hints by drop_order.
func _draw_hints(context: StringName) -> void:
	_context = context
	_is_drawn = true
	_bindings_seen = KeyBindings.revision()
	_hold_action = _held_action()
	_hold_filled = _filled_of(label_for(context, _hold_action), _hold_action)
	var bound: Array[StringName] = []
	if is_instance_valid(controller):
		var menu: Node = _coop_menu()
		var live: Array[StringName] = controller.get_live_actions()
		if menu != null:
			live = menu.call(&"get_live_actions")
		for action: StringName in live:
			if is_bound(action) and not panel_actions.has(action):
				bound.append(action)
	visible = not bound.is_empty()
	var hints: Array[Hint] = _hints_of(context, bound)
	_text.text = _markup_of(hints, separator)
	if not _fits():
		_text.text = _markup_of(hints, compact_separator)
		for hint: Hint in _droppable(hints):
			if _fits():
				break
			hints.erase(hint)
			_text.text = _markup_of(hints, compact_separator)
	_actions.clear()
	for hint: Hint in hints:
		_actions.append_array(hint.actions)


# The hints of actions in context: one per run of neighbours that share a label, each ranked by
# drop_order (Hint.drop_rank).
func _hints_of(context: StringName, actions: Array[StringName]) -> Array[Hint]:
	var hints: Array[Hint] = []
	for action: StringName in actions:
		var label: String = label_for(context, action)
		if hints.is_empty() or hints[hints.size() - 1].label != label:
			var hint: Hint = Hint.new()
			hint.label = label
			hints.append(hint)
		hints[hints.size() - 1].actions.append(action)
	for hint: Hint in hints:
		for action: StringName in hint.actions:
			var rank: int = drop_order.find(action)
			if rank < 0:
				hint.drop_rank = -1
				break
			hint.drop_rank = maxi(hint.drop_rank, rank)
	return hints


# The hints that may be left out, the first to go first.
func _droppable(hints: Array[Hint]) -> Array[Hint]:
	var droppable: Array[Hint] = []
	for hint: Hint in hints:
		if hint.drop_rank >= 0:
			droppable.append(hint)
	droppable.sort_custom(func(a: Hint, b: Hint) -> bool: return a.drop_rank < b.drop_rank)
	return droppable


# The BBCode of hints, gap between each two.
func _markup_of(hints: Array[Hint], gap: String) -> String:
	var key_colour: String = get_theme_color(&"key_color", &"ControlHintBar").to_html()
	var parts: PackedStringArray = []
	for hint: Hint in hints:
		var keys: PackedStringArray = []
		for action: StringName in hint.actions:
			keys.append(key_markup(action))
		var label: String = _escape(hint.label)
		var joiner: String = label_key_joiners.get(hint.label, key_joiner)
		if hint.actions.has(_hold_action) and _hold_filled > 0:
			label = "[color=#%s]%s[/color]%s" % [
				key_colour, _escape(hint.label.left(_hold_filled)),
				_escape(hint.label.substr(_hold_filled)),
			]
		parts.append("[color=#%s]%s[/color] %s" % [
			key_colour, _escape(joiner).join(keys), label,
		])
	return _escape(gap).join(parts)


# Whether the line drawn fits inside the panel's margins. True before the bar has a width: the
# first resize redraws it.
func _fits() -> bool:
	var room: float = size.x - get_theme_stylebox(&"panel").get_minimum_size().x
	return room <= 0.0 or _text.get_content_width() <= room


# Anchors the bar along edge from the Position exports. Run from _ready() and each setter once
# the node is ready, as a setter can run before it.
func _apply_position() -> void:
	if not is_node_ready():
		return
	var at_bottom: bool = edge == Edge.BOTTOM
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 1.0 if at_bottom else 0.0
	anchor_bottom = anchor_top
	offset_left = left_margin
	offset_right = -right_margin
	offset_top = -edge_margin - height if at_bottom else edge_margin
	offset_bottom = -edge_margin if at_bottom else edge_margin + height


func _connect_controller() -> void:
	if is_instance_valid(controller) and not controller.live_actions_changed.is_connected(
			_on_controller_live_actions_changed
	):
		controller.live_actions_changed.connect(_on_controller_live_actions_changed)


func _disconnect_controller() -> void:
	if is_instance_valid(controller) and controller.live_actions_changed.is_connected(
			_on_controller_live_actions_changed
	):
		controller.live_actions_changed.disconnect(_on_controller_live_actions_changed)


func _connect_device() -> void:
	if is_instance_valid(device) and not device.family_changed.is_connected(
			_on_device_family_changed
	):
		device.family_changed.connect(_on_device_family_changed)


func _disconnect_device() -> void:
	if is_instance_valid(device) and device.family_changed.is_connected(_on_device_family_changed):
		device.family_changed.disconnect(_on_device_family_changed)


func _on_controller_live_actions_changed() -> void:
	refresh()


func _on_device_family_changed(_family: InputDeviceAdapter.Family) -> void:
	refresh()


func _on_resized() -> void:
	refresh()


## [param action]'s first joypad event, a button or an axis; null with none.
static func pad_event(action: StringName) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			return event
	return null


## [param action]'s key as text, read from the [InputMap]: its first keyboard event's key with its
## modifiers ("T", "F3", "Shift+T"), shortened by [constant SHORT_KEY_NAMES]; a physical key is
## named as the keyboard's layout labels it, except headless, which has no layout.
## [constant UNBOUND_KEY] when it has no keyboard event.
static func key_name(action: StringName) -> String:
	if not InputMap.has_action(action):
		return UNBOUND_KEY
	for event: InputEvent in InputMap.action_get_events(action):
		var key: InputEventKey = event as InputEventKey
		if key == null:
			continue
		var code: Key = _display_code(key)
		if code == KEY_NONE:
			continue
		var name: String = OS.get_keycode_string((code | key.get_modifiers_mask()) as Key)
		var short: String = SHORT_KEY_NAMES.get(name, name)
		return short
	return UNBOUND_KEY


# The first keyboard event of action that names a key; null with none.
static func _first_key(action: StringName) -> InputEventKey:
	if not InputMap.has_action(action):
		return null
	for event: InputEvent in InputMap.action_get_events(action):
		var key: InputEventKey = event as InputEventKey
		if key != null and _display_code(key) != KEY_NONE:
			return key
	return null


# The key key shows as: its physical key as the layout labels it, else its keycode, else its
# key label; KEY_NONE when it names none.
static func _display_code(key: InputEventKey) -> Key:
	var code: Key = key.keycode
	if key.physical_keycode != KEY_NONE:
		code = _layout_label(key.physical_keycode)
	if code == KEY_NONE:
		code = key.key_label
	return code


# Escapes text for BBCode: only "[" opens a tag.
static func _escape(text: String) -> String:
	return text.replace("[", "[lb]")


# The key the keyboard's layout prints on physical; the physical key itself headless, where
# DisplayServer has no layout and reports an error for the query.
static func _layout_label(physical: Key) -> Key:
	if DisplayServer.get_name() == "headless":
		return physical
	var label: Key = DisplayServer.keyboard_get_label_from_physical(physical)
	return physical if label == KEY_NONE else label


# One hint: neighbouring actions that share a label, and when it is left out to fit: drop_order's
# index of its last listed action, or -1 (always shown) while any of its actions is unlisted.
class Hint:
	var label: String = ""
	var actions: Array[StringName] = []
	var drop_rank: int = -1
