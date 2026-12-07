# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     default_picker_cases.gd
# Author:
# Created:  December 2, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The event weapon picker's showing defaults for tests/ui/events/run_all.gd, on runs built in
## memory (tests/ui/events/event_screen_fixture.gd) at 1280×720, by keys, mouse and pad: each
## default a [WeaponPickRow] named greyed with its tag and its holder, still pickable, its
## tooltip on focus with no price or scrap line, and picking it modifying a real item minted into
## the unit's slot. A real weapon in the convoy keeps its plain row, held by "Convoy".

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/events"

const Fixture = preload("res://tests/ui/events/event_screen_fixture.gd")

const DEVICES: PackedStringArray = ["key", "mouse", "pad"]

var _check: Callable
var _fx: Fixture = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the panels are added and input is pushed.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_fx = Fixture.new(root)


## Runs every case.
func run() -> void:
	_test_look()
	for device: String in DEVICES:
		_test_pick(device)


func _test_look() -> void:
	var made: CampaignSession = _fx.session_with(Fixture.trials())
	var seat_run: SeatRun = made.run.seat_run(0)
	var convoy_weapon: String = _fx.base.add_to_convoy(made, _common_weapon_id()).instance_id
	var panel: EventPanel = _fx.open_panel(made)
	_fx.press("key", panel.get_cards()[Fixture.TEMPER])
	var buttons: Array[Button] = panel.get_chooser().get_choice_buttons()
	var entries: Array[EventScreenModel.Entry] = EventScreenModel.chooser_entries(
			made.run, 0, _fx.pool.event(Fixture.TRIALS), Fixture.TEMPER, _fx.base.catalog
	)
	var drawn: int = 0
	var all_right: bool = buttons.size() == entries.size() + 1
	var detail: PackedStringArray = []
	for index: int in mini(entries.size(), buttons.size()):
		var entry: EventScreenModel.Entry = entries[index]
		var row: WeaponPickRow = buttons[index] as WeaponPickRow
		var words: String = "" if row == null else row.get_row_text()
		detail.append(words.replace("\n", " / "))
		var holder: UnitInstance = ItemPlacement.showing_default_of(seat_run, entry.id)
		if holder == null:
			all_right = (
					all_right and row != null and not row.is_tagged()
					and not EventChooser.is_default_choice(row) and words.begins_with(entry.title)
			)
			continue
		drawn += 1
		var weapon: WeaponDefinition = holder.default_weapon(_fx.base.catalog)
		all_right = (
				all_right and row != null and row.is_tagged() and not row.disabled
				and EventChooser.is_default_choice(row)
				and words.begins_with(weapon.display_name)
				and words.ends_with(RecruitOfferCard.title_of(holder, _fx.base.catalog))
		)
	var last: WeaponPickRow = buttons[entries.size() - 1] as WeaponPickRow
	_check.call("picker: each showing default is tagged with its holder; the convoy's says Convoy", (
			drawn == seat_run.army.size() and all_right
			and entries[entries.size() - 1].id == convoy_weapon
			and last != null and last.get_row_text().ends_with(EventScreenModel.CONVOY_HOLDER)
	), str(detail))
	var first: WeaponPickRow = buttons[0] as WeaponPickRow
	var tip: GameTooltip = first.get_tip() if first != null else null
	var texts: String = "" if tip == null else "\n".join(tip.get_texts())
	_check.call("picker: focus on a default shows its tooltip, tagged; no price or scrap line", (
			first != null and first.has_focus() and tip.visible and tip.is_default_tag_shown()
			and texts.contains(DefaultWeaponEntry.TIP_TEXT)
			and _has_no_price(texts)
	), texts)
	_fx.close_panel(panel)


func _test_pick(device: String) -> void:
	var made: CampaignSession = _fx.session_with(Fixture.trials())
	var seat_run: SeatRun = made.run.seat_run(0)
	var panel: EventPanel = _fx.open_panel(made)
	_fx.press(device, panel.get_cards()[Fixture.TEMPER])
	var first: Button = panel.get_chooser().get_choice_buttons()[0]
	var unit: UnitInstance = seat_run.army[0]
	var was_default: bool = unit.weapon_id.is_empty() and EventChooser.is_default_choice(first)
	var pressed: bool = _fx.press(device, first, "down")
	var item: ItemInstance = seat_run.items.get(unit.weapon_id, null)
	_check.call("picker (%s): pressing a default modifies a real item minted into its slot" % [
		device,
	], (
			was_default and pressed
			and _fx.last_batch != null and not _fx.last_batch.is_rejected()
			and item != null and item.is_modified()
			and item.definition_id == unit.default_weapon(_fx.base.catalog).id
	), "" if _fx.last_batch == null else _fx.last_batch.rejected_reason)
	_fx.close_panel(panel)


# Whether text names no price or scrap line: no gold, and no scrap beyond the tooltip's own
# sentence that a default can't be scrapped.
func _has_no_price(text: String) -> bool:
	var lower: String = text.replace(DefaultWeaponEntry.TIP_TEXT, "").to_lower()
	return not lower.contains("gold") and not lower.contains("scrap")


# A Common weapon's id in the fixture's catalog.
func _common_weapon_id() -> String:
	var kinds: Array[EffectCatalog.Kind] = [EffectCatalog.Kind.WEAPON]
	for definition: ItemDefinition in ItemPools.items_of(_fx.base.catalog, kinds):
		if definition.rarity == ItemDefinition.Rarity.COMMON:
			return definition.id
	return ""
