# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     run_all.gd
# Author:
# Created:  November 18, 2026
# Modified: December 3, 2026
# ==============================================================================

extends "res://tests/ui/ui_suite.gd"
## Theme suite (UI style guide, docs/design/ui-style.md): both themes against the guide (each
## token set, contrast, colours, font sizes and floors, fonts, row looks, radii, no shadows), the
## background glow, then the scenes, scripts and project settings against the themes (no look
## overrides in scenes, the 12 floor only under ui/battle/, no token colours written in scripts,
## the base size and theme settings, the tile overlays' tokens), in the case files declaring this
## suite (run through the base; each one's class doc lists its checks). The shared helpers are
## [code]tests/ui/ui_suite.gd[/code]'s.
##
## Run from the repo root:
## [code]godot --headless --path bandit-bash --script res://tests/ui/theme/run_all.gd[/code].
## Prints one PASS or FAIL line per check and [code]--- N passed, M failed, K skipped ---[/code];
## exits with code 1 on any failure. Needs no test user folder: nothing is saved.

# The test report's line on this suite; tools/run_tests.sh reads it from this one line.
const SUITE_DESCRIPTION: String = "Both themes and their tokens against the style guide; the glow"

var _frame: int = 0


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_start("Shared theme tests")
		_run_case_files()
		_finish()
	return false
