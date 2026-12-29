extends RefCounted
## 在器身局部坐标内装配。关节从根部旋转，前一节算出的末端就是下一节的轴。
## 不读取材料图标或挂件。战场、预览、图谱和快捷键都从这里采样同一件成品。
const W = preload("res://scripts/reboot/survival/adult_weapon.gd")
const SIDES := [-1.0,1.0]
const BODY := [91,83,105,78,112,80,99,110,97,95,105,137,107,112,92,99]
const CENTER := [0,-26,-1,-21,-17,-38,0,-11,0,-27,-18,-29,-18,-21,-23,-32]
const FIT := [0.91,0.92,0.92,0.93,1.0,0.94,0.99,0.94,0.89,0.94,0.98,0.94,0.98,1.0,0.93,0.98]

static func paint(s,w: W,p: Vector2,a: float,span: float,flex: float,phase:=-1.0,tint:=Color.WHITE):
	var kind:=w.kind
	var unit: float=span*FIT[kind]/200.0
	var saved: Transform2D=s.frame
	s.frame=saved*Transform2D(a,Vector2.ONE*unit,0,p)
	s.g.draw_set_transform_matrix(s.frame)
	var t: float=s.time
	var h:=clampf(flex,0.0,1.0)
	var hot:=phase>=0.0
	var hue:=w.tint
	var center:=Vector2(CENTER[kind],0)
	var length: float=BODY[kind]
	var enamel:=tint*Color.WHITE.lerp(hue,0.29)
	var axis: float=0.0
	var tilt:=sin(t*2.59+kind*0.79)
	var glow:=0.12+0.18*h
	if not hot: glow*=0.61
	s.glow(center,50,hue,glow)
	if w.secret<0:
		# 两翼是新器官自身的甲瓣。副因子决定其剖面，材料组合决定片数、张角与宽度。
		var blade:="iV%d"%w.nerve
		for d: float in SIDES:
			for j in 1+w.variant%3:
				var root:=center+Vector2(9-13*j,d*(6+j*2))
				var yaw:=d*(2.30+w.rake+0.25*j-0.37*h+0.041*tilt)
				var feather:=(52.0+9.0*(w.variant/3)-j*3.8)*w.span
				s.graft(blade,root,yaw,feather,-d*w.breadth*1.31,tint*Color.WHITE.lerp(hue,0.64))
	match kind:
		W.SPIDER:
			for d: float in SIDES:
				for j in 4:
					var lift:=0.08*sin(t*3.5+j*1.97+d)
					var joint:=Vector2(-24+17*j,d*10.0)
					var yaw:=d*(2.45-j*0.62+lift+0.13*h)
					var len:=45.0+7*absf(1.5-j)
					var knee: Vector2=s.off(joint,yaw,len*0.81)
					var ankle:=yaw+d*((1.32-0.48*h) if j<2 else (-1.38+0.47*h))
					s.graft("iStilt",joint,yaw,len,1.33*(-d if j<2 else d),tint)
					s.graft("iTibia",knee,ankle,50.0+8*h,1.42*(d if j<2 else -d),enamel)
				s.graft("iTalon",Vector2(23,9*d),d*(0.60-0.54*h),31,-d,tint)
		W.MANTIS:
			for d: float in SIDES:
				var root:=Vector2(-28,12*d)
				var raised:=0.045*sin(t*2.7+d)
				var elbow:=d*(1.40-0.81*h+raised)
				var at: Vector2=s.off(root,elbow,55)
				var blade:=d*(0.22-0.81*h+raised)
				s.graft("iHip",root,elbow,60,d*1.18,enamel)
				s.graft("iReaper",at,blade,91,-d,tint)
				s.graft("iTibia",Vector2(-11,9*d),d*(2.66+raised*2),70,-d,enamel)
		W.TORTOISE:
			for d: float in SIDES:
				for j in 5:
					var angle:=d*(0.23+j*(0.52+0.04*h)+0.05*h)
					s.graft("iIce",Vector2(13,0).rotated(angle),angle,55.0+(j%2)*10.0+26*h,d*1.27,enamel)
				s.graft("iWall",Vector2(-31,9*d),d*(1.04+0.36*h),69,-1.1*d,tint)
		W.DRAGON:
			var knee:=Vector2(-91,-35+20*h)
			var heel:=Vector2(-22,-6-34*(1.0-h))
			var ankle: Vector2=knee.direction_to(heel)
			s.graft("iTalus",knee,ankle.angle(),knee.distance_to(heel)*1.22,1.25,tint)
			s.graft("iTalus",heel,1.85-0.66*h,48.0,1.41,tint)
			center=heel+Vector2(6,34-12*h)
			for j in range(-1,2):
				var yaw:=0.26+j*(0.37+0.21*h)-0.36*h
				var toe:=center+Vector2(11,j*13)
				s.graft("iTalon",toe,yaw,88-abs(j)*14,1.14,tint)
			s.graft("iTalon",center+Vector2(-18,4),2.53+0.29*h,49,-0.86,enamel)
		W.CANNON:
			var kick: float=0.0 if not hot else s.gate(phase,0.03,0.10,0.14,0.34)
			s.graft("iTube",Vector2(-7-28*kick,0),0,107,1.27,tint)
			for d: float in SIDES:
				s.graft("iValve",Vector2(30,d*18),d*(2.71-0.61*h),103,-d*1.17,enamel)
				s.graft("iValve",Vector2(21,d*14),d*(0.40+0.41*h),68,d*0.92,tint)
			if kick>0: s.hot_tip(Vector2(95-21*kick,0),0,47,16,hue,kick)
		W.ABYSS,W.EEL:
			var abyss:=kind==W.ABYSS
			var hinge:=Vector2(-18 if abyss else -8,0)
			var spread:=(0.87 if abyss else 0.68)*(1.0-h)+0.02
			s.graft("iTongue",hinge,0.08*sin(6.9*t),92-27*h,1.12,tint)
			for d: float in SIDES:
				var jaw:=d*(spread+0.025*sin(t*3.0+d))
				s.graft("iGullet" if abyss else "iFang",hinge+Vector2(0,12*d),jaw,111 if abyss else 99,-1.15*d,tint)
				if abyss: s.graft("iFang",hinge+Vector2(-4,d*22),d*(spread+0.47),77,-d*0.93,enamel)
				else: s.graft("iWisp",hinge+Vector2(0,d*12),d*(2.06+0.16*tilt),84,d,tint)
		W.WHEEL:
			axis=t*1.56 if not hot else t*1.56+TAU*phase*3.0
			for j in 8:
				var yaw:=axis+j*TAU/8
				var joint:=Vector2.from_angle(yaw)*23
				s.graft("iRotor",joint,yaw+0.12+0.36*h,74+9*h,1.08,tint*Color.WHITE.lerp(Color("#fd9b75") if j%2 else hue,0.39))
			axis*=-0.64
		W.MOTHER:
			var muzzle:=Vector2(48+24*h,0)
			for d: float in SIDES:
				var wing:=d*(1.04+0.42*h)
				var elbow:=Vector2(-18,d*16)
				var tip: Vector2=s.off(elbow,wing,67,-d*14)
				s.graft("iBow",elbow,wing,74,-d*1.25,tint)
				s.graft("iTissue",tip,tip.angle_to_point(muzzle),tip.distance_to(muzzle),0.42,enamel)
				for j in 3:
					s.graft("iNeedle",Vector2(-37+j*15,d*16),d*(2.65-j*0.30-0.44*h),61.0-(j%2)*12.0,1.12*d,tint)
			s.graft("iNeedle",muzzle-Vector2(39,0),0,75,1.20,enamel)
		W.MOTH:
			for d: float in SIDES:
				var flap:=sin(t*5.4+0.34)
				var spread:=0.90+0.15*flap+0.25*h
				s.graft("iTear",Vector2(-8,d*8),d*(2.45-0.34*h+flap*0.19),86*spread,-1.33*d,tint)
				s.graft("iMoon",Vector2(7,d*4),d*(1.22-0.33*h+flap*0.12),93*spread,-1.26*d,tint)
				s.graft("iWisp",Vector2(32,d*7),d*(0.39+0.07*tilt),64,-d*0.93,enamel)
		W.MIRROR:
			for d: float in SIDES:
				for j in 3:
					var joint:=Vector2(0-j*13,d*(9.0+4*j))
					var wing:=d*(0.62+j*0.61+0.40*h)
					s.graft("iFacet",joint,wing,69-j*7+h*7,d*1.23,tint)
			s.graft("iHorn",Vector2(-12-13*h,0),0.0,128,1.08,tint)
		W.HARPOON:
			for d: float in SIDES:
				var joint:=Vector2(12,d*6)
				s.graft("iHook",joint,d*(2.71-1.17*h),78*w.span,d*1.14*w.breadth,tint)
				s.graft("iFang",Vector2(17,0),d*(2.16-0.94*h),55,d*0.68,enamel)
			s.graft("iNeedle",Vector2(13,0),0,77,1.52,enamel)
		W.SCYTHE:
			# 一侧沉重的月刃，另一侧只带配重小刺。刀背绕长柄末端的轴打开。
			var hinge:=Vector2(11,0)
			var swing:=-0.99-0.52*h+0.53*w.rake
			s.graft("iLune",hinge,swing,103*w.span,-1.10*w.breadth,tint)
			s.graft("iTalon",hinge,1.36-0.27*h,47*w.breadth,0.94,enamel)
			s.graft("iHook",Vector2(-43,0),-2.66+0.20*h,54.0,0.73,enamel)
		W.POD:
			for d: float in SIDES:
				for j in range(2,-1,-1):
					var joint:=Vector2(8-j*12,d*(10+j*2))
					var yaw:=d*(0.16+j*0.47+h*(0.64+0.17*j)+w.rake)
					s.graft("iPetal",joint,yaw,(73.0-j*4.0)*w.span,-d*1.11*w.breadth,tint)
			if not hot or phase<0.19 or phase>0.82:
				var bud:=1.0 if not hot or phase<0.19 else smoothstep(0.82,1.0,phase)
				s.graft("iEgg",Vector2(25+9*h,0),0,53*bud,1.06,tint)
		W.LANCE:
			s.graft("iDrill",Vector2(3,0),0,102.0*w.span,0.92*w.breadth,tint)
			for d: float in SIDES:
				var root:=Vector2(-32-9*h,9*d)
				var yaw:=d*(0.27+0.34*h+w.rake*0.52)
				s.graft("iFacet",root,yaw,99,-1.14*d,enamel)
				s.graft("iNeedle",Vector2(-3,10*d),d*(0.10+0.24*h),83,d*1.03,tint)
		W.SHIELD:
			for d: float in SIDES:
				for j in range(3,-1,-1):
					var pivot:=Vector2(1-9*j,d*(6+6*j))
					var yaw:=d*(0.12+j*(0.31+0.19*h)+0.44*w.rake)
					s.graft("iWall",pivot,yaw,(92.0-9*j)*w.span,d*1.32*w.breadth,tint if j%2 else enamel)
			s.graft("iPlate",Vector2(9,0),0,73,1.68,tint)
	s.graft("i%d"%kind,center-Vector2.from_angle(axis)*length*0.5,axis,length,1.0 if w.secret>=0 else w.breadth,tint)
	if w.secret<0:
		var iris:=center+Vector2([6,39,27,-21,-4,5][kind-W.HARPOON],0)
		s.glint(iris,a*0.08,13.0+7*h,hue,0.54+0.37*h)
	elif hot:
		s.glow(center,46,hue,0.32*h)
	s.frame=saved
	s.g.draw_set_transform_matrix(saved)
