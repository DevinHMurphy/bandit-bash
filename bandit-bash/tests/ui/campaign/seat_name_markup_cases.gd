# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     seat_name_markup_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## Steam names with "[" in them, for the ui/campaign suite (BUG-075): such a name ("[b]Sam",
## "[url=x]y", a keyword tag "[kw=xp]Sam[/kw]") shows word for word in the one rich text a seat
## name reaches, the event outcome summary's "Waiting for" line (an [EffectText]: no bold, link
## or keyword is made of it), and unescaped in a plain Label (a ready row);
## [method EffectTerms.escape] reads back exactly through [method EffectTerms.plain_text] and
## [method EffectTerms.split_marked], and leaves a keyword beside it whole; a name cut to
## [constant CampaignLink.NAME_MAX_LENGTH] next to a "[" is cut before it is escaped, so no escape
## is cut in half. Names are staged ([member CampaignLink.staged_names]) and cleared after each
## case; autoloads are reached as nodes.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/campaign"

const SUMMARY_SCENE: String = "res://ui/campaign/events/event_outcome_summary.tscn"
const STATUS_SCENE: String = "res://ui/common/team_ready_status.tscn"

const RUN_SEED: int = 3032

# Names a player could give Steam, each read as markup somewhere if left unescaped: BBCode, a
# link, the effect text's keyword tag, the escape itself, a "[" at the end.
const MARKUP_NAMES: PackedStringArray = [
	"[b]Sam", "[url=x]y", "[kw=xp]Sam[/kw]", "[lb]Kit", "Ann[i]", "Dee[",
]

var _check: Callable
var _root: Window = null
var _service: Node = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the summary and the status are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root
	_service = root.get_node(^"CampaignService")


## Runs every case.
func run() -> void:
	_test_escape()
	_test_waiting_line()
	_test_cut_beside_bracket()
	_test_plain_label()
	CampaignLink.staged_names.clear()


# The escape reads back exactly, opens no tag, and a keyword beside it stays one.
func _test_escape() -> void:
	var tag: String = "seat names: markup"
	var wrong: PackedStringArray = []
	for name: String in MARKUP_NAMES:
		var escaped: String = EffectTerms.escape(name)
		var pieces: Array[PackedStringArray] = EffectTerms.split_marked(escaped)
		var is_one_plain: bool = (
				pieces.size() == 1 and pieces[0][0].is_empty() and pieces[0][1] == name
		)
		if (
				EffectTerms.plain_text(escaped) != name
				or not is_one_plain
				or not EffectTerms.markup_problems(escaped).is_empty()
		):
			wrong.append("'%s' -> '%s' -> %s" % [name, escaped, pieces])
	var beside: String = "%s for %s" % [
		EffectTerms.mark("Gold"), EffectTerms.escape("[kw=xp]Sam[/kw]"),
	]
	var beside_pieces: Array[PackedStringArray] = EffectTerms.split_marked(beside)
	_check.call("%s: an escaped name reads back as written and opens no tag" % [tag], (
			wrong.is_empty()
	), "; ".join(wrong))
	_check.call("%s: a keyword beside an escaped name stays one keyword, the name plain" % [tag], (
			EffectTerms.plain_text(beside) == "Gold for [kw=xp]Sam[/kw]"
			and beside_pieces.size() == 2
			and beside_pieces[0][0] == "gold"
			and beside_pieces[1][0].is_empty()
	), str(beside_pieces))


# The outcome summary's waiting line shows each name as written: its drawn text is the plain
# line, and no keyword is made of a name.
func _test_waiting_line() -> void:
	var tag: String = "seat names: markup in the outcome summary"
	var batches: Array[PackedStringArray] = [
		PackedStringArray(["[b]Sam", "[url=x]y", "[kw=xp]Sam[/kw]"]),
		PackedStringArray(["[lb]Kit", "Ann[i]", "Dee["]),
	]
	for names: PackedStringArray in batches:
		var staged: Dictionary[int, String] = {}
		for i: int in names.size():
			staged[i + 1] = names[i]
		CampaignLink.staged_names = staged
		var line: String = "Waiting for %s, %s and %s to choose." % [names[0], names[1], names[2]]
		var shown: Dictionary[String, Variant] = _summary_of(PackedInt32Array([1, 2, 3]))
		CampaignLink.staged_names.clear()
		_check.call("%s: %s show as written" % [tag, ", ".join(names)], (
				shown["plain"] == line
				and shown["drawn"] == line
				and (shown["keywords"] as PackedStringArray).is_empty()
		), "plain '%s', drawn '%s', keywords %s, marked '%s'" % [
			shown["plain"], shown["drawn"], shown["keywords"], shown["marked"],
		])


# A name cut beside a "[" is cut first: the "[" kept whole before the ellipsis, or dropped past
# the cut; a name of exactly the length keeps its last "[".
func _test_cut_beside_bracket() -> void:
	var tag: String = "seat names: a cut beside a ["
	CampaignLink.staged_names = {
		1: "ABCDEFGHIJKLMN[b]x",
		2: "ABCDEFGHIJKLMNO[b]",
		3: "ABCDEFGHIJKLMNO[",
	}
	var cut_before: String = CampaignLink.seat_name(1)
	var cut_past: String = CampaignLink.seat_name(2)
	var fits: String = CampaignLink.seat_name(3)
	var shown: Dictionary[String, Variant] = _summary_of(PackedInt32Array([1, 2, 3]))
	CampaignLink.staged_names.clear()
	var line: String = "Waiting for %s, %s and %s to choose." % [cut_before, cut_past, fits]
	_check.call("%s: the name is cut to %d characters before it is escaped" % [
		tag, CampaignLink.NAME_MAX_LENGTH,
	], (
			cut_before == "ABCDEFGHIJKLMN[…"
			and cut_past == "ABCDEFGHIJKLMNO…"
			and fits == "ABCDEFGHIJKLMNO["
	), "'%s', '%s', '%s'" % [cut_before, cut_past, fits])
	_check.call("%s: the summary shows each cut name whole, no escape cut in half" % [tag], (
			shown["plain"] == line
			and shown["drawn"] == line
			and (shown["marked"] as String).contains("ABCDEFGHIJKLMN[lb]…")
			and not (shown["drawn"] as String).contains("lb]")
	), "drawn '%s', marked '%s'" % [shown["drawn"], shown["marked"]])


# A ready row is a plain Label: the name shows as written, with nothing escaped.
func _test_plain_label() -> void:
	var tag: String = "seat names: markup in a Label"
	var seats: PackedInt32Array = [0, 1, 2]
	var before: CampaignSession = _service.get(&"session")
	var run: CampaignSession = CampaignSession.new(CampaignData.Mode.MULTIPLAYER, RUN_SEED, seats)
	_service.set(&"session", run)
	_service.call(&"set_local_seat", 0)
	CampaignLink.staged_names = {1: "[b]Sam", 2: "[kw=xp]Sam[/kw]"}
	var names: Dictionary[int, String] = {}
	for seat: int in seats:
		names[seat] = CampaignLink.seat_name(seat)
	var waiting: String = EventScreenModel.seat_names(PackedInt32Array([1, 2]))
	var status: TeamReadyStatus = (
			load(STATUS_SCENE) as PackedScene
	).instantiate() as TeamReadyStatus
	_root.add_child(status)
	var progress: Dictionary[int, float] = {}
	status.set_state(PackedInt32Array(), seats, progress, names)
	var row_names: PackedStringArray = []
	for seat: int in [1, 2]:
		var row: TeamReadyRow = status.get_row(seat)
		row_names.append(row.get_name_text() if row != null else "?")
	_root.remove_child(status)
	status.free()
	CampaignLink.staged_names.clear()
	_service.call(&"set_local_seat", CampaignData.HOST_SEAT)
	_service.set(&"session", before)
	run.close()
	_check.call("%s: a ready row and a plain line show the name unescaped" % [tag], (
			row_names == PackedStringArray(["[b]Sam", "[kw=xp]Sam[/kw]"])
			and waiting == "[b]Sam and [kw=xp]Sam[/kw]"
	), "%s, '%s'" % [row_names, waiting])


# The outcome summary for seat 0, which chose, while seats still_choosing haven't: its waiting
# line as plain text and as its Label draws it, its changes' keywords, and the waiting line in
# its marked form, by those keys.
func _summary_of(still_choosing: PackedInt32Array) -> Dictionary[String, Variant]:
	var view: EventView = EventView.new()
	view.seat = 0
	view.event = EventDefinition.new()
	var shown: EventView.OptionView = EventView.OptionView.new()
	shown.option = EventOption.new()
	view.options.append(shown)
	view.chosen = 0
	view.choices[0] = 0
	for seat: int in still_choosing:
		view.choices[seat] = EventRunState.NO_OPTION
	var summary: EventOutcomeSummary = (
			load(SUMMARY_SCENE) as PackedScene
	).instantiate() as EventOutcomeSummary
	_root.add_child(summary)
	summary.show_outcome(view, null, EffectCatalog.index())
	# The waiting line is the summary's last, in a plain Label: it draws its text as written.
	var lines: PackedStringArray = summary.get_lines().split("\n")
	var waiting: String = lines[-1] if not lines.is_empty() else ""
	var found: Dictionary[String, Variant] = {
		"plain": waiting,
		"drawn": waiting,
		"keywords": summary.get_effect_text().get_keyword_ids(),
		"marked": EventScreenModel.waiting_line(view, true),
	}
	_root.remove_child(summary)
	summary.free()
	return found
