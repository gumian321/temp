extends "res://tests/test_rogue_progression.gd"
func run_tests():
	var fixtures={
		"storm":["chain","orb","hunter","nest","conductor","static","mark","haste","critical","vitality"],
		"blade":["lance","blade","hunter","nest","critical","hemorrhage","mark","haste","stride","vitality"],
		"plague":["pool","spore","lance","orb","infection","mire","critical","haste","stride","vitality"],
		"brood":["hunter","nest","lance","blade","mark","swarm","critical","haste","stride","vitality"]}
	for family in fixtures:
		var run=Run.new();run.start(88231,"centipede",false)
		for id in fixtures[family]:run.build[id]=4
		run.level = 28
		run.next_xp = Run.Balance.experience_required(run.level)
		run._update_max_health()
		run.hp = run.max_hp
		run.elapsed=1199;run.boss_index=3;run.next_elite=100000
		var input={"move":Vector2.RIGHT,"dash":false}
		for frame in 3600:
			if run.state=="choice":draft(run,family)
			if run.state in ["victory","dead"]:break
			if frame%4==0:input=movement(run)
			var aim = Vector2.ZERO
			if not run.boss.is_empty() and run.view_rect().has_point(run.boss.pos): aim = run.pos.direction_to(run.boss.pos)
			run.tick(.05, input.move, input.dash, aim)
		var report={"family":family,"state":run.state,"elapsed":snappedf(run.elapsed,.1),"final_boss_hp":run.boss.get("hp",0),"boss_kills":run.boss_kills,"hp":snappedf(run.hp,.1),"damage_taken":run.damage_taken,"patterns":run.metric.boss_patterns,"max_density":run.metric.max_enemies,"all_spawns_outside":run.metric.spawned==run.metric.outside_spawns,"scope":"Curated legal max-rank build with full health at 19:59; normal damage, movement, drops and boss simulation. This verifies the endgame fixture, not twenty uninterrupted minutes of human play."}
		print("ROGUE_ENDGAME=",JSON.stringify(report))
		if run.state!="victory" or run.boss_kills!=1 or not report.all_spawns_outside:
			failed=true;printerr("FAIL: endgame route did not win: ",family)
	print("ROGUE_ENDGAME_PASSED=",not failed)
	quit(1 if failed else 0)
