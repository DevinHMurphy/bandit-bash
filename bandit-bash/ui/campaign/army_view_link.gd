# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     army_view_link.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name ArmyViewLink
extends RefCounted
## Ties a run screen's [ArmyView] to the screen's [CampaignLink], to view the army and scrap
## convoy items (game-vision.md, Inventory: gear changes only where it is gained or at a Camp):
## [method open] shows it for the link's seat on Gear and remembers focus; the view's commands go
## through the link; a batch redraws it when it touches the seat or focus has left it (a screen's
## own redraw may take focus); a refusal shows on its status line. Closing gives focus back, or to
## the fallback, and reports [signal closed], so the screen restores its hint context. The screen
## reads open_army itself, so its own panels decide when the army may open. Connect it after the
## screen's own link handlers, so the view redraws last.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The view closed, focus given back.
signal closed()

var _view: ArmyView = null
var _link: CampaignLink = null
var _fallback: Control = null
var _focus_before: Control = null


## Follows [param view] for [param link]'s seat; [param fallback] takes focus on close when the
## control that had it is gone or hidden.
func _init(view: ArmyView, link: CampaignLink, fallback: Control) -> void:
	_view = view
	_link = link
	_fallback = fallback
	_view.command_ready.connect(_on_view_command_ready)
	_view.closed.connect(_on_view_closed)
	_link.batch_resolved.connect(_on_link_batch_resolved)
	_link.refused.connect(_on_link_refused)


## Opens the view on Gear to view and scrap; nothing while it shows or the run is gone.
func open() -> void:
	if not is_instance_valid(_view) or _view.visible or _link.session == null:
		return
	_focus_before = _view.get_viewport().gui_get_focus_owner()
	_view.open(_link.session, _link.seat, ArmyView.Mode.VIEW)


## Whether the view shows.
func is_open() -> bool:
	return is_instance_valid(_view) and _view.visible


func _on_view_command_ready(command: CampaignCommand) -> void:
	_link.send(command)


func _on_view_closed() -> void:
	var target: Control = _focus_before
	_focus_before = null
	if not is_instance_valid(target) or not target.is_visible_in_tree():
		target = _fallback
	if is_instance_valid(target) and target.is_visible_in_tree():
		target.grab_focus()
	closed.emit()


func _on_link_batch_resolved(batch: CampaignBatch, _is_answer: bool) -> void:
	if not is_instance_valid(_view):
		return
	_view.note_batch(batch, _link.seat)
	if not _view.visible:
		return
	var focused: Control = _view.get_viewport().gui_get_focus_owner()
	var has_focus: bool = focused != null and _view.is_ancestor_of(focused)
	if _link.touches_seat(batch) or not has_focus:
		_view.refresh()


func _on_link_refused(reason: String) -> void:
	if is_open():
		_view.show_problem("Can't do that: %s." % [reason])
