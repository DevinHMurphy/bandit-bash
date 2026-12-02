# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     route_stall_cases.gd
# Author:
# Created:  December 1, 2026
# Modified: December 2, 2026
# ==============================================================================

extends "res://tests/net/net_case_base.gd"
## A route's threaded load that stops making progress (BUG-076) or fails (BUG-082), for
## tests/net/run_all.gd, on the real [code]SceneRouter[/code]: the worker pool runs one
## low-priority task at a time, so no second pool thread can take a scene preloaded by a script
## the load compiles (the engine deadlock behind the stall); a load staged as stalled, through the
## router's loader seams, warns once, routes nothing again and enters its screen once when it
## finishes; one whose progress moves never warns, nor any at 0 s; in co-op a stalled load still
## reports its progress, and the host's seat loads the gate once its screen is in. A load staged
## as failed is collected, then loads at once; failing again, it logs an error and thaws the
## screen; stopped, it is collected; the other statuses keep their paths. The cases pump the
## router's frame step and put its state, seams and limit back.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "net"

const NetHarness = preload("res://tests/net/harness/net_harness.gd")
const NetRelayScript = preload("res://scripts/autoload/net_relay.gd")
const LoopbackNetwork = preload("res://tests/net/harness/loopback_network.gd")

const RATIO_SETTING: String = "threading/worker_pool/low_priority_thread_ratio"
const MAX_THREADS_SETTING: String = "threading/worker_pool/max_threads"
# Pool sizes the ratio is checked against: one low-priority slot on any machine up to the last.
const POOL_SIZES: PackedInt32Array = [2, 4, 6, 8, 12, 16, 24, 32, 64, 128, 256]
# How long the second low-priority task is given to start beside the first, which holds its slot.
const BESIDE_WAIT_MSEC: int = 300

# The stall limit the cases set, and how long they pump past it.
const STALL_SECONDS: float = 0.2
const PAST_STALL_MSEC: int = 450
# A stall staged at this progress, as the frozen loads read (0.4 on STARTING_HEIRLOOM).
const STALL_FRACTION: float = 0.4
# Progress a moving staged load gains on each read: small enough that it never reaches the cap
# (0.99) in the case's pump, where it would stand still and rightly warn.
const MOVING_STEP: float = 0.001

const ROUTED: SceneRouter.Screen = SceneRouter.Screen.RESULTS
const WARNING_PART: String = "has made no progress for"
const LOADING_LINE: String = "Loading RESULTS for the route."
const ENTERED_LINE: String = "Entered screen RESULTS."
# The router's lines for a failed load, one failing again, and one the loader doesn't know
# (THREAD_LOAD_INVALID_RESOURCE is 0).
const FAILED_PART: String = "failed to load on a thread; loading it now"
const FAILED_AGAIN_PART: String = "failed on a thread and at once"
const UNKNOWN_PART: String = "didn't load on a thread (status 0)"
# How long a held load is pumped before it is let go: under any stall limit the cases set.
const HELD_MSEC: int = 100

const WAIT_LIMIT_MSEC: int = 10000
const POLL_PAUSE_MSEC: int = 10

# The co-op run's Steam ids are this plus the seat.
const FIRST_STEAM_ID: int = 76561198000000001
const SEAT_COUNT: int = 2
const HOST_SEAT: int = 0

var _lines: LineCatcher = LineCatcher.new()
# The tree's current scene while a probe stands in for it (_show_probe()).
var _kept_scene: Node = null


func run() -> void:
	var kept_screen: SceneRouter.Screen = SceneRouter.current_screen
	var kept_previous: SceneRouter.Screen = SceneRouter.previous_screen
	var kept_seconds: float = SceneRouter.stall_warning_seconds
	var kept_reader: Callable = SceneRouter._read_load_status
	var kept_collector: Callable = SceneRouter._collect_load
	var kept_loader: Callable = SceneRouter._load_now
	OS.add_logger(_lines)
	_test_one_low_priority_slot()
	_test_stalled()
	_test_moving()
	_test_failed_then_loaded()
	_test_failed_twice()
	_test_failed_stopped()
	_test_other_statuses()
	_test_coop_gate()
	OS.remove_logger(_lines)
	SceneRouter._read_load_status = kept_reader
	SceneRouter._collect_load = kept_collector
	SceneRouter._load_now = kept_loader
	SceneRouter.stall_warning_seconds = kept_seconds
	# Back where the suite was, so no later case or the exit follows a route made here.
	SceneRouter.goto_screen(SceneRouter.Screen.LOADING)
	SceneRouter.current_screen = kept_screen
	SceneRouter.previous_screen = kept_previous


# The ratio leaves one low-priority slot on every pool size, and the pool keeps to it: a second
# low-priority task doesn't start while the first holds the slot, and runs once it lets go.
func _test_one_low_priority_slot() -> void:
	var ratio: float = ProjectSettings.get_setting(RATIO_SETTING, -1.0)
	var slots: PackedInt32Array = []
	for size: int in POOL_SIZES:
		slots.append(_low_priority_slots(size, ratio))
	var threads: int = ProjectSettings.get_setting(MAX_THREADS_SETTING, -1)
	if threads < 0:
		threads = OS.get_processor_count()
	var probe: SlotProbe = SlotProbe.new()
	var first: int = WorkerThreadPool.add_task(probe.hold)
	var held: bool = _wait(probe.is_holding)
	var second: int = WorkerThreadPool.add_task(probe.mark)
	OS.delay_msec(BESIDE_WAIT_MSEC)
	var ran_beside: bool = probe.is_marked()
	probe.release()
	WorkerThreadPool.wait_for_task_completion(first)
	WorkerThreadPool.wait_for_task_completion(second)
	var every_one: bool = true
	for count: int in slots:
		every_one = every_one and count == 1
	_check((
			"route stall: the worker pool runs one low-priority task at a time, so no second"
			+ " thread takes a load's preload (BUG-076)"
	), every_one and held and not ran_beside and probe.is_marked(), (
			"ratio %s, slots by pool size %s; %d threads here; first held %s, second ran beside"
			+ " it %s, ran after %s"
	) % [ratio, slots, threads, held, ran_beside, probe.is_marked()])


# A route load staged as stalled: one warning once it has stood still past the limit, none more
# however long it stands, no second load or entry meanwhile; once the load goes on, it enters its
# screen once.
func _test_stalled() -> void:
	var stall: Stall = _stage(0.0)
	SceneRouter._networked_goto_screen(ROUTED)
	_pump(PAST_STALL_MSEC)
	var warned: PackedStringArray = _lines.take()
	_pump(PAST_STALL_MSEC)
	var later: PackedStringArray = _lines.take()
	var waited_on: bool = (
			SceneRouter.is_route_loading() and SceneRouter.current_screen != ROUTED
	)
	stall.is_stalled = false
	var finished: bool = _finish_route()
	var entered: PackedStringArray = _lines.take()
	var all: PackedStringArray = warned + later + entered
	_check((
			"route stall: a route load with no progress warns once, routes nothing again, and"
			+ " enters its screen once it finishes"
	), (
			_count(warned, WARNING_PART) == 1
			and _count(warned, "progress %s" % [STALL_FRACTION]) == 1
			and _count(warned, SceneRouter.SCREEN_PATHS[ROUTED]) == 1
			and _count(later, WARNING_PART) == 0
			and waited_on and finished and SceneRouter.current_screen == ROUTED
			and _count(all, LOADING_LINE) == 1 and _count(all, ENTERED_LINE) == 1
	), "waited on %s, finished %s, now %s; %s" % [
		waited_on, finished, SceneRouter.Screen.find_key(SceneRouter.current_screen), all,
	])
	_unstage()


# A load whose progress moves on every read, standing past the limit in all, never warns; one
# stalled with the limit at 0 never warns either.
func _test_moving() -> void:
	var stall: Stall = _stage(MOVING_STEP)
	SceneRouter._networked_goto_screen(ROUTED)
	_pump(PAST_STALL_MSEC * 2)
	stall.is_stalled = false
	var moved: bool = _finish_route()
	var moving: PackedStringArray = _lines.take()
	stall = _stage(0.0)
	SceneRouter.stall_warning_seconds = 0.0
	SceneRouter._networked_goto_screen(ROUTED)
	_pump(PAST_STALL_MSEC * 2)
	stall.is_stalled = false
	var unwatched: bool = _finish_route()
	var off: PackedStringArray = _lines.take()
	_check((
			"route stall: a route load whose progress moves never warns, nor any with the limit"
			+ " at 0 s"
	), (
			moved and unwatched
			and _count(moving, WARNING_PART) == 0 and _count(moving, ENTERED_LINE) == 1
			and _count(off, WARNING_PART) == 0 and _count(off, ENTERED_LINE) == 1
	), "moved %s, unwatched %s; %s; %s" % [moved, unwatched, moving, off])
	_unstage()


# A route load that ends FAILED: the router collects it, so the loader knows the path no more,
# then loads the screen at once and enters it, with one warning and no error.
func _test_failed_then_loaded() -> void:
	var ending: Ending = _stage_end(ResourceLoader.THREAD_LOAD_FAILED)
	SceneRouter._networked_goto_screen(ROUTED)
	var finished: bool = _finish_route()
	var lines: PackedStringArray = _lines.take()
	var left: ResourceLoader.ThreadLoadStatus = _loader_status()
	_check((
			"route failure: a failed route load is collected, then loads at once and enters its"
			+ " screen (BUG-082)"
	), (
			finished and SceneRouter.current_screen == ROUTED
			and ending.collects == 1 and ending.plain_loads == 1
			and left == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
			and _count(lines, FAILED_PART) == 1 and _count(lines, FAILED_AGAIN_PART) == 0
			and _count(lines, ENTERED_LINE) == 1
	), "finished %s, now %s; collects %d, plain loads %d; loader status after %d; %s" % [
		finished, SceneRouter.Screen.find_key(SceneRouter.current_screen), ending.collects,
		ending.plain_loads, left, lines,
	])
	_unstage()


# A failed route load whose plain load fails too: one error, the route ends, the screen it froze
# thaws and stays, and nothing is left with the loader.
func _test_failed_twice() -> void:
	var ending: Ending = _stage_end(ResourceLoader.THREAD_LOAD_FAILED)
	ending.fails_plain_load = true
	var probe: Node = _show_probe()
	SceneRouter._networked_goto_screen(ROUTED)
	var froze: bool = probe.process_mode == Node.PROCESS_MODE_DISABLED
	var finished: bool = _finish_route()
	var lines: PackedStringArray = _lines.take()
	var thawed: bool = (
			probe.process_mode == Node.PROCESS_MODE_INHERIT and SceneRouter._frozen == null
	)
	var left: ResourceLoader.ThreadLoadStatus = _loader_status()
	_hide_probe(probe)
	_check((
			"route failure: a failed route load that fails again at once logs an error, thaws"
			+ " the screen and leaves nothing with the loader (BUG-082)"
	), (
			froze and finished and thawed
			and SceneRouter.current_screen == SceneRouter.Screen.START
			and ending.collects == 1 and ending.plain_loads == 1
			and left == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
			and _count(lines, FAILED_AGAIN_PART) == 1 and _count(lines, ENTERED_LINE) == 0
	), "froze %s, finished %s, thawed %s, now %s; collects %d, plain loads %d; loader %d; %s" % [
		froze, finished, thawed, SceneRouter.Screen.find_key(SceneRouter.current_screen),
		ending.collects, ending.plain_loads, left, lines,
	])
	_unstage()


# A route whose load ended FAILED, stopped by a route to the screen showing before the router
# polled it: the load is collected there and then, nothing waits to be collected, and the screen
# thaws.
func _test_failed_stopped() -> void:
	var ending: Ending = _stage_end(ResourceLoader.THREAD_LOAD_FAILED)
	var probe: Node = _show_probe()
	SceneRouter._networked_goto_screen(ROUTED)
	var done: bool = _wait(func() -> bool:
		return _loader_status() == ResourceLoader.THREAD_LOAD_LOADED
	)
	SceneRouter._networked_goto_screen(SceneRouter.Screen.START)
	var lines: PackedStringArray = _lines.take()
	var thawed: bool = (
			probe.process_mode == Node.PROCESS_MODE_INHERIT and SceneRouter._frozen == null
	)
	var left: ResourceLoader.ThreadLoadStatus = _loader_status()
	_hide_probe(probe)
	_check((
			"route failure: stopping a route whose load failed collects it at once, leaving"
			+ " nothing registered (BUG-082)"
	), (
			done and thawed and not SceneRouter.is_route_loading()
			and SceneRouter._abandoned_paths.is_empty()
			and ending.collects == 1 and ending.plain_loads == 0
			and left == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
			and _count(lines, ENTERED_LINE) == 0
	), "done %s, thawed %s; abandoned %s; collects %d, plain loads %d; loader %d; %s" % [
		done, thawed, SceneRouter._abandoned_paths, ending.collects, ending.plain_loads, left,
		lines,
	])
	_unstage()


# The statuses the fix leaves alone: IN_PROGRESS waits, collecting nothing; LOADED is collected
# once and swapped in with no plain load; INVALID_RESOURCE warns and loads at once with nothing
# collected. The staged INVALID_RESOURCE hides a real request, which the case collects itself.
func _test_other_statuses() -> void:
	var ending: Ending = _stage_end(ResourceLoader.THREAD_LOAD_LOADED)
	ending.is_held = true
	SceneRouter._networked_goto_screen(ROUTED)
	_pump(HELD_MSEC)
	var waited: bool = (
			SceneRouter.is_route_loading() and ending.collects == 0
			and SceneRouter.current_screen != ROUTED
	)
	ending.is_held = false
	var loaded: bool = _finish_route()
	var loaded_lines: PackedStringArray = _lines.take()
	var loaded_ok: bool = (
			loaded and SceneRouter.current_screen == ROUTED
			and ending.collects == 1 and ending.plain_loads == 0
			and _loader_status() == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
			and _count(loaded_lines, ENTERED_LINE) == 1 and _count(loaded_lines, FAILED_PART) == 0
	)
	_unstage()
	ending = _stage_end(ResourceLoader.THREAD_LOAD_INVALID_RESOURCE)
	SceneRouter._networked_goto_screen(ROUTED)
	var unknown: bool = _finish_route()
	var unknown_lines: PackedStringArray = _lines.take()
	var unknown_ok: bool = (
			unknown and SceneRouter.current_screen == ROUTED
			and ending.collects == 0 and ending.plain_loads == 0
			and _count(unknown_lines, UNKNOWN_PART) == 1
			and _count(unknown_lines, ENTERED_LINE) == 1
	)
	_unstage()
	if _loader_status() != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_get(SceneRouter.SCREEN_PATHS[ROUTED])
	_check((
			"route failure: IN_PROGRESS waits, LOADED is collected once, INVALID_RESOURCE loads"
			+ " at once collecting nothing, as before the failure fix"
	), waited and loaded_ok and unknown_ok, "waited %s; loaded %s: %s; unknown %s: %s" % [
		waited, loaded_ok, loaded_lines, unknown_ok, unknown_lines,
	])


# A two-seat co-op run, the host's peer on the tree's own API so the NetRelay autoload is the
# host, with its gate open for the routed screen: while the route's load stands still the host's
# seat reports its progress and isn't Loaded; once the load finishes and the screen is in, it is.
func _test_coop_gate() -> void:
	const CASE_NAME: String = (
			"route stall: a stalled co-op route reports its progress, then loads the host's gate"
			+ " once its screen is in"
	)
	if not _has_test_user_dir():
		_skip(CASE_NAME, "needs a test user folder (see run_all.gd's class doc)")
		return
	var rig: Rig = _start_coop()
	if rig == null:
		_check(CASE_NAME, false, "the co-op rig didn't start")
		return
	NetRelay.set_shown_screen(NetRelayScript.NO_SCREEN)
	var key: Vector2i = NetRelay.open_gate(ROUTED)
	rig.settle()
	var stall: Stall = _stage(0.0)
	SceneRouter._networked_goto_screen(ROUTED)
	_pump(PAST_STALL_MSEC)
	var during: ReadyGate.GateState = NetRelay.gate_state()
	stall.is_stalled = false
	var finished: bool = _finish_route()
	# The frame's end, as SceneTree.scene_changed tells it once the routed scene is in.
	SceneRouter._on_tree_scene_changed()
	rig.settle()
	var after: ReadyGate.GateState = NetRelay.gate_state()
	var lines: PackedStringArray = _lines.take()
	var reported: float = during.progress_by_seat.get(HOST_SEAT, -1.0)
	_check(CASE_NAME, (
			key.y == ROUTED
			and is_equal_approx(reported, STALL_FRACTION)
			and not during.loaded_seats.has(HOST_SEAT)
			and finished and after.loaded_seats.has(HOST_SEAT)
			and _count(lines, WARNING_PART) == 1 and _count(lines, ENTERED_LINE) == 1
	), "key %s; stalled %s; finished %s; after %s; %s" % [
		key, during.to_args(), finished, after.to_args(), lines,
	])
	_unstage()
	_stop_coop(rig)


# The router's reads go to a staged load, stalled at STALL_FRACTION and gaining step on each read,
# under the cases' stall limit, from a screen that isn't ROUTED.
func _stage(step: float) -> Stall:
	var stall: Stall = Stall.new()
	stall.step = step
	SceneRouter._read_load_status = stall.read
	SceneRouter.stall_warning_seconds = STALL_SECONDS
	SceneRouter.current_screen = SceneRouter.Screen.START
	_lines.take()
	return stall


# The router's reads, collections and plain loads go to a staged load that ends at status, with no
# stall limit, from a screen that isn't ROUTED.
func _stage_end(status: ResourceLoader.ThreadLoadStatus) -> Ending:
	var ending: Ending = Ending.new()
	ending.status = status
	SceneRouter._read_load_status = ending.read
	SceneRouter._collect_load = ending.collect
	SceneRouter._load_now = ending.load_now
	SceneRouter.stall_warning_seconds = 0.0
	SceneRouter.current_screen = SceneRouter.Screen.START
	_lines.take()
	return ending


func _unstage() -> void:
	SceneRouter._read_load_status = Callable(ResourceLoader, &"load_threaded_get_status")
	SceneRouter._collect_load = Callable(ResourceLoader, &"load_threaded_get")
	SceneRouter._load_now = Callable(ResourceLoader, &"load")


# The loader's own status for ROUTED's path: INVALID_RESOURCE once no request of it is left.
func _loader_status() -> ResourceLoader.ThreadLoadStatus:
	return ResourceLoader.load_threaded_get_status(SceneRouter.SCREEN_PATHS[ROUTED])


# A node made the tree's current scene, so a route freezes it. The cases pump no frames, so the
# scene a route swapped in may still be pending, the current scene none.
func _show_probe() -> Node:
	var probe: Node = Node.new()
	probe.name = &"RouteFailureProbe"
	_root.add_child(probe)
	_kept_scene = _root.get_tree().current_scene
	_root.get_tree().current_scene = probe
	return probe


func _hide_probe(probe: Node) -> void:
	if _root.get_tree().current_scene == probe:
		_root.get_tree().current_scene = _kept_scene if is_instance_valid(_kept_scene) else null
	_kept_scene = null
	_root.remove_child(probe)
	probe.free()


# The router's frame step, every POLL_PAUSE_MSEC for msec.
func _pump(msec: int) -> void:
	var deadline: int = Time.get_ticks_msec() + msec
	while Time.get_ticks_msec() < deadline:
		SceneRouter._process(0.0)
		OS.delay_msec(POLL_PAUSE_MSEC)


func _finish_route() -> bool:
	return _wait(func() -> bool:
		SceneRouter._process(0.0)
		return not SceneRouter.is_route_loading()
	)


# Polls done every POLL_PAUSE_MSEC until it answers true, at most WAIT_LIMIT_MSEC.
func _wait(done: Callable) -> bool:
	var deadline: int = Time.get_ticks_msec() + WAIT_LIMIT_MSEC
	while Time.get_ticks_msec() < deadline:
		if done.call():
			return true
		OS.delay_msec(POLL_PAUSE_MSEC)
	return done.call()


# A two-seat multiplayer run through SaveService with no starting offers left, the host's peer on
# the tree's own API and the client's relay on a loopback branch, both seated. Null, undone, when
# any of it fails.
func _start_coop() -> Rig:
	SaveFile.delete_folder("user://saves/")
	SaveService.open_save_file(1)
	var steam_ids: PackedInt64Array = []
	for seat: int in SEAT_COUNT:
		steam_ids.append(FIRST_STEAM_ID + seat)
	var started: Error = SaveService.start_new_multiplayer_run(steam_ids)
	var session: CampaignSession = CampaignService.session
	if started != OK or session == null or session.run == null:
		_end_run()
		return null
	for seat: int in session.run.seat_numbers():
		session.run.seat_run(seat).pending_offers.erase(StartingOffer.OFFER_KEY)
	var rig: Rig = Rig.new()
	rig.api = _root.get_tree().get_multiplayer()
	rig.kept_peer = rig.api.multiplayer_peer
	rig.harness = NetHarness.new(_root)
	var network: LoopbackNetwork = rig.harness.get_network()
	rig.api.multiplayer_peer = network.create_host()
	var clients: Array[MultiplayerPeer] = [network.create_client()]
	rig.harness.start_with_peers(clients)
	rig.settle()
	var peers: Dictionary[int, int] = {
		HOST_SEAT: LoopbackNetwork.HOST_ID,
		HOST_SEAT + 1: rig.harness.peer_id(0),
	}
	NetRelay.seats = _directory_of(peers)
	var relay: NetRelayScript = NetRelayScript.new()
	relay.name = &"NetRelay"
	rig.harness.branch(0).add_child(relay)
	relay.seats = _directory_of(peers)
	rig.settle()
	return rig


func _stop_coop(rig: Rig) -> void:
	NetRelay.set_shown_screen(NetRelayScript.NO_SCREEN)
	NetRelay.close_gate()
	rig.harness.stop()
	if rig.api.multiplayer_peer != null:
		rig.api.multiplayer_peer.close()
	rig.api.multiplayer_peer = rig.kept_peer
	NetRelay.seats = null
	_end_run()


func _end_run() -> void:
	if SaveService.has_multiplayer_campaign():
		SaveService.abandon_run(CampaignData.Mode.MULTIPLAYER)
	SaveService.close_save_file()
	SaveFile.delete_folder("user://saves/")


static func _directory_of(peers_by_seat: Dictionary[int, int]) -> SeatDirectory:
	var directory: SeatDirectory = SeatDirectory.new()
	for seat: int in peers_by_seat:
		directory.add_seat(seat, FIRST_STEAM_ID + seat, peers_by_seat[seat])
	return directory


func _has_test_user_dir() -> bool:
	for part: String in OS.get_user_data_dir().split("/"):
		if part.begins_with("bandit_bash_tests"):
			return true
	return false


# The low-priority slots WorkerThreadPool.init() gives a pool of size threads at ratio:
# CLAMP(threads * ratio, 1, threads - 1), truncated (Godot 4.7.1, core/object/worker_thread_pool).
static func _low_priority_slots(threads: int, ratio: float) -> int:
	var slots: int = int(threads * ratio)
	if slots < 1:
		return 1
	return mini(slots, threads - 1)


# How many of lines hold part.
static func _count(lines: PackedStringArray, part: String) -> int:
	var found: int = 0
	for line: String in lines:
		if line.contains(part):
			found += 1
	return found


# A route load as the router reads it while staged: in progress at fraction, which gains step on
# each read, until is_stalled is cleared; then the loader's own status for the real load.
class Stall:
	extends RefCounted

	var is_stalled: bool = true
	var fraction: float = STALL_FRACTION
	var step: float = 0.0

	func read(path: String, progress: Array) -> ResourceLoader.ThreadLoadStatus:
		if not is_stalled:
			return ResourceLoader.load_threaded_get_status(path, progress)
		progress.clear()
		progress.append(fraction)
		fraction = minf(fraction + step, 0.99)
		return ResourceLoader.THREAD_LOAD_IN_PROGRESS


# A route load as the router reads it while staged with an end: in progress while is_held, else
# the loader's own status until the real load is done, then status. Each collection and plain
# load is counted and passed to the loader; the plain load returns null when fails_plain_load.
class Ending:
	extends RefCounted

	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.THREAD_LOAD_FAILED
	var is_held: bool = false
	var fails_plain_load: bool = false
	var collects: int = 0
	var plain_loads: int = 0

	func read(path: String, progress: Array) -> ResourceLoader.ThreadLoadStatus:
		if is_held:
			progress.clear()
			progress.append(STALL_FRACTION)
			return ResourceLoader.THREAD_LOAD_IN_PROGRESS
		var real: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(
				path, progress
		)
		if real != ResourceLoader.THREAD_LOAD_LOADED:
			return real
		return status

	func collect(path: String) -> Resource:
		collects += 1
		return ResourceLoader.load_threaded_get(path)

	func load_now(path: String) -> Resource:
		plain_loads += 1
		if fails_plain_load:
			return null
		return ResourceLoader.load(path)


# Two low-priority pool tasks: hold() keeps its slot until release(), mark() only notes it ran.
# Read from the main thread while the tasks run, so every flag is locked.
class SlotProbe:
	extends RefCounted

	# The most hold() keeps its slot if never released: a guard, so a failed case can't hang.
	const HOLD_LIMIT_MSEC: int = 10000

	var _lock: Mutex = Mutex.new()
	var _is_holding: bool = false
	var _is_released: bool = false
	var _is_marked: bool = false

	func hold() -> void:
		_set_holding(true)
		var deadline: int = Time.get_ticks_msec() + HOLD_LIMIT_MSEC
		while Time.get_ticks_msec() < deadline and not _released():
			OS.delay_msec(5)
		_set_holding(false)

	func mark() -> void:
		_lock.lock()
		_is_marked = true
		_lock.unlock()

	func release() -> void:
		_lock.lock()
		_is_released = true
		_lock.unlock()

	func is_holding() -> bool:
		_lock.lock()
		var holding: bool = _is_holding
		_lock.unlock()
		return holding

	func is_marked() -> bool:
		_lock.lock()
		var marked: bool = _is_marked
		_lock.unlock()
		return marked

	func _set_holding(holding: bool) -> void:
		_lock.lock()
		_is_holding = holding
		_lock.unlock()

	func _released() -> bool:
		_lock.lock()
		var released: bool = _is_released
		_lock.unlock()
		return released


# The co-op case's peers: the tree's API with the host's loopback peer, the one it had before,
# and the harness holding the client's branch.
class Rig:
	extends RefCounted

	var api: MultiplayerAPI = null
	var kept_peer: MultiplayerPeer = null
	var harness: NetHarness = null

	# Steps the loopback network until idle, polling the client's branch and the host's API.
	func settle() -> void:
		for _taken: int in NetHarness.STEP_LIMIT:
			if harness.get_network().is_idle():
				return
			harness.get_network().step()
			harness.poll()
			api.poll()


# Keeps every printed line and every warning or error text while added with OS.add_logger: the
# router's log lines, its stall warning among them. The engine may call a logger from any thread,
# so the list is locked.
class LineCatcher:
	extends Logger

	var _kept: PackedStringArray = []
	var _lock: Mutex = Mutex.new()

	func _log_message(message: String, _is_error: bool) -> void:
		_keep(message)

	func _log_error(
			_function: String,
			_file: String,
			_line: int,
			code: String,
			rationale: String,
			_is_editor_notified: bool,
			_error_type: int,
			_backtraces: Array[ScriptBacktrace]
	) -> void:
		_keep(code if rationale.is_empty() else "%s %s" % [code, rationale])

	## The lines kept since the last call, then none.
	func take() -> PackedStringArray:
		_lock.lock()
		var taken: PackedStringArray = _kept
		_kept = []
		_lock.unlock()
		return taken

	func _keep(text: String) -> void:
		_lock.lock()
		_kept.append(text)
		_lock.unlock()
