# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     default_weapon_ui_cases.gd
# Author:
# Created:  December 2, 2026
# Modified: December 8, 2026
# ==============================================================================

extends RefCounted
## The default weapon in the battle UI for the ui/display suite: the token's slot tooltip, the unit
## detail's gear rows and the HUD unit panel show a default's name and icon with the [DefaultTag];
## after a Sidearm-free swap it shows stowed with its tag, and back in hand, on the host and on a
## mirror holding no labels. A legacy Basic item shows as an item, untagged. A co-op client's
## mirror rebuilt as [code]ClientMirror[/code] rebuilds it (a fresh allocator, the host's snapshot
## only) names and shows the icons of the default and a real item, whose ids its own enemy setup
## may have named otherwise (BUG-089). The forecast names the default, untagged.
##
## @tutorial(Default weapon plan): docs/plans/2026-12-02-default-weapon.md

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/display"

# Preloaded as a type: it has no class name.
const PackCatalog = preload("res://tests/enemies/pack_catalog.gd")

const LAYER_SCENE: PackedScene = preload("res://ui/battle/unit/unit_info_layer.tscn")
const TOKEN_SCENE: PackedScene = preload("res://ui/battle/unit/unit_token.tscn")
const DETAIL_SCENE: PackedScene = preload("res://ui/battle/unit/unit_detail_panel.tscn")
const PANEL_SCENE: PackedScene = preload("res://ui/battle/unit/unit_panel.tscn")
const M1_DEFINITION: String = "res://maps/standard/m1_greybox.tres"

const PLAYER: CombatFact.CombatSide = CombatFact.CombatSide.PLAYER
const ENEMY: CombatFact.CombatSide = CombatFact.CombatSide.ENEMY
const ATTACK: UnitTurnCommand.Action = UnitTurnCommand.Action.ATTACK
const SWAP: UnitTurnCommand.Action = UnitTurnCommand.Action.SWAP_WEAPON
const WEAPON: ItemSlotViewModel.Slot = ItemSlotViewModel.Slot.WEAPON
const POUCH: ItemSlotViewModel.Slot = ItemSlotViewModel.Slot.POUCH

# Any fixed seed: no case compares rolled numbers.
const SEED: int = 0xDE_FA04

# Floor 1 is step 1, whose enemies are level 1; any node.
const FLOOR: int = 1
const NODE: int = 1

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
	_test_default_tagged()
	_test_legacy_item_untagged()
	_test_swap_and_back()
	_test_client_mirror()
	_test_forecast_names_default()


# A Sellsword on its default: every surface names the Simple Sword with its icon and tag.
func _test_default_tagged() -> void:
	var session: CombatSession = _session()
	var who: String = _place(session, "sellsword", PLAYER, Vector2i(0, 0))
	if who.is_empty() or not _open(session):
		return
	_same("default: the slot tooltip, detail row and unit panel tag it", _shown(session, who), (
			"tip W Simple Sword tag icon | tip P - | row W Simple Sword tag icon | row S - "
			+ "| panel W Simple Sword tag | panel S -"
	))


# A Sellsword holding a real Simple Sword item (a legacy Basic one): named, with its icon, no tag.
func _test_legacy_item_untagged() -> void:
	var session: CombatSession = _session()
	var who: String = _place(session, "sellsword", PLAYER, Vector2i(0, 0), "simple_sword")
	if who.is_empty() or not _open(session):
		return
	_same("legacy item: shown as an item, untagged", _shown(session, who), (
			"tip W Simple Sword - icon | tip P - | row W Simple Sword - icon | row S - "
			+ "| panel W Simple Sword - | panel S -"
	))


# Mage+ (Sidearm) on its default, the Simple Anima, with a Simple Dark stowed. The swap as its
# action stows the default: it shows in the Pouch, tagged, the tome in hand untagged. Next turn
# the swap back. A mirror loading the host's snapshot on its own allocator (no labels) follows
# each batch and shows the same.
func _test_swap_and_back() -> void:
	var host: CombatSession = _session()
	var who: String = _place(host, "mage", PLAYER, Vector2i(0, 0), "", "simple_dark", true)
	# Far off, so the battle goes on; it closes in on the enemy phase, which changes no slot.
	var foe: String = _place(host, "ward", ENEMY, Vector2i(5, 0), "simple_lance")
	if who.is_empty() or foe.is_empty() or not _open(host):
		return
	var mirror: CombatSession = _session()
	var loaded: Error = mirror.load_snapshot(_through_json(host.snapshot()))
	mirror.playback.play_all()
	var before: String = _shown(mirror, who)
	var shown: PackedStringArray = []
	var commands: Array[Command] = [
		UnitTurnCommand.new(0, who, SWAP),
		EndTurnCommand.new(0),
		UnitTurnCommand.new(0, who, SWAP),
	]
	for command: Command in commands:
		host.submit(command)
		var batch: CombatSession.FactBatch = host.resolve_next()
		if batch == null or batch.is_rejected():
			_check.call("swap: resolves", false, "" if batch == null else batch.rejected_reason)
			return
		host.playback.play_all()
		var applied: Error = mirror.apply_batch(batch)
		mirror.playback.play_all()
		if command is EndTurnCommand:
			continue
		var on_host: String = _shown(host, who)
		var is_alike: bool = (
				applied == OK and mirror.state_hash() == host.state_hash()
				and _shown(mirror, who) == on_host
		)
		shown.append("%s %s" % [on_host, is_alike])
	var tome: String = _catalog.weapon("simple_anima").display_name
	var dark: String = _catalog.weapon("simple_dark").display_name
	var in_hand: String = (
			"tip W %s tag icon | tip P %s - icon | row W %s tag icon | row S %s - icon "
			+ "| panel W %s tag | panel S %s -"
	) % [tome, dark, tome, dark, tome, dark]
	var stowed: String = (
			"tip W %s - icon | tip P %s tag icon | row W %s - icon | row S %s tag icon "
			+ "| panel W %s - | panel S %s tag"
	) % [dark, tome, dark, tome, dark, tome]
	_same("swap: the mirror with no labels shows the default before any swap", "%s %s" % [
		error_string(loaded), before,
	], "OK %s" % [in_hand])
	_same("swap: stowed, tagged in the Pouch; back in hand, tagged; the mirror alike", (
			" || ".join(shown)
	), "%s true || %s true" % [stowed, in_hand])


# On the M1 map, seat 0 brings a Sellsword on its default and a Thief holding a real Simple Dagger.
# A client's mirror is rebuilt as ClientMirror._build_battle does: a new session whose allocator is
# never restored, its setup run (minting its own enemy ids), then the host's snapshot through JSON.
# Its allocator has no label for the default and an enemy weapon's name for the dagger's id; the
# battle UI still names both, with icons, and tags only the default.
func _test_client_mirror() -> void:
	var m1: CombatMapDefinition = load(M1_DEFINITION) as CombatMapDefinition
	if m1 == null:
		_check.call("client mirror: the M1 map loads", false)
		return
	var m1_catalog: EffectCatalog.Index = PackCatalog.with_only(_catalog, "m1_pack")
	var host: CampaignSession = CampaignSession.new(
			CampaignData.Mode.SOLO, SEED, PackedInt32Array([0])
	)
	var army: CampaignSession.Army = CampaignSession.Army.new()
	var sellsword: UnitInstance = UnitInstance.new(host.ids.next_unit_id("Sellsword"), "sellsword")
	# Minted second, as item:2: the client's own setup mints item:2 for an enemy's weapon.
	var dagger: String = _add_item(army.item_instances, host.ids, "simple_dagger")
	var thief: UnitInstance = UnitInstance.new(host.ids.next_unit_id("Thief"), "thief")
	thief.weapon_id = dagger
	army.unit_instances = [sellsword, thief]
	var request: CampaignSession.BattleRequest = _request(army, m1_catalog, m1)
	var battle: CombatEncounter = host.begin_battle(request)
	if battle == null:
		_check.call("client mirror: the host's battle begins", false)
		host.close()
		return
	var saved: Dictionary = _through_json(battle.snapshot())
	var client: CampaignSession = CampaignSession.new(
			CampaignData.Mode.MULTIPLAYER, SEED, PackedInt32Array([0])
	)
	client.is_mirror = true
	var load_snapshot: Callable = func(rebuilt: CombatEncounter) -> Error:
		return rebuilt.load_snapshot(saved)
	var mirrored: CombatEncounter = client.resume_battle(
			_request(army, m1_catalog, m1), load_snapshot
	)
	var map: CombatSession = null if mirrored == null else mirrored.get_session(0)
	if map == null:
		_check.call("client mirror: the battle rebuilds from the snapshot", false)
		host.close()
		client.close()
		return
	var default_id: String = InstanceIdAllocator.default_weapon_id(sellsword.instance_id)
	var own_labels: PackedStringArray = []
	for weapon_id: String in [default_id, thief.weapon_id]:
		own_labels.append("%s=%s" % [weapon_id, map.ids.label_of(weapon_id)])
	_ok("client mirror: its own allocator lacks the default's name, names the dagger otherwise", (
			map.ids.label_of(default_id).is_empty()
			and not map.ids.label_of(thief.weapon_id).is_empty()
			and map.ids.label_of(thief.weapon_id) != "Simple Dagger"
	), ", ".join(own_labels))
	_same("client mirror: the default named, with its icon and tag", _shown(
			map, sellsword.instance_id
	), (
			"tip W Simple Sword tag icon | tip P - | row W Simple Sword tag icon | row S - "
			+ "| panel W Simple Sword tag | panel S -"
	))
	_same("client mirror: a real item named, with its icon, untagged", _shown(
			map, thief.instance_id
	), (
			"tip W Simple Dagger - icon | tip P - | row W Simple Dagger - icon | row S - "
			+ "| panel W Simple Dagger - | panel S -"
	))
	host.close()
	client.close()


# A Sellsword on its default beside an enemy Ward: the forecast's Weapon row names the Simple Sword
# with its profile and icon, no tag, as for any weapon.
func _test_forecast_names_default() -> void:
	var session: CombatSession = _session()
	var who: String = _place(session, "sellsword", PLAYER, Vector2i(0, 0))
	var foe: String = _place(session, "ward", ENEMY, Vector2i(1, 0), "simple_lance")
	if who.is_empty() or foe.is_empty() or not _open(session):
		return
	var model: ForecastViewModel = ForecastViewModel.new(
			session, UnitTurnCommand.new(0, who, ATTACK, foe)
	)
	var row: ForecastViewModel.Row = model.row("Weapon")
	var sword: WeaponDefinition = _catalog.weapon("simple_sword")
	var expected: String = "Simple Sword"
	if sword.profile != WeaponProfile.Profile.NONE:
		expected = "Simple Sword (%s)" % [
			(WeaponProfile.Profile.find_key(sword.profile) as String).capitalize(),
		]
	var actual: String = ""
	if row != null:
		actual = "%s %s" % [row.actor, row.actor_icon != null and row.actor_icon == sword.icon]
	_same("forecast: the Weapon row names the default, untagged", actual, "%s true" % [expected])


# What every battle surface shows of unit_id's weapons on session: the token's Weapon and Pouch
# slot tooltips, the unit detail's Weapon and Stowed rows and the HUD unit panel's weapon and
# stowed lines, each as its name (or -), "tag" or -, and for an icon, "icon" when it is the named
# weapon's catalog icon. Every scene is freed before it returns.
func _shown(session: CombatSession, unit_id: String) -> String:
	var parts: PackedStringArray = []
	var host: CanvasLayer = CanvasLayer.new()
	_root.add_child(host)
	var layer: UnitInfoLayer = LAYER_SCENE.instantiate()
	host.add_child(layer)
	var token: UnitToken = TOKEN_SCENE.instantiate()
	host.add_child(token)
	token.position = Vector2(200.0, 200.0)
	layer.add_info(unit_id, token)
	layer.bind(session)
	layer.follow(Transform2D.IDENTITY)
	layer.set_items_shown(true)
	var slots: ItemSlots = layer.info_of(unit_id).get_item_slots()
	for at: ItemSlotViewModel.Slot in [WEAPON, POUCH]:
		var label: String = "tip %s" % ["W" if at == WEAPON else "P"]
		var icon: ItemSlotIcon = slots.icon_of(at)
		layer.point_at_slot(icon)
		var tip: GameTooltip = layer.get_tip()
		if layer.get_pointed_slot() == null:
			parts.append("%s -" % [label])
			continue
		parts.append("%s %s %s %s" % [
			label, tip.get_texts()[0], "tag" if tip.is_default_tag_shown() else "-",
			_icon_word(icon.view.icon, icon.view.name),
		])
	host.get_parent().remove_child(host)
	host.free()

	var detail: UnitDetailPanel = DETAIL_SCENE.instantiate()
	_root.add_child(detail)
	detail.show_detail(UnitDetailViewModel.build(session, unit_id))
	# A stowed weapon is the Pouch card's.
	for path: NodePath in [^"%WeaponRow", ^"%PouchRow"]:
		var row: DetailGearRow = detail.get_node(path) as DetailGearRow
		var label: String = "row %s" % ["W" if path == ^"%WeaponRow" else "S"]
		if row == null or not row.visible or row.get_texts()[1] == row.empty_text:
			parts.append("%s -" % [label])
			continue
		parts.append("%s %s %s %s" % [
			label, row.get_texts()[1], "tag" if row.is_default_tag_shown() else "-",
			_icon_word(row.get_icon(), row.get_texts()[1]),
		])
	detail.free()

	var panel: UnitPanel = PANEL_SCENE.instantiate()
	_root.add_child(panel)
	var view: HudViewModel.UnitView = HudViewModel.unit_view(session, unit_id)
	panel.show_unit(view)
	parts.append("panel W %s %s" % [
		view.weapon_name if not view.weapon_name.is_empty() else "-",
		"tag" if panel.is_weapon_tag_shown() else "-",
	])
	parts.append("panel S %s" % [
		"-" if view.stowed_name.is_empty() else "%s %s" % [
			view.stowed_name, "tag" if panel.is_stowed_tag_shown() else "-",
		],
	])
	panel.free()
	return " | ".join(parts)


# "icon" when icon is the catalog icon of the weapon named shown_name, else "no icon".
func _icon_word(icon: Texture2D, shown_name: String) -> String:
	for resource: Resource in EffectCatalog.all_of(EffectCatalog.Kind.WEAPON):
		var weapon: WeaponDefinition = resource as WeaponDefinition
		if weapon != null and weapon.display_name == shown_name:
			return "icon" if icon != null and icon == weapon.icon else "no icon"
	return "no icon"


# A battle on a row of Plain 6 tiles wide, rolling as forecast, with its own allocator.
func _session() -> CombatSession:
	var layout: MapLayout = MapLayout.new()
	layout.map_id = "default_weapon_ui"
	var plain: MapLayout.Terrain = MapLayout.Terrain.from_definition(
			MapLoader.load_terrain("plain")
	)
	for column: int in 6:
		layout.set_terrain(Vector2i(column, 0), plain)
	return CombatSession.new(
			0, PackedInt32Array([0]), MapGrid.new(layout), ForecastRolls.new(),
			InstanceIdAllocator.new()
	)


# Loads a new unit of type_id on tile: weapon_id in its Weapon slot (empty: none, so a player unit
# holds its default) and pouch_id in its Pouch, each minted and labelled by its name as a run's
# items are. Its id, or empty with a failed case.
func _place(
		session: CombatSession,
		type_id: String,
		side: CombatFact.CombatSide,
		tile: Vector2i,
		weapon_id: String = "",
		pouch_id: String = "",
		is_upgraded: bool = false
) -> String:
	var ids: InstanceIdAllocator = session.ids
	var unit_id: String = (
			ids.next_unit_id(type_id) if side == PLAYER else ids.next_enemy_id(type_id)
	)
	var unit: UnitInstance = UnitInstance.new(unit_id, type_id)
	unit.is_upgraded = is_upgraded
	var items: Dictionary[String, ItemInstance] = {}
	unit.weapon_id = _add_item(items, ids, weapon_id)
	unit.pouch_id = _add_item(items, ids, pouch_id)
	var seat: int = 0 if side == PLAYER else -1
	var loaded: Loadout.LoadedUnit = Loadout.load_unit(_catalog, unit, items, side, seat, ids)
	if not loaded.is_loaded() or not loaded.problems.is_empty():
		_check.call("%s: loads" % [type_id], false, str(loaded.problems))
		return ""
	for record: CombatState.WeaponStats in loaded.weapons:
		session.state.add_weapon(record)
	for instance: EffectInstance in loaded.effects:
		session.engine.register(instance)
	loaded.state.tile = tile
	if not session.add_unit(loaded.state, loaded.bases):
		_check.call("%s: placed" % [type_id], false, str(tile))
		return ""
	return unit_id


# A new instance of definition_id in items, labelled by its name; its id, or empty for none.
func _add_item(
		items: Dictionary[String, ItemInstance], ids: InstanceIdAllocator, definition_id: String
) -> String:
	if definition_id.is_empty():
		return ""
	var definition: ItemDefinition = _catalog.item(definition_id)
	var label: String = definition_id if definition == null else definition.display_name
	var item: ItemInstance = ItemInstance.new(ids.next_item_id(label), definition_id)
	items[item.instance_id] = item
	return item.instance_id


# Opens the battle and plays its opening facts; false, with a failed case, if refused.
func _open(session: CombatSession) -> bool:
	var opened: CombatSession.FactBatch = session.open_battle()
	if opened.is_rejected():
		_check.call("default weapon UI: the battle opens", false, opened.rejected_reason)
		return false
	session.playback.play_all()
	return true


# A request for map on catalog with army as seat 0's, its opening swap window off.
func _request(
		army: CampaignSession.Army, catalog: EffectCatalog.Index, map: CombatMapDefinition
) -> CampaignSession.BattleRequest:
	var request: CampaignSession.BattleRequest = CampaignSession.BattleRequest.new()
	request.floor_number = FLOOR
	request.node = NODE
	request.pool = [map]
	request.catalog = catalog
	request.armies[0] = army
	request.opening_swap[0] = false
	return request


# value after a trip through JSON, as a save or the wire gives it.
static func _through_json(value: Dictionary) -> Dictionary:
	var parsed: Variant = JSON.parse_string(JSON.stringify(value))
	var back: Dictionary = parsed if parsed is Dictionary else {}
	return back


func _ok(case_name: String, passed: bool, detail: String = "") -> void:
	_check.call(case_name, passed, detail)


func _same(case_name: String, actual: String, expected: String) -> void:
	_check.call(case_name, actual == expected, "got \"%s\"" % [actual])
