extends Node3D
## 在城市的家里排演。由人生界面逐帧驱动，暂停期间不移动玩家或修改家具。
const Actor := preload("res://脚本/旅人.gd")
var baby := preload("res://脚本/小宝宝.gd").new()
var lens := Camera3D.new()
var light := OmniLight3D.new()
var adult: Actor
var role := ""
var rug := MeshInstance3D.new()
var hidden_nodes: Array[Node] = []
var previous: Camera3D

func start(life) -> void:
	name = "小时候"
	life.world.house.get_node("家").add_child(self)
	for node in life.hud.get_children() + life.family + [life.player]:
		if node != life and (node is CanvasItem or node is Node3D) and node.visible:
			hidden_nodes.append(node)
			node.hide()
	previous = get_viewport().get_camera_3d()
	add_child(lens)
	lens.near = .025
	lens.far = life.player.cam.far
	lens.make_current()
	add_child(light)
	light.light_color = Color("ffe4cb")
	light.light_energy = .84
	light.omni_range = 3.7
	add_child(baby)
	var s := Shaper.new()
	s.box(3.62,.001,2.11,6.04,.014,3.25,Shaper.CLOTH,Color("a24c3e"))
	s.box(3.67,.014,2.16,5.99,.016,3.2,Shaper.CLOTH,Color("f4c885"))
	s.box(3.7,.016,2.19,5.96,.018,3.17,Shaper.CLOTH,Color("ac5448"))
	for i in 16:
		for z in [2.26,3.1]:
			s.ell(Vector3(3.8+i*.137,.018,z),Vector3(.028,.002,.028),12,4,Shaper.CLOTH,Color("ffdb97"))
	rug.mesh = s.mesh()
	add_child(rug)

func finish() -> void:
	if is_instance_valid(previous): previous.make_current()
	for node in hidden_nodes:
		if is_instance_valid(node): node.show()
	hide()
	queue_free()

func cast_parent(who: String) -> void:
	if role == who: return
	if adult:
		adult.hide()
		adult.queue_free()
	role = who
	adult = Actor.new()
	adult.gear = false
	adult.long_hair = who in ["妈妈","奶奶"]
	adult.coat = Color("b0565a") if adult.long_hair else Color("4b5a6e")
	adult.hair = Color("aaa09a") if who in ["奶奶","爷爷"] else Color("36242a")
	add_child(adult)

func shot(at: Vector3, focus: Vector3, angle: float) -> void:
	lens.position = at
	lens.look_at(to_global(focus))
	lens.fov = angle

func play(book) -> void:
	cast_parent(book.who)
	var t: float = book.t
	var scene: String = book.scene
	var window := scene in ["看城市","灯火","相伴"]
	var voice := scene in ["叫人","应声"]
	var crying := smoothstep(.23,.47,t)*(1-smoothstep(1.5,2.8,t)) if scene == "摔倒" else 0.0
	var talk := smoothstep(.08,.24,t)*(1-smoothstep(1.1,1.6,t)) if scene == "应声" else 0.0
	rug.visible = not window
	baby.scale = Vector3.ONE*clampf(book.life.years()*.22+.78,.78,1.12)
	baby.pose(t,talk,crying)
	adult.pose(0,0,0,false,false)
	if window:
		balcony(scene,t)
	elif voice:
		first_word(scene,t)
	else:
		first_steps(book,t)

func balcony(scene: String, t: float) -> void:
	var lift := smoothstep(0,1.7,t) if scene == "看城市" else 1.0
	var reach := smoothstep(0,.85,t) if scene == "灯火" else 0.0
	var sway := .024*sin(2.3*t)
	light.position = Vector3(3.36,1.95,-1.32)
	adult.position = Vector3(4.11,0,-.79)
	adult.head.rotation = Vector3(-.3+.2*lift,.35+sway,.08)
	adult.bend(-.16*(1-lift))
	baby.position = Vector3(3.96+sway,.57+.34*lift,-1.1-.075*reach)
	baby.rotation.y = .7-.56*reach if scene != "相伴" else PI-.42
	baby.sit(.61)
	baby.face.rotation.y += .36*sin(t*1.6)
	baby.arms[0].rotation.x += 1.14*reach
	baby.elbows[0].rotation.x *= 1-reach
	baby.arms[1].rotation.x += .19*sin(t*5)
	# 一手托臀，一手护住肩背
	adult.reach(0,adult.to_local(baby.torso.global_position)+Vector3(-.035,-.062,.01))
	adult.reach(1,adult.to_local(baby.torso.global_position)+Vector3(.082,.131,.056))
	shot(Vector3(3.13+.21*lift,1.47+.16*lift,-.49+.19*lift),Vector3(4.03,1.02+.29*lift,-1.17),55)

func first_word(scene: String, t: float) -> void:
	light.position = Vector3(5.6,1.54,1.96)
	var reply := smoothstep(.65,1.24,t) if scene == "应声" else 0.0
	adult.position = Vector3(4.29,0,2.64)
	adult.rotation.y = -PI*.5
	adult.squat(1.41)
	adult.position.y += .018
	adult.bend(-.58-.12*reply)
	adult.head.rotation = Vector3(.19+.13*reply*sin(9*t),.14,.06)
	adult.expression(1-.68*reply)
	baby.position = Vector3(5.06,.018,2.64)
	baby.rotation.y = 1.2
	baby.sit(1)
	baby.face.rotation += Vector3(.21,.32,0)
	for i in 2:
		baby.arms[i].rotation.x += .46+reply*(.52+.36*sin(12*t+i))
		adult.reach(i,Vector3((i*2-1)*.175,.97+.06*reply,-.63-.12*reply))
	shot(Vector3(4.3+.52*reply,.65,1.66),Vector3(4.83-.07*reply,.474,2.66),45-3*reply)

func first_steps(book, t: float) -> void:
	var fall := smoothstep(.02,.39,t) if book.scene == "摔倒" else 0.0
	var soothe := smoothstep(.42,1.22,t) if book.scene == "摔倒" else 0.0
	var hug := smoothstep(.22,.84,t) if book.scene == "抱住" else 0.0
	var u := smoothstep(0,1,1-book.stride)
	var count: int = book.steps
	var progress := maxf(0,count-1+u)
	var swing := sin(PI*u)
	var rise := smoothstep(.8,1.98,t) if book.scene == "抱住" else 0.0
	var x := 5.52-.178*progress+.054*fall
	light.position = Vector3(5.46,1.74,1.9)
	adult.position = Vector3(lerpf(4.25,x-.56,soothe),0,2.65)
	adult.rotation.y = -PI*.5
	adult.squat(1.34+.13*soothe-.84*rise)
	adult.position.y += .018
	adult.bend(-.43-.33*soothe+.31*rise)
	adult.head.rotation.x = .06-.22*rise
	baby.position = Vector3(x-.216*hug,.018+.73*rise,2.65)
	baby.rotation.y = 1.33+.24*hug
	baby.torso.rotation.z = (.04*sin(5*t)+.1*swing*(1 if count%2 else -1))*(1-fall)
	baby.torso.position.y -= .021
	for i in 2:
		var moving := count>0 and (count-1)%2 == i
		var offset := .089*(2*u-1) if moving else .089*(1-2*u)
		if count == 1: offset = .089*u*(1 if moving else -1)
		baby.step(i,offset if count else 0,.068*swing if moving else 0)
		baby.arms[i].rotation = Vector3(.81+(.25 if moving else -.25)*swing+.47*hug,0,(i*2-1)*(.93-.53*hug))
	if fall>0 or rise>0: baby.sit(maxf(fall,rise*.62))
	baby.torso.rotation.x += .34*sin(PI*fall)-.18*hug
	baby.face.rotation.x += .18+.08*sin(PI*progress)
	for i in 2:
		var side := i*2-1
		var open := Vector3(side*.365,1.12,-.71)
		var target := adult.to_local(baby.torso.global_position)+Vector3(side*.102,.097+.025*sin(13*t),-.064)
		if rise>0 and i==0: target.y -= .147*rise
		adult.reach(i,open.lerp(target,maxf(hug,soothe)))
	var zoom := maxf(soothe,hug)
	shot(Vector3(4.96+.16*progress-.41*hug,.96+.46*rise,1.04+.44*zoom),
		Vector3(4.98-.067*progress+soothe*(x-5.14),.302-.1*soothe+.67*rise,2.65),52-6*zoom)
