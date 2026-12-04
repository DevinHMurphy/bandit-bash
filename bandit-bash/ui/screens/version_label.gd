# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     version_label.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name VersionLabel
extends Label
## The game's version in a menu's corner ("Version 0.1.0"), read from the project's
## [code]application/config/version[/code] setting, the same one the save files record. Takes no
## input.

## The text shown; [code]%s[/code] is the version.
@export var version_format: String = "Version %s"


func _ready() -> void:
	text = version_format % [str(ProjectSettings.get_setting(SaveFile.VERSION_SETTING, ""))]
