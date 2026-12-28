extends "res://工具/物流测试.gd"
const OUT := "C:/枕星河-Dot-G实拍/新玩法/"
func run() -> void:
	seed(7)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await frames(8)
	ui = current_scene.get_node("界面")
	travel = ui.travel
	p = travel.player
	f = ui.freight
	ui.day_night.running = false
	travel.day_night.hour = 10.2
	travel.day_night.set_season(1)
	travel.day_night.climate = Vector4.ZERO
	travel.arrange(true)
	p.life.data.enabled = true
	f.auto = false
	p.global_position = f.post.global_position+Vector3.UP*.25
	await frames(12)
	f.book.parcels.clear()
	f.ask_keeper()
	if f.errand:
		var yes := false
		var at: Vector3 = f._errand_at(f.errand.to)
		for i in 12:
			p.global_position = f.street.to_global(at+Vector3(cos(TAU*i/12),.2,sin(TAU*i/12))*1.9)
			p.velocity = Vector3.ZERO
			travel._surround(true)
			await frames(8)
			aim(f.street.to_global(at+Vector3.UP*.9))
			await frames(8)
			if p.target and p.target.prompt().contains("把快递交给"):
				yes = true
				break
		if yes:
			check(await until(func(): return f.receiver_ready,6),"收件人实际在签收点")
			p.cam.current = true
			ui.show()
			if is_instance_valid(f.receiver): aim(f.receiver.global_position+Vector3.UP*1.0)
			for i in 20: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(OUT+"G1-邮政收件人走到签收处.jpg",.94)
			print("实际截图 G1-邮政收件人走到签收处")
		f.ask_keeper()
	var staff = ui.phone.city.crews["地铁站务员"]
	p.global_position = staff.global_position
	travel._surround(true)
	await frames(12)
	staff.post._try()
	if staff.post.piece:
		var task = staff.post.piece
		task.kind = 1
		ui.metro.enter("星华广场")
		if ui.metro.car:
			task.clear()
			task.place()
			ui.metro.car.camera.position.x = 5.9
			ui.metro.car.camera.position.z = 16.9
			ui.show()
			for i in 28: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(OUT+"G4-站务搀扶老人.jpg",.94)
			print("实际截图 G4-站务搀扶老人")
			ui.metro.leave()
		staff.post.reset()
	quit(0)
