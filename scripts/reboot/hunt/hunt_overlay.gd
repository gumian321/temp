extends Control
## 统一按 1440 × 900 的手绘版面排版，鼠标命中与文字使用同一套局部坐标。
const UI = preload("res://scripts/game_ui.gd")
const Stage = preload("res://scripts/reboot/hunt/hunt_stage.gd")
const Book = Stage.Book
const Kit = Stage.Kit
const Forms = Kit.Forms
const Folio = Stage.Folio
const H = preload("res://scripts/reboot/reboot_combat_hud.gd")
const PAGE := Vector2(1440,900)
const GOLD := Color("#f5ce88")
const PAPER := Color("#f2e9d7")
const MUTE := Color("#b9b5a6")
const DIM := Color("#877e71")
const RUST := Color("#fe9979")
const MINT := Color("#80dfbd")
const COAL := Color("#121210")
const PREVIEW := Rect2(60,157,751,490)
const PINS := [1,2,6,4,7,9,3,5,8,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30]
const PAGE_SIZE := 10
const FILTERS := ["B","N","W","A","R"]
var game
var r
var k: Kit
var camp
var clock := 0.0
var board := Transform2D.IDENTITY
var buttons := {}
var hit := ""
var tip := ""
var tip_until := 0.0
var specimen := Stage.new()
var model := Stage.new()
var preview_kit := Kit.new()
var inspect := 1
var donor := 0
var library := "B"
var page := 0
var selected := "B01"
var back_to := ""
var last_mode := ""
var down := ""
var keyboard_card := 0
var hand_appear := 0.0
var next_action := ""
var lock_click_until := -1.0
var wait_release := false
var browsing := false
var moving := 0
var drag_id := 0
var drag_from := Vector2.ZERO
var drag_pos := Vector2.ZERO
var drag_active := false
var face: Font

func setup(host):
	game = host
	r = game.run
	k = r.kit
	camp = r.camp
	name = "HuntOverlay"
	texture_filter = Stage.PART_FILTER
	material = Stage.pigment
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face = UI.font()
	inspect = k.focus if k.focus else k.starter
	tick(0.0)

func tick(dt: float):
	clock += dt
	if r==null or not is_inside_tree(): return
	if last_mode!=r.overlay:
		last_mode = r.overlay
		moving=0
		drag_id=0
		drag_active=false
		hand_appear = clock
		down = ""
		donor = 0
		buttons.clear()
		if r.overlay=="kit":
			inspect = k.broken[0] if not k.broken.is_empty() else (k.focus if k.focus else k.starter)
		game.ui.hud_layer.visible = r.overlay.is_empty()
	if wait_release and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		wait_release = false
	var scale_factor := minf(size.x/PAGE.x,size.y/PAGE.y)
	board = Transform2D(0,Vector2.ONE*scale_factor,0,(size-PAGE*scale_factor)*0.5)
	hit = hovered(drag_pos if drag_active else get_local_mouse_position())
	queue_redraw()

func hovered(pos: Vector2) -> String:
	if not board.is_finite() or board.determinant()==0: return ""
	var v := board.affine_inverse()*pos
	for key in buttons:
		if buttons[key].has_point(v): return key
	if r.overlay=="kit" and PREVIEW.has_point(v):
		var index:=model.handle_at(pos)
		if index>=0 and index<k.connected(): return "body%d"%index
	return ""

func register(id: String, box: Rect2) -> bool:
	buttons[id] = box
	return hit == id

func _text(txt: String,p: Vector2,width: float,px := 18,col := PAPER,align := HORIZONTAL_ALIGNMENT_LEFT,border := 0):
	var at := (p+Vector2(0,0.35*px)).round()
	if align==HORIZONTAL_ALIGNMENT_CENTER: at.x-=roundf(width*0.5)
	if align==HORIZONTAL_ALIGNMENT_RIGHT: at.x-=width
	if border>0: draw_string_outline(face,at,txt,align,width,px,border,Color("#0b0a09",0.95))
	draw_string(face,at,txt,align,width,px,col)

func title(txt: String,p: Vector2,w: float,px := 20,col := PAPER,stroke := 3):
	_text(txt,p,w,px,col,HORIZONTAL_ALIGNMENT_CENTER,stroke)

func paragraph(txt: String,p: Vector2,w: float,px := 17,col := PAPER,row := 25.0) -> float:
	var line := ""
	var y := p.y
	var i := 0
	while i<txt.length():
		var start := i
		i+=1
		if txt[start] in "0123456789":
			# 避免换行把小数拆开，数字和单位一起阅读。
			while i<txt.length() and txt[i] in "0123456789.": i+=1
			var unit := i+1 if i<txt.length() and txt[i]==" " else i
			if unit<txt.length() and txt[unit] in "级节口秒只格层张次米度倍束枚°%％": i=unit+1
		var ch := txt.substr(start,i-start)
		var width := face.get_string_size(line+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		if (width>w and not ch in "，。、）％°」") or ch=="\n":
			_text(line,Vector2(p.x,y),w+px*1.5,px,col)
			y += row
			line = ""
		if ch!="\n": line+=ch
	if not line.is_empty():
		_text(line,Vector2(p.x,y),w+px*1.5,px,col)
		y += row
	return y

func wash(at: Vector2,w: float,h: float,opacity := 0.81):
	var dim := Vector2(w,h)
	draw_texture_rect_region(H.TORN_STRIPS,Rect2(at-dim*0.5,dim),H.SRC_BRUSH_WASH,Color(0.37,0.33,0.28,opacity))

func icon(id: String,p: Vector2,w: float,h := 0.0,a := 0.0,col := Color.WHITE):
	var tex: AtlasTexture = Stage.crops[id]
	var height := w/tex.region.size.aspect() if h==0.0 else h
	var dim := Vector2(w,height)
	draw_set_transform_matrix(board*Transform2D(a,p))
	draw_texture_rect(tex,Rect2(-dim*0.5,dim),false,col)
	draw_set_transform_matrix(board)

func part(n: int,p: Vector2,w: float,col := Color.WHITE):
	var tex := Book.symbol(n,n==8 and k.ranks.get("A08",0)>0)
	icon(tex,p,w,0,-0.36 if n!=10 else -0.73,col)

func glow(p: Vector2,w: float,col: Color,alpha := 0.32,h := -1.0):
	icon("shine",p,w,w if h<0 else h,0,Color(col,alpha))

func plaque(box: Rect2,col := DIM,lit := false):
	var c := Color("#28251f",0.98) if lit else Color("#171716",0.96)
	draw_rect(box.grow(2.0),Color(0.03,0.03,0.025,0.70))
	draw_rect(box,c)
	draw_texture_rect(Folio.texture("panel"),box,false,Color(0.93,0.87,0.78,0.32 if lit else 0.22))
	draw_rect(box,Color(col,0.74 if lit else 0.34),false,1.1)
	if lit:
		draw_rect(Rect2(box.position,Vector2(3.5,box.size.y)),col)
		glow(box.get_center(),box.size.x,col,0.095,box.size.y)

func action(id: String,caption: String,box: Rect2,main := false,enabled := true,px := 18,mark := false):
	var over := register(id,box) if enabled else false
	var tint := Color.WHITE if over or mark else (Color(0.85,0.83,0.80,0.99) if enabled else Color(0.55,0.54,0.51,0.61))
	var skin := "alert" if main else ("rail" if mark or over else "panel")
	var line := box.grow(2 if over else 0)
	draw_texture_rect(Folio.texture(skin),line,false,tint)
	if over: glow(box.get_center(),box.size.x,GOLD,0.15,box.size.y)
	title(caption,box.get_center(),box.size.x-10,px,(GOLD if mark or over else PAPER) if enabled else DIM,3)

func keycap(msg: String,p: Vector2,w := 32.0,hot := false):
	var size_key := Vector2(w,25.0)
	draw_texture_rect(Folio.texture("label"),Rect2(p-size_key*0.5,size_key),false,Color("#ffc56b") if hot else Color("#d4cbb6"))
	title(msg,p,w-3.0,14,COAL,0)

func _backdrop():
	draw_rect(Rect2(Vector2.ZERO,size),Color("#0b0c0b",0.86))
	draw_set_transform_matrix(board)
	glow(Vector2(725,414),1370,Color("#be9253"),0.08,810)
	draw_texture_rect(Folio.texture("ammonite"),Rect2(-86,577,433,401),false,Color(0.84,0.81,0.72,0.041))
	draw_texture_rect(Folio.texture("fern"),Rect2(1190,-53,334,316),false,Color(0.84,0.81,0.72,0.065))

func heading(text: String,desc: String):
	title(text,Vector2(720,65),820,36,GOLD,5)
	title(desc,Vector2(720,111),1120,18,MUTE,3)
	for s: float in [-1,1]:
		var p := Vector2(720+219*s,65)
		var dim := Vector2(178,18)
		draw_texture_rect_region(H.BONE_INK,Rect2(p-dim*0.5,dim),H.SRC_FLOURISH,Color("#dec88a",0.61))

func _draw():
	if r==null: return
	buttons.clear()
	if r.overlay=="":
		draw_set_transform_matrix(board)
		hud()
		draw_set_transform(Vector2.ZERO)
		return
	_backdrop()
	match r.overlay:
		"intro": first_hunt()
		"cards": choice()
		"drop": swap()
		"kit": equipment()
		"camp","cardshelf": shelf()
		"result": result()
	if drag_active and r.overlay=="kit" and drag_id:
		var ghost:=board.affine_inverse()*drag_pos
		# 落点留给甲节编号。拖动图标贴在指针旁边，不能盖住目标。
		var in_preview := PREVIEW.has_point(ghost)
		if in_preview: ghost.y-=58
		elif ghost.y<84: ghost.y+=84
		ghost.x=clampf(ghost.x,85,PAGE.x-85)
		glow(ghost,96,Book.tint(drag_id),0.38)
		part(drag_id,ghost,56)
		if not in_preview:
			wash(ghost-Vector2(0,40),145,33,0.97)
			title(k.weapon_name(drag_id),ghost-Vector2(0,40),155,17,PAPER,5)
	if clock<tip_until and not drag_active:
		wash(Vector2(720,879),780,36)
		title(tip,Vector2(720,879),862,16,GOLD,4)
	draw_set_transform(Vector2.ZERO)

func _starter_hud():
	if not r.loot.is_empty(): return
	if k.starter in r.quarry and r.quarry[k.starter].state=="waiting":
		wash(Vector2(720,819),500,53)
		title("WASD 或左键移动    ·    右键凿咬",Vector2(720,819),490,19,MUTE,4)
	if r.marked: arrow(r.marked,GOLD,0.0)

func _shortcut(i: int) -> String:
	return ("Ctrl + " if i>=2*PAGE_SIZE else ("Shift + " if i>=PAGE_SIZE else ""))+str((i+1)%10)

func _page_start(n: int) -> int:
	return floori(maxi(0,PINS.find(n))/float(PAGE_SIZE))*PAGE_SIZE

func _page_buttons(start: int, group: String, pos: Vector2):
	var label := "%d / %d"%[1+floori(start/float(PAGE_SIZE)),ceili(PINS.size()/float(PAGE_SIZE))]
	action("prev_"+group,"‹",Rect2(pos,Vector2(42,35)),false,true,22)
	action("swap_"+group,label+"    下一页  ›",Rect2(pos+Vector2(48,0),Vector2(137,35)),false,true,15)

func hud():
	if r.hunting_starter():
		_starter_hud()
		return
	var now: float = r.elapsed
	var c = r.centipede
	var n := k.focus
	if r.evolution!=null:
		var evo=r.evolution
		if evo.paired():
			var remaining:=maxf(0.0,evo.guard_at-now)
			var state: String="双生甲   ·   %.1f 秒"%remaining if remaining>0 else "双生甲   ·   碎甲 %d / 2"%evo.fragments.size()
			if evo.fragments.size()==2: state="双生甲   ·   受击反扑"
			_text(state,Vector2(24,356),281,16,GOLD if evo.fragments.size()==2 else MUTE,HORIZONTAL_ALIGNMENT_LEFT,4)
		var focused:=Forms.group_of(n)
		if focused in evo.equipped and evo.ranks[focused]==3:
			var cd:=maxf(0.0,evo.surge_at[focused]-now)
			var burst: String="右键暴走" if cd<=0.0 else "暴走  %.1f 秒"%cd
			if r.arms.left(n)>0 and cd<=0: burst="暴走就绪  ·  等待武器冷却"
			wash(Vector2(720,735),440,39,0.77)
			title(Forms.NAMES[focused]+"    "+burst,Vector2(720,735),486,18,Forms.COLORS[focused],4)
	if now-r.actives.changed_at<2.0:
		var col := Book.tint(n,k.level("A08")>0)
		var hot: bool = r.arms.left(n)<=0.0
		var hint: String = "右键  "+Book.bug(n).active
		if n==8 and k.level("A08"):
			hint = "移动铺蓝蜡    ·    右键走火，两端对燃"
		wash(Vector2(719,779),550,39,0.79)
		title(hint,Vector2(720,779),635,17,col if hot else MUTE,4)
	belt()
	var side := Vector2(1190,27)
	wash(side,272,55,0.75)
	icon("coin",side-Vector2(82,0),23)
	_text("%d 铜" % k.balance,side-Vector2(63,0),87,16,GOLD,HORIZONTAL_ALIGNMENT_LEFT,4)
	_text("%d 击杀"%r.kills,side+Vector2(91,0),90,16,PAPER,HORIZONTAL_ALIGNMENT_RIGHT,4)
	if k.sandbox: title("试装局   ·   E 调卡换装",side+Vector2(0,33),255,15,MINT)
	var sweep: Dictionary = r.arms.sweep_result
	if sweep and now-sweep.at<1.25:
		var fade := 1.0-smoothstep(0.87,1.25,now-sweep.at)
		var size := 19+roundi(4*(1-smoothstep(0.0,0.17,now-sweep.at)))
		var ink := Color(Book.tint(sweep.n),fade)
		var spot := Vector2(1406,105 if k.sandbox else 91)
		_text("%s    一招击杀 %d 只"%[Book.name_of(sweep.n),sweep.count],spot,354,size,ink,HORIZONTAL_ALIGNMENT_RIGHT,5)
	if k.sandbox or k.turn>0:
		_text("Tab   调整卡牌" if k.sandbox else "Tab  已选 %d 张"%k.turn,Vector2(29,827),245,16,PAPER,HORIZONTAL_ALIGNMENT_LEFT,4)
	_chain_hud()
	if r.harvest.get("phase","")=="store" and now-r.harvest.born<1.6 and k.in_bag(r.harvest.n):
		part(r.harvest.n,Vector2(132,873),39)
	if not k.adrift.is_empty():
		_text("靠近断节接回   ·   或按 E 买回",Vector2(29,797),315,16,MINT,HORIZONTAL_ALIGNMENT_LEFT,4)
		var target: Vector2 = r.chain.nearest(c.head)
		var delta: Vector2 = target-c.head
		if delta.length()>385 and r.chain.waking_at<0:
			var root: Vector2 = board.affine_inverse()*game.world_view.world(c.head)
			var beacon := (root+delta.normalized()*225.0).clamp(Vector2(131,170),PAGE-Vector2(132,216))
			wash(beacon,164,42)
			icon("tailhook",beacon+delta.normalized()*81,38,17,delta.angle(),MINT)
			title("断节   %d 米"%ceili(delta.length()/10),beacon,140,17,MINT)
	elif not k.broken.is_empty():
		_text("损毁 %d 件  ·  E 买回"%k.broken.size(),Vector2(29,797),245,16,RUST,HORIZONTAL_ALIGNMENT_LEFT,4)
	if r.marked:
		title("T  取消追猎" if r.survival != null else "T  切回镇柱",Vector2(1304,872),240,15,MUTE,4)
	elif r.trial>Kit.MOLT:
		title("E  切换蜕变形态",Vector2(1304,873),240,15,MUTE,4)
	elif k.durability.size()<Book.info.bugs.size():
		title("G  追猎下件武器",Vector2(1304,873),240,15,MUTE,4)
	if r.marked:
		arrow(r.marked,GOLD,0.0)
	elif r.evolution!=null and not k.sandbox:
		var needed: int=r.evolution.missing(r.evolution.recommended())
		if needed in r.quarry and r.quarry[needed].state!="nest":
			arrow(needed,MINT,0.0)
	if r.ping and now<r.ping_until and r.ping!=r.marked: arrow(r.ping,MINT,59.0)

func belt():
	var c=r.centipede
	var n:=k.focus
	var now: float=r.elapsed
	var total := k.hotbar.size()+1
	var stride := minf(89.0,(1100.0 if total>21 else (960.0 if total>11 else 710.0))/total)
	var half := 0.5*(total-1)*stride
	for i in total:
		var id := 0 if i==total-1 else k.hotbar[i]
		var chosen := id==n
		var broken := id in k.broken
		var severed := id in k.adrift
		var p := Vector2(720-half+i*stride,836)
		var area := Rect2(p-Vector2(stride*0.48,38),Vector2(stride*0.96,87))
		var over := register("slot%d"%(i if id else -1),area)
		var color := RUST if broken or severed else Book.tint(id,k.level("A08")>0)
		wash(p,stride*1.32,100,0.93)
		if id==r.just_wore and now-r.equipped_at<1.15:
			glow(p,stride*1.5,color,0.60*(1.0-smoothstep(0.16,1.15,now-r.equipped_at)))
		if chosen or over:
			glow(p,stride*1.2,color,0.31)
			draw_texture_rect(Folio.texture("stroke"),Rect2(p.x-stride*0.39,856,stride*0.78,7),false,color)
		var wait: float = r.arms.left(id)
		var ready: bool = wait<=0 and not broken and r.arms.available(id)
		part(id,p-Vector2(0,6),minf(54,stride*0.74),Color.WHITE if ready else Color(0.56,0.56,0.55,0.72))
		if not ready:
			var status := "断开" if severed else ("损毁" if broken else ("%.1f"%wait if wait>0 else "散热"))
			title(status,p,minf(stride-1,69),15 if total>21 else (16 if total>15 else (17 if broken or severed else 21)),RUST if broken or severed else PAPER,5)
		if id and r.survival!=null and r.survival.arcade:
			title("Lv.%d"%r.forge.weapon_grade(id),p-Vector2(0,37),minf(68.0,stride-1.0),14 if total>18 else 16,GOLD if r.forge.grade[id]>=5 else PAPER,4)
		elif id and not broken and not severed:
			for j in 3:
				var tick := minf(17,stride*0.26)
				var origin := Vector2(p.x+(j-1.45)*tick,859)
				draw_rect(Rect2(origin,Vector2(tick-2,3)),color if j<k.durability[id] else Color("#433b38"))
		var prefix := "^" if i>=20 else ("↑" if i>=10 else "")
		keycap(prefix+str((i+1)%10) if id else "X",p+Vector2(0,42),minf(stride-2,39 if i>=10 else 29),chosen)
	var dash := Vector2(720-half-105,837)
	var coil := Vector2(720+half+105,837)

	draw_texture_rect_region(H.BONE_INK,Rect2(dash-Vector2(32,27),Vector2(64,54)),H.SRC_ICON_DASH,Color.WHITE if c.can_dash() else DIM)
	draw_texture_rect_region(H.BONE_INK,Rect2(coil-Vector2(30,28),Vector2(60,56)),H.SRC_ICON_COIL,Color.WHITE if c.can_coil() else DIM)
	title("×%d"%c.dash_charges if c.dash_charges else "%.1f"%maxf(0,c.dash_cooldown-c.dash_recharge_timer),dash-Vector2(0,34),90,15,GOLD,4)
	title("就绪" if c.can_coil() else "%d%%"%int(100*c.coil_charge/c.coil_max),coil-Vector2(0,34),91,14,GOLD if c.can_coil() else MUTE,4)
	keycap("空格",dash+Vector2(0,41),57)
	keycap("Q",coil+Vector2(0,41))

func _chain_hud():
	var cent = r.centipede
	var count := k.connected()
	var gap: int = r.chain.loose.size()
	_text("身长  %d 节"%count,Vector2(29,733),130,18,PAPER,HORIZONTAL_ALIGNMENT_LEFT,4)
	if gap:
		_text("断开  %d 节"%gap,Vector2(151,733),175,16,RUST,HORIZONTAL_ALIGNMENT_LEFT,4)
	elif r.elapsed-r.chain.rejoined_at<3:
		_text("已接回",Vector2(151,733),175,16,MINT,HORIZONTAL_ALIGNMENT_LEFT,4)
	var step := minf(23.0,318.0/maxi(1,count+gap))
	for i in count+gap:
		var loose := i>=count
		var at := Vector2(39+i*step+int(loose)*11,763)
		var body: Dictionary = r.chain.loose[i-count].part if loose else cent.segments[i]
		var col := RUST if loose else (Book.tint(body.organ) if body.organ else PAPER)
		if i and i!=count: draw_line(at-Vector2(18,0),at,Color(col,0.74),3)
		icon("shieldplate" if not loose else "broken",at,minf(22,step+2),minf(20,step+1),0,col)
		if body.organ and not loose: icon(Book.symbol(body.organ,body.organ==8 and k.ranks.get("A08",0)>0),at,19,17,-0.66)

func arrow(n: int,col: Color,dist: float):
	var target: Vector2 = r.prey_position(n)
	if not target.is_finite(): return
	var p: Vector2 = r.centipede.head
	if p.distance_to(target)<418: return
	var d := p.direction_to(target)
	var origin: Vector2 = board.affine_inverse()*game.world_view.world(p)
	var margin := Vector2(535.0,240.0)+Vector2.ONE*dist
	var span := minf(margin.x/maxf(absf(d.x),0.001),margin.y/maxf(absf(d.y),0.001))
	var at := (origin+d*span).clamp(Vector2(146,149),PAGE-Vector2(143,181))
	var w := at+d*(35.0+3.0*sin(4.1*r.elapsed))
	draw_set_transform_matrix(board*Transform2D(d.angle(),w))
	draw_texture_rect(Folio.texture("stroke"),Rect2(-16,-5,35,10),false,col)
	draw_set_transform_matrix(board)
	part(n,at,41)

func choice():
	heading("蜕 壳 择 一","%s     ·     第 %d 手     ·     选一张带入本局" % [r.reason,k.turn+1])
	_text("猎虫夺器",Vector2(69,69),245,19,MUTE)
	_text("%d 铜   ·   已选 %d 张"%[k.balance,k.turn],Vector2(1371,69),300,18,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in k.hand.size():
		var id := k.hand[i]
		var key := "choose%d"%i
		var item := Book.card(id)
		var col: Color = Book.PAINT[item.type]
		var x := 132.0+i*402
		var box := Rect2(x,199,372,435)
		var high := register(key,box)
		var move := minf(1,(clock-hand_appear)*4.4)
		box.position.y += (1.0-move)*(8+3*i)-8*int(high)
		var pos := box.position
		if high: glow(box.get_center(),504,col,0.25,538)
		plaque(box,col,high)
		draw_texture_rect(Stage.crops[id],Rect2(pos+Vector2(7,7),Vector2(358,191)),false)
		wash(pos+Vector2(60,36),115,52,0.94)
		keycap(str(i+1),pos+Vector2(40,34),43.0,high)
		var category: String = Book.TYPES[item.type]
		if item.organ: category = Book.name_of(item.organ)+"  ·  "+category
		_text(category,pos+Vector2(25,223),278,16,col)
		var step := int(k.ranks.get(id,0))+1
		if item.max>1: _text("%d / %d"%[step,item.max],pos+Vector2(343,223),78,15,MUTE,HORIZONTAL_ALIGNMENT_RIGHT)
		_text(item.name if id!="G" else ("重生 · "+Book.name_of(k.restore)),pos+Vector2(24,261),331,29,PAPER)
		paragraph(item.text,pos+Vector2(25,302),318,17,PAPER,23.5)
		var growth := Book.level_text(id,step)
		if growth!="": _text(growth,pos+Vector2(25,406),331,15,col)
		var link_text: String = r.survival.links.hunt_hint(r,id) if r.survival != null else ""
		if not link_text.is_empty():
			var hint_at := pos+Vector2(186,171)
			wash(hint_at,342,38,0.96)
			title(link_text,hint_at,336,16,MINT if "突破" in link_text else GOLD,4)
		elif k.why.has(id):
			var at := pos+Vector2(274,171)
			wash(at,155,38)
			title(k.why[id],at,150,16,GOLD,4)
		if high:
			draw_texture_rect(Folio.texture("stroke"),Rect2(pos.x+24,box.end.y-7,324,11),false,col)
	if "G" in k.hand and k.broken.size()>1:
		if k.broken.size()<=10: title("选择重生武器",Vector2(415,690),202,17,MUTE)
		var compact := k.broken.size()>5
		var dense := k.broken.size()>10
		for i in k.broken.size():
			var n := k.broken[i]
			var row := floori(i/5.0)
			var box := Rect2(531+167*(i%5),650+49*row if compact else 666,161,44 if compact else 49)
			if dense: box=Rect2(176+110*(i%10),651+50*floori(i/10.0),106,45)
			if k.broken.size()>20: box=Rect2(140+116*(i%10),634+42*floori(i/10.0),112,39)
			action("restore%d"%n,Book.name_of(n),box,false,true,15 if dense else 17,k.restore==n)
	else:
		var picked := ""
		for n in k.live:
			if n: picked+="   ·   "+Book.name_of(n)
		title("金牙"+picked if k.count()<=10 else "金牙常驻    ·    %d 件武器在用    ·    E 查看甲节"%k.count(),Vector2(720,696),1200,16 if k.count()>6 else 20,MUTE)
	var top := 770
	action("reroll","R   重抽   × %d"%k.rerolls,Rect2(133,top,225,54),false,k.rerolls>0)
	title("1   2   3  选牌     ·     C  蜕变图谱" if r.survival != null else "点击卡面或按  1   2   3  选择",Vector2(720,top+26),568,19,PAPER)
	action("shelf","查看已选  ·  Tab",Rect2(1060,top,248,54))

func first_hunt():
	var goal := "瞄准猎物，按右键凿咬。击败它就能夺取第一件武器。"
	if r.survival != null: goal = "右键凿咬，装上首件武器后开始计时。每 3 分钟迎战首领，活过 30 分钟。"
	heading("猎 虫 夺 器","挑选想要的武器，看看该猎哪只虫。" if browsing else goal)
	action("title","返回标题",Rect2(49,47,150,46))
	action("camp","营地卡池",Rect2(1234,47,157,46))
	var n := k.starter
	var data := Book.bug(n)
	var col := Book.tint(n)
	plaque(Rect2(155,161,1130,447),Color("#9e8765"))
	if browsing:
		_prey_list()
	else:
		var bug_at := Vector2(433,345)
		var gear_at := Vector2(1007,345)
		glow(bug_at,448,col,0.15,325)
		glow(gear_at,370,col,0.19,270)
		specimen.use(self,r,board)
		specimen.sample = true
		specimen.time = clock
		specimen.quarry(n,bug_at,-0.18,176,clock*3,0.19+0.17*sin(clock*2.0))
		specimen.finish()
		draw_set_transform_matrix(board)
		part(n,gear_at+Vector2(0,5*sin(clock*2.1)),159)
		title("首猎目标",Vector2(433,199),300,18,MUTE)
		title("猎获武器",Vector2(1007,199),300,18,MUTE)
		title("→",Vector2(720,345),132,57,GOLD)
		title(data.bug,Vector2(433,502),480,30,PAPER)
		title(data.gear,Vector2(1007,502),480,30,col)
		title(Book.STYLE[n],Vector2(1007,554),490,18,MUTE)
		action("prev_prey","‹",Rect2(302,533,43,42),false,true,25)
		action("browse","挑选武器 · %d 件"%PINS.size(),Rect2(352,533,162,42),false,true,17)
		action("next_prey","›",Rect2(521,533,43,42),false,true,25)
	if r.evolution!=null and not browsing:
		_routes(n)
	else:
		title("滚轮或方向键切换猎物",Vector2(720,658),620,17,MUTE)
	action("start","开始狩猎    ↵",Rect2(549,746,342,70),true,true,25)
	for i in 3:
		var rect := Rect2(398+i*216,826,212,44)
		var over := register(["solo","trial0","molt"][i],rect)
		if over: wash(rect.get_center(),217,45)
		title(["J   单件试装","P   自由试装","V   完全变态试装"][i],rect.get_center(),207,18,GOLD if over else (MINT if i==2 else MUTE))

func _routes(n: int):
	var evo=r.evolution
	if evo.opening!=n: evo.plan(n)
	var i:=Forms.group_of(n)
	var options:=Forms.partners(n)
	title("选择下一只猎物    ·    两件合计 4 级共生    ·    三件合计 7 级蜕变为「%s」"%Forms.NAMES[i],Vector2(720,635),1150,19,GOLD)
	for j in 2:
		var other: int=options[j]
		var box:=Rect2(155+572*j,661,558,70)
		var lit: bool=evo.partner==other
		var over:=register("partner%d"%other,box)
		plaque(box,Forms.COLORS[i],lit or over)
		part(other,box.position+Vector2(45,34),49)
		_text(Book.bug(other).bug+"  ·  "+Book.name_of(other),box.position+Vector2(90,21),360,17,PAPER)
		_text(Forms.duo_name(n,other),box.position+Vector2(90,48),369,18,Forms.COLORS[i])
		_text("优先追猎" if lit else "选为搭档",box.position+Vector2(445,35),100,17,MINT if lit else MUTE,HORIZONTAL_ALIGNMENT_CENTER)

func _prey_list():
	var start := _page_start(k.starter)
	action("browse","‹   返回",Rect2(190,187,131,42))
	_page_buttons(start,"preys",Vector2(1066,191))
	title("选择首猎武器  ·  共 %d 件"%PINS.size(),Vector2(720,206),416,23,GOLD)
	for j in PAGE_SIZE:
		var id: int = PINS[start+j]
		var rect := Rect2(191+(j%5)*214,247+floori(j/5.0)*163,202,153)
		var over := register("prey%d"%id,rect)
		var chosen := id==k.starter
		plaque(rect,Book.tint(id),chosen or over)
		var at := rect.get_center()
		part(id,at-Vector2(0,32),74)
		title(Book.name_of(id),at+Vector2(0,19),191,20,GOLD if chosen or over else PAPER)
		title(Book.bug(id).bug,at+Vector2(0,51),191,15,MUTE)

func _cycle_prey(direction: int):
	k.starter=PINS[posmod(PINS.find(k.starter)+direction,PINS.size())]

func _gear_layers(n: int) -> int:
	var count := 0
	for key in Book.specific(n): count+=int(k.ranks.get(key,0))
	return count

# 预览装回后的专属强化和组合规则。只在独立的预览栏位中替换，不调用 wear。
func _gear_info(n: int) -> Dictionary:
	var view := k
	if n not in k.live and n in k.durability:
		view = preview_kit
		view.live.assign(k.live)
		view.live.append(n)
		view.focus=n
		view.ranks = k.ranks
		view.spent = k.spent
	var info := Book.describe(view,n,r.arms.tempo(n,false,view))
	info.cooldown = r.arms.cooldown(n,view)
	return info

# 独牙、空鞍需要确认是否装上。普通新武器直接随新节长出。
func swap():
	var n: int = r.incoming
	var rule := "独牙" if k.level("R01") else "空鞍"
	var index := k.free_socket(n)
	heading("猎 获 新 器","挂上新武器会暂停「"+rule+"」。放入背包可以保留当前效果。")
	plaque(Rect2(262,176,916,526),GOLD)
	glow(Vector2(720,337),395,Book.tint(n),0.22,280)
	part(n,Vector2(720,331+sin(clock*2.1)*6.0),235)
	title(Book.name_of(n),Vector2(720,469),590,35,GOLD)
	title("自动  ·  "+Book.STYLE[n]+"      右键  ·  "+Book.bug(n).active,Vector2(720,520),810,19,PAPER)
	paragraph(_gear_info(n).cast,Vector2(394,571),651,19,PAPER,28)
	title("新武器首次挂上时长一节。收入背包后，按 E 可以装上。",Vector2(720,661),610,17,MUTE)
	action("store","2    收进背包",Rect2(417,744,282,63))
	action("wear","1    挂到第 %d 节"%(index+1),Rect2(731,744,282,63),true,index>=0)

func _preview_transform(bounds: Rect2) -> Transform2D:
	var width: float = Stage.PREVIEW_STEP*r.centipede.segment_count()+300
	var scale := minf(1.10,minf((bounds.size.y-34)/390,(bounds.size.x-36)/width))
	return board*Transform2D(0,Vector2.ONE*scale,0,bounds.get_center()+Vector2(-12,0)*scale)

func _cell(id: String) -> int:
	if id.begins_with("body"): return int(id.substr(4))
	return -1

func _piece_at(id: String) -> int:
	if id.begins_with("inspect"): return int(id.substr(7))
	var i := _cell(id)
	return k.slots[i] if i>=0 and i<k.connected() else 0

func _socket_hint(target: int, held: int) -> String:
	if not k.connected():
		if k.slots: return "甲节已全部断开，接回后可换位"
		if k.spare(): return "选中背包里的武器，点「挂到第 1 节」。"
		return "吃下第一件武器，长出第一节"
	if target<0 or target>=k.connected():
		if not held: return "也可以先点武器，再点目标甲节。"
		if held not in k.live: return Book.name_of(held)+"    ·    选择要挂的甲节"
		return Book.name_of(held)+"    ·    选择要换到的甲节"
	var n := k.slots[target]
	var where := "第 %d 节"%(target+1)
	if n in k.broken: return where+"    ·    "+Book.name_of(n)+"已损毁"
	if held:
		var name := Book.name_of(held)
		if n==held: return name+("    ·    放回原位" if drag_active else "    ·    点另一节换位，再点原位取消")
		if not n: return name+"    →    "+where+"（空节）"
		if held in k.live: return name+"    ·    与"+where+"的"+Book.name_of(n)+"互换"
		return name+"    →    "+where+"    ·    "+Book.name_of(n)+"放入背包"
	if not n: return where+"    ·    空节"
	return "%s    ·    %s    ·    耐久 %d / 3"%[where,Book.name_of(n),k.durability[n]]

func _show_sockets(mat: Transform2D):
	var target := _cell(hit)
	var held := drag_id if drag_active else moving
	var hint_at := Vector2(PREVIEW.get_center().x,PREVIEW.end.y-36)
	title(_socket_hint(target,held),hint_at,PREVIEW.size.x-32,18,GOLD if held or target>=0 else MUTE,3)
	# 身体和悬挂武器共用甲节编号。只给仍连在身上的甲节注册落点。
	var preview := board.affine_inverse()*mat
	var w := preview.x.length()*Stage.PREVIEW_STEP
	for i in model.points.size():
		var p: Vector2 = preview*model.points[i]
		var n := k.slots[i]
		var pick := register("body%d"%i,Rect2(p-Vector2(w*0.5,w*0.52),Vector2(w,1.04*w)))
		var active := n!=0 and n==(held if held else inspect)
		var col := Book.tint(n,k.ranks.get("A08",0)>0) if n else DIM
		var mark := MINT if pick else col
		if n in k.broken: mark=RUST
		if pick or active:
			glow(p,w*1.6,mark,0.64)
			draw_texture_rect(Folio.texture("stroke"),Rect2(p.x-0.46*w,p.y+0.52*w,0.92*w,5),false,mark)
		var small := w<45
		wash(p,minf(w*0.78,43),27 if small else 34,0.87)
		title(str(i+1),p-Vector2(0,2),28,15 if small else 17,mark if pick or active or not n else PAPER,4)
		if n:
			var step := minf(11,w*0.22)
			for j in 3:
				draw_rect(Rect2(p.x+(j-1.5)*step,p.y+(8 if small else 10),step-2,2.5),col if j<k.durability[n] else Color("#524839"))

func equipment():
	var lab := k.sandbox
	var caption := "武 器 与 甲 节" if k.broken.is_empty() else "装 备 与 买 回"
	heading("猎 器 试 装" if lab else caption,"在蜈蚣身上拖动武器，拖到空节可移动，拖到另一件武器上可互换。")
	_text("%d 铜"%k.balance,Vector2(74,68),235,24,GOLD)
	action("resume","继续狩猎   E",Rect2(1175,42,200,57),true)
	var left := PREVIEW
	plaque(left,Color("#675a46"))
	glow(left.get_center(),730,Color("#baaa84"),0.14,left.size.y-30)
	var folded := k.connected()>=16
	var mat := board*Transform2D(0,Vector2.ONE*0.68,0,left.get_center()) if folded else _preview_transform(left)
	if r.trial>Kit.MOLT and k.connected()<=3:
		mat=board*Transform2D(0,Vector2.ONE*0.94,0,Vector2(549,422))
		var evo=r.evolution
		var group:=Forms.group_of(k.starter)
		if evo.ranks[group]>0:
			var center:=Vector2(203,405)
			specimen.use(self,r,board)
			specimen.time=clock
			specimen.glow(center,132,Forms.COLORS[group],0.20)
			Stage.MoltArt.form(specimen,group,evo.masks[group],evo.ranks[group],center,-0.17+0.07*sin(clock*1.9),154,0.44+0.43*sin(clock*2.3))
			specimen.finish()
			draw_set_transform_matrix(board)
			title(evo.form_name(group),Vector2(207,549),258,22,Forms.COLORS[group])
	model.preview(self,r,mat,clock,false,drag_id if drag_active else 0,folded)
	draw_set_transform_matrix(board)
	_text("身长 %d 节   ·   %d 件在用"%[k.connected(),k.count()],left.position+Vector2(20,25),330,17,MUTE,HORIZONTAL_ALIGNMENT_LEFT,3)
	_text("金牙常驻  X",left.position+Vector2(730,25),192,15,GOLD,HORIZONTAL_ALIGNMENT_RIGHT,3)
	_show_sockets(mat)
	if lab:
		if r.trial>Kit.MOLT:
			var group:=Forms.group_of(k.starter)
			var stage: int=r.evolution.ranks[group]
			var partners:=Forms.partners(k.starter)
			var detail: String=Forms.FINISH[group]+"    ·    右键暴走" if stage==3 else Forms.ACTIONS[group]
			var names:=PackedStringArray()
			for n in k.live: names.append(Book.name_of(n))
			if stage==1: detail=Forms.pair(group,r.evolution.masks[group])
			if stage==0: detail="点击上方的形态按钮重新试装"
			for j in 4:
				var label: String="蜕变  ·  7 级" if j==2 else "完全变态  ·  10 级"
				if j<2: label="共生  ·  "+Forms.duo_name(k.starter,partners[j]).get_slice(" · ",0)
				var current: bool=(stage==j if j>=2 else (stage==1 and partners[j] in k.live))
				action("stage%d"%j,label,Rect2(76+181*j,202,176,40),false,true,16,current)
			action("molt_prev","‹   上一套",Rect2(60,663,149,48))
			action("molt_start","用这套首猎",Rect2(220,663,193,48),true)
			action("molt_next","下一套   ›",Rect2(425,663,149,48))
			action("solo","单件试装",Rect2(586,663,225,48))
			title("%s   ·   %s    %s"%[r.evolution.form_name(group),Forms.FORMS[stage]," ＋ ".join(names)],Vector2(438,738),752,18,Forms.COLORS[group])
			title("←  →  换套装    ·    "+detail,Vector2(438,771),745,16,MUTE)
		elif r.trial>Kit.SOLO:
			action("solo_prev","‹   上一件",Rect2(60,669,166,54))
			action("solo_alt","还原技能   J" if k.ranks.get("A%02d"%k.starter,0) else "只加异化   J",Rect2(237,669,199,54),true)
			action("solo_next","下一件   ›",Rect2(447,669,166,54))
			action("trial0","自由试装",Rect2(624,669,187,54))
			title("←  →  换武器并重开试装局    ·    J 切换异化    ·    点右侧图标单独试装",Vector2(439,751),740,16,MUTE)
		else:
			for i in 3:
				action("trial%d"%i,Book.info.decks[i].name,Rect2(60+i*254,669,243,54),false,true,18,i==r.trial)
			title("点右侧武器可追加。切换上方预设会重开试装局。",Vector2(439,751),740,16,MUTE)
	elif r.hunting_starter():
		_text("战斗已暂停",Vector2(63,699),723,21,MINT)
		_text("击败%s，%s会自动飞回。随后其他猎物会陆续出现。"%[Book.bug(k.starter).bug,Book.name_of(k.starter)],Vector2(63,739),730,17,MUTE)
	elif k.adrift or k.broken:
		_text("断开 %d 节  ·  靠近断节免费接回"%r.chain.loose.size() if k.adrift else "可用重生卡或铜币修复",Vector2(63,699),723,21,MINT)
		_text("断开的武器和强化会在接回后归位。",Vector2(63,739),730,17,MUTE)
	elif k.spare():
		var bag := PackedStringArray()
		for id in PINS:
			if k.in_bag(id): bag.append(Book.name_of(id))
		var contents := "、".join(bag) if bag.size()<=6 else "%d 件武器可换装"%bag.size()
		_text("背包  ·  "+contents,Vector2(63,699),742,20,MINT)
		_text("选右侧标有「背包」的武器，点击右下方的按钮即可装备。",Vector2(63,739),742,17,MUTE)
	elif r.evolution!=null:
		var evo=r.evolution
		var group:=Forms.group_of(inspect) if inspect>0 else int(evo.recommended())
		var need: int=evo.missing(group)
		_text("组合  ·  %s    %s    %s"%[Forms.NAMES[group],Forms.recipe(group),evo.progress(group)],Vector2(63,697),751,19,MINT)
		var hint: String=Forms.FINISH[group] if evo.ranks[group]==3 else Forms.ACTIONS[group]
		if need: hint="下一件  ·  猎杀%s  →  %s     按 C 查看完整配方"%[Book.bug(need).bug,Book.name_of(need)]
		_text(hint,Vector2(63,738),746,17,MUTE)
	else:
		_text("新武器挂在新长出的那一节，已有武器留在原处。",Vector2(63,699),742,19,MINT)
		_text("滚轮或数字键切换。第 11 至 20 件加 Shift，21 至 30 件加 Ctrl。",Vector2(63,739),742,17,MUTE)

	_gear_description()
	action("retire","结束试装" if lab else "回营结算",Rect2(60,801,183,55))
	action("bloom",game._bloom_caption(),Rect2(255,801,184,55))
	action("shelf","调卡  ·  Tab" if lab else "已选卡牌  ·  Tab",Rect2(456,801,240,55))
	if lab:
		action("maxall","当前满层",Rect2(712,801,167,55))
		action("basic","退回原型",Rect2(890,801,162,55))
	elif r.survival != null and not r.hunting_starter():
		action("links","蜕变图谱  C",Rect2(712,801,167,55))
		action("map","探索地图  M",Rect2(890,801,162,55))
	action("resume2","进入战斗    ↵",Rect2(1111,801,261,55),true)

func _gear_description():
	var n := inspect
	var selected_n := Book.bug(n)
	var cold: bool = k.ranks.get("A08",0)>0
	var start := _page_start(n)
	_page_buttons(start,"gear",Vector2(1185,110))
	for j in PAGE_SIZE:
		var num: int = PINS[start+j]
		var box := Rect2(844+(j%5)*108,157+floori(j/5.0)*102,101,94)
		var over := register("inspect%d"%num,box)
		var have: bool = num in k.durability or k.sandbox
		var mounted := num in k.slots
		plaque(box,Book.tint(num,cold),num==inspect or over)
		part(num,box.get_center()-Vector2(0,11),53,Color.WHITE if have else Color(0.62,0.60,0.55,0.72))
		var label := Book.name_of(num)
		if mounted:
			_text("第%d节"%(k.mount_index(num)+1),box.position+Vector2(6,13),60,14,GOLD if num in k.live else RUST,HORIZONTAL_ALIGNMENT_LEFT,4)
		if k.in_bag(num):
			_text("背包",box.position+Vector2(8,13),56,14,MINT,HORIZONTAL_ALIGNMENT_LEFT,4)
		title(label,box.get_center()+Vector2(0,29),96,14,RUST if num in k.broken or num in k.adrift else (GOLD if mounted else (PAPER if have else MUTE)))
	var box := Rect2(844,371,532,397)
	plaque(box,Book.tint(n,cold))
	_text(selected_n.gear,Vector2(871,407),314,26,Book.tint(n,cold))
	var location := "第 %d 节"%(k.mount_index(n)+1) if n in k.slots else ("背包" if k.in_bag(n) else "任意节")
	_text(selected_n.bug+"  ·  "+location,Vector2(1349,407),251,16,MUTE,HORIZONTAL_ALIGNMENT_RIGHT)
	var info := _gear_info(n)
	var y := paragraph("自动    "+info.auto,Vector2(871,445),471,17,PAPER,23)
	_text("右键    "+info.active+"    /    "+Book.number(info.cooldown)+" 秒",Vector2(871,y+12),470,18,GOLD)
	y = paragraph(info.cast,Vector2(871,y+43),470,17,PAPER,23)
	var levels := Book.specific(n)
	for i in 3:
		var key: String = levels[i]
		var lv := int(k.ranks.get(key,0))
		var rect := Rect2(867+i*162,613,151,38)
		var high := register("boost"+key,rect)
		if k.sandbox:
			plaque(rect.grow(-1),Book.PAINT[Book.card(key).type],high)
		elif high: draw_rect(rect,Color(GOLD,0.098))
		var label: String = Book.card(key).name + (" ×%d"%lv if lv else "")
		title(label,rect.get_center(),146,16,Book.PAINT[Book.card(key).type] if lv>0 else DIM)
	if n in k.broken:
		var possible := k.donors()
		if not possible.is_empty():
			var text := ("让"+Book.name_of(donor)+"出 1 格耐久" if donor else "拆东补西 · 选择抵扣器官")
			action("discount",text,Rect2(865,656,490,38),false,true,15)
		var price := k.cost(donor)
		action("buy","买回  ·  %d 铜"%price if k.balance>=price else "还差 %d 铜   ·   可选重生"%(price-k.balance),Rect2(865,698,490,52),true,k.balance>=price)
	elif n in k.adrift:
		action("resume3","靠近断节接回  ·  继续狩猎",Rect2(867,689,485,57),true)
	elif n in k.live:
		title("第 %d 节    ·    耐久 %d / 3    ·    快捷键 %s"%[k.mount_index(n)+1,k.durability[n],_shortcut(k.hotbar.find(n))],Vector2(1110,668),484,16,MINT)
		action("off","卸下，留在背包",Rect2(867,689,236,57))
		action("focus","设为右键",Rect2(1116,689,236,57),true)
	elif n in k.durability or k.sandbox:
		var slot:=k.free_socket(n)
		if k.in_bag(n):
			title("背包    耐久 %d / 3    ·    已保留 %d 层强化"%[k.durability[n],_gear_layers(n)],Vector2(1110,668),485,16,MINT)
		action("equip","挂到第 %d 节"%(slot+1) if slot>=0 else "点左侧武器替换",Rect2(867,689,485,57),true,slot>=0)

	elif r.hunting_starter():
		if n == k.starter:
			action("resume3","继续首猎" if r.loot.is_empty() else "继续拾取",Rect2(867,689,485,57),true)
		else:
			action("track","拿到首件武器后可追猎",Rect2(867,689,485,57),false,false)
	elif n not in r.quarry:
		action("track","猎物尚未出现",Rect2(867,689,485,57),false,false)
	else:
		if n>10 and n in r.quarry and r.quarry[n].hp>0:
			paragraph(selected_n.warn,Vector2(868,660),484,14,MUTE,17)
		action("track",("追猎  ·  "+selected_n.bug if n in r.quarry and r.quarry[n].hp>0 else "定位武器"),Rect2(867,689,485,57),false,r.prey_position(n).is_finite())

func _catalog() -> Array:
	var out := []
	var owned_only: bool = r.overlay=="cardshelf" and not k.sandbox
	for id in Book.info.cards:
		if not id.begins_with(library): continue
		if owned_only and not k.ranks.has(id): continue
		out.append(id)
	return out

func _load_shelf(mode: String, key := ""):
	back_to = r.overlay
	r.overlay = mode
	r.paused = true
	if key.is_empty():
		if mode=="camp":
			key = "B01" if camp.deck.is_empty() else camp.deck.front()
		elif k.sandbox:
			key = "A%02d"%(k.focus if back_to=="" and k.focus>0 else inspect)
		elif not k.history.is_empty():
			key = k.history.back()
		else: key="B01"
	if key.begins_with("F") or key=="G":
		key = "B01"
		for known in k.ranks:
			if known.left(1) in FILTERS:
				key = known
				break
	library = key.left(1)
	selected = key
	page = maxi(0,floori(_catalog().find(key)/12.0))

func shelf():
	var outside: bool = r.overlay=="camp"
	var edit := k.sandbox and not outside
	var txt := "营 地 卡 池" if outside else ("试 装 调 卡" if edit else "本 局 强 化")
	var sub := "天生牌常驻。通用牌探索发现，专属牌随器官解锁，异化和规则牌消耗蜕印。" if outside else ("调整层数后返回背包看外形，进战斗就能出招。" if edit else "换下或损毁器官后，关联卡暂时停用。")
	heading(txt,sub)
	action("back","返回   Esc",Rect2(1193,41,185,52))
	if outside:
		_text("蜕印  %d"%camp.marks,Vector2(65,64),218,22,GOLD)
	else:
		_text("试装局" if edit else "第 %d 手"%k.turn,Vector2(65,64),220,20,MUTE)
	for i in 5:
		var kind: String = FILTERS[i]
		var box := Rect2(61+i*167,159,158,48)
		action("type"+kind,Book.TYPES[kind],box,false,true,17,library==kind)
	var list := _catalog()
	if list.is_empty():
		title("本局还没有这类强化",Vector2(473,453),700,23,DIM)
		selected = ""
	var last := maxi(0,ceili(list.size()/12.0)-1)
	page = clampi(page,0,last)
	for i in mini(12,list.size()-page*12):
		var id: String = list[i+page*12]
		var data := Book.card(id)
		var col: Color = Book.PAINT[data.type]
		var rect := Rect2(61+(i%4)*210,225+floori(i/4.0)*166,200,155)
		var over := register("entry"+id,rect)
		var active_card: bool = (id in camp.deck or data.type=="B") if outside else k.level(id)>0
		var dimmed: bool = not id in camp.owned if outside else (not edit and not active_card)
		plaque(rect,col,over or id==selected)
		draw_texture_rect(Stage.crops[id],Rect2(rect.position+Vector2(6,6),Vector2(188,100)),false,Color("#ffffff",0.43 if dimmed else 1.0))
		var lv := int(k.ranks.get(id,0))
		var symbol := ("◆ " if active_card else "") if outside else ("×%d  "%lv if lv else "")
		title(symbol+data.name,rect.position+Vector2(100,129),195,17,col if active_card else (DIM if dimmed else PAPER))
	if last:
		action("prev","上一页",Rect2(232,738,157,45),false,page>0,16)
		title("%d  /  %d"%[page+1,last+1],Vector2(474,761),140,17,MUTE)
		action("next","下一页",Rect2(550,738,157,45),false,page<last,16)
	if selected!="":
		_detail(outside,edit)
	if outside:
		_text("自配  %d / %d       高级  %d / 4"%[camp.deck.size(),camp.capacity(),camp.high_count()],Vector2(63,819),388,18,GOLD)
		for i in camp.deck.size():
			var key: String = camp.deck[i]
			var rect := Rect2(352+i*57,792,53,57)
			var over := register("deck"+key,rect)
			plaque(rect,Book.PAINT[Book.card(key).type],over or key==selected)
			draw_texture_rect(Stage.crops[key],rect.grow(-2),false)
		if camp.deck.is_empty():
			_text("金牙强化常驻卡池。回营后，新卡会自动补入空位。",Vector2(414,820),715,17,MUTE)
		action("back2","带上卡池",Rect2(1153,790,223,61),true)
	else:
		_text("当前生效的器官卡会随装备切换。" if edit else "本局共击破 %d 只，收获 %d 件器官。"%[r.kills,k.durability.size()],Vector2(65,819),850,17,MUTE)
		action("back2","返回",Rect2(1153,790,223,61),true)

func _detail(outside: bool,edit: bool):
	var item := Book.card(selected)
	if item.is_empty(): return
	var col: Color = Book.PAINT[item.type]
	var box := Rect2(919,159,456,605)
	plaque(box,col)
	draw_texture_rect(Stage.crops[selected],Rect2(928,168,438,233),false)
	var category: String = Book.TYPES[item.type]
	if item.organ: category = Book.name_of(item.organ)+"  ·  "+category
	_text(category,Vector2(946,431),401,16,col)
	_text(item.name,Vector2(946,472),394,27,PAPER)
	paragraph(item.text,Vector2(946,517),398,18,PAPER,26)
	var lv: int = k.ranks.get(selected,0)
	if outside:
		var button := ""
		var detail := ""
		var allowed := false
		if selected in camp.deck:
			button = "移出自配卡池"
			detail = "下局参与抽取" if item.type!="W" else "额外提高这张专属的抽取权重"
			allowed = true
		elif item.type=="B":
			button = "常驻候选"
			detail = "开局自带，不占用自配位置"
		elif selected in camp.owned:
			allowed = camp.can_add(selected)
			button = "加入自配卡池" if allowed else "自配位置已满"
			detail = "已收藏" if allowed else "先移出一张卡，高级卡最多 4 张"
		elif Book.rare(selected):
			allowed = camp.craftable(selected) and camp.marks>=camp.PRICE
			button = "制作   ·   4 蜕印"
			var source := "击败首领" if r.survival != null else "击碎镇柱"
			detail = ("可制作" if allowed else "蜕印不足，"+source+"后回营获得") if camp.craftable(selected) else ("先猎取"+Book.name_of(item.organ) if item.organ else "先"+source+"并回营")
		else:
			detail = "猎取"+Book.name_of(item.organ)+" 后回营" if item.organ else "战斗或探索时发现，回营带回"
			button = "未收藏"
		_text(detail,Vector2(946,643),415,16,MUTE)
		action("toggle",button,Rect2(943,683,406,55),true,allowed)
		return
	var growth := Book.level_text(selected,maxi(lv,1))
	if growth!="": _text(growth,Vector2(946,627),398,16,col)
	var status := "生效" if k.level(selected) else ("已消耗" if selected in k.spent else "暂未生效")
	if lv==0: status="未选择"
	_text(status+"    %d / %d 层"%[lv,item.max],Vector2(946,662),406,17,MINT if k.level(selected) else MUTE)
	if edit:
		action("minus","−  一层",Rect2(944,695,187,49),false,lv>0)
		action("plus","＋  一层",Rect2(1144,695,201,49),true,lv<item.max)
	elif selected in k.proc_count:
		_text("已触发 %d 次"%k.proc_count[selected],Vector2(946,710),390,18,GOLD)

func result():
	var data: Dictionary = r.report
	var record := "试装结束" if k.sandbox else ("回到营地" if data.retreat else ("钳姬伏诛" if data.victory else "折戟铜窟"))
	var minutes := floori(data.elapsed/60)
	if data.get("survival",false):
		if data.victory: record = "守住三十分钟"
		heading(record,"生存 %02d:%02d    ·    击杀 %d 只    ·    首领 %d / 9    ·    突破 %d 组    ·    主动出招 %d 次"%[minutes,int(data.elapsed)%60,data.kills,data.bosses,data.links,data.casts])
		if data.link_casts > 0:
			title(data.link_record,Vector2(720,141),1120,16,MINT)
		elif not data.victory and not data.retreat:
			title(data.advice,Vector2(720,141),1120,16,GOLD)
	else:
		heading(record,"%02d:%02d     ·     击杀 %d 只     ·     破柱 %d / 4     ·     主动出招 %d 次"%[minutes,int(data.elapsed)%60,data.kills,data.seals,data.casts])
	plaque(Rect2(89,163,702,500),GOLD)
	model.preview(self,r,_preview_transform(Rect2(89,246,702,335)),clock)
	draw_set_transform_matrix(board)
	title("终局装配   ·   %d 张强化"%data.cards,Vector2(437,219),630,25,GOLD)
	title("最长 %d 节    ·    接回 %d 次    ·    猎获 %d 件    ·    铜币 %d"%[r.chain.maximum,r.chain.pickups,k.durability.size(),k.balance],Vector2(437,608),629,18,MUTE)
	plaque(Rect2(824,163,524,500),GOLD)
	_text("武器战绩",Vector2(852,211),415,24,GOLD)
	_text("造成伤害",Vector2(1156,214),145,16,MUTE,HORIZONTAL_ALIGNMENT_RIGHT)
	var ranks: Array = r.arms.metrics.keys()
	ranks.sort_custom(func(a,b): return r.arms.metrics[a].manual+r.arms.metrics[a].auto>r.arms.metrics[b].manual+r.arms.metrics[b].auto)
	for i in mini(5,ranks.size()):
		var id: int = ranks[i]
		var damage: Dictionary = r.arms.metrics[id]
		var y := 279+i*78
		part(id,Vector2(886,y),54)
		_text(Book.name_of(id),Vector2(938,y),164,20,PAPER)
		_text(str(roundi(damage.manual+damage.auto)),Vector2(1150,y),176,19,Book.tint(id),HORIZONTAL_ALIGNMENT_RIGHT)
		_text("击杀 %d"%damage.kills,Vector2(1313,y),152,15,MUTE,HORIZONTAL_ALIGNMENT_RIGHT)
	var pay := "试装局不计入营地进度" if k.sandbox else ("带回  %d  张新卡     ·     蜕印  +%d"%[r.bank.cards.size(),r.bank.marks])
	if camp.error!="": pay = camp.error
	title(pay,Vector2(719,718),1095,22,MINT if camp.error.is_empty() else RUST)
	action("title","返回标题",Rect2(269,779,279,65))
	if k.sandbox:
		action("retire","从金牙开局",Rect2(577,779,279,65))
	else:
		action("camp","营地卡池",Rect2(577,779,279,65))
	action("again","再来一局   ↵",Rect2(885,779,279,65),true)

func note(text: String):
	tip = text
	tip_until = clock+2.6

func open_bag():
	if r.active and r.overlay=="":
		r.paused = true
		r.overlay = "kit"
		inspect = k.broken[0] if not k.broken.is_empty() else (k.focus if k.focus else k.starter)
		tick(0.0)

func _back():
	if r.overlay in ["camp","cardshelf"]:
		if r.overlay=="camp" and back_to=="intro":
			k.deck.assign(camp.deck)
		r.overlay = back_to
		if back_to=="": r.resume()
	elif r.overlay=="drop":
		r.settle_drop(false)
	elif r.overlay=="kit":
		r.resume()
	elif r.overlay=="intro":
		if browsing: browsing=false
		else: game.show_title()
	elif r.overlay=="result":
		game.show_title()

func _modify(id: String, change: int):
	if not k.sandbox: return
	var item := Book.card(id)
	if item.is_empty(): return
	var value := clampi(int(k.ranks.get(id,0))+change,0,int(item.max))
	k.spent.erase(id)
	if value:
		k.ranks[id]=value
	else:
		k.ranks.erase(id)
	if id=="N10": r.arms.expiry.N10 = r.elapsed+k.val("N10")
	k.last_pick = id
	k.last_change = r.elapsed
	k.refresh()
	r._sync_stats()
	if r.evolution!=null: r.evolution.refresh(r)

func _try_on(n: int,index := -1):
	if n<=0: return
	if n in k.adrift or n in k.broken:
		note("先接回或修复这件武器")
		return
	if n not in k.durability:
		if not k.sandbox: return
		k.durability[n]=3
	var old:=k.slots[index] if index>=0 and index<k.slots.size() else 0
	var start:=k.mount_index(n)
	inspect=n
	donor=0
	moving=0
	if index==start and start>=0: return
	if index>=k.connected():
		note("这节已断开，接回后才能换位")
		return
	if not r.equip(n,index):
		note("请先选一个可用的甲节")
		return
	var where:=k.mount_index(n)+1
	if old and start>=0:
		note("%s → 第 %d 节     %s → 第 %d 节"%[k.weapon_name(n),where,k.weapon_name(old),start+1])
	elif old:
		note("%s已挂到第 %d 节，%s已放进背包"%[k.weapon_name(n),where,k.weapon_name(old)])
	else:
		note("%s已挂到第 %d 节"%[k.weapon_name(n),where])

func _pick_cell(i: int):
	if i<0 or i>=k.slots.size(): return
	var n:=k.slots[i]
	if i>=k.connected() or n in k.broken:
		if n: inspect=n
		moving=0
		note("先接回断节或修复武器")
	elif moving:
		_try_on(moving,i)
	elif n:
		inspect=n
		moving=n
		donor=0
	elif inspect in k.live or k.in_bag(inspect):
		_try_on(inspect,i)
	else:
		note("请先选择已获得的武器")

func activate(id: String):
	if id.is_empty(): return
	if id.begins_with("choose"):
		r.pick_level_choice(int(id.right(1)))
	elif id=="start":
		r.start_first_hunt()
	elif id=="browse":
		browsing=not browsing
	elif id in ["prev_prey","next_prey"]:
		_cycle_prey(1 if id=="next_prey" else -1)
	elif id.begins_with("partner") and r.evolution!=null:
		r.evolution.plan(k.starter,int(id.substr(7)))
		r.play_sfx("gem")
	elif id in ["molt","molt_prev","molt_next"]:
		var first:=k.starter
		if id!="molt":
			var group:=posmod(Forms.group_of(first)+(1 if id=="molt_next" else -1),Forms.TRIOS.size())
			first=Forms.TRIOS[group][0]
		game.start_hunt(Kit.MOLT+first)
		return
	elif id.begins_with("stage") and r.trial>Kit.MOLT:
		game.start_hunt(r.trial,0,true,int(id.right(1)))
		return
	elif id=="molt_start":
		var first:=k.starter
		var other: int=k.live[1] if k.live.size()==2 and k.live[0]==first else r.evolution.partner
		var host=game
		host.start_hunt()
		host.run.kit.starter=first
		host.run.evolution.plan(first,other)
		return
	elif id in ["solo","solo_prev","solo_next"]:
		var step := 0 if id=="solo" else (-1 if id=="solo_prev" else 1)
		game.start_hunt(Kit.SOLO+1+posmod(k.starter-1+step,PINS.size()))
		return
	elif id=="solo_alt" and r.trial>Kit.SOLO:
		var mutation := "A%02d"%k.starter
		_modify(mutation,-1 if k.ranks.get(mutation,0)>0 else 1)
		inspect=k.starter
	elif id in ["swap_preys","prev_preys"]:
		_cycle_prey(PAGE_SIZE if id=="swap_preys" else -PAGE_SIZE)
		r.play_sfx("gem")
	elif id in ["swap_gear","prev_gear"]:
		inspect=PINS[posmod(PINS.find(inspect)+(PAGE_SIZE if id=="swap_gear" else -PAGE_SIZE),PINS.size())]
		moving=0
		donor=0
		r.play_sfx("gem")
	elif id.begins_with("prey"):
		k.starter = int(id.substr(4))
		browsing=false
		r.play_sfx("gem")
	elif id.begins_with("trial"):
		game.start_hunt(int(id.right(1)))
		return
	elif id.begins_with("slot"):
		r.select_slot(int(id.substr(4)))
		wait_release = true
	elif id.begins_with("inspect"):
		inspect = int(id.substr(7))
		if r.trial>Kit.MOLT:
			if Forms.group_of(inspect)!=Forms.group_of(k.starter):
				game.start_hunt(Kit.MOLT+inspect)
				return
		elif r.trial>Kit.SOLO and inspect!=k.starter:
			game.start_hunt(Kit.SOLO+inspect)
			return
		donor = 0
		if k.sandbox and inspect not in k.live and inspect not in k.adrift and inspect not in k.broken:
			_try_on(inspect)
		moving=inspect if inspect in k.live or k.in_bag(inspect) else 0
	elif _cell(id)>=0:
		_pick_cell(_cell(id))

	elif id.begins_with("restore"):
		k.restore = int(id.substr(7))
	elif id.begins_with("boost"):
		var key := id.substr(5)
		if k.sandbox:
			if k.ranks.get(key,0)>=Book.card(key).max:
				note(Book.card(key).name+" 已满层，右键可减一层")
			else:
				_modify(key,1)
				note(Book.card(key).name+"  ×%d"%k.ranks.get(key,0))
		elif k.ranks.has(key): _load_shelf("cardshelf",key)
		else: note(Book.card(key).text)
	elif id.begins_with("entry") or id.begins_with("deck"):
		selected = id.substr(5 if id.begins_with("entry") else 4)
		library = selected.left(1)
		page = maxi(0,floori(_catalog().find(selected)/12.0))
	elif id.begins_with("type"):
		library = id.right(1)
		page = 0
		var list := _catalog()
		selected = list[0] if not list.is_empty() else ""
	else:
		match id:
			"prev","next":
				page += -1 if id=="prev" else 1
				var list := _catalog()
				if page>=0 and page*12<list.size(): selected=list[page*12]
			"plus","minus": _modify(selected,1 if id=="plus" else -1)
			"toggle":
				if selected in camp.owned:
					camp.toggle(selected)
					note("已加入自配卡池" if selected in camp.deck else "已移出自配卡池")
				elif camp.craft(selected):
					note("已制作，加入卡池后下局可抽取")
				if camp.error: note(camp.error)
			"wear","store": r.settle_drop(id=="wear")
			"camp": _load_shelf("camp")
			"shelf": _load_shelf("cardshelf")
			"reroll": r.repeat_hand()
			"equip": _try_on(inspect)
			"off":
				moving=0
				r.equip(0,k.mount_index(inspect))
			"focus":
				k.focus=inspect
				r.resume()
			"bloom": game.cycle_bloom()
			"links","map": game.open_survival_guide(id)
			"track":
				r.marked = inspect
				r.resume()
			"basic","maxall":
				if not k.sandbox: return
				for key in Book.info.cards:
					var data := Book.card(key)
					if data.type=="B" or (data.organ and int(data.organ) in k.live):
						_modify(key,10 if id=="maxall" else -10)
				note("当前装备已满层" if id=="maxall" else "当前装备已恢复原型")
			"discount":
				var candidates := k.donors()
				candidates.append(0)
				donor = candidates[(candidates.find(donor)+1)%candidates.size()]
			"buy":
				if r.purchase(inspect,donor):
					donor=0
					note(Book.name_of(inspect)+" 已恢复满耐久")
			"back","back2": _back()
			"resume","resume2","resume3": r.resume()
			"title":
				game.show_title()
				return
			"retire":
				if k.sandbox:
					game.start_hunt()
					return
				r.retire()
			"again":
				game.start_hunt(r.trial,0,true,k.sample_stage)
				return
	if is_inside_tree():
		tick(0.0)

func handle(event: InputEvent) -> bool:
	if event is InputEventMouseMotion and r.overlay=="kit" and drag_id:
		drag_pos=event.position
		if drag_pos.distance_to(drag_from)>6: drag_active=true
		if drag_active:
			hit=hovered(drag_pos)
			queue_redraw()
			return true
	if event is InputEventMouseButton:
		var key := hovered(event.position)
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				down = key
				if not key.is_empty(): wait_release = true
				if r.overlay=="kit":
					drag_from=event.position
					drag_pos=drag_from
					drag_id=_piece_at(key)
					if not k.sandbox and drag_id not in k.live and not k.in_bag(drag_id): drag_id=0
					drag_active=false
			else:
				wait_release = false
				var move:=drag_id
				var finish_drag: bool=move>0 and r.overlay=="kit" and (drag_active or drag_from.distance_to(event.position)>6)
				drag_id=0
				drag_active=false
				if finish_drag:
					moving=0
					if _cell(key)>=0 and key!=down: _try_on(move,_cell(key))
					tick(0.0)
				elif not key.is_empty() and key==down: activate(key)
				down = ""
			return r.paused or key!=""

		if not event.pressed: return r.paused
		if event.button_index==MOUSE_BUTTON_RIGHT:
			if r.paused:
				if r.overlay=="kit" and k.sandbox and key.begins_with("boost"):
					_modify(key.substr(5),-1)
				elif r.overlay=="cardshelf" and k.sandbox and key.begins_with("entry"):
					_modify(key.substr(5),-1)
			else:
				r.trigger_active(game.world_view.screen_to_world(event.position))
			return true
		if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			var direction := 1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			if not r.paused: r.cycle_active(direction)
			elif r.overlay in ["camp","cardshelf"]:
				var next_page := page+direction
				if next_page>=0 and next_page*12<_catalog().size():
					activate("next" if direction==1 else "prev")
			elif r.overlay=="kit" and event.position.x>=(board*Vector2(844,0)).x:
				activate("swap_gear" if direction>0 else "prev_gear")
			elif r.overlay=="intro":
				_cycle_prey(direction)
			return true
	if not (event is InputEventKey and event.pressed and not event.echo): return false
	var key: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
	if key==KEY_B:
		game.cycle_bloom()
		if r.paused: note(game._bloom_caption())
		else: r.announce(game._bloom_caption(),1.6)
		return true
	if key==KEY_F5:
		game._load_difficulty(true)
		return true
	if key==KEY_ESCAPE:
		if r.paused: _back()
		else: open_bag()
		return true
	if r.overlay in ["camp","cardshelf"]:
		if key in [KEY_TAB,KEY_E]: _back()
		return true
	if r.overlay=="result":
		if key in [KEY_ENTER,KEY_KP_ENTER]: activate("again")
		return true
	if r.overlay=="drop":
		if key in [KEY_1,KEY_ENTER,KEY_KP_ENTER]: r.settle_drop(true)
		if key in [KEY_2,KEY_E]: r.settle_drop(false)
		return true
	if r.overlay=="intro":
		if key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: activate("start")
		elif key in [KEY_LEFT,KEY_RIGHT]: _cycle_prey(1 if key==KEY_RIGHT else -1)
		elif key==KEY_P: activate("trial0")
		elif key==KEY_J: activate("solo")
		elif key==KEY_V: activate("molt")
		elif key==KEY_TAB: activate("camp")
		return true
	if key==KEY_TAB:
		_load_shelf("cardshelf")
		return true
	if r.overlay=="cards":
		if key>=KEY_1 and key<=KEY_3:
			r.pick_level_choice(key-KEY_1)
		elif key==KEY_R: r.repeat_hand()
		return true
	if r.overlay=="kit":
		if r.trial>Kit.MOLT:
			if key==KEY_LEFT: activate("molt_prev")
			elif key==KEY_RIGHT: activate("molt_next")
			elif key==KEY_J: activate("solo")
		elif r.trial>Kit.SOLO:
			if key==KEY_LEFT: activate("solo_prev")
			elif key==KEY_RIGHT: activate("solo_next")
			elif key==KEY_J: activate("solo_alt")
		if key in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: r.resume()
		return true
	if r.paused: return true
	var layer := 20 if event.ctrl_pressed else (10 if event.shift_pressed else 0)
	match key:
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9: r.select_slot(key-KEY_1+layer)
		KEY_0: r.select_slot(layer+9)
		KEY_X: r.select_slot(-1)
		KEY_G: r.track_next()
		KEY_SPACE: r.trigger_dash(game._read_movement_intent())
		KEY_Q: r.trigger_coil()
		KEY_R: r.trigger_sonar()
		KEY_T: r.trigger_sonar(true)
		KEY_F: r.interact_nearby()
		KEY_E: open_bag()
		_: return false
	return true
