extends SceneTree
const Book := preload("res://脚本/供货链账.gd")
var failures := 0
var checks := 0
func check(ok:bool, what:String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)

func _initialize() -> void: run.call_deferred()
func run() -> void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui = current_scene.get_node("界面")
	var t = ui.travel
	var p = ui.player
	ui.day_night.running = false
	ui.day_night.date = DayNight.day_of(2026,9,14)
	ui.day_night.hour = 10.5
	ui.day_night.climate = Vector4.ZERO
	t.arrange(true)
	p.life.data.enabled = false
	var u = t.city.get_node("枕钢冶金联合厂")
	p.global_position = u.to_global(Vector3(0,.2,-18))
	await physics_frame
	var job = u.post
	check(ui.atlas.places.has(String(u.name)),"导航")
	check(u.spots.size()==8 and job.info().trade=="C10","工位")
	print("C10 ready ",u.transform)
	job._try()
	if "--photo" in OS.get_cmdline_user_args():
		for n in job.piece.order: job.piece.feed(n)
		var cam := Camera3D.new()
		u.add_child(cam)
		cam.current = true
		cam.fov = 68
		ui.visible = false
		t._surround(true)
		for i in 30: await physics_frame
		for v in [["全景",Vector3(-12,22,11),Vector3(0,10,-48),10.5],["炉前",Vector3(-23,2.4,-27),Vector3(-12,4,-46),20.3],["轧线",Vector3(26,3,-31),Vector3(15,2,-44),12.0]]:
			ui.day_night.hour = v[3]
			var target := 2 if v[0]=="炉前" else 5 if v[0]=="轧线" else 0
			while job.piece.stage<target:
				job.piece.value = .5
				job.piece.confirm(job.piece.stage)
			cam.position = v[1]
			cam.look_at(u.to_global(v[2]))
			for i in 18: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/C10"+v[0]+".png")
			print("C10 photo ",v[0])
		quit()
		return
	u.spots[0].use()
	check(job.piece.stage==0,"远处不能操作")
	for end in [6,7]:
		if end==7:
			job.locker()
			check(job.duty,"穿工服")
			job._start(u.next_piece())
		if end==7:
			check(Book.deposit(p.life,"b4","magnetite",2,"ore:test",job.today()*24) and Book.receive_ore(p.life,"magnetite",job.today()*24),"北山来矿签收")
		var batch = job.piece
		for n in batch.order:
			p.global_position = u.bins.docks[n].global_position+Vector3(0,0,-1.3)
			u.bins.docks[n].use()
		check(batch.charge==3,"三仓给料")
		for i in 6:
			p.global_position = u.to_global(Vector3(u.X[i],.14,-34.6))
			u.spots[i+1].use()
			u.spots[i].use()
			check(batch.stage==i,"乱序或错过绿区")
			if i==3:
				check(batch.moving,"手动启动")
				u.spots[i].use()
				check(not batch.moving and batch.stage==3,"过早制动不能交件")
				u.spots[i].use()
			batch.tick(.5/(.45+.045*i))
			u.spots[i].use()
			check(batch.stage==i+1,"工序 "+str(i))
		p.global_position = u.to_global(Vector3(u.X[end],.14,-34.6))
		if end==7: check(Book.available(p.life,"c10","magnetite")==1,"完成工序前不扣矿")
		u.spots[end].use()
		if end==7:
			check(Book.available(p.life,"c10","magnetite")==0 and Book.totals(p.life,"c10","magnetite").used==1,"成品入库同步消耗一箱北山矿")
		check(job.piece==null and job.row().on and job.row().owed>0,"记件录用")
		var leg := "steel_machine" if end==6 else "steel_build"
		var row: Array = Book.LEGS[leg]
		var h: int = job.today()*24+11
		var id := Book.reserve(p.life,leg,1,"test:"+leg,h)
		check(id>0 and Book.loaded(p.life,id) and Book.depart(p.life,id,h,h+1),"装车")
		check(Book.arrive(p.life,id,row[1],h+1) and Book.accept(p.life,id,row[1],h+1),"验收")
		check(not Book.accept(p.life,id,row[1],h+1) and Book.available(p.life,row[1],row[2])==1,"防重复")
	job._start(u.next_piece())
	job.leave()
	check(job.row().count==2 and job.piece==null and not job.duty,"离岗不结算")
	check(Book.valid(Book.data(p.life)) and preload("res://脚本/行业账.gd").valid(p.life.data.trade),"存档")
	print("C10 checks=",checks," failures=",failures)
	quit(int(failures>0))
