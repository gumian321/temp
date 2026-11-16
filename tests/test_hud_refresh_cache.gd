extends SceneTree
const HUD=preload("res://scripts/battle_hud.gd")
var failures=0
func check(value:bool,message:String):
 if not value:failures+=1;push_error(message)
func _initialize():call_deferred("execute")
func execute():
 var meter=HUD.Meter.new("armor",HUD.TEAL,Vector2(244,38));root.add_child(meter)
 meter.reading(75,100,"75 / 100")
 var changes=[0];meter.amount.theme_changed.connect(func():changes[0]+=1)
 var start=Time.get_ticks_usec()
 for i in 10000:meter.reading(75,100,"75 / 100")
 var meter_us=Time.get_ticks_usec()-start
 var stable_meter_theme_events=changes[0]
 check(changes[0]==0,"Unchanged meter must not send theme notifications")
 meter.reading(20,100,"20 / 100")
 check(meter.warning and meter.amount.text=="20 / 100" and is_equal_approx(meter.bar.value,.2),"Damage updates value, fill and warning immediately")
 check(meter.amount.get_theme_color("font_color")==HUD.ALERT,"Warning color updates")
 meter.reading(80,100,"80 / 100")
 check(not meter.warning and meter.amount.get_theme_color("font_color")==HUD.INK,"Healing clears warning immediately")
 meter.reading(NAN,0,"—");check(meter.bar.value==0,"Invalid capacity stays finite")
 print(JSON.stringify({"passed":failures==0,"meter_10000_us":meter_us,"stable_meter_theme_events":stable_meter_theme_events}))
 meter.queue_free();quit(failures)
