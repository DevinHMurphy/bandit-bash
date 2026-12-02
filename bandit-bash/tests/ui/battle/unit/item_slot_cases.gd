# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     item_slot_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 2, 2026
# ==============================================================================

extends RefCounted
## The inventory slots on map tokens (RF-074) for the ui/board suite: off, no token shows them
## and none is read; on, a player unit with three items, one with an empty Pouch (a dim outline),
## an enemy with two filled slots (no outline) and a Large Potion's uses left; an item with no icon
## gets the fallback glyph, which the icon font draws; the slots take no focus and no mouse. As
## facts play, never ahead of them, on the host and on a client's mirror: the potion's count drops
## as its use plays, a used-up Elixir's icon goes, and a swap trades the top icon and the Pouch.
## The mouse over a slot shows the item's tooltip (name, gear row text, slot and uses). Autoloads
## are reached as nodes; the layer follows the real settings, off, until a case sets it.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/board"

const INFO_SCENE: PackedScene = preload("res://ui/battle/unit/unit_info.tscn")
const LAYER_SCENE: PackedScene = preload("res://ui/battle/unit/unit_info_layer.tscn")
const TOKEN_SCENE: PackedScene = preload("res://ui/battle/unit/unit_token.tscn")
const MDI_FONT: String = "res://assets/fonts/material_design_icons/material_design_icons.ttf"

# Any fixed seed: no case compares golden numbers.
const SEED: int = 0x17E35

const UNIT_TYPE: String = "hakkapel"
const LANCE: String = "simple_lance"
const SWORD: String = "arming_sword"
const CLOAK: String = "fancy_cloak"
# Two uses a map, refilled at the next: it stays in the Pouch, its count dropping.
const LARGE_POTION: String = "large_potion"
# One use in all: it leaves the Pouch once used.
const ELIXIR: String = "elixir"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const WEAPON: ItemSlotViewModel.Slot = ItemSlotViewModel.Slot.WEAPON
const EQUIPMENT: ItemSlotViewModel.Slot = ItemSlotViewModel.Slot.EQUIPMENT
const POUCH: ItemSlotViewModel.Slot = ItemSlotViewModel.Slot.POUCH

# Where the cases put each token, far enough apart that no slot column meets another's.
const TOKEN_GAP: float = 120.0
const TOKEN_ROW: float = 200.0

var _check: Callable
var _root: Node = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: where the scenes are added, so their nodes are in the tree.
func _init(check: Callable, root: Node) -> void:
	_check = check
	_root = root


## Runs every case.
func run() -> void:
	_catalog = EffectCatalog.index()
	_test_off_and_on()
	_test_fallback_glyph()
	_test_use_plays()
	_test_used_up_plays()
	_test_swap_plays()
	_test_mirror()
	_test_tooltip()


# Off: no token shows slots and none is read. On: the player unit with three items shows three
# icons and its Large Potion's 2; the one with an empty Pouch an outline there; the enemy its two
# filled slots and nothing for the empty one. Off again, every info is as it was.
func _test_off_and_on() -> void:
	var session: CombatSession = _battle()
	var full: String = _place(session, PLAYER, Vector2i(0, 0), LANCE, CLOAK, LARGE_POTION)
	var no_pouch: String = _place(session, PLAYER, Vector2i(1, 0), LANCE, CLOAK, "")
	var enemy: String = _place(session, ENEMY, Vector2i(3, 0), LANCE, "", LARGE_POTION)
	var rig: Rig = _rig(session, [full, no_pouch, enemy])
	var shown_off: int = 0
	for unit_id: String in rig.ids:
		if rig.info(unit_id).get_item_slots().visible or not rig.layer.items_of(unit_id).is_empty():
			shown_off += 1
	_check.call("item slots: off (the default setting), no token shows or reads them", (
			not rig.layer.is_items_shown() and shown_off == 0
	), "%d shown" % [shown_off])
	rig.layer.set_items_shown(true)
	var slots: ItemSlots = rig.info(full).get_item_slots()
	var icons: Array[ItemSlotIcon] = slots.get_icons()
	_check.call("item slots: on, three items show three icons, Weapon, Equipment, Pouch", (
			slots.visible and icons.size() == 3
			and icons[0].is_filled() and icons[1].is_filled() and icons[2].is_filled()
			and icons[0].view.name == "Simple Lance" and icons[1].view.name == "Fancy Cloak"
			and icons[2].view.name == "Large Potion"
			and icons[0].view.icon != null and icons[2].view.icon != null
			and icons[0].position.y < icons[1].position.y
			and icons[1].position.y < icons[2].position.y
	), _names(rig.layer.items_of(full)))
	_check.call("item slots: the Large Potion shows its 2 uses; the others none", (
			icons[2].get_uses_text() == "2" and icons[0].get_uses_text().is_empty()
			and icons[1].get_uses_text().is_empty()
	), "'%s' '%s' '%s'" % [
		icons[0].get_uses_text(), icons[1].get_uses_text(), icons[2].get_uses_text(),
	])
	var pouch: ItemSlotIcon = rig.info(no_pouch).get_item_slots().icon_of(POUCH)
	_check.call("item slots: a player unit's empty Pouch is a dim outline", (
			pouch.is_outline() and not pouch.is_filled()
			and pouch.theme_type_variation == ItemSlotIcon.EMPTY_TYPE
	), "visible %s, filled %s" % [pouch.visible, pouch.is_filled()])
	var enemy_slots: ItemSlots = rig.info(enemy).get_item_slots()
	var equipment: ItemSlotIcon = enemy_slots.icon_of(EQUIPMENT)
	_check.call("item slots: an enemy shows its two filled slots, the empty one not at all", (
			enemy_slots.icon_of(WEAPON).is_filled() and enemy_slots.icon_of(POUCH).is_filled()
			and not equipment.visible and not equipment.is_outline()
	), _names(rig.layer.items_of(enemy)))
	var unfocusable: bool = true
	for icon: ItemSlotIcon in icons:
		unfocusable = (
				unfocusable and icon.focus_mode == Control.FOCUS_NONE
				and icon.mouse_filter == Control.MOUSE_FILTER_IGNORE
		)
	_check.call("item slots: the slots take no focus and no mouse", (
			unfocusable and slots.focus_mode == Control.FOCUS_NONE
			and slots.mouse_filter == Control.MOUSE_FILTER_IGNORE
	))
	rig.layer.set_items_shown(false)
	var hidden: int = 0
	for unit_id: String in rig.ids:
		if not rig.info(unit_id).get_item_slots().visible:
			hidden += 1
	_check.call("item slots: off again, every token is as it was", (
			hidden == rig.ids.size() and rig.layer.items_of(full).is_empty()
	), "%d hidden" % [hidden])
	rig.release()


# An item whose label names no catalog item has no icon: it draws the fallback glyph, which the
# icon font has. The Equipment slot's Cloak: a weapon is named by its record, which always does.
func _test_fallback_glyph() -> void:
	var session: CombatSession = _battle()
	var unit_id: String = _place(session, PLAYER, Vector2i(0, 0), LANCE, CLOAK, "", false)
	var rig: Rig = _rig(session, [unit_id])
	rig.layer.set_items_shown(true)
	var icon: ItemSlotIcon = rig.info(unit_id).get_item_slots().icon_of(EQUIPMENT)
	var font: FontFile = load(MDI_FONT) as FontFile
	var code: int = ModifierGlyphTable.codepoint_of(icon.fallback_glyph)
	_check.call("item slots: an item with no icon draws the fallback glyph, in the icon font", (
			icon.is_fallback_shown() and code > 0 and font != null and font.has_char(code)
	), "glyph %s" % [icon.fallback_glyph])
	rig.release()


# A Large Potion drunk: its count is still 2 while the use waits to play (the state already says
# 1), drops to 1 as its ITEM_USED plays with facts still queued, and stays 1 once caught up.
func _test_use_plays() -> void:
	var session: CombatSession = _battle()
	var unit_id: String = _place(session, PLAYER, Vector2i(0, 0), LANCE, CLOAK, LARGE_POTION)
	if not _open(session):
		return
	var rig: Rig = _rig(session, [unit_id])
	rig.layer.set_items_shown(true)
	var watch: Watch = Watch.new(rig.layer, session, unit_id, CombatFact.Kind.ITEM_USED)
	session.state.set_hp(unit_id, 1)
	_use_pouch(session, unit_id)
	var before: int = rig.layer.items_of(unit_id)[POUCH].uses_left
	session.playback.play_all()
	var icon: ItemSlotIcon = rig.info(unit_id).get_item_slots().icon_of(POUCH)
	_check.call("item slots: a potion's count waits for its use to play, then drops 2 to 1", (
			before == 2 and watch.uses_at_fact == 1 and watch.pending_at_fact > 0
			and icon.get_uses_text() == "1" and icon.is_filled()
	), "before %d, at its fact %d (%d queued), after '%s'" % [
		before, watch.uses_at_fact, watch.pending_at_fact, icon.get_uses_text(),
	])
	rig.release()


# The Elixir's one use: its icon stays until its ITEM_USED plays, then the Pouch is an outline.
func _test_used_up_plays() -> void:
	var session: CombatSession = _battle()
	var unit_id: String = _place(session, PLAYER, Vector2i(0, 0), LANCE, CLOAK, ELIXIR)
	if not _open(session):
		return
	var rig: Rig = _rig(session, [unit_id])
	rig.layer.set_items_shown(true)
	var watch: Watch = Watch.new(rig.layer, session, unit_id, CombatFact.Kind.ITEM_USED)
	session.state.set_hp(unit_id, 1)
	_use_pouch(session, unit_id)
	var icon: ItemSlotIcon = rig.info(unit_id).get_item_slots().icon_of(POUCH)
	var before: bool = icon.is_filled() and icon.get_uses_text() == "1"
	session.playback.play_all()
	_check.call("item slots: a used-up Elixir's icon goes as its use plays, leaving the outline", (
			before and watch.pouch_at_fact.is_empty() and watch.pending_at_fact > 0
			and icon.is_outline() and session.state.unit(unit_id).pouch_item_id.is_empty()
	), "before %s, at its fact '%s', after outline %s" % [
		before, watch.pouch_at_fact, icon.is_outline(),
	])
	rig.release()


# A weapon swapped in from the Pouch: the top icon stays the lance until the swap plays, then
# shows the sword, the lance moving to the Pouch.
func _test_swap_plays() -> void:
	var session: CombatSession = _battle()
	var unit_id: String = _place(session, PLAYER, Vector2i(0, 0), LANCE, CLOAK, SWORD)
	if not _open(session):
		return
	var rig: Rig = _rig(session, [unit_id])
	rig.layer.set_items_shown(true)
	var slots: ItemSlots = rig.info(unit_id).get_item_slots()
	var stowed: bool = slots.icon_of(POUCH).view.name == "Arming Sword"
	var watch: Watch = Watch.new(rig.layer, session, unit_id, CombatFact.Kind.WEAPON_SWAPPED)
	_swap(session, unit_id)
	var before: String = slots.icon_of(WEAPON).view.name
	session.playback.play_all()
	_check.call("item slots: a swap changes the top icon as it plays, the old one to the Pouch", (
			stowed and before == "Simple Lance" and watch.weapon_at_fact == "Arming Sword"
			and slots.icon_of(WEAPON).view.name == "Arming Sword"
			and slots.icon_of(POUCH).view.name == "Simple Lance"
	), "stowed %s, before %s, at its fact %s, after %s" % [
		stowed, before, watch.weapon_at_fact, _names(rig.layer.items_of(unit_id)),
	])
	rig.release()


# A client's mirror, built as the host's battle is, applies the host's batches: its layer drops
# the potion's count as the use plays there and swaps the top icon as the swap plays.
func _test_mirror() -> void:
	var host: CombatSession = _battle()
	var mirror: CombatSession = _battle()
	var drinker: String = ""
	var swapper: String = ""
	for session: CombatSession in [host, mirror]:
		drinker = _place(session, PLAYER, Vector2i(0, 0), LANCE, CLOAK, LARGE_POTION)
		swapper = _place(session, PLAYER, Vector2i(2, 0), LANCE, CLOAK, SWORD)
		if not _open(session):
			return
		session.state.set_hp(drinker, 1)
	var rig: Rig = _rig(mirror, [drinker, swapper])
	rig.layer.set_items_shown(true)
	var drink_watch: Watch = Watch.new(rig.layer, mirror, drinker, CombatFact.Kind.ITEM_USED)
	var swap_watch: Watch = Watch.new(rig.layer, mirror, swapper, CombatFact.Kind.WEAPON_SWAPPED)
	var applied: Array[Error] = [
		mirror.apply_batch(_use_pouch(host, drinker)),
		mirror.apply_batch(_swap(host, swapper)),
	]
	var count_before: int = rig.layer.items_of(drinker)[POUCH].uses_left
	var weapon_before: String = rig.layer.items_of(swapper)[WEAPON].name
	mirror.playback.play_all()
	var slots: ItemSlots = rig.info(swapper).get_item_slots()
	_check.call("item slots: on a client's mirror, the count and the swap follow its playback", (
			applied.count(OK) == 2 and count_before == 2 and weapon_before == "Simple Lance"
			and drink_watch.uses_at_fact == 1 and swap_watch.weapon_at_fact == "Arming Sword"
			and rig.info(drinker).get_item_slots().icon_of(POUCH).get_uses_text() == "1"
			and slots.icon_of(WEAPON).view.name == "Arming Sword"
			and slots.icon_of(POUCH).view.name == "Simple Lance"
	), "applied %s, count %d then %d, weapon %s then %s" % [
		applied, count_before, drink_watch.uses_at_fact, weapon_before, swap_watch.weapon_at_fact,
	])
	rig.release()


# The mouse over the Large Potion shows its tooltip: its name, its use as the unit detail words
# it, and "Pouch · 2 uses left"; over nothing it hides. The lance's names its profile.
func _test_tooltip() -> void:
	var session: CombatSession = _battle()
	var unit_id: String = _place(session, PLAYER, Vector2i(0, 0), LANCE, CLOAK, LARGE_POTION)
	var rig: Rig = _rig(session, [unit_id])
	rig.layer.set_items_shown(true)
	var slots: ItemSlots = rig.info(unit_id).get_item_slots()
	var potion: ItemSlotIcon = slots.icon_of(POUCH)
	_move_mouse(potion.get_global_rect().get_center())
	var texts: PackedStringArray = rig.layer.get_tip().get_texts()
	var detail: UnitDetailViewModel = UnitDetailViewModel.build(session, unit_id)
	var effect: String = ""
	if detail != null and not detail.pouch_effects.is_empty():
		effect = EffectTerms.plain_text(detail.pouch_effects[0].marked_text)
	_check.call("item slots: the mouse over a slot shows the item's name, effect, slot and uses", (
			rig.layer.get_pointed_slot() == potion and rig.layer.get_tip().visible
			and texts[0] == "Large Potion" and not effect.is_empty() and texts[1].contains(effect)
			and texts[2] == "Pouch · 2 uses left"
	), "%s; effect '%s'" % [texts, effect])
	rig.layer.point_at_slot(slots.icon_of(WEAPON))
	texts = rig.layer.get_tip().get_texts()
	_check.call("item slots: a weapon's tooltip gives its profile line, as the unit detail does", (
			texts[0] == "Simple Lance" and texts[1].begins_with("Lance, ")
			and texts[1].contains("Dmg ") and texts[2] == "Weapon"
	), str(texts))
	_move_mouse(Vector2(1.0, 1.0))
	_check.call("item slots: the mouse off every slot hides the tooltip", (
			rig.layer.get_pointed_slot() == null and not rig.layer.get_tip().visible
	))
	rig.release()


# Uses unit_id's Pouch item on itself as its action; the batch. Set its HP low first, on every
# session that will follow the batch, so the heal plays after the use.
func _use_pouch(session: CombatSession, unit_id: String) -> CombatSession.FactBatch:
	var use: UnitTurnCommand = UnitTurnCommand.new(0, unit_id, UnitTurnCommand.Action.ITEM, unit_id)
	use.item_id = session.state.unit(unit_id).pouch_item_id
	session.submit(use)
	var batch: CombatSession.FactBatch = session.resolve_next()
	if batch.is_rejected():
		_check.call("item slots: the use resolves", false, batch.rejected_reason)
	return batch


# Swaps unit_id's weapons as its action, on the host; the batch.
func _swap(session: CombatSession, unit_id: String) -> CombatSession.FactBatch:
	session.submit(UnitTurnCommand.new(0, unit_id, UnitTurnCommand.Action.SWAP_WEAPON, ""))
	var batch: CombatSession.FactBatch = session.resolve_next()
	if batch.is_rejected():
		_check.call("item slots: the swap resolves", false, batch.rejected_reason)
	return batch


# Opens the battle and plays its opening facts to no one; false, with a failed case, if refused.
func _open(session: CombatSession) -> bool:
	var opened: CombatSession.FactBatch = session.open_battle()
	if opened.is_rejected():
		_check.call("item slots: the battle opens", false, opened.rejected_reason)
		return false
	session.playback.play_all()
	return true


func _move_mouse(point: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	_root.get_viewport().push_input(motion, true)


func _names(views: Array[ItemSlotViewModel]) -> String:
	var names: PackedStringArray = []
	for view: ItemSlotViewModel in views:
		names.append("%s x%d" % [view.name if not view.is_empty() else "-", view.uses_left])
	return "[%s]" % [", ".join(names)]


# A layer bound to session, with a token and an info per unit in unit_ids, laid out in a row.
func _rig(session: CombatSession, unit_ids: Array[String]) -> Rig:
	var rig: Rig = Rig.new()
	rig.host = CanvasLayer.new()
	_root.add_child(rig.host)
	rig.layer = LAYER_SCENE.instantiate()
	rig.host.add_child(rig.layer)
	for index: int in unit_ids.size():
		var token: UnitToken = TOKEN_SCENE.instantiate()
		rig.host.add_child(token)
		token.position = Vector2(TOKEN_GAP * float(index + 1), TOKEN_ROW)
		rig.layer.add_info(unit_ids[index], token)
		rig.ids.append(unit_ids[index])
	rig.layer.bind(session)
	rig.layer.follow(Transform2D.IDENTITY)
	return rig


# A 5 × 1 plain map with no units.
func _battle() -> CombatSession:
	var layout: MapLayout = MapLayout.new()
	layout.map_id = "item_slots"
	var plain: MapLayout.Terrain = MapLayout.Terrain.from_definition(
			MapLoader.load_terrain("plain")
	)
	for x: int in 5:
		layout.set_terrain(Vector2i(x, 0), plain)
	return CombatSession.new(
			0, PackedInt32Array([0]), MapGrid.new(layout), LiveRolls.new(RngStream.new(SEED)),
			InstanceIdAllocator.new()
	)


# Loads a new Hakkapel for side holding weapon_id, equipment_id and pouch_id (empty for none) at
# tile; its id, or empty with a failed case. Items are labelled by name, as a run's are, so their
# icons are found; is_named false labels them by content id, which no icon is found for (a
# weapon's still is, by its record's label).
func _place(
		session: CombatSession,
		side: CombatFact.CombatSide,
		tile: Vector2i,
		weapon_id: String,
		equipment_id: String,
		pouch_id: String,
		is_named: bool = true,
) -> String:
	var ids: InstanceIdAllocator = session.ids
	var unit_id: String = (
			ids.next_enemy_id(UNIT_TYPE) if side == ENEMY else ids.next_unit_id(UNIT_TYPE)
	)
	var unit: UnitInstance = UnitInstance.new(unit_id, UNIT_TYPE)
	var items: Dictionary[String, ItemInstance] = {}
	unit.weapon_id = _add_item(items, ids, weapon_id, is_named)
	unit.equipment_id = _add_item(items, ids, equipment_id, is_named)
	unit.pouch_id = _add_item(items, ids, pouch_id, is_named)
	var seat: int = -1 if side == ENEMY else 0
	var loaded: Loadout.LoadedUnit = Loadout.load_unit(_catalog, unit, items, side, seat, ids)
	if not loaded.is_loaded() or not loaded.problems.is_empty():
		_check.call("item slots: the %s loads" % [UNIT_TYPE], false, str(loaded.problems))
		return ""
	for record: CombatState.WeaponStats in loaded.weapons:
		session.state.add_weapon(record)
	for instance: EffectInstance in loaded.effects:
		session.engine.register(instance)
	loaded.state.tile = tile
	if not session.add_unit(loaded.state, loaded.bases):
		_check.call("item slots: the %s is placed" % [UNIT_TYPE], false, str(tile))
		return ""
	return unit_id


# A new instance of definition_id in items; its id, or empty for none.
func _add_item(
		items: Dictionary[String, ItemInstance],
		ids: InstanceIdAllocator,
		definition_id: String,
		is_named: bool,
) -> String:
	if definition_id.is_empty():
		return ""
	var definition: ItemDefinition = _catalog.item(definition_id)
	var label: String = definition.display_name if is_named and definition != null else (
			definition_id
	)
	var item: ItemInstance = ItemInstance.new(ids.next_item_id(label), definition_id)
	items[item.instance_id] = item
	return item.instance_id


## A layer with its tokens and infos, under one host layer the case frees.
class Rig:
	extends RefCounted

	## The host canvas layer, freed with everything under it.
	var host: CanvasLayer = null
	## The unit info layer.
	var layer: UnitInfoLayer = null
	## The units placed, in order.
	var ids: Array[String] = []

	## unit_id's info.
	func info(unit_id: String) -> UnitInfo:
		return layer.info_of(unit_id)

	## Frees the host and everything under it.
	func release() -> void:
		host.get_parent().remove_child(host)
		host.free()


## What one unit's slots showed as a fact of one kind played: the layer's handler runs first, as
## it connected first, so this reads the slots after it, with the facts left in the queue.
class Watch:
	extends RefCounted

	## The Pouch's uses left as the fact played; -1 before it did.
	var uses_at_fact: int = -1
	## The Pouch's item as the fact played.
	var pouch_at_fact: String = "unset"
	## The Weapon slot's item name as the fact played.
	var weapon_at_fact: String = ""
	## Facts still queued as it played.
	var pending_at_fact: int = -1

	var _layer: UnitInfoLayer = null
	var _session: CombatSession = null
	var _unit_id: String = ""
	var _kind: CombatFact.Kind = CombatFact.Kind.ITEM_USED

	func _init(
			layer: UnitInfoLayer, session: CombatSession, unit_id: String, kind: CombatFact.Kind
	) -> void:
		_layer = layer
		_session = session
		_unit_id = unit_id
		_kind = kind
		session.bus.fact_played.connect(_on_fact_played)

	func _on_fact_played(fact: CombatFact) -> void:
		if fact.kind != _kind or fact.actor_id != _unit_id:
			return
		var views: Array[ItemSlotViewModel] = _layer.items_of(_unit_id)
		if views.size() != 3:
			return
		uses_at_fact = views[POUCH].uses_left
		pouch_at_fact = views[POUCH].item_id
		weapon_at_fact = views[WEAPON].name
		pending_at_fact = _session.playback.pending()
