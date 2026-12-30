extends Node3D
## 会自己走两步的人：跟车的队友、从火边扶出来的人、丢了猫的老人。坐标是消防站里的，脚下踩着真地面，前头有东西就绕。
const Actor := preload("res://脚本/旅人.gd")
var actor := Actor.new()
var solid: StaticBody3D
var phase := 0.0
var _side := 1.0
var _turned := 0.0

func dress(look: Dictionary) -> void:
	actor.gear = false
	actor.look = look
	add_child(actor)
	solid = preload("res://脚本/沿街居民.gd").pedestrian_body(self)
	visibility_changed.connect(_solid)
	tree_entered.connect(_solid)
	_solid()
	if is_inside_tree(): _ready()

func _solid() -> void:
	solid.collision_layer = DriveVehicle.CROWD_MASK if is_visible_in_tree() and not _aboard() else 0

func _aboard() -> bool: return false

func _ready() -> void:
	for g: Node in actor.find_children("*","GeometryInstance3D",true,false): g.visibility_range_end = 90

func ray(a: Vector3, b: Vector3) -> Dictionary:
	var home: Node3D = get_parent()
	var query := PhysicsRayQueryParameters3D.create(home.to_global(a),home.to_global(b),1|DriveVehicle.CROWD_MASK,[solid.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)

## 踩到地上
func settle() -> void:
	var hit := ray(position+Vector3.UP*1.2,position+Vector3.DOWN*2.5)
	if hit: position.y = get_parent().to_local(hit.position).y

func _clear(way: Vector3) -> bool:
	for y: float in [0.5,1.4]: if ray(position+Vector3.UP*y,position+Vector3.UP*y+way*0.95): return false
	return true

## 朝 to 走一步，到了返回真
func go(to: Vector3, pace: float, dt: float, near := 0.25, weak := false) -> bool:
	var d := Vector3(to.x-position.x,0,to.z-position.z)
	if d.length()<near: return true
	var way := d.normalized()
	_turned -= dt
	if not _clear(way):   # 挡住了，往一边偏着走，两边都试
		var found := false
		for k in 10:
			var turn := (0.35+0.35*int(k/2.0))*(_side if k%2==0 else -_side)
			if _clear(way.rotated(Vector3.UP,turn)):
				if k%2 and _turned<=0:
					_side = -_side
					_turned = 1.5
				way = way.rotated(Vector3.UP,turn)
				found = true
				break
		if not found:
			stand(atan2(-way.x,-way.z))
			return false
	position += way*minf(pace*dt,d.length())
	settle()
	phase += dt*pace*3.2
	actor.position = Vector3.ZERO
	actor.pose(atan2(-way.x,-way.z),0,phase,false,false,false,weak,false,Vector3(0,0,-pace))
	return false

func stand(yaw: float) -> void:
	actor.position = Vector3.ZERO
	actor.pose(yaw,0,0,false,false)

func face(at: Vector3) -> float: return atan2(position.x-at.x,position.z-at.z)
