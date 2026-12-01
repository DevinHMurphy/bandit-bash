# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     triangle_change.gd
# Author:
# Created:  November 19, 2026
# Modified: December 1, 2026
# ==============================================================================

@tool
class_name TriangleChange
extends ValueSource
## The weapon triangle's own change to this unit's attack: "its triangle damage change", "its
## triangle Hit change" (Tactician's Manual).
##
## The triangle is retired and changes no Hit or damage, so this is always 0 and Tactician's
## Manual does nothing. It stays only so the heirloom's resource still loads.
##
## @todo: TOD-001 - Delete with Tactician's Manual, which leaves the starting pool.
## @tutorial(Profiles and defense): docs/design/profiles-and-defense.md

## Which change of the triangle is read.
enum Part {
	## The damage change.
	DAMAGE = 0,
	## The Hit change.
	HIT = 1,
}

## Which change is read.
@export var part: Part = Part.DAMAGE


func describe() -> String:
	var changed: String = "Hit" if part == Part.HIT else "damage"
	return "its triangle %s change" % [EffectTerms.mark(changed)]


# TODO(TOD-001): delete this value source with Tactician's Manual.
## 0: the retired triangle changes nothing.
func evaluate(_ctx: EffectContext) -> float:
	# ASSUMPTION: kept, inert, until Tactician's Manual leaves the pool, since its resource loads
	# this script; not deleted outright.
	return 0.0
