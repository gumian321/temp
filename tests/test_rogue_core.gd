extends SceneTree
const Run=preload("res://scripts/rogue/rogue_run.gd")
const Catalog=preload("res://scripts/rogue/rogue_catalog.gd")
const Boss=preload("res://scripts/rogue/rogue_boss.gd")
var checks:Array=[]

func check(ok:bool, text:String):
	checks.append(ok)
	if not ok:printerr("FAIL: ",text)

func _initialize():call_deferred("run_tests")

func prepared(family:String="storm"):
	var run=Run.new();run.start(4321,"centipede",false)
	run.equip_card(Catalog.STARTERS[family],1)
	return run

func victim(run, at:Vector2, health:float=10000):
	run.spawn_enemy();var result=run.enemies[-1];result.pos=at;result.hp=health;result.max_hp=health;result.kind="grunt";return result

func run_tests():
	var rng=RandomNumberGenerator.new();rng.seed=3981
	var build={"chain":4,"lance":2,"spore":1,"nest":1,"critical":4,"conductor":1,"mire":2,"vitality":1,"magnet":1,"stride":1}
	var legal=Catalog.legal(build,{"conductor":true})
	for i in 100:
		var offered=Catalog.offer(build,{"conductor":true},rng)
		check(offered.size()==3 and offered[0]!=offered[1] and offered[1]!=offered[2] and offered[0]!=offered[2],"three distinct choices")
		check(offered.all(func(id):return id in legal),"full slots only offer legal upgrades")
	var mastered={}
	for id in Catalog.CARDS:mastered[id]=4
	check(Catalog.offer(mastered,{},rng).size()==3,"fully mastered runs retain choices")
	var run=prepared();run.open_choice("level")
	var before=run.choices.duplicate();var original=run.build.duplicate()
	check(before[0]=="chain" and run.reroll() and run.rerolls==3 and run.choices[0]=="chain" and run.choices.slice(1).all(func(id):return id not in before),"reroll preserves the equipped guarantee and changes the other choices")
	var removed=run.choices[1]
	check(not run.banish(0) and run.banish(1) and run.banishes==2 and run.banished.has(removed) and removed not in run.choices and run.build==original,"banish cannot remove the installed guarantee")
	check(run.choose(0) and run.state=="running" and run.build!=original,"choice applies exactly once")
	check(not run.choose(0),"repeated confirmation cannot duplicate a reward")
	run.open_choice("level");check(run.skip() and run.skips==1 and run.state=="running","skip is bounded and resumes")
	for size in [Vector2(1440,900),Vector2(2880,1800),Vector2(800,1280)]:
		run=prepared();run.view=size;run.pos=Vector2(450,-900)
		for i in 150:run.spawn_enemy()
		check(run.metric.spawned==run.metric.outside_spawns,"spawn edge follows actual camera size")
	run=prepared()
	for i in 60:run.tick(1.0/60,Vector2.ZERO)
	check(run.enemies.size()>=25 and run.metric.spawned==run.metric.outside_spawns,"low-pressure director fills the arrival queue rapidly")
	run=prepared()
	for i in 20:victim(run,Vector2(80+(i%5)*55,(i/5)*50-80))
	run._rebuild_grid();run._cast_chain(1,3,16)
	for i in 100: run._update_shots(.025)
	var low=run.effects.size()
	run.build={"chain":4,"conductor":2};run.effects.clear();run._cast_chain(3,8,34)
	for i in 100: run._update_shots(.025)
	check(low>=3 and run.effects.size()>low*3,"chain rank changes branches and jumps")
	run=prepared("blade");var target=victim(run,Vector2(100,0),50);run._rebuild_grid()
	run.projectile(Vector2.ZERO,Vector2(6000,0),100,"blade",0,2,false,"lance");run._update_shots(.04)
	check(target.hp<=0,"swept projectiles cannot tunnel at high speed")
	run._cleanup_deaths();check(run.kills==1 and run.loot.size()>0,"death creates one reward")
	run._cleanup_deaths();check(run.kills==1,"death cannot reward twice")
	run=prepared("plague");run.build={"pool":4,"infection":4}
	var first=victim(run,Vector2(70,0),10);var second=victim(run,Vector2(105,0),20);run._rebuild_grid()
	first.poison=2;first.hp=0;run._cleanup_deaths()
	check(second.hp<=0 and run.kills==2 and run.zones.size()>0,"poison deaths spread and leave real damaging zones")
	run=prepared("brood");var near=victim(run,Vector2(60,0));var king=victim(run,Vector2(250,0));king.kind="elite";run._rebuild_grid();run._cast_hunters(1)
	check(king.hp == king.max_hp and near.hp == near.max_hp, "hunters do no damage at launch")
	for i in 30: run._update_shots(.025)
	check(king.hp<king.max_hp,"hunters actually prioritize elites after flight")
	run=prepared();run.hurt(20);var remaining=run.hp;run.hurt(20)
	check(remaining==80 and run.hp==80,"contact invulnerability prevents stacked instant damage")
	run=prepared();run.tick(.016,Vector2.RIGHT,true);run.hurt(40)
	check(run.hp==100 and run.dash_cd>3,"dash evades damage and spends its charge")
	run=prepared();run.build={};run.enemies.clear();run.uid=100
	run.boss=Boss.create(0,Vector2(200,0),120,100);run.enemies.append(run.boss);run._rebuild_grid()
	run.warn("slam",run.pos,Vector2.ZERO,90,1.0,100)
	run._update_warnings(.9);check(run.hp==100 and run.warnings.size()==1,"tells cannot damage before their delay")
	run.pos=Vector2(250,180);run._update_warnings(.11);check(run.hp==100,"locked tells do not track a dodging player")
	run.boss.hp=run.boss.max_hp*.4;Boss.step(run,run.boss,.01);check(run.boss.phase==2,"boss changes phase at half health")
	for kind in 4:
		run=prepared();run.build={};run.uid=500;run.boss=Boss.create(kind,Vector2(250,0),480,500);run.enemies=[run.boss]
		for i in 3:
			run.warnings.clear()
			run.boss.attack_clock=0;run.boss.charge=0;run.boss.windup=0;Boss.step(run,run.boss,.01)
		var launched_eggs = run.enemy_shots.any(func(shot): return shot.visual == "enemy_egg")
		check(run.metric.boss_patterns.size()+(1 if launched_eggs else 0)>=3,"each boss has differentiated actions: "+str(kind))
	run=prepared();run.elapsed=1201;run.boss_index=Boss.SCHEDULE.size();run.boss=Boss.create(3,Vector2(200,0),1201,99);run.enemies=[run.boss];run.boss.hp=0
	run.tick(.016,Vector2.ZERO)
	check(run.state=="choice" and run.boss_kills==1 and run.choices[0]=="chain" and Catalog.CONTRACTS.has(run.choices[2]),"final boss grants three choices before victory")
	check(run.choose(2) and run.state=="victory" and run.continue_endless(),"final reward leads to victory and endless")
	run=prepared();run.state="paused";var at=run.pos;run.tick(1,Vector2.RIGHT,true)
	check(run.elapsed==0 and run.pos==at and run.metric.spawned==0,"pause freezes simulation and director")
	run=prepared();run.open_choice("boss")
	check(Catalog.CONTRACTS.has(run.choices[2]),"boss offers a real risk/reward contract")
	run.choices=["chain","vitality","vow_glass"]
	check(run.choose(0) and run.lv("chain")==3,"boss skill reward grants two actual ranks")
	run.open_choice("boss");run.choices=["vow_glass","vow_domain","vow_ricochet"]
	check(run.choose(0) and is_equal_approx(run.max_hp,75) and is_equal_approx(run.power,1.45),"glass contract applies damage and permanent health cost")
	run.open_choice("level");run.choices=["vitality","haste","stride"];run.choose(0)
	check(is_equal_approx(run.max_hp,88.5),"contract health penalty also applies to future growth")
	run=prepared("blade");run.contracts.vow_ricochet=true
	var a=victim(run,Vector2(100,0));var b=victim(run,Vector2(140,90));run._rebuild_grid()
	run.projectile(Vector2.ZERO,Vector2(1000,0),20,"blade",0,2,false,"lance");run._update_shots(.11)
	check(run.shots.size()==1 and not run.shots[0].bounce and Vector2(run.shots[0].velocity).y>0,"ricochet changes the trajectory after its last pierce")
	run=prepared("plague");run.contracts.vow_domain=true;run.add_pool(Vector2.ZERO,1)
	check(is_equal_approx(run.zones[0].radius,62*1.4) and is_equal_approx(run.zones[0].life,4.1*1.4),"domain contract changes real zone size and duration")
	run=prepared();run.boss=Boss.create(0,Vector2(200,0),120,991);run.enemies=[run.boss];run.arena_center=Vector2.ZERO;run.pos=Vector2(609,0);run.tick(.1,Vector2.RIGHT,true)
	check(run.pos.length()<=run.arena_radius+.01,"boss arena prevents indefinite offscreen kiting")
	check_cave_run()
	check_legacy_steering()
	print("ROGUE_CORE_CHECKS=",checks.size()," PASSED=",checks.all(func(v):return v))
	quit(0 if checks.all(func(v):return v) else 1)

func check_cave_run():
	var wall_run = Run.new()
	wall_run.start(4321)
	var behind_wall = victim(wall_run, Vector2(670, 0), 100)
	wall_run._rebuild_grid()
	wall_run.projectile(Vector2.ZERO, Vector2.RIGHT * 4000, 100, "blade", 4, 1, false, "lance")
	wall_run.hostile_shot(behind_wall.pos, Vector2.LEFT * 4000, 100)
	wall_run._update_shots(.25)
	check(behind_wall.hp == 100 and wall_run.hp == 100 and wall_run.shots.is_empty() and wall_run.enemy_shots.is_empty(), "cave walls stop both friendly and hostile swept shots")
	for character in ["centipede", "spider"]:
		var run = Run.new()
		run.start(4321, character)
		check(run.body.character_id == character and run.body.parts.size() == 1 and run.build.is_empty(), "route-free cave start: " + character)
		for i in 420:
			run._move_body(1.0/60.0, Vector2.RIGHT)
			run._update_loot(1.0/60.0)
		check(run.cave.removed_count > 0 and run.currency > 0 and run.xp > 0, "movement mines and collects ore and XP: " + character)
		check(not run.cave.wall_blocked(run.pos, run.body.collision_radius(0)), "player remains in passable cave: " + character)
		run.open_choice("level")
		check(run.guaranteed_card.is_empty() and run.choices.size() == 3 and run.choices.all(func(id): return id in Catalog.ACTIVES), "opening choices always contain three attacks")
		var first: String = run.choices[0]
		check(run.choose(0) and run.body.parts.size() == 2 and run.lv(first) == 1, "first organ mounts to body")
		run.open_choice("level")
		check(run.choices[0] == first and run.choose(0) and run.body.parts.size() == 2 and run.lv(first) == 2, "same organ upgrades its socket")
		var second: String = "hunter" if first != "hunter" else "chain"
		check(run.equip_card(second, 1) and run.body.parts.size() == 3, "mixed equipment mounts on the same body")
		var before: Vector2 = run.cast_origin(second)
		run.state = "paused"
		var index: int = run.body.module_index(second)
		var moved: bool = run.body.move_to_mount(index, 6 if character == "spider" else 1)
		check(moved and run.body.parts[index].segment == (6 if character == "spider" else 1) and run.cast_origin(second) != before, "adjusting a mount moves its firing position")
		var ore_before: int = run.currency
		check(run.sell_module(first) == 6 and run.currency == ore_before + 6 and run.body.module_index(first) < 0 and run.lv(first) == 0, "sale removes the physical organ and skill once")
		check(run.sell_module(first) == 0 and run.sell_module("core") == 0, "stale and core sales are rejected")
		run.open_choice("boss")
		check(run.choices[0] == second and Catalog.CONTRACTS.has(run.choices[2]), "guarantee tracks remaining body when a contract is offered")
		var offered_contract: String = run.choices[2]
		run.refresh_choices([], true)
		check(run.choices[2] == offered_contract, "refreshing the organ cards preserves the displayed contract")
		run.rerolls = 0
		run.currency = Run.REROLL_ORE_COST
		check(run.reroll() and run.currency == 0 and run.choices[0] == second and not run.reroll(), "ore reroll pays once and preserves guarantee")
		run.state = "running"
		run.enemies.clear()
		for kind in Boss.SCHEDULE.size():
			run.elapsed = Boss.SCHEDULE[kind]
			run._update_director(0)
			check(not run.boss.is_empty() and run.boss.boss_kind == kind and not run.cave.wall_blocked(run.boss.pos,run.enemy_footprint(run.boss)), "scheduled boss spawns on cave floor: " + str(kind))
			run.boss = {}
			run.enemies.clear()
	var run = prepared()
	check(run.equip_card("chain", 4), "upgrade matching organ to maximum")
	run.open_choice("level")
	check(run.choices[0] != "chain" and Catalog.CARDS[run.choices[0]].family == "storm", "maxed organ still guarantees a usable matching-family card")
	check(run.equip_card("orb", 4) and run.equip_card("static", 4) and run.equip_card("conductor", 4), "fully mastered one-family build")
	run.open_choice("level")
	check(run.build.has(run.choices[0]) and run.choose(0) and run.currency == 10, "mastered same-type guarantee recycles for ore")

func check_legacy_steering():
	const LegacyBody = preload("res://scripts/chain_centipede.gd")
	var run = Run.new()
	run.start(729, "centipede")
	var original = LegacyBody.new(run.body.db)
	original.configure_character("centipede")
	original.terrain = Run.Cave.new()
	original.terrain.reset_cave(true, 729)
	original.history = original.terrain.initial_trail(original.head, original.facing)
	original.refresh_positions()
	original.step_flagella(0)
	var organs = {"chain": 2, "lance": 3, "hunter": 4}
	for id in organs:
		run.equip_card(id, organs[id])
		original.append_segment(id)
		original.parts[-1].fusion_level = organs[id]
		original.refresh_upgrades()
		original.step_flagella(0)
	check(run.body.movement_speed() == original.movement_speed() and run.body.movement_speed() == 144, "centipede uses the original movement speed")
	var motion_matches = true
	var strands_match = true
	for direction in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.ZERO, Vector2.RIGHT]:
		for frame in 85:
			run._move_body(1.0/60, direction)
			original.step(1.0/60, direction, false)
			motion_matches = motion_matches and run.pos.is_equal_approx(original.head) and run.facing.is_equal_approx(original.facing) and run.body.body_poses == original.body_poses
			if frame % 5 == 0:
				for i in original.parts.size():
					var actual: Array = run.body.flagella.poses(int(run.body.parts[i].feedback_uid))
					var expected: Array = original.flagella.poses(int(original.parts[i].feedback_uid))
					strands_match = strands_match and actual == expected and actual.size() == 2*(1 if i==0 else i)
	check(motion_matches, "movement, turning and body poses match legacy over 510 frames")
	check(strands_match, "head and tier-two through tier-four flagella match legacy")
	for frame in 16: run.tick(1.0/60, Vector2.RIGHT, frame == 0)
	check(run.body.velocity.length() <= run.body.movement_speed() + .01, "normal movement speed resumes when the dodge ends")
	var aim_run = Run.new()
	aim_run.start(729)
	aim_run.tick(1.0/60, Vector2.ZERO, false, Vector2.UP)
	check(aim_run.shots.size() == 1 and Vector2(aim_run.shots[0].velocity).normalized().is_equal_approx(Vector2.UP), "manual aim steers the head gun before a target is acquired")
