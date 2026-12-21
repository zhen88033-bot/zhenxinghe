class_name Door
extends AnimatableBody3D
## 可以开关的门。把原点放在铰链上，调 open_angle 决定往哪边开、开多大。

@export var title := "门"
@export_range(-180, 180) var open_angle := 100.0
@export var is_open := false
@export var other_leaf: Door  ## 双扇门的另一扇

var _base := 0.0
var _t := 0.0
const BLOCK_MASK := 1 << 2 | 1 << 1  # 玩家，和停在门洞里的三轮车
const RETRY_SECONDS := 0.08
var _retry := 0.0
var _query: PhysicsShapeQueryParameters3D
@onready var _shape: CollisionShape3D = $形状

func _ready() -> void:
	_base = rotation.y
	_t = 1.0 if is_open else 0.0
	if is_open: _apply()
	_set_solid(not is_open)
	set_physics_process(false)

func prompt() -> String:
	return ("关上" if is_open else "打开") + title

func use() -> void:
	toggle()

func toggle(lead := true) -> void:
	is_open = not is_open
	_retry = 0.0
	set_physics_process(true)
	if lead:
		var s := get_node_or_null("声音") as AudioStreamPlayer3D
		if s:
			s.bus = "Doors"
			s.play()
		if other_leaf: other_leaf.toggle(false)

func _physics_process(dt: float) -> void:
	var to := 1.0 if is_open else 0.0
	if _t != to:
		# 转动前先关闭实体层，保留互动层，避免门扇推挤玩家。
		if _t == 0.0: _set_solid(false)
		_t = move_toward(_t, to, dt * 1.5)
		_apply()
		if _t != to: return
	if not is_open and not get_collision_layer_value(1):
		_retry -= dt
		if _retry > 0.0: return
		if _blocked():
			_retry = RETRY_SECONDS
			return
		_set_solid(true)
	set_physics_process(false)

func _blocked() -> bool:
	# 只在关到位时查询本扇门的实际范围，双扇门可分别恢复碰撞。
	if _query == null:
		_query = PhysicsShapeQueryParameters3D.new()
		_query.collision_mask = BLOCK_MASK
		_query.exclude = [get_rid()]
		_query.margin = 0.02
	_query.shape = _shape.shape
	_query.transform = _shape.global_transform
	return get_world_3d().direct_space_state.intersect_shape(_query, 8).any(func(h): return h.collider is Player or h.collider is Trike)

func _apply() -> void:
	rotation.y = _base + deg_to_rad(open_angle) * smoothstep(0.0, 1.0, _t)

func _set_solid(v: bool) -> void:
	if get_collision_layer_value(1) != v:
		set_collision_layer_value(1, v)

func restore_open(open: bool) -> void:
	is_open = open
	_t = 1.0 if open else 0.0
	_retry = 0.0
	_apply()
	_set_solid(false)
	# 关门时沿用门洞避让逻辑，避免把刚读档的玩家卡住。
	set_physics_process(not open)
	_physics_process(0.0)
