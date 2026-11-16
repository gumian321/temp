extends "res://tests/test_native_collision_combo.gd"
func make_candidate_world():
	var candidate=super.make_candidate_world();candidate.use_native_small_sweeps=true;return candidate
func candidate_stats(candidate)->Dictionary:
	var result=super.candidate_stats(candidate);result.native_small_sweeps=candidate.use_native_small_sweeps;return result
func report_path()->String:return "res://artifacts/native-small-sweeps-report.json"
