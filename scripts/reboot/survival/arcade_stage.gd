extends "res://scripts/reboot/hunt/hunt_stage.gd"
## 武器数多时，简化受击碎屑和光斑。武器本体、关节、敌人预警和判定仍使用原轨迹。
var crowded:=false
const Hunters=preload("res://scripts/reboot/survival/weapon_hunters.gd")

# 蓄力时地面铺一条有流向的窄带。两侧边线在武器特效上方，与扫过虫头的判定等宽。
func floor_pass(canvas: CanvasItem,state,view: Rect2):
	super.floor_pass(canvas,state,view)
	for e: Dictionary in state.quarry.values():
		if e.hp<=0 or e.state not in ["aim_rush","rush"]: continue
		use(canvas,state)
		var a: Vector2=e.rush_from
		var b: Vector2=e.rush_to
		var angle:=a.angle_to_point(b)
		var normal:=a.direction_to(b).orthogonal()*Hunters.LANE
		if e.state=="aim_rush":
			var u:=sat(1.0-(e.attack_at-time)/e.wind_time)
			g.draw_colored_polygon(PackedVector2Array([a+normal,b+normal,b-normal,a-normal]),Color("#e13b22",0.13+0.21*u))
			var count:=maxi(1,roundi(a.distance_to(b)/83.0))
			for j in count:
				var spot:=a.lerp(b,(j+u)/count)
				spr("redShot",spot,75,25,angle,0.5,0.5,Color(1.0,0.89,0.74,0.60+0.32*u))
		else:
			var tail: Vector2=e.pos.move_toward(a,145.0)
			for side: float in SIDES:
				var offset:=normal*side*0.65
				slip(tail+offset,e.pos+offset,24,0.91,Color("#ff8049"))
		finish()

func health_bars(canvas: CanvasItem,state,view: Rect2):
	super.health_bars(canvas,state,view)
	for e: Dictionary in state.quarry.values():
		if e.hp<=0 or e.state!="aim_rush": continue
		var a: Vector2=e.rush_from
		var b: Vector2=e.rush_to
		var normal:=a.direction_to(b).orthogonal()*Hunters.LANE
		var u:=clampf(1.0-(e.attack_at-state.elapsed)/e.wind_time,0.0,1.0)
		var locked: bool=e.attack_at-state.elapsed<=Hunters.LOCK
		for side: float in SIDES:
			var offset:=normal*side
			canvas.draw_line(a+offset,b+offset,Color("#391710",0.74),5.0,true)
			canvas.draw_line(a+offset,b+offset,Color("#ff7247" if locked else "#bf4939",0.92),2.6,true)
			canvas.draw_line(a+offset,a.lerp(b,u)+offset,Color("#ffdc92"),1.8,true)

func use(canvas: CanvasItem, source, mat := Transform2D.IDENTITY):
	super.use(canvas,source,mat)
	crowded=kit.wielded().size()>=7 and not kit.sandbox

func slip(start: Vector2,end: Vector2,width: float,alpha: float,col: Color,order := 0):
	if not crowded:
		super.slip(start,end,width,alpha,col,order)
		return
	if alpha<0.04 or width<0.3: return
	var dist:=start.distance_to(end)
	if dist<4: return
	spr("rake%d"%(2+absi(order)%4),start.lerp(end,0.5),dist,width,start.angle_to_point(end),0.5,0.5,Color(col,alpha))

func hot_tip(p: Vector2,d: float,w: float,h: float,col: Color,alpha: float):
	if not crowded:
		super.hot_tip(p,d,w,h,col,alpha)
		return
	if alpha<0.035: return
	spr("shine",p,1.77*w,3.9*h,d,0.5,0.5,Color(col,alpha*0.67))
	facet(p,d,w*0.85,h*0.75,col.lightened(0.55),alpha)

func glint(at: Vector2, a: float, radius: float, col: Color, amount := 1.0):
	if not crowded:
		super.glint(at,a,radius,col,amount)
		return
	if radius<1.0 or amount<0.05: return
	spr("shine",at,radius*3.9,radius*1.62,a,0.5,0.5,Color(col,amount))
	facet(at,a,radius*1.93,radius*0.24,IVORY,amount)

# 双梭的绞丝保留原来编织的纤维。短节间的神经有自己的脉冲和方向尖端。
func thread(path: PackedVector2Array,col: Color,weight := 1.0,hot := 0.0,strong := false,alpha := 1.0):
	if not crowded or strong or path.size()<2 or path[0].distance_squared_to(path[-1])>104.0**2:
		super.thread(path,col,weight,hot,strong,alpha)
		return
	g.draw_polyline(path,Color("#190d0f",alpha),weight*3.7)
	g.draw_polyline(path,Color(col.lightened(0.17*hot),alpha),weight*1.58,true)

func brood_flash(f: Dictionary,u: float):
	if not crowded or f.enemy or f.get("manual",false) or f.shape not in ["ring","saw","pop","fizz","infall"]:
		super.brood_flash(f,u)
		return
	var fade:=1.0-u
	var r: float=f.r
	var p: Vector2=f.p
	var a: float=f.a
	match f.shape:
		"ring":
			var rad:=lerpf(U,r,1.0-fade**3)
			Cels.once(g,Cels.ECHO,u,p,Vector2.ONE*rad*2.12,a,Color.WHITE)
			if f.fill:
				for j in 6:
					var d:=a+j*PI/3.0
					var hammer:=off(p,d,U*lerpf(2.41,0.73,smoothstep(0.03,0.46,u)))
					graft("drumRim",hammer,d+PI*0.5,54.0,1.11,Color(IVORY,fade))
		"saw":
			var dir: float=f.q.angle_to_point(p) if p.distance_squared_to(f.q)>0.5 else a+f.tick*1.82
			var source:=off(p,dir,r*0.61)
			var tip:=off(source,dir+1.48,(1.0-fade**2)*51)
			slip(source,tip,8,fade,Book.tint(f.n))
			graft("sawCrampon",tip,dir+u*6.2,24*fade,0.87)
			if f.alt: slip(f.q,p,10,0.76*fade,GOLD)
		"pop","fizz":
			Cels.once(g,Cels.ACID,u,p,Vector2.ONE*r*1.78,a,Color(Color.WHITE,0.77))
			for j in 3:
				var d:=a+j*2.399+fmod(float(f.index),5.0)
				var q:=off(p,d,r*(0.4+u*0.64))-Vector2(0,43*sin(PI*u))
				spr("g_bladder",q,25*fade,22*fade,d,0.5,0.5,Color(1.24,1.44,1.15,fade))
		"infall":
			for j in 5:
				var d:=a+TAU*j/5.0
				var q:=off(p,d,r*fade)
				slip(off(q,d,48),q,15,fade,Book.tint(f.n),j)
