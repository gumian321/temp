extends RefCounted
## Screen-edge bone pointer. Sized in screen pixels, independent of world zoom.
const GeometryBatch=preload("res://scripts/pointer_geometry_batch.gd")
static var use_geometry_batch=OS.get_environment("RBPEW_ENABLE_POINTER_GEOMETRY_BATCH")!="0" and OS.get_environment("RBPEW_LEGACY_POINTER_GEOMETRY_BATCH")!="1"
static var use_ordered_instances=OS.get_environment("RBPEW_ENABLE_POINTER_INSTANCES")!="0"
static func layout(view:Vector2,target:Vector2)->Dictionary:
	var center=view*.5
	var safe=Rect2(Vector2(60,116),Vector2(maxf(1,view.x-120),maxf(1,view.y-230)))
	if safe.has_point(target):return {}
	var direction=center.direction_to(target)
	if direction.is_zero_approx():return {}
	var limits=Vector2((safe.end.x-center.x) if direction.x>=0 else (center.x-safe.position.x),(safe.end.y-center.y) if direction.y>=0 else (center.y-safe.position.y))
	var distance=minf(limits.x/maxf(.001,absf(direction.x)),limits.y/maxf(.001,absf(direction.y)))
	var point=center+direction*distance
	var radar=Rect2(view-Vector2(260,280),Vector2(260,280))
	if radar.has_point(point) and direction.y>0:
		point=center+direction*((view.y-292-center.y)/direction.y)
	return {"point":point,"direction":direction,"label":(point-direction*40-Vector2(48,-28)).clamp(Vector2(8,104),view-Vector2(104,94))}

static func paint(game,canvas=null):
	if canvas==null:canvas=game
	var targets=game.combat.enemies.filter(func(e):return e.hp>0 and int(e.get("parent",0))==0 and (e.kind=="AIBossUnit" or e.get("objective",false)) and not (e.role=="friendly" and e.get("group","")=="mission_traders"))
	targets.sort_custom(func(a,b):return a.kind=="AIBossUnit" if (a.kind=="AIBossUnit")!=(b.kind=="AIBossUnit") else a.position.distance_squared_to(game.player.head)<b.position.distance_squared_to(game.player.head))
	var drawn:Array=[]
	var pointers:Array=[]
	for e in targets:
		var pose=layout(game.get_viewport_rect().size,game.world(e.position))
		if pose.is_empty() or drawn.any(func(p):return p.distance_to(pose.point)<80):continue
		drawn.append(pose.point)
		if drawn.size()>4:break
		pose.text=(ExpeditionText.text("首领") if e.kind=="AIBossUnit" else ExpeditionText.text("目标"))+"  %dm"%roundi(Vector2(e.position).distance_to(game.player.head)/48)
		pointers.append(pose)
	# Text follows geometry only when no later pointer can overlap prior text.
	# Keep the original painter order in crowded corner configurations.
	var group=canvas==game and use_geometry_batch and use_ordered_instances
	if group:
		for i in pointers.size():
			var font=game.UI.font()
			var width=maxf(96,font.get_string_size(pointers[i].text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)
			var text_bounds=Rect2(Vector2(pointers[i].label)+Vector2(-4-(width-96)*.5,-font.get_height(14)-4),Vector2(width+10,font.get_height(14)+12))
			for j in range(i+1,pointers.size()):
				if text_bounds.intersects(GeometryBatch.screen_bounds(pointers[j].point,pointers[j].direction)):group=false
	if group:GeometryBatch.paint_many(game,pointers)
	for pose in pointers:
		var direction:Vector2=pose.direction
		if group:pass
		elif canvas==game and use_geometry_batch:GeometryBatch.paint(game,pose.point,direction)
		else:
			var side=direction.orthogonal()
			var tip:Vector2=pose.point+direction*12
			var base:Vector2=pose.point-direction*14
			var outline=PackedVector2Array([tip,base+side*9,base+direction*6,base-side*9,tip])
			canvas.draw_colored_polygon(outline,Color("121212"))
			canvas.draw_polyline(outline,Color("d7d3c3"),1.4,true)
			canvas.draw_line(base+direction*8,tip-direction*3,Color("ff387c"),2.0,true)
			var gem=base-direction*12
			canvas.draw_colored_polygon(PackedVector2Array([gem+direction*6,gem+side*4,gem-direction*6,gem-side*4]),Color("ff387c"))
		var label:String=pose.text
		canvas.draw_string(game.UI.font(),pose.label+Vector2(1,1),label,HORIZONTAL_ALIGNMENT_CENTER,96,14,Color("111111"))
		canvas.draw_string(game.UI.font(),pose.label,label,HORIZONTAL_ALIGNMENT_CENTER,96,14,Color("eee9d9"))
