extends SceneTree
## Isolated encounters with collected-copy/upgrade fixtures. Real combat,
## enemy loadouts, damage and deaths; no terrain or ambient enemies. These are
## combat estimates, not a fresh-profile farming or full-campaign playthrough.
const DB = preload("res://scripts/source_db.gd")
const Body = preload("res://scripts/chain_centipede.gd")
const Battle = preload("res://scripts/combat.gd")
const OUT = "res://artifacts/economy-20261030/"
var results: Array = []

func _initialize():call_deferred("execute")

func give_module(player, core_id: String):
	player.pending.append(core_id)
	player.auto_equip_pending()

func execute():
	var db = DB.new()
	for spec in [{"weapons":8, "supports":4, "upgrade_levels":0}, {"weapons":16, "supports":8, "upgrade_levels":1}, {"weapons":24, "supports":12, "upgrade_levels":3}, {"weapons":40, "supports":20, "upgrade_levels":3}, {"weapons":16, "supports":8, "upgrade_levels":1, "heavy_ranged":true}, {"weapons":24, "supports":12, "upgrade_levels":3, "heavy_ranged":true}, {"weapons":40, "supports":20, "upgrade_levels":3, "heavy_ranged":true, "final_only":true}, {"weapons":64, "supports":32, "upgrade_levels":3, "heavy_ranged":true, "final_only":true}, {"weapons":96, "supports":48, "upgrade_levels":3, "heavy_ranged":true, "final_only":true}]:
		for boss_type in ["56", "57", "55"]:
			if spec.get("final_only", false) and boss_type != "55":continue
			var player = Body.new(db)
			var guns = ["Gatling", "Cannon", "Shotgun", "Tesla"]
			if spec.get("heavy_ranged", false):guns = ["Sniper", "Rocket", "Nuke", "Cannon"]
			var support = ["Core_Shield", "Core_Drones_Engineer", "Core_FuelTank", "Core_Repair"]
			# Protect the head first, then interleave the remaining support modules.
			for index in 4:give_module(player, db.named(support[index]).id)
			for index in int(spec.weapons):
				give_module(player, db.named("Core_Gun_" + guns[index % guns.size()]).id)
				if index % 2 == 1 and (index / 2) < int(spec.supports) - 4:
					give_module(player, db.named(support[(index / 2) % support.size()]).id)
			player.hq_weapon = db.named("HQ_Gun_Sniper" if spec.get("heavy_ranged", false) else "HQ_Core_Shotgun").id
			for reward in db.catalog.values():
				if reward.get("name", "") in guns.map(func(gun):return "Reward_LevelUP_Gun_" + gun) + ["Reward_LevelUP_Shield", "Reward_LevelUP_Drone_Engineer"]:
					player.levels[reward.id] = int(spec.upgrade_levels)
			player.refresh_upgrades()
			var initial_modules = player.parts.size() - 1
			var initial_tiers: Array = player.parts.slice(1).map(func(part):return int(part.fusion_level))
			# Ordinary movement curls the long trail before the encounter; no pose
			# teleport, direct HP edit or invulnerability is used.
			for frame in 400:player.step(.05, Vector2.from_angle(frame * .05 * 1.2), false)
			var battle = Battle.new(db, player)
			var boss = battle.spawn(db.pool[boss_type], player.head + Vector2(850, 0))
			var health = float(boss.max_hp)
			var elapsed = 0.0
			var half_health = -1.0
			var frame = 0
			while elapsed < 900 and player.parts[0].hp > 0 and battle.boss_kills == 0:
				var targets = battle.enemies.filter(func(actor):return actor.damageable and actor.hp > 0)
				targets.sort_custom(func(a, b):return a.position.distance_squared_to(player.head) < b.position.distance_squared_to(player.head))
				var target: Vector2 = targets[0].position if not targets.is_empty() else boss.position
				var delta = target - player.head
				var stand_off = 570 if spec.get("heavy_ranged", false) else 340
				var direction = delta.normalized() if delta.length() > stand_off else delta.normalized().orthogonal()
				player.step(0.05, direction, false)
				if frame % 200 == 0 and delta.length() < (650 if spec.get("heavy_ranged", false) else 480):battle.request_skill(target)
				battle.step(0.05, target, true)
				battle.audio_events.clear();battle.destroyed.clear()
				elapsed += 0.05;frame += 1
				if half_health < 0 and float(boss.hp) <= health * .5:half_health = elapsed
				if frame % 200 == 0:await process_frame
			var row = spec.duplicate(true)
			row.merge({"boss_type":boss_type, "boss_name":boss.name, "boss_health":health, "seconds":elapsed, "won":battle.boss_kills > 0, "player_alive":player.parts[0].hp > 0, "player_hp":player.parts[0].hp, "remaining_modules":player.parts.size() - 1, "boss_remaining_hp":maxf(0, float(boss.hp)), "seconds_to_half_health":half_health}, true)
			row.collected_module_copies = int(spec.weapons) + int(spec.supports)
			row.initial_modules = initial_modules;row.initial_tiers = initial_tiers
			results.append(row)
			print(JSON.stringify(row))
	var report = {"step_seconds":0.05, "scope":"Real source combat in open space. weapons/supports count COLLECTED MODULE COPIES, fed through normal auto_equip_pending including all normal fusion cascades; initial_modules/initial_tiers record the resulting actual build. HQ shotgun or sniper and 0/1/3 collected upgrade levels, pre-curled by normal movement. Automated approach/orbit/coil; no direct HP, enemy attack, fusion-tier or death overrides. Terrain, ambient enemies, reward choice RNG and farming time are not simulated.", "results":results}
	DirAccess.make_dir_recursive_absolute(OUT)
	FileAccess.open(OUT + "boss-probe.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	quit()
