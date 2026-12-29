extends "res://scripts/reboot/hunt/hunt_deep_fx.gd"
## 内环异化的命中反馈。夹击、回钟、反切、雷击、折射都使用战斗已经解析出的事件。
## 贴地的痕迹在身体下方，攻击端点和收势画在上方。

func ground_blow(f: Dictionary, u: float):
	var p: Vector2=f.p
	var a: float=f.a
	var r: float=f.r
	var fade := 1.0-smoothstep(0.31,0.99,u)
	var reach := 1.0-(1.0-sat(u*2.76))**3
	var held: bool=f.style in ["wall","bell"]
	var second: bool=f.variant=="second"
	var variant: String=f.get("variant",f.style)
	var width: float=f.r*216.0/76.0
	var shadow := 0.57 if held else (0.69 if f.style=="echo" else 1.0)
	spr("ground_"+variant+str(cel(u,14)),p,width,width,a,0.5,0.5,Color(1,1,1,shadow))
	if held:
		var fixed:=1.0-smoothstep(0.48,1.0,u)
		for j in 5:
			var foot:=off(p,a,7+6*grain(j),23*(j-2))
			graft("soil",off(foot,a,-11.0),a+0.13*(j-2),38,(1.0 if j%2 else -1.0)*1.26,Color(0.94,0.84,0.73,0.87*fixed))
		# 石屑向石壁两侧剥落，保留中间的回身通道。
		for s: float in SIDES:
			var dir := a+s*1.43
			var extent := r*(0.68 if f.style=="bell" else 0.53)
			for j in 6:
				var angle := dir-s*(0.08+0.44*grain(9+j))
				var at := off(p,angle,extent*reach*(0.31+0.71*grain(j+12)))
				facet(at,angle+u*j,19*fade,8*fade,Color("#df9f68"),fade)
				slip(off(at,angle,-24),at,9,fade*0.83,GOLD,j)
	elif variant in ["echo","second","star","anchor"]:
		var num := 5 if second else 7
		if second:
			var forward:=a-0.63
			for j in 5:
				var direction:=forward+(j-2.0)*0.25
				var chunk:=off(p,direction,r*(0.21+0.69*reach))-Vector2(0,sin(u*PI)*(32+26*grain(j+4)))
				graft("soil",chunk,direction+u*6.4,52*fade,(1.0 if j%2 else -1.0)*1.26,Color(1.16,1.04,0.89,fade))
		for j in num:
			var angle := a-0.63+(j-2)*0.37 if second else (a+j*TAU/num+0.124*sin(j*2.57))
			var len := r*reach*(0.45+0.47*grain(j+9))
			var edge := Color("#8ecfce") if variant=="anchor" else Color("#ffc593")
			for k in 2:
				var at := off(p,angle,len-19*k+7*reach,(k-0.5)*15)
				facet(at,angle+u*2,16*fade,7*fade,edge,fade)
				graft("soil",off(at,angle,-16),angle,33*fade,1.2,Color(edge,fade))

func spray_blow(f: Dictionary,u: float):
	var p: Vector2=f.p
	var a: float=f.a
	var variant: String=f.get("variant",f.style)
	var width: float=f.r*224.0/76.0
	var close := 1.0-smoothstep(0.08,0.61,u)
	var alpha := 1.0
	if variant in ["wall","bell"]:
		width*=0.82
		alpha=close*(0.64 if variant=="wall" else 0.45)
	elif variant=="echo" or variant=="second":
		width*=0.79
		alpha=0.62
		for j in 6:
			var dir := a-0.63+(j-2.5)*0.497 if variant=="second" else a+j*2.399
			var tip := off(p,dir,(1-close)*f.r*(0.53+grain(j+8)*0.36))
			slip(p.lerp(tip,0.44),tip,19.0*close,close,IVORY,j)
			facet(tip,dir,22*close,8,Color("#ff8054"),close)
	elif variant=="anchor":
		alpha=0.58
		for s: float in SIDES:
			var tip := off(p,a,-24-33*(1-close),s*41)
			graft("soil",tip,a+PI+0.14*s,54*close,s,Color(1,1,1,close))
	elif variant=="cold":
		alpha=0.26
		width*=0.68
	if alpha>0.01:
		spr("spray_"+variant+str(cel(u,14)),p,width,width,a,0.5,0.5,Color(1,1,1,alpha))

func close_contact(f: Dictionary,u: float):
	var a: float=f.a
	var p: Vector2=f.p
	var k := 1-u
	for s: float in SIDES:
		match f.kind:
			"lock":
				var at := off(p,a,9+32*u,s*(18+21*u))
				graft("latch",at,a+PI+s*0.69,36*k,s,Color(1.33,1.11,1.09,k))
				slip(p,at,15,k,IVORY,int(s))
			"rebound":
				var q: Vector2=f.q
				var at := off(q,a,27*k,(32+8*u)*s)
				var flip := a+s*(0.24+0.64*u)
				slip(off(at,flip,-49,0),at,9*k,k,GOLD,int(s))
				facet(at,flip,19*k,7*k,GOLD,k)
			"pluck":
				var pivot:=off(p,a,-8,s*11)
				graft("windBack",pivot,a+PI+s*(1.24*k+0.1),46*k,-s*1.21,Color(1.38,1.26,1.28,k))
				for j in 3:
					var edge := a+s*(0.74+0.47*j)
					var from := off(p,edge,(28+14*j)*k)
					slip(from,p,12*k,0.91*k,IVORY,j)
					facet(from,edge,12*k,5,IVORY,k)
			"reverse_cut":
				var edge := a+1.07
				var tip := off(p,edge,56*s*(1-k**4))
				var path := p.lerp(tip,0.29*u)
				g.draw_line(path,tip,Color(COAL,k),12*k+0.6,true)
				g.draw_line(path,tip,Color(IVORY,k),4*k+0.25,true)
				slip(off(path,a,-9),tip,19*k,k,Color("#e6d3ff"),int(s))
				graft("riposte",off(tip,edge,-s*25),edge+(PI if s<0 else 0),27*k,s,Color(1.18,1.17,1.18,k))

func refraction(f: Dictionary,u: float):
	var p: Vector2=f.p
	var a: float=f.a
	var tilt: float=Vector2(f.normal).angle()
	var k := 1.0-smoothstep(0.19,0.94,u)
	if k<0.01: return
	var fork: bool=f.rays.size()==2
	var reach := minf(float(f.span),float(f.speed)*f.life*u)
	var extent := 31.0 if fork else 22.0
	slip(off(p,a,-53.0*k),p,14.0,k*0.61,Book.tint(10))
	for j in f.rays.size():
		var d: Vector2=f.rays[j]
		var q := p+d*reach
		var start := p.lerp(q,u*0.32)
		var hue := Color("#6ff6fd") if j==0 else Color("#bcffdf")
		g.draw_line(start,q,Color(COAL,k*0.93),8,true)
		g.draw_line(start,q,Color(hue,k*0.89),4.1,true)
		g.draw_line(start,q,Color(IVORY,k*0.81),1.27,true)
		facet(q,d.angle(),12,5,hue,k)
	# 两条折射边共用同一棱尖，没有撞墙就没有切面。
	for s: float in SIDES:
		var root:=off(p,tilt,-4,s*1.5)
		var face:=tilt+s*(1.24-0.19*float(fork))
		graft("prismCorner",root,face,extent*1.11,s*1.27,Color(1.13,1.24,1.22,0.93*k))
		facet(off(root,face,extent*0.82),face,12,4,Color("#9bfcff"),0.74*k)
	graft("mirror",off(p,tilt,-7),tilt,extent*(0.77-0.36*u),1.24,Color(1.13,1.21,1.21,k))
	glint(p,tilt,13 if fork else 11,IVORY,k)

func strike_power(f: Dictionary,u: float) -> float:
	return 1-smoothstep(0.25,0.574,u) if f.get("beat",0)>0 else 1.0-u

func strike_bolt(f: Dictionary,u: float):
	var p: Vector2=f.p
	var beat: int=f.get("beat",0)
	var end := beat==4
	var ink := WARN if f.get("foe",false) else Book.tint(9)
	var w := 1.24 if end else 1.0
	var k := strike_power(f,u)
	if k<0.005: return
	var turn := sin(f.born*23)*0.054+(-0.134 if beat%2 else 0.11)
	var phase := u/0.61 if beat>0 else u
	if end:
		var high:=off(p,-PI*0.5+turn*0.32,123*k)
		graft("thunderTongue",high,high.angle_to_point(p),high.distance_to(p),1.04,Color(1.47,1.41,1.51,k))
		slip(high,p,19,k,Color("#d9c3ff"))
		hot_tip(p,PI*0.5,26,8,IVORY,k)
		return
	spr("fall%d"%cel(phase),p,134*w,226*w,turn,65.0/134,183.0/226,Color(1,1,1,k))
	glow(p,43*w,ink,k)
	if beat>0:
		var origin := off(p,-1.57+turn,107*w)
		facet(origin,turn+1.57,36*w,6*w,IVORY,k)
		slip(origin,p,16*w,k*0.72,Color("#c3aaff"))
		for j in range(beat,4):
			var arm:=off(origin,turn,23*(j-2),-19-4*j)
			graft("thunderTongue",arm,arm.angle_to_point(origin),arm.distance_to(origin)+11,1.33,Color(1.19,1.13,1.26,0.91*k))
