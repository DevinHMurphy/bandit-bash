# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     lost_map_heals.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

class_name LostMapHeals
extends VBoxContainer
## On a lost co-op map's results, what the seat's Combat ended heirlooms healed anyway: a
## [RecapHealLine] per heirloom ([member CombatResultsModel.lost_map_heals]) reading
## [code]Blood Mead: your units heal, 18 HP in all[/code]. Hidden when none healed.
##
## The [VictoryOverlay] shows it under the "Map lost" ribbon. Takes no focus or clicks.
##
## @tutorial(Commanders plan, UL26): docs/plans/2026-11-30-commanders.md

const LINE_SCENE: PackedScene = preload("res://ui/campaign/victory/recap_heal_line.tscn")


## Shows a line per heal of [param lines], each icon pulsing once; hidden for none. Call once it
## is in the tree.
func show_heals(lines: Array[CombatResultsModel.HealLine]) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for line: CombatResultsModel.HealLine in lines:
		var shown: RecapHealLine = LINE_SCENE.instantiate()
		add_child(shown)
		shown.show_heal(line, CombatResultsModel.lost_map_heal_text(line))
		shown.pulse()
	visible = not lines.is_empty()


## Each line's text, in order, for tests.
func get_texts() -> PackedStringArray:
	var texts: PackedStringArray = []
	for line: RecapHealLine in get_lines():
		texts.append(line.get_text())
	return texts


## The lines shown, in order.
func get_lines() -> Array[RecapHealLine]:
	var lines: Array[RecapHealLine] = []
	for child: Node in get_children():
		if child is RecapHealLine and not child.is_queued_for_deletion():
			lines.append(child as RecapHealLine)
	return lines
