# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_info_layer.gd
# Author:
# Created:  November 6, 2026
# Modified: December 1, 2026
# ==============================================================================

class_name UnitInfoLayer
extends CanvasLayer
## The screen-space layer above the board (layer 1, under the HUD's 2) that holds each unit's
## [UnitInfo] and keeps it on its [UnitToken] through the camera, crisp at any zoom. [BattleView]
## adds an info per token ([method add_info]) and calls [method follow] when the camera or a token
## can have moved; an info follows its token's fade and is freed with it.[br]
## [b]Pop-ups[/b] (the [DamageNumber]s, [method add_popup]) stay on the board point they rose
## from, stacked per unit, above every info, and outlive their unit's info.[br]
## [b]Modifiers[/b] (RF-063): bound to the board's session ([method bind]), it gives each token
## its active modifiers ([ModifierViewModel]) as the facts play: timed ones as their facts play,
## and all of them re-read once playback has caught up, so the row is never ahead of the board.
## The mouse over an icon shows its [GameTooltip]; nothing here takes the mouse.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

## The info placed for each unit ([UnitInfo]).[br]
## [b]Unset:[/b] no unit shows bars, numbers or icons, and an error is reported per token.
@export var info_scene: PackedScene = null

## Where an info sits from its unit's centre on screen, at scale 1.0; it scales with the info.[br]
## [b]Units:[/b] screen pixels. [b](0, 0):[/b] the info's origin on the unit's centre.
@export var unit_offset: Vector2 = Vector2.ZERO

## The smallest scale an info is drawn at as the camera zooms out; with [member max_scale] it
## clamps the camera's zoom, so 1.0 for both keeps every info at its authored size.[br]
## [b]1.0:[/b] one screen pixel per pixel of the info scene.
@export_range(0.1, 8.0, 0.05) var min_scale: float = 1.0

## The largest scale an info is drawn at as the camera zooms in (see [member min_scale]).[br]
## [b]1.0:[/b] one screen pixel per pixel of the info scene.
@export_range(0.1, 8.0, 0.05) var max_scale: float = 1.0

# ASSUMPTION: no basis in Godot_FE (its numbers overlapped); 32, on the 4-unit grid, so a 28-unit
# number under the "Exposed" chip doesn't touch it (28 did, in the captures).
## How far apart a unit's stacked pop-ups sit ([method add_popup]): each new one pushes the ones
## still showing up by this much.[br]
## [b]Units:[/b] screen pixels at info scale 1.0. [b]0.0:[/b] pop-ups don't stack.
@export_range(0.0, 128.0, 1.0) var popup_row_height: float = 32.0

# ASSUMPTION: measured from damage_number.tscn: its label ends 6 above its point, stands 41 tall at
# the Critical's size and rises 24; change it with that scene's layout or rise.
## How far above its point a pop-up may draw at most, its rise included. A unit's stack whose top
## row would pass the screen's top edge moves down by the difference, rows kept apart.[br]
## [b]Units:[/b] screen pixels at info scale 1.0. [b]0.0:[/b] stacks are never moved.
@export_range(0.0, 256.0, 1.0) var popup_reach: float = 72.0

## Which glyph each modifier's source shows ([ModifierGlyphTable]).[br]
## [b]Unset:[/b] the game's table ([constant ModifierGlyphTable.DEFAULT_PATH]) is loaded at
## [method bind].
@export var glyph_table: ModifierGlyphTable = null

## The space between a modifier icon's bottom edge and its tooltip, as the heirloom bar's.[br]
## [b]Units:[/b] screen pixels. [b]0.0:[/b] the tooltip touches the icon.
@export_range(0.0, 32.0, 1.0) var tooltip_gap: float = 4.0

## Added to a modifier tooltip's footer when the unit holds several from one source:
## [code]%d[/code] how many.[br]
## [b]Empty:[/b] stacks read as one.
@export var stack_format: String = " ×%d"

# Each unit's info and the token it follows, by unit id.
var _infos: Dictionary[String, UnitInfo] = {}
var _tokens: Dictionary[String, UnitToken] = {}

# The board-to-screen transform of the last follow().
var _to_screen: Transform2D = Transform2D.IDENTITY

# Each live pop-up and, at the same index, the board point it rose from, its stack's key (empty:
# none) and its row in that stack (0 the newest).
var _popups: Array[Node2D] = []
var _popup_points: PackedVector2Array = []
var _popup_keys: PackedStringArray = []
var _popup_rows: PackedInt32Array = []

# The session whose modifiers the tokens show; null while unbound.
var _session: CombatSession = null

# The icon the modifier tooltip describes and the row it sits in; null while the tip is hidden.
var _pointed: ModifierIcon = null
var _held_row: ModifierRow = null

# On its own canvas layer, 4: above the HUD's 2 and the unit detail's 3, so neither cuts it off,
# and below the skip fade's 5. It hides on any press, so it never stays over a panel a key opens.
@onready var _tip: GameTooltip = %ModifierTip


func _ready() -> void:
	_tip.visible = false
	_tip.resized.connect(_place_tip)


func _exit_tree() -> void:
	unbind()


# Reads the mouse without taking it, so the board's clicks and hover go on underneath. Any press
# (a key, a button, a click) hides the tooltip: what it opens may cover the icon.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_point_at_mouse()
	elif event.is_pressed() and not event.is_echo() and _tip.visible:
		_hide_tip()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_hide_tip()


## Places an info for [param token], the token of [param unit_id], links it as the token's
## [member UnitToken.info] and puts it over the token. The info is freed when the token leaves the
## tree. With no facts left to play, the token's modifiers are read now; mid-playback (a unit
## spawned) they come with the facts. Returns it; null when [member info_scene] is unset.
func add_info(unit_id: String, token: UnitToken) -> UnitInfo:
	if info_scene == null:
		push_error("UnitInfoLayer: no info scene set")
		return null
	remove_info(unit_id)
	var info: UnitInfo = info_scene.instantiate()
	add_child(info)
	token.info = info
	_infos[unit_id] = info
	_tokens[unit_id] = token
	token.tree_exiting.connect(_on_token_tree_exiting.bind(unit_id, token), CONNECT_ONE_SHOT)
	_place(unit_id, info_scale())
	_adopt_board_session()
	if _session != null and _session.playback.pending() == 0:
		_read_modifiers(unit_id)
		_repoint()
	return info


## Frees [param unit_id]'s info, if it has one.
func remove_info(unit_id: String) -> void:
	var info: UnitInfo = _infos.get(unit_id, null)
	_infos.erase(unit_id)
	_tokens.erase(unit_id)
	if is_instance_valid(info):
		if is_instance_valid(_pointed) and info.is_ancestor_of(_pointed):
			_hide_tip()
		remove_child(info)
		info.queue_free()


## Follows [param session]'s modifier facts from now on, giving each token its modifiers as they
## play ([method UnitToken.show_modifiers]). Binding again replaces the session followed.
## [BattleView]'s own bind leads here through [method add_info] ([method _adopt_board_session]).
func bind(session: CombatSession) -> void:
	unbind()
	if session == null:
		return
	_session = session
	if glyph_table == null:
		glyph_table = ModifierGlyphTable.load_default()
	for link: Array in _bus_links(session.bus):
		var played: Signal = link[0]
		played.connect(link[1] as Callable)


## Stops following the bound session's facts; the modifiers shown stay. Does nothing unbound.
func unbind() -> void:
	if _session == null:
		return
	for link: Array in _bus_links(_session.bus):
		var played: Signal = link[0]
		var handler: Callable = link[1]
		if played.is_connected(handler):
			played.disconnect(handler)
	_session = null


## The session whose modifiers the tokens show; null while unbound.
func get_session() -> CombatSession:
	return _session


## Reads every token's modifiers from the bound session as it is now. Called when no fact is left
## to play, when the session and the board agree; does nothing unbound.
func refresh_modifiers() -> void:
	for unit_id: String in _tokens:
		_read_modifiers(unit_id)
	_repoint()


## The modifier icon whose tooltip shows; null while none does.
func get_pointed_icon() -> ModifierIcon:
	return _pointed if is_instance_valid(_pointed) and _tip.visible else null


## The modifier tooltip, for tests and captures.
func get_tip() -> GameTooltip:
	return _tip


## Shows [param icon]'s tooltip under it, as the mouse over it does; null hides it. For tests and
## captures, which have no mouse.
func point_at(icon: ModifierIcon) -> void:
	if icon == null or icon.view == null:
		_hide_tip()
		return
	_pointed = icon
	_hold_row(_row_of(icon))
	var view: ModifierViewModel = icon.view
	var footer: String = view.change_text()
	if view.count > 1 and not stack_format.is_empty():
		footer += stack_format % [view.count]
	_tip.show_tip(view.name, view.marked_text, footer)
	_tip.visible = true
	_place_tip()
	# The mouse can't reach the tooltip, so its keywords' tooltips show with it, as the heirloom
	# bar's do; the tooltip refits a frame later when its text wraps, so it is placed again then.
	_tip.get_body().show_all_keywords()
	_place_tip.call_deferred()


## Frees every info and pop-up, hides the modifier tooltip and stops following the session: the
## board is rebuilding, and [method add_info] binds the board's session again.
func clear() -> void:
	_hide_tip()
	unbind()
	for unit_id: String in _infos.keys():
		remove_info(unit_id)
	for popup: Node2D in _popups:
		if is_instance_valid(popup):
			popup.queue_free()
	_popups.clear()
	_popup_points.clear()
	_popup_keys.clear()
	_popup_rows.clear()


## Adds [param popup], a pop-up such as a [DamageNumber], over [param board_point] (a point on the
## board in its global coordinates, such as a token's [member Node2D.global_position]), scaled as
## the infos are, and keeps it there through each [method follow] until it frees itself. Pop-ups
## sharing a [param stack_key] (a unit id) stack: the new one takes the bottom row and pushes the
## live ones up by [member popup_row_height]; one [param is_beside] the newest shares its row. Its
## scene's [member CanvasItem.z_index] must be above the infos' 0.
func add_popup(
		popup: Node2D, board_point: Vector2, stack_key: String = "", is_beside: bool = false,
) -> void:
	_drop_freed_popups()
	if not stack_key.is_empty() and not is_beside:
		for index: int in _popups.size():
			if _popup_keys[index] == stack_key:
				_popup_rows[index] += 1
	add_child(popup)
	_popups.append(popup)
	_popup_points.append(board_point)
	_popup_keys.append(stack_key)
	_popup_rows.append(0)
	var scale_now: float = info_scale()
	for index: int in _popups.size():
		_place_popup(index, scale_now)


## The pop-ups still on the layer, oldest first.
func get_popups() -> Array[Node2D]:
	var live: Array[Node2D] = []
	for popup: Node2D in _popups:
		if is_instance_valid(popup) and not popup.is_queued_for_deletion():
			live.append(popup)
	return live


## [param popup]'s row in its stack, 0 the newest; -1 when the layer doesn't hold it.
func popup_row_of(popup: Node2D) -> int:
	var index: int = _popups.find(popup)
	return -1 if index < 0 else _popup_rows[index]


## Puts every info over its token, as [param to_screen] (the camera's board-to-screen transform,
## [method CameraRig.board_to_screen]) draws the token, scaled as [method info_scale] says,
## with its token's fade; and every pop-up over its board point, dropping those that freed
## themselves. Writes only what changed.
func follow(to_screen: Transform2D) -> void:
	_to_screen = to_screen
	var scale_now: float = info_scale()
	for unit_id: String in _infos:
		_place(unit_id, scale_now)
	var index: int = 0
	while index < _popups.size():
		var popup: Node2D = _popups[index]
		if not is_instance_valid(popup) or popup.is_queued_for_deletion():
			_remove_popup_at(index)
			continue
		_place_popup(index, scale_now)
		index += 1


## The scale infos are drawn at now: the camera's zoom clamped to [member min_scale] and
## [member max_scale].
func info_scale() -> float:
	return clampf(_to_screen.get_scale().x, min_scale, max_scale)


## Where [param unit_id]'s info should be on screen now: its token's centre through the last
## [method follow]'s transform, plus [member unit_offset]. [constant Vector2.INF] with no token.
func screen_point_of(unit_id: String) -> Vector2:
	var token: UnitToken = _tokens.get(unit_id, null)
	if not is_instance_valid(token):
		return Vector2.INF
	return _to_screen * token.global_position + unit_offset * info_scale()


## [param unit_id]'s info; null when it has none.
func info_of(unit_id: String) -> UnitInfo:
	return _infos.get(unit_id, null)


## How many infos the layer holds.
func info_count() -> int:
	return _infos.size()


# Binds the session of the BattleView holding this layer, when it draws one this layer doesn't
# follow yet. BattleView sets its session before it places tokens, so the first add_info() of a
# bind finds it.
# NOTE: the layer reaches up to its BattleView until BattleView.bind() binds it itself (after MP15);
# a one-line _info_layer.bind(session) in BattleView.bind() would replace this.
func _adopt_board_session() -> void:
	var board: BattleView = get_parent() as BattleView
	if board == null:
		return
	var session: CombatSession = board.get_session()
	if session != null and session != _session:
		bind(session)


# unit_id's modifiers read from the bound session now, onto its token.
func _read_modifiers(unit_id: String) -> void:
	var token: UnitToken = _tokens.get(unit_id, null)
	if _session == null or not is_instance_valid(token):
		return
	token.show_modifiers(ModifierViewModel.read_unit(_session, unit_id, glyph_table))


# Each bus signal the layer follows, with its handler.
func _bus_links(bus: CombatBus) -> Array[Array]:
	var links: Array[Array] = [
		[bus.effect.modifier_gained, _on_effect_modifier_gained],
		[bus.effect.modifier_expired, _on_effect_modifier_expired],
		[bus.fact_played, _on_fact_played],
	]
	return links


# The icon under the mouse gets the tooltip; nothing does while the mouse is over a control that
# takes it (a HUD panel, a pop-up), or over no icon.
func _point_at_mouse() -> void:
	var hovered: ModifierIcon = null
	if not _is_mouse_over_gui():
		for unit_id: String in _infos:
			var info: UnitInfo = _infos[unit_id]
			if is_instance_valid(info) and info.is_visible_in_tree():
				hovered = info.get_modifier_row().icon_under_mouse()
			if hovered != null:
				break
	if hovered == _pointed and _tip.visible:
		return
	point_at(hovered)


# Whether the mouse is over a control that stops it, as the board loses the mouse there: the
# hovered control, or one it passes the mouse up to, with MOUSE_FILTER_STOP.
func _is_mouse_over_gui() -> bool:
	var control: Control = get_viewport().gui_get_hovered_control()
	while control != null:
		if control.mouse_filter == Control.MOUSE_FILTER_STOP:
			return true
		if control.top_level:
			return false
		control = control.get_parent() as Control
	return false


# Refreshes the tooltip from the icon it points at after a row redrew: the icons are reused, so
# that icon may now show another source, or be hidden.
func _repoint() -> void:
	if not is_instance_valid(_pointed) or not _tip.visible:
		return
	if not _pointed.is_visible_in_tree() or _pointed.view == null:
		_hide_tip()
		return
	point_at(_pointed)


func _hide_tip() -> void:
	_pointed = null
	_hold_row(null)
	if is_node_ready():
		_tip.get_body().hide_tooltips()
		_tip.visible = false


# Under the pointed icon, kept on screen, as the heirloom bar places its tooltip.
func _place_tip() -> void:
	if not is_instance_valid(_pointed) or not _tip.visible:
		return
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var icon: Rect2 = _pointed.get_global_rect()
	var at: Vector2 = Vector2(icon.position.x, icon.end.y + tooltip_gap)
	if at.y + _tip.size.y > screen.y:
		at.y = icon.position.y - tooltip_gap - _tip.size.y
	at.x = clampf(at.x, 0.0, maxf(screen.x - _tip.size.x, 0.0))
	at.y = clampf(at.y, 0.0, maxf(screen.y - _tip.size.y, 0.0))
	_tip.global_position = at
	_tip.get_body().place_tooltips()


# Holds row's scroll still while the tooltip points into it, letting the last one held run on.
func _hold_row(row: ModifierRow) -> void:
	if row == _held_row:
		return
	if is_instance_valid(_held_row):
		_held_row.set_held(false)
	_held_row = row
	if is_instance_valid(row):
		row.set_held(true)


func _place(unit_id: String, scale_now: float) -> void:
	var token: UnitToken = _tokens[unit_id]
	var info: UnitInfo = _infos[unit_id]
	if not is_instance_valid(token) or not is_instance_valid(info):
		return
	var at: Vector2 = screen_point_of(unit_id)
	if info.position != at:
		info.position = at
	var size_now: Vector2 = Vector2(scale_now, scale_now)
	if info.scale != size_now:
		info.scale = size_now
	if info.modulate != token.modulate:
		info.modulate = token.modulate
	if info.visible != token.visible:
		info.visible = token.visible


# Puts the pop-up at index over its board point, raised by its row, and its stack moved down as
# far as keeps the stack's top row on screen (popup_reach).
func _place_popup(index: int, scale_now: float) -> void:
	var popup: Node2D = _popups[index]
	if not is_instance_valid(popup):
		return
	var raise: Vector2 = Vector2(0.0, -popup_row_height * _popup_rows[index] * scale_now)
	var at: Vector2 = _to_screen * _popup_points[index] + raise
	if popup_reach > 0.0:
		var top_row: int = _top_row_of(_popup_keys[index], _popup_rows[index])
		var base_y: float = (_to_screen * _popup_points[index]).y
		var stack_top: float = base_y - (popup_row_height * top_row + popup_reach) * scale_now
		at.y += maxf(-stack_top, 0.0)
	if popup.position != at:
		popup.position = at
	var size_now: Vector2 = Vector2(scale_now, scale_now)
	if popup.scale != size_now:
		popup.scale = size_now


# The highest row in stack_key's stack; row itself for a pop-up in no stack.
func _top_row_of(stack_key: String, row: int) -> int:
	if stack_key.is_empty():
		return row
	var top: int = row
	for index: int in _popups.size():
		if _popup_keys[index] == stack_key and is_instance_valid(_popups[index]):
			top = maxi(top, _popup_rows[index])
	return top


func _drop_freed_popups() -> void:
	var index: int = 0
	while index < _popups.size():
		var popup: Node2D = _popups[index]
		if is_instance_valid(popup) and not popup.is_queued_for_deletion():
			index += 1
		else:
			_remove_popup_at(index)


func _remove_popup_at(index: int) -> void:
	_popups.remove_at(index)
	_popup_points.remove_at(index)
	_popup_keys.remove_at(index)
	_popup_rows.remove_at(index)


func _on_token_tree_exiting(unit_id: String, token: UnitToken) -> void:
	if _tokens.get(unit_id, null) == token:
		remove_info(unit_id)


# A timed modifier gained, as its fact plays: its source's icon, or one more of it.
func _on_effect_modifier_gained(fact: CombatFact) -> void:
	var token: UnitToken = _tokens.get(fact.actor_id, null)
	if _session == null or not is_instance_valid(token):
		return
	var views: Array[ModifierViewModel] = token.modifiers.duplicate()
	var view: ModifierViewModel = _view_of(views, fact.source_effect_id)
	if view == null:
		view = ModifierViewModel.of_source(_session, fact.source_effect_id, glyph_table)
		if view == null:
			return
		views.append(view)
	view.count += 1
	view.add_change(ModifierViewModel.gained_change(_session, fact))
	token.show_modifiers(views)
	_repoint()


# A timed modifier expired, as its fact plays: one fewer of its source, its icon gone at none.
func _on_effect_modifier_expired(fact: CombatFact) -> void:
	var token: UnitToken = _tokens.get(fact.actor_id, null)
	if _session == null or not is_instance_valid(token):
		return
	var views: Array[ModifierViewModel] = token.modifiers.duplicate()
	var view: ModifierViewModel = _view_of(views, fact.source_effect_id)
	if view == null or view.count <= 0:
		return
	view.count -= 1
	if view.count == 0:
		views.erase(view)
	token.show_modifiers(views)
	_repoint()


# The last queued fact played: the session and the board agree, so every token's modifiers are
# read again, the conditional ones with them.
func _on_fact_played(_fact: CombatFact) -> void:
	if _session != null and _session.playback.pending() == 0:
		refresh_modifiers()


# The view in views from source_id; null for none.
static func _view_of(views: Array[ModifierViewModel], source_id: String) -> ModifierViewModel:
	for view: ModifierViewModel in views:
		if view.source_id == source_id:
			return view
	return null


# The ModifierRow icon sits in; null for none.
static func _row_of(icon: ModifierIcon) -> ModifierRow:
	var node: Node = icon.get_parent()
	while node != null and not node is ModifierRow:
		node = node.get_parent()
	return node as ModifierRow
