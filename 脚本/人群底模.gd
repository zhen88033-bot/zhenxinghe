extends VisibleOnScreenNotifier3D
## 视野里的行人、乘客和骑手共用旅人的骨架。动作来自各自原有的关节。
## 一副骨架近二十个节点。走出画面、走远了就从场景里摘下来留着，再看见时装回去；都挂着的话，玩得越久攒得越多，越来越卡。
const Actor := preload("res://脚本/旅人.gd")
var actor: Actor
var limbs: Array[MeshInstance3D]
var prepare_pose: Callable  # 街上行人的步相一直走，骨架来取姿势时再解手脚关节
var outfit: Dictionary
var cycle: Node3D
var crash: Callable  # 摔车时，在正常骑姿的基础上解算离座动作
var helmet: MeshInstance3D   # 骑车的头盔，人装出来以后挂到头上
var grip := Vector3.ZERO     # 右边车把握手的地方，左边对称
var cutoff: float
var umbrella: MeshInstance3D
var meshes: Array[Node] = []
var fade := 0.0
const KEEP := 30.0    # 画面外这么近的先留着，影子还照得进画面，转头也不用现装
var away := false     # 不在画面里
var bare := false     # 远处不描边：线早就细得看不见，可每个顶点还要再算一遍
static var _plain := {}  # 材质 -> 不带描边的那份
var _cast := 1        # 摘下来时投不投影子

static func bind_to(parent: Node3D, parts: Dictionary, joints: Array[MeshInstance3D], distance: float, bike_body: Node3D = null) -> VisibleOnScreenNotifier3D:
	var view := new()
	view.name = "人群底模"
	view.aabb = AABB(Vector3(-1,-.6,-1),Vector3(2,2.9,2))
	view.limbs = joints
	view.cycle = bike_body
	view.cutoff = distance
	view.outfit = parts
	view.set_process(false)
	view.screen_entered.connect(view._seen.bind(true))
	view.screen_exited.connect(view._seen.bind(false))
	parent.add_child(view)
	return view

func _seen(on: bool) -> void:
	away = not on
	_gap = 1
	set_process(on or _worn())   # 画面外还挂着骨架的，等走远了再摘

func _worn() -> bool: return actor != null and actor.get_parent() == self

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE: away = true
	elif what == NOTIFICATION_PREDELETE and is_instance_valid(actor) and not actor.get_parent(): actor.free()

func _take_off() -> void:
	if not _worn(): return
	if get_parent() is MeshInstance3D: _cast = get_parent().cast_shadow
	remove_child(actor)

func _put_on() -> void:
	add_child(actor)
	if get_parent() is MeshInstance3D and get_parent().cast_shadow != _cast:
		for m in meshes: m.cast_shadow = get_parent().cast_shadow

func change(parts: Dictionary) -> void:
	if actor:
		actor.free()
		actor = null
		meshes.clear()
		bare = false
	outfit = parts
	for i in [0,2]: limbs[i].position.x = (i-1)*parts.shoulder

func build() -> void:
	actor = Actor.new()
	actor.gear = false
	actor.look = outfit.look
	actor.coat = outfit.coat
	actor.pants = outfit.pants
	actor.hair = outfit.hair
	actor.skin_tone = outfit.tone
	actor.male = outfit.male
	actor.style = outfit.style
	actor.school = outfit.get("school","")
	actor.long_hair = not outfit.male
	add_child(actor)
	if outfit.extras:
		var bag := actor._part(actor.body,outfit.extras)
		if actor.school: bag.scale = Vector3(1.05,1,1.13)   # 校服外套比 T 恤厚，背带往外让一点
	if helmet: actor.suit.crown(helmet)
	meshes = actor.find_children("*","MeshInstance3D",true,false)
	fade = -1
	for m in meshes:
		m.visibility_range_end = cutoff
		if get_parent() is MeshInstance3D and get_parent().cast_shadow == 0: m.cast_shadow = 0

const Pace := preload("res://脚本/稳帧.gd")
var _gap := 1             # 隔几帧看一次
func _process(_dt: float) -> void:
	if _gap>1 and (Engine.get_process_frames()+get_instance_id())%_gap: return
	_gap = 1
	var cam := get_viewport().get_camera_3d()
	var far := cam.global_position.distance_to(global_position) if cam else 0.0
	if away:
		_gap = 15
		if far<KEEP and is_visible_in_tree(): return
		_take_off()
		set_process(false)
		_gap = 1
		return
	if cutoff and far>cutoff:
		if far>cutoff+5: _take_off()
		if Pace.thrifty: _gap = 8
		return
	var fresh := not _worn()
	if not actor: build()
	elif fresh: _put_on()
	if bare!=(far>(30.0 if bare else 34.0)): _line(bare)
	act(fresh)

func _line(on: bool) -> void:
	bare = not on
	for m in meshes:
		if not is_instance_valid(m) or not m.mesh: continue
		for i in m.mesh.get_surface_count():
			if on:
				m.set_surface_override_material(i,m.get_meta("描边%d" % i) if m.has_meta("描边%d" % i) else null)
				continue
			var own: Material = m.get_surface_override_material(i)
			var paint: Material = m.get_active_material(i)
			if own: m.set_meta("描边%d" % i,own)
			if not paint or not paint.next_pass: continue
			if not _plain.has(paint):
				if _plain.size()>256: _plain.clear()
				_plain[paint] = paint.duplicate()
				_plain[paint].next_pass = null
			m.set_surface_override_material(i,_plain[paint])

## 定格取样、刚装回来的模型立即摆好。平常只在底模要读这些关节的帧同步，透明度照常跟。
func act(force := true) -> void:
	var transparency: float = get_parent().transparency if get_parent() is MeshInstance3D else 0.0
	if fade != transparency:
		fade = transparency
		for m in meshes: m.transparency = fade
	if not force and not actor.suit.pose_due(): return
	if prepare_pose: prepare_pose.call()
	var at := actor.position
	if cycle:
		at.z = limbs[1].position.z
		if at != actor.position: actor.position = at
		var lean := cycle.rotation.x
		if actor.body.rotation.x != lean: actor.bend(lean)
		if lean < -.3 and actor.head.rotation.x != -lean*.7: actor.head.rotation.x = -lean*.7
		actor.suit.grips = [grip*Vector3(-1,1,1)-at,grip-at]
	for i in 2:
		var arm := limbs[i*2]
		var elbow: Transform3D = arm.transform * arm.get_child(0).transform
		var upper := (arm.position+elbow.origin)*.5-at
		if cycle:
			# 骑行时肘部向下、向外弯，手掌贴车把。
			upper += Vector3((i*2-1)*.04,-.10,.04)
		actor.arms[i].position = upper
		if i == 0 and umbrella and umbrella.visible and not get_parent().fall:
			actor.hands[i].position = Vector3(-.226,.96,-.32)
		else: actor.hands[i].position = elbow * Vector3(0,-.26,0)-at
		var leg := limbs[i*2+1]
		var thigh := leg.transform
		thigh.origin -= at
		actor.legs[i].transform = thigh
		var knee := leg.get_child(0) as Node3D
		actor.knees[i].transform = knee.transform
		actor.boots[i].transform = knee.get_child(0).transform
	if crash: crash.call()
	var time := Time.get_ticks_msec()*.001 + int(outfit.seed)%113
	actor.expression(smoothstep(0,.085,absf(fposmod(time,3.83)-.15)))
