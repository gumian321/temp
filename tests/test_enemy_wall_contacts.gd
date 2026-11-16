extends "res://tests/test_enemy_wall_motion.gd"

# Real chipped contours that oscillated under identical movement every tick.
# Include the starting chamber, its annex, and distant positive/negative cells.
const CONTACTS = [
	[Vector2(-367.8566,198.7605),Vector2(.658979,-.752162),15.0],
	[Vector2(-359.2899,188.9824),Vector2(.658979,-.752162),28.0],
	[Vector2(504.7891,26.76775),Vector2(.942883,.333125),28.0],
	[Vector2(-1391.633,4438.783),Vector2(.769231,-.638971),28.0],
	[Vector2(-1199.297,4971.357),Vector2(.740942,.671569),28.0],
	[Vector2(1723.522,132.566),Vector2(.634012,-.773324),15.0],
	[Vector2(1731.764,122.5128),Vector2(.634012,-.773324),28.0],
]

func execute():
	var db = DB.new()
	for native in [false,true]:
		var world = World.new(); world.reset_cave(true); world.use_native_sweep = native
		if native: check(world.native_available,"Native collision backend is exercised alongside the script backend")
		var body = Body.new(db); body.terrain = world
		var battle = Battle.new(db,body); battle.drones.clear()
		for fps in [30,60,120]:
			for index in CONTACTS.size():
				var sample: Array = CONTACTS[index]
				var start: Vector2 = sample[0]; var outward: Vector2 = Vector2(sample[1]).normalized(); var radius: float = sample[2]
				battle.enemies.clear()
				var e = battle.spawn(db.pool["250"],start)
				e.position = start; e.ground_previous = start; e.radius = radius; e.ground_radius = radius; e.warp = 0
				battle.refresh_spatial()
				var clear = not world.blocked(e.position,radius); var tail: Array[Vector2] = []
				var worst_step = 0.0; var reverse_steps = 0
				for frame in fps * 4:
					var before: Vector2 = e.position
					battle.move_actor(e,before-outward*144.0/fps)
					battle.refresh_spatial_positions()
					clear = clear and not world.blocked(e.position,radius)
					if frame >= fps * 3:
						tail.append(e.position); worst_step = maxf(worst_step,before.distance_to(e.position))
						if (Vector2(e.position)-before).dot(-outward) < -.002: reverse_steps += 1
				var spread = 0.0
				for point in tail: spread = maxf(spread,point.distance_to(tail[0]))
				var label = "contact %d, %d FPS, %s" % [index,fps,"native" if native else "script"]
				check(clear and spread < .002 and worst_step < .002 and reverse_steps == 0,"Fixed wall pressure settles without positional oscillation: " + label)
				var stopped: Vector2 = e.position
				battle.move_actor(e,stopped+outward*4.0)
				check(Vector2(e.position).distance_to(stopped+outward*4.0) < .002 and not world.blocked(e.position,radius),"Turning away from the corner moves immediately: " + label)
				measurements.append({"case":index,"fps":fps,"native":native,"tail_spread_px":spread,"maximum_tail_step_px":worst_step,"reverse_steps":reverse_steps,"clear":clear})
	var report = {"passed":checks.all(func(c): return c.passed),"checks":checks,"measurements":measurements,"scope":"Four seconds of identical pressure through the production actor and spatial collision path, then immediate release."}
	FileAccess.open("res://artifacts/enemy-wall-contacts-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report)); quit(0 if report.passed else 1)
