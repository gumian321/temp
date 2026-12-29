extends RefCounted
## Original generated RGBA art, sampled without recoloring or repainting.
const ATLAS=preload("res://assets/ui_field/hud_print_atlas.png")
const STREAK_ATLAS=preload("res://assets/ui_field/streak_badge_atlas.png")
const STREAK_REGIONS={
 "streak_overdrive":Rect2(76,44,1384,380),
 "streak_chain":Rect2(76,465,1384,380),
 "streak_timer":Rect2(370,928,796,22)
}
const REGIONS={
 "health":Rect2(23,63,718,228),
 "rail":Rect2(785,119,733,119),
 "alert":Rect2(11,443,747,140),
 "notice":Rect2(782,391,735,232),
 "skill":Rect2(28,800,716,106),
 "map":Rect2(990,696,315,310)
}
static var textures:Dictionary={}

static func texture(key:String)->AtlasTexture:
 if not textures.has(key):
  var item=AtlasTexture.new()
  item.atlas=STREAK_ATLAS if STREAK_REGIONS.has(key) else ATLAS
  item.region=STREAK_REGIONS[key] if STREAK_REGIONS.has(key) else REGIONS[key]
  item.filter_clip=true
  textures[key]=item
 return textures[key]

static func paint(canvas,key:String,rect:Rect2):
 canvas.draw_texture_rect(texture(key),rect,false)

static func skin(key:String="rail",margin:int=16)->StyleBoxTexture:
 var box=StyleBoxTexture.new();box.texture=texture(key)
 box.content_margin_left=margin;box.content_margin_right=margin
 box.content_margin_top=10;box.content_margin_bottom=10
 return box

static func keycap(canvas,rect:Rect2):
 var a=rect.position;var b=rect.end;var cut=3.0
 var points=PackedVector2Array([a+Vector2(cut,0),Vector2(b.x, a.y),b-Vector2(0,cut),b-Vector2(cut,0),Vector2(a.x,b.y),a+Vector2(0,cut)])
 canvas.draw_colored_polygon(points,Color("efe8d8"))
 canvas.draw_line(Vector2(a.x+4,b.y+2),Vector2(b.x-2,b.y+2),Color("b9b2a6"),1)
