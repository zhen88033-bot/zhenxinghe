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
		key(KEY_B)
		await create_timer(2.8).timeout
		check(travel.in_city,"自由探索 B 进校")
		school = travel.city.get_node("星河高级中学")
		g = school.get_node("球友")
		print("封面 → 自由探索 → B ",school.to_local(p.global_position))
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
		p.global_position = t*Vector3(0,0,Game.END[i]+4)
		await physics_frame
		await physics_frame
		check(not g.active,"走出场地")
	var saved := p.life.data.duplicate(true)
	p.life.restore({"life":saved})
	check(p.life.data.get("sports",{}).size()==6,"技能存档")
	print("技能 ",p.life.data.get("sports")," errors=",errors)
	quit(1 if errors else 0)
