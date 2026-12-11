# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     event_keyword_screen_cases.gd
# Author:
# Created:  December 10, 2026
# Modified: December 10, 2026
# ==============================================================================

extends RefCounted
## Event texts through EffectText's keyword markup on the event screen's parts (BUG-130), with
## the real Dark Goblet: its option card's text marks MGT and HP, reads its words without tags and
## colours each keyword; the story's "You chose" line marks the option's text the same and escapes
## its title. Needs no test user folder and names no autoload.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/events"

const STORY_SCENE: PackedScene = preload("res://ui/campaign/events/event_story.tscn")
const CARD_SCENE: PackedScene = preload("res://ui/campaign/events/event_option_card.tscn")

const GOBLET_PATH: String = "res://data/events/dark_goblet.tres"

# Drink Deep: +2 MGT and -4 max HP.
const DRINK: int = 0
const DRINK_KEYWORDS: PackedStringArray = ["mgt", "hp"]
const DRINK_WORDS: String = "A chosen unit gains +2 MGT and loses 4 max HP, permanently."

var _check: Callable
var _root: Window = null


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport, where the parts are added.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


func run() -> void:
	var goblet: EventDefinition = load(GOBLET_PATH) as EventDefinition
	_check.call("event keywords (screen): the Dark Goblet loads", (
			goblet != null and goblet.options.size() > DRINK
	))
	if goblet == null or goblet.options.size() <= DRINK:
		return
	_test_card(goblet.options[DRINK])
	_test_story(goblet, goblet.options[DRINK])


func _test_card(option: EventOption) -> void:
	var card: EventOptionCard = CARD_SCENE.instantiate()
	_root.add_child(card)
	var shown: EventView.OptionView = EventView.OptionView.new()
	shown.index = DRINK
	shown.option = option
	card.show_option(shown, PackedStringArray(), "")
	var text: EffectText = card.get_option_text()
	_check.call("event keywords (card): the option's text marks MGT and HP, words without tags", (
			text.get_keyword_ids() == DRINK_KEYWORDS
			and text.get_plain_text() == DRINK_WORDS
			and card.get_card_text().contains(DRINK_WORDS)
			and _is_coloured(text)
	), "%s; %s" % [text.get_keyword_ids(), text.get_plain_text()])
	_root.remove_child(card)
	card.free()


func _test_story(event: EventDefinition, option: EventOption) -> void:
	var story: EventStory = STORY_SCENE.instantiate()
	_root.add_child(story)
	story.show_event(event)
	var told: bool = story.get_text() == EffectTerms.plain_text(event.text)
	story.show_choice("[Drink]", option.text)
	var chose: EffectText = story.get_chose_text()
	_check.call("event keywords (story): the chosen option's text marks its keywords, the title "
			+ "escaped", (
			told
			and chose.get_keyword_ids() == DRINK_KEYWORDS
			and story.get_text() == "You chose [Drink]: %s" % [DRINK_WORDS]
			and _is_coloured(chose)
	), "%s; %s" % [chose.get_keyword_ids(), story.get_text()])
	_root.remove_child(story)
	story.free()


# Whether text draws its keywords as coloured, hoverable spans.
func _is_coloured(text: EffectText) -> bool:
	return text.text.contains("[url=") and text.text.contains("[color=")
