extends RefCounted
## Pure diagnostic input selection; ordinary gameplay never calls this helper.
static func choose(at:Vector2,velocity:Vector2,actors:Array,mode:String)->Vector2:
	var direction=velocity.normalized()
	if mode=="away-boss":
		var best=INF;var away=Vector2.ZERO
		for actor:Dictionary in actors:
			if actor.get("kind","")!="AIBossUnit" or float(actor.get("hp",0))<=0 or actor.get("role","")=="friendly":continue
			var offset=at-Vector2(actor.position);var distance=offset.length_squared()
			if is_finite(distance) and distance>0 and distance<best:best=distance;away=offset
		if not away.is_zero_approx():direction=away.normalized()
	return Vector2.RIGHT if direction.is_zero_approx() or not direction.is_finite() else direction
