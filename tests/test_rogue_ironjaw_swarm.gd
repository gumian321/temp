extends SceneTree

const Game = preload("res://scripts/rogue/rogue_game.gd")
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const Ironjaw = preload("res://scripts/rogue/rogue_ironjaw.gd")
const Swarm = preload("res://scripts/rogue/rogue_ironjaw_swarm.gd")

var failures = 0

func _initialize():
	call_deferred("run_test")

func check(ok: bool, message: String):
	if ok: return
	failures += 1
	printerr("FAIL: ", message)

func run_test():
	root.size = Vector2i(1440, 900)
	var game = Game.new()
	root.add_child(game)
	game.set_process(false)
	game.start_run("centipede", 85, true)
	var run = game.run
	var render = DisplayServer.get_name() != "headless"
	await process_frame
	if render: await RenderingServer.frame_post_draw
	for frame in 100: game._process(1.0 / 60.0)
	check(run.enemies.is_empty() and run.pickup_count == 0, "the starting nest stays clear until the player leaves")
	run.equip_card("chain", 1)
	place(game, Ironjaw.world(Ironjaw.ENTRANCE))
	# Simulate a low-rank build clearing room waves with normal combat before reaching the junction.
	await measure(game, "entrance", 1200, render, 0, 0, 14)
	check(run.encounter_cleared("entrance"), "a rank-one organ can clear the first outpost")
	check(run.hp > 0.0 and run.state == "running", "the starting build survives the small opening groups")
	var partner: String = run.first_gear_sources.get("outpost", "")
	check(Catalog.links_for(run.starter_organ).any(func(key): return partner in Catalog.LINKS[key].parts),
		"the forepost elite gives a matching organ for the actual starter")

	run.enemies.clear()
	run._rebuild_grid()
	run.hp = run.max_hp
	for id in ["chain", "orb", "shell", "lance"]: run.equip_card(id, 2)
	run.stage_waves.merge = {"cleared": true}
	run.elapsed = 312.0
	place(game, Ironjaw.world(Ironjaw.MERGE))
	await measure(game, "first trickle", 600, render, 1, 0, 38)
	check(run.campaign_swarm.active_legs.size() <= 1, "the first trickle uses a single approach")
	run.hp = run.max_hp
	run.elapsed = 421.0
	await measure(game, "seven minutes", 720, render, 2, 3, 134)
	run.elapsed = 570.0
	run.hp = run.max_hp
	await measure(game, "late hall", 1080, render, 3, 100, 265)
	check(run.enemies.all(func(enemy): return not enemy.has("swarm_source") or not run.cave.wall_blocked(enemy.pos, enemy.radius - .15)),
		"active swarm actors keep their footprint out of rock")
	check(run.enemies.any(func(enemy): return enemy.get("visual_extent", 0.0) >= 49.0 and enemy.radius >= 13.0),
		"first-stage swarm insects have larger visible silhouettes and physical footprints")
	var sealed: bool = run.enemies.any(func(enemy): return enemy.has("swarm_source") and run.campaign_swarm.legs[enemy.swarm_source].shortcut >= 0)
	check(not sealed, "sealed rock does not supply the mining shortcut")
	var previous_drops: int = run.first_gear_sources.size()
	var before_mining: int = run.cave.ore_total
	run.elapsed = 599.0
	run.hp = run.max_hp
	await measure(game, "past ten minutes", 480, render, 2, 185, 245)
	check(run.stage == 0 and game.screen == "game" and run.state == "running" and run.elapsed > 600.0,
		"the first cave continues after ten minutes")
	check(game.battle_hud.timer.text.begins_with("10:"), "the combat HUD reads upward through ten minutes")
	check(run.first_gear_sources.size() == previous_drops and run.cave.ore_total == before_mining
		and run.swarm_coins_dropped == Game.Run.SWARM_COIN_LIMIT,
		"continuing swarm kills give a capped gold payout and preserve fixed rewards and veins")

	for id in ["chain", "orb", "shell", "lance", "haste"]: run.equip_card(id, 4)
	var previous_swarm = run.campaign_swarm
	run._enter_next_stage()
	game.world_layer.reset_for_run()
	check(run.stage == 1 and run.enemies.is_empty() and run.campaign_swarm != previous_swarm, "the next cave starts with its own entrances and an empty rest area")
	place(game, Ironjaw.STAGE_RESTS[1])
	await measure(game, "stage_2", 480, render, 2, 200, 285)
	run.enemies.clear()
	run._rebuild_grid()
	# The boss fixture starts after a refit rather than sharing the preceding density probe's casualties.
	run.body.fragment_recovery.clear()
	for id in ["chain", "orb", "shell", "lance", "haste"]: run.equip_card(id, 4)
	run.hp = run.max_hp
	run._repair_organs(80.0)
	place(game, run.stage_room)
	run.stage_waves.arena = {"cleared": true}
	run._update_director(1.0 / 60.0)
	check(not run.boss.is_empty(), "the boss arrives after the arena guards")
	if not run.boss.is_empty():
		run.invulnerable = 30.0
		var boss_hp: float = run.boss.hp
		await measure(game, "boss", 720, render, 2, 12, 78)
		check(not run.metric.boss_patterns.is_empty(), "the boss still uses its attacks with the swarm in play")
		if not run.boss.is_empty():
			check(run.boss.hp < boss_hp, "the player can reach the boss through the swarm")
			run.boss.hp = 0.0
			run._cleanup_deaths()
		run._update_director(1.0 / 60.0)
		check(run.stage_cleared and not run.enemies.any(func(enemy): return enemy.has("swarm_source")),
			"the swarm disperses on victory so the player can collect boss drops")
	game.queue_free()
	await process_frame
	quit(int(failures > 0))

func place(game, at: Vector2):
	var run = game.run
	run.body.arrive(run.cave)
	run.pos = at
	run.body.head = at
	run.body.history = run.cave.initial_trail(at, run.body.facing)
	game.world_layer.camera = at
	game.world_layer.sync(0.0)

func measure(game, label: String, frames: int, render: bool, expected_streams: int, minimum: int, maximum: int):
	var run = game.run
	var hp: float = run.hp
	var starting_kills: int = run.kills
	var middle: Vector2 = run.pos
	var sources: Dictionary = {}
	var min_visible = 10000
	var max_visible = 0
	var first_dense = INF
	var largest_step = 0.0
	var times = PackedFloat32Array()
	for frame in frames:
		var started = Time.get_ticks_usec()
		var radius = 94.0 if label == "entrance" else 142.0
		var goal = middle + Vector2.from_angle(frame * .023) * radius
		var move = (goal - Vector2(run.pos)).limit_length(95.0) / 95.0
		run.tick(1.0 / 60.0, move, frame > 0 and frame % 181 == 0)
		if run.state == "choice": run.choose(0)
		game.world_layer.sync(1.0 / 60.0)
		if render:
			await process_frame
			await RenderingServer.frame_post_draw
		var step_ms = (Time.get_ticks_usec() - started) / 1000.0
		if frame >= 60: times.append(step_ms)
		largest_step = maxf(largest_step, step_ms)
		if frame % 12 != 0: continue
		var view = run.view_rect().grow(-12.0)
		var visible = 0
		for enemy in run.enemies:
			if not view.has_point(enemy.pos): continue
			visible += 1
			if enemy.has("swarm_source"): sources[enemy.swarm_source] = 1
		if visible >= 200 and first_dense == INF: first_dense = frame / 60.0
		max_visible = maxi(max_visible, visible)
		if frame >= 240: min_visible = mini(min_visible, visible)
	times.sort()
	game.update_source_hud()
	print("IRONJAW_SWARM=", JSON.stringify({"area": label, "min_visible": min_visible, "max_visible": max_visible,
		"seconds_to_200": first_dense if is_finite(first_dense) else -1, "sources": sources.keys(),
		"kills": run.kills - starting_kills, "hp_start": hp, "hp_remaining": run.hp,
		"p95_ms": times[floori((times.size() - 1) * .95)], "worst_ms": largest_step}))
	check(sources.size() >= expected_streams and run.kills > starting_kills, "real combat flows from the intended approaches in " + label)
	if label == "entrance": check(sources.is_empty(), "the outpost has no reinforcing swarm in its opening")
	check(min_visible >= minimum and max_visible <= maximum, "on-screen density respects the encounter range in " + label)
	if label == "late hall": check(max_visible >= 200, "the late surge fills a broad hall with more than 200 live insects")
	if render and label == "late hall": await check_hall_rendering(game)

func check_hall_rendering(game):
	var run = game.run
	var world = game.world_layer
	var layers: Array = [run.effects, run.damage_numbers, run.hit_effects, run.smoke, run.shots, run.impact_trails]
	var empty_effects: Array[Dictionary] = []
	run.effects = []
	run.damage_numbers = empty_effects
	run.hit_effects = empty_effects
	run.smoke = empty_effects
	run.shots = []
	run.impact_trails = empty_effects
	world.sync(0.0)
	world.cave_light.hide()
	await process_frame
	await RenderingServer.frame_post_draw
	var sprites = root.get_texture().get_image()
	var enemies: Array = run.enemies
	run.enemies = []
	world.sync(0.0)
	world.cave_light.hide()
	await process_frame
	await RenderingServer.frame_post_draw
	var empty = root.get_texture().get_image()
	run.enemies = enemies
	var scale = Vector2(sprites.get_size()) / root.get_visible_rect().size
	var screen = Rect2i(Vector2i.ZERO, sprites.get_size())
	var onscreen = 0
	var samples = 0
	for enemy in enemies:
		var at = Vector2i(world.world(enemy.pos) * scale)
		if not screen.grow(-5).has_point(at): continue
		onscreen += 1
		var changed = 0
		for y in range(-5, 6):
			for x in range(-5, 6):
				var point = at + Vector2i(x, y)
				var diff = sprites.get_pixelv(point) - empty.get_pixelv(point)
				if absf(diff.r) + absf(diff.g) + absf(diff.b) > .18: changed += 1
		if changed >= 8: samples += 1
	run.effects = layers[0]
	run.damage_numbers = layers[1]
	run.hit_effects = layers[2]
	run.smoke = layers[3]
	run.shots = layers[4]
	run.impact_trails = layers[5]
	world.sync(0.0)
	print("IRONJAW_SWARM_SPRITES=", samples, " ACTOR_CENTERS=", onscreen)
	check(samples >= 175, "the late hall renders large individual sprites throughout the swarm")
