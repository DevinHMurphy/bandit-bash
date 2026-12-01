# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     lobby_commander_chip.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

class_name LobbyCommanderChip
extends HBoxContainer
## A lobby member's commander in its row: the commander's map sprite and name. On this machine's
## own row it is the Commander button instead, which reports a press ([signal pick_pressed]) for
## the lobby to open the picker; while the pick is locked the button is disabled and the reason
## shows beside it, so a pad user, who can't focus a disabled button, still reads it. Shows what
## the lobby gives it and holds no rules. Reads no input action.

## The own row's Commander button was pressed.
signal pick_pressed()

## The unit sprites by unit type, as the board's tokens draw them.[br]
## [b]Unset:[/b] the chip shows the name only.
@export var sprites: UnitSpriteTable = null

# ASSUMPTION: the own row's chip is the Commander button itself, named "Commander: <name>", with
# the lock reason as muted text beside it.
## The own row's button text: [code]%s[/code] the commander's name.
@export var pick_format: String = "Commander: %s"

# What show_commander() was given, kept so a chip built while its lobby is out of the tree (the
# router keeps screens) draws it once it enters.
var _type_id: String = ""
var _commander_name: String = ""
var _is_own: bool = false
var _lock_reason: String = ""

@onready var _sprite: TextureRect = %Sprite
@onready var _name: Label = %NameLabel
@onready var _reason: Label = %Reason


func _ready() -> void:
	get_pick_button().pressed.connect(_on_pick_button_pressed)
	_apply()


## Shows the commander [param type_id]. [param is_own]: this machine's row, which shows the
## Commander button. [param lock_reason]: why the own pick can't change now, which disables the
## button; empty when it can.
func show_commander(type_id: String, is_own: bool, lock_reason: String = "") -> void:
	_type_id = type_id
	var definition: UnitTypeDefinition = EffectCatalog.index().unit_type(type_id)
	_commander_name = definition.display_name if definition != null else type_id
	_is_own = is_own
	_lock_reason = lock_reason
	if is_node_ready():
		_apply()


## The commander shown, a unit type id.
func get_type_id() -> String:
	return _type_id


## The commander's name, as shown on the label or the button.
func get_commander_name() -> String:
	return _commander_name


## The own row's Commander button, hidden on another member's row. Found by its unique name, so
## it answers before the chip is ready too.
func get_pick_button() -> Button:
	return get_node(^"%PickButton") as Button


## Why the own pick is locked, as shown; empty when it isn't.
func get_reason_text() -> String:
	return _lock_reason if _is_own else ""


## The sprite shown; null when the table has none for the commander.
func get_sprite() -> Texture2D:
	return sprites.sprite_for(_type_id) if sprites != null else null


func _apply() -> void:
	var pick_button: Button = get_pick_button()
	_sprite.texture = get_sprite()
	_name.text = _commander_name
	_name.visible = not _is_own
	pick_button.visible = _is_own
	pick_button.text = pick_format % [_commander_name]
	pick_button.disabled = not _lock_reason.is_empty()
	pick_button.tooltip_text = _lock_reason
	_reason.text = _lock_reason
	_reason.visible = _is_own and not _lock_reason.is_empty()


func _on_pick_button_pressed() -> void:
	pick_pressed.emit()
