extends SceneTree
const Accelerator=preload("res://scripts/cave_sweep_accelerator.gd")
func _initialize():call_deferred("execute")
func execute():
	var probe=Accelerator.new()
	if not probe.ready() or not probe._kernel.has_method(&"thread_cpu_usec"):
		printerr("Native main-thread CPU clock unavailable");quit(1);return
	var clock:RefCounted=probe._kernel
	var initial:int=int(clock.call(&"thread_cpu_usec"))
	var busy_cpu=initial;var busy_wall=Time.get_ticks_usec();var accumulator=0
	while busy_cpu==initial and Time.get_ticks_usec()-busy_wall<2000000:
		for i in 10000:accumulator+=i
		busy_cpu=int(clock.call(&"thread_cpu_usec"))
	var cpu_before_sleep:int=int(clock.call(&"thread_cpu_usec"))
	var wall_before_sleep=Time.get_ticks_usec()
	OS.delay_msec(120)
	var sleep_wall=Time.get_ticks_usec()-wall_before_sleep
	var sleep_cpu:int=int(clock.call(&"thread_cpu_usec"))-cpu_before_sleep
	var passed=initial>=0 and busy_cpu>initial and sleep_cpu>=0 and sleep_cpu<float(sleep_wall)*.5
	print(JSON.stringify({"passed":passed,"busy_cpu_us":busy_cpu-initial,"sleep_cpu_us":sleep_cpu,"sleep_wall_us":sleep_wall,"accumulator":accumulator,"scope":"Main-thread execution advances the CPU clock; blocking sleep does not count as CPU execution. Quantized OS counter, aggregate timing only."}))
	quit(0 if passed else 1)
