extends SceneTree

const Run = preload("res://scripts/rogue/rogue_run.gd")
const Boss = preload("res://scripts/rogue/rogue_boss.gd")

var checks = 0
var failures = 0

func _initialize():
	call_deferred("verify")

func check(ok: bool, description: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", description)

func fixture(in_cave: bool = false) -> Run:
	var run = Run.new()
	run.start(4321, "centipede", in_cave)
	run.spawn_credit = -1000.0
	return run

func victim(run: Run, at: Vector2) -> Dictionary:
	run.spawn_enemy("grunt")
	var enemy: Dictionary = run.enemies[-1]
	enemy.pos = at
	enemy.hp = 1000.0
	enemy.max_hp = 1000.0
	run._rebuild_grid()
	return enemy

func verify():
	check_chain()
	check_terminal_arc()
	check_death_arc()
	check_point_blank()
	check_swept_order()
	check_ricochet()
	check_acid_and_spore()
	check_hostile()
	check_walls()
	check_bent_path()
	print("ROGUE_TRAJECTORY_CHECKS=", checks, " PASSED=", failures == 0)
	quit(0 if failures == 0 else 1)

func check_chain():
	var run = fixture()
	var first = victim(run, Vector2(180, 0))
	var next = victim(run, Vector2(310, 55))
	run._cast_chain(1, 2, 16.0)
	check(run.shots.size() == 1 and run.damage_numbers.is_empty(), "chain launch creates just the first electric projectile")
	run._update_shots(.05)
	check(run.shots.size() == 1 and run.shots[0].pos.x > 40.0 and first.hp == first.max_hp and next.hp == next.max_hp,
		"electric projectile travels before either hit")
	run._update_shots(.13)
	check(first.hp < first.max_hp and next.hp == next.max_hp and run.damage_numbers.size() == 1, "first contact damages only the first target")
	check(run.shots.size() == 1 and run.shots[0].origin == run.effects[0].pos and run.shots[0].travel == 0.0,
		"next hop starts at the actual point of contact")
	run._update_shots(.04)
	check(next.hp == next.max_hp and run.shots.size() == 1 and run.shots[0].travel > 40.0, "the second hop has its own flight")
	run._update_shots(.18)
	check(next.hp < next.max_hp and run.shots.is_empty(), "second hit waits for its projectile")

func check_terminal_arc():
	var run = fixture()
	run.build = {"chain": 4}
	var target = victim(run, Vector2(200, 0))
	run._cast_chain(3, 8, 34.0)
	run._update_shots(.05)
	check(target.hp == target.max_hp and run.effects.is_empty(), "a final arc burst waits for contact")
	run._update_shots(.15)
	check(run.shots.is_empty() and run.effects[-1].kind == "burst"
		and run.effects[-1].pos == run.impact_trails[0].points[0], "a max-rank arc bursts at its last reached target")

func check_death_arc():
	var run = fixture()
	run.build = {"chain": 4}
	var first = victim(run, Vector2(70, 0))
	var next = victim(run, Vector2(220, 0))
	first.conduct = 2.0
	first.hp = 0.0
	run._cleanup_deaths()
	check(run.shots.size() == 1 and run.shots[0].pos == first.pos and next.hp == next.max_hp,
		"conductive kills fire a projectile from the defeated enemy")
	run._update_shots(.17)
	check(next.hp < next.max_hp, "the death arc deals damage only after moving")

func check_point_blank():
	var run = fixture()
	var close = victim(run, Vector2(6, 0))
	run.tick(.016, Vector2.ZERO, false, Vector2.RIGHT)
	check(run.shots.size() == 1 and run.shots[0].travel == 0.0 and close.hp == close.max_hp,
		"a point-blank shot has a launch frame before impact")
	run.tick(.016, Vector2.ZERO, false, Vector2.RIGHT)
	check(close.hp < close.max_hp and run.impact_trails.size() == 1 and run.impact_trails[0].points[0].x > 0.0,
		"point-blank collision follows actual motion and leaves a trace")

func check_swept_order():
	var run = fixture()
	var farther = victim(run, Vector2(65, 0))
	var nearer = victim(run, Vector2(220, 0))
	run.projectile(Vector2(300, 0), Vector2.LEFT * 1600.0, 18.0, "neutral", 0, 1.0, false, "core")
	run._update_shots(.18)
	check(nearer.hp < nearer.max_hp and farther.hp == farther.max_hp, "limited pierce hits the nearest contact even when traveling left")
	var contact: Vector2 = run.effects[0].pos
	check(contact.x > nearer.pos.x and run.impact_trails[0].points[0] == contact,
		"the hit effect and the stopped trail end at the entry point of the sweep")

func check_ricochet():
	var run = fixture()
	run.contracts.vow_ricochet = true
	var first = victim(run, Vector2(130, 0))
	var next = victim(run, Vector2(210, 90))
	run.projectile(Vector2.ZERO, Vector2.RIGHT * 800.0, 30.0, "blade", 0, 1.0, false, "lance")
	run._update_shots(.20)
	var contact: Vector2 = run.effects[0].pos
	check(first.hp < first.max_hp and next.hp == next.max_hp and run.shots[0].origin == contact
		and run.impact_trails[0].points[0] == contact, "a ricochet turns at contact and retains the incoming path")
	run._update_shots(.05)
	check(run.shots[0].pos.y > 15.0 and next.hp == next.max_hp, "the outgoing ricochet flies before the next hit")
	run._update_shots(.20)
	check(next.hp < next.max_hp and run.shots.is_empty(), "the ricochet hits on arrival")

func check_acid_and_spore():
	var run = fixture()
	var target = victim(run, Vector2(220, 0))
	run._cast_pool(1)
	target.pos = Vector2(300, 115)
	run._rebuild_grid()
	run._update_shots(.22)
	check(run.shots.size() == 1 and run.shots[0].travel > 110.0 and run.zones.is_empty(),
		"the acid seed travels before it can create a pool")
	run._update_shots(.25)
	check(run.shots.is_empty() and run.zones.size() == 1 and run.zones[0].pos == Vector2(220, 0)
		and target.hp == target.max_hp, "the pool forms at the landing point even if the target moves")

	run = fixture()
	run.build = {"spore": 3}
	target = victim(run, Vector2(200, 0))
	run.projectile(Vector2.ZERO, Vector2.RIGHT * 500.0, 30.0, "plague", 0, 1.0, false, "spore")
	run._update_shots(.12)
	check(run.effects.is_empty() and run.zones.is_empty() and target.hp == target.max_hp, "a spore does not explode in flight")
	run._update_shots(.32)
	var contact: Vector2 = run.impact_trails[0].points[0]
	check(target.hp < target.max_hp and run.effects[-1].pos == contact and run.zones[0].pos == contact,
		"the spore blast and its residue originate at impact")

func check_hostile():
	var run = fixture()
	run.hostile_shot(Vector2(-200, 0), Vector2.RIGHT * 400.0, 20.0)
	run._update_shots(.15)
	check(run.hp == 100.0 and run.enemy_shots[0].pos.x == -140.0, "a hostile dart moves before it can damage the player")
	run._update_shots(.40)
	check(run.hp == 80.0 and run.enemy_shots.is_empty() and is_equal_approx(run.impact_trails[0].points[0].x, -19.0),
		"a hostile dart damages at the player collision boundary")

	run = fixture()
	var boss = Boss.create(2, Vector2(-210, 0), 480.0, 123)
	run.enemies.append(boss)
	Boss.resolve(run, {"owner": boss.uid, "pos": Vector2(140, 0), "radius": 85.0, "kind": "pool"})
	run.lob_hostile(boss.pos, Vector2(120, 0), "enemy_egg", 30.0, 0.0)
	run._update_shots(.30)
	check(run.enemy_shots.size() == 2 and run.zones.is_empty() and run.nests.is_empty(),
		"boss projectiles remain in flight without creating ground hazards")
	run._update_shots(.55)
	check(run.enemy_shots.is_empty() and run.zones.size() == 1 and run.zones[0].pos == Vector2(140, 0)
		and run.nests.size() == 1 and run.nests[0].pos == Vector2(120, 0), "boss hazards appear where the projectiles land")
	run._update_nests(.50)
	check(run.nests[0].hp == 38.0, "player proximity does not invisibly damage a nest")
	run._update_attacks(0.0)
	run._update_shots(.25)
	check(run.nests[0].hp < 38.0 and run.effects[-1].pos.x < 120.0, "the core cannon aims at and physically hits the nearby nest")

func check_walls():
	var run = fixture(true)
	var seed_shot = run.projectile(Vector2.ZERO, Vector2.RIGHT * 1800.0, 0.0, "plague", 0, 1.6, false, "acid")
	seed_shot.goal = Vector2(670, 0)
	seed_shot.pool_rank = 1
	run.lob_hostile(Vector2.ZERO, seed_shot.goal, "enemy_pool", 85.0, 20.0)
	run._update_shots(1.5)
	check(run.zones.is_empty() and run.shots.is_empty() and run.enemy_shots.is_empty(), "stone blocks both pool projectiles before they land")
	check(run.impact_trails.size() == 2 and run.impact_trails.all(func(trace): return trace.points[0].x < 670.0),
		"wall impact trails stop on the near side")

func check_bent_path():
	var shot = Run.Trajectory.create(Vector2.ZERO, Vector2.DOWN, 1.0, 110.0, 0.0, true)
	Run.Trajectory.record(shot, Vector2(0, 60))
	Run.Trajectory.record(shot, Vector2(60, 60))
	var points = Run.Trajectory.trail_points(shot)
	check(points == PackedVector2Array([Vector2(60, 60), Vector2(0, 60), Vector2(0, 10)]),
		"a curved tail follows both traversed segments and is clipped by path length")
