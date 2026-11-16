extends SceneTree
const DB = preload("res://scripts/source_db.gd")
const Store = preload("res://scripts/save_store.gd")
const Balance = preload("res://scripts/progression_balance.gd")
const Body = preload("res://scripts/chain_centipede.gd")
const Battle = preload("res://scripts/combat.gd")
const Run = preload("res://scripts/run_state.gd")
var checks: Array = []

func check(ok: bool, label: String):
	checks.append({"name":label, "passed":ok})
	if not ok:printerr("FAIL: ", label)

func _initialize():
	var db = DB.new()
	var store = Store.new(db, "user://progression-balance.json", false)
	check(store.state.meta == 55 and store.character_price("spider") == 900, "Fresh currency and paid spider price use the economy table")
	store.begin_character_run(true)
	for i in 5:check(store.record_support_module().is_empty(), "Support acquisition never grants a free character: " + str(i))
	check(not store.character_unlocked("spider"), "Five support modules still require paying for spider")
	check(store.save(), "Support progress fixture persists")
	store = Store.new(db, store.path)
	check(not store.character_unlocked("spider"), "Loading historical support progress cannot bypass purchase")
	var before = store.state.duplicate(true)
	check(not store.unlock_character("spider") and store.state == before, "Insufficient funds preserve all progress")
	store.state.meta = 900
	before = store.state.duplicate(true)
	store.path = "user://missing-economy-directory/save.json"
	check(not store.unlock_character("spider") and store.state == before, "Failed purchase save rolls back currency, ownership and selection together")
	store.path = "user://progression-balance.json"
	check(store.unlock_character("spider") and store.state.meta == 0 and store.state.selected_character == "spider", "Exactly 900 points purchase and select spider")
	check(not store.unlock_character("spider") and not store.unlock_character("unknown") and store.state.meta == 0, "Owned or invalid characters cannot be charged")
	store = Store.new(db, store.path)
	check(store.character_unlocked("spider") and store.state.selected_character == "spider", "Purchased character survives reload")
	# An already earned character remains owned when the economy is updated.
	store.state.roster_progress.support_modules_best = 0;store.save()
	check(Store.new(db, store.path).character_unlocked("spider"), "Existing explicit ownership is preserved independently of the old challenge")
	store.fresh();store.state.meta = 100000
	var researched: Dictionary = {}
	var research_cost = 0
	for pass_index in db.research.size():
		for node in db.research:
			for index in node.nodeRewardsList.size():
				var id: String = node.nodeRewardsList[index]
				if id in store.state.unlocked or not store.research_prerequisite_met(node):continue
				var price = store.research_price(node, index)
				check(price > 0 and price % 5 == 0, "Paid evolution has a positive five-point price: " + id)
				var old_points = int(store.state.meta)
				if store.unlock_research(node, index):
					check(store.state.meta == old_points - price, "Evolution charges its displayed price: " + id)
					researched[id] = true;research_cost += price
					check(not store.unlock_research(node, index) and store.state.meta == old_points - price, "Evolution cannot charge twice: " + id)
	check(db.research.all(func(node):return node.nodeRewardsList.all(func(id):return id in store.state.unlocked)), "Every remaining evolution is reachable through its actual prerequisites")
	var total = research_cost + Balance.character_price("spider") + int(Balance.rules().reward_filter_cost)
	for mission in db.kind("Mission"):total += int(mission.MissionCost)
	var minimum_minutes = float(total - int(Balance.rules().starting_points)) / float(Balance.rules().settlement.maximum_points_per_minute)
	check(minimum_minutes >= float(Balance.rules().minimum_completion_minutes), "Even maximum legal earnings require at least five active hours for all finite content")
	store.fresh();store.state.meta = 199
	check(not store.unlock_reward_pool(0) and not store.state.systems.get("ToggleResearches", false), "Filter purchase cannot use a stale or zero quote to bypass its 200-point cost")
	store.state.meta = 200
	check(store.unlock_reward_pool() and store.state.meta == 0, "Filter charges canonical price")
	var cap_ok = true
	for seconds in [0.0, 0.5, 1.0, 15.0, 59.9, 60.0, 300.0, 900.0, 1800.0, 21600.0]:
		for won in [false, true]:
			var reward = Balance.settlement(seconds, 1000000, 1000000, 1000000, 1000, 250, won, true)
			cap_ok = cap_ok and reward.total <= int(floor(seconds / 60.0 * 30)) and reward.total >= 0
	check(cap_ok, "All outcomes and extreme scores obey the per-second economy budget")
	check(Balance.settlement(0, 0, 0, 0, 0, 5, false, false).total == 0, "Immediate retries award zero rather than a flat farming allowance")
	check(Balance.settlement(2, 0, 0, 0, 0, 5, false, false).total == 0 and Balance.settlement(5, 0, 0, 0, 0, 5, false, false).total == 0, "Two- and five-second deaths cannot farm the old F-grade allowance")
	var split_total = 0
	for i in 120:split_total += int(Balance.settlement(0.5, 1000000, 1000000, 1000000, 1000, 250, true, true).total)
	check(split_total <= Balance.settlement(60, 1000000, 1000000, 1000000, 1000, 250, true, true).total, "Splitting a minute into retries never increases its maximum yield")
	var repeated = Balance.settlement(1200, 20, 100, 10, 0, 35, true, false)
	var first = Balance.settlement(1200, 20, 100, 10, 0, 35, true, true)
	check(first.total - repeated.total == 50, "First-clear bonus is worth 50 when the run has budget available")
	# Real Run.finish integration: one award, clear history per mission/difficulty.
	store.fresh()
	var mission = db.named("Survival Mission")
	for index in 2:
		var body = Body.new(db)
		var battle = Battle.new(db, body)
		var run = Run.new(db, store, body, battle, mission, 0)
		run.elapsed = 1200
		var old_points = int(store.state.meta)
		run.finish(true)
		check(run.result.reward_breakdown.first_clear == (50 if index == 0 else 0), "Actual settlement tracks first clear once: " + str(index))
		check(store.state.meta == old_points + run.result.meta, "Actual settlement credits the displayed total: " + str(index))
		old_points = int(store.state.meta)
		run.finish(true)
		check(store.state.meta == old_points, "Repeated finish cannot duplicate rewards: " + str(index))
	check(int(Store.new(db, store.path).state.statistics[Balance.clear_key(mission.id, 0)]) == 1, "First-clear history survives a fresh save load")
	var original_catalog: Dictionary = db.read_json("catalog")
	var combat_unchanged = true
	for id in original_catalog:
		var source: Dictionary = original_catalog[id]
		for key in ["CoreHealth", "projectileDamage", "turretRateOfFire", "maxShieldHealth", "shieldRechargeRate"]:
			if source.has(key):combat_unchanged = combat_unchanged and db.asset(id).get(key) == source[key]
	check(combat_unchanged and db.entities == db.read_json("entities"), "Economy changes preserve original weapon, boss and enemy health/attack data")
	var report = {"passed":checks.all(func(row):return row.passed), "checks":checks, "paid_research_count":researched.size(), "research_cost":research_cost, "total_cost":total, "minimum_active_minutes":minimum_minutes}
	DirAccess.make_dir_recursive_absolute("res://artifacts/economy-20261030")
	FileAccess.open("res://artifacts/economy-20261030/validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify({"passed":report.passed, "checks":checks.size(), "research_cost":research_cost, "total_cost":total, "minimum_active_minutes":minimum_minutes}))
	quit(0 if report.passed else 1)
