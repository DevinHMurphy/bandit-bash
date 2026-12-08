# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     pouch_passive_panel.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name PouchPassivePanel
extends PouchPanel
## The Pouch's trinket, key or lockpick (CPouchPassive6): its text and a note that it offers no
## action here, the trinket's, or for a key or lockpick the game's own refusal. Only Back acts.
## It holds no rules.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

@onready var _note: Label = %Note


func _ready() -> void:
	super()
	BattlePanel.chain_grid([[_back]])


## The note shown.
func get_note() -> String:
	return _note.text


func _show_view() -> void:
	_note.text = _view.note
