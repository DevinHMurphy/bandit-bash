# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     route_recorder.gd
# Author:
# Created:  November 29, 2026
# Modified: November 29, 2026
# ==============================================================================

extends Node
## Stands in for [code]SceneRouter[/code] under a harness branch, named so: it records each route
## for everyone the host sends that branch, in order, and moves nothing. Its RPC matches
## [code]SceneRouter[/code]'s own, so the host's route reaches it as it would a client's router.

## Each screen the host routed this branch to, oldest first.
var routes: Array[int] = []


@rpc("authority", "reliable", "call_local")
func _networked_goto_screen(screen: int) -> void:
	routes.append(screen)
