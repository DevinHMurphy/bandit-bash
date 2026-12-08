# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     detail_enemy_section.gd
# Author:
# Created:  November 19, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name DetailEnemySection
extends VBoxContainer
## An enemy's part of the [UnitDetailPanel] (CUnitDetail6Enemy, CUnitDetail6Clouded): its prefix
## ("Prefix: Mighty"), its Intent card worded as the board's intent description words it
## ([IntentViewModel.Entry], [IntentRuleTooltip]: the action led by its icon, then its song,
## signature and defeat rows), its target rule with the rule's glyph, and its signature move card
## with its effect text, keywords marked ([EffectText]), and counter ("War Horn 1/3"). Under
## Clouded Sight the intent reads [member no_intent_text] with [member clouded_text], and the
## target rule hides. Hidden for a player unit. Holds no rules.[br]
## While it shows the move's text it is a focus stop the panel steps keys and pads through (the
## mouse never focuses it); it draws the theme's focus look on its edge while focused.
##
## @tutorial(UI redesign plan): docs/plans/2026-12-03-ui-redesign.md

## The intent line when there is no intent description: [code]%s[/code] the intent, such as
## "Attack Archer".
@export var intent_format: String = "Intent: %s"

## The intent line while the enemy has no intent (it doesn't act, or the intents are hidden).
@export var no_intent_text: String = "Intent: —"

## The line under the intent while Clouded Sight hides the intents.[br]
## [b]Empty:[/b] no line shows.
@export var clouded_text: String = "Clouded Sight hides enemy intents."

## The target rule line: [code]%s[/code] the rule as its intent states it.
@export var rule_format: String = "Target rule: %s"

## The prefix line: [code]%s[/code] the prefix's name, then its text.
@export var prefix_format: String = "Prefix: %s · %s"

## The signature line: [code]%s[/code] the move's name.
@export var signature_format: String = "Signature move: %s"

## Added to the signature line for a move on a counter: [code]%d[/code] the count, then the
## period, as an effect card shows a counter.
@export var counter_format: String = " %d/%d"

## Added to the signature line while the intents show the move firing at the next enemy Phase
## Start. [b]Empty:[/b] nothing is added.
@export var next_text: String = " · fires next enemy phase"

## The icon leading the intent's action, by [enum EnemyIntent.Kind] (Attack, Heal, Guard, Advance,
## Use object, Signature), as the intent chips draw them ([IntentIcon]).[br]
## [b]Short or a null entry:[/b] that kind's action shows no icon.
@export var kind_icons: Array[Texture2D] = []

## How far the section's contents sit inside its edge, where the focus outline draws, on every
## side, so the outline never touches the text; the style guide's row gap.[br]
## [b]Units:[/b] base units. [b]0.0:[/b] the contents reach the edge, under the outline.
@export_range(0.0, 16.0, 1.0) var focus_inset: float = 4.0

@onready var _inset: MarginContainer = %Inset
@onready var _prefix: Label = %Prefix
@onready var _action_icon: TextureRect = %ActionIcon
@onready var _intent: Label = %Intent
@onready var _song: Label = %Song
@onready var _signature_line: Label = %SignatureLine
@onready var _defeat: Label = %Defeat
@onready var _clouded: Label = %Clouded
@onready var _rule_row: Control = %RuleRow
@onready var _rule_icon: TextureRect = %RuleIcon
@onready var _rule: Label = %Rule
@onready var _signature_card: Control = %SignatureCard
@onready var _signature: Label = %Signature
@onready var _signature_text: EffectText = %SignatureText


func _ready() -> void:
	for side: StringName in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_inset.add_theme_constant_override(side, roundi(focus_inset))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _draw() -> void:
	if has_focus(true):
		draw_style_box(get_theme_stylebox(&"focus", &"Button"), Rect2(Vector2.ZERO, size))


## Draws [param view]'s enemy lines; hides for a player unit or null. A focus stop only while it
## shows the signature move's text.
func show_enemy(view: UnitDetailViewModel) -> void:
	visible = view != null and view.side == CombatFact.CombatSide.ENEMY
	if not visible:
		focus_mode = Control.FOCUS_NONE
		return
	_prefix.visible = view.prefix != null
	if view.prefix != null:
		_prefix.text = prefix_format % [view.prefix.label, view.prefix.text]
	_show_intent(view)
	var has_signature: bool = not view.signature_name.is_empty()
	_signature_card.visible = has_signature
	_signature_text.marked_text = view.signature_marked_text if has_signature else ""
	_signature_text.visible = has_signature and not view.signature_marked_text.is_empty()
	focus_mode = Control.FOCUS_ALL if _signature_text.visible else Control.FOCUS_NONE
	if not has_signature:
		return
	var line: String = signature_format % [view.signature_name]
	if view.signature_period > 0:
		line += counter_format % [view.signature_count, view.signature_period]
	if view.is_signature_next:
		line += next_text
	_signature.text = line


## The signature move's text, for tests of its keywords and tooltips.
func get_signature_text() -> EffectText:
	return _signature_text


## The rule glyph shown, for tests; null while the rule hides.
func get_rule_icon() -> Texture2D:
	return _rule_icon.texture if _rule_row.visible else null


## The icon leading the intent, for tests.
func get_action_icon() -> Texture2D:
	return _action_icon.texture if _action_icon.visible else null


## Its lines as shown, for tests: intent (its action, then its song, signature and defeat rows,
## one per line), rule, signature, the signature's text (its words, without keyword tags), prefix,
## the Clouded Sight line; a hidden one as empty.
func get_texts() -> PackedStringArray:
	var intent: PackedStringArray = [_intent.text]
	for label: Label in [_song, _signature_line, _defeat]:
		if label.visible:
			intent.append(label.text)
	var texts: PackedStringArray = ["\n".join(intent)]
	texts.append(_rule.text if _rule_row.visible else "")
	texts.append(_signature.text if _signature_card.visible else "")
	texts.append(_signature_text.get_plain_text() if _signature_text.visible else "")
	texts.append(_prefix.text if _prefix.visible else "")
	texts.append(_clouded.text if _clouded.visible else "")
	return texts


# The Intent card and the target rule: the intent description's rows when there is one, the plain
# intent line otherwise; under Clouded Sight the dash and the clouded line, no rule.
func _show_intent(view: UnitDetailViewModel) -> void:
	var entry: IntentViewModel.Entry = view.intent
	_clouded.text = clouded_text
	_clouded.visible = view.is_intent_hidden and not clouded_text.is_empty()
	for label: Label in [_song, _signature_line, _defeat]:
		label.visible = false
	_action_icon.visible = false
	if view.is_intent_hidden or (entry == null and view.intent_text.is_empty()):
		_intent.text = no_intent_text
		_rule_row.visible = false
		return
	if entry == null:
		_intent.text = intent_format % [view.intent_text]
	else:
		_intent.text = entry.action_line
		_show_line(_song, entry.song_line)
		_show_line(_signature_line, entry.signature_line)
		_show_line(_defeat, entry.defeat_line)
		var kind_icon: Texture2D = null
		if entry.kind < kind_icons.size():
			kind_icon = kind_icons[entry.kind]
		_action_icon.texture = IntentRuleTooltip.action_glyph(entry, kind_icon)
		_action_icon.visible = _action_icon.texture != null
	_rule.text = rule_format % [view.target_rule_text]
	_rule_row.visible = not view.target_rule_text.is_empty()
	_rule_icon.texture = IntentRuleTooltip.rule_glyph(entry) if entry != null else null
	_rule_icon.visible = _rule_icon.texture != null
	_rule.theme_type_variation = (
			&"IntentRuleDarkText" if entry != null and entry.is_darkness_rule
			else &"DetailRuleText"
	)


func _show_line(label: Label, text: String) -> void:
	label.text = text
	label.visible = not text.is_empty()
