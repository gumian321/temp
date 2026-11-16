extends SceneTree
const Direction=preload("res://scripts/battle_replay_direction.gd")
func _initialize():
	var actors=[{"kind":"AIBossUnit","position":Vector2(10,0),"hp":1.0},{"kind":"AIBossUnit","position":Vector2(-20,0),"hp":1.0}]
	var checks=[]
	checks.append(Direction.choose(Vector2.ZERO,Vector2.UP,actors,"velocity")==Vector2.UP)
	checks.append(Direction.choose(Vector2.ZERO,Vector2.UP,actors,"away-boss")==Vector2.LEFT)
	actors[0].hp=0
	checks.append(Direction.choose(Vector2.ZERO,Vector2.UP,actors,"away-boss")==Vector2.RIGHT)
	actors[0].hp=1;actors[0].role="friendly";actors[1].position=Vector2.ZERO
	checks.append(Direction.choose(Vector2.ZERO,Vector2.UP,actors,"away-boss")==Vector2.UP)
	checks.append(Direction.choose(Vector2.ZERO,Vector2.ZERO,[],"away-boss")==Vector2.RIGHT)
	checks.append(Direction.choose(Vector2.ZERO,Vector2(NAN,INF),[],"velocity")==Vector2.RIGHT)
	var report={"passed":checks.all(func(value):return value),"checks":checks,"scope":"Deterministic diagnostic input heading only; ordinary gameplay does not use it"}
	print(JSON.stringify(report));quit(0 if report.passed else 1)
