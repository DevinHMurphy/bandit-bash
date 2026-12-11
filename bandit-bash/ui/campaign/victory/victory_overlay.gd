# ==============================================================================
# Bandit Bash
# Copyright (c) 2026 Derc Development
# Licensed under the MIT License. See LICENSE.
#
# File:     victory_overlay.gd
# Author:
# Created:  November 19, 2026
# Modified: December 10, 2026
# ==============================================================================

class_name VictoryOverlay
extends CanvasLayer
## A won combat's victory screen over a darkened scene, as the Victory board draws it: Grades, the
## Battle report and Rewards side by side, read from the run as saved ([CombatResultsModel],
## [VictoryRewards]), rebuilt after every command. Over the board after a win ([BattleScreen]); on
## a resumed run over a plain backdrop, still, once a reward is taken.[br] It plays itself
## (motion.md, Battle won): the ribbon unfurls, the grade rows land as the gold counts, the XP bars
## fill on playback time (level chips pop, their facts play: [CampaignPlayback]), then the rewards
## rise in last and take focus. Any press but fast_forward ends the play at once and still acts. A
## picker sends its reward's commands. Leave ([ReadyToggle], Ready in co-op) is refused while a
## reward must be settled by hand, asks first while others are open, skips them and is the seat's
## Ready at the gate ([ScreenGate]); once all are through [LeaveNodeCommand] goes, or after the
## Boss the run ends as won. A co-op seat whose map was lost sees only that and Leave. On Rewards,
## Army (U) opens the [ArmyView] ([ArmyViewLink]).
##
## @tutorial(UL5 plan): docs/plans/2026-11-19-ul5-victory-sequence.md

# ============================================================
# INPUT MAP SETUP (built-in ui_* actions read through the GUI; named actions in project.godot):
#   "ui_up" / "ui_down"    -> Up / Down arrows; d-pad, left stick   (REWARDS: along the reward rows
#                             and down to the button; in the report, a row of cards up or down)
#   "ui_left" / "ui_right" -> Left / Right arrows; d-pad, left stick (REWARDS: between the report's
#                             cards, and between the report and the rewards)
#   "ui_accept"            -> Enter, Space; pad A [Cross]           (press the focused row or
#                             button: a reward's picker, or Leave in REWARDS)
#   "ui_cancel"            -> Esc; pad B [Circle] (not read here: the picker and
#                             dialog take it first in _input; otherwise the host's pause menu)
#   "fast_forward"         -> F; RT [R2]   (polled each frame in RECAP_FILLING while held: fills
#                             run fast_forward_speed times faster; the one press that doesn't end
#                             the play)
#   "open_army"            -> U; pad L3   (read in _unhandled_input in REWARDS: the army view, to
#                             view and scrap; it reads its own keys while shown, and the overlay
#                             reads none of its own. A press during the play ends it, then opens)
#   Any other key, pad button or click while GRADE or RECAP_FILLING plays ends the play at once
#   (skip), then acts as it would without it; at other times it ends the motion playing
#   (Motion.skip_sequence).
#   Mouse: clicks on the rows and buttons (Army among them, in REWARDS); the wheel scrolls the
#   report; the backdrop takes the rest.
# Hint contexts: PLAY, REWARDS (BOSS after the Boss), the picker's own (ITEM, COMPARE and PLACE for
# the item pick, HEIRLOOM for a Key combat's heirloom, PICK and HEIRLOOM for its recruit pick's
# cards and unit column), CONFIRM, and the army view's (ARMY, ARMY_COMPARE, ARMY_DETAIL).
# ============================================================

# --- Victory stage (meaningful only after open()) -------------------------------------------
# GRADE:         the play's start: the grade rows land and the gold counts. Their landing ends ->
#                RECAP_FILLING. A press ends the whole play -> REWARDS.
# RECAP_FILLING: the report's bars fill one after another on playback time, each level reached
#                popping its card's chip. The last fill ending, or a press (every fill ends at
#                once), -> REWARDS.
# REWARDS:       the rewards rise in: a row per open reward, Leave (End run after the Boss) and
#                Army, which shows the army view over the stage and back. A row -> PICKING;
#                Leave stays in REWARDS, refused with the reason, while a reward must be settled
#                by hand; else -> CONFIRM_LEAVE while rewards are open, else the
#                skips and the seat's Ready; once the gate lets the team through, LEAVING as the
#                Leave resolves (or the run ends). A second co-op press takes Ready back.
# PICKING:       the reward's picker over the screen; the button is out of reach. Resolved or
#                cancelled -> REWARDS, rebuilt from the saved run.
# CONFIRM_LEAVE: the LeaveConfirmDialog. Leave (co-op: Skip) -> the skips and the seat's Ready,
#                back in REWARDS; Stay -> REWARDS.
# LEAVING:       input does nothing; the screen changes.
# A co-op seat whose map was lost (CombatResultsModel.is_lost) opens on REWARDS with neither the
# grades nor the report: the "Map lost" ribbon, its heirlooms' heals under it (LostMapHeals), the
# loss line and Leave (End run when another map beat the Boss).
# A resumed sequence opens on REWARDS, still, once a reward is taken, else plays from GRADE. There
# is no stage for gold: it is collected before the sequence opens. A rejected command stays in
# REWARDS. Any stage: the run leaving these results (any seat's Leave) -> LEAVING.
## Where the sequence is.
enum Stage {
	## The play's start: the grade rows landing, the gold counting.
	GRADE = 0,
	## The play's XP bars filling.
	RECAP_FILLING = 1,
	## The rewards, the play over.
	REWARDS = 4,
	## A reward's picker open.
	PICKING = 5,
	## Asking before leaving rewards behind.
	CONFIRM_LEAVE = 6,
	## Leaving for the map or the run's end.
	LEAVING = 7,
}

## The backdrop's opacity over the scene (ui-style.md: [code]bg[/code] at 85%).
const BACKDROP_ALPHA: float = 0.85

## The input action that opens the army view.
const ARMY_ACTION: StringName = &"open_army"

## The overlay's canvas layer while the army view shows: under the battle's unit detail pop-up
## (unit_detail_panel.tscn's Modal, layer 3), so the view's Details show over it, and over the
## board's own layers, which the battle screen hides under the overlay. Raising that pop-up's
## layer past the overlay's own (5) would let this go.
const ARMY_LAYER: int = 2

# ASSUMPTION: the failed seat's wordings (P11 question 134); no design doc words them.
## The ribbon of a co-op seat whose map was lost ([member CombatResultsModel.is_lost]).
const LOST_TITLE: String = "Map lost"

## The line under it: what the loss costs.
const LOST_TEXT: String = "Your map was lost: no gold, XP, item pick or Standout this combat."

# The grades' gold (Godot_FE's reward panel). Gold has no fact of its own, so it sounds here;
# level-ups sound through their facts (_play_level_up).
const _GOLD_CUE: StringName = &"gold_rewarded"

## How fast the XP fills play: 1.0 is the bar's own timing, 2.0 twice as fast. The battle screen
## sets it to its board's [member BattleView.playback_speed].[br]
## [b]Units:[/b] times real time.
@export_range(0.1, 8.0, 0.1) var playback_speed: float = 1.0

## How many times faster the fills play while fast_forward is held, on top of
## [member playback_speed]. The battle screen sets it to its board's
## [member BattleView.fast_forward_speed].[br]
## [b]Units:[/b] multiplier. [b]1.0:[/b] fast-forward does nothing.
@export_range(1.0, 16.0, 0.5) var fast_forward_speed: float = 4.0

var _stage: Stage = Stage.GRADE
var _seat: int = 0
var _model: CombatResultsModel = null
var _rewards: Array[VictoryReward] = []
var _picker: RewardPicker = null
var _link: CampaignLink = null
var _gate: ScreenGate = null
# The skips still to send before the seat's Ready, each once the one before resolved.
var _leave_commands: Array[CampaignCommand] = []
# The open fade, kept apart from the tracked sequence so it ends in the first frame under instant
# as ever (P24 519); a press ends it with the sequence.
var _fades: Array[Tween] = []
# Whether the Rewards panel has risen in; it waits, clear, through the play.
var _is_rewards_shown: bool = false
# The army view's link to the run, made with the overlay's link in open(); null before.
var _army: ArmyViewLink = null
# The overlay's canvas layer before the army view lowered it (ARMY_LAYER).
var _layer_before: int = 0

@onready var _root: Control = %Root
@onready var _layout: MarginContainer = $Root/Layout
@onready var _panels: HBoxContainer = %Panels
@onready var _backdrop: ColorRect = %Backdrop
@onready var _ribbon_label: Label = %RibbonText
@onready var _lost_map_heals: LostMapHeals = %LostMapHeals
@onready var _grade_stage: VictoryGradeStage = %VictoryGradeStage
@onready var _recap_stage: VictoryRecapStage = %VictoryRecapStage
@onready var _rewards_panel: PanelContainer = %RewardsPanel
@onready var _rewards_stage: VictoryRewardsStage = %VictoryRewardsStage
@onready var _status_label: Label = %Status
@onready var _primary_button: ReadyToggle = %PrimaryButton
@onready var _lost_note: Label = %LostNote
@onready var _ready_status: TeamReadyStatus = %TeamReadyStatus
# ASSUMPTION: (P24 691) Army at the Rewards panel's foot, out of the focus order; no board draws it.
@onready var _army_button: Button = %ArmyButton
@onready var _army_view: ArmyView = %ArmyView
@onready var _picker_holder: Control = %PickerHolder
@onready var _confirm: LeaveConfirmDialog = %LeaveConfirmDialog
@onready var _hints: ScreenHints = %ScreenHints
@onready var _hint_bar: ControlHintBar = %ControlHintBar


func _ready() -> void:
	_backdrop.color = UiTokens.with_alpha(UiTokens.BG, BACKDROP_ALPHA)
	_root.visible = false
	for panel: Control in [_grade_stage, _recap_stage, _rewards_stage]:
		panel.visible = false
	_show_status("")
	_primary_button.hint_bar = _hint_bar
	_primary_button.pressed.connect(_on_primary_button_pressed)
	_primary_button.ready_changed.connect(_on_primary_button_ready_changed)
	_army_button.pressed.connect(_open_army)
	_recap_stage.level_reached.connect(_on_recap_stage_level_reached)
	_rewards_stage.reward_chosen.connect(_on_rewards_stage_reward_chosen)
	_confirm.confirmed.connect(_on_confirm_confirmed)
	_confirm.cancelled.connect(_on_confirm_cancelled)
	var self_path: NodePath = _primary_button.get_path_to(_primary_button)
	_primary_button.focus_neighbor_left = self_path
	_primary_button.focus_neighbor_right = self_path
	_primary_button.focus_neighbor_bottom = self_path
	_root.resized.connect(_fit_report_room)
	_layout.minimum_size_changed.connect(_fit_report_room)
	_fit_report_room()


func _exit_tree() -> void:
	if _link != null:
		_link.close()
	if _gate != null:
		_gate.close()


# A press during the play ends it; any other first ends the motion playing. Either way it then
# reaches the GUI as without motion. Held fast_forward speeds the fills instead.
func _input(event: InputEvent) -> void:
	if not Motion.is_press(event) or is_army_open():
		return
	if is_playing() and not event.is_action(&"fast_forward"):
		skip()
		return
	_end_motion()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or _stage != Stage.REWARDS or is_army_open():
		return
	if event.is_action_pressed(ARMY_ACTION):
		get_viewport().set_input_as_handled()
		_open_army()


func _process(delta: float) -> void:
	advance(delta)


## Opens the screen for seat [param seat] of the run in progress, fading in. [param is_resumed]:
## a continued run, which opens still on its rewards once a reward is taken.
func open(seat: int, is_resumed: bool) -> void:
	_seat = seat
	if _link != null:
		_link.close()
	_link = CampaignLink.new(CampaignService.session, seat, CampaignService.submit_command)
	_link.batch_resolved.connect(_on_link_batch_resolved)
	_link.refused.connect(_on_link_refused)
	# After the overlay's own link handlers, so the view redraws last.
	_army = ArmyViewLink.new(_army_view, _link, _primary_button)
	_army.closed.connect(_on_army_closed)
	if _gate != null:
		_gate.close()
	_gate = ScreenGate.new(SceneRouter.Screen.COMBAT_RESULTS, _ready_status)
	_gate.released.connect(_on_gate_released)
	_root.visible = true
	_root.modulate.a = 0.0
	# The backdrop in the root dims the board to BACKDROP_ALPHA as it fades in; the ribbon unfurls.
	_fades = [Motion.fade(_root, 1.0, Motion.Duration.STAGE)]
	Motion.track(self, Motion.unfurl(_ribbon_label.get_parent() as Control))
	_refresh()
	_lost_map_heals.visible = false
	if _model == null:
		_ribbon_label.text = "Victory"
		_show_status("This combat's report couldn't be read; see the log.")
		_primary_button.disabled = true
		return
	if _model.is_lost:
		_show_status(LOST_TEXT)
		_lost_map_heals.show_heals(_model.lost_map_heals)
		_enter(Stage.REWARDS)
		return
	CampaignPlayback.play_before(CampaignService.session, CampaignFact.Kind.LEVELED_UP, _seat)
	_grade_stage.show_grades(_model)
	_recap_stage.show_recap(_model)
	_grade_stage.visible = true
	_recap_stage.visible = true
	if is_resumed and VictoryRewards.has_taken(_rewards):
		_recap_stage.show_reached()
		_enter(Stage.REWARDS)
		return
	_begin_play()


## Plays [param delta] seconds of real time on the report's fills, at [member playback_speed]
## times [member fast_forward_speed] while fast_forward is held. Called each frame; tests call it.
func advance(delta: float) -> void:
	if _stage != Stage.RECAP_FILLING:
		return
	var speed: float = playback_speed
	if Input.is_action_pressed(&"fast_forward"):
		speed *= fast_forward_speed
	if not _recap_stage.step(delta * speed):
		_after_fill()


## Ends the play at once, as a press does: the grades landed, every fill at its end with its
## level chips shown, the rewards in. Nothing outside GRADE and RECAP_FILLING.
func skip() -> void:
	if not is_playing():
		return
	# The landing's own end moves the play on to the fills.
	_end_motion()
	if _stage == Stage.GRADE:
		_after_landing()
	if _stage == Stage.RECAP_FILLING:
		_recap_stage.finish_fill()
		_after_fill()
	_end_motion()


## Whether the play still runs: the grades landing or the bars filling.
func is_playing() -> bool:
	return _stage == Stage.GRADE or _stage == Stage.RECAP_FILLING


## Whether the army view shows over the stage.
func is_army_open() -> bool:
	return _army != null and _army.is_open()


## The stage shown.
func get_stage() -> Stage:
	return _stage


## The model shown, for tests.
func get_model() -> CombatResultsModel:
	return _model


## The Grades panel, for tests.
func get_grade_stage() -> VictoryGradeStage:
	return _grade_stage


## The Battle report panel, for tests.
func get_recap_stage() -> VictoryRecapStage:
	return _recap_stage


## A lost map's heals under its ribbon, hidden on a won map's results; for tests and captures.
func get_lost_map_heals() -> LostMapHeals:
	return _lost_map_heals


## The reward list in the Rewards panel, for tests.
func get_rewards_stage() -> VictoryRewardsStage:
	return _rewards_stage


## The Rewards panel around the list and the button, for tests: clear through the play.
func get_rewards_panel() -> PanelContainer:
	return _rewards_panel


## The primary button (Leave or End run), a [ReadyToggle], for tests: disabled through the play.
func get_primary_button() -> Button:
	return _primary_button


## Who the team waits for at Rewards, hidden until the ready gate feeds it; for tests and
## captures.
func get_ready_status() -> TeamReadyStatus:
	return _ready_status


## The army view, for tests and captures.
func get_army_view() -> ArmyView:
	return _army_view


## Army, the button, for tests: enabled only in REWARDS.
func get_army_button() -> Button:
	return _army_button


## The open picker; null while none is open.
func get_picker() -> RewardPicker:
	return _picker if is_instance_valid(_picker) else null


## The leave dialog, for tests.
func get_confirm_dialog() -> LeaveConfirmDialog:
	return _confirm


## The status line's text, for tests.
func get_status_text() -> String:
	return _status_label.text


## Whether the "Skipped picks are lost." note shows, for tests.
func is_lost_note_shown() -> bool:
	return _lost_note.visible


## The ribbon's text, for tests.
func get_title() -> String:
	return _ribbon_label.text


## The hint bar's context, for tests.
func get_hint_context() -> StringName:
	return _hints.context


## Whether the overlay's motion still plays, for tests.
func is_motion_playing() -> bool:
	return Motion.is_playing(self)


# Reads the run again: the model and its rewards.
func _refresh() -> void:
	_model = CombatResultsModel.build(CampaignService.session, _seat)
	_rewards = VictoryRewards.build(_model)


# The play from its start: the bars back at the XP before the combat, the rewards clear until
# the play ends, the grade rows landing.
func _begin_play() -> void:
	_rewards_panel.modulate.a = 0.0
	_is_rewards_shown = false
	_recap_stage.begin_fill()
	_enter(Stage.GRADE)
	Sound.play(_GOLD_CUE)
	_play_grade_landing()


func _enter(stage: Stage) -> void:
	var was_leaving: bool = _stage == Stage.LEAVING
	_stage = stage
	match stage:
		Stage.GRADE, Stage.RECAP_FILLING:
			_ribbon_label.text = _title()
			_set_primary(_leave_text())
		Stage.REWARDS when _model.is_lost:
			# A lost map's results: the loss and Leave, neither grades nor report.
			CampaignPlayback.play_pending(CampaignService.session)
			_ribbon_label.text = LOST_TITLE
			for panel: Control in [_grade_stage, _recap_stage, _rewards_stage]:
				panel.visible = false
			_lost_note.visible = false
			_set_primary(_leave_text())
		Stage.REWARDS:
			CampaignPlayback.play_pending(CampaignService.session)
			_ribbon_label.text = _title()
			var open: Array[VictoryReward] = VictoryRewards.open_of(_rewards)
			_rewards_stage.show_rewards(open)
			_rewards_stage.visible = true
			# ASSUMPTION: (P24 655) the board's note while picks are open; never after the Boss.
			_lost_note.visible = not open.is_empty() and not _model.is_boss
			_set_primary(_leave_text())
			_link_focus()
		Stage.LEAVING when not was_leaving:
			Motion.fade(_root, 0.0, Motion.Duration.STAGE, Motion.Ease.EXIT)
	if stage >= Stage.REWARDS:
		_show_rewards_panel()
	_primary_button.disabled = _primary_button.disabled or stage < Stage.REWARDS
	_primary_button.focus_mode = (
			Control.FOCUS_ALL if stage == Stage.REWARDS else Control.FOCUS_NONE
	)
	# Clear through the play, so out of reach of a click until the rewards are in.
	_army_button.disabled = stage != Stage.REWARDS
	_update_hints()
	_focus_default.call_deferred()


# The ribbon's words: the Boss's own, else Victory.
func _title() -> String:
	return "Boss defeated" if _model.is_boss else "Victory"


# The primary button's words: the run's end after the Boss, else Leave.
func _leave_text() -> String:
	return "End run" if _model.is_boss else "Leave"


# The primary button reads text; it is the seat's Ready only at Rewards in co-op, and every stage
# starts it not Ready.
func _set_primary(text: String) -> void:
	_primary_button.solo_text = text
	_primary_button.is_coop = _stage == Stage.REWARDS and _link != null and _link.is_coop()
	_primary_button.set_ready(false)
	_primary_button.disabled = false


func _show_status(text: String) -> void:
	_status_label.text = text
	_status_label.visible = not text.is_empty()


# The Rewards panel rises in once, the play over (motion.md: rewards slide in last); at once when
# the screen opens on it.
func _show_rewards_panel() -> void:
	if _is_rewards_shown:
		return
	_is_rewards_shown = true
	if is_zero_approx(_rewards_panel.modulate.a):
		Motion.track(self, Motion.rise(_rewards_panel))
	else:
		_rewards_panel.modulate.a = 1.0


# The grade rows and total land one after another once the ribbon has unfurled, from above, the
# total counting up to the gold collected (motion.md, Battle won); the fills start once they have.
# Under reduced motion they fade in together and the total shows its value.
func _play_grade_landing() -> void:
	var landing: Array[Control] = _grade_stage.get_landing()
	for control: Control in landing:
		control.modulate.a = 0.0
	_grade_stage.show_total(0.0)
	var made: Tween = Motion.tween(self)
	# The rows wait for the ribbon's Stage before they land (P24 517).
	made.tween_interval(0.0 if Motion.reduced else Motion.seconds(Motion.Duration.STAGE))
	made.tween_callback(_land_grades.bind(landing, _grade_stage.get_gold()))
	made.tween_interval(Motion.seconds(
			Motion.REDUCED_DURATION if Motion.reduced else Motion.Duration.REVEAL
	))
	made.tween_callback(_after_landing)
	Motion.track(self, made)


func _land_grades(landing: Array[Control], gold: int) -> void:
	# "Land" reads as coming down from above, by Motion's rise distance (P24 514).
	Motion.track(self, Motion.stagger(landing, Motion.Stagger.ROWS, -Motion.RISE_DISTANCE))
	Motion.track(self, Motion.count(self, _grade_stage.show_total, 0.0, float(gold)))


# The grades have landed: the fills play, or the rewards come in when nothing fills.
func _after_landing() -> void:
	if _stage != Stage.GRADE:
		return
	_enter(Stage.RECAP_FILLING)
	if not _recap_stage.is_filling():
		_after_fill()


# The fills ended: the rewards come in.
func _after_fill() -> void:
	if not is_playing():
		return
	_enter(Stage.REWARDS)


# Ends every tween of the sequence and the open fade, each at its end.
func _end_motion() -> void:
	Motion.skip_sequence(self)
	for fade: Tween in _fades:
		Motion.skip(fade)
	_fades.clear()


# The stage's hints; the army view keeps its own while it shows.
func _update_hints() -> void:
	if is_army_open():
		return
	match _stage:
		Stage.GRADE, Stage.RECAP_FILLING:
			_hints.context = &"PLAY"
		Stage.REWARDS:
			_hints.context = &"BOSS" if _model.is_boss else &"REWARDS"
		Stage.PICKING:
			_hints.context = _picker.get_hint_context() if get_picker() != null else &"PICK"
		Stage.CONFIRM_LEAVE:
			_hints.context = &"CONFIRM"
		Stage.LEAVING:
			_hints.context = &""


# The report's cards, the reward rows and the button as one grid: the report on the left, the
# rewards' column on the right, the button under its rows.
func _link_focus() -> void:
	var rows: Array[RewardRow] = _rewards_stage.get_rows()
	var first_card: Control = null
	if _recap_stage.visible and not _recap_stage.get_rows().is_empty():
		first_card = _recap_stage.get_rows()[0]
	var right_side: Control = _primary_button if rows.is_empty() else rows[0]
	_recap_stage.link_focus(right_side if first_card != null else null)
	_rewards_stage.link_focus(_primary_button, first_card)
	var self_path: NodePath = _primary_button.get_path_to(_primary_button)
	_primary_button.focus_neighbor_left = (
			_primary_button.get_path_to(first_card) if first_card != null else self_path
	)


# The report's most height: the screen's, less the Layout's margins and what the Column holds
# besides the panels (the ribbon, the lost heals, the gaps). The report's list changes none of
# them, so it can't widen its own room, as it could from the panels' row's height.
func _fit_report_room() -> void:
	var around: float = (
			_layout.get_combined_minimum_size().y - _panels.get_combined_minimum_size().y
	)
	_recap_stage.max_height = _root.size.y - around


# Focus where the player acts next once the play is over: the first reward row, else the button.
# The picker, the dialog and the army view focus their own; the play focuses nothing.
func _focus_default() -> void:
	if not is_inside_tree() or _stage != Stage.REWARDS or is_army_open():
		return
	if not _rewards_stage.focus_first() and not _primary_button.disabled:
		_primary_button.grab_focus()


# Plays the next LEVELED_UP fact of unit_id, and any still to play before it; nothing when the
# run's log no longer holds it (a resumed run).
func _play_level_up(unit_id: String) -> void:
	var session: CampaignSession = CampaignService.session
	if _model == null or session == null:
		return
	CampaignPlayback.play_through(session, CampaignPlayback.next_pending(
			session, CampaignFact.Kind.LEVELED_UP, _seat, unit_id
	))


# Sends the next skip, once the one before resolved; after the last, the seat is Ready.
func _send_next_leave_command(_resolved: CampaignBatch = null) -> void:
	if _stage == Stage.LEAVING:
		return
	if _leave_commands.is_empty():
		_ready_after_skips()
		return
	var command: CampaignCommand = _leave_commands.pop_front()
	_link.send(command, _send_next_leave_command)


# Refuses while an open reward must be settled by hand, through the refusal path a rejected command
# takes; asks first while other rewards are open (in co-op: skip them and ready), else readies.
func _request_leave() -> void:
	var open: Array[VictoryReward] = VictoryRewards.open_of(_rewards)
	for reward: VictoryReward in open:
		var problem: String = reward.leave_problem()
		if not problem.is_empty():
			_on_link_refused(problem)
			return
	if open.is_empty():
		_leave()
		return
	var titles: PackedStringArray = []
	for reward: VictoryReward in open:
		titles.append(reward.title)
	_enter(Stage.CONFIRM_LEAVE)
	if _gate.is_gated():
		_confirm.open_for_ready(titles)
	else:
		_confirm.open(titles)


# Gives up each open reward, then readies the seat; nothing is skipped after the Boss, whose run
# ends. Rewards are given up only here, after the press was confirmed.
func _leave() -> void:
	_leave_commands.clear()
	if not _model.is_boss:
		for reward: VictoryReward in VictoryRewards.open_of(_rewards):
			var skip_command: CampaignCommand = reward.skip_command(_seat)
			if skip_command != null:
				_leave_commands.append(skip_command)
	_send_next_leave_command()


# Every skip resolved: the seat's Ready goes to the gate. In a session the seat waits on Rewards,
# rebuilt with what is left, Ready kept; solo goes on at once from where it is.
func _ready_after_skips() -> void:
	if _gate.is_gated():
		if _stage == Stage.CONFIRM_LEAVE:
			_refresh()
			_enter(Stage.REWARDS)
		_primary_button.set_ready(true)
	_gate.set_ready(true)


# Every seat is through (solo: the press): the host's or solo's Leave, whose batch moves the run
# on (_on_link_batch_resolved); after the Boss, the run's end.
func _on_gate_released() -> void:
	if _stage == Stage.LEAVING:
		return
	if _model.is_boss:
		_end_run()
		return
	_link.send(LeaveNodeCommand.new(_seat))


# Ends the run as won and takes everyone to Results: the host's end reaches every client
# (SaveService), then its route does.
func _end_run() -> void:
	var err: Error = CampaignService.end_won_run()
	if CampaignService.session != null:
		_show_status("Couldn't end the run (%s)." % [error_string(err)])
		_enter(Stage.REWARDS)
		_gate.hand_off_refused()
		return
	_enter(Stage.LEAVING)
	SceneRouter.goto_screen_for_everyone(SceneRouter.Screen.RESULTS)


# A batch the sequence follows ([method CampaignLink.moves_with]; a picker's own sends are its
# picker's): once the run has left these results, the sequence leaves too; at Rewards its facts
# play. A level-up still to pop waits for its chip.
func _on_link_batch_resolved(batch: CampaignBatch, is_answer: bool) -> void:
	if _stage == Stage.LEAVING or not _link.moves_with(batch, is_answer):
		return
	if RunScreen.of(CampaignService.session) != SceneRouter.Screen.COMBAT_RESULTS:
		_leave_commands.clear()
		_close_picker()
		CampaignPlayback.play_pending(CampaignService.session)
		_enter(Stage.LEAVING)
		if _gate.routes_here():
			RunScreen.go()
		return
	if _stage >= Stage.REWARDS:
		CampaignPlayback.play_pending(CampaignService.session)


# A refusal of a skip or the Leave stops the rest and shows the rewards again, not Ready; a
# refused Leave after the gate let the team through opens it again (host). A picker's refusal
# shows on the picker.
func _on_link_refused(reason: String) -> void:
	if _stage == Stage.PICKING or _stage == Stage.LEAVING:
		return
	_leave_commands.clear()
	_show_status("Can't do that: %s." % [reason])
	_refresh()
	_enter(Stage.REWARDS)
	if not _gate.hand_off_refused() and _gate.is_ready():
		_gate.set_ready(false)


# Takes the open picker out through its exit, freed when the exit ends.
func _close_picker() -> void:
	var leaving: RewardPicker = get_picker()
	_picker = null
	if leaving == null or leaving.is_closing():
		return
	leaving.play_exit().finished.connect(leaving.queue_free)


# A press during the play ends it (the button is out of reach then, so only a test's emit or a
# stray signal gets here); a press that took Ready back at Rewards does nothing.
func _on_primary_button_pressed() -> void:
	if _primary_button.is_taking_back():
		return
	if is_playing():
		skip()
	elif _stage == Stage.REWARDS:
		_request_leave()


# A co-op press that takes Ready back at Rewards tells the gate; the press into Ready comes as
# pressed (_on_primary_button_pressed).
func _on_primary_button_ready_changed(is_ready: bool) -> void:
	if is_ready or _stage != Stage.REWARDS:
		return
	_leave_commands.clear()
	_gate.set_ready(false)


# A bar reached a level: its card's chip pops (motion.md: the level-up chip pops) and the unit's
# level-up fact plays, its voice through the listener.
func _on_recap_stage_level_reached(row: UnitRecapRow, _level: int) -> void:
	if row.get_line() != null:
		_play_level_up(row.get_line().unit_id)
	Motion.track(self, Motion.pop(row.get_level_chip()))


func _on_rewards_stage_reward_chosen(reward: VictoryReward) -> void:
	if _stage != Stage.REWARDS:
		return
	var scene: PackedScene = load(reward.picker_path) as PackedScene
	var picker: RewardPicker = scene.instantiate() as RewardPicker if scene != null else null
	if picker == null:
		push_error("VictoryOverlay: no picker for reward %s - %s" % [
			reward.title, reward.picker_path,
		])
		return
	_close_picker()
	_picker = picker
	_picker_holder.add_child(picker)
	picker.resolved.connect(_on_picker_resolved)
	picker.cancelled.connect(_on_picker_cancelled)
	picker.hint_context_changed.connect(_update_hints)
	_show_status("")
	_enter(Stage.PICKING)
	picker.open(reward, _seat)
	picker.play_enter()


func _on_picker_resolved(note: String) -> void:
	_close_picker()
	_refresh()
	_show_status(note)
	_enter(Stage.REWARDS)


func _on_picker_cancelled() -> void:
	_close_picker()
	_enter(Stage.REWARDS)


func _on_confirm_confirmed() -> void:
	_leave()


func _on_confirm_cancelled() -> void:
	_enter(Stage.REWARDS)


# The army view over the stage, to view and scrap, in REWARDS only; the overlay drops under the
# unit detail's layer while it shows (ARMY_LAYER).
func _open_army() -> void:
	if _stage != Stage.REWARDS or _army == null or is_army_open():
		return
	_army.open()
	if is_army_open():
		_layer_before = layer
		layer = ARMY_LAYER


# The overlay's layer and the stage's hints again; focus back where it was (the link's), else on
# the stage's default.
func _on_army_closed() -> void:
	layer = _layer_before
	_update_hints()
	if get_viewport().gui_get_focus_owner() == null:
		_focus_default()
