# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     hosted_screen.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name HostedScreen
extends RefCounted
## Shows a screen in its own [ScreenHost] for a test, at once: the run bar, the hint bar and the
## heirlooms the screen asks for are the host's, as in play. [method add] returns the screen;
## [method host_of] finds its host and [method remove] frees both. Screens that ask for no chrome
## can still be added alone. Use it from case files, loaded once the autoloads exist: the host's
## scripts name them, so a suite's own script (parsed before them) must not name this class.

# Loaded when first used, not preloaded, for the same reason.
const HOST_PATH: String = "res://ui/host/screen_host.tscn"


## Builds a host under [param root] at [param size] and puts the screen at [param path] in its
## slot now, its enter ended; returns the screen.
static func add(root: Node, path: String, size: Vector2) -> Control:
	var host_scene: PackedScene = load(HOST_PATH)
	var host: ScreenHost = host_scene.instantiate()
	root.add_child(host)
	host.set_anchors_preset(Control.PRESET_TOP_LEFT)
	host.size = size
	var scene: PackedScene = load(path)
	host.get_slot().show_screen(scene)
	host.get_slot().flush_pending()
	host.get_slot().skip()
	return host.get_screen() as Control


## The host [param screen] is shown in; null for one added alone.
static func host_of(screen: Node) -> ScreenHost:
	var node: Node = screen.get_parent() if screen != null else null
	while node != null:
		var host: ScreenHost = node as ScreenHost
		if host != null:
			return host
		node = node.get_parent()
	return null


## The host's hint bar drawing [param screen]'s hints; null for a screen added alone.
static func hint_bar_of(screen: Node) -> ControlHintBar:
	var host: ScreenHost = host_of(screen)
	return host.get_hint_bar().get_bar() if host != null else null


## The host's run bar over [param screen]; null for a screen added alone.
static func run_bar_of(screen: Node) -> RunBar:
	var host: ScreenHost = host_of(screen)
	return host.get_run_bar() if host != null else null


## Frees [param screen] and its host, or the screen alone when it has none.
static func remove(screen: Node) -> void:
	if not is_instance_valid(screen):
		return
	var host: ScreenHost = host_of(screen)
	var top: Node = host if host != null else screen
	if top.get_parent() != null:
		top.get_parent().remove_child(top)
	top.free()
