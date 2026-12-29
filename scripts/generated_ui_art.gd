extends RefCounted
## Shared field-guide symbols; legacy panel artwork remains available.
const Symbols=preload("res://scripts/field_symbols.gd")
const ICON_PATH="res://assets/ui_field/icons.svg"
const CURRENCY_PATH="res://assets/ui_field/evolution_chitin.png"
const PANEL_PATH="res://assets/ui_overhaul/light_ui_panels.png"
const KEYS=["armor","body","drone","fuel","gear","play","back","pause","evolution","loot","threat","radar","settings","confirm","cancel","timer","volume","music","sound","restart","zoom_out","zoom_in","add","logs","currency","health","speed","coil","silk","lock","inspect","centipede","spider","scrap"]
const ALIASES={"shield":"armor","wing":"drone","research":"currency","meta":"currency","reward":"loot","target":"radar","time":"timer","next":"play","check":"confirm","exit":"cancel","burst":"threat","orbit":"radar","grid":"body","rate":"timer","range":"radar"}
const PANEL_REGIONS={"normal":Rect2(32,91,727,223),"active":Rect2(780,91,723,223),"hud":Rect2(37,453,811,266),"panel":Rect2(880,370,621,558)}
static var icon_cache:Dictionary={}
static var panel_cache:Dictionary={}
static var skin_cache:Dictionary={}

static func icon(key:String)->Texture2D:
	if key=="gold_coin":return preload("res://assets/ui_field/ironjaw_gold_coin.png")
	if key=="duck_cash":return preload("res://appearance_trial/feedback/cash.png")
	key=str(ALIASES.get(key,key))
	if not key in KEYS:key="gear"
	var shared=Symbols.texture(key)
	if shared!=null:return shared
	if icon_cache.has(key):return icon_cache[key]
	if key=="currency":
		if not ResourceLoader.exists(CURRENCY_PATH):return null
		var source:Texture2D=load(CURRENCY_PATH)
		var token=AtlasTexture.new();token.atlas=source
		token.region=Rect2(source.get_image().get_used_rect()).grow(2).intersection(Rect2(Vector2.ZERO,source.get_size()))
		token.filter_clip=true;icon_cache[key]=token
		return token
	if not ResourceLoader.exists(ICON_PATH):return null
	var atlas:Texture2D=load(ICON_PATH)
	var index=KEYS.find(key)
	var texture=AtlasTexture.new();texture.atlas=atlas
	texture.region=Rect2(Vector2(index%4,index/4)*64+Vector2(8,8),Vector2(48,48));texture.filter_clip=true
	icon_cache[key]=texture
	return texture

static func panel_texture(key:String="panel")->Texture2D:
	if panel_cache.has(key):return panel_cache[key]
	if not ResourceLoader.exists(PANEL_PATH):return null
	var atlas:Texture2D=load(PANEL_PATH)
	var texture=AtlasTexture.new();texture.atlas=atlas
	texture.region=PANEL_REGIONS.get(key,PANEL_REGIONS.panel);texture.filter_clip=true
	panel_cache[key]=texture
	return texture

static func skin(key:String="panel",margin:int=12)->StyleBoxTexture:
	# Downsample the source raster before nine-patch layout, keeping the painted
	# corner proportions at UI scale instead of stretching full-size wing tips.
	if not skin_cache.has(key):
		var source=panel_texture(key)
		if source!=null:
			var image=source.get_image()
			var width=240 if key=="hud" else (300 if key in ["normal","active"] else 180)
			var height=roundi(image.get_height()*float(width)/image.get_width())
			image.resize(width,height,Image.INTERPOLATE_LANCZOS)
			var atlas=AtlasTexture.new();atlas.atlas=ImageTexture.create_from_image(image);atlas.region=Rect2(0,0,width,height)
			skin_cache[key]=atlas
	var box=StyleBoxTexture.new();box.texture=skin_cache.get(key)
	box.texture_margin_left=36 if key in ["normal","active"] else 24
	box.texture_margin_right=box.texture_margin_left
	box.texture_margin_top=24;box.texture_margin_bottom=24
	box.content_margin_left=margin;box.content_margin_right=margin
	box.content_margin_top=margin;box.content_margin_bottom=margin
	return box
