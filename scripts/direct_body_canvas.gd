extends Control
## Assembly coordinates are independent of the live simulation and camera.
const UI=preload("res://scripts/game_ui.gd")
const Art=preload("res://scripts/centipede_art.gd")
const Flagella=preload("res://scripts/flagella.gd")
const DragPreview=preload("res://scripts/chain_drag_preview.gd")
const SpiderArt=preload("res://scripts/spider_art.gd")
const GearArt=preload("res://scripts/rogue/rogue_gear_art.gd")
const LINK_ACTIVE = GearArt.GREEN
const MOUNT_TARGET = GearArt.BRASS
class Hotspot extends Button:
	var builder
	var canvas
	var target:Dictionary={}
	var payload:Dictionary={}
	var selected=false
	var world=Vector2.ZERO
	func _init():
		flat=true;mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		for state in ["normal","hover","pressed","focus"]:add_theme_stylebox_override(state,StyleBoxEmpty.new())
	func configure(b,c,t,p,w):
		builder=b;canvas=c;target=t;payload=p;world=w
		if payload.is_empty():
			focus_mode=Control.FOCUS_NONE
			update_mount_input()
			pressed.connect(use_mount)
			return
		if builder.uses_ground_loot():
			var part: Dictionary = payload.part
			var caption = ExpeditionText.text("%s · %s · %d 阶") % [GearArt.Catalog.name_of(part.id),
				GearArt.kind_label(part.id), int(part.get("fusion_level", 1))]
			var tip = caption
			if builder.game.run.body_takes_damage():
				tip += ExpeditionText.text("\n耐久 %d / %d") % [ceili(part.hp), int(part.max_hp)]
			builder.db.bind_gear_text(self, &"accessibility_name", caption)
			builder.db.bind_gear_text(self, &"tooltip_text", tip)
		pressed.connect(use_mount)
		focus_entered.connect(func():canvas.reveal(world);canvas.queue_redraw())
		focus_exited.connect(canvas.queue_redraw)
	func update_mount_input():
		if not payload.is_empty(): return
		var usable: bool = builder.uses_ground_loot() and builder.can_drop(target, builder.selected_data)
		mouse_filter = Control.MOUSE_FILTER_STOP if usable else Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_ALL if usable else Control.FOCUS_NONE
	func use_mount():
		if not builder.try_click_mount(target, payload) and not payload.is_empty(): builder.click(target, payload)
	func _get_drag_data(_at):
		if payload.is_empty():return null
		var preview=DragPreview.new();preview.builder=builder
		if not builder.uses_ground_loot(): preview.texture=builder.db.core_sprite(builder.db.asset(payload.part.id))
		set_drag_preview(preview);builder.begin_drag(payload.duplicate());return payload.duplicate()
	func _can_drop_data(at,data):
		return canvas._can_drop_data(position+at,data)
	func _drop_data(at,data):canvas._drop_data(position+at,data)
	func _notification(what):
		if what==NOTIFICATION_DRAG_END and is_instance_valid(builder):builder.end_drag()

var builder
var points:Array[Vector2]=[]
var angles:Array[float]=[]
var hotspots:Array=[]
var zoom=1.0
var pan=Vector2.ZERO
var center=Vector2.ZERO
var bounds=Rect2()
var panning=false
var view_adjusted=false
var display_poses:Dictionary={}
var show_head_weapon := false
var flagella=Flagella.new()
var clock=0.0
var compact
var compact_moving=false
var organs=preload("res://scripts/soft_organ_art.gd").new()
func setup(owner):
	builder=owner;clip_contents=true;mouse_filter=Control.MOUSE_FILTER_STOP
	if builder.game.get("compact_world")!=null:compact=preload("res://scripts/compact_canvas.gd").new()
	if builder.player.character_id=="spider":
		var rig=builder.spider_preview.spider_rig
		bounds=Rect2(-75,-75,150,150)
		for leg in rig.legs:bounds=bounds.expand(leg.foot).expand(leg.hip)
		for leg in range(8):
			var count=builder.player.spider_leg_count(leg)
			for depth in range(count):
				var mount=builder.player.spider_mount(leg,depth)
				var part=builder.player.parts[builder.player.part_at(mount)]
				add_hotspot({"kind":"mount","before":mount},{"kind":"mounted","part":part},rig.mount_pose(mount).point,mount,false)
			if count<4:
				var mount=builder.player.spider_mount(leg,count)
				add_hotspot({"kind":"mount","before":mount},{},rig.mount_pose(mount).point,mount,true)
	else:
		var count=builder.player.segment_count()
		# A smooth, continuous coiled body remains legible even at sixty pieces.
		for i in range(count+1):
			var distance=float(i)*56.0
			var row=int(distance/(700.0+PI*70.0))
			var travel=fmod(distance,700.0+PI*70.0)
			var direction=1.0 if row%2==0 else -1.0
			var start=0.0 if row%2==0 else 700.0
			var point=Vector2(start+direction*minf(travel,700.0),row*140.0)
			if travel>700.0:
				var angle=(travel-700.0)/70.0
				point+=Vector2(direction*sin(angle)*70.0,(1-cos(angle))*70.0)
			points.append(point)
		for i in points.size():
			var direction=points[maxi(0,i-1)]-points[mini(points.size()-1,i+1)]
			angles.append(PI if direction.length()<0.1 else direction.angle())
		bounds=Rect2(points[0],Vector2.ONE)
		for point in points:bounds=bounds.expand(point)
		for segment in range(1,count+1):
			var part=builder.player.parts[builder.player.part_at(segment)]
			add_hotspot({"kind":"segment","segment":segment},{"kind":"mounted","part":part},points[segment],segment,false)
		for before in range(1,count+2):
			var point=points[before-1]-Vector2.from_angle(angles[-1])*72.0 if before==count+1 else points[before-1].lerp(points[before],0.5)
			bounds=bounds.expand(point)
			add_hotspot({"kind":"gap","before":before},{},point,before,true)
	for control in hotspots:
		if not control.payload.is_empty():
			var part=control.payload.part
			display_poses[int(part.feedback_uid)]={"point":control.world,"angle":pose_angle(int(part.segment))}
	bounds=bounds.grow(100 if builder.player.character_id=="spider" else 175);center=bounds.get_center();fit()
func add_hotspot(target:Dictionary,payload:Dictionary,point:Vector2,index:int,gap:bool):
	var control=Hotspot.new();add_child(control);control.configure(builder,self,target,payload,point);hotspots.append(control)
	if gap:builder.insert_targets[index]=control;builder.tail_target=control
	else:builder.segment_buttons[index]=control
func world_to_view(point:Vector2)->Vector2:return (point-center)*zoom+size/2+pan
func view_to_world(point:Vector2)->Vector2:return (point-size/2-pan)/zoom+center
func fit():
	view_adjusted=false
	zoom=clampf(minf((size.x-60)/bounds.size.x,(size.y-50)/bounds.size.y),0.35,3.2);pan=Vector2.ZERO;layout_hotspots()
func zoom_at(factor:float,point:Vector2):
	view_adjusted=true
	var anchor=view_to_world(point);zoom=clampf(zoom*factor,0.3,4.5);pan=point-size/2-(anchor-center)*zoom;layout_hotspots()
func reveal(point:Vector2):
	if not Rect2(Vector2(40,40),size-Vector2(80,80)).has_point(world_to_view(point)):pan=-(point-center)*zoom;layout_hotspots()
func layout_hotspots():
	for control in hotspots:
		var gap=control.payload.is_empty()
		var diameter=clampf((22.0 if gap else 42.0)*zoom,18.0,80.0)
		control.size=Vector2.ONE*diameter;control.position=world_to_view(control.world)-control.size/2
	queue_redraw()
func _gui_input(event):
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:zoom_at(1.15,event.position);accept_event()
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:zoom_at(1/1.15,event.position);accept_event()
		elif event.button_index==MOUSE_BUTTON_MIDDLE or event.button_index==MOUSE_BUTTON_LEFT:panning=event.pressed;accept_event()
	elif event is InputEventMouseMotion and panning:view_adjusted=true;pan+=event.relative;layout_hotspots();accept_event()
func _draw():
	if builder==null:return
	if compact==null:
		organs.begin_frame()
		paint(self)
	else:
		compact.begin(self)
		paint(compact)
		compact.finish()

func paint(canvas):
	var expedition: bool = builder.cave_swarm and builder.game.run.expedition
	var gear_badges: bool = builder.uses_ground_loot()
	if expedition and builder.game.run.uses_gold(): paint_auras(canvas)
	if builder.has_meta(&"convoy_workshop"):
		var depot = builder.get_meta(&"convoy_workshop")
		var head = world_to_view(Vector2.ZERO if builder.player.character_id=="spider" else points[0])
		for part in builder.player.parts.slice(1):
			if dragging_part(part): continue
			var pose = display_poses.get(int(part.feedback_uid),{})
			if pose.is_empty(): continue
			var at = world_to_view(pose.point)
			depot.paint_vehicle(canvas,at,zoom,false)
			paint_organ(canvas,part,at,zoom)
		depot.paint_vehicle(canvas,head,zoom,true)
	elif builder.player.character_id=="spider":
		SpiderArt.draw_body(canvas,builder.spider_preview,world_to_view(Vector2.ZERO),zoom,0)
		for part in builder.player.parts.slice(1):
			if dragging_part(part):continue
			var pose=display_poses.get(int(part.feedback_uid),{})
			# A module can change before the old assembly canvas is retired.
			if pose.is_empty():continue
			Flagella.paint(canvas,flagella.poses(int(part.feedback_uid)),world_to_view(pose.point),pose.angle,zoom*0.65,part.fusion_level)
			var at = world_to_view(pose.point)
			paint_organ(canvas,part,at,zoom)
	else:
		var last=points.size()-1
		Art.tail(canvas,world_to_view(points[last]),angles[last],zoom,last==0)
		for i in range(points.size()-1,0,-1):
			var part=builder.player.parts[builder.player.part_at(i)]
			if dragging_part(part):continue
			var pose=display_poses.get(int(part.feedback_uid),{})
			# A module can change before the old assembly canvas is retired.
			if pose.is_empty():continue
			var at=world_to_view(pose.point)
			var level=int(part.get("fusion_level",1))
			Flagella.paint(canvas,flagella.poses(int(part.feedback_uid)),at,pose.angle,zoom,level)
			Art.segment(canvas,at,pose.angle,zoom,clock*3)
			paint_organ(canvas,part,at,zoom)
			if not gear_badges and level>1:canvas.draw_string(UI.font(),at+Vector2(-16,37)*zoom,ExpeditionText.text("%d阶")%level,HORIZONTAL_ALIGNMENT_CENTER,32*zoom,int(10*zoom),UI.TEAL)
		var head_at := world_to_view(points[0])
		Art.segment(canvas,head_at,angles[0],zoom,clock*3,true,false,false,0,clock,[],flagella.poses(0))
		if show_head_weapon:
			GearArt.paint_head_weapon(canvas, builder.game.run, head_at, angles[0], zoom)
	if builder.cave_swarm and builder.game.run.uses_links():
		paint_organ_links(canvas)
	if builder.has_method("paint_organ_annotations"): builder.paint_organ_annotations(canvas)
	var carried: Dictionary = builder.active_drag_data
	if carried.is_empty() and builder.uses_ground_loot() and builder.selected_data.get("kind") == "inventory":
		carried = builder.selected_data
	for control in hotspots:
		var gap=control.payload.is_empty()
		if gap and carried.is_empty():
			continue
		var target:Dictionary=control.target
		if not gap:
			if dragging_part(control.payload.part):continue
			target={"kind":"merge","segment":int(control.payload.part.segment)}
		var valid=not carried.is_empty() and builder.can_drop(target,carried)
		var hovered=builder.hovered_target==target and valid
		var point:Vector2=control.world if gap else display_poses[int(control.payload.part.feedback_uid)].point
		var at=world_to_view(point)
		if builder.uses_ground_loot() and builder.lead_mount.get("action") == target:
			paint_mount_hint(at, builder.lead_mount.mode)
		var selected: bool = not gap and (control.selected or control.has_focus())
		var target_tint = MOUNT_TARGET if gear_badges else UI.TEAL
		if valid or (selected and not gear_badges):
			var tint = target_tint if hovered or (selected and not gear_badges) else Color(target_tint, 0.35)
			canvas.draw_arc(at,clampf(27*zoom,14,90),0,TAU,40,tint,3 if hovered else 1.5,true)
		if gear_badges and selected:
			var radius = clampf(28 * zoom, 14, 88)
			var corner = radius * 0.66
			var tint = UI.AMBER if control.selected else Color(UI.AMBER, 0.45)
			for axis in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]:
				canvas.draw_polyline(PackedVector2Array([
					at + axis * Vector2(corner, radius),
					at + axis * radius,
					at + axis * Vector2(radius, corner)
				]), tint, 2.0, true)
		if hovered:
			canvas.draw_arc(at,clampf(32*zoom,22,100),0,TAU,40,UI.AMBER if not gap else target_tint,3,true)
			if gap and carried.get("kind")=="inventory":
				if gear_badges: GearArt.organ_badge(self, builder.db, carried.id, at, organ_badge_width(zoom), .65)
				else:
					var texture=builder.db.core_sprite(builder.db.asset(carried.id))
					if texture!=null:
						builder.draw_element(canvas,texture,at,zoom,{},Color(1,1,1,0.35))
		if not gap and int(control.payload.part.segment)==builder.landing_segment and builder.landing_left>0:
			canvas.draw_arc(at,(29+(1-builder.landing_left/0.65)*14)*zoom,0,TAU,48,Color(target_tint,builder.landing_left/0.65),2,true)
			if gear_badges: GearArt.emblem(self, UI.icon_texture("confirm"), at + Vector2(15, -39) * zoom, 25, Color(GearArt.GREEN, clampf(builder.landing_left * 2.4, 0, 1)))

func paint_auras(canvas):
	var run = builder.game.run
	var player = builder.player
	var spider: bool = player.character_id == "spider"
	var head = world_to_view(Vector2.ZERO if spider else points[0])
	var head_angle = Vector2.UP.angle() if spider else angles[0]
	GearArt.paint_aura(canvas, head, head_angle, zoom, run.auras_for(player.parts[0].id).size(), true)
	var scale_factor = zoom * (.8 if spider else 1.0)
	for part in player.parts.slice(1):
		if dragging_part(part): continue
		var pose: Dictionary = display_poses.get(int(part.feedback_uid), {})
		if pose.is_empty(): continue
		GearArt.paint_aura(canvas, world_to_view(pose.point), pose.angle, scale_factor, run.auras_for(part.id).size())

func paint_mount_hint(at: Vector2, mode: String):
	var pulse = .65 + .35 * sin(clock * 5.0)
	var radius = clampf(29 * zoom, 25, 43)
	var color = Color(GearArt.BRASS, .68 + .32 * pulse)
	if mode == "install":
		GearArt.frame(self, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), color, Color("564525"), 2.5)
		draw_circle(at, radius * (.7 + pulse * .15), Color(GearArt.BRASS, .18), true, -1, true)
		draw_line(at - Vector2(8, 0), at + Vector2(8, 0), color, 2.2, true)
		draw_line(at - Vector2(0, 8), at + Vector2(0, 8), color, 2.2, true)
		return
	var top = at - Vector2(0, radius + 9)
	draw_arc(at, radius, 0, TAU, 36, color, 2.5, true)
	if mode == "upgrade": GearArt.arrow(self, top + Vector2.DOWN * 7, top + Vector2.UP * 10, color, 2.6)
	else: GearArt.arrow(self, top + Vector2.LEFT * 12, top + Vector2.RIGHT * 12, color, 2.6)

func paint_organ_links(canvas):
	var run = builder.game.run
	var edges: Array = []
	if run.has_method("assembly_edges"):
		edges = run.assembly_edges()
	else:
		var drawn := {}
		for key: String in run.links.values():
			if drawn.has(key): continue
			drawn[key] = true
			edges.append({"recipe":key,"indices":run.link_mounts(key)})
	var labels: Array[Rect2] = []
	var font = UI.font()
	for edge: Dictionary in edges:
		var key: String = edge.recipe
		var pts = PackedVector2Array()
		var indices: Vector2i = edge.indices
		if mini(indices.x,indices.y) < 1: continue
		for index in [indices.x, indices.y]:
			var part: Dictionary = builder.player.parts[index]
			if dragging_part(part): continue
			var pose = display_poses.get(int(part.feedback_uid), {})
			if not pose.is_empty(): pts.append(world_to_view(pose.point))
		if pts.size() != 2 or pts[0].is_equal_approx(pts[1]): continue
		var normal = (pts[1] - pts[0]).normalized().orthogonal()
		var outward = pts[0].lerp(pts[1], 0.5) - world_to_view(Vector2.ZERO)
		if builder.player.character_id != "spider": outward = Vector2.UP
		if normal.dot(outward) < 0.0: normal = -normal
		var offset = normal * (43.0 * zoom)
		var end_inset = normal * (27.0 * zoom)
		var bar = PackedVector2Array([pts[0] + end_inset, pts[0] + offset, pts[1] + offset, pts[1] + end_inset])
		var midpoint = bar[1].lerp(bar[2], 0.5)
		canvas.draw_polyline(bar, Color("141514"), 7.0, true)
		canvas.draw_polyline(bar, LINK_ACTIVE, 3.5, true)
		for endpoint in [bar[0], bar[-1]]:
			canvas.draw_circle(endpoint, 5.5, Color("141514"), true, -1, true)
			canvas.draw_circle(endpoint, 3.5, LINK_ACTIVE, true, -1, true)
		if not Rect2(Vector2.ZERO, size).has_point(midpoint): continue
		var title: String = ExpeditionText.text(GearArt.Catalog.LINKS[key].title)
		var extent = Vector2(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 22, 28)
		var at = midpoint + normal * (absf(normal.x) * extent.x * .5 + absf(normal.y) * extent.y * .5 + 8)
		var label = Rect2(at.clamp(extent * .5, size - extent * .5) - extent * .5, extent)
		for other in labels:
			if label.intersects(other.grow(4)):
				label.position.y = other.position.y - extent.y - 5 if other.end.y + extent.y + 5 > size.y else other.end.y + 5
		labels.append(label)
		var label_edge = midpoint.clamp(label.position, label.end)
		canvas.draw_line(midpoint, label_edge, Color("141514"), 5.0, true)
		canvas.draw_line(midpoint, label_edge, LINK_ACTIVE, 2.0, true)
		GearArt.frame(self, label, LINK_ACTIVE, Color("213128"))
		canvas.draw_string(font, label.position + Vector2(11, 19), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, LINK_ACTIVE)

func pose_angle(segment:int)->float:
	return Vector2(builder.spider_preview.spider_rig.mount_pose(segment).direction).angle() if builder.player.character_id=="spider" else angles[clampi(segment,0,angles.size()-1)]

func dragging_part(part:Dictionary)->bool:
	return not builder.drag_cancelled and builder.active_drag_data.get("kind")=="mounted" and builder.active_drag_data.get("part",{})==part

# Hit testing uses the fixed insertion slots, never the moving artwork, so a
# neighbor sliding under the pointer cannot flip the target back and forth.
func target_at(at:Vector2,data:Dictionary)->Dictionary:
	var point=view_to_world(at)
	var best=INF
	var nearest=null
	for control in hotspots:
		var distance=point.distance_to(control.world)
		if distance<best:best=distance;nearest=control
	if nearest==null or best>64:return {}
	var target:Dictionary=nearest.target
	if not nearest.payload.is_empty():
		var segment=int(nearest.payload.part.segment)
		var merge={"kind":"merge","segment":segment}
		if best < 46 and data.get("kind") == "rune": return merge
		if best < 18 and builder.uses_ground_loot() and data.get("kind") == "inventory": return merge
		if best < (22 if builder.uses_ground_loot() else 16) and builder.can_drop(merge,data): return merge
		if builder.player.character_id=="spider":return target
		var axis=-Vector2.from_angle(angles[segment])
		return {"kind":"gap","before":segment+(1 if (point-nearest.world).dot(axis)>0 else 0)}
	return target

func _can_drop_data(_at,data):
	if not data is Dictionary:return false
	var target=target_at(local_pointer(),data)
	builder.hover_mount(target)
	return builder.can_drop(target,data)

func _drop_data(_at,data):builder.drop(target_at(local_pointer(),data),data)

func target_poses()->Dictionary:
	var result:Dictionary={}
	for control in hotspots:
		if not control.payload.is_empty():
			var part=control.payload.part
			result[int(part.feedback_uid)]={"point":control.world,"angle":pose_angle(int(part.segment))}
	var data:Dictionary=builder.active_drag_data
	var target:Dictionary=builder.hovered_target
	if builder.player.character_id!="centipede" or data.get("kind")!="mounted" or target.get("kind")!="gap" or not builder.can_drop(target,data):return result
	var order=builder.player.body_part_indices()
	var source=builder.player.parts.find(data.part)
	var start=order.find(source)
	var destination=int(target.before)-1
	order.erase(source)
	if destination>start:destination-=1
	order.insert(destination,source)
	for i in order.size():
		var uid=int(builder.player.parts[order[i]].feedback_uid)
		result[uid]={"point":points[i+1],"angle":angles[i+1]}
	return result

func _process(dt:float):
	if builder==null:return
	if compact!=null:
		var moving:bool=not builder.active_drag_data.is_empty() or builder.landing_left>0
		if not moving:
			if compact_moving:
				display_poses=target_poses()
				queue_redraw()
			compact_moving=false
			return
		compact_moving=true
	clock+=dt
	if not builder.active_drag_data.is_empty():
		builder.hover_mount(target_at(local_pointer(),builder.active_drag_data) if Rect2(Vector2.ZERO,size).has_point(local_pointer()) else {})
	var targets=target_poses()
	for uid in targets:
		var pose=display_poses.get(uid,targets[uid])
		pose.point=Vector2(pose.point).lerp(targets[uid].point,1-exp(-16*dt))
		pose.angle=lerp_angle(pose.angle,targets[uid].angle,1-exp(-16*dt))
		display_poses[uid]=pose
	for part in builder.player.parts.slice(1):
		var uid=int(part.feedback_uid)
		var pose=display_poses.get(uid,{})
		if not pose.is_empty() and int(part.get("fusion_level",1))>1:
			flagella.step(uid,pose.point,pose.angle,Flagella.fusion_count(int(part.fusion_level)),false,dt,clock)
	if not points.is_empty():flagella.step(0,points[0],angles[0],2,true,dt,clock)
	queue_redraw()

func capture_drop(part:Dictionary):
	if builder.active_drag_data.get("kind")=="mounted" and builder.hovered_target.get("kind")!="merge":
		display_poses[int(part.feedback_uid)]={"point":view_to_world(local_pointer()),"angle":pose_angle(int(part.segment))}

func local_pointer()->Vector2:
	return get_global_transform().affine_inverse()*builder.drag_pointer

func organ_badge_width(scale_factor: float) -> float:
	var width = 36.0 if builder.player.character_id == "spider" else 46.0
	return minf(width * scale_factor, 56.0)

func paint_organ(canvas,part:Dictionary,at:Vector2,scale_factor:float):
	if builder.uses_ground_loot():
		var width = organ_badge_width(scale_factor)
		GearArt.organ_badge(self, builder.db, part.id, at, width)
		var font_size = clampi(roundi(width * .30), 8, 15)
		var rank_top = at + Vector2(0, width * .5 - 2.0)
		GearArt.rank_badge(self, rank_top, int(part.get("fusion_level", 1)), GearArt.tint(part.id), font_size, true)
		return
	var core=builder.db.asset(part.id)
	var texture=preload("res://scripts/mutation_branches.gd").core_texture(builder.player,core)
	if compact!=null:
		if texture!=null:builder.draw_element(canvas,texture,at,scale_factor,part)
	else:
		organs.paint(self,str(part.feedback_uid),texture,at,builder.element_bounds(scale_factor,part),builder.ASSEMBLY_FACING+PI/2,builder.db.Armaments.variant(builder.db,core),clock,0.0,Color.WHITE,float(part.feedback_uid))
