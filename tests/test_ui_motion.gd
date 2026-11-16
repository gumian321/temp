extends "res://tests/test_ui_small_windows.gd"
## Real scenes: interrupted navigation, exact tallies, native input and settled layout.
const Motion = preload("res://scripts/ui_motion.gd")
const OUT = "res://artifacts/ui-motion-20261030/"

func wait_seconds(value: float):
	await create_timer(value).timeout
	await settle()

func shot(tag: String):
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + tag + ".png")

func verify_finished(page: Control, tag: String):
	var motion = page.get_meta(&"ui_screen_motion", null)
	check(is_instance_valid(motion) and page.get_meta(&"ui_motion_target_count", 0) > 0, "Live screen reveal: " + tag)
	if not is_instance_valid(motion): return
	var finished = true
	for item in motion.targets:
		var node = item.control
		if not is_instance_valid(node): continue
		for key in [&"ui_reveal_state", &"ui_surface_reveal"]:
			var state: Dictionary = node.get_meta(key, {})
			if state.is_empty(): continue
			finished = finished and not state.tween.is_running()
			finished = finished and is_equal_approx(float(node.get_indexed(NodePath(state.property))), float(state.alpha))
	check(finished, "Reveals finish at their original opacity: " + tag)
	var buttons: Array = []; var labels: Array = []
	collect(page, buttons, labels)
	check(buttons.all(func(button): return button.has_meta(&"ui_interaction") and button.get_meta(&"ui_interaction").mouse_filter == Control.MOUSE_FILTER_IGNORE), "Pointer-safe interaction feedback: " + tag)

func pointer(point: Vector2, down = null):
	var event: InputEvent
	if down == null: event = InputEventMouseMotion.new()
	else:
		event = InputEventMouseButton.new(); event.button_index = MOUSE_BUTTON_LEFT; event.pressed = down
	event.position = point; event.global_position = point
	Input.parse_input_event(event)
	await settle()

func execute():
	DirAccess.make_dir_recursive_absolute(OUT)
	root.content_scale_size = Vector2i.ZERO; root.size = Vector2i(1440, 900)
	game = load("res://main.tscn").instantiate(); root.add_child(game); await settle()
	game.set_process(false); game.test_mode = true; game.save.fresh(); game.save.state.meta = 1234567
	game.save.state.settings.skip_boss = true; game.save.state.settings.show_fps = false
	game.start_run(); game.set_process(false); game.performance_overlay.visible = false
	var pages = ["home", "characters", "missions", "research", "codex", "options", "controls", "changelog", "game", "build", "pause", "rewards", "research-detail", "deployment", "manual", "result"]
	for id in pages:
		await show_case(id)
		await wait_seconds(1.3 if id == "result" else .85)
		verify_finished(game.panel, id)
		await audit("motion-" + id, game.panel)
		if id in ["home", "pause", "rewards", "result"]: await shot(id)
		if id == "research-detail": verify_finished(game.panel.get_child(0).detail, "evolution detail")
	# See actual in-between frames, then the exact score after the count ends.
	game.run.result = {"grade": "SSS+", "score": 250000, "meta": 250, "time": 754, "kills": 123, "breakdown": {1: 180000, 3: 20000, 4: 10000, 6: 5000, 9: 25000, 10: 10000}}
	game.run.won = true
	var saved = game.save.state.duplicate(true)
	game.show_result(); await settle(); await wait_seconds(.12); await shot("result-enter")
	var report = game.panel.get_node("ResultScreen")
	check(report.get_node("Score").text == "250000" and report.get_node("MetaReward").text == "+250", "Semantic score and reward remain exact during animation")
	await wait_seconds(.4); await shot("result-counting")
	var display = report.get_node_or_null("Score/AnimatedValue")
	check(display != null and int(display.text) > 0 and int(display.text) < 250000, "Visible score progresses before it reaches the exact total")
	await wait_seconds(.85); await shot("result-finished")
	check(report.get_node("Score").visible_characters == -1 and report.get_node("Score").get_node_or_null("AnimatedValue") == null, "Animated overlay retires after the exact final score")
	check(is_equal_approx(report.get_node("RankSeal").progress, 1), "Engraved rating reveal finishes")
	check(game.save.state == saved, "Tally presentation never changes awarded currency or save data")
	# Interrupted mission changes must preserve the escort-specific layout.
	game.show_missions(); await settle()
	for i in [3, 1, 5, 0, 3]: game.mission_ui.select_mission(i); await process_frame
	await wait_seconds(.75)
	check(game.mission_ui.risk_summary.visible and not game.mission_ui.risk_summary.get_global_rect().intersects(game.mission_ui.reward_summary.get_global_rect()), "Fast operation changes keep the escort layout")
	await shot("mission-escort")
	# Actual hover/press/focus: the decoration never moves the button hit box.
	game.show_menu(); await wait_seconds(.9)
	var probe = Motion.tag(Button.new(), 0, Vector2.ZERO)
	probe.name = "MotionInputProbe"; probe.text = "INPUT"; probe.position = Vector2(520, 828); probe.size = Vector2(220, 48)
	var activations = [0]
	probe.pressed.connect(func(): activations[0] += 1)
	game.panel.add_child(probe); await settle()
	var effect = probe.get_meta(&"ui_interaction")
	var before = probe.get_global_rect()
	var point = root.get_final_transform() * before.get_center()
	await pointer(point); await wait_seconds(.25)
	check(effect.hover > .99 and probe.get_global_rect() == before, "Mouse hover draws in place without shifting the hit box")
	await pointer(point, true); await wait_seconds(.1)
	check(effect.pressure > .99 and activations[0] == 0, "Mouse down animates pressure before activation")
	await pointer(point, false); await wait_seconds(.3)
	check(activations[0] == 1 and effect.pressure < .01, "One real click activates exactly once and releases pressure")
	probe.grab_focus(); await pointer(Vector2(10, 10)); await wait_seconds(.25)
	check(effect.hover > .99, "Keyboard focus uses the same feedback as hover")
	probe.release_focus(); await wait_seconds(.25)
	check(effect.hover < .01, "Focus feedback retires when focus leaves")
	await pointer(point); await wait_seconds(.25); probe.disabled = true; await settle()
	check(effect.hover < .01 and effect.pressure < .01, "Disabling a hovered button clears its feedback")
	probe.disabled = false; await settle(); await pointer(point, true); await wait_seconds(.1)
	probe.hide(); await wait_seconds(.3); probe.show(); await pointer(Vector2(10, 10), false); await wait_seconds(.25)
	check(effect.pressure < .01, "Hiding a held button cancels its pressure tween")
	probe.queue_free(); await settle()
	game.show_game(); game.radar_mode = false; await settle()
	for i in 2:
		var action = InputEventAction.new(); action.action = "radar"; action.pressed = true
		Input.parse_input_event(action); await settle()
		check(game.radar_mode == (i == 0) and game.tactical_radar.modulate.a < 1, "Actual chart action starts its short fade: " + str(i))
		action = action.duplicate(); action.pressed = false; Input.parse_input_event(action)
		await wait_seconds(.3)
		check(is_equal_approx(game.tactical_radar.modulate.a, 1), "Chart fade returns to full opacity: " + str(i))
	# Resize while the reveal is active; then switch screens without waiting.
	for extent in [Vector2i(800, 600), Vector2i(1280, 720)]:
		game.show_result(); await settle(); root.size = extent; await wait_seconds(1.3)
		await audit("motion-result-%dx%d" % [extent.x, extent.y], game.panel)
		await shot("result-%dx%d" % [extent.x, extent.y])
	root.size = Vector2i(1440, 900); game.db.language = "English"
	game.show_result(); await wait_seconds(1.3); await audit("motion-result-english", game.panel); await shot("result-english")
	game.db.language = "Chinese (simplified)"
	for i in 12:
		game.show_result(); await settle(); var old = weakref(game.panel)
		game.show_menu(); await settle()
		check(old.get_ref() == null, "Interrupted result tree is freed: " + str(i))
	await wait_seconds(1.3)
	check(get_processed_tweens().is_empty(), "No perpetual UI tweens remain at rest")
	game.cursor_system.shutdown(); game.audio_system.shutdown(); game.particle_effects.clear(); game.queue_free(); await settle()
	var result = {"passed": checks.all(func(c): return c.passed), "checks": checks, "layout_issues": issues, "screens": pages}
	FileAccess.open(OUT + "report.json", FileAccess.WRITE).store_string(JSON.stringify(result, "\t"))
	print(JSON.stringify({"passed": result.passed, "checks": checks.size(), "layout_issues": issues})); quit(0 if result.passed else 1)
