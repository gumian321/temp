extends "res://tests/test_cave_sweep_neighborhoods.gd"
func make_candidate_world():
	var candidate=World.new();candidate.use_wide_sweep_tiles=true;return candidate
func candidate_stats(candidate)->Dictionary:return {"wide_sweep_tiles":candidate.use_wide_sweep_tiles}
func report_path()->String:return "res://artifacts/wide-sweep-tiles-report.json"
