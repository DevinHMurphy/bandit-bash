# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     run_all.gd
# Author:
# Created:  December 3, 2026
# Modified: December 3, 2026
# ==============================================================================

extends SceneTree
## Headless tests for the [code]Motion[/code] autoload, reduced motion and the focus ring: the
## tokens, speed, skip, instant, the helpers under reduced motion, stagger, the Options row and
## the seat settings, and the ring following focus. They are the case files declaring this suite,
## built with the root, which [code]tests/case_files.gd[/code] finds and runs in path order; each
## one's class doc lists its checks.
##
## Run from the repo root:[br]
## [code]godot --headless --path bandit-bash --script res://tests/motion/run_all.gd[/code][br]
## The cases run on the first frame, when autoloads exist, and step every tween themselves, so no
## case waits on the clock. Prints PASS, FAIL or SKIP per check and exits 1 if any fails. Errors
## from Motion for a refused speed or ease below are expected; only FAIL lines mean a problem.

# The test report's line on this suite; tools/run_tests.sh reads it from this one line.
const SUITE_DESCRIPTION: String = "Motion tokens, speed, skip, reduced motion, Options row, ring"

const GroupClock = preload("res://tests/group_clock.gd")
const CaseFiles = preload("res://tests/case_files.gd")

var _failures: int = 0
var _passes: int = 0
var _skips: int = 0
var _frame: int = 0


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame != 1:
		return false
	print("--- Motion tests. Errors from Motion below are expected. ---")
	CaseFiles.run(self, _check, root, _has_test_user_dir(), _skip)
	GroupClock.stop()
	print("--- %d passed, %d failed, %d skipped ---" % [_passes, _failures, _skips])
	quit(1 if _failures > 0 else 0)
	return false


func _check(case_name: String, passed: bool, detail: String = "") -> void:
	if passed:
		_passes += 1
		print("PASS  %s" % [case_name])
		return
	_failures += 1
	print("FAIL  %s%s" % [case_name, "" if detail.is_empty() else "  (%s)" % [detail]])


func _skip(case_name: String, reason: String) -> void:
	_skips += 1
	print("SKIP  %s: %s" % [case_name, reason])


# tools/run_tests.sh gives each suite a user folder with this name on its path.
func _has_test_user_dir() -> bool:
	for part: String in OS.get_user_data_dir().split("/"):
		if part.begins_with("bandit_bash_tests"):
			return true
	return false
