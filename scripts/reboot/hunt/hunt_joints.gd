extends "res://scripts/reboot/hunt/hunt_growth.gd"
## 内环器官的可动甲片。虫身与玩家挂点共用局部轴，配色和零件随姿态转动。
## 跨过关节的零件用两端求方向，不能把整套轮廓一同缩放。

func _pincer_digit(hinge: Vector2,d: float,w: float,b: float,open: float,snap: float,tint := Color.WHITE):
	var at := off(hinge,d,0.03*w,b*w*(0.048+0.021*open))
	var turn := d+b*(0.142*open-0.091*snap)
	# 黑背红肌腱包着主齿，靠根部的短齿先扣下。
	graft("crush",at,turn,0.773*w,-b*(0.91-0.16*snap),tint)
	var pin := off(at,turn,w*0.165,0.022*b*w)
	graft("latch",pin,turn-b*(0.34+0.26*snap),w*0.32,-b*0.84,tint)

func _pincer_knuckle(at: Vector2,d: float,w: float,s: float,draw: float,hit: float,tint := Color.WHITE):
	var wrist := off(at,d,-w*(0.20-0.11*hit),s*w*(0.044-0.067*hit))
	graft("gauntlet",wrist,d+s*(0.36*draw-0.15*hit),w*0.463,s*1.27,tint)
	var joint := off(at,d,0.087*w)
	graft("yoke",off(joint,d,-w*0.135),d-s*(0.28+0.32*draw),w*0.27,s*1.29,tint)
	var lock:=d+s*(0.59*draw-0.38*hit+0.07)
	graft("jawCuff",wrist,lock,w*(0.41-0.061*hit),s*1.57,tint)
	var pin:=off(joint,d,w*0.045,s*w*0.061)
	graft("jawStop",pin,lock-s*(0.78+0.63*hit),w*(0.16+0.079*hit),-s*1.48,tint)

func _bell_plates(at: Vector2,d: float,w: float,load: float,thrust: float,tint := Color.WHITE):
	# 挤压时左右棘板向外张，发力合成向前的脊梁，角尖不超出撞墙坐标。
	var main := off(at,d,-0.054*w)
	for side: float in SIDES:
		var seat := off(main,d,w*(0.10+0.135*thrust-0.058*load),side*w*0.073)
		var angle := d+side*(0.44+0.842*load-0.26*thrust)
		graft("ramFlap",seat,angle,w*(0.495-0.069*load),side*1.21,tint)
	graft("ramBlade",main,d,w*0.897,1.135,tint)
	graft("bellows",off(at,d,-0.12*w),d,0.295*w,1.67+0.45*load,tint)
	for s: float in SIDES:
		var pivot:=off(at,d,0.096*w,s*0.066*w)
		var collar:=d+s*(2.74-1.06*load+0.27*thrust)
		graft("bellRuff",pivot,collar,w*(0.29+0.15*load),s*1.37,tint)
	if thrust>0.0:
		slip(off(main,d,w*0.24),off(main,d,w*0.81),0.104*w,0.93*thrust,GOLD)

func _grapnel(at: Vector2,d: float,w: float,lock: float,turn: float,tint := Color.WHITE):
	var wrist := off(at,d,0.112*w)
	var hold := clampf(lock+turn*0.74,0,1)
	var back := d-(0.417+0.98*hold)
	graft("barb",wrist,back,w*(0.43+0.139*hold),-1.04,tint)
	graft("gorgon",at,d,0.87*w,1.37,tint)
	graft("reel",off(at,d,-0.111*w),d+0.151*turn,0.402*w,1.05,tint)
	var pin := off(at,d,0.62*w,-0.13*w)
	graft("anchorBeak",pin,d+PI-0.15-0.71*turn-0.92*lock,w*(0.33+0.22*lock),-1.44,tint)
	graft("anchor",off(at,d,0.22*w,0.07*w),d+0.12+0.52*hold,w*0.36,1.16,tint)

func _scythe(hinge: Vector2,tip: Vector2,side: float,order: int,heat: float,tint := Color.WHITE):
	var angle := hinge.angle_to_point(tip)
	var size := hinge.distance_to(tip)
	var k := 0.87 if order==1 else 0.66
	var bend := 0.084*side*(1.0+heat)
	graft("sickle",hinge,angle-bend,size,side*k,tint)
	# 只有主刃有反向小翼，收扇时折回脊背。
	if order==1:
		var pin := off(hinge,angle,0.19*size,0.094*side*size)
		graft("windBack",pin,angle+side*(0.79-0.64*heat),size*0.63,-side*1.07,tint)
	elif order==2:
		graft("windBack",hinge,angle+side*(0.18+0.27*heat),size*0.65,side*0.93,tint)

func _maul(head: Vector2,d: float,w: float,open: float,bite: float,tint := Color.WHITE):
	var axis := d-0.41*open+0.16*bite
	var turn := axis+0.172
	# 六枚朝外翻的钝凿绕锤心转动。铁心先停，重齿再压下。
	for j in 6:
		var theta := turn+TAU*j/6.0
		var base := off(head,theta,w*0.214)
		var tilt := 0.81-0.60*open-0.38*bite
		graft("chisel",base,theta+tilt,w*(0.237+0.123*open+0.061*bite),1.33,tint)
	graft("hammer",off(head,axis,-0.448*w),axis,0.88*w,1.17,tint)
	graft("yoke",off(head,axis,-0.19*w),axis+0.114*open,0.362*w,1.05,tint)
	for s: float in SIDES:
		var grip:=off(head,axis,-0.12*w,s*w*0.074)
		graft("chainGrip",grip,axis+s*(2.83-0.67*open+0.48*bite),w*(0.32+0.046*open),s*1.26,tint)
	if bite>0.001: hot_tip(head,d,w*0.116,w*0.05,GOLD,bite)

func _shield_face(at: Vector2,d: float,w: float,s: float,load: float,open: float,impact: float,tint := Color.WHITE):
	var hinge := off(at,d,-w*0.054)
	var axis := d-0.041*s*impact
	var split := 0.085+0.29*open-0.118*load
	# 两片甲壳向侧面张开，内撑从根部旋出顶住盾缘。
	for j: float in SIDES:
		var corner := off(hinge,axis,w*0.213,w*j*(0.079+0.017*open))
		graft("buttress",corner,axis+j*split,w*(0.655-0.051*load),j*0.78,tint)
	graft("bastion",hinge,axis,w*(0.86+0.04*open),s*1.04,tint)
	graft("hinge",off(hinge,axis,-w*0.052),axis,w*0.35,s*(1.21+0.25*open),tint)
	var bar := off(hinge,axis,w*0.305)
	graft("stake",bar,axis+s*(0.121-0.302*impact),w*(0.42+0.149*open),s*1.06,tint)
	var dog:=off(hinge,axis,w*0.139,s*w*0.042)
	graft("doorDog",dog,axis+s*(2.82-0.74*open+0.56*impact-0.37*load),w*0.31,-s*1.39,tint)
	if impact>0: slip(at,off(at,d,w*0.82),10,impact,Color("#bdf2ff"))

func _spindle(at: Vector2,d: float,w: float,draw: float,taut: float,roll: float,tint := Color.WHITE):
	var spindle := off(at,d,w*0.119)
	for s: float in SIDES:
		var arm := off(spindle,d,w*0.152,0.056*w*s)
		var theta := d+s*(0.27+0.762*draw-0.186*taut)
		graft("prong",arm,theta,w*0.57,s*0.84,tint)
	graft("loom",off(at,d,-w*0.054),d,w*0.593,1.37,tint)
	var pin := off(at,d,w*0.229)
	var axis := d+roll
	graft("shuttle",off(pin,axis,-w*0.192),axis,w*0.384,1.23,tint)
	graft("lineClutch",off(spindle,d,w*(0.16-0.18*taut)),d+0.25*sin(roll),w*0.37,1.35,tint)

func _wax_sac(at: Vector2,d: float,w: float,s: float,mouth: Vector2,nozzle: float,inflation: float,fire: float,ice: bool,tint := Color.WHITE):
	var key := "icyTallow" if ice else "tallow"
	var tube := "icySpout" if ice else "spout"
	var distance := at.distance_to(mouth)
	var y := 1.39+0.54*inflation-0.27*fire
	var dir := d+0.071*s*(inflation-fire)
	var behind := off(at,dir,-0.104*w)
	graft(key,behind,dir,distance+0.109*w,s*y,tint)
	var lip := off(mouth,nozzle,-0.119*w)
	graft(tube,lip,nozzle,w*(0.34-0.048*fire+0.028*inflation),1.12*s,tint)
	var peel:=nozzle+s*(2.87-0.84*fire+0.11*inflation)
	graft("waxPeel",lip,peel,w*(0.38+0.086*inflation),s*1.24,Color("#b9dfff") if ice else tint)
	for j in 3:
		var socket := off(behind,dir,w*(0.12+0.134*j),w*s*y*(0.086 if j==0 else 0.11))
		var angle := dir+s*(2.49-inflation*0.68+0.11*j-0.09*fire)
		graft("wick",socket,angle,0.23*w,s*1.14,Color("#91d8ff") if ice else tint)

func _branch_tip(mid: Vector2,end: Vector2,s: float,j: int,w: float,charge: float,hit: float,tint := Color.WHITE):
	var turn := mid.angle_to_point(end)
	var split := (1.0 if j%2 else -1.0)*s
	var length := w*(0.216+0.071*charge+0.03*hit)
	var angle := turn+split*(0.13+0.34*charge-0.16*hit)
	var origin := off(end,angle,-0.51*length)
	graft("coil",origin,angle,length,split*(1.02+0.23*charge),tint)
	graft("thunderTongue",off(end,angle,-w*0.062),angle-split*0.57*hit,w*(0.16+0.18*charge),split*1.33,tint)

func _prism_core(at: Vector2,d: float,w: float,vent: float,recoil: float,tint := Color.WHITE):
	var root := off(at,d,0.037*w)
	var joint := off(root,d,w*0.19)
	var size := w*(0.68+0.10*vent-0.067*recoil)
	for side: float in SIDES:
		var angle := d+side*(0.338+0.722*vent+0.13*recoil)
		graft("lenswing",joint,angle,w*0.464,side*1.07,tint)
	var turn := d+0.095*recoil
	graft("faceted",root,turn,size,1.01,tint)
	graft("stem",off(at,d,-w*0.084),d,w*0.309,1.42,tint)

func _prism_shutters(at: Vector2,d: float,w: float,vent: float,recoil: float,tint:=Color.WHITE):
	for s: float in SIDES:
		for j in 2:
			var open:=smoothstep(0.21*j,0.72+0.23*j,vent)
			var hinge:=off(at,d,w*(0.49+0.101*j-0.047*recoil),s*w*(0.069+0.059*open))
			var angle:=d+s*(0.14+0.24*j+(0.55+0.48*j)*open-0.27*recoil)
			graft("prismGate",hinge,angle,w*(0.36-0.087*j),s*1.22,tint)
