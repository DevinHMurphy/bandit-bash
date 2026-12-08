# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     item_target_picker.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name ItemTargetPicker
extends TargetPicker
## The Pouch item's target pick (CPouchUse6Target): a [TargetPicker] whose rows are
## [PouchTakerRow]s, each taker (the user, or an orthogonally adjacent ally) with its HP change on
## the shared [HpBar] and its growth change, read from the [PouchViewModel] of an
## [ItemTargetPicker.ItemRequest]. Choosing a row emits [signal BattlePanel.confirmed] with its
## target, as any picker's does; the battle then sends the use. It holds no rules.
##
## @tutorial(Revision 6): docs/design/ui-redesign/revision-6.md


## [param payload]: an [ItemTargetPicker.ItemRequest], or a plain [TargetPicker.Request] (rows
## then show names alone).
func open_with(payload: Variant) -> void:
	super(payload)
	var request: ItemRequest = payload as ItemRequest
	var rows: Array[Button] = get_rows()
	var options: Array[TurnInputModel.TargetOption] = get_options()
	for i: int in rows.size():
		var row: PouchTakerRow = rows[i] as PouchTakerRow
		if row == null:
			continue
		var taker: PouchViewModel.Taker = null
		if request != null and request.pouch != null:
			taker = request.pouch.taker_of(options[i].target_id)
		row.show_taker(taker, options[i].label)


## What the item target pick shows: a picker's request with the Pouch it gives from.
class ItemRequest:
	extends TargetPicker.Request

	## The Pouch whose takers the rows show.
	var pouch: PouchViewModel = null
