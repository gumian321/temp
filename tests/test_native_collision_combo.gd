extends "res://tests/test_native_wide_sweep_tiles.gd"
var overlap_comparisons=0
var movement_comparisons=0
func make_candidate_world():
	var candidate=super.make_candidate_world();candidate.use_native_overlap=true;return candidate
func compare(old,current,a:Vector2,b:Vector2,r:float):
	super.compare(old,current,a,b,r)
	var expected=old.wall_blocked(a,r);var actual=current.wall_blocked(a,r)
	comparisons+=1;overlap_comparisons+=1
	if expected!=actual and differences.size()<8:differences.append({"overlap":a,"radius":r,"expected":expected,"actual":actual})
	if r>=64 and r<=128 and comparisons%37==0:
		var expected_move=old.move(a,b,r);var actual_move=current.move(a,b,r)
		comparisons+=1;movement_comparisons+=1
		if expected_move!=actual_move and differences.size()<8:differences.append({"movement_from":a,"to":b,"radius":r,"expected":expected_move,"actual":actual_move})
func candidate_valid(candidate)->bool:return super.candidate_valid(candidate) and candidate.native_accel.stats().overlapQueries>0 and movement_comparisons>0
func candidate_stats(candidate)->Dictionary:
	var result=super.candidate_stats(candidate)
	result.overlap_comparisons=overlap_comparisons;result.movement_comparisons=movement_comparisons
	result.native_overlap_queries=candidate.native_accel.stats().overlapQueries
	return result
func report_path()->String:return "res://artifacts/native-collision-combo-report.json"
