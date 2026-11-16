extends SceneTree

const Run = preload("res://scripts/rogue/rogue_run.gd")
const Boss = preload("res://scripts/rogue/rogue_boss.gd")
const Balance = preload("res://scripts/rogue/rogue_balance.gd")
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")

var checks = 0
var failures = 0

func _initialize():
	call_deferred("verify")

func check(ok: bool, message: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func verify():
	check_growth()
	check_mixed_waves()
	check_spawn_budget()
	check_cave_entrances()
	check_guard_charge()
	check_shooter_fan()
	check_expedition_single_shot()
	check_boss_armor()
	check_recovery()
	check_power_limit()
	print("ROGUE_PRESSURE_CHECKS=", checks, " PASSED=", failures == 0)
	quit(1 if failures else 0)

func check_growth():
	check(is_equal_approx(Balance.maturity(0.0), .4) and is_equal_approx(Balance.maturity(240.0), .7)
		and is_equal_approx(Balance.maturity(480.0), 1.0), "enemy maturation ramps from 40% to full at eight minutes")
	check(Balance.ordinary_experience_scale(1500.0) == 1.0 and Balance.ordinary_experience_scale(1800.0) > 1.0,
		"the XP bonus begins only after the twenty-fifth minute")
	check(Balance.pressure_ramp(59.99) == 0.0 and is_equal_approx(Balance.pressure_ramp(90.0), .50)
		and Balance.pressure_ramp(120.0) == 1.0, "the opening builds up gradually from 1:00 to 2:00")
	check(Balance.spawn_rate(120.0) > Balance.spawn_rate(60.0) * 1.7
		and Balance.swarm_limit(120.0) > Balance.swarm_limit(60.0) * 1.8,
		"wave supply and density increase materially during the second minute")
	var run = Run.new()
	run.start(610, "centipede", false)
	for kind in ["grunt", "runner", "shooter", "elite", "guard"]:
		var prior_hp = 0.0
		var prior_damage = 0.0
		for time in [300.0, 480.0, 720.0, 1200.0, 1800.0]:
			run.elapsed = time
			var enemy = run.spawn_enemy(kind)
			check(enemy.max_hp > prior_hp and enemy.damage >= prior_damage, kind + " gets tougher as the run advances")
			prior_hp = enemy.max_hp
			prior_damage = enemy.damage
	var guard = run.spawn_enemy("guard")
	var grunt = run.spawn_enemy("grunt")
	check(guard.max_hp > grunt.max_hp * 5.0, "heavy armor creates a sustained target amid trash")
	var early = Boss.create(3, Vector2.ZERO, 1200.0, 6000)
	var endless = Boss.create(0, Vector2.ZERO, 1300.0, 6001, true)
	var later = Boss.create(1, Vector2.ZERO, 1800.0, 6002, true)
	check(early.max_hp == Boss.BASE_HEALTH[-1] and endless.max_hp > early.max_hp
		and later.max_hp > endless.max_hp and later.damage > endless.damage,
		"changing endless boss species cannot reset its health to an early tier")

func check_mixed_waves():
	var quotas = {Run.GUARD_START - .01: 0, 90.0: 1, 480.0: 4, 1200.0: 11}
	for time in quotas:
		var run = Run.new()
		run.start(611, "centipede", false)
		run.elapsed = time
		run.boss_index = Boss.SCHEDULE.size()
		run.next_elite = INF
		for i in 60: run._update_director(.05)
		var guards = run.enemies.filter(func(enemy): return enemy.kind == "guard").size()
		var grunts = run.enemies.filter(func(enemy): return enemy.kind == "grunt").size()
		check(guards == quotas[time], "mixed wave reaches its time-based armor quota at %.2f" % time)
		check(grunts > run.enemies.size() / 2 and run.metric.outside_spawns == run.metric.spawned,
			"the wave is still mostly ordinary enemies and enters from offscreen in open terrain")

func check_spawn_budget():
	var run = Run.new()
	run.start(614, "centipede", false)
	run.boss_index = Boss.SCHEDULE.size()
	run.next_elite = INF
	run.elapsed = 300.0
	for i in 200:
		run.enemies.clear()
		run._update_director(.05)
	check(run.metric.spawned == floori(Balance.spawn_rate(300.0) * 10.0), "immediately clearing the floor cannot accelerate enemy supply")
	run.boss = Boss.create(1, Vector2(210, 0), 300.0, 9090)
	run.spawn_credit = 0.0
	var spawned_before = int(run.metric.spawned)
	for i in 200:
		run.enemies.clear()
		run._update_director(.05)
	check(int(run.metric.spawned) - spawned_before == floori(Balance.spawn_rate(300.0) * Balance.boss_reinforcement_fraction(300.0) * 10.0),
		"the sealed boss arena throttles new reinforcements")

func check_cave_entrances():
	var run = Run.new()
	run.start(555)
	run.elapsed = 120.0
	var lanes = {}
	for i in 48:
		var enemy = run.spawn_enemy("", true, 1.0)
		if enemy.is_empty(): continue
		var offset: Vector2 = enemy.pos - run.pos
		check(offset.length() >= 150.0 and not run.cave.wall_blocked(enemy.pos, enemy.radius),
			"a cave arrival keeps a buffer and fits the cave")
		check(run.line_clear(run.pos, enemy.pos) and enemy.emerging == .75, "the arrival uses a passable lane with an emergence tell")
		lanes[floori(fposmod(offset.angle(), TAU) / (TAU / 8))] = true
	check(lanes.size() >= 2 and run.enemies.size() >= 35, "waves can reach the opening chamber from several directions")
	run.enemies.clear()
	run.next_elite = INF
	run.boss_index = Boss.SCHEDULE.size()
	for i in 100: run._update_director(.05)
	check(run.enemies.filter(func(enemy): return run.pos.distance_squared_to(enemy.pos) < 310.0 * 310.0).size() <= 18,
		"the director cannot crowd the player with unlimited short-range arrivals")

func check_boss_armor():
	var run = Run.new()
	run.start(616, "centipede", false)
	var boss = Boss.create(2, Vector2(260, 0), 480.0, 9090)
	run.boss = boss
	run.enemies.append(boss)
	boss.attack_clock = 0.0
	Boss.step(run, boss, .01)
	var before: float = boss.hp
	run.deal(boss, 100.0, "dot", false)
	check(run.warnings.size() == 4 and boss.windup > 0.0 and boss.recover == 0.0
		and is_equal_approx(before - boss.hp, 68.0), "armor remains closed while the boss telegraphs")
	Boss.step(run, boss, .96)
	run._update_warnings(.96)
	check(run.enemy_shots.size() == 1 and run.zones.is_empty() and boss.recover == 0.0,
		"the first poison orb flies before the last orb is released or armor opens")
	Boss.step(run, boss, .50)
	run._update_warnings(.50)
	before = boss.hp
	run.deal(boss, 100.0, "dot", false)
	check(run.enemy_shots.size() == 4 and boss.recover == Boss.OPEN_ARMOR_TIME
		and is_equal_approx(before - boss.hp, 135.0), "the weak point opens after the last release")
	Boss.step(run, boss, Boss.OPEN_ARMOR_TIME + .01)
	check(is_equal_approx(Boss.damage_multiplier(boss), .68), "the weak point closes after recovery")

func check_recovery():
	var run = Run.new()
	run.start(615, "centipede", false)
	run.elapsed = 400.0
	run.build = {"hunter":4, "mark":4, "magnet":4, "vitality":4}
	run.hp = 40.0
	run.cooldown.hunter = .60
	run._reward_marked_kill()
	check(run.hp == 42.0 and run.cooldown.hunter == .1, "a marked kill can heal and accelerate hunters once")
	run.cooldown.hunter = .60
	for i in 20: run._reward_marked_kill()
	check(run.hp == 42.0 and run.cooldown.hunter == .60, "a crowd of marked deaths cannot stack recovery or repeatedly reset attack cooldown")
	run.elapsed += 2.0
	run._reward_marked_kill()
	check(run.hp == 42.0 and run.cooldown.hunter == .1, "the attack proc returns before healing does")
	run.elapsed += 2.0
	run._reward_marked_kill()
	check(run.hp == 44.0, "healing returns after its four-second interval")
	for i in 500: run._drop_recovery({"kind":"grunt", "pos":Vector2(200, 0)})
	check(run.loot.size() == 1 and run.loot[0].kind == "heal", "ordinary recovery drops are capped by time even during mass kills")
	run._update_loot(.50)
	check(run.hp == 44.0 and run.loot.size() == 1 and not run.loot[0].pull, "a large XP magnet cannot pull in a distant heal")
	run.pos = Vector2(155, 0)
	run._update_loot(.20)
	check(run.hp == 54.0 and run.loot.is_empty(), "moving to a recovery drop restores its actual value")
	run.spawn_credit = -1000.0
	run.boss_index = Boss.SCHEDULE.size()
	run.next_elite = INF
	run.hurt(20.0)
	var injured: float = run.hp
	run.tick(.1, Vector2.ZERO)
	check(run.hp == injured, "passive regen pauses after taking a hit")
	run.elapsed += 5.0
	run.tick(.1, Vector2.ZERO)
	check(is_equal_approx(run.hp, injured + .045), "rank-four regen resumes at 0.45 HP per second")
	run.hp = 0.0
	run._recover(40.0)
	check(run.hp == 0.0, "a lethal hit cannot be undone by healing in the same frame")
	run.state = "running"
	run.hp = 30.0
	run.open_choice("level")
	check(run.choices.has("feast") and run.choose(run.choices.find("feast")) and run.hp == 50.0,
		"a low-health level-up can spend the upgrade on an actual heal")
	run.hp = 30.0
	run.open_choice("level")
	check(not run.choices.has("feast"), "the recovery option cannot appear on every successive level-up")

func check_power_limit():
	var run = Run.new()
	run.start(616, "centipede", false)
	for i in Catalog.POWER_LIMIT:
		run.state = "choice"
		run.choices = ["power"]
		check(run.choose(0), "repeatable damage card works below the cap")
	check(is_equal_approx(run.power, 1.24), "repeatable damage stops at 24 percent")
	for id in ["chain", "orb", "lance", "blade", "conductor", "static", "critical", "hemorrhage", "haste", "magnet"]:
		run.build[id] = 4
	run.open_choice("level")
	check(not run.choices.has("power") and run.choices.has("ore") and run.choose(run.choices.find("ore")) and run.currency == 8,
		"later rewards offer usable ore instead of an exhausted damage card")

func check_guard_charge():
	var run = Run.new()
	run.start(612, "centipede", false)
	run.elapsed = 480.0
	var guard = run.spawn_enemy("guard")
	guard.pos = Vector2(200, 0)
	guard.attack_clock = 0.0
	var initial_hp: float = guard.hp
	run.deal(guard, 100.0, "dot", false)
	check(is_equal_approx(initial_hp - guard.hp, 62.0), "the shell absorbs part of incoming damage")
	run._move_enemies(.016)
	check(guard.windup and run.warnings.size() == 1 and run.warnings[0].kind == "charge", "armor charges along a visible warning lane")
	run._update_warnings(.80)
	check(guard.charge == 0.0 and run.hp == 100.0, "a guard deals no damage during the warning")
	run.pos = Vector2(0, 115)
	run._update_warnings(.03)
	run._move_enemies(.6)
	check(run.hp == 100.0 and guard.recover > 1.0 and not guard.windup, "sidestepping the locked lane avoids the charge and leaves a recovery window")
	initial_hp = guard.hp
	run.deal(guard, 100.0, "dot", false)
	check(is_equal_approx(initial_hp - guard.hp, 130.0), "recovery exposes the weak point")
	guard.pos = Vector2(200, 0)
	run.pos = Vector2.ZERO
	run.warn("charge", guard.pos, Vector2(-70, 0), 62.0, .82, guard.uid)
	run._update_warnings(.84)
	run._move_enemies(.55)
	check(run.hp < 80.0 and guard.charge_hit, "standing in the warning lane takes the real charge damage")

func check_shooter_fan():
	var run = Run.new()
	run.start(613, "centipede", false)
	run.elapsed = 720.0
	run.uid = 1
	var shooter = run.spawn_enemy("shooter")
	shooter.pos = Vector2(230, 0)
	shooter.shoot_cd = 0.0
	var second = run.spawn_enemy("shooter")
	second.pos = Vector2(-225, 0)
	second.shoot_cd = 0.0
	run._move_enemies(.016)
	check(run.warnings.size() == 1 and run.warnings[0].count == 3, "the first ranged fan telegraphs all three trajectories")
	check(second.shoot_cd <= 0.0, "another ready shooter waits for the staggered warning slot")
	run._update_warnings(.74)
	check(run.enemy_shots.is_empty(), "the volley waits for its warning")
	run._update_warnings(.03)
	check(run.enemy_shots.size() == 3 and run.enemy_shots[0].velocity.y * run.enemy_shots[-1].velocity.y < 0,
		"the real volley follows a spread")

func check_expedition_single_shot():
	var run = Run.new()
	run.start(613, "centipede", true, null, true)
	var shooter = run.spawn_enemy("shooter", false, 0.0, true, Vector2(230, 0))
	shooter.emerging = 0.0
	shooter.shoot_cd = 0.0
	run._move_enemies(.016)
	check(run.warnings.size() == 1 and run.warnings[0].count == 1 and not run.warnings[0].show_warning,
		"a stage shooter schedules its single shot without a visible warning")
	if run.warnings.is_empty(): return
	var target: Vector2 = run.warnings[0].end
	run._update_warnings(.69)
	check(run.enemy_shots.is_empty(), "the single shot keeps its windup")
	shooter.pos += Vector2(0, 12)
	run.pos += Vector2(0, 85)
	run._update_warnings(.02)
	check(run.enemy_shots.size() == 1 and run.warnings.is_empty()
		and run.enemy_shots[0].pos.is_equal_approx(shooter.pos)
		and Vector2(run.enemy_shots[0].velocity).normalized().is_equal_approx(Vector2(shooter.pos).direction_to(target)),
		"the projectile leaves the moving shooter and keeps its locked target")
	run.enemy_shots.clear()
	run.warn("shot", shooter.pos, run.pos, 18.0, .70, shooter.uid, 0.0, 1)
	shooter.hp = 0.0
	run._update_warnings(.72)
	check(run.enemy_shots.is_empty() and run.warnings.is_empty(), "a dead shooter cancels its pending single shot")
	run.warn("shot", shooter.pos, run.pos, 18.0, .76, shooter.uid, 0.0, 3)
	check(run.warnings[0].show_warning, "a three-projectile stage volley keeps its warning")
