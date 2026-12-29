extends RefCounted
## Permanent purchases and settlement share one table. Unlocks add cards to the
## reward pool; enemy stats and player weapon stats are outside this overlay.
static var _rules: Dictionary = {}

static func rules() -> Dictionary:
	if _rules.is_empty():
		_rules = JSON.parse_string(FileAccess.get_file_as_string("res://data/progression_balance.json"))
	return _rules

static func install(db):
	var config = rules()
	db.stores.UpgradeTreeDataStore = config.research.duplicate(true)
	for asset in db.catalog.values():
		var asset_name = str(asset.get("name", ""))
		if asset.get("class") == "Mission" and config.mission_costs.has(asset_name):
			asset.MissionCost = int(config.mission_costs[asset_name])
		if config.research_costs_by_name.has(asset_name):
			asset.rewardOverrideCost = int(config.research_costs_by_name[asset_name])

static func character_price(id: String) -> int:
	return int(rules().character_costs.get(id, -1))

static func clear_key(mission_id: String, difficulty: int) -> String:
	return "clear_" + mission_id + "_" + str(difficulty)

static func settlement(seconds: float, kills: int, scraps: int, packs: int, bosses: int, rating_points: int, victory: bool, first_clear: bool) -> Dictionary:
	var config: Dictionary = rules().settlement
	var minutes = maxf(0.0, seconds) / 60.0
	var reward = {
		"time": int(floor(minutes * float(config.points_per_minute))),
		"combat": int(maxi(0, kills) / int(config.kills_per_point)) + int(maxi(0, scraps) / int(config.scraps_per_point)) + maxi(0, packs) * int(config.points_per_pack),
		"bosses": maxi(0, bosses) * int(config.points_per_boss),
		"rating": int(floor(maxi(0, rating_points) * float(config.rating_multiplier) * minf(1.0, maxf(0.0, seconds) / float(config.rating_warmup_seconds)))),
		"victory": int(config.victory_points) if victory else 0,
		"first_clear": int(config.first_clear_points) if victory and first_clear else 0,
		"cap": int(floor(minutes * float(config.maximum_points_per_minute)))
	}
	var total = 0
	for key in ["time", "combat", "bosses", "rating", "victory", "first_clear"]:
		total += int(reward[key])
	reward.unclamped = total
	reward.total = mini(total, int(reward.cap))
	reward.capped = total > int(reward.cap)
	return reward
