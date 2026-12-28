extends "res://工具/商场测试.gd"
const Devices := preload("res://脚本/数码设备.gd")
const Book := preload("res://脚本/手机账.gd")

func run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"): return quit(2)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	var travel: Travel = ui.travel
	p = ui.player
	city = travel.city
	ui.day_night.running = false
	ui.day_night.hour = 14
	travel.arrange(true)
	stream = city._details.interiors
	await ticks(5)
	await put(stream.blocks[0].face,Vector3(4.35,.1,-9.6))
	await ticks(240)
	var folk = stream.folk
	var d: Dictionary = p.life.data
	d.enabled = true
	p.third_person = false
	var book := Book.of(d)
	check(Book.valid(book) and Devices.lenses(book).back()==4,"旧机")
	for b in stream.mall.shops.duplicate():
		if b.f or b.back or absf(b.x)>9+b.w: continue
		await put(b.face,Vector3(1,.14,-3.6))
		await ticks(55)
		print(b.title," ",folk.shops.keys())
		var models := Devices.PHONES if b.x<0 else Devices.PCS
		for i in 3:
			var id: String = models[i]
			var z := -2.95-i*.80
			await put(b.face,Vector3(1,.14,z),Vector3(.25,1.06,z))
			var words := hint()
			print(words)
			check(id in words,"瞄准"+id)
			if id not in words: continue
			use()
			check(folk.carry.get("device")==id,"拿货")
			hint()
			use()
			check(not folk.carry,"放回")
			hint()
			use()
			await put(b.face,Vector3(0,.14,-6.1),Vector3(0,1.5,-7.48))
			check("结账" in hint(),"对准店员"+hint())
			d.cash = 1
			use()
			check(d.cash==1 and not Devices.owned(book,id),"余额不足")
			d.cash = Devices.ITEMS[id][1]
			hint()
			use()
			check(d.cash==0 and not folk.carry and Devices.owned(book,id),"结账"+id)
		await put(b.face,Vector3(1,.14,-2.95),Vector3(.25,1.06,-2.95))
		hint()
		use()
		check(book.get(Devices.slot(models[0]))==models[0] and d.cash==0 and not folk.carry,"免费换回")
	check(book.get("devices",[]).size()==6 and Book.valid(bytes_to_var(var_to_bytes(book))),"六款随存档保留")
	check(not Book.valid(book.merged({"computer":"晴海"},true)),"拒绝错误分类")
	check(ui.phone.lenses().back()==5,"变焦")
	var img := Image.create(12,12,false,Image.FORMAT_RGB8)
	img.fill(Color.RED)
	ui.phone.big = ImageTexture.create_from_image(img)
	ui.phone._edit_photo("黑白")
	check(ui.phone.photos.size()>=1 and ui.phone.big.get_image().get_pixel(0,0).s<.05,"照片副本")
	print("数码测试 ",checks," 项，失败 ",fails)
	travel.arrange(false)
	unload_current_scene()
	await create_timer(.4).timeout
	quit(int(fails>0))
