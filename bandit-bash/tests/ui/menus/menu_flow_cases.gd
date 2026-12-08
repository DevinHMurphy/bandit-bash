# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     menu_flow_cases.gd
# Author:
# Created:  December 4, 2026
# Modified: December 7, 2026
# ==============================================================================

extends RefCounted
## The menus on the real router and save service, over frames ([method run] starts them; the
## suite waits for [method is_done]): boot opens Save Select with no save, the Main Menu with the
## last selected, Save Select when it fails; B on Save Select asks to quit with no save open and
## goes to Main with one, and B on Main goes to Save Select; Quit; Main's buttons and cards for a
## solo run, a hosted campaign and both; Main's and Save Select's measures as the boards draw them,
## their questions' widths and padding, and both fitting at 1280×720; the abandon questions; a
## failed Continue; Save Select's open error and delete question; New Run's shoulders and ☰ (a tap
## only); Options' line, rows, ☰ Apply and Apply in view at 1280×720; every screen's hints in the
## host's bar and the focus ring the only outline.

# The suite that runs this file; tests/case_files.gd finds it by this line.
const SUITE: String = "ui/menus"
# The cases create, break and delete save files.
const NEEDS_TEST_USER_FOLDER: bool = true

const GroupClock = preload("res://tests/group_clock.gd")
# Untyped, as a preloaded script class: its static first_screen() is then known.
const BOOT_SCRIPT = preload("res://ui/screens/boot.gd")

# The most frames a step may take to land: a scene change at the frame's end.
const MAX_WAIT_FRAMES: int = 300
# The base screen, the size Options must fit with its Apply row in view.
const BASE_SCREEN_SIZE: Vector2i = Vector2i(1280, 720)
# Frames left after a screen lands for its deferred focus and layout.
const SETTLE_FRAMES: int = 2

# Any fixed run seed.
const RUN_SEED: int = 0x51A7E
const HOST_ID: String = "76561198000000001"
const GUEST_ID: String = "76561198000000002"
const SERJEANT: String = "serjeant"
const IRON_VIPER: String = "iron_viper"
const BERSERKER: String = "berserker"
# The other two seats of a full hosted campaign.
const THIRD_ID: String = "76561198000000003"
const FOURTH_ID: String = "76561198000000004"
const FULL_TABLE: int = 4

# The boards' measures, in base units (Main, MainAbandon, MainAbandonCoop, SaveSelect,
# SaveSelectDelete, SaveSelectQuit).
const MAIN_TITLE_SIZE: int = 64
const SAVE_SELECT_TITLE_SIZE: int = 40
const DIALOG_TITLE_SIZE: int = 24
const TITLE_WEIGHT: int = 800
const DIALOG_TITLE_WEIGHT: int = 700
const RUN_CARD_WIDTH: float = 440.0
const RUN_CARD_TOP: float = 128.0
const SCREEN_EDGE: float = 96.0
const WELL_SIDE: float = 44.0
const CARD_ROW_WIDTH: float = 960.0
const DIALOG_PADDING: float = 24.0
const DIALOG_WIDTH: float = 480.0
const NARROW_DIALOG_WIDTH: float = 400.0
const WIDE_DIALOG_WIDTH: float = 520.0
const ALEGREYA: String = "res://assets/fonts/alegreya/alegreya.ttf"

# project.godot binds open_menu to this pad button (6), with no key.
const MENU_BUTTON: JoyButton = JOY_BUTTON_START

const SAVES_DIR: String = "user://saves/"

var _check: Callable
var _root: Window = null
var _tree: SceneTree = null
var _is_done: bool = false
var _was_instant: bool = false
var _quits: int = 0


## [param check]: called as check(case_name: String, passed: bool, detail: String).
## [param root]: the root viewport.
func _init(check: Callable, root: Window) -> void:
	_check = check
	_root = root


## Starts the cases, which run over frames; [method is_done] turns true after the last.
func run() -> void:
	_tree = _root.get_tree()
	_was_instant = Motion.instant
	Motion.instant = true
	_run_frames()


## Whether every case has run.
func is_done() -> bool:
	return _is_done


func _run_frames() -> void:
	await _tree.process_frame
	_test_launch_path()
	await _test_back_and_quit()
	await _test_main_buttons()
	await _test_main_look()
	await _test_abandon_questions()
	await _test_continue_failure()
	await _test_save_select_errors()
	await _test_save_select_look()
	await _test_new_run()
	await _test_options()
	GroupClock.lap("menu flows: clean-up")
	_clear_saves()
	Motion.instant = _was_instant
	_is_done = true


# Boot's first screen: Save Select with no save; the last selected opened and the Main Menu; Save
# Select, nothing open, when it fails to open.
func _test_launch_path() -> void:
	GroupClock.lap("menu flows: launch path")
	_clear_saves()
	var no_save: SceneRouter.Screen = BOOT_SCRIPT.first_screen()
	_check.call("launch: with no save file, boot opens Save Select", (
			no_save == SceneRouter.Screen.SAVE_SELECT and not SaveService.has_open_save_file()
	))
	SaveService.open_save_file(2)
	SaveService.close_save_file()
	var good: SceneRouter.Screen = BOOT_SCRIPT.first_screen()
	var opened: int = SaveService.current_save_number
	_check.call("launch: boot opens the last selected save file and the Main Menu", (
			good == SceneRouter.Screen.MAIN_MENU and opened == 2
	), "screen %d, save %d" % [good, opened])
	SaveService.close_save_file()
	_break(_profile_path(2))
	var bad: SceneRouter.Screen = BOOT_SCRIPT.first_screen()
	_check.call("launch: a last selected save that fails to open sends boot to Save Select", (
			bad == SceneRouter.Screen.SAVE_SELECT and not SaveService.has_open_save_file()
	), "screen %d" % [bad])


# Save Select with no save open: B asks "Quit the game?", the dialog's title with no line under it
# (B again cancels); its Quit and the Quit button quit. With one open B goes to Main, and Main's B
# (Change save) back to Save Select.
func _test_back_and_quit() -> void:
	GroupClock.lap("menu flows: back and quit")
	_clear_saves()
	var screen: Node = await _goto(SceneRouter.Screen.SAVE_SELECT)
	screen.set(&"quit_handler", _count_quit)
	var dialog: MenuDialog = screen.call(&"get_dialog")
	var no_save_hint: String = _hint_text()
	_press_key(KEY_ESCAPE)
	var asked: bool = (
			dialog.is_open() and dialog.title_text == "Quit the game?"
			and dialog.get_question().is_empty()
			and dialog.get_cancel_button().text == "Cancel"
			and dialog.get_confirm_button().text == "Quit"
			and _hint_context() == &"DIALOG"
	)
	_press_key(KEY_ESCAPE)
	_check.call("save select: with no save open B asks to quit; B again cancels", (
			no_save_hint.contains("Quit") and asked and not dialog.is_open() and _quits == 0
			and _hint_context() == &"NO_SAVE"
	), "%s; asked %s" % [no_save_hint, asked])
	_press_key(KEY_ESCAPE)
	dialog.get_confirm_button().pressed.emit()
	var quit_by_question: int = _quits
	(screen.get_node(^"%QuitButton") as Button).pressed.emit()
	_check.call("save select: the question's Quit and the Quit button quit the game", (
			quit_by_question == 1 and _quits == 2
	), "%d, %d" % [quit_by_question, _quits])
	SaveService.open_save_file(1)
	screen = await _goto(SceneRouter.Screen.SAVE_SELECT)
	var open_hint: String = _hint_text()
	_press_key(KEY_ESCAPE)
	var main: Node = await _wait_for(SceneRouter.Screen.MAIN_MENU, screen)
	_check.call("save select: with a save open B goes to the Main Menu", (
			open_hint.contains("Main menu") and main != null
			and SaveService.current_save_number == 1
	), open_hint)
	var main_hint: String = _hint_text()
	_press_key(KEY_ESCAPE)
	var back: Node = await _wait_for(SceneRouter.Screen.SAVE_SELECT, main)
	_check.call("main menu: B (Change save) goes to Save Select, the save still open", (
			main_hint.contains("Change save") and back != null
			and SaveService.current_save_number == 1
	), main_hint)
	main = await _goto(SceneRouter.Screen.MAIN_MENU)
	main.set(&"quit_handler", _count_quit)
	(main.get_node(^"%QuitButton") as Button).pressed.emit()
	_check.call("main menu: Quit quits the game", _quits == 3, str(_quits))


# A solo run: Continue (focused) and Abandon with the run card. A hosted campaign: New Run, Resume
# and Abandon with the hosted card. Both: all four and both cards. The ring outlines focus alone.
func _test_main_buttons() -> void:
	GroupClock.lap("menu flows: main buttons")
	_clear_saves()
	SaveService.open_save_file(1)
	SaveService.start_new_solo_run(RUN_SEED, BERSERKER)
	var main: Node = await _goto(SceneRouter.Screen.MAIN_MENU)
	var continue_button: Button = main.get_node(^"%ContinueButton")
	var run_card: RunCard = main.call(&"get_run_card")
	_check.call("main menu: a solo run shows Continue (focused), Abandon and the run card", (
			_shown(main) == "Continue, Abandon"
			and continue_button.has_focus()
			and run_card.visible
			and run_card.get_commander_name() == RunSummaryText.unit_name(BERSERKER)
			and not (main.call(&"get_hosted_card") as Control).visible
	), _shown(main))
	var ring: FocusRing = SceneRouter.get_host().get_focus_ring()
	var style: StyleBoxFlat = continue_button.get_theme_stylebox(&"focus") as StyleBoxFlat
	_check.call("main menu: the focus ring is the only outline; the theme's focus keeps its fill", (
			ring.visible and ring.get_target() == continue_button
			and style != null and style.draw_center
			and style.border_width_left == 0 and style.border_width_top == 0
			and style.border_width_right == 0 and style.border_width_bottom == 0
	), "ring on %s; style %s" % [ring.get_target(), style])
	SaveService.abandon_run(CampaignData.Mode.SOLO)
	_write_hosted(1)
	main = await _goto(SceneRouter.Screen.MAIN_MENU)
	var hosted: HostedCampaignCard = main.call(&"get_hosted_card")
	_check.call("main menu: a hosted campaign shows New Run, Resume, Abandon and its card", (
			_shown(main) == "Resume, AbandonMulti, NewRun"
			and hosted.visible and hosted.get_rows().size() == 2
			and not (main.call(&"get_run_card") as Control).visible
			and (main.get_node(^"%NewRunButton") as Button).has_focus()
	), _shown(main))
	SaveService.start_new_solo_run(RUN_SEED, BERSERKER)
	main = await _goto(SceneRouter.Screen.MAIN_MENU)
	_check.call("main menu: a save with both shows both sets and both cards", (
			_shown(main) == "Continue, Abandon, Resume, AbandonMulti"
			and (main.call(&"get_run_card") as Control).visible
			and (main.call(&"get_hosted_card") as Control).visible
	), _shown(main))


# At 1280×720, as Main draws it: the title 64 in Alegreya 800 in text; the run card 440 wide at
# the right edge, 128 down, its tiles bg wells and its army in 44-unit wells; with a run and a full
# hosted campaign everything above the hint bar, the version line off the cards; the abandon
# questions 480 and 520 wide, padded 24, titled 24 in text. Leaves Main showing both.
func _test_main_look() -> void:
	GroupClock.lap("menu flows: main look")
	var old_size: Vector2i = _root.size
	_root.size = BASE_SCREEN_SIZE
	var main: Node = await _goto(SceneRouter.Screen.MAIN_MENU)
	var title: Label = main.get_node(^"%Title")
	_check.call("main menu: the title is 64 in Alegreya 800, in text", (
			_is_font(title, MAIN_TITLE_SIZE, TITLE_WEIGHT)
			and title.get_theme_color(&"font_color") == UiTokens.color(UiTokens.TEXT)
	), _font_detail(title))
	var card: RunCard = main.call(&"get_run_card")
	var rect: Rect2 = card.get_global_rect()
	_check.call("main menu: the run card is 440 wide, 96 from the right edge, 128 down", (
			is_equal_approx(rect.size.x, RUN_CARD_WIDTH)
			and is_equal_approx(rect.end.x, BASE_SCREEN_SIZE.x - SCREEN_EDGE)
			and is_equal_approx(rect.position.y, RUN_CARD_TOP)
	), str(rect))
	var tile: StatTile = card.get_node(^"%GoldTile")
	var well: StyleBoxFlat = tile.get_theme_stylebox(&"panel") as StyleBoxFlat
	var sprites: Node = card.get_node(^"%ArmySprites")
	var sides: PackedStringArray = []
	for child: Node in sprites.get_children():
		var shown: PanelContainer = child as PanelContainer
		if shown == null or shown.theme_type_variation != &"SpriteWellPanel":
			sides.append("%s not a well" % [child.name])
		elif not shown.size.is_equal_approx(Vector2(WELL_SIDE, WELL_SIDE)):
			sides.append(str(shown.size))
	_check.call("main menu: the stat tiles are bg wells; each army sprite stands in a 44 well", (
			well != null
			and well.bg_color == UiTokens.color(UiTokens.BG)
			and well.border_width_top == 0 and well.border_width_left == 0
			and sprites.get_child_count() > 0
			and sides.is_empty()
	), "; ".join(sides))
	var version_problems: PackedStringArray = [_version_problem(main)]
	_write_hosted(1, FULL_TABLE)
	main = await _goto(SceneRouter.Screen.MAIN_MENU)
	await _tree.process_frame
	var hosted: HostedCampaignCard = main.call(&"get_hosted_card")
	var outside: PackedStringArray = _outside_view(main.get_node(^"%Margin"))
	_check.call("main menu: a run and a full hosted campaign fit above the hint bar at 1280×720", (
			hosted.visible and hosted.get_rows().size() == FULL_TABLE
			and outside.is_empty()
	), "; ".join(outside))
	version_problems.append(_version_problem(main))
	_check.call("main menu: the version line shows unless the cards reach down to its place", (
			"".join(version_problems).is_empty()
	), "; ".join(version_problems))
	var dialog: MenuDialog = main.call(&"get_dialog")
	(main.get_node(^"%AbandonButton") as Button).pressed.emit()
	await _tree.process_frame
	var solo: String = _dialog_problem(dialog, DIALOG_WIDTH)
	_press_key(KEY_ESCAPE)
	(main.get_node(^"%AbandonMultiButton") as Button).pressed.emit()
	await _tree.process_frame
	var multi: String = _dialog_problem(dialog, WIDE_DIALOG_WIDTH)
	_press_key(KEY_ESCAPE)
	_check.call("main menu: the abandon questions are 480 and 520 wide, padded 24, titled 24", (
			solo.is_empty() and multi.is_empty()
	), "%s; %s" % [solo, multi])
	_root.size = old_size
	main = await _goto(SceneRouter.Screen.MAIN_MENU)


# With both: Abandon asks with Keep run / Abandon run, B cancels and focus returns; the hosted
# Abandon asks with Keep campaign / Abandon campaign, and confirming abandons it with a notice.
func _test_abandon_questions() -> void:
	GroupClock.lap("menu flows: abandon questions")
	var main: Node = SceneRouter.get_screen_node()
	var dialog: MenuDialog = main.call(&"get_dialog")
	var abandon: Button = main.get_node(^"%AbandonButton")
	abandon.grab_focus()
	abandon.pressed.emit()
	await _tree.process_frame
	var asked: bool = (
			dialog.is_open()
			and dialog.get_question().begins_with("Abandon this run?")
			and dialog.get_cancel_button().text == "Keep run"
			and dialog.get_confirm_button().text == "Abandon run"
			and _hint_context() == &"DIALOG"
	)
	_press_key(KEY_ESCAPE)
	_check.call("main menu: Abandon asks (Keep run / Abandon run); B keeps it, focus back", (
			asked and not dialog.is_open() and abandon.has_focus()
			and SaveService.has_solo_campaign() and _hint_context() == &"MENU"
	), dialog.get_question())
	var abandon_multi: Button = main.get_node(^"%AbandonMultiButton")
	abandon_multi.pressed.emit()
	await _tree.process_frame
	var asked_multi: bool = (
			dialog.is_open()
			and dialog.get_question().begins_with("Abandon this multiplayer campaign?")
			and dialog.get_cancel_button().text == "Keep campaign"
			and dialog.get_confirm_button().text == "Abandon campaign"
	)
	dialog.get_confirm_button().pressed.emit()
	await _tree.process_frame
	var notice: String = main.call(&"get_notice_text")
	var error: String = main.call(&"get_error_text")
	_check.call("main menu: the hosted Abandon asks, and confirming abandons it with a notice", (
			asked_multi
			and not SaveService.has_multiplayer_campaign()
			and not abandon_multi.visible
			and (
					notice == "Campaign abandoned and saved to the archive."
					or error == "Campaign abandoned. It couldn't be saved to the archive."
			)
			and (main.get_node(^"%ContinueButton") as Button).has_focus()
	), "notice '%s', error '%s'" % [notice, error])


# A run that won't load: the alert says why, and Continue stays pressable with focus; a fresh Main
# starts with the alert hidden.
func _test_continue_failure() -> void:
	GroupClock.lap("menu flows: continue failure")
	SaveService.clear_campaign()
	_break(_campaign_path(1, CampaignData.Mode.SOLO))
	var main: Node = await _goto(SceneRouter.Screen.MAIN_MENU)
	var continue_button: Button = main.get_node(^"%ContinueButton")
	continue_button.pressed.emit()
	await _tree.process_frame
	var error: String = main.call(&"get_error_text")
	_check.call("main menu: a failed Continue shows why and stays pressable, focused", (
			error.begins_with("Couldn't load the run (")
			and error.ends_with("). You can abandon it.")
			and continue_button.visible and not continue_button.disabled
			and continue_button.has_focus()
			and SceneRouter.current_screen == SceneRouter.Screen.MAIN_MENU
			and not (main.call(&"get_run_card") as Control).visible
	), error)
	var alert: MenuAlert = main.get_node(^"%Error") as MenuAlert
	var was_shown: bool = alert != null and alert.is_visible_in_tree() and alert.text == error
	main = await _goto(SceneRouter.Screen.MAIN_MENU)
	alert = main.get_node(^"%Error") as MenuAlert
	_check.call("main menu: the error shows in the alert, which a fresh Main hides", (
			was_shown and alert != null and not alert.visible
			and (main.call(&"get_error_text") as String).is_empty()
	))


# Save Select: a save restored from its backup says so on the notice line; one that breaks before
# it opens shows the open error; Delete asks (B cancels to its Delete), and confirming empties
# the card, focus on its New.
func _test_save_select_errors() -> void:
	GroupClock.lap("menu flows: save select errors")
	_clear_saves()
	for save_number: int in [1, 2, 3]:
		SaveService.open_save_file(save_number)
	SaveService.close_save_file()
	_restore_from_backup(_profile_path(3))
	var screen: Node = await _goto(SceneRouter.Screen.SAVE_SELECT)
	var notice: String = screen.call(&"get_notice_text")
	_check.call("save select: a save restored from its backup says so under the cards", (
			notice == "Save 3 was restored from its backup copy."
	), notice)
	var cards: Array[SaveCard] = screen.call(&"get_cards")
	_break(_profile_path(1))
	cards[0].get_open_button().pressed.emit()
	await _tree.process_frame
	var error: String = screen.call(&"get_error_text")
	_check.call("save select: a save that fails to open shows why and stays", (
			error.begins_with("Couldn't open save 1 (") and error.ends_with(").")
			and not SaveService.has_open_save_file()
			and SceneRouter.current_screen == SceneRouter.Screen.SAVE_SELECT
	), error)
	var dialog: MenuDialog = screen.call(&"get_dialog")
	var delete: Button = cards[1].get_delete_button()
	delete.pressed.emit()
	var asked: bool = (
			dialog.is_open()
			and dialog.get_question() == "Delete save 2? This can't be undone."
			and dialog.get_cancel_button().text == "Cancel"
			and dialog.get_confirm_button().text == "Delete"
	)
	_press_key(KEY_ESCAPE)
	_check.call("save select: Delete asks first; B cancels, focus back on Delete", (
			asked and not dialog.is_open() and delete.has_focus()
			and SaveFile.exists(_profile_path(2))
	), dialog.get_question())
	delete.pressed.emit()
	dialog.get_confirm_button().pressed.emit()
	await _tree.process_frame
	cards = screen.call(&"get_cards")
	var emptied: SaveCard = cards[1]
	_check.call("save select: confirming Delete empties the card, focus on its New", (
			emptied.get_state() == SaveFileSummary.State.EMPTY
			and not SaveFile.exists(_profile_path(2))
			and emptied.get_open_button().has_focus()
	), str(_root.gui_get_focus_owner()))


# At 1280×720, as Save Select draws it: the title 40 in Alegreya 800 in text; the cards a
# 960-unit row, centred; with an error line under a card everything above the hint bar; the
# delete question 480 wide and the quit question 400, its title alone.
func _test_save_select_look() -> void:
	GroupClock.lap("menu flows: save select look")
	_clear_saves()
	SaveService.open_save_file(1)
	SaveService.start_new_solo_run(RUN_SEED, BERSERKER)
	SaveService.close_save_file()
	var old_size: Vector2i = _root.size
	_root.size = BASE_SCREEN_SIZE
	var screen: Node = await _goto(SceneRouter.Screen.SAVE_SELECT)
	var title: Label = screen.get_node(^"%Title")
	_check.call("save select: the title is 40 in Alegreya 800, in text", (
			_is_font(title, SAVE_SELECT_TITLE_SIZE, TITLE_WEIGHT)
			and title.get_theme_color(&"font_color") == UiTokens.color(UiTokens.TEXT)
	), _font_detail(title))
	var row: Rect2 = (screen.get_node(^"%Cards") as Control).get_global_rect()
	_check.call("save select: the cards are a 960-unit row, centred", (
			is_equal_approx(row.size.x, CARD_ROW_WIDTH)
			and is_equal_approx(row.get_center().x, BASE_SCREEN_SIZE.x / 2.0)
	), str(row))
	var cards: Array[SaveCard] = screen.call(&"get_cards")
	cards[0].show_error("Couldn't open save 1 (File already in use).")
	for _settle: int in SETTLE_FRAMES:
		await _tree.process_frame
	var outside: PackedStringArray = _outside_view(screen.get_node(^"Margin"))
	_check.call("save select: the row, an error line and Quit fit over the hint bar at 1280×720", (
			outside.is_empty()
	), "; ".join(outside))
	var dialog: MenuDialog = screen.call(&"get_dialog")
	cards[0].get_delete_button().pressed.emit()
	await _tree.process_frame
	var delete: String = _dialog_problem(dialog, DIALOG_WIDTH)
	_press_key(KEY_ESCAPE)
	_press_key(KEY_ESCAPE)
	await _tree.process_frame
	var quit: String = _dialog_problem(dialog, NARROW_DIALOG_WIDTH)
	var title_alone: bool = (
			dialog.title_text == "Quit the game?" and dialog.get_question().is_empty()
	)
	_press_key(KEY_ESCAPE)
	_check.call("save select: the delete question 480 wide, the quit question 400, titled alone", (
			delete.is_empty() and quit.is_empty() and title_alone
	), "%s; %s" % [delete, quit])
	_root.size = old_size
	await _tree.process_frame


# New Run: its hints in the host's bar; RB steps the commander; ☰ presses Start run only as a tap
# (a release whose press it didn't see does nothing); a start that fails shows why.
func _test_new_run() -> void:
	GroupClock.lap("menu flows: new run")
	_clear_saves()
	SaveService.open_save_file(1)
	SaveService.start_new_solo_run(RUN_SEED, BERSERKER)
	var screen: Node = await _goto(SceneRouter.Screen.NEW_RUN)
	var picker: CommanderPicker = screen.call(&"get_picker")
	var labels: Dictionary[String, String] = screen.call(&"get_hint_labels")
	var hint: String = _hint_text()
	var menu_label: String = labels.get("MENU/open_menu", "")
	_check.call("new run: its hints show in the host's bar; ☰ reads Start run", (
			hint.contains("Commander") and hint.contains("Start run") and hint.contains("Back")
			and menu_label == "Start run"
	), hint)
	_press_pad(JOY_BUTTON_RIGHT_SHOULDER)
	var stepped: String = picker.get_selected_type_id()
	_press_pad(JOY_BUTTON_LEFT_SHOULDER)
	_check.call("new run: RB and LB step the commander", (
			stepped == IRON_VIPER and picker.get_selected_type_id() == SERJEANT
	), stepped)
	var confirms: Array[String] = []
	picker.confirmed.connect(func(type_id: String) -> void: confirms.append(type_id))
	_push_menu(false)
	var after_release: int = confirms.size()
	_push_menu(true)
	_push_menu(false)
	var status: String = picker.get_status()
	_check.call("new run: ☰ presses Start run on a tap, not on a stray release", (
			after_release == 0 and confirms.size() == 1 and confirms[0] == SERJEANT
	), "%d, %s" % [after_release, confirms])
	_check.call("new run: a run that can't start says why on the status line", (
			status == "Couldn't start the run (%s)." % [error_string(ERR_ALREADY_EXISTS)]
			and SceneRouter.current_screen == SceneRouter.Screen.NEW_RUN
	), status)


# Options: the game's line, the three volumes and Reduced motion; a change is unapplied until ☰
# (Apply) keeps it; its hints in the host's bar.
func _test_options() -> void:
	GroupClock.lap("menu flows: options")
	_clear_saves()
	SaveService.open_save_file(1)
	var screen: Node = await _goto(SceneRouter.Screen.OPTIONS)
	var panel: OptionsPanel = screen.call(&"get_panel")
	var labels: Dictionary[String, String] = screen.call(&"get_hint_labels")
	var reduced: Control = panel.get_node(^"%ReducedMotionToggle")
	var menu_label: String = labels.get("MENU/open_menu", "")
	var source: HintSource = screen.call(&"get_hint_source")
	_check.call("options: the line, the volume rows and Reduced motion; hints in the host's bar", (
			panel.get_status_text() == "Volume changes are heard at once; Apply keeps them."
			and panel.get_volume_row(SettingsData.Channel.MASTER) != null
			and panel.get_volume_row(SettingsData.Channel.MUSIC) != null
			and panel.get_volume_row(SettingsData.Channel.SFX) != null
			and reduced.is_visible_in_tree()
			and menu_label == "Apply"
			and SceneRouter.get_host().get_hint_bar().get_source() == source
	), panel.get_status_text())
	var slider: HSlider = panel.get_volume_row(SettingsData.Channel.MASTER).get_slider()
	var volume: int = int(slider.value) - 1 if slider.value > slider.min_value else (
			int(slider.value) + 1
	)
	slider.value = volume
	var unapplied: String = panel.get_status_text()
	_push_menu(true)
	_push_menu(false)
	_check.call("options: ☰ applies the change", (
			unapplied.begins_with("Unapplied")
			and panel.get_status_text().begins_with("Applied.")
			and SaveService.settings.get_volume(SettingsData.Channel.MASTER) == volume
	), "%s -> %s" % [unapplied, panel.get_status_text()])
	await _test_apply_in_view(panel)


# At 1280×720, the Apply row sits wholly above the host's hint bar; the rows above scroll when
# they don't fit.
func _test_apply_in_view(panel: OptionsPanel) -> void:
	var old_size: Vector2i = _root.size
	_root.size = BASE_SCREEN_SIZE
	for _settle: int in SETTLE_FRAMES + 1:
		await _tree.process_frame
	var apply: Button = panel.get_node(^"%ApplyButton")
	var scroll: ScrollContainer = panel.get_node(^"%Scroll")
	var settings: Control = panel.get_node(^"%Settings")
	var apply_bottom: float = apply.get_global_rect().end.y
	var bar_top: float = _hint_bar().get_global_rect().position.y
	_check.call("options: at 1280×720 Apply stays above the hint bar, the rows scrolling", (
			apply.is_visible_in_tree()
			and apply_bottom <= bar_top
			and scroll.size.y <= settings.get_combined_minimum_size().y
	), "Apply ends at y %.0f, the bar starts at y %.0f; rows %.0f of %.0f shown" % [
		apply_bottom, bar_top, scroll.size.y, settings.get_combined_minimum_size().y,
	])
	_root.size = old_size
	await _tree.process_frame


# Whether label reads size units in Alegreya at weight.
func _is_font(label: Label, size: int, weight: int) -> bool:
	var font: FontVariation = label.get_theme_font(&"font") as FontVariation
	var wght: int = TextServerManager.get_primary_interface().name_to_tag("wght")
	return (
			label.get_theme_font_size(&"font_size") == size
			and font != null and font.base_font != null
			and font.base_font.resource_path == ALEGREYA
			and font.variation_opentype.get(wght, 0) == weight
	)


func _font_detail(label: Label) -> String:
	var font: FontVariation = label.get_theme_font(&"font") as FontVariation
	return "%s, %d, %s" % [
		label.theme_type_variation, label.get_theme_font_size(&"font_size"),
		font.variation_opentype if font != null else "not a variation",
	]


# Why the open dialog isn't as the boards draw it, or "" when it is: width base units wide, a
# 24-unit padding, its title 24 in Alegreya 700 in text.
func _dialog_problem(dialog: MenuDialog, width: float) -> String:
	var panel: PanelContainer = dialog.get_node(^"%Panel")
	var title: Label = dialog.get_node(^"%Title")
	var style: StyleBox = panel.get_theme_stylebox(&"panel")
	var problems: PackedStringArray = []
	if not dialog.is_open():
		problems.append("not open")
	if not is_equal_approx(panel.size.x, width):
		problems.append("%.0f wide, not %.0f" % [panel.size.x, width])
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		if not is_equal_approx(style.get_content_margin(side), DIALOG_PADDING):
			problems.append("padding %.0f" % [style.get_content_margin(side)])
			break
	if (
			not _is_font(title, DIALOG_TITLE_SIZE, DIALOG_TITLE_WEIGHT)
			or title.get_theme_color(&"font_color") != UiTokens.color(UiTokens.TEXT)
	):
		problems.append("title %s" % [_font_detail(title)])
	return ", ".join(problems)


# What's wrong with Main's version line: shown where a card covers it, or hidden where none does;
# empty when right.
func _version_problem(main: Node) -> String:
	var version: Control = main.get_node(^"%VersionLabel")
	var place: Rect2 = version.get_global_rect()
	var is_covered: bool = false
	for path: NodePath in [^"%RunCard", ^"%HostedCampaignCard"]:
		var card: Control = main.get_node(path)
		if card.is_visible_in_tree() and card.get_global_rect().intersects(place):
			is_covered = true
	var is_shown: bool = version.is_visible_in_tree()
	if is_shown == not is_covered:
		return ""
	return "version %s at %s, covered %s" % ["shown" if is_shown else "hidden", place, is_covered]


# Every control shown under node (node's own rect isn't checked: a screen's frame spans it) that
# ends below the hint bar's top or past the screen's right edge, by name and rect; empty when all
# fit.
func _outside_view(node: Node) -> PackedStringArray:
	var bar_top: float = _hint_bar().get_global_rect().position.y
	var found: PackedStringArray = []
	for child: Node in node.get_children():
		var control: Control = child as Control
		if control == null or not control.is_visible_in_tree():
			continue
		if control is MenuDialog:
			continue
		var rect: Rect2 = control.get_global_rect()
		if rect.end.y > bar_top + 0.5 or rect.end.x > BASE_SCREEN_SIZE.x + 0.5:
			found.append("%s %s" % [control.name, rect])
		found.append_array(_outside_view(control))
	return found


# The open save's buttons shown, by short name, in order.
func _shown(main: Node) -> String:
	var names: PackedStringArray = []
	var buttons: Dictionary[String, NodePath] = {
		"Continue": ^"%ContinueButton",
		"Abandon": ^"%AbandonButton",
		"Resume": ^"%ResumeMultiButton",
		"AbandonMulti": ^"%AbandonMultiButton",
		"NewRun": ^"%NewRunButton",
	}
	for short_name: String in buttons:
		if (main.get_node(buttons[short_name]) as Control).visible:
			names.append(short_name)
	return ", ".join(names)


# Goes to screen and waits for a new screen node to land; it, settled.
func _goto(screen: SceneRouter.Screen) -> Node:
	var old: Node = SceneRouter.get_screen_node()
	SceneRouter.goto_screen(screen)
	return await _wait_for(screen, old)


# Waits for the router to show screen in a node other than old; that node, or null.
func _wait_for(screen: SceneRouter.Screen, old: Node) -> Node:
	var old_id: int = 0 if old == null else old.get_instance_id()
	for _frame: int in MAX_WAIT_FRAMES:
		var shown: Node = SceneRouter.get_screen_node()
		if (
				SceneRouter.current_screen == screen and SceneRouter.is_screen_ready()
				and shown != null and shown.get_instance_id() != old_id
		):
			for _settle: int in SETTLE_FRAMES:
				await _tree.process_frame
			return SceneRouter.get_screen_node()
		await _tree.process_frame
	return null


func _hint_bar() -> ControlHintBar:
	var bar: ControlHintBar = SceneRouter.get_host().get_hint_bar().get_bar()
	bar.refresh()
	return bar


func _hint_text() -> String:
	return _hint_bar().get_text()


func _hint_context() -> StringName:
	return _hint_bar().get_context()


func _count_quit() -> void:
	_quits += 1


func _profile_path(save_number: int) -> String:
	return SaveService.get_save_file_dir(save_number) + ProfileData.FILE_NAME


func _campaign_path(save_number: int, mode: CampaignData.Mode) -> String:
	return SaveService.get_save_file_dir(save_number) + CampaignData.get_file_name(mode)


# A hosted campaign of seat_count seats (2 to 4) in save_number's folder, as a host's lobby would
# write it.
func _write_hosted(save_number: int, seat_count: int = 2) -> void:
	var ids: PackedStringArray = PackedStringArray([HOST_ID, GUEST_ID, THIRD_ID, FOURTH_ID])
	var commanders: PackedStringArray = PackedStringArray(
			[SERJEANT, BERSERKER, IRON_VIPER, SERJEANT]
	)
	var hosted: CampaignData = CampaignData.create_multiplayer(
			RUN_SEED, ids.slice(0, seat_count), commanders.slice(0, seat_count)
	)
	var err: Error = SaveFile.write(
			_campaign_path(save_number, CampaignData.Mode.MULTIPLAYER), hosted.to_save_envelope()
	)
	if err != OK:
		push_error("menu_flow_cases: the hosted campaign wasn't written - %s" % [error_string(err)])


# Writes path again (its first copy becoming the backup), then spoils the live file, so the next
# read restores it from the backup.
func _restore_from_backup(path: String) -> void:
	var result: SaveFile.ReadResult = SaveFile.read(path)
	if result.error != OK or SaveFile.write(path, result.envelope) != OK:
		push_error("menu_flow_cases: %s couldn't be written twice." % [path])
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("menu_flow_cases: %s can't be written." % [path])
		return
	file.store_string("not a save")
	file.close()


# Replaces the file at path, and any copy of it, with text no reader accepts.
func _break(path: String) -> void:
	SaveFile.delete(path)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("menu_flow_cases: %s can't be written." % [path])
		return
	file.store_string("not a save")
	file.close()


func _clear_saves() -> void:
	SaveService.close_save_file()
	SaveFile.delete_folder(SAVES_DIR)


func _press_key(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = is_down
		_root.push_input(event, true)


func _press_pad(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = is_down
		_root.push_input(event, true)


# ☰ pressed or released alone.
func _push_menu(is_down: bool) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.device = 0
	event.button_index = MENU_BUTTON
	event.pressed = is_down
	_root.push_input(event, true)
