extends RefCounted
const Guide = preload("res://scripts/field_guide.gd")
const Specimen = preload("res://scripts/field_specimen.gd")
const BROOD_EMBLEM = preload("res://assets/ui_field/brood_emblem.png")

static func build(game, cave_swarm: bool = false):
	var page: Control = game.panel
	var open_mine: bool = cave_swarm and game.has_method("start_open_mine")
	Guide.page(page)
	var specimen = Specimen.new()
	specimen.name = "HomeSpecimen"; specimen.character_id = str(game.save.state.selected_character); specimen.annotations = false
	specimen.position = Vector2(530, 73); specimen.size = Vector2(800, 704)
	page.add_child(specimen)
	Guide.UI.Motion.tag(specimen, 1.0, Vector2(18, 0), .8)
	var emblem = TextureRect.new()
	emblem.name = "BroodEmblem"
	emblem.texture = BROOD_EMBLEM
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem.position = Vector2(187, 73 if open_mine else 106)
	emblem.size = Vector2(184, 184)
	page.add_child(emblem)
	Guide.UI.Motion.tag(emblem, 0, Vector2(0, 22), .58)
	var title_size = 66 if game.db.language.begins_with("Chinese") else 46
	var title = Guide.label(page, ExpeditionText.text("铁颚洞穴") if cave_swarm else game.db.text("Game_Title"), Rect2(80, 255 if open_mine else 296, 398, 106), title_size)
	title.name = "GameTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Guide.UI.Motion.tag(title, 0, Vector2(0, 22), .58)
	var checkpoint: Dictionary = game.base_progress.stage_checkpoint if cave_swarm else {}
	var can_resume := not checkpoint.is_empty()
	if open_mine:
		var playtest: bool = game.save_slots.mine_v5_playtest
		var intro_text := "E 配装 · 空格冲刺破岩" if playtest else "挖开岩壁，寻找能接到身上的武器。"
		if game.save_slots.mine_v5_m2: intro_text = "R 声呐 · E 配装 · 空格冲刺破岩"
		if game.save_slots.mine_v5_m3: intro_text = "R 声呐 · E 配装 · 空格冲刺"
		if game.save_slots.mine_v11_p1: intro_text = "V11 P1 · R 声呐 · E 装备 · K 天赋"
		if game.save_slots.mine_v11_p2: intro_text = "V11 P2 · 第一幕 · 1-1 至 1-2"
		if game.save_slots.mine_v11_p4: intro_text = "V11 P4 · 第二幕 · 毒窟与熔裂层"
		var intro = Guide.label(page, ExpeditionText.text(intro_text), Rect2(72,350,414,46), 19, Guide.PAPER)
		intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var saved: bool = game.save_slots.mine_store(game.save_slots.active_slot).has_progress()
		var mine_text := "继续矿区探索" if saved else "进入开放矿区"
		if playtest: mine_text = "继续 V5 矿区试玩" if saved else "开始 V5 矿区试玩"
		if game.save_slots.mine_v5_m2: mine_text = "继续 V5 M2 试玩" if saved else "开始 V5 M2 试玩"
		if game.save_slots.mine_v5_m3: mine_text = "继续探索" if saved else "开始探索"
		if game.save_slots.mine_v11_p1: mine_text = "继续 P1 试玩" if saved else "开始 P1 试玩"
		if game.save_slots.mine_v11_p2: mine_text = "继续 P2 试玩" if saved else "开始 P2 试玩"
		if game.save_slots.mine_v11_p3: mine_text = "继续 P3 试玩" if saved else "开始 P3 试玩"
		if game.save_slots.mine_v11_p4: mine_text = "继续 P4 试玩" if saved else "开始 P4 试玩"
		var mine = Guide.button(page, ExpeditionText.text(mine_text), Rect2(80,401,398,74), game.start_open_mine, true, 30)
		mine.name = "OpenMine"
		Guide.UI.Motion.tag(mine, 2.0)
		if game.save_slots.mine_v11:
			Guide.button(page, ExpeditionText.text("试玩存档  ·  %d 号") % game.save_slots.active_slot,
				Rect2(80,506,398,53), game.show_save_slots, false, 22).name = "ManageSaves"
			Guide.button(page, game.db.ui("SETTINGS", "设置"), Rect2(80,586,188,46), game.show_options, false, 18)
			Guide.button(page, game.db.ui("QUIT", "退出"), Rect2(290,586,188,46), game.safe_shutdown, false, 18)
			return
		Guide.label(page, ExpeditionText.text("经典战役" if game.save_slots.mine_v5_m3 else "四关战役"), Rect2(81,482,216,31), 17, Guide.MUTED)
		Guide.rule(page, Rect2(304,499,173,1))
	var action: Callable = game.resume_expedition if can_resume else game.show_missions
	var deploy_rect := Rect2(80, 515, 188 if can_resume else 398, 53) if open_mine else Rect2(80, 426, 398, 74)
	var deploy = Guide.button(page, ExpeditionText.text("继续第 %d 关") % (int(checkpoint.stage) + 1) if can_resume else ExpeditionText.text("出击"), deploy_rect, action, not open_mine, 23 if open_mine else 32)
	deploy.name = "DeployButton"
	Guide.UI.Motion.tag(deploy, 2.0)
	if can_resume:
		Guide.button(page, ExpeditionText.text("选关 / 重打"), Rect2(280, 515, 198, 53) if open_mine else Rect2(80, 515, 398, 58), game.show_missions, false, 22 if open_mine else 25).name = "ChapterSelect"
	elif cave_swarm and not open_mine:
		var hint = Guide.label(page, ExpeditionText.text("四关远征 · 身体和武器随你进入下一关"), Rect2(65, 513, 428, 52), 20, Guide.MUTED)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	elif not cave_swarm:
		Guide.button(page, game.db.ui("INSECT NEST", "虫巢"), Rect2(80, 515, 398, 58), game.show_characters, false, 25)
	if not cave_swarm: Guide.button(page, game.db.ui("RESEARCH", "进化"), Rect2(80, 582, 188, 55), game.show_lab, false, 22)
	if cave_swarm:
		Guide.button(page, game.db.ui("SETTINGS", "设置"), Rect2(80, 763, 188, 42), game.show_options, false, 17)
		Guide.button(page, game.db.ui("QUIT", "退出"), Rect2(290, 763, 188, 42), game.safe_shutdown, false, 17)
	else:
		Guide.button(page, game.db.ui("SETTINGS", "设置"), Rect2(290, 582, 188, 55), game.show_options, false, 22)
		Guide.button(page, game.db.ui("FIELD LOG", "记录"), Rect2(80, 654, 188, 40), game.show_changelog, false, 16)
		Guide.button(page, game.db.ui("QUIT", "退出"), Rect2(290, 654, 188, 40), game.safe_shutdown, false, 16)
	Guide.rule(page, Rect2(72, 818, 1296, 1))
	if cave_swarm: return
	# Requested development actions remain directly reachable but secondary.
	game.debug_unlock_button = Guide.button(page, game.db.ui("DEBUG · UNLOCK ALL", "DEBUG · 一键全开"), Rect2(80, 716, 398, 34), game.debug_unlock_all_content, false, 15)
	game.debug_unlock_button.name = "DebugUnlockAll"
	game.debug_unlock_button.tooltip_text = game.db.ui("Unlock all characters, skills and evolutions, then save.", "解锁全部角色、技能和进化内容，并保存。")
	game.debug_reset_skills_button = Guide.button(page, game.db.ui("DEBUG · RESET SKILLS", "DEBUG · 恢复初始技能"), Rect2(80, 758, 398, 34), game.debug_reset_skill_progress, false, 15)
	game.debug_reset_skills_button.name = "DebugResetSkills"
	game.debug_reset_skills_button.tooltip_text = game.db.ui("Restore initial skills and filters; top up to 10,000 evolution points. Keep characters, missions and records.", "恢复初始技能和筛选，进化点补到至少 10,000；保留角色、关卡和成绩。")
	for button in [game.debug_unlock_button, game.debug_reset_skills_button]:
		button.add_theme_color_override("font_color", Guide.MUTED)
	game.home_points_label = Guide.currency(page, game.save.state.meta, Rect2(82, 837, 214, 36), 24)
