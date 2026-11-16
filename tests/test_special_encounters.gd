extends SceneTree
const DB = preload("res://scripts/source_db.gd")
const Body = preload("res://scripts/chain_centipede.gd")
const Battle = preload("res://scripts/combat.gd")
const Run = preload("res://scripts/run_state.gd")
const Save = preload("res://scripts/save_store.gd")
var db
var save
var checks: Array = []

func check(value: bool, title: String):
	checks.append({"name": title, "passed": value})
	if not value: printerr("FAIL: ", title)

func fixture():
	var p = Body.new(db)
	var b = Battle.new(db, p)
	var r = Run.new(db, save, p, b, db.named("Endless Mission"), 0)
	b.enemies.clear(); b.drones.clear(); b.loot.clear(); b.destroyed.clear()
	return r

func tick(r, dt: float): r.combat.step(dt, Vector2.RIGHT, false, false)

func kill(r, e: Dictionary):
	r.combat.hit_enemy(e, {"data": {"class": "BasicProjectile"}, "damage": 10000.0, "shield_damage": 10000.0, "friendly": true, "chips": {}, "velocity": Vector2.RIGHT, "position": e.position, "pierce": 1})
	tick(r, 0)

func _initialize():
	db = DB.new(); save = Save.new(db); save.path = "user://encounter-tests.json"
	var r = fixture(); var director = r.encounters
	var bag: Array = []
	var cycle: int = director.TYPES.size()
	for i in range(cycle * 4): bag.append(director.draw_type())
	var unique = true
	for i in range(1, bag.size()): unique = unique and bag[i] != bag[i - 1]
	for i in range(0, bag.size(), cycle):
		var rotation = bag.slice(i, i + cycle)
		unique = unique and director.TYPES.all(func(kind): return rotation.has(kind))
	check(unique and bag.slice(0, 3) == ["broodmother", "wormhole", "spitter"], "Specials debut with the three new threats; every rotation includes all kinds without repeats")
	r.elapsed = 54.9; r.opened = 2
	director.step(54.9)
	check(director.phase == "quiet" and r.combat.enemies.is_empty(), "Even a developed build gets the full opening grace period")
	r.elapsed = 55.1; r.opened = 1
	director.step(.2)
	check(director.phase == "quiet", "The first special waits when the player has only used one supply")
	r.opened = 2
	director.step(.2)
	check(director.phase == "warning" and r.combat.enemies.is_empty(), "Encounter begins with a visible warning before actors exist")
	var marked = director.markers.duplicate()
	r.player.head = director.markers[0]; r.player.refresh_positions()
	director.step(2)
	check(r.combat.enemies.is_empty() and director.warning_waiting and director.markers == marked, "Approaching a spawn marker waits at the promised positions without contact spawning")
	director.step(2)
	check(director.markers == marked and director.warning_waiting, "Remaining near a marker does not move either warning")
	r.player.head = Vector2.ZERO; r.player.refresh_positions(); director.step(.01)
	check(director.phase == "active" and not director.live_specials().is_empty(), "Safe warning completion spawns the announced event")
	check(director.live_specials().size() == marked.size() and director.live_specials().all(func(e): return marked.has(e.position)), "Leaving the warning spawns every announced enemy exactly at its marker")
	r = fixture(); director = r.encounters; director.next_in = 0; r.elapsed = 105.0
	r.player.parts[0].hp = r.player.parts[0].max_hp * .3
	director.step(1)
	check(director.phase == "quiet" and r.combat.enemies.is_empty(), "Low health defers new encounters")
	r.player.parts[0].hp = r.player.parts[0].max_hp
	var boss = r.combat.spawn(db.pool["55"], Vector2(700, 0))
	director.next_in = 0; director.step(1)
	check(director.phase == "quiet", "Nearby bosses suppress additional special pressure")
	r.combat.enemies.clear(); director.start_warning("charger")
	r.director.boss_pause = 3; director.step(1)
	check(director.phase == "quiet" and director.markers.is_empty() and director.notice_left > 0 and director.notice.contains("取消"), "Boss recovery cancels a pending warning with an explicit visible reason")
	r = fixture(); director = r.encounters
	var template: Dictionary = db.entities[db.pool["250"]][0]
	var source = template.duplicate(true)
	var charger = director.spawn_special("charger", Vector2(250, 0)); charger.warp = 0
	var hp: float = r.player.parts[0].hp
	tick(r, .01)
	check(charger.encounter_phase == "windup" and r.player.parts[0].hp == hp, "Charger stops and winds up without hidden contact damage")
	var locked: Vector2 = charger.charge_direction
	var planted: Vector2 = charger.position
	r.player.head = Vector2(0, 200); r.player.refresh_positions()
	tick(r, director.CHARGE_WINDUP * 0.5)
	check(charger.encounter_phase == "windup" and charger.position == planted, "Visible charge warning leaves the lancer planted")
	tick(r, director.CHARGE_WINDUP)
	check(charger.encounter_phase == "release" and charger.position == planted, "Even a long frame clears the warning without moving the lancer")
	tick(r, director.CHARGE_RELEASE_DELAY * 0.5)
	check(charger.encounter_phase == "release" and charger.position == planted, "Lancer holds still briefly with the warning gone")
	tick(r, director.CHARGE_RELEASE_DELAY)
	check(charger.encounter_phase == "dash" and charger.position == planted, "The release beat finishes before the first dash step")
	tick(r, 1.0 / 60)
	check(Vector2(charger.position - planted).dot(locked) > 0, "The lancer moves only after the warning and release beat")
	check(charger.charge_direction == locked and absf(charger.position.y) < .01, "Charge direction stays locked after the player sidesteps")
	for i in range(40): tick(r, 1.0 / 60)
	check(charger.encounter_phase == "recover" and r.player.parts[0].hp == hp, "A dodged charge exposes a real recovery window")
	r.player.head = Vector2.ZERO; r.player.refresh_positions(); charger.position = Vector2(100, 0)
	charger.encounter_phase = "dash"; charger.phase_left = .55; charger.charge_direction = Vector2.LEFT; charger.charge_hit = false
	tick(r, .3)
	var after: float = r.player.parts[0].hp
	tick(r, .1)
	check(after < hp and r.player.parts[0].hp == after, "Swept dash collision hits once, including low frame rates")
	check(template == source, "Special configuration never mutates shared prefab or source components")
	var position: Vector2 = charger.position; var remaining: float = charger.phase_left
	charger.stun = 2; tick(r, .1)
	check(charger.position == position and charger.phase_left == remaining, "Existing stun control suspends special movement and its phase")
	r = fixture(); director = r.encounters
	var mother = director.spawn_special("broodmother", Vector2(500, 0))
	kill(r, mother)
	check(director.births.size() == 1 and director.live_specials().is_empty(), "Mother queues births outside the death iteration")
	director.on_death(mother); director.step(.01)
	check(director.live_specials().size() == 4 and director.births.is_empty(), "Mother produces exactly four hatchlings, once")
	for child in director.live_specials(): kill(r, child)
	director.step(.01)
	check(director.live_specials().is_empty() and director.births.is_empty(), "Hatchlings cannot recursively split")
	r = fixture(); director = r.encounters
	mother = director.spawn_special("broodmother", Vector2(480, 0))
	mother.warp = 0.0
	tick(r, 2.01); director.step(2.01)
	var brood = director.live_specials().filter(func(e): return e.get("brood_owner") == mother.uid)
	check(brood.size() == 2 and mother.hp > 0, "Living mother produces two hatchlings before she dies")
	tick(r, 4.21); director.step(4.21)
	brood = director.live_specials().filter(func(e): return e.get("brood_owner") == mother.uid)
	check(brood.size() == director.BROOD_LIMIT, "Living mother repeats the spawn cycle up to her offspring cap")

	r = fixture(); director = r.encounters
	var hole = director.spawn_special("wormhole", Vector2(440, 0))
	var mouth: Vector2 = hole.position
	r.player.parts[0].hp = 10000.0; r.player.parts[0].max_hp = 10000.0
	hole.warp = 0.0
	director.phase = "active"; director.event_type = "wormhole"; director.event_left = 24.0
	r.combat.push_enemy(hole, Vector2.UP, 500.0)
	for i in 300:
		tick(r, .1); director.step(.1)
	brood = director.live_specials().filter(func(e): return e.get("brood_owner") == hole.uid)
	check(director.phase != "active" and hole.hp > 0 and hole.position == mouth and not hole.has("knockback_velocity"), "Wormhole remains anchored beyond the encounter window and resists knockback")
	check(brood.size() == director.BROOD_LIMIT and brood.all(func(e): return e.position.distance_to(mouth) > 100), "Wormhole hatchlings leave its mouth and pursue the player")
	var child_uid = brood[0].uid
	kill(r, brood[0]); director.step(.1)
	brood = director.live_specials().filter(func(e): return e.get("brood_owner") == hole.uid)
	check(brood.size() == director.BROOD_LIMIT and not brood.any(func(e): return e.uid == child_uid), "A living wormhole replenishes a lost hatchling")
	kill(r, hole)
	for child in brood: kill(r, child)
	director.step(5.0)
	check(r.combat.entity(hole.uid).is_empty() and not director.live_specials().any(func(e): return e.get("brood_owner") == hole.uid), "Destroying the wormhole removes it and ends its reinforcement stream")

	r = fixture(); director = r.encounters
	var spitter = director.spawn_special("spitter", Vector2(350, 0))
	spitter.warp = 0.0; spitter.shot_left = 0.0
	tick(r, .01)
	var aimed: Vector2 = spitter.charge_direction
	check(spitter.encounter_phase == "windup" and r.combat.bullets.is_empty(), "Spitter telegraphs its fan before firing")
	r.player.head = Vector2(0, 100); r.player.refresh_positions()
	spitter.phase_left = .01
	tick(r, .02)
	var shots: Array = r.combat.bullets.filter(func(b): return b.get("fx_family") == "toxin" and not b.friendly)
	check(shots.size() == 5 and Vector2(shots[2].direction).dot(aimed) > .999, "Spitter fires a five-shot venom fan along its locked heading")
	r = fixture(); director = r.encounters
	var treasure = director.spawn_special("treasure", Vector2(300, 0)); treasure.warp = 0
	var distance: float = treasure.position.distance_to(r.player.head); tick(r, .1)
	check(treasure.position.distance_to(r.player.head) > distance, "Treasure insect flees, creating a pursuit target")
	kill(r, treasure); director.on_death(treasure)
	check(r.combat.loot.filter(func(d): return d.pack).size() == 1, "Timely treasure kill grants exactly one extra pack")
	var energy = 0
	for drop in r.combat.loot: energy += int(drop.value)
	check(energy == 40, "Treasure grants 35 bonus energy plus normal five-energy death loot")
	for drop in r.combat.loot: drop.delivered = true
	r.timers = {"swarm": 999, "wave": 999, "patrol": 999}; r.step(0)
	check(r.packs > 0 and not r.roll_rewards().is_empty(), "Special loot enters the real reward queue and produces eligible offers")
	r = fixture(); director = r.encounters
	treasure = director.spawn_special("treasure", Vector2(300, 0)); treasure.age = 14
	director.phase = "active"; director.event_left = 20; director.step(.01); tick(r, 0)
	check(r.combat.enemies.is_empty() and r.combat.loot.is_empty() and r.combat.momentum.chain == 0, "Expired treasure escapes without loot or kill credit")
	for i in range(20): director.spawn_special("hatchling", Vector2(500 + i, 0))
	check(director.live_specials().size() == director.MAX_SPECIALS, "Hard special-actor cap bounds splitting and spawn load")
	r.combat.enemies.clear()
	director.start_warning("charger")
	for i in range(director.ENEMY_BUDGET - 1): r.combat.spawn(db.pool["250"], Vector2(2500 + i, 0))
	director.step(director.WARNING_TIME)
	check(director.phase == "quiet" and director.notice_left > 0 and director.live_specials().is_empty(), "A filled budget cancels visibly instead of spawning only half a promised pair")
	r.combat.spawn(db.pool["250"], Vector2(2600, 0))
	check(director.spawn_special("charger", Vector2(500, 0)).is_empty() and not director.safe_to_start(), "Global pressure cap prevents surplus encounter actors")
	for e in r.combat.enemies: e.kind = "Asteroid"
	check(director.safe_to_start(), "Static map props do not permanently suppress surprise encounters")

	var middle = fixture()
	middle.elapsed = 150.0; middle.heat = .25
	middle.spawn_group("wave"); middle.spawn_group("wave")
	var mid_wave: Array = middle.combat.enemies.filter(func(e): return e.group == "ambient_wave" and e.parent == 0)
	var light_wave: Array = mid_wave.filter(func(e): return e.get("wave_melee", false))
	check(mid_wave.size() == 10 and light_wave.size() >= 5 and light_wave.all(func(e): return e.guns.is_empty()), "Two midgame waves fill their slots without stacking a full ranged second wave")

	var ordinary = fixture()
	ordinary.heat = .78; ordinary.elapsed = 470.0
	ordinary.encounters.enabled = false
	ordinary.spawn_group("wave")
	var wave_size: int = ordinary.combat.enemies.size()
	r = fixture(); director = r.encounters
	r.heat = .78; r.elapsed = 470.0
	var rotation: Array = []
	var same_size = true
	for kind in director.LATE_ROTATION:
		r.combat.enemies.clear()
		r.spawn_group("wave")
		var guests: Array = director.live_specials()
		if guests.size() == 1 and guests[0].ambient_slot == "wave": rotation.append(guests[0].encounter_type)
		same_size = same_size and r.combat.enemies.size() == wave_size
		check(director.late_kind().is_empty(), "Late reinforcement has a cooldown between substitutions")
		r.elapsed += director.LATE_INTERVAL
	check(wave_size > 1 and same_size and rotation == director.LATE_ROTATION, "Four late threats rotate through existing wave slots without changing wave size")

	var opening = fixture()
	opening.elapsed = opening.OPENING_SUPPLY_TIMES[0] - .1
	opening.step(.05)
	check(opening.packs == 0, "The starter supply leaves room to earn the first reward normally")
	opening.step(.1); opening.step(.1)
	check(opening.packs == 1, "An undeveloped build receives exactly one starter supply")
	var offer: Dictionary = opening.roll_rewards()[0]
	opening.take_reward(offer); opening.step(.1)
	check(opening.opened == 1 and opening.packs == 0, "Using the starter supply never repeats the grant")
	opening.elapsed = opening.OPENING_SUPPLY_TIMES[1]
	opening.step(.1)
	check(opening.packs == 1, "A build still on one reward gets a second supply before special pressure")
	opening.elapsed = opening.OPENING_SUPPLY_TIMES[2]
	opening.step(.1)
	check(opening.packs == 1, "The next milestone leaves an unclaimed supply in place")

	var growth = fixture()
	growth.player.append_segment(db.named("Core_Gun_Gatling").id)
	var head_hp: float = growth.player.parts[0].max_hp
	var body_hp: float = growth.player.parts[1].max_hp
	var head_core: Dictionary = growth.player.effective_core(0)
	var head_damage: float = 1.0 + growth.player.attack_boost(0, head_core)
	growth.elapsed = 120.0
	growth.rewards.enqueue(true)
	var growth_offer: Dictionary = growth.roll_rewards()[0]
	check(growth.take_reward(growth_offer), "A real midgame choice applies growth")
	check(growth.player.parts[0].max_hp > head_hp and growth.player.parts[1].max_hp > body_hp and 1.0 + growth.player.attack_boost(0, head_core) > head_damage, "Midgame rewards strengthen the head and installed weapons")
	growth.player.reset()
	check(growth.player.supply_growth == 0, "New runs start without previous supply growth")

	r.combat.enemies.clear(); r.finished = true; director.next_in = 0; director.phase = "quiet"; director.births.append(Vector2(300, 0)); director.step(30)
	check(r.combat.enemies.is_empty(), "Finished runs dispatch neither encounters nor pending births")
	var report = {"passed": checks.all(func(c): return c.passed), "checks": checks}
	FileAccess.open("res://artifacts/special-encounters-report.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify(report)); quit(0 if report.passed else 1)
