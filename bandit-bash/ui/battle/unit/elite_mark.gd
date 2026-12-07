# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     elite_mark.gd
# Author:
# Created:  November 19, 2026
# Modified: December 5, 2026
# ==============================================================================

class_name EliteMark
extends BadgeGlyph
## The mark on an elite's [UnitInfo]: an enemy with a prefix (RF-025), so the board shows it
## without opening the unit's detail. A badge in the unit's badge column ([BadgeGlyph]): MDI's
## decagram, a seal, in the light text colour, so it never reads as a leader's gold crown, which
## stacks with it in the same column. Holds no rules.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

# ASSUMPTION: the decagram (F076C) as the elite mark, pending the user's word: no other glyph
# table uses it, and it isn't a crown, a star (Signature) or a shield (Defend).


## Shows the mark while [param is_elite].
func show_elite(is_elite: bool) -> void:
	visible = is_elite
