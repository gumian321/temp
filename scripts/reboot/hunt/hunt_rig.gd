extends "res://scripts/reboot/hunt/hunt_deep_rig.gd"
## 每件武器围绕玩家选择的甲节悬浮。预览、攻击、回收共用同一组挂点。
var lag := 0.0
const MoltArt = preload("res://scripts/reboot/survival/molt_art.gd")
const ArcadeArt = preload("res://scripts/reboot/survival/arcade_art.gd")
const Chimera = preload("res://scripts/reboot/survival/chimera_forge.gd")

func _blade_trail(trail: Array,n: int,heat: float):
	if trail.size()<2 or heat<=0.001: return
	var hue := Book.tint(n)
	var width := 39.0 if n==5 else 24.0
	for j in range(1,trail.size()):
		var p: Vector2 = trail[j-1].p
		var q: Vector2 = trail[j].p
		var length := p.distance_to(q)
		if length<0.3 or length>87.0: continue
		var v := float(j)/trail.size()
		var a := p.angle_to_point(q)
		var middle := p.lerp(q,0.5)
		spr("shine",middle,length+width,width*v*2.1,a,0.5,0.5,Color(hue,heat*0.37*v))
		spr("rake%d"%(2+j%4),middle,length+width*0.72,width*v,a,0.5,0.5,Color(hue,heat*v*0.93))
		spr("rake3",off(middle,a,1,v*width*0.15),length+8,width*v*0.35,a,0.5,0.5,Color(IVORY,heat*v))
		if j%3==0: facet(off(middle,a,-8,width*0.58),a+0.2,13,3.1,hue,heat*v)

# 拖钩和重锤可以同时挥出。各自保存链端、起手点和收回的路径。
var flails := {}
var launches := {}

func _flail_home(n: int,p: Vector2,a: float) -> Dictionary:
	var hook_head := n==3
	var motion := movement(n,p,a)
	if motion.reset:
		launches.erase(n)
		flails.erase(n)
		cords.erase("flail%d"%n)
	var pace := time*(1.51 if hook_head else 1.06)
	var offset := -0.79 if hook_head else 2.55
	var loose := 1.0-0.57*motion.coast
	var sway := Sway.drift(pace,offset)
	var tip_lag := Sway.drift(pace-0.60,offset)
	var weight := 10.5 if hook_head else 6.8
	# 旁边有武器时，空闲的链条向有空间的一侧荡。换位或新长一节时平滑让开。
	var bias := 0.0
	var room := 1.0
	if packed:
		var i := kit.mount_index(n)
		var ahead := i>0 and kit.slots[i-1] in kit.live
		var behind := i+1<kit.connected() and kit.slots[i+1] in kit.live
		var away := float(int(behind)-int(ahead))
		bias=angle_difference(a,turns[i]-drift_side*(PI*0.5+0.54*away))
		room=0.33 if ahead and behind else 0.55
	a+=motion.spring(&"clearance",bias,9.0,0.77)
	var turn := motion.spring(&"sweep",(sway*loose*(1.00 if hook_head else 0.86)+motion.bend)*room,weight,0.51)
	var twist := motion.spring(&"turn_tip",turn*0.76+room*(tip_lag*0.30+0.21*sin(1.92*pace+offset)),weight*0.89,0.56)
	var toward := a+PI+clampf(turn,-1.32,1.32)
	var rot := a+PI+twist+(0.24 if hook_head else 0.0)
	var base := off(p,a,-21,2.8*sin(pace*1.55))
	var length := (62.0 if hook_head else 74.0)+9.5*motion.drag+8.0*loose*sin(pace*1.42+offset)
	var at := off(base,toward,length)
	var width := 119.0 if hook_head else 112.0
	var tip := off(at,rot,width*(0.53 if hook_head else 0.428))
	return {"base":base,"tip":tip,"d":rot,"w":width,"turn":turn,"bow":loose*Sway.drift(pace+1.21,offset)}

func _flail_pose(n: int) -> Dictionary:
	if sample: return {}
	var c: Dictionary=arms.casts.get(n,{})
	# 后半段是收链的余摆，不占攻击冷却，也不延长命中时间。
	if c.has("swing") and time<c.start+c.swing.total+0.25: return c
	return pose(n)

func _flail_draw(n: int, c: Dictionary, home: Dictionary, tip: Vector2, rot: float, w: float,
		stage: float, heat: float, wind := 0.0, lift := 0.0) -> Dictionary:
	var hook_head := n==3
	var base: Vector2=home.base
	# 自动抡动中也能随时按右键。保留上帧的头、链和角度，接到新的起手上。
	var flail: Dictionary = flails.get(n,{})
	var _launch: Dictionary = launches.get(n,{})
	if not c.is_empty() and _launch.get("start",-1.0)!=c.start:
		_launch={"start":c.start,"tip":flail.get("tip",home.tip),"d":flail.get("d",home.d)}
		launches[n]=_launch
	if not c.is_empty():
		var start := smoothstep(0,0.051 if hook_head else 0.078,time-c.start)
		tip=Vector2(_launch.tip).lerp(tip,start)
		rot=joints[n].steer(&"cast",c.start,_launch.d,rot,start)
	var at := off(tip,rot,-w*(0.53 if hook_head else 0.428))
	var key := "flail%d"%n
	var slack := 0.90-0.77*heat+0.18*lift
	var follow: float = (16.0*home.bow+9.0*home.turn-12.0*wind+12.0*lift)*(1.0-heat)
	var kind := "pull" if hook_head else "iron"
	var cable:=cast_cord(key,base,at,kind,stage,-1,slack,heat,3.75-2.9*heat,follow)
	if hook_head and c.has("barb") and cable.size()>2:
		# 先绷远端，从挂爪逐节传回轴座，绘画不写回软链模拟。
		var elapsed:=time-float(c.barb.start)
		cable=cable.duplicate()
		for j in range(1,cable.size()-1):
			var portion:=float(j)/(cable.size()-1)
			var front:=elapsed-0.12*(1.0-portion)
			var tension:=smoothstep(-0.008,0.036,front)*(1.0-smoothstep(c.barb.span,c.barb.span+0.13,elapsed))
			var joint:=base.lerp(at,portion)
			var free:=off(cable[j],base.angle_to_point(at),0,sin(PI*portion)*16.0*gate(elapsed,0,0.021,0.094,0.164))
			cable[j]=free.lerp(joint,tension)
			if front>0 and front<0.061 and j%2:
				graft("chainGrip",cable[j],base.angle_to_point(at),31,1.37,Color(1.35,1.19,1.09,1.0-front/0.061))
	flail={"tip":tip,"at":at,"d":rot,"w":w,"cable":cable}
	flails[n]=flail
	chain(cable,1.03 if hook_head else 1.13,hook_head,heat)
	return flail

func _swing_head(n: int,c: Dictionary,home: Dictionary,v: Vector3):
	var hook_head := n==3
	var s: Dictionary = c.get("swing",{})
	var t := float(s.get("phase",0))
	var heat := 0.0
	var d: float = home.d
	var tip: Vector2 = home.tip
	if s:
		var age: float = time-c.start
		var fade := 1.0-smoothstep(s.total,s.total+0.25,age)
		heat=smoothstep(0,0.08,t)*fade
		var active: Vector2=s.tip
		if age>s.total:
			# 攻击终点存的是世界坐标；回收的铁链须跟随移动中的甲节。
			active+=points[arms.anchor_index(n)]-Vector2(s.anchor)
		tip=tip.lerp(active,fade)
		var radial: float = Vector2(home.base).angle_to_point(active)
		var target: float
		if hook_head:
			target=s.a+s.side*(-0.41*gate(t,0.0,0.08,0.17,0.34)+smoothstep(0.26,0.49,t)*1.54-0.59*smoothstep(0.69,1.0,t))
		else:
			target=radial+s.side*(0.32+0.54*sin(t*PI))
		d=joints[n].steer(&"coil",c.start,d,target,fade)
		_blade_trail(s.path,n,heat)
	var anchor := 0.0
	if hook_head and c.has("barb"):
		var latch: Dictionary=c.barb
		var age := time-float(latch.start)
		anchor=gate(age,-0.031,0.035,latch.span,latch.span+0.142)
		tip=tip.lerp(latch.q,anchor)
		d=lerp_angle(d,Vector2(home.base).angle_to_point(latch.q),anchor)
		heat=maxf(heat,anchor)
	var width: float=home.w*(1.0+0.06*heat)
	var joint := _flail_draw(n,c,home,tip,d,width,t,heat)
	var cable: PackedVector2Array=joint.cable
	var at: Vector2=joint.at
	d=joint.d
	tip=joint.tip
	growth_cable(n,cable,v.x if hook_head else v.y,heat)
	shade(tip,width*0.74,width*0.53,d)
	bind_piece(n,at,d,width,-1)
	if hook_head: grow_hook(v,t,true)
	else: grow_mace(v,t,true)
	if hook_head:
		_grapnel(at,d,width,anchor,gate(t,0.23,0.39,0.58,0.86))
		var seat: Vector2=home.base
		var curl := seat.angle_to_point(at)+2.24*sin(t*PI)*heat
		graft("reel",off(seat,curl,-0.205*width),curl,0.411*width,1.27)
	else:
		var whorl := 1.16*sin(PI*t)*heat
		_maul(tip,d+whorl,width,heat,gate(t,0.17,0.41,0.53,0.91))
	if hook_head: grow_hook(v,t,false)
	else: grow_mace(v,t,false)
	glint(off(tip,d,width*0.27),d,17,Book.tint(n),0.81*heat)
	if hook_head:
		# 直钩在收线时向里卷，挂住重甲时翻出锚爪，绷紧从甲节到倒刺的钢丝。
		var pin := off(at,d,width*0.54,-width*0.076)
		if anchor>0.01:
			var bearing := Vector2(home.base).angle_to_point(at)
			var pull:=smoothstep(0.016,0.138,time-c.barb.start)
			slip(at,at.lerp(home.base,pull),6.4,0.76*anchor,Color("#92edd9"))
			for side: float in SIDES:
				var barb := bearing+side*(0.26+1.62*anchor+0.45*pull)
				var latch:=off(pin,barb,35.0*anchor)
				graft("anchorFluke",pin,barb,94.0*anchor,side*1.18,Color(1.22,1.29,1.19))
				graft("anchorBeak",latch,barb+side*(0.49+0.37*pull),60.0*anchor,-side*1.35)
				var heel:=off(pin,barb,78.0*anchor)
				var root_side:=off(home.base,bearing,9,side*(17.0+7.0*pull))
				var stressed:=root_side.lerp(heel,1.0-pull)
				slip(heel,stressed,8,0.82*anchor,Color("#71dfc2"),int(side))
				graft("chainGrip",off(stressed,bearing,-18),bearing,44*anchor,-side*1.21)
				slip(off(at,bearing,-19,side*15),pin,6,anchor,IVORY)
			var root: Vector2=home.base
			graft("chainGrip",off(root,bearing,-13),bearing,54*anchor,1.61,Color(1.13,1.26,1.14))
			glint(pin,bearing,17,IVORY,anchor)
	if hook_head and s and s.c.landed:
		var index := floori(13.0*(t-0.31)/0.48)
		if index>=0 and index<13: spr("hit_hook%d"%index,tip,121,121,d)

func _fan_pose(p: Vector2,a: float,s: float,u: float,w: float,h: float,i: int,lead: float) -> Dictionary:
	var wind := gate(u,0,0.18-lead*0.5,0.20-lead*0.77,0.43-lead)
	var fore := gate(u,0.22-lead,0.50-lead,0.56-lead,0.91)
	var spread := gate(u,0.04,0.28-lead,0.57,0.97)
	var idle := (1.0-spread)*Sway.drift(1.61*time,0.85*s)
	var base := off(p,a,-17+fore*12+5*idle,s*(37+8*spread+4.5*idle))
	var d := a+s*(deg_to_rad(115.0)+0.198*idle+0.43*wind-1.16*fore)
	var hinge := off(base,d,0.10*w)
	var delay := i*0.043
	var open := gate(u-delay,0.036,0.216-lead*0.7,0.69-delay*2,0.966-delay*2)
	var shift := (i-1)*s*(0.455*open-0.062)+s*(0.087-0.056*open)*sin(time*2.48-i*0.71+1.42*s)
	var rot := d+shift+s*(i-1)*0.256*gate(u,0.19-lead,0.34-lead,0.37-lead,0.51-lead)-s*0.29*gate(u-delay,0.33,0.48,0.565,0.79)
	var tip := off(hinge,rot,(0.515 if i==2 else 0.732)*w,(i-1)*0.265*h)
	return {"at":base,"d":d,"hinge":hinge,"rot":rot,"tip":tip}

func _wind_strength() -> float:
	if sample or not arms.deflect.has("clipped"): return 1.0
	return 1.0-0.86*_release(time-arms.deflect.clipped,0.115,0.287)

func _cut(trail: PackedVector2Array,i: int,phase: float):
	var alpha := gate(phase,0,0.25,0.712,1)*_wind_strength()
	if alpha<=0.007: return
	var line := Cord.lengths(trail)
	var total := line[-1]
	if total<2.5: return
	var wide := 24.0 if i==1 else 12.3
	var length := minf(total,maxf(41,wide*(4.93 if i==1 else 3.83)))
	var side := 1.0 if i%2 else -1.0
	var col := Color("#e3dafa" if i==1 else "#a18bd9")
	var tip := trail[-1]
	var a := trail[6].angle_to_point(tip)
	for j in 3:
		var x: float = [0.98,0.59,1.29][j]
		var y: float = [(0.21 if i==2 else 0.12),0.002,0.77][j]
		var start := Cord.sample_at(trail,line,total-length*x)
		var end := Cord.sample_at(trail,line,total-length*y)
		var dir := start.angle_to_point(end)
		var len := start.distance_to(end)
		if len<0.7: continue
		var h: float = wide*[1.43,0.77,0.43][j]
		var mid := off(start.lerp(end,0.5),dir,0,[0.0,0.175,-0.32][j]*wide*side)
		var key := "rake%d"%[3,5,2][(j+i)%3]
		var d: float = dir+side*[0.036,-0.143,0.112][j]
		var k: float = alpha*[0.88,1.0,0.51][j]*(0.98 if i==1 else 0.76)*(0.35+0.65*sat(total/32))
		if j==0: spr("shine",mid,len*1.6,wide*2.26,dir,0.5,0.5,Color(col,0.32*alpha))
		spr(key,mid+Vector2(0,1.8),len*1.23,h*1.28,d,0.5,0.5,Color("#211b23",k*0.78))
		spr(key,mid,len*1.21,h*side,d,0.5,0.5,Color(col,k))
		if j!=2: spr(key,mid,len*0.96,h*0.58*side,d+0.023,0.5,0.5,Color(1,0.97,1,k*0.96))
	glow(tip,wide*1.52,col,0.41*alpha)
	if i==1: spr("veer%d"%clampi(floori(phase*8),0,7),tip,69,28,a,0.5,0.5,Color(1,1,1,0.47*alpha))
	var at := floori((phase-0.54)*13/0.45)
	if i==0 and at>=0 and at<13: spr("hit_wind%d"%at,tip,86,86,a,0.5,0.5,Color(1,1,1,0.57))

# 中轴跟随战斗的双刃端点。三片错时的刀羽只朝扫过的内侧折回，不越过实际刃尖。
func _sweep_quills(p: Vector2,tip: Vector2,spin: float,phase_t: float,turn: float,mutated: bool):
	var reach:=p.distance_to(tip)
	if reach<52 or turn<=0.015: return
	var d:=p.angle_to_point(tip)
	var flare:=gate(phase_t,0.016,0.21,0.62,0.976)
	var pin:=off(p,d,reach*(0.39-0.105*flare))
	var span:=pin.distance_to(tip)
	var veil:=_wind_strength()
	var tone:=Color(1.12,1.11,1.15,turn*(0.42+0.58*veil))
	slip(off(p,d,32),pin,9,turn,Color("#bda3e0"))
	for j: int in [2,1,0]:
		var delayed:=gate(phase_t-0.034*j,-0.01,0.21,0.58,0.91)
		var fold:=d-spin*j*(0.063+0.225*delayed)
		var edge:=span*(0.966-0.175*j)
		var root:=off(pin,d,0,-spin*4.0*j)
		graft("fanQuill",root,fold,edge,spin*(0.75+0.16*j),tone)
		if j!=0: slip(off(root,fold,edge*0.51),off(root,fold,edge),4,turn*delayed*0.71,IVORY,j)
	graft("fanAxle",off(pin,d,-22),d+spin*flare*0.34,56,spin*1.24,tone)
	if mutated:
		var fixed:=off(pin,d,0.35*span)
		var flip:=gate(phase_t,0,0.16,0.63,0.854)
		var open:=flip*(1.0-veil)
		var angle:=d+spin*(0.12+0.41*flip+0.81*open)
		graft("fanReturn",fixed,angle,minf(93,span*0.52),-spin*1.09,Color(1.18,1.19,1.28,turn))

func fan():
	var waist: int = arms.anchor_index(4)
	var p := points[waist]
	var a := turns[waist]
	var c := pose(4)
	var u := phase(c)
	var motion := movement(4,p,a)
	a+=0.28*motion.bend*(1.0-gate(u,0,0.10,0.8,1))
	if c.has("swing"):
		var swing: Dictionary = c.swing
		var turn := gate(u,0,0.10,0.8,1)
		var sw := turn*_wind_strength()
		_blade_trail(swing.path,4,sw)
		_blade_trail(swing.path_b,4,sw)
		for tip: Vector2 in [swing.tip,swing.second]:
			var d := p.angle_to_point(tip)
			_sweep_quills(p,tip,swing.side,swing.phase,turn,growth(4).z>0.0)
			var wing := p.lerp(tip,0.30)
			for j in 3:
				var q := off(tip,d,(1-abs(j-1))*12.0,(j-1)*12.0)
				slip(wing,q,17.0,sw*0.92,Color("#d3afff") if j!=1 else IVORY,j)
			glint(tip,d,16,Book.tint(4),sw)
		a=lerp_angle(a,p.angle_to_point(swing.tip)-PI*0.5,turn)
	var v := growth(4)
	var w := 113+minf(118,52*Book.card("W04a").params[0]*v.x)
	var lead := 0.059*sat(kit.add("W04b")/30)
	var counter:=0.0
	var struck:=0.0
	if not sample and arms.deflect.has("clipped"):
		counter=gate(time-arms.deflect.clipped,-0.014,0.033,0.091,0.261)
		struck=signf(angle_difference(float(arms.deflect.get("a",a)),p.angle_to_point(arms.deflect.get("point",p))))
	for s: float in SIDES:
		float_pair(s)
		var x := u-(0.045 if s*lag>0 else 0.0)
		var h := s*113*ratio("o4")
		var blades := []
		for i in 3:
			var blade := _fan_pose(p,a,s,x,w,h,i,lead)
			blades.append(blade)
			var progress := (x+lead-0.211-i*0.009)/0.374
			if progress<=0 or progress>=1: continue
			var trail := PackedVector2Array()
			var depth: float = [0.093,0.129,0.078][i]
			for j in 11: trail.append(_fan_pose(p,a,s,x-depth*(1-j*0.1),w,h,i,lead).tip)
			_cut(trail,i,progress)
		var at: Vector2=blades[0].at
		var d: float=blades[0].d
		var hinge: Vector2=blades[0].hinge
		shade(off(at,d,w*0.42),w*0.72,absf(h)*0.79,d)
		limb("coxa",off(p,a,-11,s*13),at,s,0.91)
		bind_piece(4,at,d,w,s)
		grow_fan(v,u)
		for i in 3: grow_feather(hinge,blades[i].rot,w,h,i,s,u,v,true)
		for i in [2,1,0]:
			var tip: Vector2=blades[i].tip
			if i==2 and counter>0 and (s==struck or struck==0.0):
				var back:=float(arms.deflect.get("incident",a+PI))+PI
				var roll:=clampf(angle_difference(hinge.angle_to_point(tip),back),-1.04,1.04)*counter
				tip=hinge+(tip-hinge).rotated(roll)
				var turn:=hinge.angle_to_point(tip)
				graft("windBack",off(tip,turn,-58),turn,79*counter,-s*1.23,Color(1.29,1.31,1.33))
			_scythe(hinge,tip,s,i,gate(x,0.12,0.34,0.49,0.81))
		for i in 3: grow_feather(hinge,blades[i].rot,w,h,i,s,u,v,false)
		graft("fanAxle",off(at,d,-0.081*w),d,w*0.405,s*1.41)

func shuttles():
	var v := growth(7)
	var i: int = arms.anchor_index(7)
	var p := points[i]
	var a := turns[i]
	var c := pose(7)
	var motion := movement(7,p,a)
	var tight := packed or 3 in kit.live or 5 in kit.live
	var u := phase(c)
	var tied: bool = c.has("wire") and c.wire.tied
	var across := p.angle_to_point(c.target) if c.has("target") else a+PI
	var spread := gate(u,0.116,0.319,0.695,0.94)
	var taut := gate(u,0.305,0.397,0.684,0.775)
	var w := 98.0
	var h := w*ratio("o7")
	for s: float in SIDES:
		float_pair(s)
		var delay := 0.072 if s>0 else 0.0
		var flight := gate(u-delay,0.11,0.308,0.71-delay*1.4,0.941)
		var start := off(p,a,-8,15*s)
		var float_away := Sway.drift(time*1.82,1.48*s)
		var slipstream := motion.spring(int(s),float_away*20-17*motion.drag,10.4,0.52)
		var home := off(p,a+motion.bend*0.32,(-12.0 if tight else -41.0)+slipstream,
			s*((79.0 if tight else 84.0)+11.0*Sway.drift(time*1.97+0.73,s*0.87)))
		var wind := gate(u-delay,0.014,0.118,0.145,0.332)
		var jerk := gate(u,0.668,0.745,0.769,0.94)
		var target := home
		if c.has("wire"):
			target=c.wire.a if s<0 else c.wire.b
			if tied and s<0: target=off(target,a,-3,-24)
		# 梭子先向外绕，再收进线轴。停驻点仍是战斗绊线的两个真实端点。
		var sweep:=sin(PI*flight)*(0.86 if tied else 0.54)
		var at := off(home.lerp(target,flight),a,-26*wind+18*jerk,s*(32*wind+24*jerk+73*sweep))
		var tip := motion.spring(3+int(s),0.32*Sway.drift(time*1.82-0.69,1.48*s)+0.17*motion.drag,9.4,0.55)
		var bearing := a+0.35*motion.bend+s*(deg_to_rad(156.0)-(0.61 if tight else 0.0)+tip)
		var goal := (a-0.99 if s<0 else across+0.19) if tied else across-s*1.27
		var d := motion.steer(int(s),c.get("start",0.0),bearing,goal,flight)+s*(0.36*wind-0.17*jerk)
		var fade := 1-spread if tied and s>0 else 1.0
		if fade>0.005:
			var rope := cast_cord("shuttle"+str(s),start,at,"silk",sat(u-delay),s,1.08-0.258*taut,0.62*taut,4.8-1.41*taut,14*lag+s*(wind*18-jerk*22),8.3*s*sin(2.9*time+s)+3.7*taut)
			thread(rope,Color("#d66243"),1.0,0.36*taut,false,fade)
		spr("coxa",start,26.45,14.95*s,start.angle_to_point(at),0.29,0.5)
		shade(off(at,d,0.36*w),0.75*w,0.9*h,d)
		bind_piece(7,at,d,w,s)
		grow_silk(v,u,p,a,true)
		if flight>0.01 and flight<0.99: slip(home.lerp(at,0.59),at,9,sin(flight*PI)*0.79,Color("#faa071"),2)
		var roll := s*(0.26*float_away+2.51*wind+4.4*flight+0.43*jerk)
		_spindle(at,d,w,wind,taut,roll)
		var catch:=gate(u-delay,0.07,0.247,0.373,0.667)
		var arm:=off(at,d,w*0.12)
		for side: float in SIDES:
			var pitch:=d+side*(0.203+0.633*catch+0.46*jerk)
			graft("loomReed",off(arm,d,-9,side*8),pitch,54+18*catch,-side*1.04)
		if tied:
			var pivot:=off(at,d,0.307*w)
			var swing:=d+s*(0.23+0.78*catch+jerk*1.89)
			graft("loomShoe",off(pivot,swing,-29),swing,65,1.36)
		if tied and s<0:
			var track_angle:=at.angle_to_point(c.wire.b)
			var contact:=sat(1.0-(time-c.wire.touch)/0.157)
			graft("lineClutch",off(at,track_angle,-14-12*contact),track_angle,66,-1.46,Color(1.27,1.07,0.97))
		grow_silk(v,u,p,a,false)
		if taut>0.05: glint(off(at,d,0.67*w),d+roll,10,Book.tint(7),0.71*taut)

var crowns := [Crown.new(),Crown.new()]

func antlers():
	var i: int = arms.anchor_index(9)
	var p := points[i]
	var a := turns[i]
	var c := pose(9)
	var v := growth(9)
	var u := phase(c)
	var motion := movement(9,p,a)
	var fire := INF
	var beat := -1
	var ready := -1
	var preload_heat := 0.0
	var gathered:=0.0
	var spent:=-1
	var target: Vector2 = c.get("target",Vector2.INF)
	if not sample:
		# 主动的后几次放电也会引起弹动，目标死亡后跟随电桥实际选中的下一只虫。
		for bridge in arms.links:
			var age: float = time-bridge.fire
			if bridge.get("solo",false):
				target=bridge.one.pos
				gathered=gate(time-bridge.start,-0.01,0.092,bridge.until-bridge.start-0.085,bridge.until-bridge.start)
				spent=bridge.index
				var next: int = bridge.index+1
				if next<bridge.beats:
					var countdown: float=bridge.start+bridge.lead+bridge.step*next-time
					preload_heat=1-smoothstep(0.008,0.106,countdown)
					ready=next
				if age<0.16: beat=bridge.index
			if age<fire and age<0.36:
				fire=age
				target=bridge.one.pos
	var kick := gate(fire,0,0.027,0.052,0.139 if beat>=0 else 0.29)
	var charge := maxf(gate(u,0.03,0.28,0.66,0.99),kick)
	var thunder := kick if beat==3 else 0.0
	if beat>=0 or ready>=0: charge=maxf(kick,preload_heat)
	var w := 124.0
	var source := Vector2.INF
	for side: int in 2:
		var s: float = SIDES[side]
		float_pair(s)
		var crown: Crown=crowns[side]
		var drift := Sway.drift(time*1.38,0.8+1.2*s)
		var at := off(p,a,11+3*drift-3*kick+9*thunder,s*(35+4.7*charge+2.8*drift-14*thunder))
		var direction := a+s*(0.84+0.45*hovering)
		var aim := 0.0
		if target.is_finite():
			var to := at.direction_to(target).rotated(-a)
			aim=clampf(0.57*to.y-s*0.48*to.x,-0.59,0.69)
		var lean := motion.spring(4+side,0.24*drift*(1.0-0.7*charge)+aim*charge+s*(0.18*motion.drag+0.12*kick),18.5,0.73)
		var d := direction+lean+0.30*motion.bend-s*(0.09*kick+0.34*thunder)
		if gathered>0 and target.is_finite():
			var bearing:=at.angle_to_point(target)
			d=lerp_angle(d,bearing+s*(0.37-0.21*thunder),gathered*0.71)
			at=off(at,bearing,8*gathered,-12*s*gathered)
		crown.pose(motion,at,d,w,s,charge,kick)
		limb("coxa",off(p,a,9,s*13),at,s,0.96)
		var middle := crown.socket(40,9).origin
		shade(middle,w*0.68,ratio("o9")*w*0.71,at.angle_to_point(middle))
		bind_piece(9,at,d,w,s)
		var sparks := grow_antlers(v,charge,crown)
		crown.paint(g,crops["o9"])
		graft("bough",at,at.angle_to_point(middle),w*(0.42+0.135*charge),s*1.23)
		if v.y>0.5: rim_sparks(sparks)
		for j in 4:
			var end := crown.ends[j]
			var heat := charge*(0.72+0.28*sin(time*17+j*2.4+s))
			if beat>=0 or ready>=0:
				heat=maxf(kick if j==beat else 0.0,preload_heat if j==ready else 0.0)
				if j>spent: heat=maxf(heat,0.51*gathered)
				if j<=spent and j!=beat: heat=0.0
			var tint:=Color.WHITE
			if gathered>0.01 and j<=spent:
				tint=Color.WHITE.lerp(Color("#51425d"),gathered*(1.0-heat))
			_branch_tip(middle,end,s,j,w,heat,kick,tint)
			if gathered>0.01:
				var align:=middle.angle_to_point(end)
				var tip:=off(end,align,-w*0.092)
				graft("thunderTongue",tip,align,w*0.33,1.13*s,Color(tint,gathered))
				if j>spent: slip(tip,off(end,align,0.16*w),7,gathered*0.88,Color("#cca9ff"),j)
			glow(end,19+13*heat,Book.tint(9),0.09+0.57*heat)
			glint(end,time*0.8,9+6*heat,Color("#af98ff"),heat)
			if fire<0.12 and (beat<0 or j==beat) and (not source.is_finite() or end.distance_squared_to(target)<source.distance_squared_to(target)):
				source=end
		if charge>0.05 and ready<0 and beat<0:
			electric(crown.ends[0],crown.ends[2],maxf(0,sin(time*15+s)*0.54)*charge,side*17)
	if fire<0.12 and source.is_finite() and arms.clear_line(source,target):
		if beat==3:
			var direction:=source.angle_to_point(target)
			slip(source,target,10,0.84*thunder,Color("#dac2ff"))
			graft("thunderTongue",off(target,direction,-71),direction,78*thunder,1.38,Color(1.43,1.35,1.38))
		else: electric(source,target,0.83*(1.0-smoothstep(0.025,0.12,fire)),9)

func hook():
	var i: int=arms.anchor_index(3)
	_swing_head(3,_flail_pose(3),_flail_home(3,points[i],turns[i]-drift_side*1.27),growth(3))

func mace():
	var c := _flail_pose(5)
	var v := growth(5)
	var i: int=arms.anchor_index(5)
	var p := points[i]
	var a := turns[i]-drift_side*1.30
	var home := _flail_home(5,p,a)
	if not c.has("stamp"):
		_swing_head(5,c,home,v)
		return
	var u := phase(c)
	var double: bool=c.get("double",false)
	var first := 0.195 if double else 0.39
	var last := 0.695 if double else first
	var wind := gate(u,0.003,first*0.54,first*0.584,first)
	var start: float=home.d
	var dir := p.angle_to_point(c.target)
	var down := smoothstep(first*0.534,first,u)
	var travel := down*(1.0-smoothstep(last+(0.058 if double else 0.127),0.995,u))
	var rise := smoothstep(first,last,u) if double else 0.0
	var lift := sin(PI*rise)
	var bounce := 11*sin(PI*smoothstep(last,last+(0.113 if double else 0.143),u))
	var w := 112.0*(1+0.052*wind+0.059*lift)
	var h := w*ratio("o5")
	var rest := p+(Vector2(home.tip)-p).rotated(1.02*wind)*(1.0+0.29*wind)
	var hit: Vector2 = c.get("target",rest)
	var next: Vector2 = c.second if double else hit
	var landing := float(c.get("a",dir))-deg_to_rad(7.0)-0.18
	var head := rest.lerp(hit,travel)
	var brace:=gate(u,first-0.018,first+0.02,last+0.051,last+0.18) if double else 0.0
	head=off(head,landing,-5.2*lift,4*lift+bounce-62*wind*down-58*sin(down*PI))
	head=head.lerp(hit,brace*0.96)
	var d: float = joints[5].steer(&"throw",c.start,start+wind*0.72,landing,travel)+0.29*lift
	var stage := 0.4*sat(u/first)
	if u>=first:
		if double and u<last: stage=0.4+0.136*rise
		else: stage=(0.536 if double else 0.401)+(0.464 if double else 0.599)*sat((u-last)/(1-last))
	var hot := gate(u,first-0.05,first,first+0.044,first+0.179)
	if double: hot+=gate(u,last-0.053,last,last+0.036,last+0.139)
	var joint := _flail_draw(5,c,home,head,d,w,stage,maxf(hot,0.75*travel),wind,lift)
	var at: Vector2 = joint.at
	head=joint.tip
	d=joint.d
	growth_cable(5,joint.cable,v.y,hot)
	shade(off(head,landing,0,-(wind+lift)*31-bounce),w*0.82,h,d,0.84-(wind+lift)*0.46)
	for stamp in [first]:
		var sw := gate(u,stamp-(0.09 if double and stamp==first else 0.137),stamp-0.045,stamp,stamp+0.048)
		if sw>0.005:
			var edge := landing-1.17
			for s: float in SIDES:
				slip(off(head,edge,-101,s*35),off(head,edge,4,s*31),19,sw*0.91,Color("#ffc37d"),int(s))
	bind_piece(5,at,d,w,-1)
	var shell := Vector3(v.x,v.y,0.0) if double else v
	grow_mace(shell,u,true)
	_maul(head,d,w,maxf(0.48*wind,travel),hot)
	grow_mace(shell,u,false)
	if double:
		# 主锤先落，下坠的副锤绕主轴展开。第二次命中只有副锤抵达下一个落点。
		var hinge := off(at,d,0.23*w,-0.055*w)
		var curl := d-2.17-0.41*wind-0.28*sin(time*2.74)
		var coil := off(hinge,curl,w*0.66)
		var reach := smoothstep(first+0.036,last,u)*(1.0-smoothstep(last+0.07,0.994,u))
		var tip := off(coil.lerp(next,reach),dir,39*lift,-99*lift-0.42*bounce)
		var pin := hinge.angle_to_point(tip)
		var follow := off(tip,pin,-19)
		var taut:=smoothstep(0.43,0.87,reach)
		var chain_path := soft("pendulum",hinge,follow,0.95-0.91*taut,1.0,true).duplicate()
		for j in range(1,chain_path.size()-1):
			var fraction:=float(j)/(chain_path.size()-1)
			var drop:=sin(fraction*PI)*(1.0-taut)*(13+35*lift)
			chain_path[j]=(chain_path[j]+Vector2(0,drop)).lerp(hinge.lerp(follow,fraction),taut)
		chain(chain_path,0.96,false,maxf(taut,hot))
		graft("chainGrip",off(hinge,pin,-11),pin,42,1.51)
		graft("chainGrip",off(tip,pin,-10),pin+PI,32,1.44)
		var connect := gate(u,last-0.13,last-0.045,last+0.009,last+0.08)
		var angle := pin+0.38*lift
		slip(off(tip,dir,-27,-89),tip,25,0.98*connect,Color("#ffba73"))
		_maul(tip,angle,68,reach,connect)
		glint(tip,angle,14,IVORY,connect)

func glands():
	var i: int=arms.anchor_index(8)
	var p := points[i]
	var a := turns[i]
	var c := pose(8)
	var motion := movement(8,p,a)
	var v := growth(8)
	var u := phase(c)
	var ice := kit.level("A08")>0
	var col := Color("#8feeff" if ice else "#ffa337")
	var w := 112.0
	for s: float in SIDES:
		float_pair(s)
		var offset := 0.15 if s<0 else 0.274
		var ready := gate(u,offset-0.105,offset-0.024,offset,offset+0.096)
		var fire := gate(u,offset,offset+0.032,offset+0.07,offset+0.19)
		var press := gate(u,0.02,0.177,0.54,0.87)
		var idle := Sway.drift(1.88*time,1.03*s)
		var stem := motion.spring(int(s),s*0.218*idle+0.38*motion.bend,12.3,0.67)
		var at := off(p,a+0.42*stem,-25-12*fire+6*ready-4*motion.drag,s*(34+4*idle+11*ready+7*fire))
		var d := a+s*(deg_to_rad(151.0)-0.95*hovering)+stem*(1.0-press)
		if not c.is_empty():
			d=motion.steer(int(s),c.start,d,at.angle_to_point(c.target),press,2.62)
		var lip := motion.spring(4+int(s),0.18*Sway.drift(2.19*time-0.55,s*1.19)+0.20*motion.bend,11.6,0.51)
		var nozzle := d+lip*(1.0-press)+s*(0.194*fire-0.145*ready)
		var h := w*ratio("o8")*s
		var breathe := idle*0.033*(1.0-press)
		var mouth := off(at,d,w*(0.669-0.122*fire+0.034*ready-0.32*breathe),0.009*h)
		var tip := off(mouth,nozzle,0.196*w)
		var bulb := off(at,d,w*0.459)
		limb("coxa",off(p,a,-10,15*s),at,s)
		shade(bulb,w*0.73,absf(h)*0.95,d)
		bind_piece(8,at,d,w,s)
		grow_bladder(v,u)
		_wax_sac(at,d,w,s,mouth,nozzle,ready+breathe*1.52,fire,ice)
		grow_nozzle(mouth,nozzle,w,s,fire,v)
		var squeeze := maxf(ready,fire)
		if squeeze>0.005:
			var droplet := off(tip,nozzle,5+10*fire)
			graft("wax",droplet,nozzle,23*squeeze,s,Color(col,squeeze))
			slip(bulb,mouth,10,0.76*squeeze,col)
		glow(bulb,34,col,0.18+0.1*sin(time*3.77+s)+0.44*ready)
		glint(tip,nozzle,15,col,fire)

func lamp():
	var i: int=arms.anchor_index(10)
	var p := points[i]
	var a := turns[i]-drift_side*1.43
	var c := pose(10)
	var motion := movement(10,p,a)
	var u := phase(c)
	var v := growth(10)
	var lit := gate(u,0.125,0.273,0.35,0.646)
	var recoil := gate(u,0.308,0.37,0.39,0.53)
	var wake := gate(u,0,0.19,0.405,0.849)
	var idle := Sway.drift(time*1.29,-1.03)
	var neck := motion.spring(&"neck",0.28*idle+0.41*motion.bend,10.2,0.56)
	var at := off(p,a+neck,-34+6*recoil-3*motion.drag,1.8*sin(time*1.58))
	var d := a+PI+motion.spring(&"glass",neck+0.27*Sway.drift(time*1.29-0.59,-1.03)+0.29*motion.bend,8.35,0.57)
	if not c.is_empty():
		d=motion.steer(&"aim",c.start,d,at.angle_to_point(c.target),wake)
	var w := 152.0
	var h := w*ratio("o10")
	var center := off(at,d,w*0.56)
	var mouth := off(at,d,w*0.834)
	limb("coxa",off(p,a,-19),at,-1,0.84)
	shade(center,w*0.68,h*0.85,d)
	bind_piece(10,at,d,w,-1)
	grow_lamp(v,u,true)
	_prism_core(at,d,w,maxf(lit,wake*0.66),recoil)
	for s: float in SIDES:
		var hinge := off(at,d,0.101*w,s*0.11*h)
		var id := "upperPetal" if s<0 else "lowerPetal"
		for j in 2:
			var vent := gate(u-0.031*(1-j),0.01,0.225,0.41,0.695)
			var trail := motion.spring(j+int(3*s),0.5+0.50*Sway.drift(time*2.55-0.58*j,s*1.47)+s*motion.bend*0.54,12.0-j*2.5,0.51)
			var turn := (0.655 if j else 0.313)*(vent+(1.0-vent)*0.43*trail)+0.20*recoil
			spr(id+("Outer" if j else "Inner"),hinge,w,h,d+s*turn,0.211,0.49+s*0.11)
		var nest := off(hinge,d+s*0.12,0.316*w,0.028*h*s)
		var angle := d+s*(0.077+0.32*lit+0.206*recoil)
		graft("mirror",nest,angle,w*(0.198+0.126*lit),s)
	spr("lampCap",at,w,h,d,0.11,0.49)
	grow_lamp(v,u,false)
	_prism_shutters(at,d,w,maxf(lit,wake*0.66),recoil)
	if lit>0.005:
		slip(center,mouth,19,0.86*lit,Color("#bafff2"))
		graft("mirror",off(mouth,d,-17),d,43.0*lit,1.03,Color(1.21,1.21,1.23,lit))
	glow(center,39,Book.tint(10),0.15+0.06*sin(time*2.1)+lit*0.6)
	glint(mouth,d,19,Book.tint(10),lit)
	glow(mouth,38,Book.tint(10),lit)

# 在自己的甲节上方浮动。近邻收拢，占用的宽度随节距收窄；出招时恢复世界坐标，
# 使弧刃、锤、放电梢和它们的命中轨迹对齐。左右侧取身体局部法线。
var drawn := {}
var handles: Array[Dictionary]=[]

# 记录活动关节投影，能直接抓住悬浮在甲节外的锤、钩和每一侧的枝梢。
func bind_piece(n: int, p: Vector2, d: float, width: float, side: float):
	super.bind_piece(n,p,d,width,side)
	if not sample or n not in drawn: return
	handles.append({"i":drawn[n].i,"a":frame*p,"b":frame*off(p,d,width*0.80),
		"size":maxf(9.0,frame.x.length()*width*0.26)})

func handle_at(pos: Vector2) -> int:
	var best:=-1
	var gap:=INF
	for piece in handles:
		var dist:=pos.distance_squared_to(Geometry2D.get_closest_point_to_segment(pos,piece.a,piece.b))
		if dist<=piece.size*piece.size and dist<=gap:
			best=piece.i
			gap=dist
	return best

func _mounted(n: int):
	var i: int=arms.anchor_index(n)
	if i<0 or i>=points.size(): return
	if kit is Chimera and n in kit.adults:
		if kit.weapon(n)==n: ArcadeArt.AdultArt.mount(self,kit.adults[n],i)
		return
	var p := points[i]
	var a := turns[i]
	var c := _flail_pose(n) if n in [3,5] else pose(n)
	hovering = 1.0
	if not c.is_empty():
		var age: float=time-c.start
		var life: float=c.swing.total+0.25 if c.has("swing") else c.life
		hovering=1.0-gate(age,0,minf(0.075,life*0.18),life*0.81,life)
	if n==9 and not sample:
		for link in arms.links:
			if time-link.fire<0.15: hovering=0.0
	var near := 4
	for other in kit.live:
		if n!=other: near=mini(near,absi(kit.mount_index(other)-i))
	packed=near<=1
	drift_side=1.0 if n in [2,5] or (n>10 and n%2) else -1.0
	var single := n in [2,3,5,10] or n>10
	var span := 0.53 if packed else (0.70 if near==2 else 0.79)
	if packed and kit.count()>=7: span=0.45
	if single and kit.count()<=2: span=0.77
	elif packed and kit.count()==2 and (3 in kit.live or 5 in kit.live): span=0.70
	var zoom := lerpf(1.0,span,hovering)
	var breeze := Sway.drift(time*1.74+n*0.21,i*1.31+n*0.58)
	var slide := Sway.drift(time*1.28+n*0.57,i*0.41-n*0.33)
	# 外环和深层武器的关节贴近甲壳，预览时避开编号，抓取区域也随之平移。
	var offset := 64.0 if sample and n>10 else 37.0
	var lift := Vector2(6.0*slide,(drift_side*offset if single else 0.0)+7.0*breeze).rotated(a)*hovering
	if kit is Chimera:
		var rest:=ArcadeArt.rest(self,n,i,zoom,lift,hovering)
		lift=Vector2(rest.x,rest.y)
		zoom=rest.z
	var local := Transform2D(0.0,Vector2.ONE*zoom,0.0,p+lift-p*zoom)
	var saved := frame
	frame=saved*local
	rest_frame=frame
	rest_offset=saved.basis_xform(Vector2(0,34.0*hovering).rotated(a))
	if sample and kit is Chimera: rest_offset*=0.26
	g.draw_set_transform_matrix(frame)
	drawn[n]={"i":i,"at":p,"float":p+lift,"scale":zoom}
	match n:
		1: clamp_arms()
		2: horn()
		3: hook()
		4: fan()
		5: mace()
		6: gate_pair()
		7: shuttles()
		8: glands()
		9: antlers()
		10: lamp()
		_: brood_mount(n,p,a,c)
	frame=saved
	g.draw_set_transform_matrix(frame)
	hovering=0.0
	packed=false

func mounts(tendrils := [], carried := 0):
	drawn.clear()
	handles.clear()
	for n in kit.wielded():
		if n!=kit.focus and n!=carried: _mounted(n)
	if kit.focus in kit.wielded() and kit.focus!=carried: _mounted(kit.focus)
	if sample or not kit is Chimera: fangs(tendrils)

func seat(i: int,p: Vector2,a: float):
	var part: Dictionary = cent.segments[i]
	var n: int = part.organ
	var grew := 0.0 if sample else gate(time-arms.run.chain.growth_at-i*0.026,0,0.10,0.19,0.52)
	var lit := color.lerp(Color("#ffe39a"),grew*0.78)
	if not sample and cent.is_segment_overheated(i):
		lit = lit.lerp(Color("#ff7a56"),0.53)
	if not sample and arms.run.chain.rejoined_at+1.1>time:
		glow(p,39,Color("#8be6c1"),gate(time-arms.run.chain.rejoined_at-i*0.044,0,0.08,0.12,0.49)*0.77)
	spr("shieldplate" if i%2==0 else "backplate",p,62+8*grew,60+8*grew,a+0.021*sin((i+1)*1.7+time*1.75),0.5,0.5,lit)
	if not n: return
	spr("saddle",p,59,53,a,0.5,0.5,lit)
	if kit is Chimera and n in kit.adults:
		graft("iSocket",off(p,a,-22),a,44,1.43,Color.WHITE.lerp(kit.adults[n].tint,0.42))
		return
	var tint:=Book.tint(n,n==8 and kit.level("A08")>0)
	glow(p,30,tint,0.29 if kit.focus==n else 0.13)
	var hover:=off(p,a,0,3.8*sin(time*2.37+n))
	shade(hover,24,18,a,0.7)
	spr(Book.symbol(n,n==8 and kit.level("A08")>0),hover,36,0,a+0.08*sin(time*2.05+n),0.5,0.5,lit)
	if kit.durability.get(n,3)==1:
		spr("broken",p,43,0,a,0.5,0.5,Color("#ff916e",0.82))

func hunter(canvas: CanvasItem,state,tendrils: Array,tint: Color):
	use(canvas,state)
	sample = false
	hero = cent.head
	turns = PackedFloat32Array(cent.segment_angles)
	points = PackedVector2Array(cent.segment_positions)
	yaw = cent.facing.angle()
	lag = arms.tail_lag
	color = tint
	for i in range(points.size()-1,-1,-1): seat(i,points[i],turns[i])
	if kit is Chimera: ArcadeArt.attacks(self,state)
	mounts(tendrils)
	if kit is Chimera: ArcadeArt.nerves(self,state)
	if state.evolution!=null:
		MoltArt.body(self,state.evolution)
		MoltArt.strikes(self,state.evolution)
	finish()

const PREVIEW_STEP := 57.0
const BEND_STEPS := 7

func preview(canvas: CanvasItem,state,mat: Transform2D,t: float,only := false,carried := 0,folded := false):
	use(canvas,state,mat)
	sample = true
	time = t
	yaw = 0.0
	var count: int = cent.segment_count()
	var bend_at := floori((count-BEND_STEPS)*0.5)
	hero = Vector2(PREVIEW_STEP*count*0.5,0)
	if folded:
		# 在两段直身之间走半圈，每节仍保持相同的间距，武器随甲节一起转向。
		var radius := PREVIEW_STEP*0.5/sin(PI/(2*BEND_STEPS))
		hero = Vector2(PREVIEW_STEP*(bend_at+1)*0.5,-radius)
	points = PackedVector2Array()
	turns = PackedFloat32Array()
	lag = sin(t*2.4)*0.27
	color = Color.WHITE
	var last := hero
	for i in count:
		var a := 0.08*sin(t*1.58-0.81*i)
		if folded: a-=PI*clampf((i-bend_at+0.5)/BEND_STEPS,0,1)
		var p := off(last,a,-PREVIEW_STEP)
		points.append(p)
		turns.append(a)
		limb("coxa",p,last,1,0.88)
		for s: float in SIDES:
			for j in 2:
				var mid := off(p,a,7-16*j,s*27)
				var foot := off(p,a,14-30*j+4*sin(3.0*t+i+j),s*(45+2*sin(t*3+i)))
				limb("femur",p,mid,s,1.30)
				limb("claw",mid,foot,s,1.10)
		last = p
	if not turns.is_empty():
		spr("tailplate",off(last,turns[-1],-34),43,42,turns[-1])
		for s: float in SIDES:
			spr("tailhook",off(last,turns[-1],-46,s*6),39,s*18,turns[-1]+PI-s*0.42,0.12,0.6)
	for i in range(points.size()-1,-1,-1):
		seat(i,points[i],turns[i])
	if not only: mounts([],carried)
	if not only and kit is Chimera: ArcadeArt.nerves(self,state,carried)
	if not only and state.evolution!=null:
		# 成体已在唯一挂点绘制。旧共生层只画未完全变态的配对。
		var zoom:=1.38 if kit is Chimera and count<=4 else 1.0
		MoltArt.body(self,state.evolution,carried,zoom)
	finish()
