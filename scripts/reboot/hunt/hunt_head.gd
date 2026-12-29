extends "res://scripts/reboot/hunt/hunt_joints.gd"
## 金牙、左右钳、钟角和盾扇均有独立的肩、肘和末梢轴。
const Feelers = preload("res://scripts/flagella.gd")
const Feet = preload("res://scripts/centipede_legs.gd")
const CaughtRig = preload("res://scripts/reboot/reboot_enemy_rig.gd")
const Sway = preload("res://scripts/reboot/hunt/hunt_sway.gd")
# 每件武器各有一套惯性，换节时只重置搬动的那件。
var joints := {}
var joint_mount := {}
var drift_side := 1.0
var hovering := 0.0
var rest_frame := Transform2D.IDENTITY
var rest_offset := Vector2.ZERO
var packed := false
var hero := Vector2.ZERO
var points := PackedVector2Array()
var turns := PackedFloat32Array()
var yaw := 0.0
var color := Color.WHITE

# 成对的武器各向外悬起，在攻击的有效帧回到挂点的世界坐标。
func float_pair(side: float):
	if hovering<=0.0: return
	frame=rest_frame
	frame.origin+=rest_offset*side
	g.draw_set_transform_matrix(frame)

func movement(n: int, at: Vector2, d: float) -> Sway:
	var index := kit.mount_index(n)
	if joint_mount.get(n,-2)!=index:
		joint_mount[n]=index
		joints[n]=Sway.new()
	var motion: Sway=joints[n]
	motion.follow(kit.get_instance_id(),n,at,d,time)
	return motion

func pose(n: int) -> Dictionary:
	if sample or not arms.casts.has(n): return {}
	var data: Dictionary = arms.casts[n]
	return data if time < data.start + data.life else {}

func phase(c: Dictionary) -> float:
	if c.is_empty(): return -1.0
	var age := maxf(0,time-c.start)
	var span := float(c.life)
	var u := sat(age/span)
	if c.has("hold"):
		if c.has("released"): return 0.67+0.33*sat((time-c.released)/0.235)
		return 0.42+0.23*u
	if c.has("brace"):
		var at := maxf(0.002,c.brace.at)
		return 0.388*age/at if age<=at else 0.388+0.612*sat((age-at)/maxf(0.03,span-at))
	if c.has("stamp"):
		var hit := float(c.stamp)
		if not c.double:
			return 0.39*age/hit if age<=hit else 0.39+0.61*(age-hit)/(span-hit)
		if age<=hit: return 0.195*age/hit
		if age<c.next: return 0.195+0.50*(age-hit)/(c.next-hit)
		return 0.695+0.305*sat((age-c.next)/(span-c.next))
	if c.has("wire"):
		return 0.351*age/0.12 if age<=0.12 else 0.351+0.649*(age-0.12)/(span-0.12)
	return u

# 锤、钩、梭的落点固定在世界里。收招时回到当前挂载节。
func aim_turn(c: Dictionary, p: Vector2, a: float, limit: float) -> float:
	if c.is_empty() or not c.has("target"): return 0.0
	var angle := p.angle_to_point(c.target) if not p.is_equal_approx(c.target) else float(c.a)
	return clampf(angle_difference(a,angle),-limit,limit)

func mount_aim(n: int,c: Dictionary,p: Vector2,a: float,u: float) -> float:
	var motion := movement(n,p,a)
	if c.is_empty(): return a
	return motion.steer(&"bearing",c.start,a,float(c.a),gate(u,0,0.185,0.67,1))

# 尚无甲节时，由头甲下的两对短足着地。复用步足关节和实际行进相位。
func _first_legs():
	var phase_angle: float = time*2.8 if sample else cent.walk_phase*1.34
	var base := off(hero,yaw,-14)
	for foot in Feet.resting(phase_angle):
		var hip := base+(Vector2(foot.root)*0.74).rotated(yaw)
		var knee := base+(Vector2(foot.knee)*0.74).rotated(yaw)
		var claw := base+(Vector2(foot.foot)*0.74).rotated(yaw)
		limb("femur",hip,knee,foot.side,1.35,color)
		limb("tibia",knee,claw,foot.side,1.24,color)
		limb("claw",claw,off(claw,yaw,5,6*foot.side),foot.side,1.45,color)

func fangs(tendrils: Array):
	if points.is_empty(): _first_legs()
	var c := pose(0)
	var u := phase(c)
	var bite := gate(u,0,0.22,0.48,0.95)
	var lunge := gate(u,0,0.21,0.35,0.72)
	var turn := lerp_angle(yaw,c.a,bite) if not c.is_empty() else yaw
	var digging := Vector2.ZERO
	if not sample and c.is_empty() and cent.terrain != null:
		digging = cent.terrain.dig_pose()
	var head := off(hero,turn,lunge*(16.0 if c.get("manual",false) else 7.0)+digging.y)
	var strands := Feelers.resting(time) if tendrils.is_empty() else tendrils
	for strand in strands:
		for i in range(1,strand.size()):
			var p := head+Vector2(strand[i-1]).rotated(turn)
			var q := head+Vector2(strand[i]).rotated(turn)
			var h := lerpf(5.4,1.6,float(i)/strand.size())
			spr("antenna" if i<5 else "whip",p,p.distance_to(q)+2.4,h,p.angle_to_point(q),0.12,0.5,color)
	var grind := sprout("B01")
	var reach := sprout("B02")
	var rows := sprout("B03")
	var sweep := sprout("B04")
	var armor := sprout("B05")
	var second := sprout("B06")
	var snap := 0.0 if sample else gate(time-arms.last_follow,0,0.05,0.09,0.27)
	var open := 0.22+0.036*sin(time*3.8)+0.31*gate(u,0,0.11,0.18,0.34)-0.27*gate(u,0.16,0.34,0.54,0.92)+digging.x
	for s: float in SIDES:
		if second>0.01:
			var amount := minf(second,1.0)
			# 未长节或整串断开时，副颚仍从头甲后缘发力。
			var base := off(hero,yaw,-31) if points.is_empty() else points[0]
			var axis := yaw if turns.is_empty() else turns[0]
			var elbow := off(base,axis,23+8*snap,s*(33+8*second))
			var joint := off(head,turn,4+14*snap,s*(34+7*second-14*snap))
			limb("coxa",off(base,axis,5,17*s),elbow,s,1.18)
			limb("femur",elbow,joint,-s,1.16)
			if second>1: spr("tailhook",elbow,38*(second-1),17*s*(second-1),axis+2.6*s,0.11,0.59)
			spr("tusk",joint,(32+14*second)*amount,-s*(22+9*second)*amount,turn+s*(0.05-0.38*snap+sin(time*4)*0.06),0.093,0.32)
		if rows>0.01:
			var pin := off(head,turn,16+12*snap,s*(16+4*rows))
			spr("tusk",pin,25+8*rows,-s*(16+5*rows),turn+s*(0.57+0.06*sin(time*4)-0.63*snap),0.09,0.34)
			if rows>1: spr("claw",pin,26*(rows-1),-s*14*(rows-1),turn+s*(0.82-0.42*snap),0.1,0.34)
		if sweep>0.01:
			var ready: bool = not sample and arms.scoop==s
			var axis: float = turn+s*(1.45+0.05*sin(time*3.0)-(0.54 if ready else 0))
			var root := off(head,turn,-13,s*21)
			spr("tibia",root,(66 if ready else 54)*sweep,-s*26*sweep,axis,0.105,0.45)
			spr("tailhook",root,29*sweep,-s*11*sweep,axis+s*0.65,0.12,0.57)
			if ready: glow(off(root,axis,32),22,GOLD,0.63)
		if armor>0.01:
			var seat := off(head,turn,7,19*s)
			spr("tailhook",seat,27+12*armor,-s*(10+7*armor),turn+s*(0.57+0.12*armor),0.09,0.59)
			if armor>1: spr("claw",off(head,turn,-6,s*20),35*(armor-1),-s*21*(armor-1),turn+s*1.1,0.1,0.35)
		var socket := off(head,turn,20.5,10.9*s)
		var d := turn+s*open
		var length := 42.0+6.3*grind+12*reach
		var height := 28.5+5.5*grind+2*reach
		spr("claw",off(head,turn,17,s*6),23,-s*11,turn+s*0.14,0.10,0.34,color)
		spr("tusk",socket,length,-s*height,d,0.092,0.325,color)
		var tip := off(socket,d,length*0.78,-s*height*0.36)
		glow(tip,16+8*bite,GOLD,0.28+0.33*bite)
		for i in ceili(grind):
			spr("tailhook",off(socket,d,8+i*7,-s*2),15+grind*2,-s*(8+2*grind),d+s*0.38,0.09,0.61)
	spr("neckplate",off(head,turn,-14),50,52,turn,0.5,0.5,color)
	spr("diadem",off(head,turn,2.0),64,59,turn+sin(time*4.0)*0.016,0.5,0.5,color)

func clamp_arms():
	var c := pose(1)
	var u := phase(c)
	var v := growth(1)
	var i: int = arms.anchor_index(1)
	var p := points[i]
	var a := mount_aim(1,c,p,turns[i],u)
	var motion: Sway = joints[1]
	var quick: bool=not c.is_empty() and not c.manual
	var beat := 0.095/0.47 if quick else 0.32/0.78
	var swing := (u*0.41/beat if u<beat else 0.41+(u-beat)*0.59/(1.0-beat)) if not c.has("hold") else u
	var wide := gate(swing,0,0.186,0.287,0.41)
	var close := gate(swing,0.282,0.413,0.535,0.748)
	var spring := gate(swing,0.513,0.718,0.741,0.99) if not c.has("hold") else 0.0
	var w := 118.0
	var h := 0.572*w
	# 抓到以后两道钳臂沿猎物左右锁止。只有真实撞到第二只虫时才向后挫。
	var held: Dictionary=arms.captive if c.has("hold") and not sample else {}
	var caught := 0.0
	var recoil := 0.0
	var bait := p
	var gap := 0.0
	if not held.is_empty():
		bait=held.e.pos
		gap=clampf(held.e.radius+21.0,34.0,53.0)
		caught=smoothstep(0,0.069,time-c.get("caught",time))
		recoil=gate(time-held.get("kick",-2.0),-0.012,0.042,0.064,0.19)
		a=lerp_angle(a,p.angle_to_point(bait),caught)
		if held.e.has("hop_z"): bait.y-=CaughtRig.height(held.e,time)
	for s: float in SIDES:
		float_pair(s)
		var base := off(p,turns[i],8,14*s)
		var ease := 1.0-maxf(wide,close)
		var breathe := Sway.drift(time*1.85,s*1.13)*ease
		var rest := 3.7*breathe
		var at := off(p,a,42-34*hovering+38*close-27*wide-16*spring,s*(42+9*hovering+rest+wide*(26+minf(120,27*kit.add("W01a")))-22*close+12*spring))
		var d := a+s*(deg_to_rad(16.0)+1.08*hovering+0.086*breathe+0.64*wide-0.53*close+0.32*spring)+0.12*motion.bend*ease
		var spread := 0.062*Sway.drift(time*2.81,s*0.76)*ease+0.228*wide-0.115*close+0.156*spring
		if caught>0.0:
			var locked := off(bait,a,-65.0-22*recoil,(gap+6.0-5*recoil)*s)
			at=at.lerp(locked,caught)
			d=lerp_angle(d,a-s*(0.097+0.071*recoil),caught)
			spread=lerpf(spread,-0.125+0.075*recoil,caught)
		# 两腕沉下锁住，目标两侧留空。撞到下一只时，肘关节才会再次卸力。
		var sink:=maxf(close,caught)
		at=off(at,a,-8*sink*(1.0-caught),s*(8*wide-5*sink*(1.0-caught)))
		shade(off(at,d,w*0.415),w*0.89,h*0.92,d,0.86)
		var elbow := off(base.lerp(at,0.53),a,-4-10*wide-18*recoil-13*sink,s*(8.0+12.0*wide+16*sink-7*recoil))
		limb("coxa",base,elbow,s,1.41)
		limb("femur",elbow,at,s,1.49)
		if wide+close>0.01:
			graft("latch",elbow,d+s*(0.93*wide+0.18),25.0*(close+wide),s*1.24)
		bind_piece(1,at,d,w,s)
		grow_shoulder(v,u)
		for blade: float in SIDES:
			var hinge := off(at,d,w*0.14,blade*h*0.15)
			var bearing := d+blade*spread
			var tip := off(hinge,bearing,w*0.743,blade*h*0.072)
			if swing>=0.29 and swing<0.57:
				var old := off(at,d+s*0.49*(1-0.42*close),w*(0.733+blade*0.051),blade*0.14*h)
				slip(old,tip,12.0,gate(swing,0.29,0.39,0.46,0.57)*0.87,Color("#faa17d"),int(blade))
			_pincer_digit(hinge,bearing,w,blade,wide,close)
			grow_jaw(hinge,bearing,w,blade,s,spread,v)
		spr("clampPalm",at,w,h,d,0.11,0.5)
		_pincer_knuckle(at,d,w,s,wide,sink)
		if sink>0.02:
			var heel:=off(at,d,-0.076*w,s*0.08*w)
			var axis:=elbow.angle_to_point(heel)
			graft("jawCuff",elbow,axis,elbow.distance_to(heel)*1.22,s*1.45,Color(1.08,1.04,1.01,sink))
		if v.x>0.08:
			var joint := 23*w*0.01*sat(v.x)
			spr("coxa",off(at,d,w*0.01,s*w*0.01),joint,joint*0.52*s,d,0.34,0.53)
		if caught>0.015:
			var paw := off(bait,a,-21.0-5*recoil,s*(gap+4.0))
			var angle := a-s*(1.12-0.62*caught+0.17*recoil)
			graft("jawStop",paw,angle,39.0*caught,-s*1.29,Color(1.35,1.14,1))
			hot_tip(off(paw,angle,23),angle,10+12*recoil,4,Book.tint(1),0.49+0.51*recoil)
		if close>0.22 and not c.has("hold"):
			var j := floori(13*(swing-0.41)/0.27)
			if j>=0 and j<13: spr("hit_fang%d"%j,off(at,d,0.84*w),132,132,d)

var ram_tip := Vector2.ZERO
var ram_at := -100.0
var ram_scale := 130.0
var ram_bearing := 0.0
var ram_seat := Vector2.ZERO

func horn():
	var c := pose(2)
	var u := phase(c)
	var v := growth(2)
	var socket: int=arms.anchor_index(2)
	var p := points[socket]
	var press := gate(u,0.012,0.187,0.239,0.368)
	var thrust := gate(u,0.22,0.373,0.52,0.83)
	var back := gate(u,0.39,0.53,0.573,0.848) if c.has("brace") and c.brace.bounce else 0.0
	var dent:=gate(u,0.314,0.389,0.455,0.61) if c.has("brace") else 0.0
	var a := mount_aim(2,c,p,turns[socket]+drift_side*1.26,u)
	var idle := 1.0-maxf(press,thrust)
	var nod := Sway.drift(time*1.64,2.41)*idle
	var d := a-0.069+0.102*nod-press*0.15+0.27*dent-0.57*back
	var extension := 93-minf(76,kit.add("A02",2)*41)
	var recoil := minf(94,kit.add("A02")*26)*gate(u,0.5,0.71,0.79,0.99)
	var at := off(p,a,82+extension*thrust-18*press-recoil,-19-5*press+6*thrust+5*nod)
	var w := 130.0
	var h := w*ratio("o2")
	if not sample:
		var seat := off(p,a,2,-37)
		var load := gate(u,0,0.239,0.427,0.68 if c.brace.bounce else 0.966) if c.has("brace") else 0.0
		var target := off(at,d,w*0.84)
		if c.has("brace"): target=target.lerp(c.brace.point,load)
		var tip: Vector2 = arms.clip(p,target,1.0)
		var span := p.distance_to(tip)
		var fold := maxf(load,smoothstep(0,53,p.distance_to(target)-span))
		var bearing := a+clampf(angle_difference(a,seat.angle_to_point(tip)),-0.61,0.79)
		d=lerp_angle(d,bearing,(1-smoothstep(80,158,span))*fold)
		d-=0.32*back*fold
		w=lerpf(w,clampf((seat.distance_to(tip)+4)/0.868,32,w),fold)
		var dt := time-ram_at
		if dt>=0 and dt<0.127 and load<1 and ram_seat.distance_to(p)<95:
			tip = ram_tip.move_toward(tip,1122*dt).lerp(tip,load)
			tip = arms.clip(p,tip,1.0)
			d = lerp_angle(rotate_toward(ram_bearing,d,11*dt),d,load)
			w = lerpf(move_toward(ram_scale,w,536*dt),w,load)
		ram_tip=tip
		ram_bearing=d
		ram_scale=w
		ram_at=time
		ram_seat=p
		h=ratio("o2")*lerpf(w,130,0.24)
		at=off(tip,d,-0.84*w)
	var base := off(p,a,24,-11)
	var length := base.distance_to(at)
	var span := clampi(roundi(length/19),3,8)
	var buckle:=2+6*press+24*dent+11*back
	shade(off(at,d,w*0.4),w*0.82,h,d)
	for i in range(span-1,-1,-1):
		var z := float(i)/span
		var joint := off(base.lerp(at,z),a,0,-buckle*sin(z*PI))
		spr("coxa",joint,length/span+12.6,-(30-9*z),base.angle_to_point(at),0.19,0.565)
	# 颈甲沿角尖和固定座之间伸缩，反冲时压叠，尖端继续锁在真实接触点。
	var compact := 1.0-smoothstep(9,102,length)
	for j in 4:
		var f := float(j)/4
		var collar := off(base.lerp(at,f),a,0,-buckle*sin(f*PI))
		var ring_len := 15.0+length*0.238
		graft("bellows",collar,base.angle_to_point(at),ring_len,(29.0-6*f+14.0*compact)/ring_len)
	if dent+back>0.012:
		var pivot:=off(base.lerp(at,0.5),a,0,-buckle)
		for end: Vector2 in [base,at]:
			var span_j:=pivot.distance_to(end)
			graft("bellRuff",pivot,pivot.angle_to_point(end),span_j+16.0,1.56,Color(1.11,1.07,0.96,sat(dent+back)))
	bind_piece(2,at,d,w,-1)
	grow_horn(v,u,true)
	_bell_plates(at,d,w,maxf(press,back),thrust*(1.0-back))
	grow_horn(v,u,false)
	# 折板从颈侧掀起，撞壁时两侧先挤开，角尖仍在原接触点。
	var raised:=maxf(0.58*press,0.36*thrust)
	var crimp:=maxf(dent,back)
	var weight:=maxf(crimp,raised)
	if weight>0.01:
		var root:=off(at,d,w*0.108)
		for side: float in SIDES:
			var hinge:=off(root,d,w*(0.12-0.25*crimp),side*w*(0.14+0.232*weight))
			var cap:=off(at,d,-w*0.26,side*w*0.095)
			var bill:=off(at,d,w*0.44,side*w*0.11)
			for end: Vector2 in [cap,bill]:
				var span_j:=hinge.distance_to(end)
				graft("bellKnee",hinge,hinge.angle_to_point(end),span_j+6,1.03*side,Color(1.17,1.11,0.99,sat(weight*2.35)))
			if v.z>0.01:
				var rim:=d+side*(2.89-1.36*crimp-0.21*raised)
				graft("bellRim",hinge,rim,w*(0.35+0.24*crimp),-side*1.13,Color(1.16,1.14,1,sat(weight*2.2)))
			if crimp>0.02: glint(hinge,d,18,GOLD,crimp)
	if u>0.27 and u<0.575:
		for s: float in SIDES:
			slip(off(at,d,-32,s*24),off(at,d,w*0.84-6,s*19),13,gate(u,0.27,0.36,0.42,0.56)*0.81,Color("#ffbd5e"),int(s))

func gate_pair(planted := {}):
	var c := pose(6)
	var u := phase(c)
	var detached := not planted.is_empty()
	var i: int = arms.anchor_index(6)
	if not sample and not detached and not arms.doors.is_empty():
		# 卸门后只把空合页留在原甲节，门板和落桩不再跟虫身移动。
		var release:=smoothstep(0.02,0.19,time-arms.doors[0].start)
		for side: float in SIDES:
			var foot:=off(points[i],turns[i],-5,side*24)
			var bearing:=turns[i]+side*(0.67+1.24*release+0.067*sin(time*5))
			graft("hinge",foot,bearing,31,side*1.67)
			graft("doorDog",off(foot,bearing,16),bearing-0.29*side,33,-side*1.34)
		return
	var p: Vector2 = planted.p if detached else points[i]
	var a := float(planted.a) if detached else mount_aim(6,c,p,turns[i],u)
	var v := growth(6)
	for s: float in SIDES:
		if not detached: float_pair(s)
		var z := u-(0.046 if s>0 else 0.0)
		var shut := gate(z,0.009,0.172,0.236,0.396)
		var shove := gate(z,0.207,0.379,0.584,0.879)
		var width := 109.0
		var knock := 0.0
		var plant := 0.0
		var rest := 0.0 if detached else Sway.drift(time*1.36,1.31*s)*(1.0-maxf(shut,shove))
		var d := a+s*(deg_to_rad(5.0)+0.496*shut+1.046*shove+0.103*rest+minf(0.71,deg_to_rad(kit.add("W06b"))*0.5)*(shut+shove))
		if not detached: d+=s*1.36*hovering
		var at := off(p,a,84-69*hovering-33*shut+shove*(93+minf(110,48*kit.add("W06b",1))),s*(48-33*shut-34*shove+4.1*rest))
		if detached:
			# 落地的门翼必须与拦弹的 168 像素线段同向，不能仍沿瞄准方向竖放。
			var planted_at := off(planted.p,a,0,s*7)
			var open := smoothstep(0,0.105,time-planted.start)
			var age := time-float(planted.get(int(s),-4.0))
			knock=gate(age,-0.012,0.035,0.048,0.139)-0.25*gate(age,0.107,0.151,0.179,0.225)
			plant=smoothstep(0.058,0.166,time-planted.start)
			at=at.lerp(off(planted_at,a,-4*knock),open)
			d=lerp_angle(d,a+s*(PI*0.5+0.097*knock),open)
			width=108.0
		else:
			var elbow := off(p,a,36-9*shut+28*shove,s*34)
			limb("coxa",off(p,turns[i],5,s*15),elbow,s,0.97)
			limb("coxa",elbow,at,s,0.74)
		var h := width*ratio("o6")*s
		shade(off(at,d,width*0.4),width*0.78,absf(h)*0.88,d)
		bind_piece(6,at,d,width,s)
		grow_gate(v,u,detached,true)
		_shield_face(at,d,width,s,shut if not detached else 0.0,plant if detached else shove,knock)
		grow_gate(v,u,detached,false)
		if detached:
			var foot := off(p,a,0,s*74)
			graft("stake",off(foot,a,13+21*(1-plant)),a+PI-0.18*s,51*plant,1.03*s)
			graft("stake",off(p,a,6,s*6),a+PI+0.29*s,36*plant,s)
			var drop:=time-float(planted.start)
			var pack:=gate(drop,0.08,0.15,0.192,0.42)
			graft("doorDog",off(foot,a,10),a+PI+s*(0.18-0.56*plant),43*plant,-s*1.15)
			# 脚趾钉在地上，只让受击的门翼和内侧曲柄缩进。
			if plant>0.01:
				var heel:=off(foot,a,-63*plant,-s*(0.9+21*plant))
				var brace:=off(at,d,58,-s*7)
				var knee:=off(heel.lerp(brace,0.44),a,-4*knock,-s*(14+13*knock))
				var pale:=Color(1.05,1.12,1.18,plant)
				graft("doorHeel",brace,brace.angle_to_point(knee),brace.distance_to(knee)+7,-s*1.41,pale)
				graft("doorHeel",knee,knee.angle_to_point(heel),knee.distance_to(heel)+7,s*1.36,pale)
				graft("stake",off(heel,a,12),a+PI-0.36*s,41*plant,-s*1.27,pale)
				graft("bastion",off(foot,a,-26,-s*5),a+PI+s*(0.36+0.43*knock),53*plant,s*0.91,pale)
				if knock>0.03:
					slip(brace,heel,14,knock,Color("#bce5ec"),int(s))
					graft("soil",heel,a+PI,23*knock,s*1.27,Color(1.16,1.2,1.29,knock))
			if pack>0.01:
				for j in 4:
					var angle:=a+PI+s*(0.36*j-0.43)
					var dust:=off(foot,angle,19+37*smoothstep(0.08,0.42,drop))
					graft("soil",dust,angle+drop*3,23*pack,s,Color(0.96,0.94,0.83,pack))
			slip(at,off(at,d,78),4.2,0.81,Color("#91ebff"))
			if knock>0.0:
				for j in 3:
					var point := off(at,d,25+j*23,-s*17)
					slip(off(point,a,18+11*knock),point,15,knock*0.93,IVORY,j)
				glint(foot,a,18,Color("#bdedff"),knock)
		else:
			for j in kit.charge:
				if (j%2==0)!=(s<0): continue
				var pin := off(at,d,21+58*j/(3+kit.add("W06a")),-s*5)
				glint(pin,d,10,Color("#74cde3"),0.96)
			var tip := off(at,d,width*0.79)
			if z>0.27 and z<0.52: glint(tip,d,18,Color("#8fbaca"),gate(z,0.27,0.425,0.465,0.52))
			if z>0.422 and z<0.8:
				var ix := clampi(floori((z-0.422)*13/0.38),0,12)
				spr("pressure_cold%d"%ix,tip,178,178,d)
