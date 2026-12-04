# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     run_bar.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

class_name RunBar
extends PanelContainer
## The run's strip along the top of the out-of-battle screens that ask for it ([ScreenHost]): the
## screen's title, the floor, the seat's gold, "Army N / M", "Convoy N / M", "Co-op · N players"
## in a run of two seats or more, and the seat's heirlooms then curses ([HeirloomBar]). It never
## moves or fades between screens; only its values change. It follows the campaign session (a new
## one, each resolved batch) while shown, and the host refreshes it as each screen enters.
## Reading only: takes no input or focus.
##
## @tutorial(UI redesign, the screen host): docs/plans/2026-12-03-ui-redesign.md

## The shown screen's name, on the left. [b]Empty:[/b] no title.
@export var title: String = "":
	set(value):
		title = value
		if not is_node_ready():
			return
		_title_label.text = title

# The session followed for its batches; null with none.
var _session: CampaignSession = null

@onready var _title_label: Label = %Title
@onready var _floor_label: Label = %Floor
@onready var _gold_label: Label = %Gold
@onready var _army_label: Label = %Army
@onready var _convoy_label: Label = %Convoy
@onready var _coop_label: Label = %Coop
@onready var _heirlooms: HeirloomBar = %HeirloomBar


func _ready() -> void:
	_title_label.text = title
	CampaignService.session_started.connect(_on_campaign_service_session_started)
	CampaignService.session_ended.connect(_on_campaign_service_session_ended)
	visibility_changed.connect(_on_visibility_changed)
	_follow(CampaignService.session)
	refresh()


func _exit_tree() -> void:
	_follow(null)


## Shows the run in [code]CampaignService[/code] for its local seat; blank with no run. Skipped
## while hidden: showing the bar refreshes it.
func refresh() -> void:
	if not is_visible_in_tree():
		return
	var session: CampaignSession = CampaignService.session
	if session == null or session.run == null:
		show_run(null, 0)
		return
	show_run(session.run, CampaignService.local_seat())


## Shows [param run]'s floor and seat [param seat]'s gold, army, convoy and heirlooms; every
## value blank for a null run or a seat not in it.
func show_run(run: CampaignRunState, seat: int) -> void:
	var seat_run: SeatRun = run.seat_run(seat) if run != null else null
	if seat_run == null:
		for label: Label in [_floor_label, _gold_label, _army_label, _convoy_label, _coop_label]:
			label.text = ""
		_coop_label.visible = false
		var none: Array[HeirloomViewModel] = []
		_heirlooms.show_views(none)
		return
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var floors: int = run.graph.get_floor_count() if run.graph != null else 0
	_floor_label.text = "Floor %d / %d" % [run.floor_number, floors]
	_gold_label.text = "Gold %d" % [seat_run.gold]
	var army_size: int = RunOperations.max_army_size(seat_run, catalog)
	_army_label.text = "Army %d / %d" % [seat_run.army.size(), army_size]
	var capacity: int = ItemPlacement.convoy_capacity(seat_run, catalog)
	_convoy_label.text = "Convoy %d / %d" % [seat_run.convoy.size(), capacity]
	var players: int = run.seat_numbers().size()
	_coop_label.visible = players > 1
	_coop_label.text = "Co-op · %d players" % [players] if players > 1 else ""
	_heirlooms.show_views(HeirloomViewModel.for_run(seat_run, catalog))


## The texts shown, in order: title, floor, gold, army, convoy, co-op (empty while hidden). For
## tests.
func get_texts() -> PackedStringArray:
	var coop: String = _coop_label.text if _coop_label.visible else ""
	return PackedStringArray([
		_title_label.text,
		_floor_label.text,
		_gold_label.text,
		_army_label.text,
		_convoy_label.text,
		coop,
	])


## The bar's heirloom row.
func get_heirloom_bar() -> HeirloomBar:
	return _heirlooms


func _follow(session: CampaignSession) -> void:
	if _session == session:
		return
	if (
			_session != null
			and _session.campaign_batch_resolved.is_connected(_on_session_campaign_batch_resolved)
	):
		_session.campaign_batch_resolved.disconnect(_on_session_campaign_batch_resolved)
	_session = session
	if _session != null:
		_session.campaign_batch_resolved.connect(_on_session_campaign_batch_resolved)


func _on_campaign_service_session_started(session: CampaignSession) -> void:
	_follow(session)
	refresh()


func _on_campaign_service_session_ended(_session_ended: CampaignSession) -> void:
	_follow(CampaignService.session)
	refresh()


func _on_session_campaign_batch_resolved(_batch: CampaignBatch) -> void:
	refresh()


func _on_visibility_changed() -> void:
	refresh()
