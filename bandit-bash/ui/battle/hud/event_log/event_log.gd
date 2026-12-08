# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     event_log.gd
# Author:
# Created:  November 18, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name EventLog
extends VBoxContainer
## The battle's event log, a player's record of the combat (ui-lift.md, Event log): an
## [EventLogLine] or [EventLogHeader] per entry [EventLogWriter] writes from each fact as it plays
## ([signal CombatBus.fact_played]), so a line appears when the board shows it. Newest at the
## bottom; it follows new lines unless scrolled up, when "↓ N new" brings it back down. Each
## tracked map ([method track_maps]) keeps its newest [member max_lines] as nodes in a container
## of its own, written shown or not; a view switch swaps containers. Not saved. Its frame shows a
## teammate's map in the owner's seat colour ([method show_seat]).[br]
## [b]Layout:[/b] the scene sits at the foot of the HUD's left column and grows up from it when
## open. It starts as the settings say (collapsed to its bar, "› Log", the newest entry and "View",
## by default); View (L) opens it. The kinds shown, named on its "Showing …" line, follow the
## settings in effect (Combat options). It hides while a panel is open ([method set_covered]).
## [b]Input[/b] is [BattleController]'s (its EVENT_LOG stage, the scroll actions).
## @tutorial(UI lift): docs/design/ui-lift.md

## Whether the log can scroll, or whether it shows, may have changed; what the scroll actions can
## do follows it.
signal scroll_range_changed()

# The frame's theme type in a seat's colour, then the seat (0 to 3): EventLogPanel with a 2-unit
# border in that colour (battle_theme.tres), as the HUD's HudPanelSeatN are.
const _SEAT_FRAME_TYPE: String = "EventLogPanelSeat"

# Each saved log kind (SettingsData.LOG_KINDS) and the writer's group it shows.
const _KIND_GROUPS: Dictionary[String, EventLogWriter.Group] = {
	"combat": EventLogWriter.Group.COMBAT,
	"movement": EventLogWriter.Group.MOVEMENT,
	"events": EventLogWriter.Group.EVENTS,
	"effects": EventLogWriter.Group.EFFECTS,
}

const _SAVE_SERVICE_PATH: NodePath = ^"/root/SaveService"

## The line scene ([EventLogLine]).[br]
## [b]Unset:[/b] no line shows and an error is reported at the first.
@export var line_scene: PackedScene = null

## The header scene ([EventLogHeader]), for turns, phases and the battle's end.[br]
## [b]Unset:[/b] no header shows and an error is reported at the first.
@export var header_scene: PackedScene = null

## How many entries each map's log keeps, headers included; older ones are dropped (as the debug
## fact log). A co-op battle keeps this many live nodes for every map it tracks.
@export_range(10, 2000, 10) var max_lines: int = 200


## The header's title.
@export var title_text: String = "Log"

## What leads the header while collapsed, pointing at the log it opens.[br]
## [b]Empty:[/b] the title leads.
@export var collapsed_mark: String = "›"

## The header's word while open, which collapses it.
@export var hide_text: String = "Hide"

## The header's word while collapsed, which opens it: View, as its key's hint names it.
@export var show_text: String = "View"

## The line under the header naming the kinds shown: [code]%s[/code] their names, or
## [member all_kinds_text] or [member no_kinds_text].
@export var showing_format: String = "Showing %s · Change in Combat options"

## What [member showing_format] names while every kind shows.
@export var all_kinds_text: String = "All"

## What [member showing_format] names while no kind shows (turn and phase headers still do).
@export var no_kinds_text: String = "headers only"

## Each kind's name on the "Showing" line, by its group.
@export var kind_names: Dictionary[EventLogWriter.Group, String] = {
	EventLogWriter.Group.COMBAT: "Combat",
	EventLogWriter.Group.MOVEMENT: "Movement",
	EventLogWriter.Group.EVENTS: "Events",
	EventLogWriter.Group.EFFECTS: "Effects",
}

## The button back to the newest line while scrolled up: [code]%d[/code] the lines below.
@export var jump_format: String = "↓ %d new"

## What stands between the header's parts.
@export var separator: String = "  ·  "

## Whether the log is open when a battle binds it: the settings' Open the log at battle start,
## taken again each time Apply replaces them. Set after the log is ready to override it (tests).
var is_open_at_start: bool = SettingsData.DEFAULT_LOG_OPEN_AT_START

# The map shown; null while unbound.
var _session: CombatSession = null

# Each tracked map's log, written as its facts play whether shown or not: the maps
# track_maps() named (_is_battle_tracked), or the one map a bind() of an unnamed map took alone.
var _histories: Dictionary[CombatSession, MapHistory] = {}
var _is_battle_tracked: bool = false

# The entries added while no map is bound, made by the first and shown then; freed once a map
# shows, so a battle holds only its maps' containers.
var _loose: MapHistory = null

# The log whose container shows: the bound map's, else _loose; null, none (empty, following).
# Its unseen count and following are the log's.
var _shown: MapHistory = null

var _is_open: bool = true
var _is_covered: bool = false
var _is_navigable: bool = false

# Whether the bar's next value change is the player's (the wheel, the bar, the scroll methods);
# cleared each frame.
var _is_player_scroll: bool = false

# can_scroll() when scroll_range_changed last went out.
var _could_scroll: bool = false

# The scroll a map shown again goes back to (-1: none), held until its container is laid out: set
# again at each range change, and the bar's moves meanwhile change no following. Ends the first
# frame after _restore_frame with the scroll shown.
var _restore_scroll: int = -1
var _restore_frame: int = 0

# The seat whose colour the frame shows (show_seat()); -1, its own look.
var _seat: int = -1

# The frame's own theme type as the scene sets it, which it takes back for no seat.
var _frame_type: StringName = &""

# Whether each kind's group shows now: one set for every map.
var _shown_groups: Dictionary[EventLogWriter.Group, bool] = {}

# The SaveService autoload, reached as a node so this script compiles in --script runs, and the
# settings object last followed: Apply replaces it, so a new one is a change.
var _save_service: Node = null
var _settings_seen: SettingsData = null

@onready var _frame: PanelContainer = %Frame
@onready var _toggle: Button = %Toggle
@onready var _showing: Label = %Showing
@onready var _scroll: ScrollContainer = %Scroll
@onready var _lines: VBoxContainer = %Lines
@onready var _jump: Button = %JumpButton


func _ready() -> void:
	_toggle.pressed.connect(_on_toggle_pressed)
	_jump.pressed.connect(_on_jump_button_pressed)
	for group: EventLogWriter.Group in EventLogWriter.GROUPS:
		_shown_groups[group] = true
	_save_service = get_node_or_null(_SAVE_SERVICE_PATH)
	_take_settings(_settings())
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	bar.changed.connect(_on_scroll_bar_changed)
	bar.value_changed.connect(_on_scroll_bar_value_changed)
	bar.gui_input.connect(_on_player_scroll_input)
	_scroll.gui_input.connect(_on_player_scroll_input)
	visibility_changed.connect(_on_visibility_changed)
	_frame_type = _frame.theme_type_variation
	_apply_seat()
	_is_open = is_open_at_start
	_apply_open()
	_refresh_showing()


func _exit_tree() -> void:
	unbind()
	_drop_histories()


# While navigable, focus stays inside, as the panel stack keeps it in its top panel.
func _process(_delta: float) -> void:
	_is_player_scroll = false
	_follow_settings()
	if _restore_scroll >= 0:
		_settle_restore()
	if not _is_navigable or not is_visible_in_tree():
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused == null or not is_ancestor_of(focused):
		_toggle.grab_focus()


## Shows [param session]'s log, written from its facts as they play. A map [method track_maps]
## named shows its own as it was left (its lines, scroll and "↓ N new"), under the filters and
## open state as they are. Any other starts empty, open by [member is_open_at_start], under the
## settings' filters, and the maps tracked before are dropped.
func bind(session: CombatSession) -> void:
	unbind()
	if session != null and _is_battle_tracked and _histories.has(session):
		_session = session
		_show(_histories[session])
		return
	_drop_histories()
	clear()
	_take_filters(_settings())
	if session == null:
		return
	_session = session
	_track(session)
	_show(_histories[session])
	set_open(is_open_at_start)
	scroll_to_end()


## Keeps a log for each map of [param sessions] (a co-op battle's) from now on, written as its
## facts play whether shown or not, so [method bind] on one shows its own history. Maps tracked
## already keep theirs; any others are dropped, and the map shown with them. Empty: none.
func track_maps(sessions: Array[CombatSession]) -> void:
	var dropped: Array[CombatSession] = []
	for session: CombatSession in _histories:
		if not sessions.has(session):
			dropped.append(session)
	for session: CombatSession in dropped:
		_untrack(session)
	if dropped.has(_session):
		unbind()
		clear()
	for session: CombatSession in sessions:
		if session != null and not _histories.has(session):
			_track(session)
	_is_battle_tracked = not _histories.is_empty()


## Whether [param session] has a log kept for it, shown or not.
func is_tracking(session: CombatSession) -> bool:
	return _histories.has(session)


## Stops showing the map bound; the log shows empty until the next [method bind]. Maps
## [method track_maps] named keep their logs; a map bound alone stops being written. Does nothing
## when nothing is bound.
func unbind() -> void:
	if _session == null:
		return
	var shown: CombatSession = _session
	_session = null
	_show(null)
	if not _is_battle_tracked:
		_untrack(shown)


## Adds the "Battle resumed" note ([constant EventLogWriter.RESUMED_TEXT]) to every map's log
## kept. [BattleScreen] calls it once, right after binding a battle it didn't just begin.
func add_resumed_line() -> void:
	for session: CombatSession in _histories:
		var history: MapHistory = _histories[session]
		_write(history, history.writer.resumed_entry())


## Shows [param entry] and keeps it in the shown map's log: a new one at the bottom, dropping the
## oldest past [member max_lines]; one already shown (the same [member EventLogWriter.Entry.id])
## in its place.
func add_entry(entry: EventLogWriter.Entry) -> void:
	if entry == null or not is_node_ready():
		return
	if _shown == null:
		_loose = _new_history()
		_show(_loose)
	_write(_shown, entry)


## Drops every entry, from the shown map's kept log too.
func clear() -> void:
	if _shown == null:
		return
	_shown.forget()
	_shown.unseen = 0
	_refresh_header()


## Every entry's text, oldest first, filtered or not.
func get_texts() -> PackedStringArray:
	var texts: PackedStringArray = []
	for node: Control in get_entry_nodes():
		texts.append(_text_of(node))
	return texts


## The text of every entry the filters show, oldest first.
func get_shown_texts() -> PackedStringArray:
	var texts: PackedStringArray = []
	for node: Control in get_entry_nodes():
		if node.visible:
			texts.append(_text_of(node))
	return texts


## Each entry's node, oldest first: [EventLogLine]s and [EventLogHeader]s.
func get_entry_nodes() -> Array[Control]:
	var nodes: Array[Control] = []
	if _shown == null:
		return nodes
	for id: int in _shown.order:
		var node: Control = _shown.nodes.get(id, null)
		if node != null:
			nodes.append(node)
	return nodes


## Whether [param group]'s lines show; [constant EventLogWriter.Group.NONE] always does.
func is_group_shown(group: EventLogWriter.Group) -> bool:
	return _shown_groups.get(group, true)


## Shows or hides [param group]'s lines in every map's log, until the settings change or a new
## battle binds; the saved filters are Combat options' and stay as they are.
func set_group_shown(group: EventLogWriter.Group, is_shown: bool) -> void:
	if not _shown_groups.has(group) or _shown_groups[group] == is_shown:
		return
	_shown_groups[group] = is_shown
	_on_filters_changed()


## The groups shown as a bit set (1 shl group), for tests and snapshots.
func get_shown_mask() -> int:
	var mask: int = 0
	for group: EventLogWriter.Group in _shown_groups:
		if _shown_groups[group]:
			mask |= 1 << group
	return mask


## The "Showing …" line's text.
func get_showing_text() -> String:
	return _showing.text


## Opens the log or collapses it to its header.
func set_open(is_open: bool) -> void:
	if not is_node_ready():
		is_open_at_start = is_open
		return
	_is_open = is_open
	_apply_open()


## Whether the log is open, not collapsed to its header.
func is_open() -> bool:
	return _is_open


## Hides the log while [param is_covered] (a panel is open in the column), shows it again after.
func set_covered(is_covered: bool) -> void:
	if is_covered == _is_covered:
		return
	_is_covered = is_covered
	_frame.visible = not is_covered
	_notify_scroll_range()


## Whether a panel covers it ([method set_covered]).
func is_covered() -> bool:
	return _is_covered


## Draws the frame's border in seat [param seat]'s colour, 2 units wide (the owner of a teammate's
## map shown), or in its own look for -1 (the player's own map, solo, unbound). Open or collapsed,
## only the frame changes: the header, filters and lines keep their colours. [BattleHud] calls it
## with the seat it shows.
func show_seat(seat: int) -> void:
	_seat = seat
	if is_node_ready():
		_apply_seat()


## The panel around the header, filters and lines, which [method show_seat] colours; for tests and
## captures.
func get_frame() -> PanelContainer:
	return _frame


## Whether its lines can be seen: shown in the tree, open and not covered.
func is_shown() -> bool:
	return is_visible_in_tree() and _is_open and not _is_covered


## Whether it holds more than it shows, so the scroll actions move it.
func can_scroll() -> bool:
	if not is_shown():
		return false
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	return bar.max_value - bar.page > 0.5


## Scrolls [param steps] lines down (up when negative). Scrolled to the bottom, it follows again.
func scroll_lines(steps: int) -> void:
	_scroll_by(steps * _line_height())


## Scrolls [param steps] pages down (up when negative): its height less one line, so a line stays
## in view across the step.
func scroll_pages(steps: int) -> void:
	var page: int = maxi(int(_scroll.get_v_scroll_bar().page) - _line_height(), _line_height())
	_scroll_by(steps * page)


## Scrolls to the newest line and follows new ones again.
func scroll_to_end() -> void:
	_restore_scroll = -1
	if _shown != null:
		_shown.is_following = true
		_shown.unseen = 0
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	_scroll.scroll_vertical = int(bar.max_value)
	_refresh_header()


## Whether it follows new lines (it sits at the bottom).
func is_following() -> bool:
	return _shown == null or _shown.is_following


## How far it is scrolled down.[br]
## [b]Units:[/b] pixels at the base size.
func get_scroll() -> int:
	return _scroll.scroll_vertical


## Lets its header take focus while [param is_navigable], focusing it. Off, it gives focus up.
func set_navigable(is_navigable: bool) -> void:
	if is_navigable == _is_navigable:
		return
	_is_navigable = is_navigable
	_toggle.focus_mode = Control.FOCUS_ALL if is_navigable else Control.FOCUS_NONE
	_link_focus()
	if is_navigable:
		_toggle.grab_focus()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused):
		focused.release_focus()


## Whether its controls take focus ([method set_navigable]).
func is_navigable() -> bool:
	return _is_navigable


## The controls focus moves between: the header alone (the filters are Combat options').
func get_focusables() -> Array[Button]:
	var buttons: Array[Button] = [_toggle]
	return buttons


## The header button.
func get_toggle() -> Button:
	return _toggle


# The player's scroll by pixels: following stops unless it ends at the bottom.
func _scroll_by(pixels: int) -> void:
	_restore_scroll = -1
	_is_player_scroll = true
	_scroll.scroll_vertical += pixels
	_is_player_scroll = false


# One line of the log's font, the step the arrows scroll by.
func _line_height() -> int:
	var font: Font = get_theme_font(&"normal_font", &"EventLogText")
	var size: int = get_theme_font_size(&"normal_font_size", &"EventLogText")
	return maxi(roundi(font.get_height(size)), 1) if font != null else size


# A log with a hidden container of its own under the lines, drawn under the filters as they are.
func _new_history() -> MapHistory:
	var history: MapHistory = MapHistory.new()
	history.container = VBoxContainer.new()
	history.container.visible = false
	history.drawn_mask = get_shown_mask()
	_lines.add_child(history.container)
	return history


# Starts session's log with a writer and container of its own, written as its facts play.
func _track(session: CombatSession) -> void:
	var history: MapHistory = _new_history()
	history.writer = EventLogWriter.new(session)
	history.on_played = _on_tracked_fact_played.bind(session)
	session.bus.fact_played.connect(history.on_played)
	_histories[session] = history


# Stops writing session's log and frees its container; nothing for a map not tracked.
func _untrack(session: CombatSession) -> void:
	var history: MapHistory = _histories.get(session, null)
	if history == null:
		return
	if session.bus.fact_played.is_connected(history.on_played):
		session.bus.fact_played.disconnect(history.on_played)
	_histories.erase(session)
	if history == _shown:
		_show(null)
	_free_history(history)


func _drop_histories() -> void:
	var tracked: Array[CombatSession] = []
	tracked.assign(_histories.keys())
	for session: CombatSession in tracked:
		_untrack(session)
	_is_battle_tracked = false


# Frees history's nodes and container.
func _free_history(history: MapHistory) -> void:
	history.forget()
	if is_instance_valid(history.container):
		_lines.remove_child(history.container)
		history.container.queue_free()
	history.container = null


# Hides the container shown, keeping its scroll, and shows history's as it was left (null: none):
# following, at the newest line; else back at its scroll once laid out. Lines added unbound go.
func _show(history: MapHistory) -> void:
	if history == _shown:
		return
	if _shown != null:
		_shown.scroll = _restore_scroll if _restore_scroll >= 0 else _scroll.scroll_vertical
		if is_instance_valid(_shown.container):
			_shown.container.visible = false
	_shown = history
	_restore_scroll = -1
	if _loose != null and history != _loose:
		_free_history(_loose)
		_loose = null
	if history == null:
		_refresh_header()
		_notify_scroll_range()
		return
	# The filters are one set for the whole log; a hidden map's lines take a change when next
	# shown.
	if history.drawn_mask != get_shown_mask():
		_apply_filters(history)
	history.container.visible = true
	# Each map keeps its own scroll and "↓ N new" across a switch.
	if history.is_following:
		if _is_open:
			history.unseen = 0
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)
	else:
		_restore_scroll = history.scroll
		_restore_frame = Engine.get_process_frames()
		_scroll.scroll_vertical = history.scroll
	_refresh_header()
	_notify_scroll_range()


# Writes entry into history's log, shown or not: in place of one with its id, else a new node at
# the bottom, the oldest freed past max_lines. A new line shown by the filters while the log is
# collapsed, or history is scrolled up, counts as unseen.
func _write(history: MapHistory, entry: EventLogWriter.Entry) -> void:
	var is_new: bool = not history.entries.has(entry.id)
	history.record(entry, max_lines)
	if not is_new:
		var shown: Control = history.nodes.get(entry.id, null)
		if shown != null:
			_draw_entry(shown, entry)
		return
	var node: Control = _add_node(history, entry)
	if node == null:
		return
	if node.visible and (not _is_open or not history.is_following):
		history.unseen += 1
	if history == _shown:
		_refresh_header()


# A node for entry at the bottom of history's container, shown if its group's filter is on; null
# without its scene.
func _add_node(history: MapHistory, entry: EventLogWriter.Entry) -> Control:
	var is_header: bool = entry.tone in [
		EventLogWriter.Tone.HEADER, EventLogWriter.Tone.DARKNESS_HEADER,
	]
	var scene: PackedScene = header_scene if is_header else line_scene
	if scene == null:
		push_error("EventLog: no %s scene set" % ["header" if is_header else "line"])
		return null
	var node: Control = scene.instantiate()
	history.container.add_child(node)
	_draw_entry(node, entry)
	history.nodes[entry.id] = node
	node.visible = is_group_shown(entry.group)
	return node


func _draw_entry(node: Control, entry: EventLogWriter.Entry) -> void:
	var line: EventLogLine = node as EventLogLine
	if line != null:
		line.show_entry(entry)
		return
	var header: EventLogHeader = node as EventLogHeader
	if header != null:
		header.show_entry(entry)


static func _text_of(node: Control) -> String:
	var line: EventLogLine = node as EventLogLine
	if line != null:
		return line.get_text()
	var header: EventLogHeader = node as EventLogHeader
	return header.get_text() if header != null else ""


# Shows or hides each of history's nodes by its group's filter.
func _apply_filters(history: MapHistory) -> void:
	for id: int in history.order:
		var node: Control = history.nodes.get(id, null)
		if node != null:
			node.visible = is_group_shown(history.entries[id].group)
	history.drawn_mask = get_shown_mask()


# Ends a restored scroll once its container is laid out, the frame after it showed; back at the
# bottom, the map follows again.
func _settle_restore() -> void:
	if not _scroll.is_visible_in_tree():
		_restore_frame = Engine.get_process_frames()
		return
	if Engine.get_process_frames() <= _restore_frame:
		return
	_restore_scroll = -1
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	if _shown != null and bar.value >= bar.max_value - bar.page - 1.0:
		_shown.is_following = true
		_shown.unseen = 0
		_refresh_header()


# Only the frame takes the seat; the header keeps EventLogToggle, collapsed too.
func _apply_seat() -> void:
	if _seat < 0:
		_frame.theme_type_variation = _frame_type
		return
	var suffix: String = str(_seat % UiTokens.SEATS.size())
	_frame.theme_type_variation = StringName(_SEAT_FRAME_TYPE + suffix)


func _apply_open() -> void:
	_showing.visible = _is_open
	_scroll.visible = _is_open
	_frame.size_flags_vertical = (
			Control.SIZE_EXPAND_FILL if _is_open else Control.SIZE_SHRINK_END
	)
	_link_focus()
	if _is_open and _shown != null and _shown.is_following:
		_shown.unseen = 0
	_refresh_header()
	_notify_scroll_range()


# The header's text and the jump button: "Log · Hide" open, "› Log · the newest entry · View"
# collapsed; "↓ 3 new" while scrolled up with lines below.
func _refresh_header() -> void:
	if not is_node_ready():
		return
	var unseen: int = _shown.unseen if _shown != null else 0
	var parts: PackedStringArray = [title_text]
	if not _is_open:
		if not collapsed_mark.is_empty():
			parts[0] = "%s %s" % [collapsed_mark, title_text]
		var newest: String = _newest_text()
		if not newest.is_empty():
			parts.append(newest)
	parts.append(hide_text if _is_open else show_text)
	_toggle.text = separator.join(parts)
	_jump.visible = _is_open and not is_following() and unseen > 0
	if _jump.visible:
		_jump.text = jump_format % [unseen]


# The newest entry the filters show; empty for none.
func _newest_text() -> String:
	var nodes: Array[Control] = get_entry_nodes()
	for i: int in range(nodes.size() - 1, -1, -1):
		if nodes[i].visible:
			return _text_of(nodes[i])
	return ""


# Focus stays on the header every way (the arrows scroll the log instead, BattleController's
# EVENT_LOG stage).
func _link_focus() -> void:
	var buttons: Array[Button] = get_focusables()
	for i: int in buttons.size():
		var button: Button = buttons[i]
		var own: NodePath = button.get_path_to(button)
		button.focus_neighbor_left = button.get_path_to(buttons[i - 1])
		button.focus_neighbor_right = button.get_path_to(buttons[(i + 1) % buttons.size()])
		button.focus_neighbor_top = own
		button.focus_neighbor_bottom = own
		button.focus_previous = button.focus_neighbor_left
		button.focus_next = button.focus_neighbor_right


func _notify_scroll_range() -> void:
	var can: bool = can_scroll()
	if can != _could_scroll:
		_could_scroll = can
		scroll_range_changed.emit()


# A tracked map's fact played: written into its log, shown or not.
func _on_tracked_fact_played(fact: CombatFact, session: CombatSession) -> void:
	var history: MapHistory = _histories.get(session, null)
	if history == null:
		return
	for entry: EventLogWriter.Entry in history.writer.write(fact):
		_write(history, entry)


func _on_toggle_pressed() -> void:
	set_open(not _is_open)


func _on_jump_button_pressed() -> void:
	scroll_to_end()


# The filters changed: the shown map's lines follow now, a hidden map's when next shown.
func _on_filters_changed() -> void:
	_refresh_showing()
	if _shown != null:
		_apply_filters(_shown)
	_refresh_header()


# The settings in effect; null with no SaveService (a bare rig keeps the defaults).
func _settings() -> SettingsData:
	if not is_instance_valid(_save_service):
		return null
	return _save_service.get(&"settings") as SettingsData


# Takes the settings again when Apply replaced them since the last look: one reference compared a
# frame, as Motion does.
func _follow_settings() -> void:
	var settings: SettingsData = _settings()
	if settings != null and settings != _settings_seen:
		_take_settings(settings)


# Takes the start-open and filters of settings; null keeps the defaults (collapsed, every kind).
func _take_settings(settings: SettingsData) -> void:
	_settings_seen = settings
	if settings != null:
		is_open_at_start = settings.is_log_open_at_start
	_take_filters(settings)


# Shows the kinds settings name, every kind for null.
func _take_filters(settings: SettingsData) -> void:
	var is_changed: bool = false
	for kind: String in _KIND_GROUPS:
		var group: EventLogWriter.Group = _KIND_GROUPS[kind]
		var is_shown: bool = settings == null or settings.is_log_kind_shown(kind)
		if _shown_groups.get(group, true) != is_shown:
			_shown_groups[group] = is_shown
			is_changed = true
	if is_changed:
		_on_filters_changed()
	else:
		_refresh_showing()


# "Showing All · Change in Combat options", else the kinds shown in the log's order.
func _refresh_showing() -> void:
	if not is_node_ready():
		return
	var names: PackedStringArray = []
	for group: EventLogWriter.Group in EventLogWriter.GROUPS:
		if is_group_shown(group):
			var name: String = kind_names.get(group, "")
			names.append(name)
	var shown: String = ", ".join(names)
	if names.size() == EventLogWriter.GROUPS.size():
		shown = all_kinds_text
	elif names.is_empty():
		shown = no_kinds_text
	_showing.text = showing_format % [shown]


# The content grew or shrank: a map shown again goes back to its scroll; a following log keeps to
# the bottom.
func _on_scroll_bar_changed() -> void:
	if _restore_scroll >= 0:
		_scroll.scroll_vertical = _restore_scroll
	elif is_following():
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)
	_notify_scroll_range()


# Reaching the bottom always follows again; only the player's scroll stops following. While a
# map's scroll is restored, the bar's moves are the layout's and change nothing.
func _on_scroll_bar_value_changed(value: float) -> void:
	if _restore_scroll >= 0 or _shown == null:
		return
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	var is_at_bottom: bool = value >= bar.max_value - bar.page - 1.0
	if is_at_bottom:
		_shown.is_following = true
	elif _is_player_scroll:
		_shown.is_following = false
	elif _shown.is_following:
		_scroll.scroll_vertical = int(bar.max_value)
	if _shown.is_following:
		_shown.unseen = 0
	_refresh_header()


# The wheel, a pan or the bar under the mouse: the value change it makes is the player's. The
# signal comes before the control handles the event, so the flag is set in time.
func _on_player_scroll_input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventPanGesture:
		_is_player_scroll = true
		_restore_scroll = -1
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask != 0:
		_is_player_scroll = true
		_restore_scroll = -1


func _on_visibility_changed() -> void:
	_notify_scroll_range()


## One map's log as the [EventLog] keeps it, shown or not: its writer, its newest entries and
## their nodes in a container of its own, and where its view was left.
class MapHistory:
	extends RefCounted

	## The writer of this map's lines; it carries the exchange and turn it is in between facts.
	var writer: EventLogWriter = null

	## The handler on this map's [signal CombatBus.fact_played], kept so it can be let go.
	var on_played: Callable = Callable()

	## Each entry kept by [member EventLogWriter.Entry.id], its latest version.
	var entries: Dictionary[int, EventLogWriter.Entry] = {}

	## The ids kept, oldest first.
	var order: Array[int] = []

	## This map's entry nodes, in [member order]; shown while the map is.
	var container: VBoxContainer = null

	## Each kept entry's node by id: every id of [member order] once drawn.
	var nodes: Dictionary[int, Control] = {}

	## Lines added unseen: while the log was collapsed, or this map scrolled up.
	var unseen: int = 0

	## Whether this map's view sits at the newest line and follows new ones.
	var is_following: bool = true

	## Where this map's view was left, for its next show.[br]
	## [b]Units:[/b] pixels at the base size, down from the top.
	var scroll: int = 0

	## The filters' mask ([method EventLog.get_shown_mask]) its nodes were last shown under; the
	## log redraws them on showing when the filters changed since.
	var drawn_mask: int = 0

	## Keeps [param entry], in place of one with its id, else as the newest, dropping the oldest
	## past [param cap] and freeing its node.
	func record(entry: EventLogWriter.Entry, cap: int) -> void:
		if not entries.has(entry.id):
			order.append(entry.id)
		entries[entry.id] = entry
		while order.size() > cap:
			_free_node(order[0])
			entries.erase(order[0])
			order.remove_at(0)

	## Forgets every entry and frees its node; the writer goes on as it was.
	func forget() -> void:
		for id: int in order:
			_free_node(id)
		nodes.clear()
		entries.clear()
		order.clear()

	func _free_node(id: int) -> void:
		var node: Control = nodes.get(id, null)
		nodes.erase(id)
		if not is_instance_valid(node):
			return
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.queue_free()
