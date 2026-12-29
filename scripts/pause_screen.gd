extends RefCounted
const Guide=preload("res://scripts/field_guide.gd")
const UI=preload("res://scripts/game_ui.gd")

static func build(game, cave_swarm: bool = false, settings_only: bool = false, restart: Callable = Callable()):
	var page:Control=game.panel
	Guide.page(page)
	Guide.label(page,ExpeditionText.text("设置") if settings_only else game.db.ui("PAUSED","休整"),Rect2(80,112,580,86),58)
	Guide.label(page,ExpeditionText.text("ESC   /   返回基地") if settings_only else game.db.ui("ESC   /   RESUME","ESC   /   继续战斗"),Rect2(1004,137,350,30),16,Guide.MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	Guide.rule(page,Rect2(790,302,1,446))
	if cave_swarm:
		language_control(game)
	var actions=[
		[game.db.ui("RESUME","继续战斗"),game.show_game,true],
		[game.db.ui("REDEPLOY","重新出击"),restart if restart.is_valid() else (game.show_missions if cave_swarm else game.begin_run),false],
		[game.db.ui("RETURN TO BASE","返回基地"),game.show_menu,false]]
	if settings_only: actions = [[ExpeditionText.text("返回基地"),game.show_menu,true]]
	for i in actions.size():
		var row=actions[i]
		Guide.button(page,row[0],Rect2(80,324+i*112,628,88),row[1],row[2],30)
	if cave_swarm:
		if not settings_only: Guide.button(page,ExpeditionText.text("调整身体 [E]"),Rect2(80,694,628,48),game.show_build,false,17)
	else:
		var logs=Guide.button(page,game.db.ui("PERFORMANCE LOGS","性能日志"),Rect2(80,694,628,48),func():game.runtime_log.open_directory(),false,17)
		logs.tooltip_text=game.db.ui("Recorded automatically. F3 marks a slowdown; F4 opens the folder.","本局自动记录。F3 标记卡顿，F4 打开日志目录。")
	Guide.label(page,game.db.ui("AUDIO","声音"),Rect2(848,290,490,38),18,Guide.MUTED)
	for i in 3:
		var key=["volume","music","sfx"][i]
		var title=[game.db.ui("MASTER VOLUME","总音量"),game.db.ui("MUSIC","音乐"),game.db.ui("EFFECTS","音效")][i]
		audio_control(game,key,title,Vector2(850,356+i*140))
	var fps=Guide.button(page,game.fps_display_title(bool(game.save.state.settings.get("show_fps",false))),Rect2(850,748,478,42),func():pass,false,17)
	fps.name="FPSDisplayToggle";fps.toggle_mode=true;fps.set_pressed_no_signal(bool(game.save.state.settings.get("show_fps",false)))
	fps.pressed.connect(func():
		if not game.set_fps_display(fps.button_pressed):
			fps.set_pressed_no_signal(bool(game.save.state.settings.get("show_fps",false)))
			fps.text=game.db.ui("SAVE FAILED · RETRY","保存失败 · 重试")
		else:fps.text=game.fps_display_title(fps.button_pressed))

static func language_control(game):
	var page: Control = game.panel
	Guide.label(page, game.db.ui("Language", "语言"), Rect2(850, 162, 478, 32), 20, Guide.MUTED)
	var choices := [[ExpeditionText.ENGLISH, "English", "LanguageEnglish"],
		[ExpeditionText.CHINESE, game.db.ui("Simplified Chinese", "简体中文"), "LanguageChinese"]]
	for index in choices.size():
		var choice: Array = choices[index]
		var selected: bool = choice[0] == TranslationServer.get_locale()
		var button := Guide.button(page, choice[1], Rect2(850 + index * 213, 206, 198 if index == 0 else 265, 52),
			_select_language.bind(game, choice[0]), selected, 23)
		button.name = choice[2]
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.toggle_mode = true
		button.set_pressed_no_signal(selected)
	var status := Guide.label(page, "", Rect2(850, 260, 478, 28), 16, Guide.ACCENT)
	status.name = "LanguageStatus"

static func _select_language(game, locale: String):
	if not game.change_language(locale):
		game.panel.get_node("LanguageStatus").text = game.db.ui("Could not save the language. Try again.", "语言设置未能保存，请重试。")
	for id in ["LanguageEnglish", "LanguageChinese"]:
		game.panel.get_node(id).set_pressed_no_signal((id == "LanguageEnglish") == (TranslationServer.get_locale() == ExpeditionText.ENGLISH))

static func audio_control(game,key:String,title:String,at:Vector2):
	var page:Control=game.panel
	UI.icon(page,{"volume":"volume","music":"music","sfx":"sound"}[key],at+Vector2(0,2),26)
	Guide.label(page,title,Rect2(at+Vector2(42,0),Vector2(300,32)),21)
	var number=Guide.label(page,"%d%%"%roundi(float(game.save.state.settings[key])*100),Rect2(at+Vector2(374,0),Vector2(104,32)),21,Guide.MUTED)
	number.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var slider=HSlider.new();slider.name="Audio_"+key
	slider.position=at+Vector2(0,46);slider.size=Vector2(478,30)
	slider.min_value=0;slider.max_value=1;slider.step=.01;slider.value=game.save.state.settings[key]
	slider.focus_mode=Control.FOCUS_ALL;slider.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var track=StyleBoxFlat.new();track.bg_color=Guide.FAINT;track.content_margin_top=2;track.content_margin_bottom=2
	var fill=track.duplicate();fill.bg_color=Guide.PAPER
	slider.add_theme_stylebox_override("slider",track)
	slider.add_theme_stylebox_override("grabber_area",fill);slider.add_theme_stylebox_override("grabber_area_highlight",fill)
	slider.add_theme_stylebox_override("focus",Guide.focus_skin())
	slider.value_changed.connect(func(value):
		game.save.state.settings[key]=value;number.text="%d%%"%roundi(value*100)
		game.audio_system.refresh();game.save.save())
	page.add_child(slider)
