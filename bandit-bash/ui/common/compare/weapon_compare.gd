# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     weapon_compare.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name WeaponCompare
extends GridContainer
## The now-against-new weapon table the boards share (WeaponCompare): a label column, then the
## weapon held and the new one under their names, one [WeaponCompareModel.Row] per line, a hairline
## between lines. The new value alone carries the change: the better colour when better, the worse
## when worse, plain when the same; there is no +/− column, and the change is the value's tooltip.
## The Profile row leads each value with its profile's [ProfileMark] icon in the heading colour;
## None has none.[br]
## [member compact] is the battle side panels' form (the Pouch swap): smaller type, the combat
## colours coming from the battle theme's mirror of the same types. Shows only; takes no focus and
## reads no input.
##
## @tutorial(UI redesign): docs/plans/2026-12-03-ui-redesign.md

const _MARK_SCENE: PackedScene = preload("res://ui/battle/unit/profile_mark.tscn")

# Each cell's theme type, by role: [regular, compact]. Read through a typed local: indexing the
# typed dictionary's array in place gave an empty name in 4.7.1.
# ASSUMPTION: (P24 390) the Compact types live in the battle theme alone, as UR17 shows them.
const _TYPES: Dictionary[StringName, PackedStringArray] = {
	&"label": ["WeaponCompareLabel", "WeaponCompareCompactLabel"],
	&"name": ["WeaponCompareName", "WeaponCompareCompactName"],
	&"offer_name": ["WeaponCompareOfferName", "WeaponCompareCompactOfferName"],
	&"value": ["WeaponCompareValue", "WeaponCompareCompactValue"],
	&"better": ["WeaponCompareBetter", "WeaponCompareCompactBetter"],
	&"worse": ["WeaponCompareWorse", "WeaponCompareCompactWorse"],
}

## The battle side panels' form: smaller type and marks, and the combat colours for its lines and
## marks. Under the battle theme its text takes the combat colours too.[br]
## [b]Off:[/b] the Armory's full size.
@export var compact: bool = false:
	set(value):
		compact = value
		if not is_node_ready():
			return
		_show()

## The row labels' column width, so the tables of one screen line up.[br]
## [b]Units:[/b] base units. [b]0:[/b] sized by the longest label.
@export_range(0.0, 200.0, 1.0) var label_width: float = 84.0:
	set(value):
		label_width = value
		if not is_node_ready():
			return
		_show()

## The profile icon's size beside a Profile value, before [member compact] scales it to
## [member compact_mark_size].[br]
## [b]Units:[/b] base units. [b]0:[/b] no icon.
@export_range(0.0, 32.0, 1.0) var mark_size: float = 16.0

## The profile icon's size in the [member compact] form.[br]
## [b]Units:[/b] base units. [b]0:[/b] no icon.
@export_range(0.0, 32.0, 1.0) var compact_mark_size: float = 14.0

## The hairline between lines.[br]
## [b]Units:[/b] base units. [b]0:[/b] no lines.
@export_range(0.0, 4.0, 0.5) var line_width: float = 1.0

var _before_name: String = ""
var _after_name: String = ""
var _rows: Array[WeaponCompareModel.Row] = []


func _ready() -> void:
	columns = 3
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_mode = Control.FOCUS_NONE
	_show()


# A hairline over each row but the heading, halfway into the gap above it; redrawn on resort.
func _draw() -> void:
	if line_width <= 0.0:
		return
	var colour: Color = (
			UiTokens.combat_color(UiTokens.COMBAT_PANEL_BORDER) if compact
			else UiTokens.color(UiTokens.PANEL)
	)
	var gap: float = float(get_theme_constant(&"v_separation"))
	var cells: Array[Control] = _cells()
	for i: int in range(columns, cells.size(), columns):
		var y: float = cells[i].position.y - gap * 0.5
		draw_line(Vector2(0.0, y), Vector2(size.x, y), colour, line_width)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		queue_redraw()


## Shows [param rows] ([method WeaponCompareModel.rows]) under [param before_name] (the weapon
## held, or [constant WeaponCompareModel.NONE]) and [param after_name] (the new one).
func show_rows(
		before_name: String, after_name: String, rows: Array[WeaponCompareModel.Row]
) -> void:
	_before_name = before_name
	_after_name = after_name
	_rows = rows.duplicate()
	if is_node_ready():
		_show()


## Each line as shown, label then before then after, the heading first, for tests.
func get_shown() -> Array[PackedStringArray]:
	var shown: Array[PackedStringArray] = []
	var cells: Array[Control] = _cells()
	for i: int in range(0, cells.size(), columns):
		shown.append(PackedStringArray([
			_text_of(cells[i]), _text_of(cells[i + 1]), _text_of(cells[i + 2]),
		]))
	return shown


## The new value's label of the row labelled [param label]; null when no row is.
func get_after_label(label: String) -> Label:
	var cells: Array[Control] = _cells()
	for i: int in range(columns, cells.size(), columns):
		if _text_of(cells[i]) == label:
			return _value_label(cells[i + 2])
	return null


## The profile icons shown, before then after; empty when no row has one (None has none).
func get_marks() -> Array[ProfileMark]:
	var marks: Array[ProfileMark] = []
	for cell: Control in _cells():
		for child: Node in cell.get_children():
			if child is ProfileMark:
				marks.append(child as ProfileMark)
	return marks


# Rebuilds every cell from the rows shown.
func _show() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_add_label("", &"label", label_width)
	_add_label(_before_name, &"name")
	_add_label(_after_name, &"offer_name")
	for row: WeaponCompareModel.Row in _rows:
		_add_label(row.label, &"label", label_width)
		_add_value(row.before, &"value", row.before_profile, "")
		var role: StringName = &"value"
		if row.verdict == WeaponCompareModel.Verdict.BETTER:
			role = &"better"
		elif row.verdict == WeaponCompareModel.Verdict.WORSE:
			role = &"worse"
		_add_value(row.after, role, row.after_profile, row.tooltip)
	queue_redraw()


func _add_label(text: String, role: StringName, width: float = 0.0) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = _type(role)
	label.custom_minimum_size = Vector2(width, 0.0)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(label)
	return label


# A value cell: the value, after its profile's icon when it has one (None has none). The tooltip
# sits on the label, which then takes the pointer.
func _add_value(text: String, role: StringName, profile: int, tooltip: String) -> void:
	var cell: HBoxContainer = HBoxContainer.new()
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(cell)
	var size_of_mark: float = compact_mark_size if compact else mark_size
	var has_icon: bool = (
			profile != WeaponCompareModel.NO_PROFILE
			and ProfileMark.icon_of(profile as WeaponProfile.Profile) != null
	)
	if has_icon and size_of_mark > 0.0:
		var mark: ProfileMark = _MARK_SCENE.instantiate()
		mark.mark_size = size_of_mark
		mark.custom_minimum_size = Vector2(size_of_mark, size_of_mark)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		# The heading's gold, as the boards draw the icon.
		mark.is_side_tinted = false
		mark.icon_color = (
				UiTokens.combat_color(UiTokens.COMBAT_GOLD) if compact
				else UiTokens.color(UiTokens.ACCENT)
		)
		cell.add_child(mark)
		mark.show_mark(CombatFact.CombatSide.PLAYER, profile as WeaponProfile.Profile)
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = _type(role)
	label.tooltip_text = tooltip
	label.mouse_filter = (
			Control.MOUSE_FILTER_IGNORE if tooltip.is_empty() else Control.MOUSE_FILTER_PASS
	)
	cell.add_child(label)


func _type(role: StringName) -> StringName:
	var pair: PackedStringArray = _TYPES.get(role, PackedStringArray())
	if pair.size() < 2:
		push_error("WeaponCompare: no theme types for role - %s" % [role])
		return &""
	var type_name: String = pair[1] if compact else pair[0]
	return StringName(type_name)


# The cells in grid order, the ones being freed left out.
func _cells() -> Array[Control]:
	var cells: Array[Control] = []
	for child: Node in get_children():
		if child is Control and not child.is_queued_for_deletion():
			cells.append(child as Control)
	return cells


static func _value_label(cell: Control) -> Label:
	if cell is Label:
		return cell as Label
	for child: Node in cell.get_children():
		if child is Label:
			return child as Label
	return null


static func _text_of(cell: Control) -> String:
	var label: Label = _value_label(cell)
	return "" if label == null else label.text
