extends SceneTree
var cam:=Camera3D.new()
var at:=Vector3(359.8903,0,-1584.082)
## 同一市区、同机位。用原始分支与改后分支分别运行，参数 前 / 后。
func _initialize():
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().contains("/.godot/test/") or DisplayServer.get_name()=="headless":
		quit(2);return
	run.call_deferred()
func run():
	RenderingServer.render_loop_enabled=false
	var city=load("res://场景/市区.scn").instantiate()
	city.get_node("地标/星华广场").free()
	root.add_child(city)
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-45,15,0)
	root.add_child(light)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("b5ccde")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.52
	cam.environment=env
	root.add_child(cam)
	cam.fov=70
	cam.far=60
	var stream=city._details.interiors
	var travel:=Travel.new()
	var player:Player=load("res://场景/玩家.tscn").instantiate()
	player.set_physics_process(false)
	root.add_child(player)
	player.set_physics_process(false)
	travel.player=player
	travel.day_night=DayNight.new()
	travel.day_night.hour=12;travel.day_night.date=20000
	travel.city=city
	city._details.update(city,at)
	for cell in city._details.live.values():
		if not cell or not cell.has_meta("bays"):continue
		for b in cell.get_meta("bays"):
			if b.layout!=14 or b.key.distance_to(at)>1:continue
			print("酒店 ",b.key,b.w," ",b.item[1])
			player.global_position=b.face*Vector3(0,.15,-2)
			city.travel=travel
			stream.staff(city)
			stream.folk.player=player
			var cell_id:=Vector2i(floori(b.center.x/60),floori(b.center.z/60))
			city._live[cell_id]=city._build(cell_id)
			for i in 12:stream.update(city,player.global_position)
			if not stream.active.has(b.key):
				print("门店未入选");quit(1);return
			stream.folk.choose(player.global_position)
			for i in 8:await physics_frame
			var tag:=OS.get_cmdline_user_args()[0]
			var n=b.root
			cam.current=true
			await snap(n,Vector3(0,1.64,-.57),Vector3(0,1.25,-6),tag)
			await snap(n,Vector3(-2.75,1.75,4.28),Vector3(0,2.2,-.9),tag+"外")
			if tag=="后":
				var h=n.get_node("便捷宾馆")
				player.life.data.enabled=true;player.life.data.cash=100
				player.global_position=h.to_global(Vector3(-1.36,.02,-1.61))
				await physics_frame
				player.ray.look_at(h.desk.global_position+Vector3.UP*.28)
				player._find_target()
				if player.target!=h.desk:
					print("前台射线未命中 ",player.target);quit(1);return
				player.target.use()
				print("玩家准星入住 ",player.life.data.get("hotel_card"),player.life.data.cash)
				if player.life.data.cash!=54:quit(1);return
				player.global_position=h.to_global(Vector3(-.54,2.96,-4.49))
				for i in 12:stream.update(city,player.global_position)
				var r:Dictionary=h.rooms[201]
				r.door.use()
				if not player.life.data.hotel_card.door:quit(1);return
				for i in 30:await physics_frame
				await snap(n,Vector3(-.41,4.69,-2.19),Vector3(-1.37,3.97,-.63),"客房")
				await snap(n,Vector3(-.3,4.55,-4.1),Vector3(-.3,4.37,-6.9),"楼梯")
			if tag=="后":
				player.global_position=n.to_global(Vector3(-1.32,.13,-1.73))
				n.get_node("便捷宾馆").desk.use()
				if player.life.data.has("hotel_card"):quit(1);return
				print("实景退卡通过")
			city.travel=null
			travel.day_night.free();travel.free()
			quit()
			return
	print("未找到宾馆")
	quit(1)
func snap(n:Node3D,at:Vector3,to:Vector3,title:String)->void:
	cam.look_at_from_position(n.to_global(at),n.to_global(to))
	cam.current=true
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	print("图片 ",title,root.get_texture().get_image().save_png("res://.godot/"+title+".png"))
	RenderingServer.render_loop_enabled=false
