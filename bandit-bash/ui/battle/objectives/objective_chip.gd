# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     objective_chip.gd
# Author:
# Created:  December 5, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name ObjectiveChip
extends Label
## The chip at the foot of a reinforcement point on the board (CTileOverlays): "Turn N" in orange
## while a wave is due there, "Closed" in gray once it sends no more. Its text and look come from
## the [ObjectiveTileMark] it shows ([method ObjectiveTileMark.chip_text]); its styles are the
## theme's [code]ObjectiveWaveChip[/code] and [code]ObjectiveClosedChip[/code]. Placed in screen
## space by [ObjectiveChipLayer], so its text keeps the battle's floor at any zoom. Holds no rules.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The theme type of an open point's chip.
const WAVE_TYPE: StringName = &"ObjectiveWaveChip"

## The theme type of a closed point's chip.
const CLOSED_TYPE: StringName = &"ObjectiveClosedChip"


## Shows [param mark]'s chip text in its kind's style; hidden when it has none.
func show_mark(mark: ObjectiveTileMark) -> void:
	var chip: String = "" if mark == null else mark.chip_text()
	text = chip
	visible = not chip.is_empty()
	if mark != null and mark.kind == ObjectiveTileMark.Kind.POINT_CLOSED:
		theme_type_variation = CLOSED_TYPE
	else:
		theme_type_variation = WAVE_TYPE
	reset_size()
