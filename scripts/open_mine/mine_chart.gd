extends Control

const Land = preload("res://scripts/open_mine/mine_terrain.gd")
const UI = preload("res://scripts/game_ui.gd")
const Guide = preload("res://scripts/field_guide.gd")
const Radar = preload("res://scripts/tactical_radar.gd")
const KEY := {
	"camp":["营地",Color("#abd8bb")], "station":["矿站",Color("#e7b674")],
	"shaft":["吊井",Color("#edcf9c")], "cargo":["货箱",Color("#d3a074")],
	"tools":["钻具架",Color("#b2cdd2")], "vault":["宝库",Color("#e4ca81")],
	"crystal":["晶簇",Color("#82dacf")], "nest":["虫巢",Color("#eb9683")],
	"molt":["遗蜕",Color("#92d5bf")], "drill":["钻机",Color("#b6b9a2")],
	"den":["霸主巢穴",Color("#e78e85")], "pack":["遗落矿包",Color("#e5b979")],
	"room":["矿室",Color("#9aaca4")],"beacon":["照明信标",Color("#7ce0ca")],
	"breakwall":["古裂岩门",Color("#d7a676")],"guard_room":["守井房",Color("#ec9381")],
	"blast_core":["爆破芯",Color("#eeb883")],"blast_gate":["铁闸",Color("#e08d68")],
	"pillar":["共振卵柱",Color("#c8a5ee")],"collapse":["塌方晶窖",Color("#e5a087")],
	"supply":["补给箱",Color("#d3a074")], "seam":["特殊矿脉",Color("#b9da86")],
}
signal waypoint_changed

class MapIcon extends Control:
	var kind: String
	var ink: Color

	func _draw():
		paint(self,size*.5,8.0,kind,ink)

	static func paint(c, at: Vector2, r: float, key: String, color: Color):
		c.draw_set_transform(at,0.0,Vector2.ONE*r)
		var w := 1.6/r
		match key:
			"camp":
				c.draw_colored_polygon(PackedVector2Array([Vector2(-1, .8),Vector2(0,-1),Vector2(1,.8),Vector2(.28,.8),Vector2(0,.12),Vector2(-.28,.8)]),color)
			"station":
				c.draw_rect(Rect2(-.93,-.65,1.86,.96),color)
				for x in [-.59,.59]: c.draw_circle(Vector2(x,.65),.25,color,true,-1,true)
			"shaft":
				for x in [-.68,.68]: c.draw_line(Vector2(x,-1),Vector2(x,1),color,w,true)
				for y in [-.7,0,.7]: c.draw_line(Vector2(-.68,y),Vector2(.68,y),color,w,true)
			"cargo","pack","supply","blast_gate":
				c.draw_rect(Rect2(-.89,-.78,1.78,1.56),color,false,w,true)
				c.draw_line(Vector2(-.75,-.62),Vector2(.75,.62),color,w,true)
			"tools","drill":
				c.draw_line(Vector2(-.85,.85),Vector2(.55,-.55),color,w*1.7,true)
				c.draw_polyline(PackedVector2Array([Vector2(-.05,-.75),Vector2(.45,-.87),Vector2(.94,-.35)]),color,w,true)
			"vault":
				c.draw_arc(Vector2(0,-.3),.53,PI,TAU,12,color,w,true)
				c.draw_rect(Rect2(-.8,-.26,1.6,1.11),color)
			"crystal","molt","pillar","blast_core","collapse","seam":
				c.draw_colored_polygon(PackedVector2Array([Vector2(0,-1.14),Vector2(.69,-.08),Vector2(0,1),Vector2(-.69,-.08)]),color)
			"nest","den","guard_room":
				for p in [Vector2(0,-.55),Vector2(-.55,.49),Vector2(.55,.49)]: c.draw_circle(p,.45,color,true,-1,true)
			"beacon":
				c.draw_circle(Vector2(0,-.42),.44,color,true,-1,true)
				c.draw_line(Vector2(-.69,.78),Vector2(.69,.78),color,w,true)
				c.draw_line(Vector2(0,-.05),Vector2(0,.78),color,w,true)
			"breakwall":
				c.draw_polyline(PackedVector2Array([Vector2(-.46,-.95),Vector2(.31,-.32),Vector2(-.14,.1),Vector2(.56,.90)]),color,w,true)
			"room":
				c.draw_circle(Vector2.ZERO,.53,color,false,w,true)
		c.draw_set_transform(Vector2.ZERO)
var game
var overview := false
var magnification := 1.0
var center := Vector2.ZERO
var dragging := false
var drag_distance := 0.0
var world_rect := Rect2()
var paper := Rect2()

func setup(owner_game, expanded: bool):
	game = owner_game
	overview = expanded
	mouse_filter = Control.MOUSE_FILTER_STOP if overview else Control.MOUSE_FILTER_IGNORE
	center = game.run.pos
	if overview and game.run.exploration == null: magnification = 3.4
	_projection()

func _charted(site: Dictionary) -> bool:
	return game.run.charted_sites.has(site.id)

func _projection():
	var r = game.run
	var inset := 9.0 if overview else 16.0
	paper = Rect2(Vector2.ONE*inset,size-Vector2.ONE*inset*2.0)
	if overview:
		var extent: Vector2 = r.cave.bounds.size / magnification
		var factor := minf(paper.size.x/extent.x,paper.size.y/extent.y)
		center = center.clamp(r.cave.bounds.position+extent*.5,r.cave.bounds.end-extent*.5)
		world_rect = Rect2(center-extent*.5,extent)
		var fitted := extent*factor
		paper = Rect2((size-fitted)*.5,fitted)
	else:
		var extent := Vector2(1820,1820*paper.size.y/paper.size.x)
		world_rect = Rect2(r.pos-extent*.5,extent)

func project(at: Vector2) -> Vector2:
	return paper.position+(at-world_rect.position)/world_rect.size*paper.size

func unproject(at: Vector2) -> Vector2:
	return world_rect.position+(at-paper.position)/paper.size*world_rect.size

func mark(where: Vector2):
	if not paper.has_point(where): return
	game.pin = unproject(where).clamp(game.run.cave.bounds.position,game.run.cave.bounds.end)
	game.pin_site = ""
	game.pin_echo = {}
	var nearest := 16.0**2
	for site in game.run.cave.sites:
		if not world_rect.has_point(site.pos) or not _charted(site): continue
		var delta := where.distance_squared_to(project(site.pos))
		if delta < nearest:
			nearest = delta
			game.pin = site.pos
			game.pin_site = site.id
	if game.pin_site.is_empty() and game.run.exploration != null:
		for point: Dictionary in game.run.exploration.map_echoes():
			if not world_rect.has_point(point.pos): continue
			var distance := where.distance_squared_to(project(point.pos))
			if distance < nearest:
				nearest = distance
				game.pin = point.pos
				game.pin_echo = point
	waypoint_changed.emit()
	queue_redraw()

func clear_mark():
	game.pin = Vector2.INF
	game.pin_site = ""
	game.pin_echo = {}
	waypoint_changed.emit()
	queue_redraw()

func _gui_input(event: InputEvent):
	if not overview: return
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var under := unproject(event.position)
			magnification = clampf(magnification * (1.6 if event.button_index == MOUSE_BUTTON_WHEEL_UP else .625),1,12)
			_projection()
			center = (center + under-unproject(event.position)).clamp(game.run.cave.bounds.position,game.run.cave.bounds.end)
			if magnification == 1.0: center = game.run.cave.bounds.get_center()
			queue_redraw()
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			if dragging: drag_distance = 0
			elif drag_distance < 6: mark(event.position)
		accept_event()
	elif event is InputEventMouseMotion and dragging:
		drag_distance += event.relative.length()
		if magnification > 1:
			center = (center-event.relative*world_rect.size/paper.size).clamp(game.run.cave.bounds.position,game.run.cave.bounds.end)
			queue_redraw()

func _draw():
	if game == null or game.run == null: return
	_projection()
	var r = game.run
	if overview:
		draw_rect(Rect2(Vector2.ZERO,size),Guide.INK)
		draw_rect(Rect2(Vector2.ZERO,size),Guide.FAINT,false,1)
	else:
		Guide.Print.paint(self,"map",Rect2(Vector2.ZERO,size))
	draw_rect(paper,Radar.MAP_FOG)
	var tile_size := paper.size/world_rect.size * Land.SURVEY
	for index: Vector2i in r.survey:
		var at := Vector2(index)*Land.SURVEY
		if not world_rect.grow(Land.SURVEY).has_point(at): continue
		var tile := Rect2(project(at),tile_size+Vector2.ONE*.4).intersection(paper)
		if not tile.has_area(): continue
		var material: int = r.survey[index]
		draw_rect(tile, [Color("#525651"), Color("#2b2d2d"), Color("#976e48")][material])
	var trail_radius := clampf(tile_size.x * 0.08, 1.0, 2.0)
	for index: Vector2i in r.trail:
		var at := (Vector2(index)+Vector2(.5,.5))*Land.SURVEY*.5
		if world_rect.has_point(at): draw_circle(project(at),trail_radius,Guide.MUTED,true,-1,true)
	if sonar_wave_active(): _draw_sonar_wave()
	var jobs = r.jobs
	for line: PackedVector2Array in jobs.cable_paths():
		for i in range(1,line.size()):
			if world_rect.has_point(line[i-1]) and world_rect.has_point(line[i]):
				draw_line(project(line[i-1]),project(line[i]),Color("#d49f68"),1.8 if overview else 1.2,true)
	var label_bounds: Array[Rect2] = []
	if r.exploration != null: _draw_exploration_markers(r)
	for site in r.cave.sites:
		var at: Vector2 = site.pos
		if not world_rect.has_point(at) or not _charted(site): continue
		var here := project(at)
		var spent: bool = r.is_looted(site)
		var rad := 7.0 if overview else 4.8
		var symbol_color: Color = Color("#82938a") if spent else KEY[site.kind][1]
		if site.kind == "beacon" and not r.chapter.beacon_lit(site.id): symbol_color = Color("#a89476")
		draw_circle(here,rad+2.0,Color(Guide.INK,0.88),true,-1,true)
		MapIcon.paint(self,here,rad,site.kind,symbol_color)
		if spent:
			var tick := here + Vector2(rad*.5,rad*.75)
			draw_polyline(PackedVector2Array([tick,tick+Vector2(2,2),tick+Vector2(6,-3)]),Color("#d0decf"),1.7,true)
		if overview and (magnification >= 3.0 or site.kind in ["station","camp","shaft","beacon"]):
			var label := str(tr(site.title))
			var width := UI.font().get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
			var pos := here + Vector2(14,-24 if site.kind == "camp" else 5)
			pos = pos.clamp(paper.position+Vector2(4,2),paper.end-Vector2(width+4,22))
			var rect := Rect2(pos-Vector2(3,0),Vector2(width+6,20))
			if not label_bounds.any(func(other): return other.intersects(rect)):
				label_bounds.append(rect)
				draw_rect(rect,Color(Guide.INK,0.88))
				draw_string(UI.font(),pos+Vector2.DOWN*16,label,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Guide.PAPER)
	for key: String in jobs.current_targets():
		var dest: Vector2 = jobs.point(key)
		var here := project(dest).clamp(paper.position+Vector2.ONE*8,paper.end-Vector2.ONE*8)
		var radius := 10.0 if overview else 6.0
		draw_arc(here,radius,0,TAU,28,Color("#90e0ca"),2,true)
		if not world_rect.has_point(dest):
			var toward := here.direction_to(project(dest))
			draw_line(here-toward*5,here+toward*5,Color("#90e0ca"),2,true)
	for face: Vector2 in jobs.faces:
		if world_rect.has_point(face):
			MapIcon.paint(self,project(face),5 if overview else 3.5,"crystal",Color("#f2bf78"))
	if jobs.active.get("stage","") == "wire" and not jobs.can_follow():
		var end: Vector2 = jobs.active.line[-1]
		if world_rect.has_point(end): draw_circle(project(end),4,Color("#edbf78"),true,-1,true)
	if game.pin.is_finite():
		var dot := project(game.pin).clamp(paper.position+Vector2.ONE*8,paper.end-Vector2.ONE*8)
		draw_arc(dot,10 if overview else 7,0,TAU,20,Radar.TARGET,2,true)
	var head := project(r.pos)
	if paper.has_point(head):
		var dir: Vector2 = r.facing.normalized() * (1.0 if overview else 0.65)
		var side := dir.orthogonal()
		var arrow := PackedVector2Array([head+dir*12,head-dir*8+side*8,head-dir*4,head-dir*8-side*8])
		draw_circle(head,15*dir.length(),Guide.INK,true,-1,true)
		draw_colored_polygon(arrow,Radar.PLAYER)
		arrow.append(arrow[0])
		draw_polyline(arrow,Guide.PAPER,1.2,true)

func sonar_wave_active() -> bool:
	if overview or game.p1 == null: return false
	var chapter = game.p1.chapter
	if chapter.pulse.is_empty(): return false
	var age: float = game.run.elapsed - chapter.pulse.born
	return age >= 0.0 and age < chapter.P1_WAVE

func _draw_sonar_wave():
	var chapter = game.p1.chapter
	var pulse: Dictionary = chapter.pulse
	var progress: float = (game.run.elapsed - pulse.born) / chapter.P1_WAVE
	var span: Vector2 = paper.size / world_rect.size * (pulse.radius * progress)
	var at := project(pulse.origin)
	var previous := at + Vector2(span.x,0)
	var ink := Color("#9be7ce",.82 * (1.0 - progress))
	var bounds := paper.grow(-1.0)
	for i in range(1, 41):
		var next := at + Vector2.from_angle(TAU * i / 40.0) * span
		if bounds.has_point(previous) and bounds.has_point(next): draw_line(previous,next,ink,1.6,true)
		previous = next

func _draw_exploration_markers(r):
	var explore = r.exploration
	if overview:
		for point: Dictionary in explore.map_echoes():
			var at := project(point.pos)
			if not paper.grow(-10.0).has_point(at): continue
			var ink: Color = explore.signal_color(point,2)
			for segment in 8:
				draw_arc(at,8.5,TAU*segment/8.0,TAU*(segment+.52)/8.0,4,Color(ink,.8),1.7,true)
	if not explore.pack.is_empty() and world_rect.has_point(explore.pack.pos):
		MapIcon.paint(self,project(explore.pack.pos),7.0 if overview else 4.8,"pack",KEY.pack[1])
