extends RefCounted
## 和技能同一套逐帧原画。每段雷链各自取方向，吸髓虫实际沿命中点回到虫头。
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const Parts = preload("res://scripts/reboot/reboot_parts.gd")

static func effects(c: CanvasItem, links):
	for fx in links.effects:
		var u := clampf(1.0 - (float(fx.until) - links.clock) / fx.life,0.0,1.0)
		var a: Vector2 = fx.a
		var b: Vector2 = fx.b
		var r: float = fx.width
		var angle := a.angle_to_point(b)
		var tint := Color(links.COLORS[fx.id],0.84)
		match int(fx.id):
			0:
				var tip := a.lerp(b,smoothstep(0.0,0.28,u))
				Cels.once(c,Cels.FLASH,u,a.lerp(tip,0.5),Vector2(a.distance_to(tip),r),angle,tint)
				Cels.once(c,Cels.SHARDS,u,tip,Vector2.ONE*r*1.9,angle,tint)
			1:
				Cels.once(c,Cels.THREAD,u,a.lerp(b,0.5),Vector2(a.distance_to(b),r),angle,tint)
				Cels.once(c,Cels.SPARKS,u,b,Vector2.ONE*r*1.9,angle,tint)
			2:
				Cels.once(c,Cels.SURF,u,a,Vector2.ONE*r*2.0,-u*0.7,Color(tint,0.56))
				Cels.once(c,Cels.VAPOR,u,a-Vector2(0,u*55),Vector2(r*1.4,r*0.7),0,Color(tint,0.52))
			3:
				Cels.once(c,Cels.FIRE,u,a-Vector2(0,r*0.24),Vector2.ONE*r*1.65,0,Color(tint,0.66))
				Cels.once(c,Cels.ACID,u,a,Vector2(r*2,r*1.2),0,Color("#ffd275",0.51))
			4:
				var p := a.lerp(b,smoothstep(0.0,1.0,u))+a.direction_to(b).orthogonal()*sin(u*PI)*48.0
				Parts.fit(c,"larva",p,r,links.clock,p.angle_to_point(b),tint)
				Cels.once(c,Cels.SPARKS,u,a,Vector2.ONE*r*1.6,angle,tint)
			5:
				Cels.once(c,Cels.WEB,u,a,Vector2.ONE*r*2.0,0,Color(tint,0.5))
				for j in 5:
					var d := Vector2.from_angle(j*TAU/5.0)
					var p := a+d*r*0.73
					Cels.once(c,Cels.SHARDS,u,p,Vector2(84,64),d.angle(),tint)
