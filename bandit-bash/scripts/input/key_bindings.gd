# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     key_bindings.gd
# Author:
# Created:  December 9, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name KeyBindings
extends RefCounted
## The player's rebindings: which actions Combat options' Key mapping offers, each binding as a
## saved id, the clash check a rebind goes through, the repair of a hand-edited file and their
## application to the [InputMap]. Static only; [SettingsData] holds the overrides.
##
## [b]Ids[/b] name one input as [ControlGlyphTable] does: [code]key:T[/code] (a physical key),
## [code]button:3[/code], [code]axis:5+[/code]. An override replaces its family's one binding from
## [code]project.godot[/code], the other family's kept. [b]Contexts[/b] are the hint contexts an
## action is live in ([method shares_context]); two actions sharing one may not share a binding.
## [b]Readers[/b] (hint bars, key chips) poll [method revision], which [method apply] raises when
## the map changes, and redraw, so a rebinding shows with no restart.
##
## @tutorial(Save system, Settings): docs/design/save-system.md

## A binding family, each with its own tab and its own saved overrides.
enum Family {
	## Keyboard keys.
	KEYBOARD = 0,
	## Joypad buttons, sticks and triggers.
	CONTROLLER = 1,
}

## Each family's key inside the saved [code]key_bindings[/code] object. Never rename one without a
## migration: its overrides would silently drop.
const FAMILY_KEYS: Dictionary[Family, String] = {
	Family.KEYBOARD: "keyboard",
	Family.CONTROLLER: "controller",
}

# ASSUMPTION: (P24 541) every battle action a player presses is offered; ui_*, open_menu (Pause on
# a pad), toggle_save_debug (a developer's key) and the out-of-battle actions are not.
## The actions Key mapping may rebind, in the order a repair keeps their overrides (the earlier
## wins a clash). Each is offered in a family only where [code]project.godot[/code] binds it
## ([method is_offered]): the menu letters, End Turn and F1 on keys alone.
const REBINDABLE: Array[StringName] = [
	&"menu_attack", &"menu_use", &"menu_wait", &"menu_rune", &"menu_item", &"menu_shove",
	&"menu_demolish", &"cycle_weapon", &"target_prev", &"target_next", &"forecast_details",
	&"end_turn", &"open_runes", &"unit_detail", &"toggle_danger_zone", &"event_log_focus",
	&"heirloom_bar_focus", &"find_objective", &"ally_maps", &"fast_forward", &"skip_playback",
	&"intent_info", &"event_log_scroll_up", &"event_log_scroll_down", &"all_controls",
]

# ASSUMPTION: (P24 543) the offered actions also read outside battle (the carousels' and tabs'
# Q / E, the victory screen's F and X), from a grep: they share a context with every action no
# battle context lists, so they can't take C, R, H, U, A, D or Tab from the armory and the map.
## Offered actions that screens outside battle read too, sharing the out-of-battle context with
## the actions those screens alone read ([method shares_context]).
const READ_OUT_OF_BATTLE: Array[StringName] = [
	&"target_prev", &"target_next", &"fast_forward", &"skip_playback",
]

## Where the contexts are read, by script path; loaded at the first clash check, never compiled
## against, so this class and [SettingsData] load before them.
const CONTROLLER_PATH: String = "res://ui/battle/battle_controller.gd"
const COOP_BATTLE_PATH: String = "res://ui/battle/coop/coop_battle.gd"
const ALL_CONTROLS_PATH: String = "res://ui/battle/controls/all_controls.gd"

# How far a stick or trigger must move to count as pressed while listening: project.godot's
# deadzone for every action.
const _AXIS_PRESS: float = 0.5

# How the out-of-battle context is named among the contexts, for messages and tests.
const _OUT_OF_BATTLE: StringName = &"OUT_OF_BATTLE"

static var _revision: int = 0
# Each context's actions, read once (_read_contexts()); empty until then.
static var _contexts: Dictionary[StringName, PackedStringArray] = {}


## How many times [method apply] has changed the [InputMap]; a reader redraws its keys when this
## moves.
static func revision() -> int:
	return _revision


# ASSUMPTION: (P24 544) an action with no default in a family gets no row there: no new pad binding.
## Whether Key mapping offers [param action] in [param family]: it is in [constant REBINDABLE] and
## [code]project.godot[/code] binds it in that family.
static func is_offered(action: StringName, family: Family) -> bool:
	return REBINDABLE.has(action) and not default_id(action, family).is_empty()


## [param action]'s binding in [param family] in [code]project.godot[/code], as an id; empty with
## none.
static func default_id(action: StringName, family: Family) -> String:
	for event: InputEvent in default_events(action):
		if family_of(event) == family:
			return id_of(event)
	return ""


## [param action]'s binding in [param family] with [param overrides] (that family's) in place: its
## override, else its default; empty with neither.
static func bound_id(
		action: StringName, family: Family, overrides: Dictionary[StringName, String]
) -> String:
	if overrides.has(action):
		return overrides[action]
	return default_id(action, family)


## The ids [param action] holds in [param family]: an offered action's one ([method bound_id]),
## any other's every event in the [InputMap], which Key mapping never changes.
static func ids_of(
		action: StringName, family: Family, overrides: Dictionary[StringName, String]
) -> PackedStringArray:
	var ids: PackedStringArray = []
	if REBINDABLE.has(action):
		var bound: String = bound_id(action, family, overrides)
		if not bound.is_empty():
			ids.append(bound)
		return ids
	if not InputMap.has_action(action):
		return ids
	for event: InputEvent in InputMap.action_get_events(action):
		if family_of(event) == family:
			ids.append(id_of(event))
	return ids


# ASSUMPTION: (P24 540) a context is a hint context's LIVE_ACTIONS row (the controller's and
# CoopBattle's, ally_maps added to CoopBattle.MAPS_CONTEXTS, F1 in each) or the out-of-battle set.
## Whether [param first] and [param second] are ever live together: both in one hint context of
## the battle ([constant BattleController.LIVE_ACTIONS], [CoopBattle]'s, F1's everywhere) or both
## read outside battle ([constant READ_OUT_OF_BATTLE] and the actions no battle context lists).
static func shares_context(first: StringName, second: StringName) -> bool:
	if first == second:
		return true
	for actions: PackedStringArray in _read_contexts().values():
		if actions.has(first) and actions.has(second):
			return true
	return false


## The contexts read, by name, each with its actions: for tests and the step's record.
static func contexts() -> Dictionary[StringName, PackedStringArray]:
	return _read_contexts().duplicate()


## The first action other than [param action] that shares a context with it and holds one of its
## ids in [param family] with [param overrides] in place; empty with none.
static func clash_of(
		action: StringName, family: Family, overrides: Dictionary[StringName, String]
) -> StringName:
	var mine: PackedStringArray = ids_of(action, family, overrides)
	if mine.is_empty():
		return &""
	for other: StringName in _known_actions():
		if other == action or not shares_context(action, other):
			continue
		for id: String in ids_of(other, family, overrides):
			if mine.has(id):
				return other
	return &""


## Rebinds [param action] to [param id] in [param family], editing [param overrides] (that
## family's) only when it succeeds. An offered action sharing a context with it and holding
## [param id] takes its old binding (a swap); a key a fixed action holds there is refused, as is a
## swap that would clash elsewhere. An override equal to the default is dropped.
## Returns what happened ([Rebind]).
static func rebind(
		overrides: Dictionary[StringName, String],
		action: StringName,
		family: Family,
		id: String,
) -> Rebind:
	var result: Rebind = Rebind.new()
	result.action = action
	result.id = id
	if not is_offered(action, family) or event_of(id) == null or family_of_id(id) != family:
		result.refused_by = action
		return result
	var old: String = bound_id(action, family, overrides)
	if id == old:
		result.is_done = true
		return result
	var holders: Array[StringName] = []
	for other: StringName in _known_actions():
		if other != action and shares_context(action, other):
			if ids_of(other, family, overrides).has(id):
				holders.append(other)
	# ASSUMPTION: (P24 549) a fixed holder refuses the input, and so does a swap clashing elsewhere.
	for holder: StringName in holders:
		if not is_offered(holder, family):
			result.refused_by = holder
			return result
	var candidate: Dictionary[StringName, String] = overrides.duplicate()
	candidate[action] = id
	for holder: StringName in holders:
		candidate[holder] = old
	_drop_defaults(candidate, family)
	var changed: Array[StringName] = [action]
	changed.append_array(holders)
	for moved: StringName in changed:
		var clash: StringName = clash_of(moved, family, candidate)
		if not clash.is_empty():
			result.refused_by = clash
			return result
	overrides.clear()
	overrides.merge(candidate)
	result.is_done = true
	result.swapped = holders
	return result


## The overrides of [param family] read from [param raw], a hand-editable value: a dictionary of
## offered action names to ids of that family. Anything else is dropped: a non-dictionary, an
## unknown action or id, a key with modifiers, a default. While two kept actions sharing a context
## share a binding, the later in [constant REBINDABLE] loses its override, so no action is left
## pressing with another.
static func repaired(raw: Variant, family: Family) -> Dictionary[StringName, String]:
	var kept: Dictionary[StringName, String] = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return kept
	var entries: Dictionary = raw
	for name: Variant in entries:
		if typeof(name) != TYPE_STRING and typeof(name) != TYPE_STRING_NAME:
			continue
		var action: StringName = StringName(str(name))
		var value: Variant = entries[name]
		if not is_offered(action, family) or typeof(value) != TYPE_STRING:
			continue
		var event: InputEvent = event_of(value as String)
		if event == null or family_of(event) != family:
			continue
		kept[action] = id_of(event)
	_drop_defaults(kept, family)
	# ASSUMPTION: (P24 550) a clash in a hand-edited file reverts the later action in REBINDABLE.
	var is_clashing: bool = not kept.is_empty()
	while is_clashing:
		is_clashing = false
		for index: int in range(REBINDABLE.size() - 1, -1, -1):
			var action: StringName = REBINDABLE[index]
			if kept.has(action) and not clash_of(action, family, kept).is_empty():
				kept.erase(action)
				is_clashing = true
				break
	return kept


## Sets the [InputMap] to [code]project.godot[/code]'s bindings with [param keyboard] and
## [param controller]'s overrides in place, for every action in [constant REBINDABLE]; raises
## [method revision] when anything changed. Overrides are trusted: [method repaired] read them.
static func apply(
		keyboard: Dictionary[StringName, String], controller: Dictionary[StringName, String]
) -> void:
	var is_changed: bool = false
	for action: StringName in REBINDABLE:
		if not InputMap.has_action(action):
			continue
		var wanted: Array[InputEvent] = []
		for event: InputEvent in default_events(action):
			var family: int = family_of(event)
			var overrides: Dictionary[StringName, String] = (
					keyboard if family == Family.KEYBOARD else controller
			)
			if family >= 0 and overrides.has(action):
				continue
			wanted.append(event)
		for id: String in [keyboard.get(action, ""), controller.get(action, "")]:
			var made: InputEvent = event_of(id)
			if made != null:
				wanted.append(made)
		if _ids_in(wanted) == _ids_in(InputMap.action_get_events(action)):
			continue
		InputMap.action_erase_events(action)
		for event: InputEvent in wanted:
			InputMap.action_add_event(action, event)
		is_changed = true
	if is_changed:
		_revision += 1


## [param action]'s events in [code]project.godot[/code]; empty for an action it doesn't define.
static func default_events(action: StringName) -> Array[InputEvent]:
	var events: Array[InputEvent] = []
	var setting: Variant = ProjectSettings.get_setting("input/%s" % [action])
	if typeof(setting) != TYPE_DICTIONARY:
		return events
	var listed: Variant = (setting as Dictionary).get("events")
	if typeof(listed) != TYPE_ARRAY:
		return events
	for found: Variant in listed:
		var event: InputEvent = found as InputEvent
		if event != null:
			events.append(event)
	return events


## The family [param event] belongs to as an int: a [enum Family] value, or -1 for another kind
## (a mouse button).
static func family_of(event: InputEvent) -> int:
	if event is InputEventKey:
		return Family.KEYBOARD
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return Family.CONTROLLER
	return -1


## The family an id names as an int: a [enum Family] value, or -1 for none.
static func family_of_id(id: String) -> int:
	if id.begins_with("key:"):
		return Family.KEYBOARD
	if id.begins_with("button:") or id.begins_with("axis:"):
		return Family.CONTROLLER
	return -1


## [param event] as an id: a key as its physical key (else its keycode) with any modifiers
## ([code]key:Ctrl+X[/code], which no override can hold), a button by index, an axis with the sign
## it is pushed to. Empty for another kind.
static func id_of(event: InputEvent) -> String:
	var key: InputEventKey = event as InputEventKey
	if key != null:
		var code: Key = key.physical_keycode
		if code == KEY_NONE:
			code = key.keycode
		if code == KEY_NONE:
			code = key.key_label
		return "key:%s" % [OS.get_keycode_string((code | key.get_modifiers_mask()) as Key)]
	var button: InputEventJoypadButton = event as InputEventJoypadButton
	if button != null:
		return "button:%d" % [button.button_index]
	var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	if motion != null:
		return "axis:%d%s" % [motion.axis, "-" if motion.axis_value < 0.0 else "+"]
	return ""


## The event an override id stands for, as the [InputMap] holds it: a physical key with no
## modifiers, a button, or an axis pushed fully one way. Null for an id that names none.
static func event_of(id: String) -> InputEvent:
	if id.begins_with("key:"):
		var code: Key = OS.find_keycode_from_string(id.trim_prefix("key:"))
		if code == KEY_NONE or (code & KEY_MODIFIER_MASK) != 0:
			return null
		var key: InputEventKey = InputEventKey.new()
		key.physical_keycode = code
		return key
	if id.begins_with("button:"):
		var index: String = id.trim_prefix("button:")
		if not index.is_valid_int() or index.to_int() < 0 or index.to_int() >= JOY_BUTTON_SDL_MAX:
			return null
		var button: InputEventJoypadButton = InputEventJoypadButton.new()
		button.button_index = index.to_int() as JoyButton
		return button
	if id.begins_with("axis:"):
		var axis: String = id.trim_prefix("axis:")
		var sign: String = axis.right(1)
		var number: String = axis.left(axis.length() - 1)
		if not (sign == "+" or sign == "-") or not number.is_valid_int():
			return null
		if number.to_int() < 0 or number.to_int() >= JOY_AXIS_SDL_MAX:
			return null
		var motion: InputEventJoypadMotion = InputEventJoypadMotion.new()
		motion.axis = number.to_int() as JoyAxis
		motion.axis_value = -1.0 if sign == "-" else 1.0
		return motion
	return null


## The id a press while listening on [param family] names: a key pressed (its physical key, no
## modifiers), a button pressed, a stick or trigger pushed past the deadzone. Empty for a release,
## an echo or another family's input.
static func id_of_press(event: InputEvent, family: Family) -> String:
	if event.is_echo():
		return ""
	var key: InputEventKey = event as InputEventKey
	# ASSUMPTION: (P24 551) a held modifier is ignored: Shift+G binds G; Ctrl alone binds Ctrl.
	if key != null and key.pressed and family == Family.KEYBOARD:
		var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		return "" if code == KEY_NONE else "key:%s" % [OS.get_keycode_string(code)]
	var button: InputEventJoypadButton = event as InputEventJoypadButton
	if button != null and button.pressed and family == Family.CONTROLLER:
		return "button:%d" % [button.button_index]
	var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	if motion != null and family == Family.CONTROLLER and absf(motion.axis_value) >= _AXIS_PRESS:
		return "axis:%d%s" % [motion.axis, "-" if motion.axis_value < 0.0 else "+"]
	return ""


# Removes every override in overrides equal to its action's default.
static func _drop_defaults(overrides: Dictionary[StringName, String], family: Family) -> void:
	for action: StringName in overrides.keys():
		if overrides[action] == default_id(action, family):
			overrides.erase(action)


# Every action a clash can involve: the input map's, the offered first.
static func _known_actions() -> Array[StringName]:
	var known: Array[StringName] = REBINDABLE.duplicate()
	for action: StringName in InputMap.get_actions():
		if not known.has(action):
			known.append(action)
	return known


static func _ids_in(events: Array[InputEvent]) -> PackedStringArray:
	var ids: PackedStringArray = []
	for event: InputEvent in events:
		ids.append(id_of(event))
	return ids


# The contexts, read once from the scripts that define them: the controller's rows, ally_maps
# added where CoopBattle opens the maps panel, CoopBattle's own rows, all_controls in every one,
# and the out-of-battle context. Loaded by path, so nothing here compiles against them.
static func _read_contexts() -> Dictionary[StringName, PackedStringArray]:
	if not _contexts.is_empty():
		return _contexts
	var controller: Dictionary = _constants_of(CONTROLLER_PATH)
	var coop: Dictionary = _constants_of(COOP_BATTLE_PATH)
	var anywhere: StringName = _constants_of(ALL_CONTROLS_PATH).get("ACTION", &"")
	for source: Variant in [controller.get("LIVE_ACTIONS"), coop.get("LIVE_ACTIONS")]:
		if typeof(source) != TYPE_DICTIONARY:
			continue
		var rows: Dictionary = source
		for context: Variant in rows:
			var actions: PackedStringArray = []
			for action: Variant in rows[context]:
				actions.append(str(action))
			_contexts[StringName(str(context))] = actions
	var maps_contexts: Variant = coop.get("MAPS_CONTEXTS")
	if typeof(maps_contexts) == TYPE_ARRAY:
		for context: Variant in maps_contexts:
			var name: StringName = StringName(str(context))
			if _contexts.has(name) and not _contexts[name].has("ally_maps"):
				var with_maps: PackedStringArray = _contexts[name]
				with_maps.append("ally_maps")
				_contexts[name] = with_maps
	var listed: PackedStringArray = []
	for name: StringName in _contexts.keys():
		var row: PackedStringArray = _contexts[name]
		if not anywhere.is_empty() and not row.has(String(anywhere)):
			row.append(String(anywhere))
			_contexts[name] = row
		listed.append_array(row)
	var outside: PackedStringArray = []
	for action: StringName in READ_OUT_OF_BATTLE:
		outside.append(String(action))
	for action: StringName in InputMap.get_actions():
		if not String(action).begins_with("ui_") and not listed.has(String(action)):
			outside.append(String(action))
	_contexts[_OUT_OF_BATTLE] = outside
	return _contexts


static func _constants_of(path: String) -> Dictionary:
	var script: Script = load(path) as Script
	if script == null:
		push_error("KeyBindings: no script at %s" % [path])
		return {}
	return script.get_script_constant_map()


## What [method rebind] did.
class Rebind:
	extends RefCounted
	## The action rebound.
	var action: StringName = &""
	## The id it was given.
	var id: String = ""
	## Whether the rebinding stands (also when [member id] was already its binding).
	var is_done: bool = false
	## The actions that took the action's old binding, sharing a context with it.
	var swapped: Array[StringName] = []
	## Why it was refused: the fixed action holding [member id], the action a swap would clash
	## with, or [member action] itself for an id it can't take. Empty when done.
	var refused_by: StringName = &""
