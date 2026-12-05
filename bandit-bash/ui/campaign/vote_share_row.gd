# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     vote_share_row.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name VoteShareRow
extends PanelContainer
## One stop of the co-op route vote in the [RouteVoteStatus]: a bar filled to the stop's share,
## its name, and "3 of 4 · 75%" ([method share_text]), the votes counted as
## [method RouteVoteStatus.shares] counts them. Reading only; takes no input.
##
## @tutorial(UI redesign, CoopVote): docs/design/ui-redesign/revision-3.md

## The share bar's least size.[br]
## [b]Units:[/b] base units.
@export var bar_size: Vector2 = Vector2(44.0, 8.0):
	set(value):
		bar_size = value
		if not is_node_ready():
			return
		_bar.custom_minimum_size = bar_size

## The stop's [CampaignGraph] id; [constant CampaignGraph.NO_NODE] before [method show_share].
var node_id: int = CampaignGraph.NO_NODE

@onready var _bar: ProgressBar = %Bar
@onready var _name_label: Label = %Name
@onready var _count_label: Label = %Count


func _ready() -> void:
	_bar.custom_minimum_size = bar_size


## Shows stop [param id] named [param stop_name] with [param count] of [param total] votes; an
## empty bar and no count while [param total] is 0.
func show_share(id: int, stop_name: String, count: int, total: int) -> void:
	node_id = id
	_name_label.text = stop_name
	_count_label.text = share_text(count, total)
	_bar.value = 0.0 if total <= 0 else float(count) / float(total) * _bar.max_value


## The row as one line, "Floor 8 · Armory 3 of 4 · 75%", for tests.
func get_text() -> String:
	return ("%s %s" % [_name_label.text, _count_label.text]).strip_edges()


## [param count] of [param total] votes as the row reads them, "3 of 4 · 75%"; empty for a total of
## 0. The percentage is rounded to the nearest whole.
static func share_text(count: int, total: int) -> String:
	if total <= 0:
		return ""
	return "%d of %d · %d%%" % [count, total, roundi(float(count) * 100.0 / float(total))]
