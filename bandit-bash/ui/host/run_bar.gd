# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     run_bar.gd
# Author:
# Created:  December 4, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name RunBar
extends PanelContainer
## The run's strip along the top of the out-of-battle screens that ask for it ([ScreenHost]), one
## row: the screen's title, a "Co-op · N players" chip in a run of two seats or more, the seat's
## heirlooms then curses after a divider ([HeirloomBar]), and at the right "Floor N / M",
## "Army N / M", "Convoy N / M" and the seat's gold. The convoy's M is the seat's max army size
## ([method ItemPlacement.convoy_capacity]). It never moves or fades between screens; only its
## values change, gold ticking when a screen counts it ([method count_gold]). It follows the
## campaign session (a new one, each resolved batch) while shown, and the host refreshes it as each
## screen enters. Takes no input; a screen moves focus onto the heirlooms
## ([method get_heirloom_bar]) and flies gains to its values ([method get_value]).
##
## @tutorial(UI redesign, the screen host): docs/plans/2026-12-03-ui-redesign.md

## The values a flight can land on ([method get_value]).
enum Value {
	## "Floor N / M".
	FLOOR = 0,
	## The seat's gold.
	GOLD = 1,
	## "Army N / M".
	ARMY = 2,
	## "Convoy N / M".
	CONVOY = 3,
}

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
@onready var _coop_chip: Control = %CoopChip
@onready var _coop_label: Label = %Coop
@onready var _floor_value: Label = %FloorValue
@onready var _floor_of: Label = %FloorOf
@onready var _army_value: Label = %ArmyValue
@onready var _army_of: Label = %ArmyOf
@onready var _convoy_value: Label = %ConvoyValue
@onready var _convoy_of: Label = %ConvoyOf
@onready var _gold_value: Label = %GoldValue
@onready var _heirlooms: HeirloomBar = %HeirloomBar


func _ready() -> void:
	_title_label.text = title
	# Gold amounts read in the accent token (ui-style.md); no label type carries it in body size.
	_gold_value.add_theme_color_override(&"font_color", UiTokens.color(UiTokens.ACCENT))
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
		for label: Label in [
			_floor_value, _floor_of, _army_value, _army_of, _convoy_value, _convoy_of,
			_gold_value, _coop_label,
		]:
			label.text = ""
		_coop_chip.visible = false
		var none: Array[HeirloomViewModel] = []
		_heirlooms.show_views(none)
		return
	var catalog: EffectCatalog.Index = EffectCatalog.index()
	var floors: int = run.graph.get_floor_count() if run.graph != null else 0
	_show_value(_floor_value, _floor_of, run.floor_number, floors)
	_show_value(
			_army_value, _army_of, seat_run.army.size(),
			RunOperations.max_army_size(seat_run, catalog)
	)
	_show_value(
			_convoy_value, _convoy_of, seat_run.convoy.size(),
			ItemPlacement.convoy_capacity(seat_run, catalog)
	)
	_gold_value.text = str(seat_run.gold)
	var players: int = run.seat_numbers().size()
	_coop_chip.visible = players > 1
	_coop_label.text = "Co-op · %d players" % [players] if players > 1 else ""
	_heirlooms.show_views(HeirloomViewModel.for_run(seat_run, catalog))


## The texts shown, in order: title, floor, gold, army, convoy, co-op (empty while hidden), each
## read as one line ("Floor 7 / 18", "Gold 138", "Convoy 3 / 4"); blank values read empty. For
## tests.
func get_texts() -> PackedStringArray:
	var coop: String = _coop_label.text if _coop_chip.visible else ""
	return PackedStringArray([
		_title_label.text,
		_read_value("Floor", _floor_value, _floor_of),
		"Gold %s" % [_gold_value.text] if not _gold_value.text.is_empty() else "",
		_read_value("Army", _army_value, _army_of),
		_read_value("Convoy", _convoy_value, _convoy_of),
		coop,
	])


## The bar's heirloom row.
func get_heirloom_bar() -> HeirloomBar:
	return _heirlooms


## The label showing [param value]'s number, where a screen lands a flight to it ([FlyLayer]).
func get_value(value: Value) -> Label:
	match value:
		Value.FLOOR:
			return _floor_value
		Value.ARMY:
			return _army_value
		Value.CONVOY:
			return _convoy_value
	return _gold_value


## Shows [param from] at once, then ticks the gold to [param to] over Motion's Reveal (motion.md:
## gold ticks down, gold flies to the run bar); returns the tween. Under reduced motion it shows
## [param to] at once. A batch's refresh meanwhile is overwritten by the count, which ends on
## [param to]: call it with the gold the run now holds.
func count_gold(from: int, to: int) -> Tween:
	if not Motion.reduced:
		_show_gold(float(from))
	return Motion.count(self, _show_gold, float(from), float(to))


func _show_gold(amount: float) -> void:
	_gold_value.text = str(roundi(amount))


# A count against its most: the count in body text, "/ most" muted beside it.
func _show_value(value_label: Label, of_label: Label, count: int, most: int) -> void:
	value_label.text = str(count)
	of_label.text = "/ %d" % [most]


# A value as one line, "Army 4 / 4"; empty while blank.
func _read_value(value_name: String, value_label: Label, of_label: Label) -> String:
	if value_label.text.is_empty():
		return ""
	return "%s %s %s" % [value_name, value_label.text, of_label.text]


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
