# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     battle_text.gd
# Author:
# Created:  November 5, 2026
# Modified: December 2, 2026
# ==============================================================================

class_name BattleText
extends RefCounted
## The names the battle screen shows for ids: a unit, an item, a rune or a map object by its
## display text, never by its instance id or a content id.
##
## A weapon's name is its record's label ([member CombatState.WeaponStats.label]), which every
## snapshot, spawn record and send carries; anything else's is the display text
## [method CombatSession.describe] puts in brackets after the id
## ([method InstanceIdAllocator.label_of]), else the unit type's display name ([method type_name]),
## so a panel and a log line name a thing alike; ids are never taken apart (gdscript.md, Event bus
## and effects). An id with none falls back to [method CombatSession.describe]. Reading only.
##
## @tutorial(Combat UI plan): docs/plans/2026-11-04-combat-ui.md

# Every catalog item's icon by its display name, built on the first [method item_icon].
static var _icons_by_name: Dictionary[String, Texture2D] = {}
static var _is_icon_index_built: bool = false


## The display name of [param id] on [param session]: its label (a weapon's record's, else the
## allocator's), else its unit type's name, else [method CombatSession.describe]'s text. Empty for
## an empty id.
static func name_of(session: CombatSession, id: String) -> String:
	if id.is_empty():
		return ""
	var label: String = _label_of(session, id)
	if label.is_empty():
		label = type_name(session.state.unit_type_of(id))
	return label if not label.is_empty() else session.describe(id)


## The icon ([member ItemDefinition.icon]) of the item [param id] on [param session]: the catalog
## item whose display name is the id's label, as [method name_of] reads it. Combat keeps no
## content id for an item, but a weapon's record and every minted item carry its definition's
## name, and item names are unique (the ui/art suite checks it). Null for an empty id, an id that
## is no item, or an item with no icon.
static func item_icon(session: CombatSession, id: String) -> Texture2D:
	if id.is_empty() or session == null:
		return null
	var label: String = _label_of(session, id)
	if label.is_empty():
		return null
	if not _is_icon_index_built:
		_build_icon_index()
	var icon: Texture2D = _icons_by_name.get(label, null)
	return icon


## The display name of the unit type or enemy class [param type_id] ("Battle Medic"), from the
## content catalog; the id capitalised only for one the catalog lacks. Empty for an empty id.
static func type_name(type_id: String) -> String:
	if type_id.is_empty():
		return ""
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var enemy: EnemyClassDefinition = catalog.enemy_class(type_id)
	if enemy != null and not enemy.display_name.is_empty():
		return enemy.display_name
	var unit_type: UnitTypeDefinition = catalog.unit_type(type_id)
	if unit_type != null and not unit_type.display_name.is_empty():
		return unit_type.display_name
	return type_id.capitalize()


# The weapon record's label before the allocator's: a co-op client's battle is rebuilt on an
# allocator that never learns the host's labels, and its own setup mints enemy ids that can equal a
# host player item's id with another name (BUG-089), while the record comes from the host. Both are
# the definition's name on the host, where they agree.
static func _label_of(session: CombatSession, id: String) -> String:
	var record: CombatState.WeaponStats = session.state.weapon(id)
	if record != null and not record.label.is_empty():
		return record.label
	return session.ids.label_of(id)


static func _build_icon_index() -> void:
	_is_icon_index_built = true
	var kinds: Array[EffectCatalog.Kind] = [
		EffectCatalog.Kind.WEAPON, EffectCatalog.Kind.EQUIPMENT, EffectCatalog.Kind.TRINKET,
		EffectCatalog.Kind.CONSUMABLE,
	]
	for kind: EffectCatalog.Kind in kinds:
		for resource: Resource in EffectCatalog.all_of(kind):
			var item: ItemDefinition = resource as ItemDefinition
			if item != null and item.icon != null and not item.display_name.is_empty():
				_icons_by_name[item.display_name] = item.icon
