extends Control

const Guide = preload("res://scripts/field_guide.gd")
const UI = preload("res://scripts/game_ui.gd")
const Balance = preload("res://scripts/rogue/rogue_balance.gd")
const Boss = preload("res://scripts/rogue/rogue_boss.gd")
const Ironjaw = preload("res://scripts/rogue/rogue_ironjaw.gd")
const Gear = preload("res://scripts/rogue/rogue_gear_art.gd")
const MissionArt = preload("res://scripts/mission_art.gd")
const CHAPTER_ART = [0, 4, 2, 1]

var game
var stage = 0
var intensity = 0
var stages: Array[Button] = []
var intensities: Array[Button] = []
var records: Array[Control] = []
var deploy_button: Button
var first_chapter_action: Button
var scene_art: MissionArt
var chapter_number: Label
var chapter_title: Label
var chapter_hint: Label
var refit_button: Button

func setup(owner_game, preferred_stage: int = -1, preferred_intensity: int = -1):
	game = owner_game
	size = Vector2(1440, 900)
	mouse_filter = MOUSE_FILTER_IGNORE
	Guide.page(self)
	Guide.label(self, ExpeditionText.text("出击"), Rect2(80, 74, 440, 76), 52).name = "DeploymentTitle"
	Guide.rule(self, Rect2(80, 160, 1280, 1))
	var checkpoint: Dictionary = game.base_progress.stage_checkpoint
	var saved_stage = checkpoint.get("stage", -1)
	var can_resume: bool = game.run == null and saved_stage is int and saved_stage in range(0, Boss.TITLES.size())
	if game.run != null and game.run.uses_gold():
		stage = game.run.stage
		intensity = game.run.campaign_intensity
	elif can_resume:
		stage = saved_stage
		var saved_intensity = checkpoint.get("intensity", 0)
		if saved_intensity is int and saved_intensity in range(Balance.CAMPAIGN_INTENSITIES.size()): intensity = saved_intensity
	if preferred_stage >= 0: stage = preferred_stage
	if preferred_intensity >= 0: intensity = preferred_intensity

	scene_art = _artwork(self, stage, Rect2(80, 199, 680, 340))
	scene_art.name = "MissionScene"
	Guide.label(self, ExpeditionText.text("四关路线"), Rect2(80, 554, 280, 30), 18, Guide.MUTED)
	for index in Boss.TITLES.size(): _stage_card(index)
	first_chapter_action = Guide.button(self, "", Rect2(80, 701, 286, 39), _first_chapter_alternative, false, 19)
	first_chapter_action.name = "FirstChapterAction"
	Guide.rule(self, Rect2(788, 199, 1, 497), Color(Guide.PAPER, .16))
	chapter_number = Guide.label(self, "", Rect2(821, 207, 506, 35), 20, Guide.MUTED)
	chapter_title = Guide.label(self, "", Rect2(820, 245, 540, 73), 43)
	chapter_hint = Guide.label(self, "", Rect2(821, 610, 539, 76), 19, Guide.MUTED)
	chapter_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Guide.rule(self, Rect2(821, 332, 539, 1))
	Guide.label(self, ExpeditionText.text("强度"), Rect2(821, 356, 189, 29), 18, Guide.MUTED)
	Guide.label(self, ExpeditionText.text("最高评分"), Rect2(821, 504, 239, 27), 18, Guide.MUTED)
	Guide.rule(self, Rect2(821, 539, 539, 1), Color(Guide.PAPER, .16))
	for index in Balance.CAMPAIGN_INTENSITIES.size(): _intensity_card(index)
	Guide.rule(self, Rect2(80, 744, 1280, 1))
	Guide.button(self, ExpeditionText.text("← 返回基地"), Rect2(80, 773, 258, 59), game.show_menu, false, 22)
	refit_button = Guide.button(self, ExpeditionText.text("整备配装"), Rect2(384, 773, 198, 59), _refit, false, 22)
	refit_button.name = "RefitSelectedStage"
	refit_button.visible = not game.base_progress.current_loadout().is_empty()
	deploy_button = Guide.button(self, ExpeditionText.text("出击 →"), Rect2(1064, 773, 296, 59), _deploy, true, 25)
	deploy_button.name = "LaunchStage"
	if can_resume:
		var resume = Guide.button(self, ExpeditionText.text("继续第 %d 关") % (saved_stage + 1), Rect2(754, 773, 295, 59),
			game.resume_expedition, false, 23)
		resume.name = "ContinueExpedition"
		resume.tooltip_text = ExpeditionText.text("载入原关卡、强度和入关配装")
	_refresh()
	UI.focus_if_live.call_deferred(weakref(stages[stage]))

func _stage_card(index: int):
	var button = Guide.button(self, "", Rect2(80 + index * 172, 588, 164, 108), _choose_stage.bind(index))
	button.name = "ChooseStage_%d" % index
	button.accessibility_name = ExpeditionText.text("第 %d 关 %s") % [index + 1, _chapter_name(index)]
	button.tooltip_text = _chapter_name(index)
	button.clip_contents = true
	var icon = _artwork(button, index, Rect2(32, 8, 100, 64), true)
	icon.name = "ChapterIcon"
	var caption = Guide.label(button, ExpeditionText.text("第 %d 关") % (index + 1), Rect2(8, 74, 148, 29), 20)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stages.append(button)

func _intensity_card(index: int):
	var x = 821 + index * 184
	var button = Guide.button(self, Balance.campaign_intensity_title(index), Rect2(x, 392, 171, 69), _choose_intensity.bind(index), false, 23)
	button.name = "ChooseIntensity_%d" % index
	button.accessibility_name = button.text
	intensities.append(button)
	var record = Control.new()
	record.name = "IntensityRecord_%d" % index
	record.mouse_filter = MOUSE_FILTER_IGNORE
	record.position = Vector2(x, 551)
	record.size = Vector2(171, 57)
	add_child(record)
	var grade = Guide.label(record, "", Rect2(18, 7, 38, 36), 24, Gear.BRASS)
	grade.name = "BestGrade"
	grade.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var score = Guide.label(record, "", Rect2(60, 10, 91, 32), 20, Guide.MUTED)
	score.name = "BestScore"
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	records.append(record)

func _create_chapter_art() -> MissionArt:
	return MissionArt.new()

func _artwork(parent: Control, index: int, rect: Rect2, compact: bool = false) -> MissionArt:
	var art := _create_chapter_art()
	art.compact = compact
	art.mission_index = CHAPTER_ART[index]
	art.position = rect.position
	art.size = rect.size
	parent.add_child(art)
	return art

func _choose_stage(index: int):
	stage = index
	_refresh()

func _choose_intensity(index: int):
	intensity = index
	_refresh()

func _refresh():
	scene_art.mission_index = CHAPTER_ART[stage]
	chapter_number.text = ExpeditionText.text("第 %d 关") % (stage + 1)
	chapter_title.text = _chapter_name(stage)
	chapter_hint.text = ExpeditionText.text("敌人属性随入场武器而定 · 入口可拾克制武器") if stage == Ironjaw.GROVE_STAGE else ""
	if stage == Ironjaw.TYRANT_STAGE:
		chapter_hint.text = ExpeditionText.text("水壳转土壳 · 带着全身武器迎战暴君")
	for index in stages.size():
		var button = stages[index]
		_button_skin(button, index == stage)
		button.get_node("ChapterIcon").selected = index == stage
	for index in intensities.size():
		var button = intensities[index]
		_button_skin(button, index == intensity)
		var points: int = game.base_progress.best_stage_score(stage, index)
		var record = records[index]
		record.get_node("BestGrade").text = Balance.campaign_grade(points) if points > 0 else ""
		var score: Label = record.get_node("BestScore")
		score.text = ExpeditionText.text("%d 分") % points if points > 0 else "—"
		score.position.x = 60.0 if points > 0 else 40.0
	first_chapter_action.visible = stage == 0
	var replay_hint := ExpeditionText.text("敌人和战利品刷新。可随时返回基地带走装备，主线进度保留。")
	var campaign_hint := ExpeditionText.text("携带当前配装从第一关重新开始主线")
	first_chapter_action.text = ExpeditionText.text("重打第 1 关") if _new_campaign() else ExpeditionText.text("从第一关重启主线")
	first_chapter_action.tooltip_text = replay_hint if _new_campaign() else campaign_hint
	first_chapter_action.accessibility_name = first_chapter_action.text
	deploy_button.disabled = stage > game.base_progress.furthest_stage
	if stage == 0 and _new_campaign():
		deploy_button.text = ExpeditionText.text("从第一关出发 →")
		deploy_button.tooltip_text = campaign_hint
	elif deploy_button.disabled:
		deploy_button.text = ExpeditionText.text("主线抵达后开放")
		deploy_button.tooltip_text = deploy_button.text
	else:
		deploy_button.text = ExpeditionText.text("重打第 %d 关 →") % (stage + 1)
		deploy_button.tooltip_text = replay_hint
	deploy_button.accessibility_name = deploy_button.text

func _deploy():
	if stage == 0 and _new_campaign(): game.begin_run(0, intensity)
	else: game.begin_replay(stage, intensity)

func _new_campaign() -> bool:
	return game.base_progress.stage_checkpoint.is_empty() and game.base_progress.furthest_stage == 0

func _first_chapter_alternative():
	if _new_campaign(): game.begin_replay(0, intensity)
	else: game.begin_run(0, intensity)

func _refit():
	game.show_current_loadout(stage)

func _chapter_name(index: int) -> String:
	if index == Ironjaw.TYRANT_STAGE: return ExpeditionText.text(Ironjaw.TYRANT_NAME)
	if index == Ironjaw.GROVE_STAGE: return ExpeditionText.text(Ironjaw.GROVE_NAME)
	return ExpeditionText.text(Ironjaw.HATCHERY_NAME) if index == Ironjaw.HATCHERY_STAGE else ExpeditionText.text(Boss.TITLES[index])

func _button_skin(button: Button, selected: bool):
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, Guide.skin(selected or state != "normal", selected))
