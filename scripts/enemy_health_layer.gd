extends Node2D
## One unshaded screen-space batch, above combat particles and below menu/HUD.
## Never interpolate the true health fill: its end always means current HP.
const Brood=preload("res://scripts/brood_theme.gd")
const FRAME=Color("101522")
const EMPTY=Color("394353")
const EDGE=Color("d8e4ee")
const HEALTH=Color("ff657c")
const LOW=Color("ffc14c")
const SHIELD=Color("5be7ff")
var game
var bars:Array=[]
var shield_sources:Array=[]
var bar_lifts: Dictionary = {}
var layout_battle_id := 0

static func eligible(e:Dictionary)->bool:
	return e.get("kind","")!="Asteroid" and float(e.get("hp",0))>0 and float(e.get("max_hp",0))>0 and e.get("role","")!="friendly" and not e.get("cloaked",false) and float(e.get("warp",0))<=0

static func bar_size(e:Dictionary)->Vector2:
	if e.get("kind","")=="AIBossUnit":return Vector2(88,8)
	if e.get("objective",false) or float(e.get("radius",18))>=30:return Vector2(64,7)
	return Vector2(48,6)

func rebuild(use_shared_snapshot:bool=false):
	bars.clear();shield_sources.clear()
	if game==null or game.combat==null or not game.screen in ["game","pause","result","rewards"] or game.radar_mode:
		bar_lifts.clear()
		return
	var battle_id: int = game.combat.get_instance_id()
	if battle_id != layout_battle_id:
		bar_lifts.clear()
		layout_battle_id = battle_id
	var next_lifts: Dictionary = {}
	var view:Rect2=game.get_viewport_rect()
	var radar=Rect2(view.size-Vector2(210,235),Vector2(180,150)).grow(6)
	# Direct/debug rebuild() calls still observe mutations made in that same
	# process frame. Only the real draw callbacks reuse main's live snapshot.
	var prepared=preload("res://scripts/shield_presentation.gd").for_canvas(game,game.combat) if use_shared_snapshot else null
	if prepared!=null:
		for source in prepared:
			if float(source.enemy.get("stun",0))<=0:append_shield_source(source.enemy,source.gun,source.core)
	else:
		for e in game.combat.enemies:
			if float(e.get("hp",0))<=0 or float(e.get("stun",0))>0:continue
			for gun in e.get("guns",[]):
				var core:Dictionary=game.db.asset(gun.id)
				if core.get("class","")=="ShieldCore":append_shield_source(e,gun,core)
	# Small spatial occupancy table avoids quadratic layout when a swarm overlaps.
	var occupied:Dictionary={}
	for e in game.combat.enemies:
		if not eligible(e):continue
		var point:Vector2=game.world(e.position)
		if not view.grow(80).has_point(point):continue
		var hp=Vector2(float(e.hp),float(e.max_hp))
		# Boss hp/max_hp already aggregate all original parts in Combat.
		# Do not normalize by surviving parts: destroying one must not refill it.
		if not e.get("damageable",true) and e.get("kind","")!="AIBossUnit":continue
		if hp.y<=0 or hp.x<=0:continue
		var extent=Brood.extent(e)*0.5 if Brood.eligible(e) else float(e.get("radius",18))
		var size=bar_size(e)
		var anchor=(point-Vector2(size.x*0.5,extent*game.zoom+14)).round()
		var previous_lift = int(bar_lifts.get(e.uid, 0))
		var lift = 3
		# Returning to a lower slot requires extra separation so neighbors
		# crossing a cell boundary cannot move the bar up and down each frame.
		for attempt in range(3):
			var candidate = Rect2(anchor - Vector2(0, attempt * 12), size)
			if attempt < previous_lift: candidate = candidate.grow(6.0)
			if slot_free(occupied, candidate):
				lift = attempt
				break
		var rect = Rect2(anchor - Vector2(0, lift * 12), size)
		if not view.intersects(rect.grow(3)) or radar.intersects(rect.grow(3)):continue
		var cells = slot_cells(rect)
		for x in range(cells.position.x, cells.end.x):
			for y in range(cells.position.y, cells.end.y): occupied[Vector2i(x,y)] = true
		if lift > 0: next_lifts[e.uid] = lift
		var shield=0.0
		for source in shield_sources:
			if (source.role=="friendly")== (e.get("role","")=="friendly") and Vector2(e.position).distance_squared_to(source.point)<source.radius2:
				shield=source.ratio
				break # Same first eligible provider consumed by Combat.hit_enemy.
		bars.append({"rect":rect,"ratio":clampf(hp.x/hp.y,0,1),"shield":shield,"anchor":anchor,"uid":e.uid})
	bar_lifts = next_lifts

func slot_cells(rect: Rect2) -> Rect2i:
	var step = Vector2(24, 12)
	var first = Vector2i((rect.position / step).floor())
	var last = Vector2i((rect.end / step).floor())
	return Rect2i(first, last - first + Vector2i.ONE)

func slot_free(occupied: Dictionary, rect: Rect2) -> bool:
	var cells = slot_cells(rect)
	for x in range(cells.position.x, cells.end.x):
		for y in range(cells.position.y, cells.end.y):
			if occupied.has(Vector2i(x,y)): return false
	return true

func append_shield_source(enemy:Dictionary,gun:Dictionary,core:Dictionary):
	var hp=float(gun.get("shield",core.maxShieldHealth))
	if hp>0:shield_sources.append({"point":enemy.position,"radius2":pow(float(core.ShieldRange)*48,2),"ratio":clampf(hp/maxf(1,float(core.maxShieldHealth)),0,1),"role":enemy.get("role","")})

func _draw():
	paint(self)

func paint(canvas):
	rebuild(true)
	for bar in bars:
		var rect:Rect2=bar.rect
		canvas.draw_rect(rect.grow(2),FRAME)
		canvas.draw_rect(rect.grow(1),EDGE)
		canvas.draw_rect(rect,EMPTY)
		# Fractional fill stays truthful even below one pixel; no minimum fake HP.
		canvas.draw_rect(Rect2(rect.position,Vector2(rect.size.x*bar.ratio,rect.size.y)),LOW if bar.ratio<=0.25 else HEALTH)
		if bar.shield>0:
			var strip=Rect2(rect.position-Vector2(0,6),Vector2(rect.size.x,3))
			canvas.draw_rect(strip.grow(1),FRAME)
			canvas.draw_rect(strip,EMPTY)
			canvas.draw_rect(Rect2(strip.position,Vector2(strip.size.x*bar.shield,3)),SHIELD)
	# Group line primitives after every filled rectangle, avoiding rect/line
	# batch breaks for each enemy. No per-enemy node or material.
	var lines=PackedVector2Array()
	for bar in bars:
		var rect:Rect2=bar.rect
		if rect.position!=bar.anchor:
			lines.append(Vector2(rect.get_center().x,rect.end.y+2));lines.append(Vector2(rect.get_center().x,bar.anchor.y+rect.size.y+3))
		for tick in [0.25,0.5,0.75]:
			var x=roundf(rect.position.x+rect.size.x*tick)
			lines.append(Vector2(x,rect.end.y-2));lines.append(Vector2(x,rect.end.y))
	if not lines.is_empty():canvas.draw_multiline(lines,FRAME,1)
