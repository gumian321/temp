extends SceneTree
## Deterministic economy budget, using the installed catalog and real prices.
const DB = preload("res://scripts/source_db.gd")
const Store = preload("res://scripts/save_store.gd")
const Balance = preload("res://scripts/progression_balance.gd")
const OUT = "res://artifacts/economy-20261030/"

func _initialize():
	var db = DB.new()
	var save = Store.new(db, "user://economy-report-unused.json", false)
	var research: Array = []
	var seen: Dictionary = {}
	var research_total = 0
	for node in db.research:
		for index in node.nodeRewardsList.size():
			var id: String = node.nodeRewardsList[index]
			if id in save.state.unlocked or seen.has(id):continue
			seen[id] = true
			var cost = save.research_price(node, index)
			research_total += cost
			research.append({"id":id, "name":db.title(db.asset(id)), "cost":cost, "node":node.id, "level":index + 1})
	var missions: Array = []
	var mission_total = 0
	for mission in db.kind("Mission"):
		mission_total += int(mission.MissionCost)
		missions.append({"name":db.title(mission), "cost":int(mission.MissionCost)})
	var total = research_total + mission_total + Balance.character_price("spider") + int(Balance.rules().reward_filter_cost)
	var net = total - int(save.state.meta)
	var scenarios: Array = []
	for spec in [
		{"name":"5-minute early defeat", "seconds":300, "kills":12, "scraps":50, "packs":6, "bosses":0, "rating":5, "won":false},
		{"name":"10-minute developing defeat", "seconds":600, "kills":40, "scraps":180, "packs":14, "bosses":0, "rating":35, "won":false},
		{"name":"15-minute victory", "seconds":900, "kills":100, "scraps":360, "packs":24, "bosses":1, "rating":120, "won":true},
		{"name":"20-minute victory", "seconds":1200, "kills":150, "scraps":500, "packs":30, "bosses":2, "rating":150, "won":true},
		{"name":"30-minute cautious endless defeat", "seconds":1800, "kills":85, "scraps":306, "packs":21, "bosses":0, "rating":250, "won":false}
	]:
		var payout = Balance.settlement(spec.seconds, spec.kills, spec.scraps, spec.packs, spec.bosses, spec.rating, spec.won, false)
		spec.payout = payout;spec.points_per_minute = float(payout.total) / (float(spec.seconds) / 60.0)
		scenarios.append(spec)
	var bosses: Array = []
	for prefab in db.entities:
		for actor in db.entities[prefab]:
			if actor.unit.get("class") != "AIBossUnit":continue
			var health = 0.0
			var parts = 0
			for child in db.entities[prefab]:
				if child.parent_unit == actor.id:
					health += float(child.unit.get("maxHealth", child.unit.get("objectHealth", 100)))
					parts += 1
			bosses.append({"prefab":prefab, "name":actor.name, "health":health, "parts":parts})
	var costs: Array = research.map(func(row):return row.cost)
	var report = {"revision":Balance.rules().revision, "paid_research_count":research.size(), "research_cost":research_total, "research_price_min":costs.min(), "research_price_max":costs.max(), "spider_cost":Balance.character_price("spider"), "missions":missions, "mission_cost":mission_total, "filter_cost":Balance.rules().reward_filter_cost, "total_cost":total, "starting_points":save.state.meta, "net_points_required":net, "minimum_active_minutes":float(net) / float(Balance.rules().settlement.maximum_points_per_minute), "hours_at_24_points_per_minute":float(net) / 24.0 / 60.0, "hours_at_20_points_per_minute":float(net) / 20.0 / 60.0, "scenarios":scenarios, "bosses":bosses, "research":research, "scope":"New profile; all paid research, both characters, all missions and filter. Simulation-time budget, not a completed five-hour human playtest. Purchases unlock run reward cards, not permanent damage levels."}
	DirAccess.make_dir_recursive_absolute(OUT)
	FileAccess.open(OUT + "budget.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	report.erase("research")
	print(JSON.stringify(report))
	quit()
