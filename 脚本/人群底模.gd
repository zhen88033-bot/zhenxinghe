extends VisibleOnScreenNotifier3D
## 视野里的行人、乘客和骑手共用旅人的骨架。动作来自各自原有的关节。
const Actor := preload("res://脚本/旅人.gd")
var actor: Actor
var limbs: Array[MeshInstance3D]
var outfit: Dictionary
var cycle: Node3D
var cutoff: float
var umbrella: MeshInstance3D
var meshes: Array[Node] = []
var fade := 0.0

static func bind_to(parent: Node3D, parts: Dictionary, joints: Array[MeshInstance3D], distance: float, bike_body: Node3D = null) -> void:
	var view := new()
	view.name = "人群底模"
	view.aabb = AABB(Vector3(-1,-.6,-1),Vector3(2,2.9,2))
	view.limbs = joints
	view.cycle = bike_body
	view.cutoff = distance
	view.outfit = parts
	view.set_process(false)
	view.screen_entered.connect(view.set_process.bind(true))
	view.screen_exited.connect(view.set_process.bind(false))
	parent.add_child(view)

func change(parts: Dictionary) -> void:
	if actor:
		actor.free()
		actor = null
		meshes.clear()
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
	actor.long_hair = not outfit.male
	add_child(actor)
	if outfit.extras:
		actor._part(actor.body,outfit.extras)
	meshes = actor.find_children("*","MeshInstance3D",true,false)
	fade = -1
	for m in meshes:
		m.visibility_range_end = cutoff
		if get_parent() is MeshInstance3D and get_parent().cast_shadow == 0: m.cast_shadow = 0

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cutoff and cam and cam.global_position.distance_squared_to(global_position)>cutoff*cutoff: return
	if not actor: build()
	var transparency: float = get_parent().transparency if get_parent() is MeshInstance3D else 0.0
	if fade != transparency:
		fade = transparency
		for m in meshes: m.transparency = fade
	if cycle:
		actor.position.z = limbs[1].position.z
		actor.bend(cycle.rotation.x)
		if cycle.rotation.x < -.4: actor.head.rotation.x = -cycle.rotation.x*.7
	for i in 2:
		var arm := limbs[i*2]
		var elbow: Transform3D = arm.transform * arm.get_child(0).transform
		actor.arms[i].position = (arm.position+elbow.origin)*.5-actor.position
		actor.hands[i].position = elbow * Vector3(0,-.26,0)-actor.position
		if cycle:
			# 骑行时肘部向下、向外弯，手掌贴车把。
			actor.arms[i].position += Vector3((i*2-1)*.04,-.10,.04)
			if cycle.rotation.x < -.4: actor.hands[i].position.y -= .045
		if i == 0 and umbrella and umbrella.visible and not get_parent().fall:
			actor.hands[i].position = Vector3(-.226,.96,-.32)
		var leg := limbs[i*2+1]
		actor.legs[i].transform = leg.transform
		actor.legs[i].position -= actor.position
		actor.knees[i].transform = leg.get_child(0).transform
		actor.boots[i].transform = leg.get_child(0).get_child(0).transform
	var time := Time.get_ticks_msec()*.001 + int(outfit.seed)%113
	actor.expression(smoothstep(0,.085,absf(fposmod(time,3.83)-.15)))
