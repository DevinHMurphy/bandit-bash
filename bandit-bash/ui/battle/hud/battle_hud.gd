# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     battle_hud.gd
# Author:
# Created:  November 5, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name BattleHud
extends Control
## The battle screen's HUD frame (Godot_FE FR-UI-3 minus XP; HudScreen2): [TurnTrack] and
## [ObjectivePanel] down the left, the [EventLog]'s bar at its foot over the hidden debug [FactLog];
## the [RuneBar] row, [UnitPanel], [TerrainCard] and [TurnBar] down the right; between them
## [code]%MapArea[/code], the camera's frame ([member BattleView.map_area]), the only part that
## grows. Over the map float the [HeirloomBar], [SavedChip], [ViewingLabel], [PhaseBanner] and
## co-op [FastForwardWait]. The terrain card gives way while the right column can't hold it, and
## the column to the targeting panels while targeting docks ([method set_docked]); the map area
## keeps one size throughout. The [SwapWindow] tucks up while the pointer or cursor nears it.[br]
## [b]Reading only:[/b] [HudViewModel] views; it never changes combat state or input. Widgets
## redraw as the board settles ([signal BattleView.settled]); the tile info and unit panel follow
## the cursor and selection. Phase Start facts move the banner, turn and phase as they play; units
## landing from teammates get their own banner after. Teammates' maps take their owner's colour.
## @tutorial(Battle HUD): docs/design/ui-redesign/decisions.md

## The panels' theme type on a teammate's map, then the owner's seat (0 to 3): the
## panel with that seat's colour on its border ([code]battle_theme.tres[/code]). The [TurnTrack]
## takes it itself ([method TurnTrack.show_owner]).
const PANEL_SEAT_TYPE: String = "HudPanelSeat"

## Likewise for the panels' [code]HudHeading[/code] labels, in the seat's text colour.
const HEADING_SEAT_TYPE: String = "HudHeadingSeat"

# The headings' own type, which a heading takes back on the player's own map.
const _HEADING_TYPE: StringName = &"HudHeading"

const MotionScript = preload("res://scripts/autoload/motion.gd")

# The space between the swap window's foot and the wait line moved below it: the scene's gap
# between the wait line and the phase banner.
const _SWAP_GAP: float = 4.0

## The battle's hint bar, whose key drawing the [TurnBar]'s and [UnitPanel]'s key chips share.[br]
## [b]Unset:[/b] neither shows a key chip.
@export var hint_bar: ControlHintBar = null

var _session: CombatSession = null
var _controller: BattleController = null
var _view: BattleView = null

# The run whose heirlooms the bar shows, and the seat; null until bind_heirlooms().
var _campaign: CampaignSession = null
var _seat: int = -1

# The cursor tile and the unit the panels last drew; redrawn when either changes.
var _shown_tile: Vector2i = CombatFact.NO_TILE
var _shown_unit: String = ""

# The wait line's top as the scene places it, in HUD units; it shows there unless moved below the
# swap window.
var _wait_top: float = 0.0

# The viewing chip's top as the scene places it, in HUD units, likewise.
var _viewing_top: float = 0.0

# Whether targeting is docked now: the right column hidden, the panel host's column in its place.
var _is_docked: bool = false

# The tween easing a dock or undock; null when none plays.
var _dock_tween: Tween = null

# The seat whose map the player views, when a teammate's: the HUD shows its colours; -1 on the
# player's own map, in solo and while unbound.
var _owner_seat: int = -1

# The panels and HudHeading labels that take a map owner's colours, and each panel's own theme
# type, given back on the player's own map.
var _accent_panels: Dictionary[Control, StringName] = {}
var _accent_headings: Array[Label] = []

# Teammates' units that landed on the bound map since the last arrival banner, by sending seat,
# in the order they landed. They land in the ARRIVALS hook, before the Phase Start fact.
var _arrivals: Dictionary[int, PackedStringArray] = {}

@onready var _right_column: VBoxContainer = $RightColumn
@onready var _turn_track: TurnTrack = %TurnTrack
@onready var _objective: ObjectivePanel = %ObjectivePanel
@onready var _terrain_card: TerrainCard = %TerrainCard
@onready var _unit_panel: UnitPanel = %UnitPanel
@onready var _rune_bar: RuneBar = %RuneBar
@onready var _turn_bar: TurnBar = %TurnBar
@onready var _fact_log: FactLog = %FactLog
@onready var _event_log: EventLog = %EventLog
@onready var _banner: PhaseBanner = %PhaseBanner
@onready var _map_area: Control = %MapArea
@onready var _heirloom_bar: HeirloomBar = %HeirloomBar
@onready var _saved_chip: SavedChip = %SavedChip
@onready var _fast_forward_wait: FastForwardWait = %FastForwardWait
@onready var _viewing: ViewingLabel = %ViewingLabel


func _ready() -> void:
	_wait_top = _fast_forward_wait.offset_top
	_viewing_top = _viewing.offset_top
	_right_column.sort_children.connect(_on_right_column_sort_children)
	_turn_bar.hints = hint_bar
	_unit_panel.hints = hint_bar
	_objective.hints = hint_bar
	_accent_headings.append(_turn_track.get_heading_label())
	for panel: Control in [_objective, _terrain_card]:
		_accent_panels[panel] = panel.theme_type_variation
		for found: Node in panel.find_children("*", "Label", true, false):
			var label: Label = found as Label
			if label != null and label.theme_type_variation == _HEADING_TYPE:
				_accent_headings.append(label)
	_show_widgets(false)


func _exit_tree() -> void:
	unbind()


func _process(_delta: float) -> void:
	if _session == null or not is_instance_valid(_view):
		return
	# Read during playback too, when a hold matters most.
	var waits: PackedInt32Array = []
	if is_instance_valid(_controller):
		waits = _controller.get_forward_waits()
	_fast_forward_wait.show_waits(waits)
	_place_under_swap(_fast_forward_wait, _wait_top)
	_place_under_swap(_viewing, _viewing_top)
	_tuck_swap()
	# The banner's fades keep the board's pace: the game speed, and held fast-forward.
	_banner.set_speed_scale(_view.time_scale())
	set_docked(is_instance_valid(_controller) and _controller.is_docked())
	if not _view.is_settled():
		return
	# The unit panel holds its unit while the mouse is over it, so its Details button is reachable.
	if _unit_panel.is_mouse_over():
		return
	var tile: Vector2i = _cursor_tile()
	if tile != _shown_tile or _unit_to_show(tile) != _shown_unit:
		_draw_cursor()


## Draws [param session] (the map [param view] shows and [param controller] takes input on) and
## shows the widgets, in its owner's colours when it is a teammate's map
## ([method CampaignLink.local_coop_seat] has no units there). Binding again replaces it.
func bind(session: CombatSession, controller: BattleController, view: BattleView) -> void:
	unbind()
	if session == null:
		return
	_session = session
	_controller = controller
	_view = view
	_turn_bar.hold_source = controller
	_session.batch_resolved.connect(_on_session_batch_resolved)
	_session.bus.flow.phase_started.connect(_on_flow_phase_started)
	_session.bus.unit.spawned.connect(_on_unit_spawned)
	if is_instance_valid(_view):
		_view.settled.connect(_on_view_settled)
		_view.darkness_phase_started.connect(_on_view_darkness_phase_started)
	_fact_log.clear()
	_event_log.bind(session)
	_heirloom_bar.bind(session)
	_show_widgets(true)
	_show_owner(_owner_of_viewed())
	refresh()


## Shows seat [param seat]'s heirlooms and curses of [param campaign], the run the bound battle
## belongs to, on the heirloom bar, from the battle's live effects
## ([method HeirloomViewModel.for_battle]); null: none show. Call after [method bind]; unbinding
## forgets it.
func bind_heirlooms(campaign: CampaignSession, seat: int) -> void:
	_campaign = campaign
	_seat = seat
	_show_heirlooms()
	# The run names the co-op encounter, whose sends the turn panel shows.
	if _session != null:
		_turn_track.show_track(HudViewModel.track_view(_session, _encounter()))


## Stops drawing and hides the widgets. Does nothing when nothing is bound.
func unbind() -> void:
	if _session == null:
		return
	if _session.batch_resolved.is_connected(_on_session_batch_resolved):
		_session.batch_resolved.disconnect(_on_session_batch_resolved)
	if _session.bus.flow.phase_started.is_connected(_on_flow_phase_started):
		_session.bus.flow.phase_started.disconnect(_on_flow_phase_started)
	if _session.bus.unit.spawned.is_connected(_on_unit_spawned):
		_session.bus.unit.spawned.disconnect(_on_unit_spawned)
	_arrivals.clear()
	if is_instance_valid(_view) and _view.settled.is_connected(_on_view_settled):
		_view.settled.disconnect(_on_view_settled)
	if (
			is_instance_valid(_view)
			and _view.darkness_phase_started.is_connected(_on_view_darkness_phase_started)
	):
		_view.darkness_phase_started.disconnect(_on_view_darkness_phase_started)
	if is_instance_valid(_view):
		_view.show_objective(null)
	_event_log.unbind()
	_heirloom_bar.unbind()
	_turn_bar.hold_source = null
	_turn_track.show_phase(TurnTrack.Phase.NONE)
	_session = null
	_controller = null
	_view = null
	_campaign = null
	_seat = -1
	_show_heirlooms()
	_show_owner(-1)
	_show_widgets(false)
	set_docked(false)


## Docks targeting while [param is_docked]: the right column fades out and the [PanelHost]'s
## column fades in in its place, both 330 wide at the screen's right; undocked, the right column
## comes back. The map area never moves, so the camera keeps its frame. Both fade over Motion's
## Panel token with the Move ease, or its reduced fade under reduced motion; while instant (or with
## no Motion) it all happens here. [method _process] follows [method BattleController.is_docked];
## tests call it to stand for a frame.
func set_docked(is_docked: bool) -> void:
	if _is_docked == is_docked:
		return
	_is_docked = is_docked
	if _dock_tween != null and _dock_tween.is_valid():
		_dock_tween.kill()
	_dock_tween = null
	var host: Control = _panel_host()
	var motion: Node = get_node_or_null(^"/root/Motion") if is_inside_tree() else null
	if motion == null or motion.get(&"instant") == true:
		_end_dock(is_docked, host)
		return
	var duration: MotionScript.Duration = (
			MotionScript.REDUCED_DURATION if motion.get(&"reduced") == true
			else MotionScript.Duration.PANEL
	)
	var length: float = motion.call(&"seconds", duration)
	_right_column.visible = true
	if not is_docked:
		_right_column.modulate.a = 0.0
	_dock_tween = motion.call(&"tween", self) as Tween
	_dock_tween.set_parallel(true)
	motion.call(&"apply_ease", _dock_tween.tween_property(
			_right_column, ^"modulate:a", 0.0 if is_docked else 1.0, length
	), MotionScript.Ease.MOVE)
	if host != null:
		if is_docked:
			host.modulate.a = 0.0
		motion.call(&"apply_ease", _dock_tween.tween_property(
				host, ^"modulate:a", 1.0 if is_docked else 0.0, length
		), MotionScript.Ease.MOVE)
	_dock_tween.chain().tween_callback(_end_dock.bind(is_docked, host))


## Whether targeting is docked now ([method set_docked]).
func is_docked() -> bool:
	return _is_docked


## The tween easing the dock or undock now; null when none plays. For tests.
func get_dock_tween() -> Tween:
	if _dock_tween != null and not _dock_tween.is_valid():
		_dock_tween = null
	return _dock_tween


## The right column, which fades as targeting docks, for tests.
func get_right_column() -> Control:
	return _right_column


## Redraws every widget from the session as it stands. [signal BattleView.settled] calls it; tests
## call it to stand for a settle.
func refresh() -> void:
	if _session == null:
		return
	_turn_track.show_track(HudViewModel.track_view(_session, _encounter()))
	_turn_track.show_phase(_settled_phase())
	var objective: HudViewModel.ObjectiveView = HudViewModel.objective_view(_session)
	_objective.show_view(objective)
	_objective.show_find(not ObjectiveFinder.targets(_session).is_empty())
	if is_instance_valid(_view):
		_view.show_objective(objective)
	_show_heirlooms()
	_draw_cursor()
	_apply_owner_colours()


## Shows the battle's end on the banner ([method PhaseBanner.show_result]): victory when
## [param is_won], else defeat. [BattleScreen] calls it before the route to Results.
func show_result(is_won: bool) -> void:
	_banner.show_result(is_won)


## The empty area the map is framed in, for [member BattleView.map_area].
func get_map_area() -> Control:
	return _map_area


## The turn track, for tests.
func get_turn_track() -> TurnTrack:
	return _turn_track


## The objective, for tests.
func get_objective() -> ObjectivePanel:
	return _objective


## End Turn: [BattleController] says when it can be pressed and what its line reads.
func get_turn_bar() -> TurnBar:
	return _turn_bar


## The rune bar: [BattleController] draws and takes its input.
func get_rune_bar() -> RuneBar:
	return _rune_bar


## The save indicator's chip, for tests and captures.
func get_saved_chip() -> SavedChip:
	return _saved_chip


## The terrain card, for tests.
func get_terrain_card() -> TerrainCard:
	return _terrain_card


## The unit panel, for tests.
func get_unit_panel() -> UnitPanel:
	return _unit_panel


## The debug fact log, hidden unless [BattleScreen] shows it with the save debug panel.
func get_fact_log() -> FactLog:
	return _fact_log


## The event log: [BattleController] takes its input, [BattleScreen] adds its resume note.
func get_event_log() -> EventLog:
	return _event_log


## The phase banner, for tests.
func get_phase_banner() -> PhaseBanner:
	return _banner


## The heirloom bar: [BattleController] takes its input; tests read it.
func get_heirloom_bar() -> HeirloomBar:
	return _heirloom_bar


## Who a held co-op fast-forward waits for, for tests and captures.
func get_fast_forward_wait() -> FastForwardWait:
	return _fast_forward_wait


## The "Viewing <name>'s map" chip, for tests and captures.
func get_viewing_label() -> ViewingLabel:
	return _viewing


## The seat whose colours the HUD shows, the owner of the teammate's map viewed; -1 on the
## player's own map, in solo and while unbound.
func get_owner_seat() -> int:
	return _owner_seat


# The dock's end state: the right column hidden while docked, both columns fully shown.
func _end_dock(is_docked: bool, host: Control) -> void:
	_dock_tween = null
	_right_column.visible = not is_docked
	_right_column.modulate.a = 1.0
	if is_instance_valid(host):
		host.modulate.a = 1.0
	if not is_docked:
		_right_column.queue_sort()


# The controller's panel host, whose column stands in for the right column while docked; null
# while unbound or with none set.
func _panel_host() -> Control:
	if not is_instance_valid(_controller):
		return null
	return _controller.panel_host


# The bar from the battle's live effects, once bind_heirlooms() named the run; empty otherwise.
func _show_heirlooms() -> void:
	_heirloom_bar.show_views(HeirloomViewModel.for_battle(_campaign, _session, _seat))


# A top strip control (the wait line, the viewing chip), while shown, at its scene place
# (scene_top), or below the swap window while that is open: the swap window fills the strip's
# middle and is drawn over the HUD.
func _place_under_swap(control: Control, scene_top: float) -> void:
	if not control.visible:
		return
	var top: float = scene_top
	var swap: SwapWindow = _controller.swap_window if is_instance_valid(_controller) else null
	# Open, tucked or not: the line stays put while the window slides up and back.
	if swap != null and swap.is_open() and is_visible_in_tree():
		var swap_foot: float = swap.get_home_rect().end.y - get_global_rect().position.y
		# Below the swap window, over the map area's top edge: the top strip holds only one of
		# them, and the opening swap is brief.
		top = maxf(top, swap_foot + _SWAP_GAP)
	if control.position.y != top:
		control.position.y = top


# Tucks the swap window up out of the map while the pointer or the tile cursor is near its home,
# and brings it back once neither is.
func _tuck_swap() -> void:
	var swap: SwapWindow = _controller.swap_window if is_instance_valid(_controller) else null
	if swap == null:
		return
	if not swap.is_open() or not is_visible_in_tree():
		swap.set_tucked(false)
		return
	var tile: Vector2i = _cursor_tile()
	var rig: CameraRig = _view.get_camera_rig()
	var near: Rect2 = swap.get_home_rect()
	var cursor: Rect2 = Rect2()
	if rig != null and tile != CombatFact.NO_TILE:
		var to_screen: Transform2D = rig.board_to_screen()
		var centre: Vector2 = to_screen * _view.to_global(_view.tile_to_position(tile))
		var corner: Vector2 = to_screen * _view.to_global(
				_view.tile_to_position(tile + Vector2i.ONE)
		)
		var tile_size: Vector2 = (corner - centre).abs()
		cursor = Rect2(centre - tile_size * 0.5, tile_size)
		# ASSUMPTION: (P24 619) near is within one on-screen tile of the window's home.
		near = near.grow_individual(tile_size.x, 0.0, tile_size.x, tile_size.y)
	var is_near: bool = near.has_point(get_global_mouse_position()) or (
			_view.get_cursor() != null and _view.get_cursor().visible and near.intersects(cursor)
	)
	swap.set_tucked(is_near, _map_area.get_global_rect().position.y)


# The seat owning the map shown when it is a teammate's: this machine's co-op seat has no units
# there; -1 for its own map, in solo and with no session.
func _owner_of_viewed() -> int:
	var viewer: int = CampaignLink.local_coop_seat()
	if _session == null or viewer < 0 or _session.seats.is_empty():
		return -1
	if _session.seats.has(viewer):
		return -1
	return CoopViewModel.owner_of(_session)


# Shows seat's colours (a teammate's map) or the HUD's own (-1): the chip, the panels, headings and
# the event log's frame, which the log draws itself.
func _show_owner(seat: int) -> void:
	_owner_seat = seat
	_viewing.show_owner(seat)
	# The HUD reaches the log's frame through EventLog.show_seat, never the log's nodes.
	_event_log.show_seat(seat)
	_turn_track.show_owner(seat)
	_apply_owner_colours()


# Gives the panels and headings the owner's seat types, or their own back. A heading
# of another type than HudHeading or a seat's keeps it.
func _apply_owner_colours() -> void:
	var suffix: String = ""
	if _owner_seat >= 0:
		suffix = str(_owner_seat % UiTokens.SEATS.size())
	for panel: Control in _accent_panels:
		var own_type: StringName = _accent_panels[panel]
		panel.theme_type_variation = (
				own_type if suffix.is_empty() else StringName(PANEL_SEAT_TYPE + suffix)
		)
	for heading: Label in _accent_headings:
		var shown: String = heading.theme_type_variation
		if shown != _HEADING_TYPE and not shown.begins_with(HEADING_SEAT_TYPE):
			continue
		heading.theme_type_variation = (
				_HEADING_TYPE if suffix.is_empty() else StringName(HEADING_SEAT_TYPE + suffix)
		)


# The terrain card and unit panel for the cursor's tile.
func _draw_cursor() -> void:
	var tile: Vector2i = _cursor_tile()
	_shown_tile = tile
	_shown_unit = _unit_to_show(tile)
	if tile == CombatFact.NO_TILE:
		_terrain_card.show_tile(null)
	else:
		_terrain_card.show_tile(HudViewModel.tile_view(_session, tile))
	_unit_panel.show_unit(HudViewModel.unit_view(_session, _shown_unit))


# Hides the terrain card while the right column can't hold it in its room, and shows it again
# once it can, so the column never grows over the hint bar below: at 1280×720 a tall unit panel,
# the rune row and a card with a hint and a door's warning may not fit together. The card gives
# way: the unit panel names its occupant, and the forecast counts its terrain. Run on the column's
# sort, which sizes the panels; their own sorts, which size their lines, come later in the frame,
# so it lays them out first.
func _fit_right_column() -> void:
	var view: HudViewModel.TileView = _terrain_card.get_view()
	if _session == null or view == null or not view.is_on_map:
		return
	_lay_out_panels()
	var needed: float = _right_column.get_combined_minimum_size().y
	if not _terrain_card.visible:
		needed += (
				_terrain_card.get_combined_minimum_size().y
				+ _right_column.get_theme_constant(&"separation")
		)
	var fits: bool = needed <= _right_column_room()
	if _terrain_card.visible != fits:
		_terrain_card.visible = fits
		# The column's sort is still under way, which drops the one this change asks for.
		_right_column.queue_sort.call_deferred()


# Sorts the right column's panels, parents first, and drops each control's measured size, so a
# wrapped label is next measured at the width its panel gives it. Without it a line shown for the
# first time measures as if one glyph wide, and a hidden card, never sorted, keeps that height and
# never shows again.
func _lay_out_panels() -> void:
	for found: Node in _right_column.find_children("*", "Control", true, false):
		var control: Control = found as Control
		if control is Container:
			control.notification(Container.NOTIFICATION_SORT_CHILDREN)
		control.update_minimum_size()


# The right column's height as its anchors and offsets place it in the HUD, before any growth.
func _right_column_room() -> float:
	var anchored: float = size.y * (_right_column.anchor_bottom - _right_column.anchor_top)
	return anchored + _right_column.offset_bottom - _right_column.offset_top


# The co-op encounter the bound battle belongs to, whose sends the turn panel names; null in solo
# and before bind_heirlooms() names the run.
func _encounter() -> CombatEncounter:
	return _campaign.encounter if _campaign != null else null


func _cursor_tile() -> Vector2i:
	if not is_instance_valid(_controller):
		return CombatFact.NO_TILE
	return _controller.get_cursor_tile()


# The unit under tile, else the selected one; empty for none.
func _unit_to_show(tile: Vector2i) -> String:
	# ASSUMPTION: question 11's "the selected or hovered unit" read as hovered first, as Fire
	# Emblem's footer follows the cursor; the selected unit shows when the cursor is on no unit.
	if tile != CombatFact.NO_TILE:
		var occupant: String = _session.state.occupant_at(tile)
		if not occupant.is_empty():
			return occupant
	if is_instance_valid(_controller):
		return _controller.get_selected_unit()
	return ""


# The fact log is only hidden here: BattleScreen shows it with the save debug panel.
func _show_widgets(is_shown: bool) -> void:
	var widgets: Array[Control] = [
		_turn_track, _objective, _terrain_card, _unit_panel, _event_log,
	]
	for widget: Control in widgets:
		widget.visible = is_shown
	if not is_shown:
		# Arrivals waiting belong to the map unbound.
		_banner.clear()
		_fact_log.visible = false
		_fast_forward_wait.show_waits(PackedInt32Array())
		_viewing.show_owner(-1)


# Arrivals with no Phase Start after them (a tool's delivery) show once the board settles.
func _on_view_settled() -> void:
	refresh()
	_show_arrivals()


# Shows the arrival banner for each seat whose units landed since the last, lowest seat first,
# each after the banner before it ([method PhaseBanner.show_arrival]).
func _show_arrivals() -> void:
	if _arrivals.is_empty():
		return
	var senders: Array[int] = []
	for seat: int in _arrivals:
		senders.append(seat)
	senders.sort()
	var viewer: int = CampaignLink.local_coop_seat()
	for seat: int in senders:
		var texts: PackedStringArray = CoopViewModel.arrival_texts(
				_session, seat, _arrivals[seat], viewer
		)
		_banner.show_arrival(seat, texts[0], texts[1])
	_arrivals.clear()


# A redraw, a panel's new height or a resize: the fit's measures are fresh only now.
func _on_right_column_sort_children() -> void:
	_fit_right_column()


func _on_view_darkness_phase_started(_turn: int) -> void:
	_banner.show_darkness()
	_turn_track.show_phase(TurnTrack.Phase.DARKNESS)


func _on_session_batch_resolved(batch: CombatSession.FactBatch) -> void:
	_fact_log.add_line(_session.describe_batch(batch))


# Played as the fact's turn comes, so the counter changes with the banner, not before.
func _on_flow_phase_started(fact: CombatFact) -> void:
	# ASSUMPTION: "phase banners at each phase change" are a side's Phase Start (Player Phase,
	# Enemy Phase), as Godot_FE's turn banners; the vision's per-unit and per-combat windows (Unit
	# Turn Start, Before Combat, ...) get none, as a banner would flash over every exchange.
	_banner.show_phase(fact.side, fact.amount)
	# Units landed in this Phase Start's ARRIVALS hook: their banner waits for the phase's.
	_show_arrivals()
	_turn_track.show_track(_track_at(fact.amount))
	_turn_track.show_phase(_phase_of(fact.side))
	_apply_owner_colours()


# ASSUMPTION: (P24 561) a landing is the receiving map's UNIT_SPAWNED of a teammate's unit, as it
# plays on the viewed map; one banner per sending seat, queued after the phase banner, never
# stacked over it.
func _on_unit_spawned(fact: CombatFact) -> void:
	if not CoopViewModel.is_landing(_session, fact.actor_id):
		return
	var seat: int = _session.state.seat_of(fact.actor_id)
	# Read, append and store: a packed array read from a dictionary is a copy.
	var landed: PackedStringArray = _arrivals.get(seat, PackedStringArray())
	landed.append(fact.actor_id)
	_arrivals[seat] = landed


# The track as it stood at turn, while playback lags the state: its counters move back by the
# turns the state has run ahead.
func _track_at(turn: int) -> HudViewModel.TrackView:
	var track: HudViewModel.TrackView = HudViewModel.track_view(_session, _encounter())
	var ahead: int = track.turn - turn
	track.turn = turn
	if track.darkness.is_coming:
		track.darkness.turns += ahead
	if track.is_hold():
		track.turns_to_hold += ahead
	return track


# The phase the settled state stands in: none once the battle is over; the darkness's while the
# enemy's has ended into it, as the state still names the enemy then.
func _settled_phase() -> TurnTrack.Phase:
	if _session.is_finished:
		return TurnTrack.Phase.NONE
	var phase: TurnTrack.Phase = _phase_of(_session.state.phase_side)
	if phase == TurnTrack.Phase.ENEMY and _turn_track.get_phase() == TurnTrack.Phase.DARKNESS:
		return TurnTrack.Phase.DARKNESS
	return phase


func _phase_of(side: CombatFact.CombatSide) -> TurnTrack.Phase:
	match side:
		CombatFact.CombatSide.PLAYER:
			return TurnTrack.Phase.PLAYER
		CombatFact.CombatSide.ENEMY:
			return TurnTrack.Phase.ENEMY
	return TurnTrack.Phase.NONE
