extends RefCounted
## A continuous flexible centreline; the root follows the organ and the tip lags.
## Kept inside the existing secretion corridor, so damage/range stay unchanged.
const CombatArt=preload("res://scripts/combat_art.gd")
const SEGMENTS=24

static func advance(state:Dictionary,root:Vector2,axis:Vector2,reach:float,dt:float)->PackedVector2Array:
	axis=axis.normalized()
	if axis.is_zero_approx():axis=Vector2.RIGHT
	state.clock=float(state.get("clock",0))+maxf(0,dt)
	var side=axis.orthogonal()
	var points:PackedVector2Array=state.get("points",PackedVector2Array())
	var fresh=points.size()!=SEGMENTS+1 or points[0].distance_to(root)>reach*1.5
	if fresh:points.resize(SEGMENTS+1)
	var phase=float(state.clock)*8.0+float(state.get("phase",0))
	for i in range(SEGMENTS+1):
		var t=float(i)/SEGMENTS
		var offset=sin(phase-t*6.5)*reach*.145*t*sin(t*PI*.8)
		var desired=root+axis*reach*t+side*offset
		if fresh:points[i]=desired
		else:points[i]=points[i].lerp(desired,1-exp(-(25.0-14.0*t)*maxf(0,dt)))
		# Steering cannot make the visible whip hit behind its real firing cone.
		var along=clampf((points[i]-root).dot(axis),0,reach)
		var across=clampf((points[i]-root).dot(side),-along*.18,along*.18)
		points[i]=root+axis*along+side*across
	points[0]=root
	for pass_index in 3:
		var previous=points.duplicate()
		for i in range(1,SEGMENTS):points[i]=previous[i].lerp((previous[i-1]+previous[i+1])*.5,.4)
	state.points=points;state.idle=0.0
	return points

static func paint(canvas,points:PackedVector2Array,zoom:float,color:Color,accent:Color,alpha:float=1.0,retraction:float=1.0):
	if points.size()<2:return
	var root=points[0];var curve=PackedVector2Array()
	for point in points:curve.append(canvas.world(root+(point-root)*retraction))
	CombatArt.stroke(canvas,"stream",curve,8.0*zoom,Color(color,alpha))
