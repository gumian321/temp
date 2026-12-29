extends RefCounted
## 大图与雷达只使用本局勘探记录，缩略图随探索范围扩展。声呐期间显示已知的暗室线索。
const Parts = preload("res://scripts/reboot/reboot_parts.gd")
const PillarArt = preload("res://scripts/four_pillars/pillar_art.gd")
const Cels = preload("res://scripts/reboot/reboot_frames.gd")

static func paint(c: Control, r, large: bool):
	var s = r.survival
	var m = s.map
	var bounds: Rect2 = m.extent.grow(80.0)
	var unit := minf((c.size.x - (46 if large else 23))/bounds.size.x, (c.size.y - (46 if large else 23))/bounds.size.y)
	var tx := Transform2D(0.0,Vector2.ONE*unit,0.0,c.size*0.5-bounds.get_center()*unit)
	var t: float = r.elapsed
	var z := 1.8 if large else 1.0
	var pos: Vector2 = tx * r.centipede.head
	var dir: Vector2 = r.centipede.facing.normalized()
	var chart: ImageTexture = m.surface(r.cave)
	c.draw_texture_rect(chart,tx*m.floor_bounds,false,Color.WHITE if large else Color(1,1,1,0.85))
	if not m.revealed.is_empty():
		var path: PackedVector2Array = tx * m.revealed
		c.draw_multiline(path,Color("#ddd5bb",0.14),3.1*z,true)
		c.draw_multiline(path,Color("#ded5be",0.52),1.1*z,true)
	if m.visited.size() >= 2:
		c.draw_polyline(tx * m.visited,Color("#f3c575",0.72),1.5*z,true)
	for v in r.cave.vaults:
		if not v.looted and m.known(v.pos):
			Parts.fit(c,"vault" if v.opened else "gate",tx*v.pos,13.0*z,t)
	for pocket in r.cave.alarm_pockets:
		if not pocket.triggered and m.known(pocket.pos):
			Parts.fit(c,"crystal_5",tx*pocket.pos,11.0*z,t*0.8)
	if r.merchant_present and not r.merchant_traded and m.known(r.Terrain.MERCHANT_POS):
		Parts.fit(c,"shop",tx*r.Terrain.MERCHANT_POS,16.0*z,t)
	for box in r.chests:
		if not box.opened and not box.has("vault_id") and m.known(box.pos):
			Parts.fit(c,"coffer",tx*box.pos,12.0*z,t)
	if s.has_boss() and m.known(s.foe.pos):
		if s.near >= 0:
			PillarArt.portrait(c,s.near,tx*s.foe.pos,21.0*z)
		else:
			Parts.fit(c,"ironjaw",tx*s.foe.pos,24.0*z,t)
	if "kit" in r:
		if not r.chain.loose.is_empty():
			var part: Vector2 = tx * r.chain.nearest(r.centipede.head)
			c.draw_dashed_line(pos,part,Color("#95ffcd"),1.6,3.0,true)
			c.draw_texture_rect(r.ink.crops["broken"],Rect2(part-Vector2.ONE*9*z,Vector2.ONE*18*z),false)
		for n in [r.marked, r.ping if r.ping_until>r.elapsed else 0]:
			if not n: continue
			var pt: Vector2 = r.prey_position(n)
			if not m.known(pt): continue
			c.draw_texture_rect(r.ink.crops[r.ink.Book.part(n)],Rect2(tx*pt-Vector2.ONE*9*z,Vector2.ONE*18*z),false)
	if r.sonar_until > t:
		for site in r.discoveries.sites:
			if not site.opened and m.known(site.pos):
				Parts.fit(c,"crystal",tx*site.pos,7.0*z,t)
		for room in r.discoveries.hollows.rooms:
			if not room.opened and not room.retired and m.known(room.pos):
				Cels.loop(c,Cels.SPARKS,t,tx*room.pos,Vector2.ONE*19.0*z)
		if r.sonar_target.is_finite() and m.known(r.sonar_target):
			var target: Vector2 = tx*r.sonar_target
			if target.distance_to(pos)>10.0:
				c.draw_dashed_line(pos,target,Color("#ffe5ac"),1.5,4.0,true)
	Parts.fit(c,"head",pos,19.0*z,t,dir.angle())
	Parts.fit(c,"dart",pos+dir*12.0*z,11.0*z,t,dir.angle())
