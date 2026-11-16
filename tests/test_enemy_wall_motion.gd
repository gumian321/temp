extends SceneTree

const World = preload("res://scripts/cave_world.gd")
const DB = preload("res://scripts/source_db.gd")
const Body = preload("res://scripts/chain_centipede.gd")
const Battle = preload("res://scripts/combat.gd")
const Encounters = preload("res://scripts/encounter_director.gd")
const Knockback = preload("res://scripts/knockback.gd")
var checks: Array = []
var measurements: Array = []

class SealedWall extends World:
	func original_solid(cell: Vector2i) -> bool: return cell.x >= 0
	func nearby(_area: Rect2) -> Array: return []

class DetourWall extends SealedWall:
	func original_solid(cell: Vector2i) -> bool: return cell.x >= 0 and cell.x <= 2 and absi(cell.y) < 7

class PendingWall extends SealedWall:
	func prepare_navigation(_data: Dictionary, _origin: Vector2, _target: Vector2, _margin: int) -> bool: return false

class PendingCorner extends PendingWall:
	func original_solid(cell: Vector2i) -> bool:
		return cell.x >= 0 and cell.x <= 2 and cell.y >= -1 and cell.y <= 0

class OffsetTunnel extends PendingWall:
	func original_solid(cell: Vector2i) -> bool: return cell.y < -2 or cell.y > 1

class DoglegTunnel extends World:
	const OPEN = [
		Rect2i(-10,-3,9,6), Rect2i(-4,-2,10,4), Rect2i(2,-2,4,12),
		Rect2i(2,6,13,4), Rect2i(10,4,26,8),
	]
	func original_solid(cell: Vector2i) -> bool:
		for room in OPEN:
			if room.has_point(cell): return false
		return true
	func nearby(_area: Rect2) -> Array: return []

class EncounterSession extends RefCounted:
	var combat
	var player
	var db

func _initialize(): call_deferred("execute")

func check(ok: bool, label: String):
	checks.append({"name": label, "passed": ok})
	if not ok: printerr("FAIL: ", label)

func fixture(db, world, kind: String, start: Vector2, target: Vector2) -> Dictionary:
	var body = Body.new(db); body.terrain = world; body.head = target; body.refresh_positions()
	body.parts[0].hp = 1e9
	var battle = Battle.new(db, body)
	var e = battle.spawn(db.pool["250"], start)
	e.kind = kind; e.position = start; e.ground_previous = start; e.radius = 22.0; e.ground_radius = 22.0
	e.angle = PI / 2; e.warp = 0; e.guns = []; e.components = []; e.stop_distance = 0
	e.unit = e.unit.duplicate(true); e.unit.isDisableIfFar = false
	e.movement = {"enginePower": 3.0, "rotEngineModifier": 120.0}
	return {"body": body, "battle": battle, "actor": e}

func hold_route(setup: Dictionary, world):
	var e: Dictionary = setup.actor
	e.cave_path = PackedVector2Array(); e.cave_visible = false; e.cave_no_route = true
	e.cave_revision = world.revision; e.cave_radius = e.radius; e.cave_target = setup.body.head; e.cave_until = 100000

func check_dogleg(db, fps: int, count: int, run_ahead: bool = false):
	var world = DoglegTunnel.new(); world.reset_cave(true)
	var start = Vector2(-120,0)
	var goal = Vector2(340,192)
	var radius = 38.0
	check(world.clear_segment(start,Vector2(96,0),radius) and world.clear_segment(Vector2(96,0),Vector2(96,192),radius)
		and world.clear_segment(Vector2(96,192),goal,radius) and not world.clear_segment(start,goal,radius),
		"An independently swept route exists through both narrow corners")
	var setup = fixture(db,world,"AISwarmingUnit",start,goal)
	var actor: Dictionary = setup.actor
	actor.radius = radius; actor.ground_radius = radius
	var swarm = [actor]
	for i in range(1,count):
		var at = start + Vector2(-(i%3)*7, (i%4)*7-10)
		var peer: Dictionary = setup.battle.spawn(db.pool["250"],at)
		peer.radius = radius; peer.ground_radius = radius
		peer.components = []; peer.guns = []; peer.warp = 0
		peer.angle = PI; peer.stop_distance = 0.0
		swarm.append(peer)
	var safe = true
	var arrived: Dictionary = {}
	var elapsed = 0.0
	for frame in fps * 15:
		elapsed = float(frame) / fps
		var offset = Vector2(34 * sin(elapsed * 3.18), 29 * sin(elapsed * 4.02))
		if run_ahead: offset = Vector2(clampf((elapsed - .75) * 180.0, 0.0, 370.0), 0.0)
		setup.body.head = goal + offset
		setup.body.refresh_positions()
		setup.battle.step(1.0/fps,setup.body.head,false,false)
		for peer in swarm:
			safe = safe and not world.blocked(peer.position,radius)
			if peer.position.distance_to(setup.body.head) < 42: arrived[peer.uid] = true
		if arrived.size() == count: break
	var jobs: int = world.next_local_chase_id-1
	measurements.append({"dogleg_fps":fps,"enemies":count,"arrived":arrived.size(),"seconds":elapsed,"local_searches":jobs,"runs_ahead":run_ahead})
	check(safe and arrived.size() == count,"Full pursuit crosses both narrow turns behind a moving player (%d enemies at %d FPS, runs ahead: %s)"%[count,fps,run_ahead])
	if count > 1: check(jobs > 0 and jobs < count,"The swarm shares swept routes and checks each connector")

func check_rejected_coarse_leg(db):
	var world = DoglegTunnel.new(); world.reset_cave(true)
	var start = Vector2(-120,0)
	var goal = Vector2(740,192)
	var radius = 38.0
	var setup = fixture(db,world,"AISwarmingUnit",start,goal)
	var actor: Dictionary = setup.actor
	actor.radius = radius; actor.ground_radius = radius
	var false_exit = Vector2(168,192)
	hold_route(setup,world)
	actor.cave_path = PackedVector2Array([false_exit,Vector2(340,192)])
	actor.cave_no_route = false
	check(not world.blocked(false_exit,radius) and not world.clear_segment(start,false_exit,radius),
		"A coarse edge can be blocked even when both of its endpoints fit")
	setup.battle.step(1.0/60,goal,false,false)
	check(actor.position == start and actor.has("cave_local_search"),"Rejected coarse edge triggers local repair before the actor pushes against rock")
	var safe = true
	for frame in 60 * 12:
		setup.battle.step(1.0/60,goal,false,false)
		safe = safe and not world.blocked(actor.position,radius)
		if actor.position.x > 310: break
	check(safe and actor.position.x > 310,"Local repair reconnects to a later waypoint even with a distant player")

func check_wide_ranged_corner(db):
	var world = World.new()
	world.reset_cave(true)
	var scout = Body.new(db)
	scout.configure_character("centipede")
	scout.terrain = world
	scout.history = world.initial_trail(scout.head, scout.facing)
	var route = [Vector2(270, 0), Vector2(740, 0), Vector2(1030, 0), Vector2(700, 10), Vector2(290, 0), Vector2(0, -120)]
	var waypoint = 0
	var last_turn = 0
	for tick in 1800:
		if scout.head.distance_to(route[waypoint]) < 50 or tick - last_turn > 450:
			waypoint = (waypoint + 1) % route.size()
			last_turn = tick
		scout.step(1.0 / 30, scout.head.direction_to(route[waypoint]), false)
		world.events.clear()
		world.loot_events.clear()

	var body = Body.new(db)
	body.terrain = world
	body.head = Vector2(1030, 0)
	body.refresh_positions()
	body.parts[0].hp = 1e9
	var battle = Battle.new(db, body)
	battle.rng.seed = 31
	battle.heat = 1.18
	var enemy = battle.spawn(db.pool["277"], Vector2(1080, 312))
	enemy.warp = 0.0
	var origin: Vector2 = enemy.position
	enemy.angle = origin.direction_to(body.head).angle()
	for tick in 90:
		battle.step(1.0 / 30, body.head, false, false)
	check(enemy.position == origin and battle.shot_serial > 0, "The full-size ranged ship holds its firing position when it sees the player")

	body.head = Vector2(740, 0)
	body.refresh_positions()
	check(not world.ray_clear(origin, body.head), "The recorded cave corner hides the player from the ranged ship")
	var previous_shots = battle.shot_serial
	var clear = true
	for tick in 360:
		battle.step(1.0 / 30, body.head, false, false)
		clear = clear and not world.blocked(enemy.position, enemy.ground_radius)
		if battle.shot_serial > previous_shots: break
	check(clear and origin.distance_to(enemy.position) > 48 and world.ray_clear(enemy.position, body.head) and battle.shot_serial > previous_shots,
		"The full-size ship crosses the tight passage and resumes fire after the player rounds the corner")

func execute():
	var db = DB.new()
	for fps in [30, 60, 120]:
		for kind in ["AISwarmingUnit", "AIFollowingUnit", "AIPatrolUnit"]:
			var world = SealedWall.new(); world.reset_cave(true)
			var setup = fixture(db, world, kind, Vector2(-30, 12), Vector2(180, 12))
			var e: Dictionary = setup.actor
			hold_route(setup, world)
			e.guns = [{"id": db.named("Core_Gun_Gatling").id, "cooldown": 10.0, "angle": 0.0}]
			var start: Vector2 = e.position; var heading: float = e.angle
			var max_drift = 0.0; var max_turn = 0.0
			for frame in fps * 2:
				setup.battle.step(1.0 / fps, setup.body.head, false, false)
				max_drift = maxf(max_drift, start.distance_to(e.position))
				max_turn = maxf(max_turn, absf(angle_difference(heading, e.angle)))
			check(max_drift < .001 and max_turn < .001, "%s waits at a sealed wall without drifting or turning to zero at %d FPS" % [kind, fps])
			check(absf(e.guns[0].cooldown - 8.0) < .001 and absf(e.age - 2.0) < .001, "%s keeps combat timers running while waiting at %d FPS" % [kind, fps])
			measurements.append({"kind": kind, "fps": fps, "sealed_drift": max_drift, "sealed_turn": max_turn})
			Knockback.add_impulse(e, Vector2.LEFT, 2.0)
			setup.battle.step(1.0 / fps, setup.body.head, false, false)
			check(e.position.x < start.x - .5 and not world.blocked(e.position, e.radius) and e.angle == heading, "%s still accepts physical knockback while waiting at %d FPS" % [kind, fps])

			world = DetourWall.new(); world.reset_cave(true)
			setup = fixture(db, world, kind, Vector2(-100, 12), Vector2(220, 12)); e = setup.actor
			var safe = true; var waiting_still = true; var max_step = 0.0; var reached = false
			for frame in fps * 18:
				var before: Vector2 = e.position; var before_angle: float = e.angle
				setup.battle.step(1.0 / fps, setup.body.head, false, false)
				var moved = before.distance_to(e.position); max_step = maxf(max_step, moved)
				safe = safe and not world.blocked(e.position, e.radius)
				if not e.get("cave_visible", false) and e.get("cave_path", PackedVector2Array()).is_empty():
					waiting_still = waiting_still and moved < .001 and absf(angle_difference(before_angle, e.angle)) < .001
				if Vector2(e.position).distance_to(setup.body.head) < 30: reached = true; break
			check(waiting_still, "%s preserves position and heading while its first wall detour is being prepared at %d FPS" % [kind, fps])
			check(safe and reached and max_step <= 144.0 / fps + .01, "%s resumes and follows a clear wall detour without collision jumps at %d FPS" % [kind, fps])
			measurements.append({"kind": kind, "fps": fps, "detour_clear": safe, "reached": reached, "max_step": max_step, "remaining": Vector2(e.position).distance_to(setup.body.head)})

		for kind in ["charger", "broodmother", "hatchling", "treasure"]:
			var world = PendingWall.new(); world.reset_cave(true)
			var setup = fixture(db, world, "AISwarmingUnit", Vector2(-30, 12), Vector2(180, 12))
			var owner = EncounterSession.new(); owner.combat = setup.battle; owner.player = setup.body; owner.db = db
			setup.battle.encounters = Encounters.new(owner)
			var e: Dictionary = setup.actor
			e.encounter_type = kind; e.encounter_phase = "approach"; e.contact_left = 0.0; e.shot_left = 100.0
			hold_route(setup, world)
			var start: Vector2 = e.position; var heading: float = e.angle
			var stable = true
			for frame in fps:
				setup.battle.step(1.0 / fps, setup.body.head, false, false)
				stable = stable and start.distance_to(e.position) < .001 and absf(angle_difference(heading, e.angle)) < .001
			check(stable and e.encounter_phase == "approach", "%s special preserves its pose and phase while wall navigation is pending at %d FPS" % [kind, fps])

	var world = DetourWall.new(); world.reset_cave(true)
	var setup = fixture(db, world, "AIFollowingUnit", Vector2(-100, 12), Vector2(220, 12))
	var ranged: Dictionary = setup.actor
	ranged.movement.stoppingdDis = 11.0
	ranged.movement.runningAwayDistance = 8.0
	ranged.guns = [{"id": db.named("Core_Gun_Gatling").id, "cooldown": 0.0, "angle": 0.0}]
	var reached_sight = false
	var shot_through_wall = false
	for frame in 60 * 15:
		var before: int = setup.battle.shot_serial
		setup.battle.step(1.0 / 60, setup.body.head, false, false)
		var visible = world.ray_clear(ranged.position, setup.body.head)
		shot_through_wall = shot_through_wall or (not visible and setup.battle.shot_serial > before)
		if visible: reached_sight = true; break
	check(reached_sight and not shot_through_wall, "A ranged follower within stop and retreat distance takes the detour and holds fire until it has a line of sight")

	var corner = PendingCorner.new(); corner.reset_cave(true)
	var around = fixture(db, corner, "AISwarmingUnit", Vector2(-36, 12), Vector2(195, 12))
	var actor: Dictionary = around.actor
	actor.radius = 14.0; actor.ground_radius = 14.0
	var clear_path = true
	var crossed_lip = false
	for frame in 180:
		around.battle.step(1.0 / 60, around.body.head, false, false)
		clear_path = clear_path and not corner.blocked(actor.position, 14.0)
		crossed_lip = crossed_lip or actor.position.x > 36.0
	check(clear_path and crossed_lip, "A chase crosses a shallow wall corner using swept local legs while full A* is still pending")

	var tunnel = OffsetTunnel.new(); tunnel.reset_cave(true)
	var passage = fixture(db, tunnel, "AISwarmingUnit", Vector2(-120, 0), Vector2(240, 0))
	var wide: Dictionary = passage.actor
	wide.radius = 38.0; wide.ground_radius = 38.0
	clear_path = true
	for frame in 160:
		passage.battle.step(1.0 / 60, passage.body.head, false, false)
		clear_path = clear_path and not tunnel.blocked(wide.position, 38.0)
	check(clear_path and wide.position.x > 180.0, "A wide actor fits down a swept passage whose center is between the coarse grid rows")

	var long_route = {"cave_path": PackedVector2Array([Vector2(0, 0), Vector2(48, 0), Vector2(96, 0), Vector2(144, 0), Vector2(192, 0), Vector2(240, 0)]), "cave_radius": 38.0, "cave_target": Vector2(620, 0), "cave_revision": tunnel.revision, "cave_until": tunnel.nav_clock_ms - 100.0}
	tunnel.begin_navigation_frame()
	var attempts = tunnel.nav_serial
	var held_route = tunnel.chase_direction(Vector2(-120, 0), Vector2(800, 0), 38.0, long_route)
	check(held_route.x > .99 and tunnel.nav_serial == attempts, "A verified long route keeps moving when the far target shifts")

	var memory = {"cave_path": PackedVector2Array([Vector2(-35, 12)]), "cave_radius": 14.0, "cave_target": Vector2(195, 12), "cave_revision": corner.revision}
	corner.begin_navigation_frame()
	var plan_count = corner.nav_serial
	var stalled = corner.direction(Vector2(-35, 12), Vector2(195, 12), 14.0, memory)
	check(stalled.is_zero_approx() and memory.cave_no_route and corner.nav_serial == plan_count, "An exhausted partial path respects the retry cooldown")

	for short_route in [false,true]:
		var tight = PendingCorner.new(); tight.reset_cave(true)
		var start = Vector2(-13,38)
		var lip = Vector2(-13,40.5)
		var exit = Vector2(36,40.5)
		check(tight.clear_segment(start,lip,14.0) and tight.clear_segment(lip,exit,14.0) and not tight.clear_segment(start,exit,14.0),
			"The clipped corner requires reaching the lip before turning")
		var close_chase = fixture(db,tight,"AISwarmingUnit",start,exit)
		var mover: Dictionary = close_chase.actor
		mover.radius = 14.0; mover.ground_radius = 14.0
		if short_route:
			tight.follow_chase_steps(start,exit,14.0,mover,PackedVector2Array([lip,exit]))
		else:
			hold_route(close_chase,tight)
			mover.cave_path = PackedVector2Array([lip,exit])
			mover.cave_no_route = false
		close_chase.battle.step(1.0/30,exit,false,false)
		check(Vector2(mover.position).distance_to(lip)<.01,"A long tick lands at the swept corner before turning (local route: %s)"%short_route)
		var kept_clear = true
		for frame in 30:
			close_chase.battle.step(1.0/30,exit,false,false)
			kept_clear = kept_clear and not tight.blocked(mover.position,14.0)
			if Vector2(mover.position).distance_to(exit)<5.0:break
		check(kept_clear and Vector2(mover.position).distance_to(exit)<5.0,"Chase resumes after the corner without a wall collision (local route: %s)"%short_route)

	check_wide_ranged_corner(db)
	for fps in [30,60,120]:
		check_dogleg(db,fps,1 if fps!=60 else 12)
	check_dogleg(db,60,1,true)
	check_rejected_coarse_leg(db)

	var body = Body.new(db)
	var battle = Battle.new(db, body)
	var tank = battle.spawn(db.pool["255"], Vector2(-230, 0))
	var hull: float = body.parts[0].hp
	for frame in 60 * 3: battle.step(1.0 / 60, body.head, false, false)
	check(tank.position.distance_to(body.head) < 70.0 and body.parts[0].hp < hull, "The original unarmed tank closes inside its old stop range and bites")
	var report = {"passed": checks.all(func(c): return c.passed), "checks": checks, "measurements": measurements}
	FileAccess.open("res://artifacts/enemy-wall-motion-report.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify(report)); quit(0 if report.passed else 1)
