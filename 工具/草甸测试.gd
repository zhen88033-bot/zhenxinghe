extends SceneTree
var failed := false

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	if not ok:
		push_error(title)
		failed = true

func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var t: Travel = current_scene.get_node("远行")
	var meadow = t.wild.get_node("草甸")
	meadow.set_process(false)
	t.player.set_physics_process(false)
	t.set_physics_process(false)
	t.day_night.running = false
	t.day_night.preview = 2
	t.day_night.hour = 12
	var cam := Camera3D.new()
	current_scene.add_child(cam)
	cam.make_current()
	cam.far = 5000
	for sample in [["村院",Vector2.ZERO,false],["村边",Vector2(585,70),true],["田野",Vector2(1000,50),true],["旷野",Vector2(0,-16000),true],["广场",Vector2.ZERO,false],["公园",Vector2(-230,1360),true],["河面",Vector2(358,9912),true],["山路",Vector2(-2500,-9000),true]]:
		if sample[0]=="广场":
			if DisplayServer.get_name()!="headless":
				for i in 20: await RenderingServer.frame_post_draw
			t.arrange(true)
		var p: Vector2 = sample[1]
		t.player.global_position = Vector3(p.x,2,p.y)
		var start := Time.get_ticks_usec()
		var count := 0
		var bad := 0
		var stones := 0
		for i in 25: meadow._process(0.)
		var elapsed := Time.get_ticks_usec()-start
		check(meadow.live.size()==25 and meadow.pending.is_empty(),"分块数量")
		for tile in meadow.live.values():
			if not tile: continue
			for batch in tile.get_children():
				var mm: MultiMesh = batch.multimesh
				count += mm.instance_count
				if mm.mesh==meadow.models[2]: stones += mm.instance_count
				if DisplayServer.get_name()=="headless": continue
				for i in mm.instance_count:
					var q: Vector3 = tile.global_position+mm.get_instance_transform(i).origin
					if sample[0]=="公园" and Vector2(q.x,q.z).distance_to(p)<2.: bad+=1
					if sample[0]=="山路" and q.y<100: bad+=1
					if sample[0]=="河面" and Vector2(q.x,q.z).distance_to(p)<8.: bad+=1
		print(sample[0]," 数量 ",count," 碎石 ",stones," 异常 ",bad," 总耗时 ",elapsed/1000.," ms")
		check((count>0)==sample[2],sample[0])
		check(bad==0,"避让与高度")
		if sample[0]=="山路": check(stones>0,"坡地碎石")
		await process_frame
		if DisplayServer.get_name()!="headless" and sample[2]:
			current_scene.get_node("界面").hide()
			var eye := t.where()
			if sample[0]=="公园": eye += Vector3(10,0,-12)
			if sample[0]=="河面": eye += Vector3(9,0,26)
			if sample[0]=="山路": eye += Vector3(14,0,6)
			var height := -INF
			for layer in meadow.layers:
				if layer.kind>2: continue
				var hit: Dictionary = layer.hit(Vector2(eye.x,eye.z))
				if hit: height = maxf(height,hit.position.y)
			cam.global_position = eye-t.origin()
			cam.global_position.y = height+1.12
			cam.rotation = Vector3(-.26,.38,0)
			t._surround(true)
			for i in 4: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/"+sample[0]+".png")
	t.arrange(false)
	quit(int(failed))
