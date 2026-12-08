# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     run_screen_chrome.gd
# Author:
# Created:  December 7, 2026
# Modified: December 7, 2026
# ==============================================================================

class_name RunScreenChrome
extends RefCounted
## A run screen's hold on the [ScreenHost] chrome it is shown under: the host's hint bar (whose
## glyphs a [ReadyToggle] shows) and the run bar's [HeirloomBar], whose focus it follows and
## passes on as [signal heirlooms_opened] and [signal heirlooms_closed]. Outside a host (a screen
## opened alone) every getter returns null and nothing follows. The bar outlives the screen, so
## the screen calls [method release] in its [code]_exit_tree[/code], dropping the bar's focus.
## Reads no input; the screen reads the heirlooms' action and calls [method toggle_heirlooms].

## Focus moved onto the run bar's heirlooms.
signal heirlooms_opened

## Focus left the run bar's heirlooms.
signal heirlooms_closed

var _host: ScreenHost = null
var _heirlooms: HeirloomBar = null


## Finds the host [param screen] is shown in, and follows its heirlooms.
func _init(screen: Node) -> void:
	var node: Node = screen.get_parent() if screen != null else null
	while node != null and _host == null:
		_host = node as ScreenHost
		node = node.get_parent()
	if _host == null:
		return
	_heirlooms = _host.get_run_bar().get_heirloom_bar()
	_heirlooms.navigation_started.connect(_on_heirlooms_navigation_started)
	_heirlooms.navigation_ended.connect(_on_heirlooms_navigation_ended)


## The host's hint bar; null outside a host.
func get_hint_bar() -> ControlHintBar:
	return _host.get_hint_bar().get_bar() if is_instance_valid(_host) else null


## The run bar's heirlooms; null outside a host or once released.
func get_heirlooms() -> HeirloomBar:
	return _heirlooms if is_instance_valid(_heirlooms) else null


## Whether focus is on the run bar's heirlooms.
func is_on_heirlooms() -> bool:
	return is_instance_valid(_heirlooms) and _heirlooms.is_navigable()


## Moves focus onto the run bar's heirlooms, or back off them.
func toggle_heirlooms() -> void:
	if not is_instance_valid(_heirlooms):
		return
	if _heirlooms.is_navigable():
		_heirlooms.close_focus()
	else:
		_heirlooms.open_focus()


## Moves focus back off the run bar's heirlooms, if it is on them.
func close_heirlooms() -> void:
	if is_on_heirlooms():
		_heirlooms.close_focus()


## Lets go of the heirlooms, their focus dropped.
func release() -> void:
	if not is_instance_valid(_heirlooms):
		_heirlooms = null
		return
	_heirlooms.set_navigable(false)
	if _heirlooms.navigation_started.is_connected(_on_heirlooms_navigation_started):
		_heirlooms.navigation_started.disconnect(_on_heirlooms_navigation_started)
	if _heirlooms.navigation_ended.is_connected(_on_heirlooms_navigation_ended):
		_heirlooms.navigation_ended.disconnect(_on_heirlooms_navigation_ended)
	_heirlooms = null


func _on_heirlooms_navigation_started() -> void:
	heirlooms_opened.emit()


func _on_heirlooms_navigation_ended() -> void:
	heirlooms_closed.emit()
