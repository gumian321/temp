extends "res://tests/test_wide_sweep_tiles.gd"
var native_queries=0
func make_candidate_world():
	var candidate=super.make_candidate_world();candidate.use_native_sweep=true;candidate.native_available=candidate.native_accel.ready();return candidate
func compare(old,current,a:Vector2,b:Vector2,r:float):
	super.compare(old,current,a,b,r);native_queries=current.native_accel.stats().queries
func candidate_valid(candidate)->bool:return candidate.native_available and native_queries>0
func candidate_stats(candidate)->Dictionary:return {"wide_sweep_tiles":candidate.use_wide_sweep_tiles,"native_loaded":candidate.native_available,"native_queries":native_queries}
func report_path()->String:return "res://artifacts/native-wide-sweep-tiles-report.json"
