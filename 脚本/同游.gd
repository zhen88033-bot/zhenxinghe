extends CanvasLayer
## 复用主场景，只给近处同伴创建旅人，不克隆玩家控制器、相机、背包或世界。
const Room := preload("res://脚本/同游房间.gd")
const Walker := preload("res://脚本/旅人.gd")
const Cover := preload("res://脚本/加载幕.gd")
var room := Room.new()
var actors := {}
var leaves: Array[Door] = []
var status := Label.new()
var prompt := Label.new()
var leaving := false
var started := false
@onready var travel: Travel = $"../远行"
@onready var player: Player = travel.player
@onready var day: DayNight = travel.day_night

func _ready() -> void:
	name = "同游"
	layer = 110
	day.running = false
	day.locked_time = true
	day.date = 20625
	day.preview = -1
	day.hour = 14
	$"../界面".settings.set_process(false)
	$"../界面".settings.stats.hide()
	player.life.endless(false)
	player.walk_speed = 2.6
	player.run_speed = 5.4
	player.jump_speed = 4.6
	player.life.data.enabled = false
	player.can_drive = false
	player.can_fly = false
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	for yard in [$"../东院",$"../西院"]:
		for node in yard.find_children("*","AnimatableBody3D",true,false):
			if node.get_script() == preload("res://脚本/门.gd") and leaves.size() < 255:
				leaves.append(node)
				room.doors.append(int(node.is_open))
	room.door_requested.connect(_open)
	room.corrected.connect(func(at: Vector3):
		player.global_position = at-travel.origin()
		player.velocity = Vector3.ZERO)
	for l in [status,prompt]:
		add_child(l)
		l.add_theme_color_override("font_outline_color",Color.BLACK)
		l.add_theme_constant_override("outline_size",6)
		l.add_theme_font_size_override("font_size",22)
	status.position = Vector2(30,24)
	status.text = "正在连接…　Esc 返回"
	prompt.set_anchors_preset(Control.PRESET_CENTER)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.offset_left = -320
	prompt.offset_right = 320
	prompt.offset_top = -16

func _pose() -> PackedFloat32Array:
	var at := travel.where()
	return PackedFloat32Array([at.x,at.y,at.z,wrapf(player.facing(),-PI,PI),player.cam.rotation.x,float(not player.is_on_floor())])

func _process(dt: float) -> void:
	if leaving or Cover.up(): return
	if not started:
		started = true
		var opts: Dictionary = get_tree().get_meta("room_options")
		get_tree().remove_meta("room_options")
		room.start(opts.host,opts.ip,opts.port,_pose())
	room.poll(_pose())
	if room.failure:
		leave(room.failure)
		return
	if not room.me: return
	player.set_physics_process(true)
	status.text = "%s #%d　·　%d/8　·　WASD 移动　Shift 跑　空格跳　V 视角　Esc 离开" % ["房主" if room.hosting else "同游",room.me,room.count]
	if not is_instance_valid(player.target): prompt.text = "·"
	elif player.target is Door and player.target in leaves: prompt.text = "E  "+player.target.prompt()
	else: prompt.text = "同游中仅可开关两院的门"
	if not room.hosting and room.count:
		for i in leaves.size():
			if leaves[i].is_open != bool(room.doors[i]): leaves[i].toggle(false)
	_animate(dt)

func _open(id: int, index: int) -> void:
	var door := leaves[index]
	if not door.is_inside_tree(): return
	var relative := Room.position_of(room.states[id])-travel.origin()
	if relative.distance_to(door.global_position) > 4: return
	door.toggle()
	for i in leaves.size(): room.doors[i] = int(leaves[i].is_open)

func _input(event: InputEvent) -> void:
	if leaving: return
	get_viewport().set_input_as_handled()
	if not started: return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: leave("已离开同游")
			KEY_E:
				if player.target is Door: room.request(leaves.find(player.target))
			KEY_SPACE, KEY_V:
				if room.me: player._unhandled_input(event)
	elif event is InputEventMouseMotion and room.me:
		player._unhandled_input(event)

func _spawn(id: int, at: Vector3) -> Dictionary:
	var body := Walker.new()
	body.name = "同伴%d"%id
	get_parent().add_child(body)
	body.global_position = at
	var tag := Label3D.new()
	tag.text = ("房主" if id == 1 else "旅人")+" #%d"%id
	tag.position.y = 2.12
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 42
	body.add_child(tag)
	return {"body":body,"phase":0.0,"yaw":0.0}

func _animate(dt: float) -> void:
	var visible_ids := {}
	var weight := 1.0-exp(-dt*16)
	for id in room.states:
		if id == room.me: continue
		var pose: PackedFloat32Array = room.states[id]
		var at := Room.position_of(pose)-travel.origin()
		if player.global_position.distance_squared_to(at) > Room.RANGE*Room.RANGE: continue
		visible_ids[id] = true
		if not actors.has(id): actors[id] = _spawn(id,at)
		var actor: Dictionary = actors[id]
		var body: Node3D = actor.body
		body.visible = player.cam.global_position.distance_to(at+Vector3.UP*1.5) > .55
		var delta := at-body.global_position
		if delta.length() > 6:
			body.global_position = at
			delta = Vector3.ZERO
		body.global_position += delta*weight
		var motion := Vector3(delta.x,0,delta.z)*weight/maxf(dt,.001)
		motion = motion.limit_length(5.4)
		actor.phase += dt*motion.length()*3
		actor.yaw = lerp_angle(actor.yaw,pose[3],weight)
		body.pose(actor.yaw,pose[4],actor.phase,pose[5]>0,false,false,false,false,Basis(Vector3.UP,-actor.yaw)*motion)
	for id in actors.keys():
		if not visible_ids.has(id):
			actors[id].body.queue_free()
			actors.erase(id)

func leave(reason: String) -> void:
	if leaving: return
	leaving = true
	room.close()
	get_tree().set_meta("room_notice",reason)
	get_tree().change_scene_to_file.call_deferred("res://场景/封面.tscn")

func _exit_tree() -> void:
	room.close()
