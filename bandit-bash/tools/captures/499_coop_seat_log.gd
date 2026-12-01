# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     499_coop_seat_log.gd
# Author:
# Created:  November 30, 2026
# Modified: November 30, 2026
# ==============================================================================

extends "res://tools/captures/capture_group.gd"
## The event log's frame in a teammate map owner's seat colour, beside the left column's, on a
## 4-seat battle staged by 499_coop_seat_colours's own staging (a borrowed instance of that group,
## its [code]_open_battle[/code]: a seeded co-op session begun unsaved, no opening swap): seat 2's
## map viewed as the host (orchid), then seat 0's viewed as seat 1 (the host's blue, the palest
## border on a dark panel), the screen opened again for seat 1 and the host's seat back after. The
## solo session comes back after, so the next group starts on the map as the one before left it.
## [br]
## Needs: the map (499_coop_seat_colours leaves it there).

# The group whose staging this one borrows.
const SeatColours = preload("res://tools/captures/499_coop_seat_colours.gd")

const SEATS: int = 4


func run() -> bool:
	if router_screen() != SCREEN_MAP:
		fail("the seat log shots need the map (screen %d)" % [router_screen()])
		return true
	var solo: CampaignSession = campaign()
	note("seat log shots: a seeded %d-seat run %X, its battle begun unsaved" % [SEATS, RUN_SEED])
	var staging: SeatColours = SeatColours.new()
	staging.attach(tree, _capture_shot)
	var coop: CampaignSession = await staging._open_battle(SEATS, false)
	if coop != null:
		await _seat_shots(coop)
		coop.close()
	node(^"CampaignService").set(&"session", solo)
	node(^"SceneRouter").call(&"goto_screen", SCREEN_MAP)
	await frames(SETTLE_FRAMES)
	return router_screen() == SCREEN_MAP


# Seat 2's map as the host sees it, then seat 0's as seat 1 sees it.
func _seat_shots(coop: CampaignSession) -> void:
	var battle: CombatEncounter = coop.encounter
	var service: Node = node(^"CampaignService")
	await _view_shot(battle.session_of_seat(2), 2, "coop_seat_log_seat2")
	if not service.call(&"set_local_seat", 1):
		fail("this machine couldn't take seat 1 for the seat 0 shot")
		return
	# The screen opened again plays seat 1, on its own map; from it, seat 0's is a teammate's.
	await _reopen_screen()
	var coop_ui: CoopBattle = scene().call(&"get_coop") as CoopBattle
	if coop_ui == null or coop_ui.get_viewed() != battle.session_of_seat(1).session_id:
		note("coop_seat_log_seat0: the screen didn't open on seat 1's map")
	await _view_shot(battle.session_of_seat(0), 0, "coop_seat_log_seat0")
	service.call(&"set_local_seat", 0)


# The gameplay screen opened again on the battle begun, for this machine's seat as it is now,
# with the staging's long end hold and no send offer delay.
func _reopen_screen() -> void:
	node(^"SceneRouter").call(&"goto_screen", SCREEN_GAMEPLAY)
	await frames(SETTLE_FRAMES)
	var screen: Node = scene()
	if screen == null or not screen.has_method(&"get_coop"):
		fail("the battle screen didn't open again for seat 1")
		return
	screen.set(&"end_banner_time", SeatColours.LONG_HOLD)
	(screen.call(&"get_coop") as CoopBattle).send_offer_delay = 0.0
	settle(battle_view())
	await frames(SETTLE_FRAMES)


# Views map and, when shot_name is set, captures it; notes when the HUD or the log's frame doesn't
# show seat's colours (-1: their own).
func _view_shot(map: CombatSession, seat: int, shot_name: String) -> void:
	scene().call(&"view_map", map.session_id)
	settle(battle_view())
	await frames(SETTLE_FRAMES)
	var hud: BattleHud = scene().call(&"get_hud") as BattleHud
	if hud == null:
		note("%s: no HUD" % [shot_name])
		return
	var expected: StringName = &"EventLogPanel"
	if seat >= 0:
		expected = StringName("EventLogPanelSeat%d" % [seat])
	var frame_type: StringName = hud.get_event_log().get_frame().theme_type_variation
	if hud.get_owner_seat() != seat or frame_type != expected:
		note("%s: the HUD shows seat %d, the log's frame %s; expected seat %d" % [
			shot_name, hud.get_owner_seat(), frame_type, seat,
		])
	if not shot_name.is_empty():
		await capture(shot_name)
