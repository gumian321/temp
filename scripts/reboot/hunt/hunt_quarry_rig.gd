extends "res://scripts/reboot/hunt/hunt_inner_fx.gd"
## 首猎的十种内环虫。起手来自 AI 的 wind，触地、放箭、冲刺来自它的 hit_at。
## 只移动甲壳和器官，预警与碰撞仍用真实坐标。外环的部件见 hunt_brood_rig。
const Prey = preload("res://scripts/reboot/hunt/hunt_prey.gd")
const Ventral = preload("res://scripts/reboot/reboot_turnover.gd")
var prey_crowns := [Crown.new(), Crown.new()]
var prey_motion := Sway.new()

func _braced(n: int, p: Vector2, a: float, w: float, walk: float, brace: float, strike: float, tint: Color, e:Dictionary, base:Vector2, facing:float):
	var gait: Prey.Footing = e.get("footing")
	var pairs := Prey.Footing.leg_pairs(n)
	var flying := n in [3,4,9,10]
	for s: float in SIDES:
		if flying:
			var wing := "wasp_wing" if n==3 else ("moth_wing" if n==10 else "queen_wing")
			var hz := 20.0 if n==3 else (8.0 if n==10 else 13.0)
			var up := sin(time*hz+s*0.07)*(1.0-0.83*brace)
			var turn := a+s*(1.97+up*0.37+0.51*brace-(0.87 if n==3 else 0.64)*strike)
			var pivot := off(p,a,0.067*w,s*0.10*w)
			spr(wing,pivot,w*(0.84+0.079*strike),s*w*(0.29+0.07*up),turn,0.10,0.5,Color(tint,0.84))
			if n in [9,10]:
				spr(wing,pivot,0.59*w,s*0.145*w,turn+s*(0.26+0.22*brace),0.11,0.5,Color(tint,0.7))
		for j in pairs:
			var phase_id := walk+PI*j+(PI if s<0 else 0.0)
			var local := float(j)/(pairs-1)-0.5
			var rear := 0.5-local
			var sweep := 0.081*cos(phase_id)*(1.0-0.81*brace)
			var leg_span := (0.53 if n==7 else 0.397)+0.034*sin(phase_id)
			if n==2: leg_span+=0.14*brace-0.139*strike
			elif n==6: leg_span+=0.079*brace+0.146*strike
			elif n==4: leg_span+=0.17*brace*(1.0-rear)-0.097*strike
			elif n==8: leg_span+=0.18*brace*rear+0.079*strike
			elif n==10: leg_span+=0.13*brace-0.13*strike*rear
			elif n==7: leg_span+=0.12*brace-0.07*strike*s
			elif n in [1,5]: leg_span+=0.13*brace*rear+0.09*strike
			elif flying: leg_span-=0.049*(1.0-strike)
			var hip := off(p,a,w*local*0.43,w*s*0.12)
			var knee := off(p,a,w*(local*(0.55+0.24*brace)+0.56*sweep-0.09*strike),s*w*leg_span*0.74)
			var foot := off(p,a,w*(local*(0.87+0.36*brace)+sweep-strike*(0.11+0.17*rear)),w*s*leg_span)
			if gait:
				foot = gait.toe(j,s,base,facing,w)
				# 对角足分两批抬起、踩实。出手时先让甲身压过支点，收招后再拔足。
				var delay := 0.18 if (j%2==0)==(s>0) else 0.0
				var dig := smoothstep(delay,delay+0.17,maxf(brace,strike))
				var lift := sin(PI*dig)
				foot += Vector2(0.13*local*dig,s*(dig*(0.038+rear*0.085)-0.08*lift)).rotated(facing)*w
				if flying:
					foot += Vector2(-0.096,0.057*s*sin(time*6.1+phase_id)).rotated(a)*w*(1.0-brace)
				knee = gait.knee(j,s,hip,foot,a,w)
				knee += Vector2.from_angle(a)*lift*w*0.054
				if not sample: gait.remember_leg(j,s,hip,knee,foot)
			limb("shin",knee,foot,s,1.25,tint)
			limb("femur",hip,knee,s,1.44,tint)
			if n in [2,5,6,7]:
				limb("claw",foot,off(foot,a,-w*0.113,w*s*0.032),s,1.21,tint)

func _quarry_flail(n: int,p: Vector2,a: float,w: float,wind: float,age: float,e: Dictionary,tint: Color):
	var hooker := n==3
	var l := w*(0.68 if hooker else 0.63)
	var root := off(p,a,-w*0.306)
	var sway := Sway.drift(time*(1.57 if hooker else 1.03),n*1.72)
	var out := maxf(smoothstep(0.838 if hooker else 0.754,1.0,wind),_release(age,0.094 if hooker else 0.14,0.43 if hooker else 0.56))
	var counter := n==5 and e.has("guard_axis")
	var lift := smoothstep(0,Prey.HAMMER_LOCK if counter else 0.76,wind)*(1.0-out)
	var curl := a+PI+0.59*sway+(1.39 if hooker else 1.78)*lift
	var neck := off(root,curl,w*(0.315+0.224*lift))
	var d := curl-0.38*sway+0.46*lift
	var aim: Vector2=e.get("target",off(p,a,1.2*w))
	var target := root.angle_to_point(aim)
	var end := off(aim,target,-l*(0.68 if hooker else 0.455))
	var arc := -w*(0.57 if hooker else 0.93)*sin(out*PI)
	var at := off(neck.lerp(end,out),target,0,arc)
	d=lerp_angle(d,target,out)
	# 甩出的倒钩绷直，锤头略反跳，链条随后落下。
	if not hooker and age>0.0:
		var rebound := gate(age,0.012,0.081,0.093,0.174)
		at=off(at,target,-w*0.057*rebound,-w*0.049*rebound)
		d+=0.34*rebound
	var path := soft("bug%d"%n,root,at,0.89-0.82*out,-1,not hooker)
	if hooker and out>0.15 and path.size()>2:
		var strong:=smoothstep(0.32,0.989,out)
		for j in range(1,path.size()-1):
			var f:=float(j)/(path.size()-1)
			path[j]=path[j].lerp(root.lerp(at,f),strong*smoothstep(0.0,0.56,out-0.39*(1.0-f)))
	if not hooker and path.size()>2:
		for j in range(1,path.size()-1):
			path[j]=off(path[j],a,0,-w*0.236*out*sin(PI*j/(path.size()-1)))
	chain(path,0.91,hooker,maxf(wind,out))
	if out>0.68: slip(off(at,d,-37),off(at,d,l*0.50),16,0.69*out,WARN)
	if hooker:
		_grapnel(at,d,l,gate(age,0.0,0.065,0.12,0.29),out,tint)
		graft("reel",off(root,a,-0.19*l),a+out*1.34,0.38*l,1.31,tint)
	else:
		var center := off(at,d,l*0.455)
		_maul(center,d,l,out,_release(age,0.057,0.173),tint)
		if counter:
			var lock := wind-Prey.HAMMER_LOCK
			var cue := gate(lock,-0.035,0.0,0.034,0.16)
			if cue>0.0: glint(center,d+lock*2.0,0.83*l,Color("#ffdb99"),cue)
	if wind>0.01: glow(off(at,d,l*0.55),28,WARN,wind*0.64)

func _quarry_ram(p: Vector2,a: float,w: float,wind: float,kick: float,tint: Color):
	var root := off(p,a,0.13*w)
	var d := a+0.093*sin(time*2.04)*(1.0-wind-kick)-0.64*wind+0.14*kick
	var at := off(root,d,w*(0.30-0.13*wind+0.132*kick))
	var l := 0.65*w
	for j in 3:
		var neck := off(root.lerp(at,0.29*j),a,0,-w*0.073*wind*sin(j*1.37))
		graft("bellows",neck,d,w*(0.195-0.04*wind+0.081*kick),2.17-0.24*j+wind,tint)
	_bell_plates(at,d,l,wind,kick,tint)
	if wind>0.0: glint(off(at,d,l*0.74),d,17,WARN,wind)
	if kick>0.01:
		for s: float in SIDES:
			slip(off(p,a,-w*0.83,s*0.36*w),off(at,d,0.39*l,0.26*w*s),15,kick*0.79,WARN,int(s))

func _quarry_glass(p: Vector2,a: float,w: float,wind: float,kick: float,tint: Color):
	var l := 0.67*w
	var h := l*ratio("o10")
	var root := off(p,a,-0.29*w)
	var turn := maxf(smoothstep(0.07,0.84,wind),kick)
	var d := a+PI+0.31*Sway.drift(1.36*time,2.1)*(1-turn)-PI*turn
	var at := off(root,d,w*(0.133+0.25*turn),-0.28*w*turn)
	limb("coxa",root,at,1,1.21,tint)
	_prism_core(at,d,l,turn,kick,tint)
	for s: float in SIDES:
		var hinge := off(at,d,0.101*l,s*0.11*h)
		var key := "upperPetal" if s<0 else "lowerPetal"
		for j in 2:
			var open := 0.08+0.069*sin(2.8*time-j*0.57+s)+wind*0.41+kick*(0.46+0.19*j)
			spr(key+("Outer" if j else "Inner"),hinge,l,h,d+s*open*(0.66+0.34*j),0.211,0.49+s*0.11,tint)
	spr("lampCap",at,l,h,d,0.11,0.49,tint)
	_prism_shutters(at,d,l,turn,kick,tint)
	var tip := off(at,d,0.78*l)
	graft("mirror",off(tip,d,-0.12*l),d,l*(0.17+0.19*turn),1.15,Color(1.33,0.62,0.56))
	if turn>0.0: glint(tip,d,23,WARN,turn)

func _quarry_pair(n: int,p: Vector2,a: float,w: float,wind: float,age: float,force: float,tint: Color):
	if n==9: prey_motion.follow(kit.get_instance_id(),n,p,a,time)
	for s: float in SIDES:
		var idle := Sway.drift(time*1.91,0.93*s+n*0.83)
		var kick := maxf(force,_release(age,0.055,0.32))
		var l := w*(0.48 if n==7 else 0.65)
		var root := off(p,a,0.11*w,w*0.115*s)
		var x := 0.0
		var y := 0.0
		var angle := 0.0
		match n:
			1:
				# 锹甲的前足抬高让开钳口，左右两副钳指在伤害帧相向闭合。
				var snap := maxf(smoothstep(0.875,1.0,wind),_release(age,0.108,0.373))
				var spread := wind*(1-snap)
				x=0.314-0.217*spread+0.164*snap-0.084*gate(age,0.0,0.061,0.101,0.209)
				y=0.301+0.193*spread-0.128*snap
				angle=0.19+0.083*idle+0.61*spread-0.42*snap
				kick=snap
			4:
				# 两侧的剪刃先后穿过中线，三片刃羽绕同一个扇钉依次开合。
				kick=maxf(smoothstep(0.79+0.063*s,0.99,wind),_release(age,0.072+0.022*s,0.393+0.067*s))
				x=0.08-0.19*wind*(1-kick)+0.23*kick
				y=0.247+0.22*wind*(1-kick)-0.083*kick
				angle=0.91+0.12*idle+0.94*wind*(1-kick)-1.43*kick
				l=0.756*w
			6:
				x=0.304-0.18*wind+0.195*kick
				y=0.296-0.221*wind-0.19*kick
				angle=0.202+0.077*idle+0.86*wind+1.31*kick
				x-=0.104*gate(age,0.011,0.068,0.14,0.26)
			7:
				x=-0.16-0.19*wind+0.414*kick
				y=0.367+0.082*wind+0.023*idle+0.11*kick
				angle=2.54+idle*0.201-0.966*wind-2.33*kick
				y+=s*(0.12*wind-0.29*kick)
			8:
				x=-0.29+0.23*wind+0.427*kick-0.21*gate(age,0.026,0.11,0.185,0.34)
				y=0.197+0.129*wind+0.21*kick
				angle=2.66+0.17*idle-1.77*wind-2.63*kick
			9:
				x=0.061+0.16*wind+0.21*kick
				y=0.257+0.12*wind-0.11*kick
				angle=0.814+0.106*idle+0.76*wind-0.76*kick
		var at := off(p,a,w*x,s*w*y)
		var d := a+s*angle
		var h := l*ratio(Book.part(n))
		if n==7:
			thread(soft("bug7%d"%int(s),root,at,0.83-0.77*kick,s),Color("#eb6556"),1.14,maxf(wind,kick))
			var leader:=root.angle_to_point(at)
			graft("lineClutch",root.lerp(at,0.14+0.37*kick),leader,0.26*w,1.38*s,tint)
		else:
			var elbow := off(root.lerp(at,0.52),a,-w*0.059,w*s*(0.088+0.058*wind))
			limb("coxa",root,elbow,s,1.25,tint)
			limb("femur",elbow,at,s,1.36,tint)
		match n:
			1:
				for b: float in SIDES:
					var spread := 0.053*sin(time*3.0)+0.23*wind*(1-kick)-0.11*kick
					var hinge := off(at,d,l*0.14,b*h*0.15)
					_pincer_digit(hinge,d+b*spread,l,b,wind*(1-kick),kick,tint)
				_pincer_knuckle(at,d,l,s,wind,kick,tint)
			4:
				var hinge := off(at,d,0.10*l)
				for j: int in [2,1,0]:
					var delay := j*0.054
					var arch := maxf(smoothstep(delay,0.75+delay,wind),_release(age,0.068+delay,0.32+delay))
					var rot := d+s*(j-1)*(0.034*idle+0.35*arch-0.43*kick)
					var end := off(hinge,rot,l*(0.58 if j==2 else 0.74),s*(j-1)*0.238*h)
					_scythe(hinge,end,s,j,kick,tint)
				graft("fanAxle",off(at,d,-0.081*l),d,l*0.405,s*1.41,tint)
			6:
				_shield_face(at,d,l,s,wind,kick,0,tint)
				if kick>0.02: slip(off(p,a,-0.62*w,s*0.56*w),off(at,d,0.66*l),9,0.81*kick,WARN)
			7:
				_spindle(at,d,l,wind,kick,s*(wind*PI+idle*0.42),tint)
			8:
				var full := smoothstep(0.0,0.78,wind)-0.41*kick
				var mouth := off(at,d,l*(0.669-0.101*kick),s*0.009*h)
				_wax_sac(at,d,l,s,mouth,d+s*(0.087*idle+0.152*kick),full,kick,false,tint)
				glow(off(at,d,0.41*l),21,Color("#ff9143"),0.11+0.58*wind)
			9:
				var crown: Crown=prey_crowns[0 if s<0 else 1]
				crown.pose(prey_motion,at,d,l,s,wind,kick,0.83)
				crown.paint(g,crops["o9"],tint)
				var mid := crown.socket(40,9).origin
				graft("bough",at,at.angle_to_point(mid),l*(0.42+0.135*wind),s*1.23,tint)
				for j in 4:
					var bud: Vector2=crown.ends[j]
					var charge := smoothstep(j*0.204,0.24+0.204*j,wind)
					_branch_tip(mid,bud,s,j,l,charge,kick,tint)
					glint(bud,d,11,WARN,charge)
		if wind>0.06: glow(off(at,d,0.69*l),19,WARN,wind*0.54)

func scorpion(mat:Transform2D, guard:float, strike:float, color:Color, roll:Ventral=null):
	# 蝎的触肢从头胸甲外侧伸出。钳掌托住前半身，尾锤下砸时内指合拢。
	var bend := roll.belly if roll else 0.0
	var flip := roll.c if roll else 1.0
	for s:float in SIDES:
		var idle := roll.spasm_at(s)*0.18 if roll else sin(time*4.6+s)*0.052
		var root := Vector2(0.227,0.093*s)
		var elbow := Vector2(0.275-0.109*guard,s*(0.259+0.061*guard-0.061*strike))
		var palm := Vector2(0.432-0.125*guard+0.086*strike,elbow.y+s*(idle+0.071*guard))
		if roll:
			root = roll.project(root,-0.05)
			elbow = roll.project(elbow,-0.083)
			palm = roll.project(palm.lerp(Vector2(0.287,0.223*s),bend),-0.15)
		var d := elbow.angle_to_point(palm)
		var sign_y := s*(-1.0 if flip<0.0 else 1.0)
		var open := 0.31+0.27*guard-0.23*strike-0.22*bend+idle
		Ventral.link(g,mat,Ventral.FEMUR,root,elbow,0.136*sign_y,color)
		Ventral.link(g,mat,Ventral.PALP,elbow,palm,0.157*sign_y,color)
		for b:float in SIDES:
			var pin := palm+Vector2(-0.034,b*0.027).rotated(d)
			var turn := d-b*(open+(0.10 if b==sign_y else 0.0))-sign_y*0.33
			Ventral.tile(g,mat,Ventral.FINGER,pin,Vector2(0.208 if b==sign_y else 0.173,-b*0.112),turn,color,Vector2(0.094,0.5))
	if not roll or flip>0.12:
		Ventral.tile(g,mat,Ventral.MASK,Vector2(0.301,0.0),Vector2(0.384,0.412*flip),0,color)
	g.draw_set_transform_matrix(frame)

func quarry(n: int,p: Vector2,a: float,w: float,walk: float,wind: float,e := {}):
	shade(p,w*0.745,w*0.44,a,0.83)
	var tint := Color.WHITE.lerp(Color(1.65,0.65,0.39),e.get("flash",0.0))
	var base := p
	var facing := a
	var gait: Prey.Footing = e.get("footing")
	if gait:
		var wave := sin(walk)*gait.moving
		p += Vector2(0.016*cos(2.0*walk)*gait.moving,0.019*wave).rotated(a)*w
		a += wave*0.041-gait.lean*0.21
		if gait.shock>0.0:
			var kick_dir: Vector2 = Vector2(e.bite_axis).rotated(facing-e.angle)
			p += kick_dir*w*0.084*gait.shock
			a += (0.114 if n%2 else -0.114)*gait.shock
	if n>10:
		brood_quarry(n,p,a,w,walk,wind,e,tint,base,facing)
		return
	var age := time-float(e.get("hit_at",time+1.0))
	var kick := _release(age,0.064,0.32)
	if n in [2,6]:
		var duration := 0.40 if n==2 else 0.31
		kick=_release(age,duration,duration+0.222)
	var heavy := n in [1,2,5,6]
	var brace := smoothstep(0.03,0.86,wind)
	var launch := smoothstep(0.85,1.0,wind) if n in [1,3,4,5] else 0.0
	var lean := maxf(launch,kick)
	var core := off(p,a,w*((0.095 if heavy else 0.052)*lean-0.09*brace*(1-lean)))
	var tilt := a+sin(time*2.7+n)*0.029*(1-brace)
	if n==4: tilt+=0.31*brace-0.42*lean
	if n==9: tilt+=0.13*brace-0.21*lean
	if n==10: tilt-=0.27*brace-0.34*lean
	if n in [3,5,7,8]: tilt+=0.157*brace*(1-lean)-0.107*lean
	if gait and not sample: gait.remember_body(time,core,tilt)
	_braced(n,core,tilt,w,walk,brace,lean,tint,e,base,facing)
	if n==3: _quarry_flail(n,core,a,w,wind,age,e,tint)
	if n==10: _quarry_glass(core,a,w,wind,kick,tint)
	spr("nail_crawler" if n==1 else "b%d"%n,core,w,0,tilt,0.5,0.5,tint)
	if n==5:
		var strain := maxf(brace,gait.shock if gait else 0.0)
		if gait and not sample: gait.pincers=Vector2(strain,lean)
		scorpion(frame*Transform2D(tilt,Vector2.ONE*w,0,core),strain,lean,tint)
		_quarry_flail(n,core,a,w,wind,age,e,tint)
	elif n==2: _quarry_ram(core,a,w,wind,kick,tint)
	elif n not in [3,5,10]: _quarry_pair(n,core,a,w,wind,age,kick,tint)

func quarry_cut(p: Vector2,a: float,r: float,u: float,n: int):
	var k := 1-u
	for s: float in SIDES:
		if n==1:
			var y := (0.66*(1-smoothstep(0,0.39,u))-0.04)*r*s
			var end := off(p,a,r*(0.89+0.09*u),y)
			slip(off(p,a,0.43*r,s*0.63*r*k),end,27*k,k,WARN,int(s))
			graft("latch",off(end,a,-37,s*9),a-0.22*s,41*k,s*1.2,Color(1.45,0.81,0.61,k))
		else:
			for j in 3:
				var z := gate(u,0,0.08,0.21,1)
				var q := off(p,a+s*(0.96-1.97*sat(u*1.96)+0.19*j),r*(0.94-0.123*j))
				var tail := off(p,a+s*(1.08-1.94*sat(u*1.64-0.285)+0.179*j),r*(0.91-0.126*j))
				slip(tail,q,21*k,z,Color("#ffc1c3") if j else WARN,j)
				facet(q,a-s*1.15,21*k,6*k,IVORY,z)
