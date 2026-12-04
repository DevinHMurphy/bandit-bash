# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     run_all.gd
# Author:
# Created:  December 4, 2026
# Modified: December 4, 2026
# ==============================================================================

extends "res://tests/ui/ui_suite.gd"
## Screen host suite: the case files declaring it, built with the root. A case file whose cases
## run over frames (the real router's scene changes land at a frame's end) starts them in its
## [code]run()[/code] and reports [code]is_done()[/code] once its last case has run; the suite
## waits for each such file, up to [constant MAX_FRAMES] frames, before its summary.
##
## Run from the repo root:
## [code]godot --headless --path bandit-bash --script res://tests/ui/host/run_all.gd[/code].
## Prints one PASS, FAIL or SKIP line per check and
## [code]--- N passed, M failed, K skipped ---[/code]; exits with code 1 on any failure. Its run
## bar case needs a test user folder (see the base).

# The test report's line on this suite; tools/run_tests.sh reads it from this one line.
const SUITE_DESCRIPTION: String = "Screen host: swaps, freeze, ready timing, battle trip, chrome"

# The most frames a case file running over frames may take: far past the host cases' waits.
const MAX_FRAMES: int = 3000


func _process(_delta: float) -> bool:
	return false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_start("Screen host tests")
	var running: Array[RefCounted] = []
	for cases: RefCounted in _run_case_files():
		if cases.has_method(&"is_done"):
			running.append(cases)
	for cases: RefCounted in running:
		var waited: int = 0
		while not cases.call(&"is_done") and waited < MAX_FRAMES:
			waited += 1
			await process_frame
		if waited >= MAX_FRAMES:
			var script: Script = cases.get_script() as Script
			_check("suite: every case file running over frames finished", false, (
					"%s still running after %d frames" % [script.resource_path, waited]
			))
	_finish()
