# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     seat_wait_overlay.gd
# Author:
# Created:  November 23, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name SeatWaitOverlay
extends CanvasLayer
## While the run is paused, over every screen of every peer, on a dim layer: "Waiting for players"
## with a [SeatWaitRow] per seat waited for ("Waiting for ‹name› · m:ss"), or on a client that lost
## the host "Connection lost" over "Reconnecting to ‹name› · m:ss". Its relay ([method follow])
## decides. Over the battle it takes the battle's theme and colours. Its own hint bar covers the
## screen's: Move, Select, and Pause where a pause menu can open over it.[br]
## [b]Buttons:[/b] the host's Save & Quit (the run resumes from that save), a client's Leave Match,
## and the host's one Remove, on the row of the seat waited for longest once past
## [constant NetRelay.REMOVE_WAIT] s: that seat leaves the run as removed, then the directory.
## [b]Focus:[/b] the leave button while shown, never Remove, taken back from the screen beneath but
## never from a higher layer; on hiding, the control focused before has it. Failures show in
## danger text under the rows.

# ============================================================
# INPUT MAP SETUP (built-in ui_* actions; read through the GUI, not here):
#   "ui_accept"                      -> Enter, Space; pad A [Cross] (press the focused button)
#   "ui_up" / "ui_down" / "ui_left" / "ui_right" -> arrows; d-pad, left stick (between Remove
#                                       and the leave button)
#   "open_menu", "ui_cancel"         -> pad Menu; Esc, pad B (not read here: the pause menu
#                                       above opens over this; the hint bar names them Pause)
#   Mouse: clicks on the buttons; any other click stops on this layer.
# Hint contexts: WAITING; WAITING_NO_MENU where no pause menu is in the tree (Loading, Lobby).
# ============================================================

const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")

## The hint context while a pause menu can open over the overlay.
const HINT_CONTEXT: StringName = &"WAITING"

## The hint context where no pause menu can open: the bar leaves Pause out.
const HINT_NO_MENU: StringName = &"WAITING_NO_MENU"

## The title while waiting for players.
const WAITING_TITLE: String = "Waiting for players"

## The title chip on a client that lost the host.
const LOST_TITLE: String = "Connection lost"

const _ROW_SCENE: PackedScene = preload("res://ui/net/seat_wait_row.tscn")
const _BATTLE_THEME: Theme = preload("res://ui/theme/battle_theme.tres")

# Seconds in a minute, for the m:ss waited.
const _SECONDS_PER_MINUTE: int = 60

# The group every pause menu joins (PauseMenu.GROUP); a name, so this overlay needn't load it.
const _PAUSE_MENU_GROUP: StringName = &"pause_menu"

## The panel's width out of battle and in battle.[br]
## [b]Units:[/b] base units. Taken from the SeatWait (700) and SeatWaitBattle (620) boards.
@export var panel_width: Vector2i = Vector2i(700, 620)

var _relay: NetRelayScript = null

# The control that had focus when the overlay showed, given it back when it hides; null for none.
var _focus_before: Control = null

# The seat Remove acts on, as the last refresh found it; NO_SEAT while it is hidden.
var _removable_seat: int = SeatDirectory.NO_SEAT

# The rows shown, by seat, in the order waited.
var _rows: Dictionary[int, SeatWaitRow] = {}

# The look last applied: 1 the battle's, 0 the out-of-battle one, -1 before the first.
var _battle_look: int = -1

@onready var _blocker: Control = %Blocker
@onready var _dim: Panel = %Dim
@onready var _panel: PanelContainer = %Panel
@onready var _title_label: Label = %Title
@onready var _lines_label: Label = %Lines
@onready var _note_label: Label = %Note
@onready var _rows_box: VBoxContainer = %Rows
@onready var _status_label: Label = %Status
@onready var _buttons: HBoxContainer = %Buttons
@onready var _leave_button: Button = %LeaveButton
@onready var _remove_button: Button = %RemoveButton
@onready var _hints: ScreenHints = %ScreenHints
@onready var _hint_bar: ControlHintBar = %ControlHintBar


func _ready() -> void:
	visible = false
	_leave_button.pressed.connect(_on_leave_button_pressed)
	_remove_button.pressed.connect(_on_remove_button_pressed)
	_remove_button.visible = false
	refresh()


func _process(_delta: float) -> void:
	refresh()


## Shows what [param relay] waits for from now on, refreshed every frame.
func follow(relay: NetRelayScript) -> void:
	_relay = relay
	refresh()


## Shows the relay's waits as they are now, with Remove when a seat may be removed, or hides when
## it waits for nobody, and keeps focus on the leave button while shown. [method Node._process]
## calls it each frame; tests call it to stand for one.
func refresh() -> void:
	if not is_node_ready():
		return
	var waiting: PackedInt32Array = []
	if is_instance_valid(_relay):
		waiting = _relay.waiting_seats()
	var was_visible: bool = visible
	if not was_visible and not waiting.is_empty():
		var focused: Control = _leave_button.get_viewport().gui_get_focus_owner()
		_focus_before = null if focused != null and _blocker.is_ancestor_of(focused) else focused
		_show_status("")
	visible = not waiting.is_empty()
	_removable_seat = _seat_to_remove(waiting) if visible else SeatDirectory.NO_SEAT
	if not visible:
		_remove_button.visible = false
		if was_visible:
			_give_focus_back()
		return
	_apply_look(_is_over_battle())
	var is_lost: bool = _relay.is_host_lost()
	var lines: PackedStringArray = []
	for seat: int in waiting:
		var form: String = "Reconnecting to %s · %s" if is_lost else "Waiting for %s · %s"
		lines.append(form % [_seat_name(seat), _clock(_relay.waited(seat))])
	_lines_label.text = "\n".join(lines)
	_show_mode(is_lost)
	_show_rows(waiting, lines, is_lost)
	_leave_button.text = "Save & Quit" if _is_host() else "Leave Match"
	_place_remove()
	_hints.context = HINT_NO_MENU if _pause_menus().is_empty() else HINT_CONTEXT
	_keep_focus()


## The button focus starts on: Save & Quit, or a client's Leave Match.
func get_default_focus() -> Control:
	return _leave_button


## The rows shown, in the order waited, for tests and captures.
func get_rows() -> Array[SeatWaitRow]:
	var rows: Array[SeatWaitRow] = []
	for child: Node in _rows_box.get_children():
		var row: SeatWaitRow = child as SeatWaitRow
		if row != null and not row.is_queued_for_deletion():
			rows.append(row)
	return rows


## The overlay's hint bar, for tests and captures.
func get_hint_bar() -> ControlHintBar:
	return _hint_bar


## Whether it is drawn in the battle's style, for tests.
func is_battle_look() -> bool:
	return _battle_look == 1


## The seat whose row holds Remove now; [constant SeatDirectory.NO_SEAT] while it is hidden.
func get_removable_seat() -> int:
	return _removable_seat


# Whether this machine hosts the run: it decides, and hasn't lost a host.
func _is_host() -> bool:
	return (
			is_instance_valid(_relay)
			and NetGate.is_authoritative(_relay.multiplayer)
			and not _relay.is_host_lost()
	)


# Whether the battle screen is under the overlay.
func _is_over_battle() -> bool:
	return SceneRouter.current_screen == SceneRouter.Screen.GAMEPLAY


func _pause_menus() -> Array[Node]:
	return get_tree().get_nodes_in_group(_PAUSE_MENU_GROUP)


# The battle's theme and colours over the battle, the game theme's elsewhere; the dim layer and
# the panel's width follow.
func _apply_look(is_battle: bool) -> void:
	var look: int = 1 if is_battle else 0
	if look == _battle_look:
		return
	_battle_look = look
	_blocker.theme = _BATTLE_THEME if is_battle else null
	_panel.custom_minimum_size.x = float(panel_width.y if is_battle else panel_width.x)
	var dim: StyleBoxFlat = StyleBoxFlat.new()
	dim.bg_color = UiTokens.with_alpha(UiTokens.BG, UiTokens.DIM_PAUSE_ALPHA)
	_dim.add_theme_stylebox_override(&"panel", dim)
	for row: SeatWaitRow in get_rows():
		row.is_battle = is_battle
	_status_label.add_theme_color_override(&"font_color", _danger_text())


# Waiting: the title, the note and a row per seat, left-aligned. Reconnecting: the lost chip, the
# reconnect line as the heading, the note and Leave Match, centred, with no rows.
func _show_mode(is_lost: bool) -> void:
	_title_label.text = LOST_TITLE if is_lost else WAITING_TITLE
	_title_label.theme_type_variation = &"HudWarning" if is_lost else &"TitleLabel"
	_title_label.size_flags_horizontal = (
			Control.SIZE_SHRINK_CENTER if is_lost else Control.SIZE_FILL
	)
	_lines_label.visible = is_lost
	_rows_box.visible = not is_lost
	var alignment: HorizontalAlignment = (
			HORIZONTAL_ALIGNMENT_CENTER if is_lost else HORIZONTAL_ALIGNMENT_LEFT
	)
	_note_label.horizontal_alignment = alignment
	_status_label.horizontal_alignment = alignment
	_buttons.alignment = (
			BoxContainer.ALIGNMENT_CENTER if is_lost else BoxContainer.ALIGNMENT_BEGIN
	)


# One row per seat in waiting, in that order; rows of seats no longer waited for go.
func _show_rows(waiting: PackedInt32Array, lines: PackedStringArray, is_lost: bool) -> void:
	if is_lost:
		return
	var shown: Array[int] = []
	shown.assign(_rows.keys())
	for seat: int in shown:
		if not waiting.has(seat):
			var gone: SeatWaitRow = _rows[seat]
			_rows.erase(seat)
			if gone.is_ancestor_of(_remove_button):
				_move_remove_to(_buttons)
			_rows_box.remove_child(gone)
			gone.queue_free()
	for i: int in waiting.size():
		var seat: int = waiting[i]
		var row: SeatWaitRow = _rows.get(seat, null)
		if row == null:
			row = _ROW_SCENE.instantiate() as SeatWaitRow
			row.is_battle = _battle_look == 1
			_rows_box.add_child(row)
			_rows[seat] = row
		_rows_box.move_child(row, i)
		row.show_wait(seat, _seat_name(seat), lines[i])


# Remove on the longest wait's row, with its name; out of sight in the button row otherwise.
func _place_remove() -> void:
	var row: SeatWaitRow = _rows.get(_removable_seat, null)
	_remove_button.visible = row != null and _rows_box.visible
	if row == null:
		if not _buttons.is_ancestor_of(_remove_button):
			_move_remove_to(_buttons)
		return
	_remove_button.text = "Remove %s" % [_seat_name(_removable_seat)]
	if not row.get_button_slot().is_ancestor_of(_remove_button):
		_move_remove_to(row.get_button_slot())


# Moves Remove to holder, keeping its focus when it had it. reparent() keeps the overlay as its
# owner, so %RemoveButton still finds it; remove_child() would clear that.
func _move_remove_to(holder: Control) -> void:
	var had_focus: bool = _remove_button.has_focus()
	_remove_button.reparent(holder, false)
	if had_focus and _remove_button.is_visible_in_tree():
		_remove_button.grab_focus()


# Gives the leave button focus unless focus is here already or on a layer above (the pause menu).
func _keep_focus() -> void:
	var focused: Control = _leave_button.get_viewport().gui_get_focus_owner()
	if focused != null and focused.is_visible_in_tree():
		if _blocker.is_ancestor_of(focused) or _layer_of(focused) > layer:
			return
	_leave_button.grab_focus()


# The seat of waiting the host may remove now: the one waited for longest (the lowest on a tie),
# once that is at least NetRelay.REMOVE_WAIT; NO_SEAT off the host or before any wait has run.
func _seat_to_remove(waiting: PackedInt32Array) -> int:
	if not _is_host():
		return SeatDirectory.NO_SEAT
	var chosen: int = SeatDirectory.NO_SEAT
	var longest: float = NetRelayScript.REMOVE_WAIT
	for seat: int in waiting:
		var waited_for: float = _relay.waited(seat)
		if waited_for >= longest and (chosen == SeatDirectory.NO_SEAT or waited_for > longest):
			chosen = seat
			longest = waited_for
	return chosen


func _give_focus_back() -> void:
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	_focus_before = null


# The name seat is shown by, as every co-op line names it: its Steam name, cut, when Steam has
# it, else "Player 2" and on.
func _seat_name(seat: int) -> String:
	return CampaignLink.seat_name(seat)


# The danger line's colour for the look: the battle's loss text, or the danger text.
func _danger_text() -> Color:
	if _battle_look == 1:
		return UiTokens.combat_color(UiTokens.COMBAT_LOSS_TEXT)
	return UiTokens.color(UiTokens.DANGER_TEXT)


func _show_status(text: String) -> void:
	_status_label.text = text
	_status_label.visible = not text.is_empty()


func _on_leave_button_pressed() -> void:
	if _is_host():
		var err: Error = SaveService.save_checkpoint()
		if err != OK:
			_show_status("Couldn't save (%s). The game was not closed." % [error_string(err)])
			return
	SceneRouter.goto_screen(SceneRouter.Screen.MAIN_MENU)


# The run first, so a refusal leaves the seat waited for: it leaves as removed, with no archive
# record, then the directory lets it go and every peer hears it.
func _on_remove_button_pressed() -> void:
	var seat: int = _removable_seat
	if seat == SeatDirectory.NO_SEAT or not _is_host():
		return
	var name_shown: String = _seat_name(seat)
	var batch: CampaignBatch = CampaignService.forfeit_seat(seat, true)
	if batch == null or batch.is_rejected():
		var reason: String = "no run" if batch == null else batch.rejected_reason
		_show_status("Couldn't remove %s (%s)." % [name_shown, reason])
		return
	if not _relay.remove_seat(seat):
		_show_status("%s left the run but is still waited for." % [name_shown])
		return
	_show_status("")
	refresh()


# The canvas layer node is drawn on: its nearest CanvasLayer's, else 0, the screens' own.
static func _layer_of(node: Node) -> int:
	var at: Node = node
	while at != null:
		var canvas: CanvasLayer = at as CanvasLayer
		if canvas != null:
			return canvas.layer
		at = at.get_parent()
	return 0


# seconds as m:ss, whole seconds only.
static func _clock(seconds: float) -> String:
	var whole: int = floori(seconds)
	var minutes: int = floori(seconds / float(_SECONDS_PER_MINUTE))
	return "%d:%02d" % [minutes, whole - minutes * _SECONDS_PER_MINUTE]
