extends SceneTree

const Entry = preload("res://expedition.tscn")
const Light = preload("res://scripts/rogue/rogue_cave_light.gd")

var failures = 0

func _initialize():
	call_deferred("verify")

func check(ok: bool, message: String):
	if ok: return
	failures += 1
	printerr("FAIL: ", message)

func capture() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func light_level(image: Image, point: Vector2, half_width: int = 6) -> float:
	var at = Vector2i(point * Vector2(image.get_size()) / root.get_visible_rect().size)
	var total = 0.0
	for y in range(at.y - half_width, at.y + half_width + 1):
		for x in range(at.x - half_width, at.x + half_width + 1):
			total += image.get_pixel(x, y).get_luminance()
	return total / pow(2 * half_width + 1, 2)

func verify():
	root.size = Vector2i(1440, 900)
	var entry = Entry.instantiate()
	root.add_child(entry)
	var game = entry.get_node("RogueGame")
	game.set_process(false)
	game.start_run("centipede", 555, true)
	var run = game.run
	var world = game.world_layer
	var light = world.cave_light
	check(light.visible and world.threats.visible, "the campaign opens with the cave light and its threat overlay")
	if DisplayServer.get_name() != "headless":
		await check_render(game)
		game.start_run("centipede", 555, true)
		await check_body_light(game)
		game.start_run("centipede", 555, true)
		await check_projectile_light(game)
		game.start_run("centipede", 555, true)
		await check_animated_warnings(game)
		await check_orbit_animation(game)
	game.start_run("spider", 555, true)
	check(light.visible and game.run.body.character_id == "spider", "the flashlight also starts on the spider")
	game.radar_mode = true
	world.sync(0.0)
	check(not light.visible and not world.threats.visible, "the full map hides battle darkness and threat art")
	game.radar_mode = false
	world.sync(0.0)
	check(light.visible and world.threats.visible, "returning from the map restores the flashlight")
	game.start_combination_trial("chain_hunter")
	check(not light.visible, "combination trials keep the field lit")
	game.start_skill_range()
	check(not light.visible, "the skill range keeps the field lit")
	game.show_menu()
	check(not light.visible and not world.threats.visible, "returning to the home screen clears the fog overlay")
	game.audio_system.shutdown()
	entry.queue_free()
	await process_frame
	print("CAVE_LIGHT_FAILURES=", failures)
	quit(int(failures > 0))

func check_render(game):
	var world = game.world_layer
	var run = game.run
	var light = world.cave_light
	var east: Vector2 = world.world(Vector2(270.0, 30.0))
	var west: Vector2 = world.world(Vector2(-270.0, 30.0))
	var south: Vector2 = world.world(Vector2(0.0, 86.0))
	light.hide()
	var base = await capture()
	world.sync(0.0)
	var right = await capture()
	run.facing = Vector2.LEFT
	world.sync(0.0)
	var left = await capture()
	var dark_east = light_level(left, east)
	var dark_west = light_level(right, west)
	check(light_level(right, east) > dark_east + .07 and light_level(left, west) > dark_west + .07,
		"the beam reverses the visible path with the head")
	check(dark_east < light_level(base, east) * .55 and dark_west < light_level(base, west) * .55,
		"outside the beam the floor fades into the fog")
	check(absf(light_level(right, south) - light_level(base, south)) < .025,
		"the close side light keeps the nearby floor visible")
	var threat_at = Vector2(0.0, 273.0)
	var guard: Dictionary = run.spawn_enemy("guard", false, 0.0, true, Vector2(175.0, 102.0))
	run.warn("slam", threat_at, Vector2.ZERO, 55.0, .90, guard.uid)
	run.hostile_shot(threat_at + Vector2(-82, -36), Vector2(105, -212), 9.0)
	world.sync(0.0)
	var threat = await capture()
	var ring: Vector2 = world.world(threat_at - Vector2(0, 55))
	var bullet: Vector2 = world.world(threat_at + Vector2(-82, -36))
	check(light_level(threat, ring) > light_level(left, ring) + .075,
		"the slam warning is legible in the fog")
	check(light_level(threat, bullet) > light_level(left, bullet) + .17,
		"hostile bullets remain legible in the fog")
	var wall_origin = Vector2(0.0, -206.0)
	var hit: Dictionary = run.cave.wall_hit(wall_origin, wall_origin + Vector2.UP * 340.0)
	check(not hit.is_empty(), "the opening room has a wall within flashlight range")
	if hit.is_empty(): return
	run.pos = wall_origin
	run.body.head = wall_origin
	run.facing = Vector2.UP
	world.camera = wall_origin
	world.sync(0.0)
	var wall_distance = wall_origin.distance_to(hit.position)
	var up_ray: float = light.distances[Light.RAY_COUNT * 3 / 4] * Light.SHADOW_RANGE / 255.0
	check(absf(up_ray - wall_distance) < 5.0, "the light clips at the same contour as the cave wall")
	var behind_wall: Vector2 = world.world(Vector2(hit.position) + Vector2.UP * 54.0)
	var shadowed = await capture()
	light.hide()
	var no_shadow = await capture()
	check(light_level(shadowed, behind_wall) < light_level(no_shadow, behind_wall) * .45,
		"the beam cannot illuminate through the rock")
	root.size = Vector2i(960, 600)
	await process_frame
	world.sync(0.0)
	check(light.visible and light.extent == root.get_visible_rect().size, "the fog covers the resized playfield")

func check_body_light(game):
	root.size = Vector2i(1440, 900)
	var run = game.run
	var world = game.world_layer
	for id in ["chain", "lance", "haste", "vitality"]: run.equip_card(id, 1)
	run.gear_drops.clear()
	var tail: Dictionary = run.body.parts[-1]
	var probe = Vector2(tail.position) + Vector2(-45.0, 46.0)
	world.sync(0.0)
	var at: Vector2 = world.world(probe)
	var enhanced = await capture()
	world.cave_light.sync(world.terrain_layer, run.pos, world.world(run.pos), run.facing, 1.0, run.elapsed)
	var head_only = await capture()
	check(light_level(enhanced, at) > light_level(head_only, at) + .06,
		"the trailing modules light the ground independently of the head")

	var origin = Vector2(0.0, -315.0)
	var hit: Dictionary = run.cave.wall_hit(origin, origin + Vector2.UP * 140.0)
	check(not hit.is_empty() and origin.distance_to(hit.get("position", Vector2.INF)) < 110.0,
		"a wall crosses a segment's light radius")
	if hit.is_empty(): return
	tail.position = origin
	world.sync(0.0)
	var shadowed = await capture()
	var behind: Vector2 = world.world(Vector2(hit.position) + Vector2.UP * 25.0)
	world.cave_light.hide()
	var lit = await capture()
	check(light_level(shadowed, behind) < light_level(lit, behind) * .65,
		"the body's added light still stops at rock")
	root.size = Vector2i(800, 600)
	await process_frame
	var mounted: Dictionary = run.body.parts[1]
	mounted.hp = mounted.max_hp * .20
	game.update_source_hud()
	world.sync(0.0)
	var health_view = await capture()
	var bar: Vector2 = world.world(mounted.position) + Vector2(0, 28) * world.zoom
	var bar_pixel = Vector2i(bar * Vector2(health_view.get_size()) / root.get_visible_rect().size)
	var red_pixels = 0
	for y in range(bar_pixel.y - 3, bar_pixel.y + 4):
		for x in range(bar_pixel.x - 12, bar_pixel.x + 12):
			var color = health_view.get_pixel(x, y)
			if color.r > .80 and color.g < .54 and color.b < .54: red_pixels += 1
	check(red_pixels >= 6 and game.battle_hud.health.amount.text.begins_with("头部 "),
		"the small window shows the damaged segment bar and the independent head health readout")

func check_projectile_light(game):
	root.size = Vector2i(1440, 900)
	await process_frame
	var world = game.world_layer
	var run = game.run
	run.facing = Vector2.LEFT
	var origin = Vector2(270.0, 30.0)
	var old_probe: Vector2 = world.world(origin + Vector2(34.0, 6.0))
	var next_probe: Vector2 = world.world(origin + Vector2(34.0, -98.0))
	world.sync(0.0)
	var dark = await capture()
	run.hostile_shot(origin, Vector2.UP * 450.0, 9.0)
	world.sync(0.0)
	var hostile = await capture()
	check(absf(light_level(hostile, old_probe) - light_level(dark, old_probe)) < .02,
		"enemy ammunition does not expose the nearby floor")
	var bolt: Dictionary = run.projectile(origin, Vector2.UP * 520.0, 1.0, "neutral", 0, .3, false, "core")
	world.sync(0.0)
	var initial = await capture()
	check(light_level(initial, old_probe) > light_level(dark, old_probe) + .075,
		"a live friendly shot adds vision to the dark floor outside its sprite")
	run._update_shots(.20)
	world.sync(0.0)
	var moving = await capture()
	check(run.shots.has(bolt) and light_level(moving, next_probe) > light_level(dark, next_probe) + .065
		and absf(light_level(moving, old_probe) - light_level(dark, old_probe)) < .025,
		"vision follows the moving shot and closes over the old position")
	run._update_shots(.20)
	world.sync(0.0)
	var expired = await capture()
	check(run.shots.is_empty() and absf(light_level(expired, next_probe) - light_level(dark, next_probe)) < .025,
		"expired shots and their remaining impact trails grant no vision")

	var wall_start = Vector2(0.0, -206.0)
	var hit: Dictionary = run.cave.wall_hit(wall_start, wall_start + Vector2.UP * 340.0)
	check(not hit.is_empty(), "projectile shadow fixture has a cave wall")
	if hit.is_empty(): return
	var wall: Vector2 = hit.position
	var before: Vector2 = world.world(wall + Vector2(24.0, 38.0))
	var behind: Vector2 = world.world(wall + Vector2.UP * 18.0)
	var quiet = await capture()
	run.projectile(origin, Vector2.LEFT * 520.0, 1.0, "neutral", 0, .5, false, "core")
	run.projectile(wall + Vector2.DOWN * 22.0, Vector2.UP * 520.0, 1.0, "storm", 0, .5, false, "arc")
	world.sync(0.0)
	var clipped = await capture()
	var exposed_delta = light_level(clipped, before) - light_level(quiet, before)
	var blocked_delta = light_level(clipped, behind) - light_level(quiet, behind)
	check(exposed_delta > .05 and absf(blocked_delta) < .028,
		"the second projectile lights its side of the wall (visible %.3f / blocked %.3f)" % [exposed_delta, blocked_delta])

func check_animated_warnings(game):
	root.size = Vector2i(1440, 900)
	await process_frame
	var run = game.run
	var world = game.world_layer
	run.facing = Vector2.LEFT
	var at = Vector2(-211.0, 215.0)
	var aim = at + Vector2(262.0, 0.0)
	var shooter: Dictionary = run.spawn_enemy("shooter", false, 0.0, true, at)
	shooter.emerging = 0.0
	world.sync(0.0)
	var quiet = await capture()
	run.warn("shot", at, aim, 18.0, .70, shooter.uid, 0.0, 1)
	world.sync(0.0)
	var single = await capture()
	var test_point: Vector2 = world.world(at + Vector2(142.0, 0.0))
	check(absf(light_level(single, test_point) - light_level(quiet, test_point)) < .015,
		"the delayed single shot has no visible guide in the threat layer")
	run.warnings.clear()
	run.warn("shot", at, aim, 18.0, .76, shooter.uid, 0.0, 3)
	run.warnings[0].left = .66
	world.sync(0.0)
	var early = await capture()
	run.warnings[0].left = .505
	world.sync(0.0)
	var late = await capture()
	for direction in run.shooter_directions(at, aim, 3):
		var first: Vector2 = world.world(at + direction * 142.0)
		var second: Vector2 = world.world(at + direction * 209.0)
		check(light_level(early, first) > light_level(quiet, first) + .10,
			"each of the three projectile directions shows a readable animated guide")
		check(light_level(late, second) > light_level(early, second) + .08,
			"each guide advances outward along its own shot direction")
	run.warnings.clear()
	var center = Vector2(200.0, -180.0)
	run._spawn_boss(0, center)
	run.boss.pos = center
	run.boss.emerging = 0.0
	world.sync(0.0)
	quiet = await capture()
	run.warn("ring", center, Vector2.ZERO, 163.0, 1.0, run.boss.uid, 64.0)
	run.warnings[0].left = .72
	world.sync(0.0)
	early = await capture()
	run.warnings[0].left = .22
	world.sync(0.0)
	late = await capture()
	var first_rim: Vector2 = world.world(center + Vector2(88.0, 0.0))
	var last_rim: Vector2 = world.world(center + Vector2(137.0, 0.0))
	var safe: Vector2 = world.world(center + Vector2(38.0, 0.0))
	check(light_level(early, first_rim, 3) > light_level(quiet, first_rim, 3) + .08
		and light_level(late, last_rim, 3) > light_level(early, last_rim, 3) + .09,
		"the boss shockwave texture grows outward during the warning")
	check(absf(light_level(late, safe, 3) - light_level(quiet, safe, 3)) < .015,
		"the shockwave keeps its safe center clear")

func check_orbit_animation(game):
	for id in ["orb", "blade"]:
		game.start_run("centipede", 555, true)
		var run = game.run
		var world = game.world_layer
		check(run.equip_card(id, 1), "equip the orbit organ in the campaign: " + id)
		run.orbit_clock = .23
		var at: Vector2 = run.orbit_positions(id)[0]
		world.sync(0.0)
		var first = await capture()
		run.orbit_clock += TAU / (2.0 if id == "orb" else 3.3)
		world.sync(0.0)
		var second = await capture()
		check(at.is_equal_approx(run.orbit_positions(id)[0]), "sample the same orbit position: " + id)
		var center: Vector2 = world.world(at)
		var changed = orbit_pixels_changed(first, second, center, 20, 44)
		check(changed >= 32, "the electric branches or blade wake move outside the still center: %s (%d pixels)" % [id, changed])
		world.sync(0.0)
		var frozen = await capture()
		check(orbit_pixels_changed(second, frozen, center, 20, 44) <= 3,
			"the orbit animation uses the battle clock and holds during pause: " + id)
		if id == "orb":
			var enemy: Dictionary = run.spawn_enemy("grunt", false, 0.0, true, at + Vector2(12, 0))
			run._rebuild_grid()
			run._cast_orbits(id, 1)
			check(enemy.hp < enemy.max_hp and enemy.conduct > 0.0
				and run.effects.any(func(effect): return effect.kind == "ward_contact" and effect.end == enemy.pos),
				"an actual hit discharges from the ward to the damaged enemy")

	game.start_run("centipede", 555, true)
	var run = game.run
	var world = game.world_layer
	check(run.equip_card("hunter", 1), "equip the hunter organ in the campaign")
	run.elapsed = .23
	var count: int = run.hunter_count(1)
	var at: Vector2 = run.hunter_positions(count)[0]
	world.sync(0.0)
	var first = await capture()
	run.elapsed += TAU / .8
	world.sync(0.0)
	var second = await capture()
	check(at.is_equal_approx(run.hunter_positions(count)[0]), "sample the same hunter orbit position")
	var changed = orbit_pixels_changed(first, second, world.world(at), 4, 21)
	check(changed >= 25, "the hunter deforms as it circles (%d pixels)" % changed)

func orbit_pixels_changed(first: Image, second: Image, center: Vector2, inner: int, outer: int) -> int:
	var pixel = Vector2i(center * Vector2(first.get_size()) / root.get_visible_rect().size)
	var changed = 0
	for y in range(-outer, outer + 1):
		for x in range(-outer, outer + 1):
			var radius_squared = x * x + y * y
			if radius_squared < inner * inner or radius_squared > outer * outer: continue
			var at = pixel + Vector2i(x, y)
			var before = first.get_pixelv(at)
			var after = second.get_pixelv(at)
			if maxf(absf(before.r - after.r), maxf(absf(before.g - after.g), absf(before.b - after.b))) > .09:
				changed += 1
	return changed
