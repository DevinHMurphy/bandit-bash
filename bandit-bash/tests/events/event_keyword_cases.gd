# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     event_keyword_cases.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## The 13 events' keyword markup (BUG-130), for the events suite: every event text, option text
## and outcome line is well formed ([method EffectTerms.markup_problems]), each tag names a
## glossary keyword, titles carry none, and each stat a text names (HP, MGT, SPD, DEF, RES, Hit,
## AtkX) is tagged wherever it shows, so the event screen colours it and explains it on hover.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "events"

# The stats an option's text may name, each to be tagged with its keyword wherever it shows.
const STAT_WORDS: Dictionary[String, String] = {
	"HP": "hp", "MGT": "mgt", "SPD": "spd", "DEF": "def", "RES": "res", "Hit": "hit",
	"AtkX": "atk_x",
}

const KEYWORD_OPEN: String = "[kw="

var _check: Callable


## [param check]: called as check(case_name: String, passed: bool, detail: String).
func _init(check: Callable) -> void:
	_check = check


func run() -> void:
	var pool: EventPool = EventPool.load_default()
	var glossary: KeywordGlossary = KeywordGlossary.shared()
	_check.call("event keywords: the pool and the glossary load", (
			pool != null and not pool.events.is_empty() and glossary != null
	))
	if pool == null or glossary == null:
		return
	var malformed: PackedStringArray = []
	var unknown: PackedStringArray = []
	var tagged_titles: PackedStringArray = []
	var untagged: PackedStringArray = []
	var tags: int = 0
	for event: EventDefinition in pool.events:
		var texts: Dictionary[String, String] = {event.id: event.text}
		if event.title.contains(KEYWORD_OPEN):
			tagged_titles.append(event.id)
		for option: EventOption in event.options:
			var name: String = "%s/%s" % [event.id, option.title]
			texts[name] = option.text
			texts[name + " outcome"] = option.outcome_text
			if option.title.contains(KEYWORD_OPEN):
				tagged_titles.append(name)
		for name: String in texts:
			var text: String = texts[name]
			if not EffectTerms.markup_problems(text).is_empty():
				malformed.append("%s: %s" % [name, EffectTerms.markup_problems(text)])
			for piece: PackedStringArray in EffectTerms.split_marked(text):
				if piece[0].is_empty():
					continue
				tags += 1
				if glossary.entry(piece[0]) == null:
					unknown.append("%s: %s" % [name, piece[0]])
			untagged.append_array(_untagged_stats(name, text))
	_check.call("event keywords: every text's markup is well formed", (
			malformed.is_empty()
	), "; ".join(malformed))
	_check.call("event keywords: the texts carry tags, each a glossary keyword", (
			tags > 0 and unknown.is_empty()
	), "%d tags; %s" % [tags, "; ".join(unknown)])
	_check.call("event keywords: no title carries a tag", (
			tagged_titles.is_empty()
	), ", ".join(tagged_titles))
	_check.call("event keywords: each stat a text names is tagged wherever it shows", (
			untagged.is_empty()
	), "; ".join(untagged))


# The stat words of STAT_WORDS that text shows outside their own tags, each as "name: word".
func _untagged_stats(name: String, text: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for piece: PackedStringArray in EffectTerms.split_marked(text):
		if not piece[0].is_empty():
			continue
		for word: String in STAT_WORDS:
			var at: int = piece[1].find(word)
			while at >= 0:
				if _is_whole_word(piece[1], at, word.length()):
					found.append("%s: %s" % [name, word])
				at = piece[1].find(word, at + word.length())
	return found


func _is_whole_word(text: String, at: int, length: int) -> bool:
	var before: bool = at == 0 or not _is_letter(text[at - 1])
	var end: int = at + length
	var after: bool = end >= text.length() or not _is_letter(text[end])
	return before and after


func _is_letter(character: String) -> bool:
	return character.to_lower() != character.to_upper()
