# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     unit_panel.gd
# Author:
# Created:  November 5, 2026
# Modified: December 9, 2026
# ==============================================================================

class_name UnitPanel
extends PanelContainer
## The hovered or selected unit in the battle HUD's right column: sprite and name, "Has acted",
## HP on the shared [HpBar] with its [BlockBadge] (banned with no Block: the [BlockBanMark]),
## Stance on the shared [StanceBar], the effective grid, the weapon (led by its profile's
## [ProfileMark] icon in the unit's colour, none for None; its [DefaultTag], greyed, when a
## default), Stowed and Pouch, and a "Can't gain Block" row under Haunted's ban. A powder keg
## shows its tier by its name and its blast for the weapon. It draws the [HudViewModel.UnitView]
## [BattleHud] builds; no rules; with none it hides. Its side shows as its frame's left edge and
## its HP fill (a seat's colour, the enemy's red). Its Details button, with Unit detail's key,
## is a mouse way to the [UnitDetailPanel] ([signal details_pressed]); it never takes focus. While
## the mouse is over it ([method is_mouse_over]) [BattleHud] keeps it on its unit. In co-op a
## player unit's owner shows under its name, beside its [SeatSwatch].
##
## @tutorial(Battle HUD): docs/design/ui-redesign/decisions.md

## The Details button was clicked. [param unit_id]: the unit shown.
signal details_pressed(unit_id: String)

## The frame's theme type by side; a player unit's adds its seat ([code]UnitPanelSeat0[/code]).
const PLAYER_PANEL_TYPE: String = "UnitPanelSeat"
const ENEMY_PANEL_TYPE: StringName = &"UnitPanelEnemy"
const NEUTRAL_PANEL_TYPE: StringName = &"UnitPanelNeutral"

## The highest seat with its own frame colour; a higher one draws seat 0's.
const LAST_SEAT: int = 3

# What joins the weapon line's stats, so they wrap as one, and what parts them from the name.
const _NO_BREAK_SPACE: String = "\u00a0"
const _NAME_SEPARATOR: String = " · "

## The HP value after the bar: [code]%d[/code] HP now, then its maximum.
@export var hp_format: String = "%d / %d"

## The count on the Block shield after the bar: [code]%d[/code] Block. The shield hides at 0.
@export var block_format: String = "%d"

## The Stance value after its bar: [code]%d[/code] Stance now, then after a refresh.
@export var stance_format: String = "Stance %d / %d"

## The grid's value for DMG, HIT and CRIT when the unit can't strike (a staff, or no weapon).
@export var no_strike_text: String = "—"

## The row under the weapon while the unit can't gain Block (Haunted's ban), so the ban reads in
## words on keyboard, mouse and pad alike.[br]
## [b]Empty:[/b] the panel doesn't name the ban; the token's mark still shows it.
@export var block_ban_text: String = "Can't gain Block"

## The weapon line: [code]%s[/code] its name, then [code]%d[/code] damage, Hit and a range text.
@export var weapon_format: String = "%s · Dmg %d · Hit %d · Rng %s"

## The weapon line for a staff: [code]%s[/code] its name and a range text.
@export var staff_format: String = "%s (staff) · Rng %s"

## The weapon line when the Weapon slot is empty.
@export var no_weapon_text: String = "No weapon"

## A powder keg's name line: [code]%s[/code] its name ("Powder Keg", which its sprite keys by),
## then its tier's numeral ([method KegTierMark.numeral_of]). The unit detail's wording.[br]
## [b]Empty:[/b] the name shows alone; the token's mark still shows the tier.
@export var keg_name_format: String = UnitDetailViewModel.KEG_NAME_FORMAT

## A powder keg's line in place of the weapon line: [code]%d[/code] its splash damage
## ([member HudViewModel.UnitView.keg_splash]). The unit detail's wording.[br]
## [b]Empty:[/b] a keg shows the weapon line ([member no_weapon_text]).
@export var keg_blast_format: String = UnitDetailViewModel.KEG_BLAST_FORMAT

## The word at the header's right once the unit has acted this phase; empty hides it.
@export var acted_text: String = "Has acted"

## The chip under an enemy's name, [code]text[/code] on [code]danger_fill[/code] (5.42:1).[br]
## [b]Empty:[/b] no chip; the side shows in the frame's edge and the token on the board.
@export var enemy_chip_text: String = "Enemy"

## The Details button's word.
@export var details_text: String = "Details"

## The sprite of each unit type ([code]assets/sprites/units/unit_sprites.tres[/code]).[br]
## [b]Unset:[/b] the sprite frame stays empty.
@export var sprites: UnitSpriteTable = null

## The [UnitStatCell] scene, one per effective value.[br]
## [b]Unset:[/b] the grid doesn't show.
@export var stat_cell_scene: PackedScene = null

## Draws the Details button's key chip as the hint bar draws a key, for the device family in use.
## [b]Unset:[/b] no key chip shows.
@export var hints: ControlHintBar = null

## The action whose key the Details button's chip shows: the one that opens Unit detail.
@export var details_action: StringName = &"unit_detail"

## How tall the key chip draws a glyph, to sit in the 32-unit button.[br]
## [b]Units:[/b] pixels at the base size.
@export_range(8, 32, 1) var glyph_height: int = 16

var _view: HudViewModel.UnitView = null
var _cells: Array[UnitStatCell] = []
# The family the key chip was last drawn for; -2 before the first draw (-1 is no hint bar).
var _chip_family: int = -2
# KeyBindings.revision() when the chip was last drawn; -1 before the first draw.
var _chip_bindings: int = -1

@onready var _sprite: TextureRect = %Sprite
@onready var _name: Label = %UnitName
@onready var _side_chip: Label = %SideChip
@onready var _owner_row: Control = %OwnerRow
@onready var _owner_swatch: SeatSwatch = %OwnerSwatch
@onready var _owner: Label = %Owner
@onready var _status: Label = %Status
@onready var _hp_bar: HpBar = %HpBar
@onready var _hp: Label = %Hp
@onready var _block_badge: BlockBadge = %BlockBadge
@onready var _ban_mark: BlockBanMark = %BanMark
@onready var _stance_bar: StanceBar = %StanceBar
@onready var _stance: Label = %Stance
@onready var _stats: GridContainer = %Stats
# ASSUMPTION: (P24 469) the icon leads the weapon's name at the mark's 14 in the seat's or side's
# text colour, as the gear cards draw theirs; no board draws the panel's.
@onready var _weapon_mark: ProfileMark = %WeaponMark
@onready var _weapon: Label = %Weapon
@onready var _weapon_tag: DefaultTag = %WeaponTag
@onready var _gear_line: Control = %GearLine
@onready var _gear: Label = %Gear
@onready var _stowed_tag: DefaultTag = %StowedTag
@onready var _ban_row: Control = %BanRow
@onready var _ban: Label = %Ban
@onready var _details: Button = %DetailsButton
@onready var _details_text: Label = %DetailsText
@onready var _key_chip: Control = %KeyChip
@onready var _key: RichTextLabel = %Key


# Follows late Steam names while in the tree, so a panel taken out of it is never called.
func _enter_tree() -> void:
	CampaignLink.follow_names(_on_steam_network_member_name_changed)


func _ready() -> void:
	_details.pressed.connect(_on_details_button_pressed)
	_details_text.text = details_text
	_side_chip.text = enemy_chip_text
	_side_chip.visible = false
	_build_cells()


func _exit_tree() -> void:
	CampaignLink.unfollow_names(_on_steam_network_member_name_changed)


# The key chip follows the device in use and the bindings; drawn again only when either changes.
func _process(_delta: float) -> void:
	var family: int = hints.get_family() if is_instance_valid(hints) else -1
	if family != _chip_family or KeyBindings.revision() != _chip_bindings:
		_chip_family = family
		_chip_bindings = KeyBindings.revision()
		_draw_key_chip()


## Shows [param view]; hides for null.
func show_unit(view: HudViewModel.UnitView) -> void:
	_view = view
	visible = view != null
	if view == null:
		return
	_name.text = view.name
	if view.keg_tier > 0 and not keg_name_format.is_empty():
		_name.text = keg_name_format % [view.name, KegTierMark.numeral_of(view.keg_tier)]
	var is_player: bool = view.side == CombatFact.CombatSide.PLAYER
	var is_enemy: bool = view.side == CombatFact.CombatSide.ENEMY
	theme_type_variation = _panel_type(view)
	_name.theme_type_variation = &"UnitNameAlly" if is_player else &"UnitName"
	_sprite.texture = sprites.sprite_for(view.unit_type) if sprites != null else null
	_side_chip.visible = is_enemy and not enemy_chip_text.is_empty()
	_show_owner(view)
	_status.text = acted_text if view.has_acted else ""
	_status.visible = not _status.text.is_empty()
	_hp_bar.show_fill(_fill_of(view))
	_hp_bar.show_hp(view.hp, view.max_hp)
	_hp_bar.show_block(view.block)
	_block_badge.show_block(view.block)
	_hp.text = hp_format % [view.hp, view.max_hp]
	_stance_bar.show_stance(view.stance, view.stance_max)
	_stance.text = stance_format % [view.stance, view.stance_max]
	_show_stats(view)
	_weapon.text = _weapon_text(view)
	_weapon_mark.show_owner(view.side, view.seat)
	_weapon_mark.show_profile(view.weapon_profile)
	_weapon_mark.visible = _weapon_mark.is_shown() and view.keg_tier <= 0
	var is_default: bool = view.is_weapon_default and view.keg_tier <= 0
	_weapon_tag.visible = is_default
	_weapon.theme_type_variation = &"UnitWeaponTextDefault" if is_default else &"UnitWeaponText"
	var gear: PackedStringArray = []
	if not view.stowed_name.is_empty():
		gear.append("Stowed: %s" % [view.stowed_name])
	if not view.pouch_name.is_empty():
		gear.append("Pouch: %s" % [view.pouch_name])
	_gear.text = " · ".join(gear)
	_gear_line.visible = not gear.is_empty()
	# The Pouch holds one thing, so a stowed weapon is the gear line's only entry.
	_stowed_tag.visible = view.is_stowed_default and not view.stowed_name.is_empty()
	_ban.text = block_ban_text
	_ban_row.visible = not view.can_gain_block and not block_ban_text.is_empty()
	# One slot beside the bar: the shield while there is Block, else the ban's mark.
	_ban_mark.show_ban(not view.can_gain_block and view.block <= 0)


## Whether the mouse is over the panel while it shows, so [BattleHud] keeps it on its unit.
func is_mouse_over() -> bool:
	return is_visible_in_tree() and get_global_rect().has_point(get_global_mouse_position())


## Whether the "Enemy" chip shows, for tests.
func is_enemy_chip_shown() -> bool:
	return _side_chip.visible


## The profile icon before the weapon's name, for tests; hidden for None and a keg.
func get_weapon_mark() -> ProfileMark:
	return _weapon_mark


## Whether the [DefaultTag] shows beside the weapon line, for tests.
func is_weapon_tag_shown() -> bool:
	return _weapon_tag.visible


## Whether the [DefaultTag] shows beside the stowed weapon, for tests.
func is_stowed_tag_shown() -> bool:
	return _stowed_tag.visible


## Whether the "Can't gain Block" row shows, for tests.
func is_ban_shown() -> bool:
	return _ban_row.visible


## The owner line as shown ("Player 2's unit"), empty while hidden, for tests.
func get_owner_text() -> String:
	return _owner.text if _owner_row.visible else ""


## The owner line's swatch, for tests.
func get_owner_swatch() -> SeatSwatch:
	return _owner_swatch


## The Details button, for tests and the mouse.
func get_details_button() -> Button:
	return _details


## The Details button's key chip without markup or glyphs; empty while it is hidden, for tests.
func get_details_key_text() -> String:
	return _key.get_parsed_text() if _key_chip.visible else ""


## The HP bar, for tests.
func get_hp_bar() -> HpBar:
	return _hp_bar


## The Stance bar, for tests.
func get_stance_bar() -> StanceBar:
	return _stance_bar


## The Block shield, for tests.
func get_block_badge() -> BlockBadge:
	return _block_badge


## The ban's mark beside the HP bar, for tests.
func get_ban_mark() -> BlockBanMark:
	return _ban_mark


## The sprite shown; null with none, for tests.
func get_sprite() -> Texture2D:
	return _sprite.texture


## The view shown; null when none is.
func get_view() -> HudViewModel.UnitView:
	return _view


## Every line shown, for tests: name, status, HP, Block ("" while the shield hides), the grid
## ("DMG 10  HIT 80 …"), weapon (with plain spaces), gear, then Stance and the ban row's (""
## while hidden).
func get_texts() -> PackedStringArray:
	var stats: PackedStringArray = []
	for cell: UnitStatCell in _cells:
		if cell.visible:
			stats.append(cell.get_text())
	return PackedStringArray([
		_name.text, _status.text, _hp.text,
		_block_badge.get_text() if _block_badge.visible else "", "  ".join(stats),
		_weapon.text.replace(_NO_BREAK_SPACE, " "), _gear.text, _stance.text,
		_ban.text if _ban_row.visible else "",
	])


# One cell per effective value, made once.
func _build_cells() -> void:
	if stat_cell_scene == null:
		return
	for _stat: String in HudViewModel.EFFECTIVE_NAMES:
		var cell: UnitStatCell = stat_cell_scene.instantiate() as UnitStatCell
		if cell == null:
			push_error("UnitPanel: stat_cell_scene is not a UnitStatCell - %s" % [stat_cell_scene])
			return
		_stats.add_child(cell)
		_cells.append(cell)


# The effective grid; DMG, HIT and CRIT dash for a unit that can't strike.
func _show_stats(view: HudViewModel.UnitView) -> void:
	for i: int in _cells.size():
		var has_stat: bool = i < view.effective_values.size()
		_cells[i].visible = has_stat
		if not has_stat:
			continue
		var stat_name: String = HudViewModel.EFFECTIVE_NAMES[i]
		if i < HudViewModel.STRIKE_VALUES and not view.can_strike:
			_cells[i].show_text(stat_name, no_strike_text)
		else:
			_cells[i].show_stat(stat_name, view.effective_values[i])


# The HP fill by side, as the token's bar draws it: a seat's colour, the enemy's red, else muted.
func _fill_of(view: HudViewModel.UnitView) -> Color:
	match view.side:
		CombatFact.CombatSide.PLAYER:
			return (
					UiTokens.combat_seat_color(view.seat) if view.seat >= 0
					else UiTokens.combat_color(UiTokens.COMBAT_ALLY)
			)
		CombatFact.CombatSide.ENEMY:
			return UiTokens.combat_color(UiTokens.COMBAT_ENEMY)
	# ASSUMPTION: a breakable on neither side fills in muted grey; no board draws one (P24 225).
	return UiTokens.combat_color(UiTokens.COMBAT_TEXT_MUTED)


# The frame by side: a player unit's seat colour, the enemy's red, else the neutral border.
func _panel_type(view: HudViewModel.UnitView) -> StringName:
	match view.side:
		CombatFact.CombatSide.PLAYER:
			var seat: int = view.seat if view.seat >= 0 and view.seat <= LAST_SEAT else 0
			return StringName("%s%d" % [PLAYER_PANEL_TYPE, seat])
		CombatFact.CombatSide.ENEMY:
			return ENEMY_PANEL_TYPE
	return NEUTRAL_PANEL_TYPE


# The owner line in co-op, for a player unit: its owner named for this machine's seat, beside its
# seat's swatch; hidden in solo and for any other side.
func _show_owner(view: HudViewModel.UnitView) -> void:
	var text: String = ""
	if view.side == CombatFact.CombatSide.PLAYER:
		text = CoopViewModel.owner_text(view.seat, CampaignLink.local_coop_seat())
	_owner.text = text
	_owner_swatch.seat = view.seat if not text.is_empty() else -1
	_owner_row.visible = not text.is_empty()


func _weapon_text(view: HudViewModel.UnitView) -> String:
	if view.keg_tier > 0 and not keg_blast_format.is_empty():
		return keg_blast_format % [view.keg_splash]
	if view.weapon_name.is_empty():
		return no_weapon_text
	var reach: String = "%d" % [view.range_max]
	if view.range_min != view.range_max:
		reach = "%d-%d" % [view.range_min, view.range_max]
	if view.is_staff:
		return _break_after_name(staff_format % [view.weapon_name, reach], view.weapon_name)
	return _break_after_name(
			weapon_format % [view.weapon_name, view.weapon_damage, view.weapon_hit, reach],
			view.weapon_name
	)


# ASSUMPTION: (P24 580) the board's break: the line wraps only inside the weapon's name or after
# the " · " that follows it, so the stats move to the next line whole; the board fits no one line.
# text, led by weapon_name, with every space from the name's end on joined but the separator's
# last; as it is when the name doesn't lead it or no separator follows.
func _break_after_name(text: String, weapon_name: String) -> String:
	var cut: int = text.find(_NAME_SEPARATOR, weapon_name.length())
	if not text.begins_with(weapon_name) or cut < 0:
		return text
	var head_end: int = cut + _NAME_SEPARATOR.length() - 1
	var head: String = text.substr(weapon_name.length(), head_end - weapon_name.length())
	var stats: String = text.substr(head_end + 1)
	return "%s%s %s" % [
		weapon_name,
		head.replace(" ", _NO_BREAK_SPACE),
		stats.replace(" ", _NO_BREAK_SPACE),
	]


# The chip shows the details action's key for the family in use; hidden with no hint bar or no
# binding.
func _draw_key_chip() -> void:
	var markup: String = ""
	if is_instance_valid(hints) and hints.is_bound(details_action):
		markup = hints.key_markup(details_action, glyph_height)
	_key.text = markup
	_key_chip.visible = not markup.is_empty()


func _on_details_button_pressed() -> void:
	if _view != null:
		details_pressed.emit(_view.unit_id)


# Steam reported a name late: the owner line again.
func _on_steam_network_member_name_changed(_steam_id: int) -> void:
	if _view != null:
		_show_owner(_view)
