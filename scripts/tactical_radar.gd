extends Node2D
## Navigation instruments: real cave cells, clear location and target symbols.
const Art=preload("res://scripts/charcoal_art.gd")
const UI=preload("res://scripts/game_ui.gd")
const Print=preload("res://scripts/hud_print_art.gd")
const Guide=preload("res://scripts/field_guide.gd")
const Navigation=preload("res://scripts/navigation_map.gd")
const Ironjaw=preload("res://scripts/rogue/rogue_ironjaw.gd")
const ShopIcon=preload("res://assets/ui_field/ironjaw_gold_coin.png")
const PortalIcon=preload("res://assets/rogue_warnings/exit_black_hole.png")
const PLAYER=Color("e95279")
const HOSTILE=Color("db8878")
const TARGET=Color("e4bc73")
const FRIEND=Color("83c7ad")
const MAP_FOG=Color("12161b")
var game
var frame:Node2D
var mini=Navigation.new()
var large=Navigation.new()
var survey=Navigation.Survey.new()
var surface:Node2D
var map_fog_texture: ImageTexture
var map_fog_stamp: Array = []
var map_level=1
var compact
var cave_swarm=false
class Surface extends Node2D:
	var rect=Rect2()
	var map_texture:Texture2D
	func _draw():
		if map_texture!=null:draw_texture_rect(map_texture,rect,false)
class Frame extends Node2D:
	var rect=Rect2()
	func redraw_cache_regions()->Array:return [rect.grow(16)]
	func _draw():
		if has_meta(&"convoy_workshop"):
			draw_style_box(get_meta(&"convoy_workshop").plaque(true),rect)
		elif rect.size.x>400:draw_style_box(UI.flat_style(Color(Guide.INK),Guide.FAINT,0),rect)
		else:Print.paint(self,"map",rect)
func _ready():
	frame=Frame.new();frame.rect=bounds(get_viewport_rect().size);frame.z_index=-2;frame.show_behind_parent=true;frame.visible=false;add_child(frame)
	mini.survey=survey;large.survey=survey
	surface=Surface.new();surface.z_index=-1;surface.show_behind_parent=true;surface.visible=false
	surface.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var ink=ShaderMaterial.new();ink.shader=preload("res://shaders/navigation_map.gdshader");surface.material=ink;add_child(surface)

func reset_survey():
	var flashlight: bool = cave_swarm and game.run != null and game.run.cave is Ironjaw and not game.run.preview
	survey = Navigation.Survey.new(flashlight)
	mini = Navigation.new()
	large = Navigation.new()
	mini.survey = survey
	large.survey = survey
	map_level = 1
	map_fog_stamp.clear()
	surface.visible = false
	surface.material.set_shader_parameter("hide_unexplored", flashlight)
	queue_redraw()

func _process(_dt:float):
	if not visible: return
	if game==null or game.run==null or game.player==null or game.screen not in ["game","pause","rewards","result"]:return
	var cave=game.run.cave if cave_swarm else null
	if game.radar_mode and survey.flashlight:
		var version = survey.version
		survey.observe(game, cave)
		if survey.version != version: queue_redraw()
		return
	mini.prepare(game,false,1,cave)
	var changed=mini.advance(1000)
	if game.radar_mode and game.screen=="game" and not (cave_swarm and cave is Ironjaw):
		large.prepare(game,true,map_level,cave)
		changed=large.advance(2500) or changed
	if changed:queue_redraw()
var use_icon_atlas=OS.get_environment("RBPEW_ENABLE_RADAR_ICON_ATLAS")!="0" and OS.get_environment("RBPEW_LEGACY_RADAR_ICON_ATLAS")!="1"
var icon_atlas=preload("res://scripts/radar_icon_atlas.gd").new()
var atlas_attempted=false
var atlas_ready=false
var atlas_sources:Dictionary={}
var retired_icon_resources:Array=[]
var icon_batch=preload("res://scripts/radar_icon_batch.gd").new()

func paint_icon(source:Texture2D,rect:Rect2,tint:Color):
	if icon_batch.paint(self,source,rect,tint):return
	icon_batch.interrupt();draw_texture_rect(source,rect,false,tint)

func prepare_icons(db):
	if not use_icon_atlas:return
	retired_icon_resources.append_array(icon_atlas.mapped.values())
	atlas_attempted=true;atlas_sources.clear()
	for id in db.stores.AIDataStore.threatsLevelSprites:atlas_sources[str(id)]=db.sprite(id)
	atlas_ready=icon_atlas.build(atlas_sources)
	for source in atlas_sources.values():
		if source!=null and not source.changed.is_connected(invalidate_icons):source.changed.connect(invalidate_icons)

func invalidate_icons():atlas_attempted=false;atlas_ready=false

func threat_texture(db,id)->Texture2D:
	var original:Texture2D=db.sprite(id)
	if not use_icon_atlas:return original
	if not atlas_attempted or atlas_sources.get(str(id))!=original:prepare_icons(db)
	if atlas_ready:
		var packed:Texture2D=icon_atlas.texture(str(id))
		if packed!=null:return packed
	return original

static func bounds(viewport_size:Vector2,show_fps:bool=true)->Rect2:
	var compact=viewport_size.x<1000 or viewport_size.y<700
	var extent=Vector2(120,120) if compact else Vector2(146,146)
	return Rect2(Vector2(viewport_size.x-extent.x-16,viewport_size.y-extent.y-(85 if show_fps else 16)),extent)

func map_bounds()->Rect2:
	return bounds(get_viewport_rect().size,bool(game.save.state.settings.get("show_fps",false)) if game!=null else true)

func large_bounds()->Rect2:
	var size=get_viewport_rect().size
	var available=Vector2(maxf(200,size.x-96),maxf(120,size.y-246))
	var extent=Vector2(256,128)*minf(available.x/256,available.y/128)
	return Rect2(Vector2((size.x-extent.x)*.5,174+(available.y-extent.y)*.5),extent)

func _unhandled_input(event):
	if game==null or game.screen!="game" or not game.radar_mode:return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		map_level=clampi(map_level+(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1),1,4)
		queue_redraw();get_viewport().set_input_as_handled()

func draw_terrain(canvas,map,rect:Rect2):
	surface.visible=map.ready
	if map.ready:
		if surface.map_texture!=map.texture or surface.rect!=rect:
			surface.map_texture=map.texture;surface.rect=rect;surface.queue_redraw()
	else:canvas.draw_rect(rect,Navigation.UNKNOWN)
	canvas.draw_rect(rect,Guide.FAINT,false,1)

func diamond(canvas,at:Vector2,radius:float,color:Color,filled:bool=true):
	var points=PackedVector2Array([at+Vector2(0,-radius),at+Vector2(radius,0),at+Vector2(0,radius),at+Vector2(-radius,0),at+Vector2(0,-radius)])
	if filled:canvas.draw_colored_polygon(points,color)
	else:canvas.draw_polyline(points,color,1.8,true)

func markers(canvas,map,rect:Rect2,full:bool):
	if not map.ready:return
	var inner=rect.grow(-14 if full else -7)
	var labels:Array=[]
	if cave_swarm and game.run.has_campaign_goal():
		var destination: Vector2 = game.run.campaign_goal_position()
		var marker: Vector2 = map.project(destination,rect).clamp(inner.position,inner.end)
		if game.run.has_stage_portal():
			canvas.draw_texture_rect(PortalIcon,Rect2(marker-Vector2.ONE*8,Vector2.ONE*16),false)
		else: diamond(canvas,marker,7 if full else 5,TARGET,false)
		for at in game.run.available_shops():
			var shop: Vector2 = map.project(at, rect)
			if inner.has_point(shop) and survey.charted(at): draw_shop_icon(canvas, shop, 16.0)
	var enemies=game.run.enemies if cave_swarm else game.combat.enemies
	for enemy in enemies:
		if float(enemy.get("hp",0))<=0 or int(enemy.get("parent",0))>0 or enemy.kind=="Asteroid":continue
		if cave_swarm and enemy.has("plates") and game.run.has_campaign_goal():continue
		var position=Vector2(enemy.pos if cave_swarm else enemy.position)
		var point=map.project(position,rect)
		var boss:bool=enemy.kind in ["AIBossUnit","boss"]
		var important=boss or bool(enemy.get("objective",false))
		var friendly=enemy.get("role","")=="friendly"
		if not inner.has_point(point) and not (full and important):continue
		if not survey.charted(position): continue
		if not important and survey.exposure(position)<.35:continue
		point=point.clamp(inner.position,inner.end)
		if important:
			diamond(canvas,point,7 if full else 4,FRIEND if friendly else TARGET,false)
			if full and not cave_swarm:labels.append({"point":point,"boss":boss,"distance":position.distance_to(game.player.head)})
		elif enemy.kind=="ContainerObject":canvas.draw_rect(Rect2(point-Vector2.ONE*2,Vector2.ONE*4),Guide.PAPER,false,1)
		else:canvas.draw_circle(point,2.6 if full else 1.8,FRIEND if friendly else HOSTILE)
	if full:
		labels.sort_custom(func(a,b):return a.distance<b.distance)
		var occupied:Array=[]
		for info in labels:
			if occupied.size()>=4:break
			if occupied.any(func(point):return point.distance_to(info.point)<90):continue
			occupied.append(info.point)
			var text=game.db.ui("BOSS","首领") if info.boss else game.db.ui("TARGET","目标")
			text+=" %dm"%roundi(info.distance/48.0)
			var at=(Vector2(info.point)+Vector2(13,-12)).clamp(rect.position+Vector2(8,22),rect.end-Vector2(142,10))
			canvas.draw_rect(Rect2(at+Vector2(-4,-18),Vector2(140,24)),Color(Guide.INK,.92))
			canvas.draw_string(UI.font(),at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,15,TARGET)
	var own=map.project(game.player.head,rect).clamp(inner.position,inner.end)
	if full:
		var direction=Vector2(game.player.facing).normalized();var side=direction.orthogonal()
		var arrow=PackedVector2Array([own+direction*12,own-direction*8+side*8,own-direction*4,own-direction*8-side*8,own+direction*12])
		canvas.draw_circle(own,16,Color(Guide.INK,.8));canvas.draw_colored_polygon(arrow,PLAYER);canvas.draw_polyline(arrow,Guide.PAPER,1.1,true)
		if not cave_swarm:canvas.draw_string(UI.font(),own+Vector2(17,6),game.db.ui("YOU","你"),HORIZONTAL_ALIGNMENT_LEFT,-1,17,Guide.PAPER)
	else:canvas.draw_circle(own,4,PLAYER);canvas.draw_arc(own,5.5,0,TAU,20,Guide.PAPER,1,true)

func large_map(canvas):
	if cave_swarm and game.run.cave is Ironjaw:
		paint_expedition_plan(canvas)
		return
	var view=get_viewport_rect().size
	var rect=large_bounds()
	if cave_swarm:
		draw_terrain(canvas,large,rect)
		markers(canvas,large,rect,true)
		return
	canvas.draw_string(UI.font(),Vector2(rect.position.x,145),game.db.ui("REGION MAP","区域地图"),HORIZONTAL_ALIGNMENT_LEFT,-1,26,Guide.PAPER)
	var key=UI.key_label(int(game.save.state.settings.bindings.get("radar",KEY_TAB)),game.db.language.begins_with("Chinese"))
	canvas.draw_string(UI.font(),Vector2(rect.end.x-280,145),key+game.db.ui(" / CLOSE  ·  WHEEL / ZOOM"," / 返回  ·  滚轮缩放"),HORIZONTAL_ALIGNMENT_RIGHT,280,14,Guide.MUTED)
	draw_terrain(canvas,large,rect);markers(canvas,large,rect,true)
	if not large.ready:canvas.draw_string(UI.font(),rect.get_center()-Vector2(40,0),game.db.ui("Opening map…","展开地图…"),HORIZONTAL_ALIGNMENT_LEFT,-1,17,Guide.MUTED)
	var words=[game.db.ui("YOU","你"),game.db.ui("ENEMY","敌人"),game.db.ui("TARGET","目标"),game.db.ui("ALLY","友方"),game.db.ui("PASSAGE","通道"),game.db.ui("ROCK","岩层"),game.db.ui("CHASM","深坑"),game.db.ui("UNEXPLORED","未探索")]
	var colors=[PLAYER,HOSTILE,TARGET,FRIEND,Navigation.PASSAGE,Navigation.ROCK,Color("080a09"),Navigation.UNSCOUTED]
	var columns=4 if view.x<1100 else 8
	var reserved=238 if columns==8 and bool(game.save.state.settings.get("show_fps",false)) else 0
	var pitch=minf(118,(view.x-96-reserved)/columns)
	for i in words.size():
		var at=Vector2(48+(i%columns)*pitch,view.y-(48 if columns==4 else 32)+(i/columns)*24)
		var swatch=Rect2(at-Vector2(0,12),Vector2(10,10))
		canvas.draw_rect(swatch,colors[i]);canvas.draw_rect(swatch,Guide.FAINT,false,1)
		canvas.draw_string(UI.font(),at+Vector2(17,0),words[i],HORIZONTAL_ALIGNMENT_LEFT,-1,12 if view.x<1100 else 15,Guide.MUTED)
	if large.ready:
		var scale=rect.size.x/large.world_rect().size.x*480.0
		var start=rect.end-Vector2(scale+20,20)
		canvas.draw_line(start,start+Vector2(scale,0),Guide.PAPER,2)
		canvas.draw_string(UI.font(),start+Vector2(-12,-9),game.db.ui("10 m","10 米"),HORIZONTAL_ALIGNMENT_LEFT,-1,13,Guide.PAPER)

func paint_expedition_plan(canvas):
	surface.visible = false
	var rect = large_bounds()
	var run = game.run
	var cave: Ironjaw = run.cave
	var first = run.stage == 0
	var bounds = cave.map_bounds()
	var factor = minf(rect.size.x / bounds.size.x, rect.size.y / bounds.size.y)
	var origin = rect.get_center() - bounds.get_center() * factor
	var plan_rect = Rect2(origin + bounds.position * factor, bounds.size * factor)
	var depot = get_meta(&"convoy_workshop") if has_meta(&"convoy_workshop") else null
	canvas.draw_rect(plan_rect, Color("253e43") if depot != null else (MAP_FOG if survey.flashlight else Color("1b1d1a")))
	if survey.flashlight: _paint_explored_area(canvas, cave, plan_rect, bounds)
	canvas.draw_rect(plan_rect, Guide.FAINT, false, 1)
	var colors = [Color("a1b8aa"), Color("c38791"), Color("c3a165")]
	if depot != null: colors = [Color("a2d8bd"),Color("e9b2a2"),Color("e6c28c")]
	var routes = cave.map_routes()
	for i in routes.size():
		var route: Array = routes[i]
		var points: Array = route[1]
		for j in range(1,points.size()):
			var a: Vector2 = points[j-1]
			var b: Vector2 = points[j]
			var color: Color = colors[i % colors.size()]
			var stroke = maxf(1.0, float(route[0]) * factor * .43)
			if first:
				for index in Ironjaw.SHORTCUTS.size():
					var pair = Ironjaw.SHORTCUTS[index]
					if a != pair[0] or b != pair[1] or cave.open_shortcuts[index]: continue
					_paint_charted_route(canvas, cave, a.lerp(b, Ironjaw.WALL_END), b, origin, factor, color, stroke)
					b = a.lerp(b, Ironjaw.WALL_START)
					break
			_paint_charted_route(canvas, cave, a, b, origin, factor, color, stroke)
	for item in cave.map_markers():
		if not survey.charted(cave.map_to_world(item[0])): continue
		var point: Vector2 = origin + Vector2(item[0]) * factor
		canvas.draw_circle(point, 5.5, item[1])
	if first:
		for index in Ironjaw.SHORTCUTS.size():
			var pair = Ironjaw.SHORTCUTS[index]
			var wall = Vector2(pair[0]).lerp(pair[1], .5)
			if survey.charted(cave.map_to_world(wall)):
				diamond(canvas, origin + wall * factor, 5, FRIEND if cave.open_shortcuts[index] else TARGET, false)
		for spec in cave.side_bosses():
			if not survey.charted(cave.map_to_world(spec.at)): continue
			diamond(canvas, origin + Vector2(spec.at) * factor, 6,
				Color("69756e") if run.defeated_side_bosses.has(spec.id) else HOSTILE, false)
		var drain_at = cave.drain_latch()
		if survey.charted(drain_at):
			var drain = origin + cave.map_position(drain_at) * factor
			canvas.draw_polyline(PackedVector2Array([drain + Vector2(-5,3),drain + Vector2(0,-3),drain + Vector2(5,3)]), FRIEND, 1.7, true)
		if run.body.sealed_x < INF and survey.charted(cave.map_to_world(Ironjaw.GATE)):
			var barrier = origin + Ironjaw.GATE * factor
			diamond(canvas, barrier, 6, TARGET, false)
	for at in run.available_shops():
		if survey.charted(at): draw_shop_icon(canvas, origin + cave.map_position(at) * factor, 27.0)
	if run.has_campaign_goal():
		var goal: Vector2 = origin + cave.map_position(run.campaign_goal_position()) * factor
		var portal: bool = run.has_stage_portal()
		if portal: canvas.draw_texture_rect(PortalIcon, Rect2(goal - Vector2.ONE * 14, Vector2.ONE * 28), false)
		else:
			diamond(canvas, goal, 10, TARGET, false)
			diamond(canvas, goal, 3, HOSTILE)
		var title: String = run.campaign_goal_name()
		if depot != null and not portal and not run.first_gate_needs_clear(): title = depot.Nursery.BOSS_NAMES[run.stage]
		var width = UI.font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var x = clampf(goal.x - width * .5, plan_rect.position.x + 6, plan_rect.end.x - width - 6)
		canvas.draw_string(UI.font(), Vector2(x, goal.y - 17), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, FRIEND if portal else TARGET)
	var own = origin + cave.map_position(game.player.head) * factor
	canvas.draw_circle(own, 8, PLAYER)
	canvas.draw_arc(own, 10, 0, TAU, 22, Guide.PAPER, 1, true)

func _paint_explored_area(canvas: CanvasItem, cave: Ironjaw, rect: Rect2, bounds: Rect2):
	var world_bounds = Rect2(cave.map_to_world(bounds.position), Vector2.ZERO).expand(cave.map_to_world(bounds.end))
	var low = Vector2i((world_bounds.position / survey.grid_step).floor()) - Vector2i.ONE
	var high = Vector2i((world_bounds.end / survey.grid_step).ceil()) + Vector2i.ONE
	var cells = high - low
	var stamp = [cave.get_instance_id(), survey.version]
	if map_fog_stamp != stamp:
		var image = Image.create(cells.x, cells.y, false, Image.FORMAT_RGBA8)
		image.fill(Color.TRANSPARENT)
		for cell: Vector2i in survey.explored:
			var pixel = cell - low
			if pixel.x < 0 or pixel.y < 0 or pixel.x >= cells.x or pixel.y >= cells.y: continue
			image.set_pixelv(pixel, Color("40514c", float(survey.explored[cell]) * .72))
		if map_fog_texture != null and map_fog_texture.get_size() == Vector2(cells): map_fog_texture.update(image)
		else: map_fog_texture = ImageTexture.create_from_image(image)
		map_fog_stamp = stamp
	var source = Rect2(world_bounds.position / survey.grid_step - Vector2(low), world_bounds.size / survey.grid_step)
	canvas.draw_texture_rect_region(map_fog_texture, rect, source)

func _paint_charted_route(canvas: CanvasItem, cave: Ironjaw, a: Vector2, b: Vector2, origin: Vector2, factor: float,
		color: Color, width: float):
	if not survey.flashlight:
		canvas.draw_line(origin + a * factor, origin + b * factor, color, width, true)
		return
	var start = cave.map_to_world(a)
	var finish = cave.map_to_world(b)
	var steps = maxi(1, ceili(start.distance_to(finish) / (survey.grid_step * .5)))
	var charted_from = -1
	for i in steps + 1:
		var t = float(i) / steps
		if i < steps and survey.charted(start.lerp(finish, (i + .5) / steps)):
			if charted_from < 0: charted_from = i
		elif charted_from >= 0:
			canvas.draw_line(origin + a.lerp(b, float(charted_from) / steps) * factor,
				origin + a.lerp(b, t) * factor, color, width, true)
			charted_from = -1

func draw_shop_icon(canvas: CanvasItem, at: Vector2, extent: float):
	canvas.draw_circle(at, extent * .52, Color("191712"), true, -1, true)
	canvas.draw_texture_rect(ShopIcon, Rect2(at - Vector2.ONE * extent * .5, Vector2.ONE * extent), false)

func _draw():
	if game!=null and not cave_swarm and game.compact_world!=null:
		if compact==null:compact=preload("res://scripts/compact_canvas.gd").new()
		compact.begin(self)
		paint(compact)
		compact.finish()
	else:
		icon_batch.begin(self)
		paint(self)
		icon_batch.finish()

func paint(canvas):
	# Keep textures referenced by already-recorded commands until this canvas
	# is redrawn, including an asset invalidation in the middle of a draw.
	retired_icon_resources.clear()
	if game==null or game.run==null or game.screen not in ["game","pause","rewards","result"]:frame.visible=false;surface.visible=false;return
	if game.radar_mode and game.screen=="game":
		frame.visible=true
		var backdrop=Rect2(Vector2.ZERO,get_viewport_rect().size)
		if frame.rect!=backdrop:frame.rect=backdrop;frame.queue_redraw()
		large_map(canvas);return
	var rect=map_bounds()
	frame.visible=true
	if frame.rect!=rect:frame.rect=rect;frame.queue_redraw()
	draw_terrain(canvas,mini,rect.grow(-6));markers(canvas,mini,rect.grow(-6),false)
	if has_meta(&"convoy_workshop"):
		canvas.draw_rect(rect.grow(-2),Color("cda979"),false,2)
	else: Print.paint(canvas,"map",rect)
