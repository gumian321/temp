extends "res://tests/test_growth_route_run.gd"
var observed:Dictionary={}
var route_damage_samples=0
var tier4_damage_samples=0
var first_observed_damage=-1.0
var active_frames=0
var maximum_route_shots=0
var route_discovered=false
var discovery_deadline=float(OS.get_environment("RBPEW_GROWTH_DISCOVERY_BEFORE")) if OS.has_environment("RBPEW_GROWTH_DISCOVERY_BEFORE") else 0.0
func stop_early()->bool:
	return discovery_deadline>0 and not route_discovered and game.run.elapsed>=discovery_deadline
func fingerprint_paths()->Array:
	var manifest=JSON.parse_string(FileAccess.get_file_as_string("res://artifacts/skills15-20261107/source-before.json"))
	if manifest is Dictionary:return manifest.keys()
	var paths=super.fingerprint_paths()
	paths.append_array(["main.gd","source_db.gd","combat.gd","combat_evolution.gd","special_systems.gd","mutation_weapons.gd","insect_projectiles.gd","weapon_fx.gd","projectile_trails.gd"])
	return paths
func after_step(frame:int):
	if frame%6!=0:return
	var route=requested_route()
	var family={"sniper":"rail","mine_spawner":"mine","drone_bay":"drone"}.get(route,route)
	var live_tier=0
	for part in game.player.parts.slice(1):
		if part.hp>0 and game.run.rewards.pacing.variant(game.db.asset(part.id))==route:live_tier=maxi(live_tier,int(part.get("fusion_level",1)))
	if live_tier>0:active_frames+=6
	route_discovered=route_discovered or live_tier>0
	for enemy in game.combat.enemies:
		var uid=int(enemy.uid)
		var health=float(enemy.hp)+float(enemy.get("shield",0))
		if observed.has(uid) and health<float(observed[uid]) and enemy.get("last_friendly",false) and enemy.get("last_fx","")==family:
			route_damage_samples+=1
			if first_observed_damage<0:first_observed_damage=game.run.elapsed
			if live_tier==4:tier4_damage_samples+=1
		observed[uid]=health
	var shots=game.combat.bullets.filter(func(b):return b.friendly and b.get("fx_family","")==family).size()
	maximum_route_shots=maxi(maximum_route_shots,shots)
func extra_report()->Dictionary:
	return {"observed_route_damage_samples":route_damage_samples,"observed_tier4_damage_samples":tier4_damage_samples,"first_observed_route_damage_seconds":first_observed_damage,"live_route_seconds":float(active_frames)/60.0,"maximum_sampled_route_projectiles":maximum_route_shots,"scenario_sampling_discovery_seconds":discovery_deadline,"effect_audit_scope":"Enemy health/shield decrease and last-hit family observed every six production ticks; confirms route participation, not exact damage attribution or DPS."}
func additional_success()->bool:
	return game.run.elapsed>=600 and route_damage_samples>0 and game.player.parts.slice(1).any(func(part):return part.hp>0 and game.run.rewards.pacing.variant(game.db.asset(part.id))==requested_route() and int(part.get("fusion_level",1))==4)
