extends SceneTree
## Compare native screenshots without displaying or uploading the images.
func _initialize():call_deferred("execute")
func execute():
	var reports:Array=[]
	for load_name in ["upgrades","barrage"]:
		var folder="res://artifacts/performance-final-%s-20261107/"%load_name
		var a=Image.load_from_file(folder+"1-legacy/report.png");var b=Image.load_from_file(folder+"1-optimized/report.png")
		if a==null or b==null:printerr("ERROR: Missing final native image pair");quit(1);return
		a.convert(Image.FORMAT_RGBA8);b.convert(Image.FORMAT_RGBA8)
		var metrics=a.compute_image_metrics(b,false)
		var aa=a.get_data();var bb=b.get_data();var changed=0;var over=0;var maximum=0
		for pixel in aa.size()/4:
			var delta=0
			for channel in 4:delta=maxi(delta,absi(int(aa[pixel*4+channel])-int(bb[pixel*4+channel])))
			maximum=maxi(maximum,delta)
			if delta>0:changed+=1
			if delta>3:over+=1
		reports.append({"load":load_name,"pixels":aa.size()/4,"changed_pixels":changed,"maximum_channel_error":maximum,"pixels_over_3":over,"metrics":metrics,"passed":maximum<=4 and over<=maxi(1,int(aa.size()/4*.0001))})
	var report={"passed":reports.all(func(row):return row.passed),"reports":reports,"scope":"Whole 1440x900 exported old/new native frames after the same fixed-tick battle. Local numeric comparison; no art, counts or detail budgets are removed."}
	FileAccess.open("res://artifacts/performance-20261107/frame-parity.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
