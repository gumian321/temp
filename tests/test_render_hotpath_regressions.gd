extends SceneTree
const Art=preload("res://scripts/insect_projectiles.gd")
const FX=preload("res://scripts/weapon_fx.gd")
var failures=0
class Canvas extends RefCounted:
 func world(at):return at
 func get_viewport_rect():return Rect2(0,0,1920,1080)
class CountedFX extends "res://scripts/weapon_fx.gd":
 var submitted:Array=[]
 func paint_effect(_canvas,effect:Dictionary,_zoom:float):submitted.append(effect)
func check(ok:bool,label:String):
 if not ok:failures+=1;printerr("FAIL: "+label)
func _initialize():call_deferred("run")
func run():
 var anchors=PackedVector2Array([Vector2(.57,0),Vector2(.19,-.49),Vector2(-.32,-.42),Vector2(-.52,0),Vector2(-.32,.42),Vector2(.19,.49)])
 for size in [Vector2(22,14),Vector2(41,34),Vector2(73.412,38.777)]:
  var shape=Art.hostile_shell(size);var original=PackedVector2Array()
  for i in anchors.size():
   for step in 4:original.append(anchors[i].cubic_interpolate(anchors[(i+1)%6],anchors[(i+5)%6],anchors[(i+2)%6],step/4.0)*size)
  check(shape.shell==original,"Cached contour exactly preserves all original vertices")
  check(shape.border.size()==25 and shape.border[24]==original[0],"Closed outline retains original shape")
  check(Art.hostile_shell(size)==shape,"Warm-cache contour is unchanged")
 for i in 300:Art.hostile_shell(Vector2(22+i*.1,14))
 check(Art.hostile_shells.size()<=Art.MAX_SHELL_CACHE,"Zoom-dependent shell cache stays bounded")
 var fx=FX.new();var effects=[]
 for i in 240:
  effects.append({"id":i,"kind":["hit","chain","flame","explosion","hole_birth","emp"][i%6],"friendly":i%3!=0})
 var hazards=effects.filter(func(e):return not e.get("friendly",true) and e.kind in ["chain","flame"])
 var contacts=effects.filter(func(e):return e.kind in ["hit","shield_hit"])
 var original_order=hazards+contacts+effects.filter(func(e):return e.kind in FX.MAJOR_EFFECTS and e not in hazards and e not in contacts)+effects.filter(func(e):return e.kind not in FX.MAJOR_EFFECTS and e not in hazards)
 fx.order_effects(effects)
 check(fx.hazard_effects+fx.contact_effects+fx.major_effects+fx.minor_effects==original_order,"Hazards and contacts precede embellishments with stable ordering inside each priority")
 fx.order_effects([])
 check(fx.hazard_effects.is_empty() and fx.contact_effects.is_empty() and fx.major_effects.is_empty() and fx.minor_effects.is_empty(),"Cleared effects leave no stale references")
 check(fx.visible(Canvas.new(),Vector2(1850,1030),0),"Wide/tall viewports do not cull visible bullets")
 check(not fx.visible(Canvas.new(),Vector2(2100,1200),0),"Offscreen points are culled against actual viewport")
 check(fx.effect_visible(Canvas.new(),{"kind":"chain","position":Vector2(-1000,500),"end":Vector2(3000,500)},1),"Cross-screen beam remains visible with both endpoints offscreen")
 check(not fx.effect_visible(Canvas.new(),{"kind":"chain","position":Vector2(-1000,-300),"end":Vector2(3000,-300)},1),"Entirely offscreen beam is culled")
 check(fx.effect_visible(Canvas.new(),{"kind":"flame","position":Vector2(-600,-300),"end":Vector2(2200,-300),"curve":PackedVector2Array([Vector2(-600,-300),Vector2(800,200),Vector2(2200,-300)])},1),"Bending flame uses its full curve, not just endpoint bounds")
 var counted=CountedFX.new();counted.use_mine_batches=false
 var heavy_effects=[]
 for i in 440:heavy_effects.append({"kind":"chain" if i<200 else "hit","friendly":i>=200,"position":Vector2(500,500),"end":Vector2(600,500)})
 counted.paint(Canvas.new(),{"effects":heavy_effects,"special":{"mines":[],"black_holes":[]}},0,1)
 check(counted.submitted.filter(func(e):return not e.friendly).size()==200,"Hostile beams survive decorative effect saturation")
 check(counted.submitted.filter(func(e):return e.friendly).size()==FX.MAX_TRANSIENTS,"Friendly effect detail stays bounded")
 check(Art.family({"fx_family":"rocket","data":{"name":"gatling"}})=="rocket","Explicit visual family wins")
 check(Art.family({"data":{"name":"Core_Gun_Cannon"}})=="cannon","Uncached fallback family resolves")
 print("RENDER_HOTPATH_REGRESSIONS "+("PASS" if failures==0 else "FAIL"));quit(0 if failures==0 else 1)
