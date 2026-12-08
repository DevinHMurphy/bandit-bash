# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     wedge_reason.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name WedgeReason
extends PanelContainer
## The tag beside a greyed wedge of the radial action menu, saying why the action is refused
## (CActionMenu6Greyed). [ActionMenu] shows it on pointing at the wedge or pressing its key, and
## places it just outside the wedge, on the side the wedge points to. The reason is the game's own
## ([method TurnInputModel.refusals_at]); it holds no rules.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md

## The tag's widest line before it wraps.[br]
## [b]Units:[/b] pixels.
@export_range(80.0, 480.0, 1.0) var max_width: float = 240.0

@onready var _text: Label = %Text


## Shows [param reason] with the tag's edge at [param anchor] (in the parent's space), growing away
## from the ring along [param direction]: leftward for a wedge on the left, up for one above.
func show_reason(reason: String, anchor: Vector2, direction: Vector2) -> void:
	_text.text = reason
	_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	var line_width: float = _text.get_minimum_size().x
	if line_width > max_width:
		_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_text.custom_minimum_size.x = max_width
	else:
		_text.custom_minimum_size.x = 0.0
	reset_size()
	var tag_size: Vector2 = get_combined_minimum_size()
	var at: Vector2 = anchor - tag_size * 0.5
	if absf(direction.x) > 0.3:
		at.x = anchor.x if direction.x > 0.0 else anchor.x - tag_size.x
	if absf(direction.y) > 0.3:
		at.y = anchor.y if direction.y > 0.0 else anchor.y - tag_size.y
	position = at
	visible = true


## Hides the tag.
func hide_reason() -> void:
	visible = false


## The reason shown; empty while hidden.
func get_reason() -> String:
	return _text.text if visible else ""
