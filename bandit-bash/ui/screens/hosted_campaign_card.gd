# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     hosted_campaign_card.gd
# Author:
# Created:  December 4, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name HostedCampaignCard
extends PanelContainer
## The campaign this save file hosts, on the Main Menu: its floor, how many play and when it was
## last played, then one [HostedPlayerRow] per seat with the player's name and commander. The host
## seat reads [member host_name]; the others their Steam names, read now and redrawn as Steam sends
## them ([signal SteamNetwork.member_name_changed]), "Player N" while none is known
## ([method CampaignLink.shown_name]). Shows what it is given ([method show_campaign]); takes no
## input or focus.

## The players line: the player count, then when the campaign was last played.
const PLAYERS_FORMAT: String = "%d players, last played %s"

const _ROW_SCENE: PackedScene = preload("res://ui/screens/hosted_player_row.tscn")

## How the host seat, this machine's player, is named.
@export var host_name: String = "You (host)"

## Each unit type's map sprite, for the commanders.[br]
## [b]Unset:[/b] no sprites show.
@export var sprites: UnitSpriteTable = null

var _steam_ids: PackedStringArray = []
var _commander_type_ids: PackedStringArray = []

@onready var _floor_label: Label = %Floor
@onready var _players_label: Label = %Players
@onready var _rows: VBoxContainer = %Rows


func _ready() -> void:
	SteamNetwork.member_name_changed.connect(_on_steam_network_member_name_changed)


## Shows the campaign of [param steam_ids] (decimal strings, in seat order, the host first) with
## [param commander_type_ids] by the same index, on floor [param floor_number] of
## [param floor_count] (0: no count), last played at [param last_opened] (Unix seconds, UTC).
func show_campaign(
		steam_ids: PackedStringArray,
		commander_type_ids: PackedStringArray,
		floor_number: int,
		floor_count: int,
		last_opened: int
) -> void:
	_steam_ids = steam_ids
	_commander_type_ids = commander_type_ids
	_floor_label.text = RunSummaryText.floor_text(floor_number, floor_count)
	_players_label.text = PLAYERS_FORMAT % [
		steam_ids.size(), RunSummaryText.short_date(last_opened),
	]
	_draw_rows()


## The players line shown.
func get_players_text() -> String:
	return _players_label.text


## The seat rows, host first.
func get_rows() -> Array[HostedPlayerRow]:
	var shown: Array[HostedPlayerRow] = []
	for child: Node in _rows.get_children():
		var row: HostedPlayerRow = child as HostedPlayerRow
		if row != null and not row.is_queued_for_deletion():
			shown.append(row)
	return shown


func _draw_rows() -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for seat: int in _steam_ids.size():
		var type_id: String = ""
		if seat < _commander_type_ids.size():
			type_id = _commander_type_ids[seat]
		var row: HostedPlayerRow = _ROW_SCENE.instantiate()
		_rows.add_child(row)
		var sprite: Texture2D = sprites.sprite_for(type_id) if sprites != null else null
		var name_shown: String = seat_name(seat, _steam_ids[seat], host_name)
		row.show_player(seat, name_shown, RunSummaryText.unit_name(type_id), sprite)


func _on_steam_network_member_name_changed(steam_id: int) -> void:
	if _steam_ids.has(str(steam_id)):
		_draw_rows()


## How a hosted campaign names [param seat], whose Steam id is [param steam_id_text] (decimal):
## the host seat, this machine's player, [param host_label]; another its Steam name read now, else
## "Player N" ([method CampaignLink.shown_name]).
static func seat_name(seat: int, steam_id_text: String, host_label: String) -> String:
	if seat == CampaignData.HOST_SEAT:
		return host_label
	var steam_id: int = steam_id_text.to_int()
	var steam_name: String = ""
	if SteamManager.is_available and CampaignLink.is_steam_account(steam_id):
		steam_name = SteamNetwork.get_member_name(steam_id)
	return CampaignLink.shown_name(seat, steam_id, steam_name)
