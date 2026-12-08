# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     run_motion.gd
# Author:
# Created:  December 8, 2026
# Modified: December 8, 2026
# ==============================================================================

class_name RunMotion
extends RefCounted
## The run screens' flights to the [ScreenHost]'s chrome (motion.md): gold flying to the run bar
## and ticking there ([method fly_gold], [method count_gold]), a bought item's icon flying to the
## run bar ([method fly_icon]), an HP gain floating up off a card ([method float_amount]). Each goes
## through the host's [FlyLayer] and [RunBar]; outside a host (a screen opened alone) nothing flies
## and null comes back. Reward cards deal in and the chosen one lifts ([method deal_cards],
## [method lift_card]). Only shows what the run already holds: nothing here changes or sends it.
##
## @tutorial(Motion): docs/design/ui-redesign/motion.md

const AMOUNT_SCENE: PackedScene = preload("res://ui/campaign/fly_amount_label.tscn")
const ICON_SCENE: PackedScene = preload("res://ui/campaign/victory/reward_icon.tscn")

## How far below its place a reward card starts as it is dealt, in base units (the Motion board's
## deal: 24 up to its place; Motion's largest move).
const DEAL_DISTANCE: float = 24.0

## How far the chosen reward card lifts above its place, in base units (motion.md: lifts 8).
const LIFT_DISTANCE: float = 8.0

## The other reward cards' opacity while one is chosen (motion.md: "the others fade").
# ASSUMPTION: (P24 515) they fade to 40%, as an event's other options do, so they come back on Back.
const OTHERS_ALPHA: float = 0.4


## The [ScreenHost] [param node] is shown in; null outside one.
static func host_of(node: Node) -> ScreenHost:
	var at: Node = node.get_parent() if node != null else null
	while at != null:
		var host: ScreenHost = at as ScreenHost
		if host != null:
			return host
		at = at.get_parent()
	return null


## Flies the gold the run gained or spent, [param to] less [param from], from [param source] to
## the run bar's gold, which ticks from [param from] to [param to] meanwhile; returns the tick's
## tween. Null outside a host or for no change.
static func fly_gold(source: Control, from: int, to: int) -> Tween:
	var host: ScreenHost = host_of(source)
	if host == null or from == to:
		return null
	var layer: FlyLayer = host.get_fly_layer()
	var amount: FlyAmountLabel = AMOUNT_SCENE.instantiate()
	layer.add_child(amount)
	amount.show_amount(to - from, FlyAmountLabel.Kind.GOLD)
	var target: Label = host.get_run_bar().get_value(RunBar.Value.GOLD)
	layer.fly(amount, _centred(layer.rect_of(source), amount.size), layer.rect_of(target))
	return host.get_run_bar().count_gold(from, to)


## The run bar over [param node]'s screen; null outside a host.
static func run_bar_of(node: Node) -> RunBar:
	var host: ScreenHost = host_of(node)
	return host.get_run_bar() if host != null else null


## Ticks the run bar's gold over [param node]'s screen from [param from] to [param to]
## ([method RunBar.count_gold]); returns the tween. Null outside a host or for no change.
static func count_gold(node: Node, from: int, to: int) -> Tween:
	var bar: RunBar = run_bar_of(node)
	if bar == null or from == to:
		return null
	return bar.count_gold(from, to)


## Flies [param texture] (the placeholder mark for none) from [param source] to [param target]
## (a run bar value, or its heirlooms) over Motion's Stage, landing as a square as tall as the
## target; returns the flight. Null outside a host.
static func fly_icon(source: Control, texture: Texture2D, target: Control) -> Tween:
	var host: ScreenHost = host_of(source)
	if host == null or target == null:
		return null
	var layer: FlyLayer = host.get_fly_layer()
	var icon: RewardIcon = ICON_SCENE.instantiate()
	layer.add_child(icon)
	icon.texture = texture
	var to: Rect2 = layer.rect_of(target)
	var side: float = to.size.y
	var landing: Rect2 = Rect2(to.get_center() - Vector2(side, side) * 0.5, Vector2(side, side))
	return layer.fly(icon, layer.rect_of(source), landing)


## Floats [param amount] of [param kind] up off [param source]'s top right and fades it, after
## [param delay] seconds ([method FlyAmountLabel.float_up]); returns the tween. Null outside a
## host.
static func float_amount(
		source: Control, amount: int, kind: FlyAmountLabel.Kind, delay: float = 0.0
) -> Tween:
	var host: ScreenHost = host_of(source)
	if host == null:
		return null
	var layer: FlyLayer = host.get_fly_layer()
	var label: FlyAmountLabel = AMOUNT_SCENE.instantiate()
	layer.add_child(label)
	label.show_amount(amount, kind)
	var from: Rect2 = layer.rect_of(source)
	label.position = Vector2(from.end.x - label.size.x, from.position.y)
	return label.float_up(delay)


## Deals [param cards] in from below, one after another (motion.md, Reward pick): each rises
## [constant DEAL_DISTANCE] and fades in, Motion's reward-card gap apart; returns the tween. Under
## reduced motion they fade in together. Null for no cards.
static func deal_cards(cards: Array[Control]) -> Tween:
	return Motion.stagger(cards, Motion.Stagger.REWARD_CARDS, DEAL_DISTANCE)


## Lifts [param chosen] [constant LIFT_DISTANCE] and fades the rest of [param row] to
## [constant OTHERS_ALPHA] over Motion's Panel while [param is_lifted]; else sets them back.
## Returns the tween, bound to [param chosen]. Under reduced motion nothing moves: the others
## fade over Motion's reduced time.
static func lift_card(chosen: Control, row: Array[Control], is_lifted: bool) -> Tween:
	var made: Tween = Motion.tween(chosen).set_parallel()
	var length: float = Motion.seconds(
			Motion.REDUCED_DURATION if Motion.reduced else Motion.Duration.PANEL
	)
	chosen.offset_transform_enabled = true
	var lift: float = -LIFT_DISTANCE if is_lifted and not Motion.reduced else 0.0
	Motion.apply_ease(made.tween_property(
			chosen, ^"offset_transform_position:y", lift, length
	), Motion.Ease.MOVE)
	var others_alpha: float = OTHERS_ALPHA if is_lifted else 1.0
	for control: Control in row:
		if control != chosen:
			Motion.apply_ease(made.tween_property(
					control, ^"modulate:a", others_alpha, length
			), Motion.Ease.EXIT if is_lifted else Motion.Ease.ENTER)
	return made


# A rect of item_size centred on rect.
static func _centred(rect: Rect2, item_size: Vector2) -> Rect2:
	return Rect2(rect.get_center() - item_size * 0.5, item_size)
