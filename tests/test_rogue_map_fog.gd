extends SceneTree

const Entry = preload("res://expedition.tscn")
const Ironjaw = preload("res://scripts/rogue/rogue_ironjaw.gd")
const Navigation = preload("res://scripts/navigation_map.gd")

var failures = 0

func _initialize():
	call_deferred("verify")

func check(condition: bool, message: String):
	if condition: return
	failures += 1
	printerr("FAIL: ", message)

func settle():
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func show_map(game):
	var event = InputEventKey.new()
	event.physical_keycode = KEY_TAB
	event.keycode = KEY_TAB
	event.pressed = true
	game._input(event)
	await settle()

func move_head(game, target: Vector2, facing: Vector2):
	game.player.head = target
	game.player.facing = facing
	game.run.pos = target
	game.run.facing = facing
	game.tactical_radar.queue_redraw()

func plan_pixel(game, point: Vector2) -> Vector2:
	var cave: Ironjaw = game.run.cave
	var rect: Rect2 = game.tactical_radar.large_bounds()
	var bounds = cave.map_bounds()
	var scale = minf(rect.size.x / bounds.size.x, rect.size.y / bounds.size.y)
	return rect.get_center() + (cave.map_position(point) - bounds.get_center()) * scale

func differs_from_fog(image: Image, point: Vector2, radius: int = 4) -> int:
	var pixel = Vector2i(point * Vector2(image.get_size()) / root.get_visible_rect().size)
	var fog = Color("12161b")
	var changed = 0
	for y in range(pixel.y - radius, pixel.y + radius + 1):
		for x in range(pixel.x - radius, pixel.x + radius + 1):
			var sample = image.get_pixel(x, y)
			if absf(sample.r - fog.r) + absf(sample.g - fog.g) + absf(sample.b - fog.b) > .04: changed += 1
	return changed

func verify():
	root.size = Vector2i(1440, 900)
	var entry = Entry.instantiate()
	root.add_child(entry)
	var game = entry.get_node("RogueGame")
	game.set_process(false)
	game.start_run("centipede", 555, true)
	var radar = game.tactical_radar
	var cave: Ironjaw = game.run.cave
	var shops = cave.shop_positions()
	var first_shop: Vector2 = shops[0]
	var last_shop: Vector2 = shops[1]
	var forward = Vector2(300, 0)
	var behind = Vector2(-270, 0)
	var rendered = DisplayServer.get_name() != "headless"
	await show_map(game)
	check(game.radar_mode and radar.survey.flashlight, "Tab opens the campaign survey")
	check(radar.survey.charted(forward) and not radar.survey.charted(behind), "the forward beam surveys farther than the rear spill")
	check(not radar.survey.charted(first_shop) and not radar.survey.charted(last_shop)
		and not radar.survey.charted(game.run.stage_room), "distant terrain still starts hidden")
	if rendered:
		var image = root.get_texture().get_image()
		var future_route = Ironjaw.world(Ironjaw.ENTRANCE).lerp(Ironjaw.world(Ironjaw.FORK), .5)
		check(differs_from_fog(image, plan_pixel(game, forward)) >= 10, "the revealed opening route is drawn")
		check(differs_from_fog(image, plan_pixel(game, game.run.stage_room), 12) > 25, "the main boss objective stays marked through fog")
		for at in [first_shop, last_shop, game.run.stage_exit, future_route, Ironjaw.world(Ironjaw.ELITE)]:
			check(differs_from_fog(image, plan_pixel(game, at)) == 0, "hidden plan geometry and markers render as fog at %s" % at)
	move_head(game, Vector2.ZERO, Vector2.LEFT)
	await settle()
	check(radar.survey.charted(behind) and radar.survey.charted(forward), "turning reveals the new view and keeps the first view mapped")
	await show_map(game)
	move_head(game, first_shop - Vector2(220, 0), Vector2.RIGHT)
	await settle()
	check(radar.survey.charted(first_shop), "a shop can be discovered with the map closed")
	await show_map(game)
	if rendered:
		var image = root.get_texture().get_image()
		check(differs_from_fog(image, plan_pixel(game, first_shop), 7) > 80, "a discovered shop draws its gold marker")
		check(differs_from_fog(image, plan_pixel(game, forward)) >= 10, "the earlier route is still drawn after reopening the map")
	root.size = Vector2i(960, 600)
	await settle()
	if rendered:
		var image = root.get_texture().get_image()
		check(differs_from_fog(image, plan_pixel(game, first_shop), 6) > 50, "the discovered shop remains visible at smaller window sizes")
		check(differs_from_fog(image, plan_pixel(game, game.run.stage_exit)) == 0, "resizing does not reveal unknown icons")
	var approach = Ironjaw.world(Ironjaw.GATE_JOIN)
	move_head(game, approach, approach.direction_to(last_shop))
	await settle()
	check(radar.survey.charted(last_shop), "the shop before the boss gate is discovered from the approach")
	check_shortcut(cave, game)
	game.run._enter_next_stage()
	game.world_layer.reset_for_run()
	radar.reset_survey()
	await settle()
	check(radar.survey.flashlight and radar.survey.charted(Vector2.ZERO) and not radar.survey.charted(game.run.stage_exit),
		"the next cave starts with a fresh fog map")
	game.start_run("spider", 555, true)
	await show_map(game)
	check(not radar.survey.charted(first_shop), "a new expedition does not inherit prior discoveries")
	game.start_run("centipede", 555, true)
	for id in ["chain", "lance", "haste", "vitality"]: game.run.equip_card(id, 1)
	var tail: Vector2 = game.run.body.parts[-1].position
	var far_back = tail + Vector2(-65.0, 0.0)
	await show_map(game)
	check(game.radar_mode and radar.survey.charted(far_back), "the map surveys ground seen by the rear modules")
	game.audio_system.shutdown()
	entry.queue_free()
	await process_frame
	print("MAP_FOG_FAILURES=", failures)
	quit(int(failures > 0))

func check_shortcut(cave: Ironjaw, game):
	var pair: Array = Ironjaw.SHORTCUTS[0]
	var start = Ironjaw.world(pair[0])
	var finish = Ironjaw.world(pair[1])
	var axis = start.direction_to(finish)
	var pocket = Navigation.Survey.new(true)
	move_head(game, start, axis)
	pocket.observe(game, cave)
	check(not cave.ray_clear(start, finish) and not pocket.charted(finish), "solid rock blocks the survey across a thin wall")
	var radius: float = game.player.collision_radius(0)
	for i in 140:
		var approach = cave.move(start, finish, radius)
		cave.dig(approach, axis, axis, radius, 1.0 / 60.0, true)
		if cave.ray_clear(start, finish): break
	pocket.observe(game, cave)
	check(cave.ray_clear(start, finish) and pocket.charted(finish), "excavation refreshes the survey at the same position")
