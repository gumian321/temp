extends "res://scripts/reboot/hunt/hunt_paint.gd"
## 外生部件的坐标都量自对应的活动关节，100 单位是当前父件的宽度。
## 所有武器用同一把尺，刃尖、喷口、链甲可以分别随父件开合。
const HUES := ["#ffcf70","#ff9168","#ffcf69","#84edce","#d1bcff","#ff8c6c","#9fe9ff","#ff8478","#ffcf53","#d3b4ff","#a2feff","#a2f8ff"]
const Crown = preload("res://scripts/reboot/hunt/hunt_crown.gd")
var root_pos := Vector2.ZERO
var axis := 0.0
var unit := 1.0
var hand := 1.0
var dye := 0

static func ratio(id: String) -> float:
	return 1.0/Vector2(crops[id].region.size).aspect()

func bind_piece(n: int, p: Vector2, d: float, width: float, side: float):
	root_pos=p
	axis=d
	unit=width*0.01
	hand=side
	dye=n

func point(x: float,y := 0.0) -> Vector2:
	return off(root_pos,axis,x*unit,y*unit*hand)

func part(kind: String, x: float, y: float, len: float, wide: float, turn := 0.0, tint := -1) -> Vector2:
	var p := point(x,y)
	var d := axis+hand*turn
	bone(kind,dye if tint<0 else tint,p,len*unit,wide*unit*hand,d)
	return off(p,d,len*0.823*unit)

func jewel(p: Vector2,r: float,j := 0.0,k := 0.68,tint := -1):
	var hue := dye if tint<0 else tint
	glint(p,axis+hand*j,r*unit,Color(HUES[hue]),k*(0.77+0.23*sin(time*4.7+dye+j)))

func growth_cable(n: int,line: PackedVector2Array,level: float,hot: float):
	if level<=0.01 or line.size()<2: return
	var lens := Cord.lengths(line)
	var len := lens[-1]
	if len<2: return
	var count := clampi(roundi(len/21.0),3,12)
	for j in count:
		var progress := (j+0.54)/count
		var p := Cord.sample_at(line,lens,progress*len)
		var a := Cord.sample_at(line,lens,(progress-0.14/count)*len).angle_to_point(Cord.sample_at(line,lens,(progress+0.14/count)*len))
		var s := 1.0 if j%2 else -1.0
		var k := (0.87+0.13*cos(j*1.6))*sat(level)
		var extra := k*sat(level-1)
		if n==3:
			var swing := 0.13*sin(3.1*time-0.45*j)-hot*0.28
			if extra>0: bone("spur",3,p,(26+7*level)*extra,-(15+2*level)*extra*s,a-(1.1-swing)*s)
			bone("spur",3,p,(33+10*level)*k,(17+3*level)*k*s,a+(1.2+swing)*s)
			if 22*k>2: spr("coxa",p,22*k,11.44*k*s,a,0.34,0.53)
		else:
			if extra>0: bone("pike",5,p,(32+7*level)*extra,16*s*extra,a+s*(1.1-0.26*hot))
			bone("chine",5,p,(27+3*level)*k,(27+5*level)*k*s,a)

func grow_jaw(base: Vector2,d: float,w: float,b: float,s: float,spread: float,v: Vector3):
	bind_piece(1,base,d,w,b)
	var first := sat(v.y)
	var extra := sat(v.y-1)
	if v.y>0.01:
		for j in 3:
			var x: float = [13,29,45][j]
			var y: float = [6.6,11.6,13.6][j]
			part("canine",x,y,(16+5.6*v.y+(2.2 if j==1 else 0.0))*first,(13.8+1.95*v.y)*first,-1.36+0.11*j)
			if extra>0: part("canine",x+8,10 if j==0 else 13,(13.7+2.4*v.y)*extra,(8+1.37*v.y)*extra,-1.4)
		part("canine",55,12,(23+6*v.y)*first,-(15+2*v.y)*first,0.86)
		if extra>0: part("canine",42,14,(22+5*v.y)*extra,-16*extra,1.06)
	if v.z>0.01 and b==s:
		var roll := 0.043*sin(3*time+0.7*s)
		var k := sat(v.z)
		var tip := part("talon",21,15,81*k,37*k,0.15+roll-0.27*spread)
		part("spur",25,16,45*k,-18*k,0.63+roll)
		jewel(tip,4.1,1,0.5)

func grow_feather(p: Vector2,d: float,w: float,h: float,i: int,s: float,u: float,v: Vector3,back: bool):
	bind_piece(4,p,d,w,s)
	if back:
		if v.z>0.01 and i!=1:
			var b := i-1
			var k := sat(v.z)
			var open := gate(u,0.04,0.23,0.65,0.95)
			var tip := part("talon",8,b*6,79*k,-22*b*k,b*(0.735+0.09*sin(time*2.1+s)+0.13*open),2)
			jewel(tip,5,-0.6*b,0.65+0.3*open,2)
		return
	if v.x<=0.01: return
	var x: float=[49,50,40][i]
	var y: float=[-0.418,-0.133,0.186][i]*absf(h/w)*100
	var bend: float=[-0.036,-0.05,0.27][i]
	var amount := sat(v.x)
	if v.x>1 and i!=1:
		var extra := sat(v.x-1)
		part("spur",x-11,y,(35+5.5*v.x)*extra,13*extra*(1 if i==0 else -1),bend+(i-1)*0.51)
	part("pike" if i==1 else "spur",x,y,(37+13*v.x)*amount,(13+2.6*v.x)*amount*(-1 if i==2 else 1),bend+(i-1)*0.04*sin(time*2.9+i))

func grow_nozzle(mouth: Vector2,d: float,w: float,s: float,fire: float,v: Vector3):
	bind_piece(8,mouth,d,w,s)
	var col := 11 if v.z>0.0 else 8
	if v.y>0.01:
		var k := sat(v.y)
		var sway := 0.052*sin(time*4.7+s)
		for b: float in SIDES:
			var q := part("talon",8,b*6,(30+11*v.y+6*fire)*k,(11+3.5*v.y)*k*b,b*(0.22+0.16*v.y+0.17*fire+sway),col)
			jewel(q,5+v.y,b,0.86,col)
		if v.y>1:
			var extra := sat(v.y-1)
			jewel(part("pike",16,0,(21+7*v.y)*extra,11*extra,sway,col),6,0,0.8,col)
	if v.z>0.01:
		var x := sat(v.z)
		for b: float in SIDES:
			part("prism",-5,b*7,40*x,17*b*x,b*(1.72+0.09*fire),col)
			part("prism",2,b*5,36*x,13*b*x,b*(1.08+0.19*fire),col)
		part("prism",5,0,22*x,16*x,0,col)

func breath() -> float:
	return 0.05*sin(time*2.7+0.57*hand)

func grow_shoulder(v: Vector3, u: float):
	if v.x<=0.01: return
	var x := sat(v.x)
	var y := sat(v.x-1.0)
	var flex := gate(u,0.015,0.2,0.3,0.46)-gate(u,0.36,0.46,0.67,0.98)
	if y>0: part("talon",4,13,(43+10*v.x)*y,-26*y,0.71+0.13*flex-breath())
	part("spur",5,15,(42+11*v.x)*x,(19+3*v.x)*x,1.8+breath()+0.18*flex)
	part("chine",-6,4,(42+7*v.x)*x,(28+5*v.x)*x,0.96+breath()+0.12*flex)

func grow_horn(v: Vector3,u: float,back: bool):
	var press := gate(u,0.023,0.18,0.26,0.42)
	var ram := gate(u,0.24,0.38,0.52,0.9)
	for b: float in SIDES:
		if not back:
			if v.x>0.01: part("pike",13,b*13,23*sat(v.x),12*b*sat(v.x),b*0.86)
			continue
		if v.z>0.01:
			var q := part("talon",41,b*14,73*sat(v.z),-b*34*sat(v.z),b*(2.15+0.26*ram+breath()))
			jewel(q,5,b,0.60)
		if v.x>0.01:
			for j in [2,1,0]:
				var k := sat(v.x-1 if j==2 else v.x)
				if k>0: part("chine",19-j*(12-4*press),b*(9-j*1.7),(32+6*v.x-j*2)*k,b*(21+5*v.x)*k,b*(2.18+0.1*j+0.2*press-0.11*ram))
		if v.y>0.01:
			part("bell",44,b*9,(36+11*v.y)*sat(v.y),b*(18+5*v.y)*sat(v.y),b*(0.77+1.4*breath()+0.19*ram))
			if v.y>1:
				part("spur",63,b*6,(33+8*v.y)*sat(v.y-1),-b*19*sat(v.y-1),b*(0.41-0.1*ram))

func grow_hook(v: Vector3,u: float,back: bool):
	var grab := gate(u,0.33,0.41,0.65,0.87)
	if not back:
		if v.y>0.01:
			for j in 3: part("canine",39+j*11,8-j*0.45,23*sat(v.y),12*sat(v.y),-1.26+0.13*j)
		return
	if v.z>0.01:
		part("pike",35,8,57*sat(v.z),17*sat(v.z),1.91+0.33*grab)
		jewel(part("talon",42,9,80*sat(v.z),39*sat(v.z),1.14+0.49*grab+breath()),5,1,0.67)
	if v.y>1: part("talon",20,6,(51+8*v.y)*sat(v.y-1),-(24+4*v.y)*sat(v.y-1),-1.18+0.31*grab+breath())
	if v.x>0.01:
		part("chine",13,0,(40+9*v.x)*sat(v.x),(27+4*v.x)*sat(v.x),2.55+breath())
		if v.x>1: part("chine",10,-3,(33+6*v.x)*sat(v.x-1),-26*sat(v.x-1),-2.44-breath())
	if v.y>0.01:
		part("talon",32,10,(68+10*v.y)*sat(v.y),-(31+4*v.y)*sat(v.y),-0.88+0.28*grab+breath())

func grow_fan(v: Vector3,u: float):
	if v.y<0.01: return
	var spread := gate(u,0.03,0.23,0.59,0.96)
	for b: float in SIDES:
		part("lace",0,0,(49+11*v.y)*sat(v.y),29*b*sat(v.y),b*(1.93+0.23*spread+breath()))
		if v.y>1:
			part("lace",2,b*4,(46+8*v.y)*sat(v.y-1),b*23*sat(v.y-1),b*(1.23+0.11*spread-breath()))

func grow_mace(v: Vector3,u: float,back: bool):
	if not back:
		if v.x>0.01: part("prism",24,0,(27+5*v.x)*sat(v.x),25*sat(v.x))
		return
	var slam := gate(u,0.11,0.24,0.40,0.68)
	var swing := sin(time*2.7+0.57*hand)
	if v.z>0.01:
		var ready := gate(u,0.21,0.47,0.60,0.81)
		var pivot := point(10,5)
		var d := axis+hand*(2.08+0.19*sin(3*time-0.7)+0.65*ready-0.36*slam)
		var k := unit*sat(v.z)
		var tip := off(pivot,d,(69+6*swing+10*ready)*k)
		var hinge := off(pivot.lerp(tip,0.52),d,0,(9+6*swing)*k)
		limb("shin",pivot,hinge,hand,1.18)
		limb("shin",hinge,tip,-hand,1.24)
		spr("o5",tip,72*k,58*k,d+0.17*swing,0.54,0.5)
		jewel(tip,7,0.36,0.84)
	if v.y>0.01:
		for b: float in SIDES:
			part("chine",3,b*2,(31+5*v.y)*sat(v.y),b*(19+4*v.y)*sat(v.y),b*1.89)
	if v.x>0.01:
		for j in 8:
			var k := unit*sat(v.x-j%2)
			if k<=0: continue
			var d := j*PI/4+0.052*swing-0.09*slam
			bone("pike",5,off(point(43),d,22*unit),(35+9*v.x-j%2*6)*k,(22+3*v.x)*k,d)

func grow_gate(v: Vector3,u: float,planted: bool,back: bool):
	var shut := gate(u,0.015,0.218,0.27,0.431)
	var brace := 1.0 if planted else gate(u,0.29,0.47,0.77,0.98)
	if v.y>1 and back:
		for b: float in SIDES:
			part("chine",27,b*23,(46+8*v.y)*sat(v.y-1),b*39*sat(v.y-1),b*(1.39+0.16*shut-0.12*brace+breath()))
	if v.x>0.01:
		for j in 2:
			var k := sat(v.x-j)
			if k<=0: continue
			if back: part("chine",19+28*j,10,(46+6*v.x)*k,29*k,1.22+0.23*shut+0.07*j)
			else: jewel(part("prism",16+28*j,18,(29+6*v.x)*k,20*k,1.19+0.21*shut),4,j,0.7)
	for b: float in SIDES:
		if back and v.y>0.01:
			part("chine",37,b*19,(57+7*v.y)*sat(v.y),b*(32+5*v.y)*sat(v.y),b*(0.94+0.16*shut-0.12*brace))
		if v.z>0.01:
			if back: part("pike",13,b*10,50*sat(v.z),b*22*sat(v.z),b*(2.12+0.4*brace))
			else: part("pike",62,b*19,60*sat(v.z),b*29*sat(v.z),b*(0.15+0.23*brace+breath()))

func grow_silk(v: Vector3,u: float,base: Vector2,a: float,back: bool):
	var taut := gate(u,0.26,0.37,0.72,0.88)
	var s := hand
	var k := sat(v.z)*unit
	var seat := off(base,a,-3,s*15)
	var hook := off(seat,a,-16,s*(28+5*sin(2.7*time+0.57*s))*k)
	if not back:
		if v.y>0.01:
			jewel(part("pike",61,0,(52+20*v.y)*sat(v.y),(22+3*v.y)*sat(v.y)),4.1,0.22,0.64)
		if k>0.01:
			for b: float in SIDES:
				bone("talon",7,hook,64*k,b*s*24*k,a+s*(1.19+b*(0.61+0.25*taut)))
			spr("seed7",hook,46*k,34*k,a+s*1.87,0.39,0.5)
		return
	if k>0.01: limb("coxa",seat,hook,s,1.24)
	if v.x>0.01:
		var tip := point(4)
		var start := off(base,a,-8,15*s)
		var dir := start.angle_to_point(tip)
		var count := 2+floori(v.x)
		for j in count:
			var thread_pts := PackedVector2Array()
			for i in 20:
				var p := i/19.0
				var r := sin(p*PI)*(11+5*v.x)*unit*sat(v.x)*(1.0-0.67*taut)
				var roll := TAU*(float(j)/count+p*(1+0.37*v.x))-3*time
				thread_pts.append(off(start.lerp(tip,p),dir,0,r*sin(roll)))
			g.draw_polyline(thread_pts,Color("#1b1016"),2.04*unit,true)
			g.draw_polyline(thread_pts,Color("#ffd0a8" if j%2 else "#d84440"),0.64*unit,true)
		for b: float in SIDES:
			if v.x>1: part("talon",40,b*11,(33+6*v.x)*sat(v.x-1),b*24*sat(v.x-1),b*(1.4-0.20*taut-breath()))
			part("bell",19,b*10,(30+8*v.x)*sat(v.x),24*b*sat(v.x),b*(1.94+0.19*taut+breath()))
	if v.z>0.01: part("talon",10,0,46*sat(v.z),21*sat(v.z),2.85+breath())
	if v.y>1:
		for b: float in SIDES: part("spur",66,b*4,(46+7*v.y)*sat(v.y-1),-b*17*sat(v.y-1),b*(0.31+0.16*taut+breath()))

func grow_bladder(v: Vector3,u: float):
	if v.x<0.01: return
	var at := 0.15 if hand<0 else 0.274
	var press := gate(u,at-0.078,at,at+0.073,at+0.19)
	var col := 11 if v.z>0.0 else 8
	for i in 2:
		var k := sat(v.x-i)
		if k<0.001: continue
		var a := (-2.03 if i else -1.05)+breath()-0.09*press
		var x := 13 if i else 34
		var tip := part("seed",x,-15,(45+7*v.x-6*press)*k,-(35+6*v.x+3*press)*k,a,col)
		part("spur",x+4,-11,(38+7*v.x)*k,-18*k,a+0.49,col)
		jewel(tip,5,a,0.57+0.30*press,col)

func _bud(crown: Crown, kind: String, x: float, y: float, span: float, width: float, turn: float) -> Vector2:
	var joint := crown.socket(x,y)
	var d := joint.x.angle()+hand*turn
	bone(kind,9,joint.origin,span*unit,width*unit*hand,d)
	return off(joint.origin,d,span*unit*0.823)

func grow_antlers(v: Vector3,charge: float, crown: Crown) -> Array[Vector2]:
	var tips: Array[Vector2] = []
	if v.z>0.01:
		var branch := crown.socket(32,10)
		var a := branch.x.angle()-hand*(0.85+1.10*breath()+0.1*charge)
		var base := branch.origin
		var k := unit*sat(v.z)
		var lift := (72+11*charge)*k
		for b: float in SIDES:
			bone("talon",9,off(base,a,0.28*lift),53*k,-b*24*k,a+b*(0.54+0.11*charge))
		bone("pike",9,base,lift*1.22,31*k,a)
		bone("prism",9,off(base,a,lift*0.68),36*k,16*k,a)
		glint(off(base,a,lift),a,7*unit,Color("#d9adff"),0.85)
	if v.y>0.01:
		for j in 3:
			var k := sat(v.y-(1 if j==2 else 0))
			if k<=0.001: continue
			tips.append(_bud(crown,"prism",9+j*13,3,(46+7*v.y-(j%2)*9)*k,-(24+3*v.y)*k,-1.26+j*0.49+breath()-0.11*charge))
	if v.x>0.01:
		if v.x>1:
			_bud(crown,"spur",39,34,(39+9*v.x)*sat(v.x-1),20*sat(v.x-1),0.38+0.13*charge)
			_bud(crown,"spur",73,4,(42+10*v.x)*sat(v.x-1),-19*sat(v.x-1),-0.28+breath())
		_bud(crown,"spur",29,22,(42+13*v.x)*sat(v.x),-(15+5*v.x)*sat(v.x),0.91-0.1*charge-breath())
		jewel(_bud(crown,"spur",59,13,(46+14*v.x)*sat(v.x),(18+3*v.x)*sat(v.x),0.21+0.06*charge+breath()),4.8,0.43,0.66+0.2*charge)
	return tips

func rim_sparks(tips: Array[Vector2]):
	for j in range(1,tips.size()):
		var p := tips[j-1]
		var q := tips[j]
		var a := p.angle_to_point(q)
		var y := unit*(3.7+2.6*sin(time*14+j))
		var pts := PackedVector2Array([p,off(p.lerp(q,0.47),a,0,y),off(p.lerp(q,0.61),a,0,-0.75*y),q])
		g.draw_polyline(pts,Color("#8261d7"),1.94*unit,true)
		g.draw_polyline(pts,Color("#e8dbff"),0.39*unit,true)
		glow(q,12*unit,Color("#9e7eff"),0.9)

func grow_lamp(v: Vector3,u: float,back: bool):
	var open := gate(u,0.01,0.22,0.43,0.72)
	var hot := gate(u,0.13,0.25,0.37,0.58)
	if back and v.y>0.01:
		for b: float in SIDES:
			if v.y>1: part("prism",12,b*9,(40+9*v.y)*sat(v.y-1),b*19*sat(v.y-1),b*(1.21+0.19*open+breath()))
			part("prism",19,b*14,(50+10*v.y)*sat(v.y),b*(21+5*v.y)*sat(v.y),b*(0.64+0.25*open+breath()))
	if not back and v.x>0.01:
		if v.x>1:
			for b: float in SIDES: part("pike",66,b*4,(40+11*v.x)*sat(v.x-1),b*13*sat(v.x-1),b*(0.23+0.17*open))
		jewel(part("prism",61,0,(51+19*v.x)*sat(v.x),(21+6*v.x)*sat(v.x)),6.7,0.17,0.84+0.16*hot)
	if v.z>0.01:
		for b: float in SIDES:
			var d := axis+hand*b*(0.47+open*0.29-breath())
			var p := point(52,b*13)
			var k := unit*sat(v.z)
			var q := off(p,d,26*k)
			if back: limb("coxa",p,q,hand*b,1.23)
			else:
				spr("o10",q,55*k,34*k*b*hand,d,0.12,0.5)
				jewel(off(q,d,32*k),5.6,b*(0.47+open*0.29-breath()),0.9)

