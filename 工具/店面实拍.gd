extends "res://工具/楼房截图.gd"
## 在真实城区里亲手用一遍沿街店铺，玩家自己的镜头，带准星提示：
##   DREAM_TEST=1 godot --path . --windowed --resolution 1280x720 --audio-driver Dummy --script res://工具/店面实拍.gd -- 段 0 2
## 图在 .godot/店面实拍，同时打印布置一家店和平时每帧各花多久。
const PLACES := {"烟酒茶行":1,"鲜花礼品":1,"牛肉面馆":1,"奶茶甜品":1,"美发沙龙":1,"洗衣干洗":1,"宠物用品":1,"手机维修":1,"茶叶专卖":1,"童装童鞋":1,"琴行舞蹈":1,"网红火锅":1}
var travel: Travel
var you: Player
var stream
var folk
var out := "res://.godot/店面实拍/"

func run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui := current_scene.get_node("界面")
	travel = ui.travel
	you = travel.player
	ui.day_night.running = false
	travel.arrange(true)
	travel.day_night.set_season(1)
	travel.day_night.preview = 2
	travel.day_night.hour = 12.0
	stream = travel.city._details.interiors
	folk = stream.folk
	you.life.data.cash = 500
	var args := OS.get_cmdline_user_args()
	var part := [int(args[1]),int(args[2])] if args.size()==3 else [0,1]
	var found := {}
	var spots := [Vector3(1200,0,-1300)]
	for kind in ["医院","小学","商场","菜市场"]:
		var list := travel.city.places.filter(func(p): return p.k==kind)
		list.sort_custom(func(a,b): return Vector2(a.x-1200,a.z+1300).length()<Vector2(b.x-1200,b.z+1300).length())
		for p in list.slice(0,3): spots.append(Vector3(p.get("gx",p.x),0,p.get("gz",p.z)))
	you.set_physics_process(false)
	for p in spots:
		await process_frame  # 隔一帧再跳，让上一片街区先释放；挤在同一帧里会撑爆着色器实例变量的名额
		travel.city.follow(travel.city.to_global(p))
		for cell in travel.city._details.live.values():
			if not cell or not cell.has_meta("bays"): continue
			for b in cell.get_meta("bays"):
				if PLACES.has(b.title) and not found.has(b.title) and stream.business(b.seed_id,b.index,12.0): found[b.title] = b.face
	you.set_physics_process(true)
	print("找到 ",found.keys())
	var n := 0
	for title in PLACES:
		n += 1
		if n%part[1]!=part[0] or not found.has(title): continue
		await visit(title,found[title])
	quit()

func rest(n: int) -> void: for i in n: await physics_frame

func visit(title: String,face: Transform3D) -> void:
	# 先落在门口等店搭好再进去：直接落进墙里会被挪到街上
	you.global_position = travel.city.global_transform*face*Vector3(0,0.14,1.6)
	travel._surround(true)
	await rest(40)
	you.global_position = travel.city.global_transform*face*Vector3(0.9,0.14,-2)
	stream.peak = 0
	var s := {}
	for i in 120:
		await physics_frame
		for q in folk.shops.values(): if q.b.face.origin.distance_to(face.origin)<0.5: s = q
		if s and folk.shops.size()>=folk.FULL: break
	if s.is_empty(): return print("没开张 ",title)
	var t := Time.get_ticks_usec()
	folk.close(s)
	folk.open(s.b)
	t = Time.get_ticks_usec()-t
	s = folk.shops[s.b.key]
	while s.todo:   # 布置分帧做，记最久的一件
		var one := Time.get_ticks_usec()
		s.todo.pop_front().call()
		t = maxi(t,Time.get_ticks_usec()-one)
	var tick := Time.get_ticks_usec()
	for i in 20: folk._physics_process(0.0001)
	print(title," 布置最久一帧 ",t," 微秒，平时每帧 ",(Time.get_ticks_usec()-tick)/20," 微秒，顾客 ",s.people.size())
	match s.b.layout:
		0,4,10:
			find(s,"拿起").use()
			await look(s,find(s,"结账"),Vector3(0,0.13,-5.4),title+"·结账")
		5,6,7,21:
			var c = find(s,"坐下")
			c.use()
			await rest(12)
			c.use()
			var i := 0
			while i<1500 and not "还剩" in c.prompt():
				await physics_frame
				i += 1
				if s.clerk.job.get("kind","")=="送" and s.clerk.path.size()==1 and i%8==0 and not s.has("shot"):
					s.shot = true
					await snap(s,s.clerk.node.global_position+Vector3.UP*1.2,title+"·上菜")
			await snap(s,s.orders.values()[0].dish.global_position,title+"·吃")
		9:
			var c = find(s,"坐下")
			c.use()
			await rest(10)
			c.use()
			you.third_person = true
			you.look_to(you._yaw+PI-0.7,-0.18)
			await rest(560)
			await snap(s,Vector3.ZERO,title+"·理发")
			you.third_person = false
		11: 
			for q in folk.shops[s.b.key].root.find_children("*","StaticBody3D",true,false): if q.has_method("use") and "样机" in q.prompt(): q.use()
			await look(s,find(s,"划一下"),Vector3(0,0.13,-2.6),title+"·样机")
		13:
			find(s,"扔进去").use()
			await rest(100)
			await look(s,find(s,"洗着呢"),Vector3(0.3,0.13,-3.4),title+"·洗衣")
		15:
			find(s,"摸摸猫").use()
			await look(s,find(s,"摸摸猫"),Vector3(0.2,0.13,0),title+"·摸猫")
		17: await look(s,find(s,"按 E4"),Vector3(0.1,0.13,0),title+"·弹琴")

func find(s: Dictionary,word: String):
	for q in s.root.find_children("*","StaticBody3D",true,false): if q.has_method("use") and word in q.prompt(): return q

func look(s: Dictionary,q: Node3D,from: Vector3,name: String) -> void:
	if q==null: return print("没有 ",name)
	if from.z==0: from.z = s.root.to_local(q.global_position).z
	you.global_position = s.root.to_global(from)
	await rest(4)
	await snap(s,q.global_position+Vector3.UP*(1.35 if q.get_parent() is Node3D and "结账" in q.prompt() else 0.35),name)

func snap(_s: Dictionary,target: Vector3,name: String) -> void:
	if target!=Vector3.ZERO:
		var d := target-you.cam.global_position
		you.look_to(atan2(-d.x,-d.z),atan2(d.y,Vector2(d.x,d.z).length()))
	await rest(6)
	for i in 8: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out+name+".png")
