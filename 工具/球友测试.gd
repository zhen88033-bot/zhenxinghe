extends SceneTree
## DREAM_TEST=1，XDG_DATA_HOME 或 APPDATA 指向 .godot/test/ 下，--headless --fixed-fps 60
const Game := preload("res://脚本/球友.gd")
var g: Game
var p: Player
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, note: String) -> void:
	if not condition:
		errors += 1
		push_error(note)

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e)
	e.pressed = false
	root.push_input(e)

func run() -> void:
	if OS.get_environment("DREAM_TEST")!="1" or not OS.get_user_data_dir().replace("\\","/").contains("/.godot/test/"):
		quit(2)
		return
	var school: Node3D
	if "local" in OS.get_cmdline_user_args():
		school = Node3D.new()
		root.add_child(school)
		p = load("res://场景/玩家.tscn").instantiate()
		root.add_child(p)
		g = Game.new()
		school.add_child(g)
		g.player = p
	else:
		change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
		await scene_changed
		for b in current_scene.get_children():
			if b is Button and b.text=="自由探索": b.pressed.emit()
		await scene_changed
		await physics_frame
		var travel: Travel = current_scene.get_node("远行")
		p = travel.player
		while preload("res://脚本/加载幕.gd").up() or p.locked: await process_frame
		await process_frame
		key(KEY_B)
		await create_timer(2.8).timeout
		for frame in 180:
			if travel.in_city and not p.locked: break
			await physics_frame
		check(travel.in_city,"自由探索 B 进校")
		check(travel.city.get_node("星河高级中学").to_local(p.global_position).distance_to(Vector3(218,0,-14))<1,"校门落点")
		school = travel.city.get_node("星河高级中学")
		g = school.get_node("球友")
		print("封面 → 自由探索 → B ",school.to_local(p.global_position))
		var space := school.get_world_3d().direct_space_state
		for z in [196,212]:
			for offset in [0,5]:
				var ray := PhysicsRayQueryParameters3D.create(school.to_global(Vector3(135,.96,z+offset)),school.to_global(Vector3(137,.96,z+offset)))
				check(space.intersect_ray(ray).is_empty()==(offset==5),"球网实体及侧方通道 %d / %d"%[z,offset])
	p.set_physics_process(false)
	for i in 6:
		var z: float = [-27.,-5.,8.,1.9,5.7,12.35][i]
		var turn := PI/2 if i in [2,4,5] else 0.
		# 球门类从本方半场加入，随后沿纵轴走近目标。
		var t := school.global_transform*Transform3D(Basis(Vector3.UP,turn),Game.CENTERS[i])
		p.global_position = t*Vector3(0,0,absf(z))
		p.cam.global_basis = t.basis
		await physics_frame
		await physics_frame
		key(KEY_BRACKETRIGHT)
		check(g.active and g.kind==i,"进入 "+Game.NAMES[i])
		if not g.active: continue
		if i<2: p.global_position = t*Vector3(0,0,z)
		await physics_frame
		var start: Vector3 = g.bots[0].node.position
		var from := g.ball.position
		key(KEY_PERIOD if i<2 else KEY_COMMA)
		var moved := false
		var npc := false
		for frame in 360:
			await physics_frame
			moved = moved or from.distance_to(g.ball.position)>.65
			npc = npc or start.distance_to(g.bots[0].node.position)>.03
			if g.pause>0: break
		print(Game.NAMES[i]," 轨迹=",moved," NPC=",npc," ",g.status," ",g.score," 回合=",g.rally)
		check(moved and npc and g.score.max()>0,Game.NAMES[i]+" 球路和判分")
		if i>=2: check(g.rally>=2,"陪打回球 "+Game.NAMES[i])
		key(KEY_BACKSPACE)
		check(not g.active and not p.locked,"离场")
		await physics_frame
		key(KEY_BRACKETLEFT)
		check(g.active and g.practice,"陪练")
		if "local" in OS.get_cmdline_user_args() and g.active: details(i)
		p.global_position = t*Vector3(0,0,Game.END[i]+4)
		await physics_frame
		await physics_frame
		check(not g.active,"走出场地")
	var saved := p.life.data.duplicate(true)
	check(p.life.valid(saved),"技能入档校验")
	var broken := saved.duplicate(true)
	broken.sports = {"网球":101}
	check(not p.life.valid(broken),"拒收越界技能")
	p.life.restore({"life":saved})
	check(p.life.data.get("sports",{}).size()==6,"技能存档")
	print("技能 ",p.life.data.get("sports")," errors=",errors)
	if current_scene:
		unload_current_scene()
		for i in 30: await process_frame
	quit(1 if errors else 0)

# 隔离模式额外重放短暂而难以稳定复现的触球窗口。
func details(i: int) -> void:
	var before := errors
	if i<=1:
		key(KEY_COMMA)
		for tick in 50:
			if g.holder==2: break
			g._physics_process(1./60)
		check(g.holder==2,"队友接到传球")
		key(KEY_COMMA)
		for tick in 50:
			if g.holder==0: break
			g._physics_process(1./60)
		check(g.holder==0,"回传")
		g.holder = 1 if i==0 else -1
		g.rebound = i==1
		g.ball.position = g._here()+Vector3(0,1,-.6)
		key(KEY_SLASH)
		check(g.holder==0,"抢断或篮板")
	elif i==2:
		g.holder = -1
		g.last = 1
		g.ball.position = g._here()+Vector3(0,1.3,-.4)
		for code in [KEY_COMMA,KEY_PERIOD]:
			key(code)
			for tick in 100:
				g._physics_process(1./60)
				if g.v.y<0 and g._contact(0): break
		key(KEY_SLASH)
		check(g.touches==3 and g.v.z< -5,"三触扣球")
	elif i==3:
		key(KEY_SLASH)
		var first := false
		for tick in 75:
			g._physics_process(1./60)
			if g.bounces==0 and g.ball.position.z>0: first = true
			if g.bounces==1: break
		check(first and g.ball.position.z<0 and g.v.x>1,"双侧落台与侧旋")
	elif i==4:
		key(KEY_PERIOD)
		var speed := absf(g.v.z)
		for tick in 20: g._physics_process(1./60)
		check(absf(g.v.z)<speed*.7,"羽球阻力")
	else:
		p.cam.rotate_y(.91)
		for n in 2:
			key(KEY_COMMA)
			for tick in 110:
				g._physics_process(1./60)
				if g.pause>0: break
			if n==0:
				check(g.faults==1 and g.score==[0,0],"第一发失误")
				for tick in 65: g._physics_process(1./60)
		check(g.score==[0,1],"双误失分")
	print("细项 ",Game.NAMES[i]," ",g.status," failures=",errors-before)
