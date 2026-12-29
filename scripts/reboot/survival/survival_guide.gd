extends Control
## C / M 共用暂停层，打开前的选牌、整备或战斗状态原样保留。
const UI = preload("res://scripts/game_ui.gd")
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const Parts = preload("res://scripts/reboot/reboot_parts.gd")
const Art = preload("res://scripts/reboot/reboot_combat_hud.gd")
const Chart = preload("res://scripts/reboot/survival/survival_chart.gd")
const Paint = preload("res://scripts/reboot/hunt/hunt_paint.gd")
const Forms = preload("res://scripts/reboot/survival/molt_book.gd")
const MoltArt = preload("res://scripts/reboot/survival/molt_art.gd")
const PAGE := Vector2(1440,900)
const GOLD := Color("#eac485")
const PAPER := Color("#f3ece1")
const SOFT := Color("#bdb8ad")
const MINT := Color("#8ce0bc")
const TEXTURE := preload("res://assets/reboot/ui/torn_strips.png")
const CLOSE := Rect2(1145,45,218,62)
const TOGGLE := Rect2(920,45,213,62)
const AUTO := Rect2(1108,783,250,59)
var host
var r
var links
var page := "links"
var was_paused := false
var matrix := Transform2D.IDENTITY
var cursor := Vector2.ZERO
var selected := -1
var chart: Control
var face: Font
var painter:=Paint.new()
var preview_time:=0.0
var sets: Array[String] = []

class PaperMap extends Control:
	var state
	func _draw():
		if state != null:
			draw_rect(Rect2(Vector2.ZERO,size),Color("#181914",0.86))
			Chart.paint(self,state,true)

func setup(game, which: String):
	name = "SurvivalGuide"
	host = game
	r = game.run
	links = r.survival.links
	links.refresh(r)
	was_paused = r.paused
	r.paused = true
	face = UI.font()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chart = PaperMap.new()
	chart.state = r
	chart.size = Vector2(875,638)
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(chart)
	if not r.survival.hunt_mode:
		for group in 6:
			var names := PackedStringArray()
			for wid in Catalog.WEAPONS:
				if Catalog.WEAPONS[wid].family == links.FAMILIES[group]:
					names.append(Catalog.WEAPONS[wid].name)
			sets.append("、".join(names))
	switch_page(which)
	resized.connect(_fit)
	_fit()

func _fit():
	var ratio := minf(size.x/PAGE.x,size.y/PAGE.y)
	if ratio <= 0: return
	matrix = Transform2D(0,Vector2.ONE*ratio,0,(size-PAGE*ratio)*0.5)
	chart.position = matrix * Vector2(80,161)
	chart.scale = Vector2.ONE*ratio
	queue_redraw()

func switch_page(which: String):
	page = which
	chart.visible = page == "map"
	selected = links.recommended()
	queue_redraw()

func close():
	r.paused = was_paused
	host.survival_guide = null
	hide()
	get_parent().remove_child(self)
	queue_free()

func _choose(i: int):
	selected = i
	links.prioritize(i)
	queue_redraw()

func _input(event: InputEvent):
	if not visible or not event is InputEventKey or not event.pressed: return
	get_viewport().set_input_as_handled()
	if event.echo: return
	var code: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
	if code in [KEY_ESCAPE,KEY_E,KEY_ENTER,KEY_KP_ENTER] or (code==KEY_C and page=="links") or (code==KEY_M and page=="map"):
		close()
	elif code in [KEY_M,KEY_C]:
		switch_page("map" if code==KEY_M else "links")
	elif page=="links":
		if code>=KEY_1 and code<=KEY_1+mini(9,links.NAMES.size())-1: _choose(code-KEY_1)
		elif code==KEY_0 and r.survival.hunt_mode: _choose(9)
		elif code in [KEY_UP,KEY_DOWN,KEY_T]:
			selected = posmod(selected+(-1 if code==KEY_UP else 1),links.NAMES.size())
			queue_redraw()
		elif code==KEY_0 or (code==KEY_A and r.survival.hunt_mode):
			links.prioritize(-1)
			selected = links.recommended()
			queue_redraw()

func _gui_input(event: InputEvent):
	if not event is InputEventMouse: return
	cursor = matrix.affine_inverse()*event.position
	if page=="links":
		for i in links.NAMES.size():
			if _row(i).has_point(cursor): selected=i
	queue_redraw()
	accept_event()
	if not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT: return
	if CLOSE.has_point(cursor): close()
	elif TOGGLE.has_point(cursor): switch_page("map" if page=="links" else "links")
	elif page=="links":
		if AUTO.has_point(cursor):
			links.prioritize(-1)
			selected = links.recommended()
		elif _row(selected).has_point(cursor): _choose(selected)

func _row(i: int) -> Rect2:
	if r.survival.hunt_mode: return Rect2(78,196+i*55,861,54)
	return Rect2(78,203+i*80,1284,76)

func _text(txt: String, x: float, y: float, width: float, px := 18, col := PAPER, align := HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(face,Vector2(x,y+px*0.36),txt,align,width,px,col)

func _wash(rect: Rect2, col: Color, opacity: float):
	draw_texture_rect_region(TEXTURE,rect,Art.SRC_BRUSH_WASH,Color(col,opacity))

func _icon(id: String, center: Vector2, span: float, tint := Color.WHITE):
	# 部件按自己的骨点设置并重置画布变换。图标坐标先换到窗口，再恢复图谱坐标。
	draw_set_transform_matrix(Transform2D.IDENTITY)
	Parts.fit(self,id,matrix*center,span*matrix.x.length(),r.elapsed,0.0,tint)
	draw_set_transform_matrix(matrix)

func _button(box: Rect2, txt: String):
	var focus := box.has_point(cursor)
	_wash(box,Color.WHITE if focus else GOLD,0.76 if focus else 0.43)
	_text(txt,box.position.x,box.get_center().y,box.size.x,19,PAPER if focus else GOLD,HORIZONTAL_ALIGNMENT_CENTER)

func _draw():
	if r==null: return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#090b0a",0.975))
	draw_set_transform_matrix(matrix)
	_text(("蜕变图谱" if r.survival.hunt_mode else "组合突破") if page=="links" else "探索地图",84,74,320,40)
	_text("已暂停",300,81,175,18,SOFT)
	_button(TOGGLE,"M   探索地图" if page=="links" else "C   组合突破")
	_button(CLOSE,"返回   Esc")
	if page=="links": _draw_links()
	else: _draw_map()
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_links():
	if r.survival.hunt_mode:
		_draw_molts()
		return
	var rule := "每系只取身上等级最高的一件。"
	_text("同时装上两系武器，合计达到 4 / 7 / 10 级时自动突破。"+rule,86,135,1090,19,SOFT)
	_text("生效中  %d / %d" % [links.active_count(),links.SLOTS],1142,135,213,20,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	_text("组合技",130,181,192,16,SOFT)
	_text("在用武器",339,181,230,16,SOFT)
	_text("下一阶",808,181,162,16,SOFT)
	_text("战斗效果",1028,181,292,16,SOFT)
	for i in 6:
		var box := _row(i)
		var y := box.get_center().y
		var ink: Color = links.COLORS[i]
		var rank: int = links.ranks[i]
		var picked: bool = i in links.preferred
		if selected==i or picked:
			_wash(box.grow(4),ink,0.46 if picked else 0.3)
		draw_line(Vector2(100,box.end.y),Vector2(1340,box.end.y),Color("#eee3cb",0.13),1.0)
		_text(str(i+1),98,y,28,17,ink if picked else SOFT)
		_text(links.NAMES[i],130,y-10,191,23,ink)
		var status := "未突破"
		if rank: status = ("生效" if i in links.equipped else "候补")+"  ·  %d 阶" % rank
		_text(("优先  ·  " if picked else "")+status,131,y+18,196,15,MINT if i in links.equipped else (GOLD if picked else SOFT))
		for j in 2:
			var g := (i+j)%6
			var x := 338.0+229*j
			var has: bool = links.levels[g] > 0
			var tint := Color.WHITE if has else Color(0.65,0.64,0.59,0.61)
			var icon: String = links.icons[g] if has else Catalog.FAMILIES[links.FAMILIES[g]].starter
			_icon(icon,Vector2(x+19,y),45.0,tint)
			_text(links.GROUPS[g] + ("  Lv.%d"%links.levels[g] if has else "   —"),x+52,y-10,156,18,PAPER if has else SOFT)
			_text(links.gear[g] if has else "尚未装配",x+52,y+15,165,15,MINT if has else SOFT)
		_text("＋",537,y,28,18,SOFT)
		_text(links.progress(i),808,y,200,18,MINT if rank else GOLD)
		_text(links.ACTIONS[i],1028,y,319,18,PAPER)
	var j := (selected+1)%6
	_text(links.GROUPS[selected]+"   "+sets[selected],97,718,1150,17,links.COLORS[selected])
	_text(links.GROUPS[j]+"   "+sets[j],97,749,1150,17,links.COLORS[selected])
	_text("点击或按 1 – 6 优先培养并启用最近选的两组。空位由高阶组合补上，卸下或断开会暂停。",97,804,982,17,SOFT)
	_text("铜甲虫从第 4 分钟出现。组合技一击碎甲，右键破三层，普通攻击破一层。",97,869,982,16,SOFT)
	_text("已击败 %d 名首领    ·    组合技伤害 +%d%%    ·    武器伤害 +%d%%" % [r.survival.slain, r.survival.slain*12,roundi((links.power-1.0)*100.0)],97,845,920,17,MINT)
	_button(AUTO,"0   自动推荐" if links.track>=0 else "自动推荐中")

func _process(dt: float):
	if not visible or page!="links" or r==null or not r.survival.hunt_mode: return
	preview_time+=dt
	queue_redraw()

func _draw_molts():
	_text("同套两件合计 4 级共生，三件 7 级蜕变。合计 10 级并击败过任一首领后完全变态。",86,132,1080,20,SOFT)
	_text("生效中  %d / %d" % [links.active_count(),links.SLOTS],1142,132,213,20,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	_molt_rows()
	_molt_footer()

func _molt_rows():
	_text("完全形态",128,179,189,17,SOFT)
	_text("猎器与等级",309,179,280,17,SOFT)
	_text("下一步",796,179,150,17,SOFT)
	for i in Forms.TRIOS.size():
		var box:=_row(i)
		var y:=box.get_center().y
		var ink: Color=Forms.COLORS[i]
		var picked: bool=i in links.preferred
		var active: bool=i in links.equipped
		if selected==i or picked:
			_wash(box.grow(4),ink,0.48 if selected==i else 0.29)
		if selected==i: draw_rect(Rect2(81,box.position.y+4,3,box.size.y-8),ink)
		draw_line(Vector2(91,box.end.y),Vector2(921,box.end.y),Color("#eee3cb",0.13),1.0)
		_text(str((i+1)%10),98,y,28,17,ink if picked else SOFT)
		_text(Forms.NAMES[i],128,y-10,162,21,ink)
		var label: String=Forms.FORMS[links.ranks[i]] if active else ("候补" if links.ranks[i] else "尚未共生")
		if picked: label=("优先 %d  ·  "%(links.preferred.find(i)+1))+label
		elif active: label="生效  ·  "+label
		_text(label,129,y+14,169,15,MINT if active else (GOLD if picked else SOFT))
		for j in 3:
			var n: int=Forms.TRIOS[i][j]
			var x:=302.0+164*j
			var lv: int=links.levels[n]
			var has:=lv>0
			var art: Texture2D=Paint.crops[Forms.Book.symbol(n)]
			var span:=art.get_size()*(43.0/maxf(art.get_width(),art.get_height()))
			draw_texture_rect(art,Rect2(Vector2(x+18,y)-span*0.5,span),false,Color.WHITE if has else Color(0.78,0.77,0.74,0.74))
			_text(Forms.Book.name_of(n),x+46,y-10,119,17,PAPER if has else SOFT)
			_text("%d 级"%lv if has else _where(n),x+46,y+13,119,15,MINT if has else SOFT)
		_text(links.progress(i),795,y,153,17,MINT if active else GOLD)
	_molt_page(selected)

func _molt_footer():
	_text("点击或按 1 – 9、0 优先培养一套，最近选的两套优先生效。断节后接回可恢复。",91,775,1000,17,SOFT)
	_text("每件猎器起始 1 级，专属和异化每层加 1 级。共生攻击可一击碎甲。",91,805,984,17,SOFT)
	_text("双生甲    两套完全变态各击碎一次铜甲，挡下一击并一起反扑。冷却 6 秒。",91,836,1010,17,GOLD)
	_text("已击败 %d 名首领    ·    共生攻击伤害 +%d%%    ·    武器伤害 +%d%%"%[r.survival.slain,r.survival.slain*12,roundi((links.power-1.0)*100)],91,868,1010,16,MINT)
	_button(AUTO,"A  自动推荐" if links.track>=0 else "自动推荐中")

func _where(n: int) -> String:
	if n in r.kit.adrift: return "接回断节"
	if n in r.kit.broken: return "修复"
	if r.kit.in_bag(n): return "背包装上"
	return Forms.Book.bug(n).bug

func _molt_page(i: int):
	var col: Color=Forms.COLORS[i]
	var cx:=1161.0
	draw_rect(Rect2(956,176,407,569),Color("#191a16",0.88))
	draw_rect(Rect2(956,176,407,569),Color(col,0.28),false,1.0)
	var center:=Vector2(cx,328)
	painter.use(self,r,matrix)
	painter.time=preview_time
	painter.glow(center,144,col,0.23)
	_molt_portrait(i,center)
	painter.finish()
	draw_set_transform_matrix(matrix)
	_text("完全形态  ·  "+Forms.NAMES[i],962,211,398,22,col,HORIZONTAL_ALIGNMENT_CENTER)
	_molt_hints(i,col)

func _molt_portrait(i: int,center: Vector2):
	MoltArt.form(painter,i,7,3,center,-0.19+0.06*sin(preview_time*2.1),163,0.45+0.36*sin(preview_time*2.7))

func _molt_hints(i:int,col:Color):
	var next: int=links.missing(i)
	var hint: String="合计 %d 级   ·   %s"%[links.totals[i],links.progress(i)]
	if next:
		hint="追猎"+_where(next)+"  →  "+Forms.Book.name_of(next)
		if next in r.kit.durability: hint=_where(next)+"  ·  "+Forms.Book.name_of(next)
	_text(hint,960,449,398,18,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	draw_line(Vector2(975,472),Vector2(1344,472),Color(col,0.3),1.0)
	for j in 3:
		var trio: Array=Forms.TRIOS[i]
		var a: int=trio[0 if j<2 else 1]
		var b: int=trio[1 if j==0 else 2]
		var pair: String=Forms.PAIRS[i][j]
		var active: bool=links.levels[a]>0 and links.levels[b]>0
		_text(Forms.Book.name_of(a)+" ＋ "+Forms.Book.name_of(b),975,495+j*32,205,16,PAPER if active else SOFT)
		_text(pair.get_slice(" · ",0),1179,495+j*32,159,17,MINT if active else col,HORIZONTAL_ALIGNMENT_RIGHT)
	_text("蜕变",978,602,92,17,col)
	_text(Forms.ACTIONS[i],978,629,375,16,PAPER)
	_text("完全变态    ·    右键暴走，间隔 6 秒",978,671,375,17,col)
	_text(Forms.FINISH[i],978,699,375,16,PAPER)

func _draw_map():
	var s = r.survival
	_text("走过、挖开和声呐探明的矿道会保留到本局结束。",86,126,840,18,SOFT)
	_text("生存  "+s.clock(s.tide.age(r.elapsed))+"  /  30:00",1004,199,369,23,GOLD)
	_text("首领会前来追击，无需赶路。",1004,246,366,18,PAPER)
	_text("击败首领可获得补给并强化组合技。",1004,279,375,17,SOFT)
	var keys := ["head","coffer","gate","shop","crystal_5"]
	var labels := ["当前位置","战利品箱","隐藏密室","商人 · 铃","警报晶腔"]
	for i in keys.size():
		var y := 373+i*66
		_icon(keys[i],Vector2(1026,y),46.0)
		_text(labels[i],1072,y,275,19,PAPER)
	_text("R  发出声呐，探查附近暗脉。",1004,732,379,17,GOLD)
	_text("浅灰  通道      深褐  岩层      金色  近期足迹",85,837,868,17,SOFT)
