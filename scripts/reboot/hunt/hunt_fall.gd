extends RefCounted
## 武器脱离时保存最后一帧落脚点，躯体单独着地。全程只读战斗时钟。
const Roll = preload("res://scripts/reboot/reboot_turnover.gd")
const Feet = preload("res://scripts/reboot/hunt/hunt_footing.gd")
const LIFE := 1.42
const WINGS := [3,4,9,10,13,14,18,21,22,23,25]
const WIDTHS := [0.0,0.47,0.59,0.28,0.34,0.422,0.50,0.52,0.45,0.46,0.41,
	0.52,0.30,0.45,0.37,0.34,0.56,0.50,0.51,0.36,0.26,
	0.37,0.46,0.31,0.46,0.39,0.54,0.29,0.50,0.51,0.52]
var n: int
var w: float
var axis: float
var source: Vector2
var travel: Vector2
var height: float
var roll: Roll
var hips := PackedVector2Array()
var knees := PackedVector2Array()
var tips := PackedVector2Array()
var count: int
var phase: float
var start_offset := Vector2.ZERO
var pincers := Vector2.ZERO

func _init(e:Dictionary, kick:Vector2, drop:Vector2, now:float, cave):
	n=e.prey
	source=e.pos
	axis=e.angle
	phase=e.get("walk",0.0)
	w=(108.0 if n==2 else 98.0)*float(e.get("body_scale",1.0))
	var across := Vector2.DOWN.rotated(axis)
	# 从掉落相反侧滚下，避免腹面被武器的光盖住。贴墙时收住横向位移。
	var side := -signf(across.dot(drop-source))
	if side==0.0: side = 1.0 if n%2 else -1.0
	var drift := (kick*0.23+across*side*0.396)*w
	travel = cave.move(source,source+drift,20.0)-source
	height = 22*sin(PI*clampf((e.get("air_until",0.0)-now)/0.48,0.0,1.0))
	roll=Roll.new(side,WIDTHS[n],1.14 if n==27 else 1.0,8 if n==15 else (4 if n in [7,29] else 5))
	roll.pigment=Color.WHITE.lerp(e.get("color",Color.WHITE),0.75)
	match n:
		1,2,6,8,11,16,17,18,24,26,28: roll.abdomen=Roll.WING_CASE
		7,29: roll.abdomen=Roll.SPIDER
		3,4,12,14,20,23,25: roll.abdomen=Roll.WAIST
	var gait:Feet=e.get("footing")
	if gait==null: gait=Feet.new(n,source,axis)
	count=gait.pairs
	# 优先接住最后实际画出来的姿态，包含攻击前探、收招和架起的足。
	# 屏外击杀或没有画面的战斗用模拟落点重建。
	if now-gait.drawn_at<=0.12 and gait.shell.origin.distance_to(source)<w*0.65:
		start_offset=gait.shell.origin-source+Vector2(0,height)
		axis=gait.shell.get_rotation()
		pincers=gait.pincers
		var local:=gait.shell.inverse()
		for i in range(0,gait.joints.size(),3):
			hips.append((local*gait.joints[i])/w)
			knees.append((local*gait.joints[i+1])/w)
			tips.append((local*gait.joints[i+2])/w)
		return
	for s:float in [-1.0,1.0]:
		for j in count:
			var f:=float(j)/(count-1)-0.5
			var hip:=Vector2(f*0.43,s*0.116)
			var foot:=gait.toe(j,s,Vector2.ZERO,0.0,1.0)
			var knee:=gait.knee(j,s,hip,foot,0,1.0)
			hips.append(hip)
			knees.append(knee)
			tips.append(foot)

func draw(art,age:float):
	if age<0.0 or age>=LIFE: return
	roll.pose(age/LIFE)
	var ground := source+travel*roll.toss
	var jump := height*(1.0-roll.toss)+w*0.224*roll.lift
	var center := ground-Vector2(0,jump)+start_offset*(1.0-roll.toss)
	var a := axis+roll.turn
	var mat:Transform2D = art.frame*Transform2D(a,Vector2.ONE*w,0,center)
	var col := Color(1.0,0.96,0.91,roll.fade)
	var ink := Color(0.95,0.91,0.90,roll.fade)
	art.shade(ground,w*0.71,w*0.42,a,(0.92-0.43*roll.lift)*roll.fade)
	if n==30:
		_worm(art,mat,col)
		art.g.draw_set_transform_matrix(art.frame)
		return
	if n in WINGS: _wings(art,center,a,ink)
	if n==27:
		for f:float in [-1.0,0.0,1.0]:
			var root := center+roll.project(Vector2(-0.48,0.075*f),0.0).rotated(a)*w
			art.graft("splitBristle",root,a+PI+f*(0.32-0.14*roll.belly)+0.18*roll.s,0.53*w,0.76,ink)
	_legs(art.g,mat,ink,false)
	roll.shell(art.g,mat,col)
	# 背面滚向远侧。过侧缘后由真实腹板接过，不倒印背甲。
	if roll.c>0.02:
		var back := Transform2D(0,Vector2(1.0,roll.c)/w,0,Vector2(0,-roll.s*roll.girth*0.29))
		var old:Transform2D=art.frame
		art.frame=mat*back
		if n<=20:
			art.spr("nail_crawler" if n==1 else "b%d"%n,Vector2.ZERO,w,0,0,0.5,0.5,col)
		else:
			art.graft(art.DEEP_BODY[n-21],Vector2(-0.66 if n==27 else -0.56,0)*w,0,w*(1.14 if n==27 else 0.94),0.84 if n==27 else 1.0,col)
			art.graft("deepHead%d"%n,Vector2(0.202*w,0),0,0.36*w,1.56,col)
		art.frame=old
	_legs(art.g,mat,ink,true)
	if n==5:
		var hold := pincers*(1.0-smoothstep(0.015,0.20,roll.u))
		art.scorpion(mat,hold.x,hold.y,ink,roll)
	art.g.draw_set_transform_matrix(art.frame)

func _legs(canvas:CanvasItem, mat:Transform2D, col:Color, top:bool):
	var thick:=0.073 if n in [12,15,20,27] else (0.122 if n in [2,5,6,11,19,26] else 0.096)
	for s:float in [-1.0,1.0]:
		if roll.above(s)!=top: continue
		for j in count:
			var i:=j+(count if s>0 else 0)
			var f:=float(j)/(count-1)-0.5
			var pts:=roll.leg(hips[i],knees[i],tips[i],s,f,j)
			var size:=thick*s*(-1.0 if roll.c<0 else 1.0)
			Roll.link(canvas,mat,Roll.FEMUR,pts[0],pts[1],size*1.29,col)
			Roll.link(canvas,mat,Roll.SHIN,pts[1],pts[2],size,col)
			Roll.link(canvas,mat,Roll.HOOK,pts[2],pts[3],size*0.81,col)

func _wings(art,center:Vector2,a:float,col:Color):
	var closed := smoothstep(0.0,0.46,roll.u)
	for s:float in [-1.0,1.0]:
		var at := center+roll.project(Vector2(0.04,s*0.096),0.07).rotated(a)*w
		var wing := "moth_wing" if n in [10,14,25] else ("queen_wing" if n in [4,9] else "wasp_wing")
		var hinge := 2.07+0.62*closed+0.19*sin(roll.u*36+s)*(1.0-closed)
		var span := 0.74+0.096*(1.0-closed)
		var spread := 0.43 if n in [10,14,25] else 0.30
		var angle := a+Vector2(cos(hinge),s*sin(hinge)*roll.c+0.28*roll.s).angle()
		var bias := s*(0.22+0.78*absf(roll.c))*(-1.0 if roll.c<0.0 else 1.0)
		var tone := Color(col,col.a*(0.83-0.14*closed))
		if n>=21:
			art.graft("mothMantle" if n==25 else "flakeWing",at,angle,w*span,bias*(2.05 if n==22 else 1.42),tone)
			if n==25: art.graft("wingShield",at,angle+s*0.47*roll.c,w*span*0.87,bias*1.34,tone)
			if n==23: art.spr(wing,at,w*span,w*bias*spread,angle+s*0.26*roll.c,0.1,0.5,tone)
		else:
			art.spr(wing,at,w*span,w*bias*spread,angle,0.1,0.5,tone)

func _worm(art,mat:Transform2D,col:Color):
	# 沙蠕没有步足。沿脊柱由头到尾依次侧翻，尾节带着原本的波形蜷起。
	for i in range(5,-1,-1):
		var f:=i/5.0
		var wave:float=art.time*5.26+phase*0.52-i*1.06
		var twist:=smoothstep(0.055+0.028*i,0.346+0.028*i,roll.u)
		var p:=Vector2(-0.12-f*(0.71-0.16*twist),f*lerpf(0.145*sin(wave),0.45*roll.side*f,twist))
		var a:=lerp_angle(0.34*f*cos(wave),-0.95*roll.side*f,twist)
		var section:=mat*Transform2D(a,p)
		var size:=0.62-0.34*f
		if twist<0.52:
			var old:Transform2D=art.frame
			art.frame=section*Transform2D(0,Vector2.ONE/w,0,Vector2.ZERO)
			art.graft("sandRib",Vector2.ZERO,0,size*w,1.89-1.12*twist,col)
			art.frame=old
		if twist>0.18:
			Roll.tile(art.g,section,Roll.RIDGE,Vector2(0.105,0),Vector2(0.277,size*0.84),0,col)
		if twist>0.45:
			Roll.tile(art.g,section,Roll.TIP if i==5 else Roll.STERNITE,Vector2(0.117,0),Vector2(0.24,size*0.80),0,Color(col,col.a*smoothstep(0.45,0.87,twist)))
		for s:float in [-1.0,1.0]:
			var pin:=Vector2(0.09,s*size*0.276)
			Roll.tile(art.g,section,Roll.HOOK,pin,Vector2(size*0.30,s*0.12),s*(2.33+0.77*twist),col)
	Roll.tile(art.g,mat,Roll.RIDGE,Vector2(0.144,0),Vector2(0.34,0.465),0,col)
	if roll.c>0.0:
		var saved:Transform2D=art.frame
		art.frame=mat*Transform2D(0,Vector2.ONE/w,0,Vector2.ZERO)
		art.graft("deepHead30",Vector2(0.086*w,0),0,0.55*w,1.64*(0.30+0.70*roll.c),col)
		art.frame=saved
	else:
		Roll.tile(art.g,mat,Roll.FACE,Vector2(0.313,0),Vector2(0.53,0.52-0.135*absf(roll.s)),0,col)
