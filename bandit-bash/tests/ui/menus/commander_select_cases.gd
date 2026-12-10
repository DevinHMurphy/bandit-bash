# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     commander_select_cases.gd
# Author:
# Created:  November 30, 2026
# Modified: December 9, 2026
# ==============================================================================

extends RefCounted
## The commander select for tests/ui/menus/run_all.gd: the model lists the Mercenary commanders in
## the faction's order; the picker opens on the faction's default, the New Run screen's too, and
## its carousel wraps both ways; the detail shows each commander's stat tiles (Stance second), the
## faction and weapons, the default weapon, trait, heirloom and army from data, and a commander
## with no portrait shows its sprite scaled ×7.5 (240 units) with nearest filtering, one with a
## portrait that; keyboard (arrows, A / D, Q / E) and pad (d-pad, left stick, LB / RB) step, Enter
## and A confirm the selected commander, Esc and B go back, and up, down and Tab leave focus on the
## carousel. Mouse clicks are walked by the suite itself on the real New Run screen. Saves nothing.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/menus"

const PICKER_SCENE: String = "res://ui/run_setup/commander_picker.tscn"
const NEW_RUN_SCENE: String = "res://ui/screens/new_run_screen.tscn"

const FACTION: String = "mercenary"
const SERJEANT: String = "serjeant"
const IRON_VIPER: String = "iron_viper"
const BERSERKER: String = "berserker"
# The faction's commanders in its order (data/factions/mercenary.tres).
const ORDER: PackedStringArray = [SERJEANT, IRON_VIPER, BERSERKER]

# The fallback portrait's scale (commander_detail.tscn) and the map sprites' edge.
const FALLBACK_SCALE: float = 7.5
const SPRITE_SIDE: float = 32.0
# The stat line's tiles: HP, Stance, MGT, SPD, DEF, RES, MOV, CON.
const STAT_TILES: int = 8

# Pad inputs: the right and left shoulders, as project.godot binds target_next / target_prev.
const RIGHT_SHOULDER: JoyButton = JOY_BUTTON_RIGHT_SHOULDER
const LEFT_SHOULDER: JoyButton = JOY_BUTTON_LEFT_SHOULDER

var _check: Callable
var _root: Window = null
var _catalog: EffectCatalog.Index = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the scenes are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_catalog = EffectCatalog.index()


## Runs every case.
func run() -> void:
	_test_model_order()
	_test_opens_and_wraps()
	_test_detail_from_data()
	_test_portrait_fallback()
	_test_keyboard()
	_test_pad()
	_test_new_run_screen()


# The model lists the faction's commanders in its order, with its name.
func _test_model_order() -> void:
	var model: CommanderSelectModel = CommanderSelectModel.build(FACTION)
	var faction: FactionDefinition = _catalog.faction(FACTION)
	_check.call("commander select: the model lists the Mercenary commanders in the faction's order", (
			faction != null
			and model.type_ids() == faction.commander_ids
			and model.type_ids() == ORDER
			and model.faction_name == faction.display_name
	), "%s" % [model.type_ids()])


# The picker opens on the Serjeant, the centre card selected with its neighbours either side, all
# one size (the selection is the pressed look); it wraps both ways.
func _test_opens_and_wraps() -> void:
	var picker: CommanderPicker = _add_picker()
	var carousel: CommanderCarousel = picker.get_carousel()
	var cards: Array[CommanderCard] = carousel.get_cards()
	var opened: String = picker.get_selected_type_id()
	_check.call("commander select: it opens on the Serjeant, centred, its neighbours either side", (
			opened == SERJEANT
			and cards.size() == 3
			and cards[1].get_type_id() == SERJEANT and cards[1].is_selected()
			and cards[0].get_type_id() == BERSERKER and not cards[0].is_selected()
			and cards[2].get_type_id() == IRON_VIPER and not cards[2].is_selected()
			and cards[1].get_sprite_side() == cards[0].get_sprite_side()
			and picker.get_faction_name() == "Mercenary"
	), "%s; %s" % [opened, _card_ids(cards)])
	var seen: PackedStringArray = []
	for _step: int in ORDER.size():
		carousel.step(1)
		seen.append(picker.get_selected_type_id())
	_check.call("commander select: next walks the faction's order and wraps to the first", (
			seen == PackedStringArray([IRON_VIPER, BERSERKER, SERJEANT])
	), str(seen))
	carousel.step(-1)
	var back: String = picker.get_selected_type_id()
	_check.call("commander select: previous from the first wraps to the last", (
			back == BERSERKER
			and picker.get_detail().get_entry().type_id == BERSERKER
	), back)
	_remove(picker)


# Each commander's detail, read against its definition: name, faction and weapons, the stat tiles
# HP / Stance / MGT / SPD / DEF / RES / MOV / CON, the default weapon's line, the trait and the
# heirloom (name, icon, generated text) and the army's names and sprites.
func _test_detail_from_data() -> void:
	var picker: CommanderPicker = _add_picker()
	var detail: CommanderDetail = picker.get_detail()
	var sprites: UnitSpriteTable = detail.sprites
	for i: int in ORDER.size():
		var type_id: String = ORDER[i]
		picker.get_carousel().select(i)
		var definition: UnitTypeDefinition = _catalog.unit_type(type_id)
		var heirloom: HeirloomDefinition = _catalog.heirloom(definition.commander_heirloom_id)
		var problems: PackedStringArray = []
		if (detail.get_node(^"%NameLabel") as Label).text != definition.display_name:
			problems.append("name")
		var weapon_names: PackedStringArray = []
		for weapon_type: String in definition.weapon_types:
			weapon_names.append(weapon_type.capitalize())
		var weapons: String = (detail.get_node(^"%Weapons") as Label).text
		if weapons != detail.weapons_format % ["Mercenary", ", ".join(weapon_names)]:
			problems.append("weapons '%s'" % [weapons])
		var stat_line: CommanderStatLine = detail.get_stat_line()
		if stat_line.get_value_text(detail.stance_name) != str(definition.stance):
			problems.append("stance %s" % [stat_line.get_value_text(detail.stance_name)])
		if stat_line.get_names().size() != STAT_TILES or stat_line.get_names()[1] != "Stance":
			problems.append("tiles %s" % [stat_line.get_names()])
		var weapon: WeaponDefinition = _catalog.weapon(definition.starting_weapon_id)
		var weapon_line: String = detail.get_weapon_row().get_line()
		if weapon == null or not weapon_line.begins_with("Dmg %d · Hit %d · " % [
			weapon.damage, weapon.hit,
		]):
			problems.append("weapon line '%s'" % [weapon_line])
		for stat: CombatValue.Stat in CommanderSelectModel.STAT_ORDER:
			var stat_name: String = CombatValue.Stat.find_key(stat) as String
			var expected: int = definition.base_stats.get(stat, 0)
			if stat_line.get_value_text(stat_name) != str(expected):
				problems.append("%s %s" % [stat_name, stat_line.get_value_text(stat_name)])
		if (detail.get_node(^"%TraitName") as Label).text != definition.trait_name:
			problems.append("trait name")
		if detail.get_trait_text().marked_text != "\n".join(definition.describe_marked()):
			problems.append("trait text")
		if (
				heirloom == null
				or (detail.get_node(^"%HeirloomName") as Label).text != heirloom.display_name
				or (detail.get_node(^"%HeirloomIcon") as TextureRect).texture != heirloom.icon
				or detail.get_heirloom_text().marked_text != "\n".join(heirloom.describe_marked())
		):
			problems.append("heirloom")
		var army_names: PackedStringArray = []
		var army_sprites: Array[Texture2D] = []
		for unit_type_id: String in definition.starting_unit_type_ids:
			army_names.append(_catalog.unit_type(unit_type_id).display_name)
			army_sprites.append(sprites.sprite_for(unit_type_id))
		if (
				detail.get_army_row().get_names() != army_names
				or detail.get_army_row().get_sprites() != army_sprites
				or army_names.size() != 3
		):
			problems.append("army %s" % [detail.get_army_row().get_names()])
		_check.call("commander select: %s's detail shows its data" % [type_id], (
				problems.is_empty()
		), ", ".join(problems))
	_remove(picker)


# No portrait: the map sprite at ×7.5 with nearest filtering. A portrait in the table: it shows.
func _test_portrait_fallback() -> void:
	var picker: CommanderPicker = _add_picker()
	var detail: CommanderDetail = picker.get_detail()
	var portrait_rect: TextureRect = detail.get_portrait_rect()
	var side: float = SPRITE_SIDE * FALLBACK_SCALE
	var sprite: Texture2D = detail.sprites.sprite_for(SERJEANT)
	_check.call("commander select: a commander with no portrait shows its sprite ×7.5, nearest", (
			is_equal_approx(detail.fallback_scale, FALLBACK_SCALE)
			and detail.portraits != null
			and detail.portraits.portrait_for(SERJEANT) == null
			and detail.is_portrait_fallback()
			and sprite != null
			and detail.get_portrait() == sprite
			and portrait_rect.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
			and portrait_rect.custom_minimum_size == Vector2(side, side)
	), "fallback %s, filter %d, size %s" % [
		detail.is_portrait_fallback(), portrait_rect.texture_filter,
		portrait_rect.custom_minimum_size,
	])
	var staged: CommanderPortraits = CommanderPortraits.new()
	var art: ImageTexture = ImageTexture.create_from_image(
			Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	)
	staged.portraits[SERJEANT] = art
	detail.portraits = staged
	detail.show_entry(detail.get_entry())
	_check.call("commander select: a commander with a portrait shows it instead", (
			not detail.is_portrait_fallback() and detail.get_portrait() == art
	))
	_remove(picker)


# Keyboard: arrows, A / D and Q / E step; up, down and Tab keep focus on the carousel; Enter
# confirms the selected commander; Esc goes back.
func _test_keyboard() -> void:
	var picker: CommanderPicker = _add_picker()
	var confirmed: Array[String] = []
	var backs: Array[int] = [0]
	picker.confirmed.connect(func(type_id: String) -> void: confirmed.append(type_id))
	picker.back_requested.connect(func() -> void: backs[0] += 1)
	picker.focus_carousel()
	var carousel: CommanderCarousel = picker.get_carousel()
	var seen: PackedStringArray = []
	for key: Key in [KEY_RIGHT, KEY_D, KEY_A, KEY_LEFT, KEY_E, KEY_Q, KEY_LEFT]:
		_press_key(key)
		seen.append(picker.get_selected_type_id())
	_check.call("commander select (keyboard): arrows, A / D and Q / E step and wrap", (
			seen == PackedStringArray([
				IRON_VIPER, BERSERKER, IRON_VIPER, SERJEANT, IRON_VIPER, SERJEANT, BERSERKER,
			])
	), str(seen))
	for key: Key in [KEY_DOWN, KEY_UP, KEY_TAB]:
		_press_key(key)
	_check.call("commander select (keyboard): up, down and Tab leave focus on the carousel", (
			carousel.has_focus() and carousel.get_cards()[1].has_focus_look()
	), str(_root.gui_get_focus_owner()))
	_press_key(KEY_ENTER)
	_press_key(KEY_ESCAPE)
	_check.call("commander select (keyboard): Enter confirms the selected one, Esc goes back", (
			confirmed.size() == 1 and confirmed[0] == BERSERKER and backs[0] == 1
	), "%s; backs %d" % [confirmed, backs[0]])
	_remove(picker)


# Pad: the d-pad, the left stick and LB / RB step; A confirms; B goes back.
func _test_pad() -> void:
	var picker: CommanderPicker = _add_picker()
	var confirmed: Array[String] = []
	var backs: Array[int] = [0]
	picker.confirmed.connect(func(type_id: String) -> void: confirmed.append(type_id))
	picker.back_requested.connect(func() -> void: backs[0] += 1)
	picker.focus_carousel()
	var seen: PackedStringArray = []
	_press_pad(JOY_BUTTON_DPAD_RIGHT)
	seen.append(picker.get_selected_type_id())
	_push_stick(1.0)
	seen.append(picker.get_selected_type_id())
	_press_pad(RIGHT_SHOULDER)
	seen.append(picker.get_selected_type_id())
	_press_pad(LEFT_SHOULDER)
	seen.append(picker.get_selected_type_id())
	_push_stick(-1.0)
	seen.append(picker.get_selected_type_id())
	_press_pad(JOY_BUTTON_DPAD_LEFT)
	seen.append(picker.get_selected_type_id())
	_check.call("commander select (pad): the d-pad, the left stick and LB / RB step and wrap", (
			seen == PackedStringArray([
				IRON_VIPER, BERSERKER, SERJEANT, BERSERKER, IRON_VIPER, SERJEANT,
			])
	), str(seen))
	_press_pad(JOY_BUTTON_DPAD_RIGHT)
	_press_pad(JOY_BUTTON_A)
	_press_pad(JOY_BUTTON_B)
	_check.call("commander select (pad): A confirms the selected one, B goes back", (
			confirmed.size() == 1 and confirmed[0] == IRON_VIPER and backs[0] == 1
	), "%s; backs %d" % [confirmed, backs[0]])
	_remove(picker)


# The New Run screen opens its picker on the faction's default with the carousel to take focus.
func _test_new_run_screen() -> void:
	var scene: PackedScene = load(NEW_RUN_SCENE) as PackedScene
	var screen: Control = scene.instantiate() as Control
	_root.add_child(screen)
	var picker: CommanderPicker = screen.call(&"get_picker")
	var start: Button = picker.get_confirm_button()
	_check.call("new run: the picker opens on the faction's default; Start run gold-filled", (
			picker.get_selected_type_id() == CampaignService.default_commander_type_id()
			and picker.get_selected_type_id() == SERJEANT
			and start.text == "Start run"
			and start.theme_type_variation == &"AccentFillButton"
			and start.focus_mode == Control.FOCUS_NONE
			and picker.get_carousel().focus_mode == Control.FOCUS_ALL
	), picker.get_selected_type_id())
	_remove(screen)


func _add_picker() -> CommanderPicker:
	var scene: PackedScene = load(PICKER_SCENE) as PackedScene
	var picker: CommanderPicker = scene.instantiate() as CommanderPicker
	_root.add_child(picker)
	picker.show_model(CommanderSelectModel.build(FACTION), SERJEANT)
	return picker


func _remove(node: Node) -> void:
	_root.remove_child(node)
	node.free()


static func _card_ids(cards: Array[CommanderCard]) -> PackedStringArray:
	var ids: PackedStringArray = []
	for card: CommanderCard in cards:
		ids.append(card.get_type_id())
	return ids


# A press and release of key, by its physical position and keycode (tests/ui/ui_suite.gd).
func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)


func _press_pad(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = is_down
		_root.push_input(event, true)


# The left stick pushed to value along x, then let go.
func _push_stick(value: float) -> void:
	for amount: float in [value, 0.0]:
		var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
		event.device = 0
		event.axis = JOY_AXIS_LEFT_X
		event.axis_value = amount
		_root.push_input(event, true)
