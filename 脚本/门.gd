class_name Door
extends AnimatableBody3D
## 可以开关的门。把原点放在铰链上，调 open_angle 决定往哪边开、开多大。

@export var title := "门"
@export_range(-180, 180) var open_angle := 100.0
@export var is_open := false
@export var other_leaf: Door  ## 双扇门的另一扇

var _base := 0.0
var _t := 0.0

func _ready() -> void:
	_base = rotation.y
	_t = 1.0 if is_open else 0.0
	_apply()
	_set_solid(not is_open)
	set_physics_process(false)

func prompt() -> String:
	return ("关上" if is_open else "打开") + title

func use() -> void:
	toggle()

func toggle(lead := true) -> void:
	is_open = not is_open
	set_physics_process(true)
	if lead:
		var s := get_node_or_null("声音") as AudioStreamPlayer3D
		if s: s.play()
		if other_leaf: other_leaf.toggle(false)

func _physics_process(dt: float) -> void:
	var to := 1.0 if is_open else 0.0
	if _t != to:
		_t = move_toward(_t, to, dt * 1.5)
		_apply()
	if _t > 0.1 and get_collision_layer_value(1): _set_solid(false)
	elif _t == 0.0 and not get_collision_layer_value(1):
		# 有人站在门洞里时先不挡，免得把人卡住
		var p := get_tree().get_first_node_in_group("玩家") as Node3D
		if p == null or absf(to_local(p.global_position).z) > 0.36: _set_solid(true)
	# 门停稳后休眠。若玩家挡住门洞，继续检查到碰撞恢复。
	if _t == to and (is_open or get_collision_layer_value(1)):
		set_physics_process(false)

func _apply() -> void:
	rotation.y = _base + deg_to_rad(open_angle) * smoothstep(0.0, 1.0, _t)

func _set_solid(v: bool) -> void:
	set_collision_layer_value(1, v)
