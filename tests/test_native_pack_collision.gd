extends "res://tests/test_native_small_sweeps.gd"
func make_candidate_world():
	var candidate=super.make_candidate_world();candidate.native_accel.use_native_edge_pack=true;return candidate
func candidate_valid(candidate)->bool:return super.candidate_valid(candidate) and candidate.native_accel.stats().native_packs>0
func candidate_stats(candidate)->Dictionary:
	var result=super.candidate_stats(candidate);result.packing=candidate.native_accel.stats();return result
func report_path()->String:return "res://artifacts/native-pack-collision-report.json"
