extends SceneTree

const Run = preload("res://scripts/rogue/rogue_run.gd")
const Boss = preload("res://scripts/rogue/rogue_boss.gd")
const World = preload("res://scripts/rogue/rogue_world.gd")
const Feedback = preload("res://scripts/rogue/cat_gunner_feedback.gd")

class WorldFixture extends RefCounted:
	var run
	var radar_mode = false

class ImpactFixture extends Node2D:
	var feedback = Feedback.new()
	var effect: Dictionary
	var impact_scale = Feedback.IMPACT_SCALE

	func world(at: Vector2) -> Vector2:
		return at + get_viewport_rect().size * .5

	func _draw():
		feedback.paint_impact(self, effect, 1.0, impact_scale)

var checks = 0
var failures = 0

func _initialize():
	call_deferred("verify")

func check(ok: bool, description: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", description)

func verify():
	check_head_volley()
	check_damage_feedback()
	check_impact_scaling()
	check_homing_reacquisition()
	check_experience()
	check_persistent_smoke()
	if DisplayServer.get_name() != "headless":
		await check_draw()
		await check_impact_draw()
		await check_impact_spark_edges()
		await check_ink_projectile_growth()
		var source_assets = OS.get_environment("RBPEW_CAT_GUNNER_ASSETS")
		if not source_assets.is_empty(): await check_reference_draw(source_assets)
		await check_curved_trail_draw(source_assets)
		await check_late_cave(source_assets)
	print("ROGUE_BARRAGE_CHECKS=", checks, " PASSED=", failures == 0)
	quit(0 if failures == 0 else 1)

func check_head_volley():
	var run = Run.new()
	run.start(601, "centipede", false)
	run.head_aim = Vector2.RIGHT
	for stage in 4:
		run.elapsed = [119.0, 120.0, 300.0, 480.0][stage]
		run.build = [{"lance":4}, {"lance":3}, {"lance":4, "spore":1}, {"lance":4, "spore":4}][stage]
		run.cooldown.core = 0.0
		run.shots.clear()
		run._update_attacks(0)
		var volley = run.shots.filter(func(shot): return shot.visual == "core")
		check(volley.size() == [1, 3, 11, 19][stage] and volley.all(func(shot): return shot.pierce == [0, 1, 2, 4][stage]),
			"archived time-based cave keeps its original volley mechanics")
		run.shots.clear()
		run.expedition = true
		run._cast_head(Vector2.RIGHT, stage)
		volley = run.shots
		check(volley.size() == [1, 3, 5, 7][stage], "core emits real shots for stage " + str(stage))
		check(volley.all(func(shot): return shot.get("heavy", false) or shot.pierce == [0, 0, 1, 1][stage]), "head rounds have limited pierce")
		check(volley.filter(func(shot): return shot.velocity.x < 0).size() == [0, 0, 2, 2][stage], "second fan covers the other side")
		check(volley.filter(func(shot): return shot.get("heavy", false)).size() == int(stage == 3), "stage four adds one explosive center shot")
		check(volley.all(func(shot): return shot.visual_scale == Run.HEAD_SCALES[stage] and shot.damage < 17.0),
			"head visuals and damage leave room for the body weapons")
		run.expedition = false
	run.build = {"lance":4, "spore":1, "haste":4}
	check(run.head_volley_stage() == 2, "sell or replace active ranks and the volley follows the build")

func check_damage_feedback():
	var run = Run.new()
	run.start(602, "centipede", false)
	for i in 3:
		run.spawn_enemy("grunt")
		run.enemies[-1].pos = Vector2(60 + i * 54, 0)
		run.enemies[-1].hp = 10000.0
	run._rebuild_grid()
	run.projectile(Vector2.ZERO, Vector2.RIGHT * 1200, 18.0, "neutral", 4, 1.2, false, "core")
	run._update_shots(.16)
	check(run.enemies.all(func(enemy): return enemy.hp < 10000), "one sweeping projectile hits three enemies")
	check(run.damage_numbers.size() == 3, "each hit enemy produces damage text")
	run.deal(run.enemies[0], 3.0, "dot", false)
	check(run.damage_numbers.size() == 3, "same-target hits in a burst share a number")
	var total = 0.0
	for number in run.damage_numbers: total += number.value
	check(is_equal_approx(total, run.damage_done), "the numbers sum the actual calculated damage")
	for i in 150:
		run.spawn_enemy("grunt")
		var enemy: Dictionary = run.enemies[-1]
		enemy.pos = Vector2(60, 60)
		run.deal(enemy, 5.0, "dot", false)
	check(run.damage_numbers.size() == Run.MAX_DAMAGE_NUMBERS and run.enemies[-1].hp == 15.0, "visual cap leaves damage intact")

func check_impact_scaling():
	var run = Run.new()
	run.start(614, "centipede", false)
	run.cat_gunner_feedback = true
	var target = run.spawn_enemy("elite", false, 0.0, true, Vector2(86, 0))
	target.hp = 10000.0
	run._rebuild_grid()
	var contact = Vector2(62, 0)
	var small = run.projectile(Vector2.ZERO, Vector2.RIGHT * 640.0, 13.0, "neutral", 0, 1.0, false, "core")
	run._projectile_hit(small, target, contact, run.view_rect())
	var first_radius: float = run.hit_effects[0].radius
	run.elapsed = .03
	var heavy = run.projectile(Vector2.ZERO, Vector2.RIGHT * 640.0, 90.0, "neutral", 0, 1.0, false, "shell")
	heavy.impact_scale = 1.9
	run._projectile_hit(heavy, target, contact, run.view_rect())
	var mark = run.hit_effects[0]
	check(run.hit_effects.size() == 1 and mark.radius > first_radius * 2.0, "heavy contacts upgrade the same enemy's burst")
	check(Vector2(mark.pos).distance_to(target.pos) < Vector2(mark.pos).distance_to(contact), "the burst starts on the enemy sprite")
	target.pos += Vector2(23, 15)
	run._rebuild_grid()
	check(mark.pos == target.pos + mark.offset, "the active burst follows the struck enemy")
	for i in Run.MAX_HIT_EFFECTS + 4:
		var sample = run.spawn_enemy("grunt", false, 0.0, true, Vector2(26, -30))
		run._projectile_hit(small, sample, sample.pos, run.view_rect())
	check(run.hit_effects.size() == Run.MAX_HIT_EFFECTS and mark.retired, "impact sprites are capped in dense barrages")

func check_impact_draw():
	var fixture = WorldFixture.new()
	var layer = World.new()
	fixture.run = Run.new()
	fixture.run.start(619, "centipede", false)
	layer.game = fixture
	root.add_child(layer)
	layer.reset_for_run()
	layer.sync(0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var before = root.get_texture().get_image()
	var sample = {"pos": Vector2.ZERO, "radius": 23.0, "angle": .30, "life": .215, "total": .31, "color": Color("ffb86c")}
	fixture.run.hit_effects.append(sample)
	layer.sync(0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var light = root.get_texture().get_image()
	fixture.run.expedition = true
	layer.sync(0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var enlarged = root.get_texture().get_image()
	sample.radius = 91.0
	layer.sync(0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var heavy = root.get_texture().get_image()
	var bounds = Rect2i(Vector2i(before.get_size() * .5) - Vector2i(246, 246), Vector2i(492, 492))
	var light_pixels = changed_pixels(before, light, bounds)
	var enlarged_pixels = changed_pixels(before, enlarged, bounds)
	var heavy_pixels = changed_pixels(before, heavy, bounds)
	check(light_pixels > 50 and enlarged_pixels > light_pixels * 4 and heavy_pixels > enlarged_pixels * 2,
		"same impact frame grows across Ironjaw scale and heavy hits")
	print("ROGUE_BLAST_PIXELS=", light_pixels, ",", enlarged_pixels, ",", heavy_pixels)
	layer.queue_free()
	await process_frame

func check_impact_spark_edges():
	var layer = ImpactFixture.new()
	check(layer.feedback.load_project(), "the impact atlas loads for the spark render check")
	if not layer.feedback.is_loaded():
		layer.free()
		return
	const SMALL_RADIUS = 52.0
	const HEAVY_RADIUS = 91.0
	const AGE = .64
	const ANGLE = .30
	var radius = HEAVY_RADIUS * Feedback.IMPACT_SCALE
	layer.effect = {"pos": Vector2.ZERO, "radius": SMALL_RADIUS, "angle": ANGLE, "life": 1.0 - AGE,
		"total": 1.0, "color": Color("ffbf76")}
	# Draw the exact same blast dimensions with and without the heavy sparks.
	layer.impact_scale = radius / SMALL_RADIUS
	root.add_child(layer)
	await process_frame
	await RenderingServer.frame_post_draw
	var blast = root.get_texture().get_image()
	layer.impact_scale = Feedback.IMPACT_SCALE
	layer.effect.radius = HEAVY_RADIUS
	layer.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var sparks = root.get_texture().get_image()
	var center = Vector2(blast.get_size()) * .5
	var hard_edges = 0
	for i in 3:
		var axis = Vector2.from_angle(ANGLE + (i - 1) * 1.32)
		var at = center + axis * radius * AGE * .72
		for side in [-1.0, 1.0]:
			for along in [.25, .31, .37]:
				var probe = at + (axis * along + axis.orthogonal() * .156 * side) * radius
				var px = Vector2i(probe.round())
				var delta = sparks.get_pixelv(px) - blast.get_pixelv(px)
				if absf(delta.r) + absf(delta.g) + absf(delta.b) > .10: hard_edges += 1
	var sample = Rect2i(Vector2i(center) - Vector2i(220, 220), Vector2i(440, 440))
	var spark_pixels = changed_pixels(blast, sparks, sample)
	print("ROGUE_IMPACT_SPARKS_PIXELS=", spark_pixels, " EDGE_POINTS=", hard_edges)
	check(spark_pixels > 80 and hard_edges == 0, "enlarged heavy bursts keep visible sparks with transparent corners")
	layer.queue_free()
	await process_frame

func check_ink_projectile_growth():
	var fixture = WorldFixture.new()
	fixture.run = Run.new()
	fixture.run.start(621, "centipede", false)
	fixture.run.expedition = true
	var layer = World.new()
	layer.game = fixture
	root.add_child(layer)
	layer.reset_for_run()
	layer.sync(0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var before = root.get_texture().get_image()
	var shot = fixture.run.projectile(Vector2(138, -70), Vector2.RIGHT * 600, 24.0, "neutral", 0, 1.0, false, "shell")
	var area = Rect2i(Vector2i(before.get_size() / 2) + Vector2i(36, -130), Vector2i(204, 120))
	var previous = 0
	for scale in Run.PROJECTILE_SCALES:
		shot.visual_scale = scale
		layer.sync(0.0)
		await process_frame
		await RenderingServer.frame_post_draw
		var pixels = changed_pixels(before, root.get_texture().get_image(), area)
		check(pixels > maxi(300, previous * 5 / 4), "inked projectile body grows visibly through each rank")
		previous = pixels
	layer.queue_free()
	await process_frame

func check_homing_reacquisition():
	var run = Run.new()
	run.start(605, "centipede", false)
	for at in [Vector2(120, 65), Vector2(180, -85)]:
		run.spawn_enemy("grunt")
		run.enemies[-1].pos = at
	run._rebuild_grid()
	run.projectile(Vector2.ZERO, Vector2.RIGHT * 400, 30.0, "brood", 1, 2.0, true, "thorn")
	run._update_shots(.02)
	check(run.shots[0].tracking.uid == run.enemies[0].uid and run.shots[0].velocity.y > 0, "guided shots turn toward a live target")
	run.enemies[0].hp = 0
	run._update_shots(.02)
	check(run.shots[0].tracking.uid == run.enemies[1].uid, "a dead target is replaced before the next scheduled search")

func check_experience():
	var run = Run.new()
	run.start(603, "centipede", false)
	run.elapsed = 1200.0
	run.spawn_enemy("grunt")
	run.spawn_enemy("elite")
	run.enemies.append(Boss.create(3, Vector2.ZERO, 1200.0, 1000))
	for enemy in run.enemies:
		enemy.pos = Vector2.ZERO
		enemy.hp = 0
	run._cleanup_deaths()
	var xp_groups = run.loot.filter(func(drop): return drop.kind == "xp")
	check(xp_groups.size() == 23 and xp_groups[0].shards == 4, "ordinary, elite and boss deaths create the intended fragment groups")
	check(xp_groups[1].pos != xp_groups[2].pos, "elite fragments scatter to different positions")
	check(run.loot.filter(func(drop): return drop.kind == "heal").size() == 2, "elite and boss deaths each drop a recovery crystal")
	run._cleanup_deaths()
	run.hp = run.max_hp
	for i in 20: run._update_loot(.05)
	check(run.xp == 99.0 and run.kills == 3, "magnet collects exactly one XP reward per kill")
	check(run.loot.is_empty() and run.hp == run.max_hp, "nearby recovery crystals are collected at full health")
	for i in 351: run.add_loot(Vector2(i * 300, 0), 1.0, "xp")
	run.add_loot(Vector2.ZERO, 2.0, "xp", 4)
	check(run.loot.size() == 351 and run.loot[0].value == 3.0 and run.loot[0].shards == 4, "crowded floor merges value and retains the larger cluster")

func check_persistent_smoke():
	var run = Run.new()
	run.start(606, "centipede", false)
	run.cat_gunner_feedback = true
	run.projectile(Vector2.ZERO, Vector2.RIGHT * 500.0, 25.0, "plague", 0, .17, false, "spore")
	run._update_shots(.20)
	check(run.shots.is_empty() and run.smoke.size() >= 3, "smoke stays in world space after a projectile expires")
	check(run.smoke[0].pos.x < run.smoke[-1].pos.x, "the smoke is deposited along the traveled path")
	run.spawn_credit = -1000.0
	run.tick(.70, Vector2.ZERO)
	check(run.smoke.is_empty(), "smoke expires during simulation")

func check_draw():
	var fixture = WorldFixture.new()
	fixture.run = Run.new()
	fixture.run.start(604, "centipede", false)
	var layer = World.new()
	layer.game = fixture
	root.add_child(layer)
	layer.sync(0)
	await process_frame
	await RenderingServer.frame_post_draw
	var before = root.get_texture().get_image()
	fixture.run.elapsed = 480.0
	fixture.run._cast_head(Vector2.RIGHT, 3)
	fixture.run._update_shots(.34)
	fixture.run.add_loot(Vector2(-100, 65), 1.0, "xp", 4)
	fixture.run.elapsed += .22
	fixture.run.spawn_enemy("grunt")
	fixture.run.enemies[-1].pos = Vector2(0, -150)
	fixture.run.deal(fixture.run.enemies[-1], 36.0, "neutral")
	fixture.run.enemies.clear()
	layer.sync(0)
	await process_frame
	await RenderingServer.frame_post_draw
	var after = root.get_texture().get_image()
	var center = Vector2i(after.get_size() / 2)
	check(changed_pixels(before, after, Rect2i(center + Vector2i(60, -165), Vector2i(200, 330))) > 200, "the native canvas draws volley trails and bodies")
	check(changed_pixels(before, after, Rect2i(center + Vector2i(-134, 38), Vector2i(68, 54))) > 50, "the native canvas draws the loot cluster")
	check(changed_pixels(before, after, Rect2i(center + Vector2i(-54, -194), Vector2i(108, 36))) > 50, "the native canvas draws damage digits")
	layer.queue_free()
	await process_frame

func check_reference_draw(path: String):
	var fixture = WorldFixture.new()
	fixture.run = Run.new()
	fixture.run.start(607, "centipede", false)
	var layer = World.new()
	layer.game = fixture
	var loaded = layer.cat_feedback.load_from(path)
	check(loaded, "original smoke and both damage atlases load")
	if not loaded:
		layer.free()
		return
	root.add_child(layer)
	layer.reset_for_run()
	layer.sync(0)
	await process_frame
	await RenderingServer.frame_post_draw
	var before = root.get_texture().get_image()
	fixture.run._add_smoke(Vector2(0, 120), Vector2.ZERO, 85.0, .6, 1.0)
	fixture.run.damage_numbers.append({"pos": Vector2(-140, -120), "value": 1087, "critical": false, "family": "neutral", "life": .60})
	fixture.run.damage_numbers.append({"pos": Vector2(140, -120), "value": 2087, "critical": true, "family": "blade", "life": .60})
	fixture.run._cast_head(Vector2.RIGHT, 3)
	fixture.run._update_shots(.38)
	layer.sync(0)
	await process_frame
	await RenderingServer.frame_post_draw
	var after = root.get_texture().get_image()
	var center = Vector2i(after.get_size() / 2)
	check(changed_pixels(before, after, Rect2i(center + Vector2i(-40, 90), Vector2i(80, 60))) > 250, "the original smoke texture reaches the game canvas")
	check(changed_pixels(before, after, Rect2i(center + Vector2i(-191, -161), Vector2i(102, 46))) > 120, "the white damage atlas renders digits")
	check(changed_pixels(before, after, Rect2i(center + Vector2i(74, -164), Vector2i(132, 52))) > 120, "the separate orange critical atlas renders digits")
	layer.queue_free()
	await process_frame

func check_curved_trail_draw(source_assets: String):
	var fixture = WorldFixture.new()
	fixture.run = Run.new()
	fixture.run.start(608, "centipede", false)
	var layer = World.new()
	layer.game = fixture
	if not source_assets.is_empty(): layer.cat_feedback.load_from(source_assets)
	root.add_child(layer)
	layer.reset_for_run()
	layer.sync(0)
	await process_frame
	await RenderingServer.frame_post_draw
	var before = root.get_texture().get_image()
	var arc = fixture.run.projectile(Vector2(-230, -140), Vector2.DOWN * 420.0, 16.0, "storm", 0, 1.0, true, "arc", 235.0)
	Run.Trajectory.record(arc, Vector2(-110, -140))
	Run.Trajectory.record(arc, Vector2(-110, -20))
	layer.sync(0)
	await process_frame
	await RenderingServer.frame_post_draw
	var after = root.get_texture().get_image()
	var incoming = Vector2i(layer.world(Vector2(-147, -140)))
	var outgoing = Vector2i(layer.world(Vector2(-110, -64)))
	var diagonal = Vector2i(layer.world(Vector2(-160, -70)))
	check(changed_pixels(before, after, Rect2i(incoming - Vector2i(16, 8), Vector2i(32, 16))) >= 40
		and changed_pixels(before, after, Rect2i(outgoing - Vector2i(8, 16), Vector2i(16, 32))) >= 65,
		"the canvas draws both traveled sides of an electric projectile turn")
	check(changed_pixels(before, after, Rect2i(diagonal - Vector2i(9, 9), Vector2i(18, 18))) == 0,
		"the canvas leaves the untraveled shortcut empty")
	layer.queue_free()
	await process_frame

func check_late_cave(source_assets: String):
	var fixture = WorldFixture.new()
	var run = Run.new()
	fixture.run = run
	run.start(555, "centipede")
	for id in ["lance", "spore", "nest", "chain", "haste", "critical", "hemorrhage", "infection", "swarm", "magnet"]:
		run.equip_card(id, 4)
	run.elapsed = 480.0
	run.level = 20
	run.boss_index = 3
	run.next_elite = 9999.0
	var layer = World.new()
	layer.game = fixture
	if not source_assets.is_empty(): layer.cat_feedback.load_from(source_assets)
	root.add_child(layer)
	layer.reset_for_run()
	var peak_shots = 0
	var peak_numbers = 0
	var peak_loot = 0
	var peak_smoke = 0
	var frame_times = PackedFloat32Array()
	for frame in 360:
		var started = Time.get_ticks_usec()
		if run.state == "choice": run.choose(0)
		run.tick(1.0 / 60.0, Vector2.from_angle(frame * .035) * .4)
		layer.sync(1.0 / 60.0)
		await process_frame
		await RenderingServer.frame_post_draw
		if frame >= 60:
			frame_times.append((Time.get_ticks_usec() - started) / 1000.0)
			peak_shots = maxi(peak_shots, run.shots.size())
			peak_numbers = maxi(peak_numbers, run.damage_numbers.size())
			peak_loot = maxi(peak_loot, run.loot.size())
			peak_smoke = maxi(peak_smoke, run.smoke.size())
	frame_times.sort()
	print("ROGUE_BARRAGE_CAVE=", JSON.stringify({"kills":run.kills, "peak_friendly_shots":peak_shots,
		"peak_damage_numbers":peak_numbers, "peak_loot_groups":peak_loot, "peak_smoke":peak_smoke, "frame_p95_ms":frame_times[285]}))
	check(run.kills >= 20 and peak_shots >= 19 and peak_numbers >= 15 and peak_loot >= 10, "late cave sustains dense real attacks, damage and drops")
	if run.cat_gunner_feedback: check(peak_smoke >= 20, "the preview produces a dense smoke trail in live play")
	layer.queue_free()
	await process_frame

func changed_pixels(before: Image, after: Image, area: Rect2i) -> int:
	var count = 0
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var a = before.get_pixel(x, y)
			var b = after.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > .3: count += 1
	return count
