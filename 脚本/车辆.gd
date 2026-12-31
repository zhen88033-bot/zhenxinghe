class_name DriveVehicle
extends CharacterBody3D
## 车头朝 +X。以轮心位置计算轴距、轮距和轮径，前轮可装在转向节点下。
@export var model := "三轮车"
@export var grip := 4.0
@export var braking := 9.0
@export var acceleration := 2.8
@export var lamp_position := Vector3(1.24, 0.97, 0)
@export var max_speed := 11.0  ## 前进极速，米/秒
@export var back_speed := 2.2  ## 倒车
@export var chase := 0.0  ## 车身长的，第三人称镜头再往后退多少
const MAX_STEER := 0.7
const REVERSE_DELAY := 0.25
const ROAD_MASK := 1 << 4
const CROWD_MASK := 1 << 6  ## 街上的车、行人和路边物件：挡人挡车，不挡镜头
const MOVING := "会动的大件"  ## 公交、街车的碰撞体都进这个组，会自己开过来压住车
const GLANCE := 0.77  ## 车头和墙的夹角小于五十度算斜着蹭，顺着墙滑；再正就是撞停
const MAX_SUSPENSION_GAP := 0.04
const MAX_DOWNHILL_GRADE := 0.5
var front: float
var rear: float
var track: float
var radius: float
var wheels: Array[Node3D] = []
var initial_transform: Transform3D

var rider: Player
var fuel := 100.0
var condition := 100.0
var damage_fx

func impact_damage(loss: float) -> void:
	if loss <= 0 or condition <= 0: return
	condition = maxf(0,condition-loss)
	if damage_fx: damage_fx.hit()

var pedal := false
var basement_ground: StaticBody3D

var _level: Transform3D  # 平地上碰撞盒的位置
var _life_synced := Vector2(-1,-1)

func service() -> void:
	fuel = 100
	condition = 100
	if damage_fx: damage_fx.restore(-1)
	if rider and _sound.stream and not _sound.playing: _sound.play()
	_push_life(_life_state())

## 开着生存玩法时，自家车的油量、车况同步到生活面板的车队记录；共享车不进车队。
func _life_state() -> Dictionary:
	if rider and rider.life.data.enabled and not self is SkyFalcon and not model.begins_with("共享"):
		return rider.life.vehicle(model)
	return {}

## 车上的数为准；商业街改过车队记录（加油、维修）时才读回来。
func _pull_life(state: Dictionary) -> void:
	if not state: return
	var saved := Vector2(state.fuel,state.condition)
	if _life_synced.x >= 0 and saved != _life_synced:
		fuel = state.fuel
		condition = state.condition
	_push_life(state)

func _push_life(state: Dictionary) -> void:
	if not state: return
	state.fuel = fuel
	state.condition = condition
	_life_synced = Vector2(fuel,condition)

var speed := 0.0  ## 往前为正
var _skid := Vector3.ZERO
var _spin := 0.0

func tonnes() -> float:
	if wheels.size()<4: return 0.32
	match model:
		"楔形铲车": return 6.5
		"装载机","推土机","公交车","消防车","自卸车": return 12.0
		"货车","自营货车","卡车","重卡","牵引车": return 7.5
		"越野","皮卡","面包","救护车": return 2.3
	return 1.5

func recoil(normal: Vector3, loss: float, point: Vector3) -> void:
	var arm := point-global_position
	_spin = clampf(arm.cross(normal).y*loss*.12,-2.5,2.5)
	_skid = global_basis.z*clampf(normal.dot(global_basis.z)*loss,-8,8)
var steer := 0.0  ## 往左为正，弧度
var _steer_input := 0.0
var _reverse_wait := 0.0
var lamp := false: set = set_lamp
var muffle := 0.0    ## 坐在关着窗的车里，发动机声压低多少分贝
var near_side := -1.0  ## 下车先看哪边，-1 左 1 右
var _fall := 0.0
var _touch := Vector3.ZERO  # 上一步蹭着的墙面朝外的方向，没蹭着是零
var _pressed: Array[RID] = []  # 压进车身里的公交、街车
var _pressed_time := 0.0
var _loose := 0.0  # 压着的东西松开多久了
var _exit := Vector3.INF
var _light: SpotLight3D
var _probe := PhysicsShapeQueryParameters3D.new()
@onready var _frame: Node3D = $车架
@onready var _shape: CollisionShape3D = $形状
@onready var _sound: AudioStreamPlayer3D = $声音

func _ready() -> void:
	add_to_group("自驾车")
	collision_mask |= CROWD_MASK
	_sound.bus = "Trike"
	initial_transform = transform
	_level = _shape.transform
	for wheel in _frame.find_children("*轮", "MeshInstance3D", true, false):
		wheels.append(wheel)
		var hub: Vector3 = wheel.position if wheel.get_parent() == _frame else wheel.get_parent().transform * wheel.position
		front = maxf(front, hub.x)
		rear = minf(rear, hub.x)
		track = maxf(track, absf(hub.z))
		radius = hub.y
	var b := BoxShape3D.new()
	b.size = _shape.shape.size - Vector3.ONE * 0.04
	_probe.shape = b
	_probe.collision_mask = collision_mask
	_probe.exclude = [get_rid()]
	set_lamp(false)

# 坡度由轮子采样处理，碰撞盒跟着车身仰俯，避免车头把上坡当成墙。
func set_terrain(village: StaticBody3D, wild: StaticBody3D, roads: StaticBody3D) -> void:
	add_collision_exception_with(village)
	add_collision_exception_with(wild)
	add_collision_exception_with(roads)
	_probe.exclude = [get_rid(), village.get_rid(), wild.get_rid(), roads.get_rid()]

func prompt() -> String:
	return ("骑" if wheels.size() <= 3 else "驾驶") + model

func use() -> void:
	var p := get_tree().get_first_node_in_group("玩家") as Player
	if p == null or p.riding: return
	if not p.can_drive:
		p.notice.emit("还没到能开车的年纪，可以按 O 坐车")
		return
	mount(p)
	var dream := get_tree().get_first_node_in_group("枕河") as Dream
	lamp = dream == null or dream.day_night.sun_height < 2.0  # 天黑了顺手开灯

func mount(p: Player, smooth := true) -> void:
	rider = p
	if not self is SkyFalcon:
		p.life.data.car = model
		apply_paint(p.life.vehicle(model).blue)
	_reset_controls()
	p.ride(self, smooth)
	if _sound.stream and condition > 0: _sound.play()
	_hum(0.0)

## 读档：停到存的地方。at 是相对上一级节点的，人在城里、村子不在场景里时也能存
func park(at: Transform3D) -> void:
	transform = at
	_reset_controls()
	_fall = 0.0
	_frame.rotation = Vector3.ZERO

func _reset_controls() -> void:
	_spin = 0
	_skid = Vector3.ZERO
	speed = 0.0
	steer = 0.0
	_steer_input = 0.0
	_reverse_wait = 0.0
	_touch = Vector3.ZERO
	_pressed.clear()
	_pressed_time = 0.0
	_exit = Vector3.INF
	_turn_wheels()

## 骑车的人眼睛在哪、脸朝哪
func eye() -> Vector3:
	return $车架/眼睛.global_position

func yaw() -> float:
	return global_rotation.y - PI / 2

## 下车，没有站得下人的地方就不下
func leave() -> void:
	if absf(speed) > 1.0:
		rider.notice.emit("停稳了再下车")
		return
	if _spot() == Vector3.INF: rider.notice.emit("这儿挤得下不去车")
	else: release()

## 熄火，人站到车旁边。进城、醒来时人马上要被带走，也从这儿下车
func release() -> void:
	var p := _spot()
	rider.get_off(rider.global_position if p == Vector3.INF else p)
	rider = null
	_reset_controls()
	lamp = false
	_sound.stop()

## gas、turn 在 -1 到 1 之间，turn 往右为正
func apply_paint(blue: bool) -> void:
	var body := get_node_or_null("车架/车身") as MeshInstance3D
	if not body: return
	var coat: StandardMaterial3D
	if blue:
		coat = StandardMaterial3D.new()
		coat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		coat.albedo_color = Color(0.05,0.38,0.95,0.56)
		coat.metallic = 0.55
	if damage_fx and damage_fx.soot.has(body):
		damage_fx.soot[body] = coat
	else:
		body.material_overlay = coat

func _rate(key: String) -> float:
	return rider.preferences.get(key, 100) / 100.0 if rider else 1.0

func drive(gas: float, turn: float, brake: bool, dt: float, _boost := false) -> void:
	var state := _life_state()
	_pull_life(state)
	var distance := absf(speed) * dt
	if not pedal:
		fuel = maxf(0,fuel - distance / 1200.0 * _rate("fuel_rate"))
	var power_factor := 1.0
	if state:
		condition = maxf(0,condition - distance / 3000.0 * _rate("wear"))
		power_factor = (1.2 if state.tuned else 1.0) * lerpf(0.55,1,condition / 100.0)
	# 能源耗尽或车况归零就停下，按 O 叫道路救援。
	if fuel <= 0 or condition <= 0:
		gas = 0
		brake = true
	var base_acceleration := acceleration
	acceleration *= power_factor
	var throttle := _update_speed(gas, brake, dt)
	acceleration = base_acceleration
	# 先平滑方向键，再按车速换算前轮角度，避免高速轻点就打满方向。
	var ratio := absf(speed) / max_speed
	var rate := lerpf(3.6, 2.4, ratio)
	if turn == 0 or turn * _steer_input > 0: rate = 6.0
	_steer_input = move_toward(_steer_input, -turn, rate * dt * _rate("steering"))
	var limit := grip * (front - rear)
	var curvature_ratio := speed * speed * tan(MAX_STEER) / limit
	var most := atan(tan(MAX_STEER) / sqrt(1.0 + curvature_ratio * curvature_ratio))
	steer = most * _steer_input
	# 车速超过 120 m/s 时分段转向、碰撞和采样坡面。
	var steps := maxi(1, ceili(absf(speed) * dt / 2.0))
	if _escape(dt):
		_settle(dt)
		steps = 0
	for i in steps:
		_roll(dt / steps, steps)
		_settle(dt / steps)
	_turn_wheels()
	for n in wheels:
		if wheels.size()==2:
			n.rotate_object_local(Vector3.UP,-speed*dt/radius)
		else:
			n.rotation.z = fposmod(n.rotation.z - speed * dt / radius, TAU)
	_hum(throttle)
	_push_life(state)

# 返回实际动力输入，刹车时发动机不跟着反向按键升调。
func _update_speed(gas: float, brake: bool, dt: float) -> float:
	var decel := maxf(6.0, grip)
	if gas >= 0 or brake: _reverse_wait = 0.0
	if brake:
		speed = move_toward(speed, 0, maxf(braking, decel * 1.5) * dt)
	elif gas * speed < 0:
		speed = move_toward(speed, 0, decel * dt)
		if speed == 0 and gas < 0: _reverse_wait = rider.preferences.get("reverse_delay", 250) / 1000.0 if rider else REVERSE_DELAY
	elif _reverse_wait > 0:
		_reverse_wait = maxf(0, _reverse_wait - dt)
	elif gas > 0:
		var power := 1.0 - 0.28 * smoothstep(0.6, 1.0, speed / max_speed)
		speed = move_toward(speed, max_speed * gas, acceleration * power * dt)
		return gas
	elif gas < 0:
		speed = move_toward(speed, back_speed * gas, 1.8 * dt)
		return gas
	else:
		speed = move_toward(speed, 0, (1.3 + 0.0012 * speed * speed) * dt)
	return 0.0

func _turn_wheels() -> void:
	pass

# 后轮顺着车身走，前轮带着车头转
func _roll(dt: float, steps: int) -> void:
	var from := global_position
	var old := global_basis
	var to := old.rotated(Vector3.UP, speed * tan(steer) / (front - rear) * dt)
	if _spin:
		to = to.rotated(Vector3.UP,_spin*dt)
		_spin = move_toward(_spin,0,3.2*dt)
	if to != old: to = _turn_to(to)
	from = global_position
	velocity = (old.x + to.x).normalized() * speed + (old.x - to.x) * rear / dt
	velocity.y = 0
	if _skid:
		velocity += _skid
		_skid = _skid.move_toward(Vector3.ZERO,grip*dt)
	var motion := velocity
	# move_and_slide 内部始终使用完整物理帧时长。
	velocity /= steps
	move_and_slide()
	velocity *= steps
	# 高低归 _settle 管，别让碰撞把车压到地底下
	# 压着公交时也不许往上顶，不然会爬进空心的车厢
	global_position.y = maxf(global_position.y, from.y) if _pressed.is_empty() else from.y
	var touched := _touch
	_touch = Vector3.ZERO
	if get_slide_collision_count() > 0:
		var real := (global_position - from).dot(global_basis.x) / dt
		var before := absf(speed)
		var keep := _strike(motion)
		speed = speed * keep if keep > 0 else clampf(real, minf(speed, 0), maxf(speed, 0))
		if keep == 0: _scrape(before * signf(motion.dot(global_basis.x)), real, touched != Vector3.ZERO, dt)
		impact_damage(minf(45,maxf(0,before-absf(speed)-4)*1.8) * _rate("damage"))
	if rider:
		var p := rider.bounded(global_position)
		if p != global_position:
			global_position = p
			speed = 0.0

# 转到 to。会蹭进墙里就把车往外让一点再转，实在让不开才不转；已经压着东西（比如关门夹住）就随它转出来
func _turn_to(to: Basis) -> Basis:
	var old := global_basis
	to = to.orthonormalized()
	if _blocked(to) and not _blocked(old):
		var room := Vector3.INF
		for far: float in [0.02, 0.05, 0.1, 0.16]:
			for way: Vector3 in [_touch, old.z, -old.z, -old.x, old.x]:
				if way and not _blocked(to, way * far):
					room = way * far
					break
			if room != Vector3.INF: break
		if room == Vector3.INF: return old
		global_position += room
	global_basis = to
	return to

# 蹭着硬东西：刚碰上时照常掉速，之后车头顺着墙拐过去，只受摩擦，不会每一步都打折直到停住。
# 正对着撞上就停；给着油又打着方向，车头慢慢往那边挪开。
func _scrape(before: float, real: float, again: bool, dt: float) -> void:
	var into := -1.0
	var way := signf(before)
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		for k in hit.get_collision_count():
			var n := hit.get_normal(k)
			if n.y >= 0.7: continue
			n.y = 0
			n = n.normalized()
			var front := -n.dot(global_basis.x) * way
			if front > into:
				into = front
				_touch = n
	if _touch == Vector3.ZERO: return
	if into < GLANCE:
		var expected := absf(before) * (1 - into * into)
		# 摩擦要比倒车的动力小，不然贴着墙倒不动
		if (again or into < 0.1) and real * way > expected * 0.5:
			speed = way * maxf(absf(speed), absf(before) - (0.5 + 8.0 * maxf(into, 0)) * dt)
		if into < 0.01: return
		var along := (global_basis.x * way).slide(_touch).normalized()
		var angle := (global_basis.x * way).signed_angle_to(along, Vector3.UP)
		_turn_to(global_basis.rotated(Vector3.UP, clampf(angle, -2.5 * dt, 2.5 * dt)))
	elif absf(_steer_input) > 0.3:
		_turn_to(global_basis.rotated(Vector3.UP, signf(_steer_input) * way * dt))

# 公交、街车自己开过来会压进车身，公交还是空心的，靠碰撞推不出来。压住一小会儿就往最近的空地平着挪出去。
# 返回这一帧是不是在往外挪，挪的时候不走普通的行驶碰撞，免得又被推回去。
func _escape(dt: float) -> bool:
	var held: Array[RID] = []
	_probe.transform = global_transform * _shape.transform
	for hit in get_world_3d().direct_space_state.intersect_shape(_probe, 16):
		if hit.collider.is_in_group(MOVING) and not hit.rid in held: held.append(hit.rid)
	# 被推来推去时会有一两帧碰不着，隔一会儿才算真的脱开
	_loose = 0.0 if held else _loose + dt
	if held: _pressed = held
	elif _loose > 0.1: _pressed.clear()
	if _pressed.is_empty():
		_pressed_time = 0.0
		_exit = Vector3.INF
		return false
	_pressed_time += dt
	if held.is_empty() or _pressed_time < 0.25: return false
	# 大件还在动，隔一会儿重新找
	if _exit == Vector3.INF or _pressed_time > 1.0:
		_pressed_time = 0.25
		_exit = _way_out()
	if _exit == Vector3.INF: return false
	speed = 0.0
	var to := Vector3(_exit.x, global_position.y, _exit.z)
	global_position = global_position.move_toward(to, 4.0 * dt)
	if global_position.is_equal_approx(to): _exit = Vector3.INF
	return true

func _way_out() -> Vector3:
	var chest := global_position + Vector3.UP
	for i in range(1, 26):
		for k in 16:
			var off := Vector3(0.2 * i, 0, 0).rotated(Vector3.UP, TAU * k / 16)
			if _blocked(global_basis, off): continue
			# 别穿到墙那边去
			if _cast(chest, chest + off, collision_mask): continue
			return global_position + off
	return Vector3.INF

# 告诉被撞的车和人。返回车速还剩几成，0 表示撞上了硬东西，按实际走的距离算。
func _strike(motion: Vector3) -> float:
	var keep := 0.0
	var solid := false
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		for k in hit.get_collision_count():
			var other := hit.get_collider(k)
			if other and other.has_method("strike_prop"):
				var retained: float = other.strike_prop(hit.get_collider_shape_index(k),motion,hit.get_normal(k),tonnes(),global_position)
				if retained<=0: solid = true
				else:
					if retained<1: impact_damage((1-retained)*5.0*_rate("damage"))
					keep = retained if keep==0 else minf(keep,retained)
			elif other and other.has_method("bumped"):
				var left: float
				if other.has_method("vehicle_hit"):
					left = other.vehicle_hit(self,motion,hit.get_normal(k),hit.get_position(k))
				else: left = other.bumped(motion, hit.get_normal(k))
				if left > 0: keep = left if keep == 0 else minf(keep, left)
				else: solid = true
			elif hit.get_normal(k).y < 0.7: solid = true
	return 0.0 if solid else keep

func _blocked(b: Basis, off := Vector3.ZERO) -> bool:
	_probe.transform = Transform3D(b, global_position + off) * _shape.transform
	return not get_world_3d().direct_space_state.intersect_shape(_probe, 1).is_empty()

# 轮子各自找地面，车身跟着起伏、倾斜
func _settle(dt: float) -> void:
	var f := 0.0
	if wheels.size() == 3:
		f = _ground(Vector3(front, 0, 0))
	else:
		f = (_ground(Vector3(front, 0, -track)) + _ground(Vector3(front, 0, track))) / 2
	var l := _ground(Vector3(rear, 0, -track))
	var r := _ground(Vector3(rear, 0, track))
	var y := lerpf((l + r) / 2, f, -rear / (front - rear))
	# 每个子步按行程跟坡，允许的落差包含上一步悬挂余量。已腾空时保持重力下落。
	var distance := absf(speed) * dt
	var k := 1 - exp(-maxf(14 * dt, 2.0 * distance))
	var reach := 0.35 if _fall > 0 else maxf(0.35, distance * MAX_DOWNHILL_GRADE + MAX_SUSPENSION_GAP)
	if global_position.y - y > reach:
		_fall += 11 * dt
		global_position.y = maxf(y, global_position.y - _fall * dt)
	else:
		_fall = 0.0
		global_position.y = clampf(lerpf(global_position.y, y, k), y, y + MAX_SUSPENSION_GAP)
	_frame.rotation.z = lerpf(_frame.rotation.z, atan2(f - (l + r) / 2, front - rear), k)
	_frame.rotation.x = lerpf(_frame.rotation.x, atan2(l - r, track * 2), k)
	_shape.transform = Transform3D(Basis(Vector3.BACK, _frame.rotation.z)) * _level

func _ground(at: Vector3) -> float:
	var wheel := global_transform * at
	if basement_ground:
		var floor_hit := _cast(wheel+Vector3.UP*0.5,wheel+Vector3.DOWN*2,32)
		if floor_hit: return floor_hit.position.y
	var bottom := wheel + Vector3.DOWN * 30
	# 高速上坡时前轮可能已高出车身半米。只对地形从高处探测，避免吸到屋顶或桥上。
	var terrain := _cast(wheel + Vector3.UP * 5, bottom, 8)
	# 陡坡上的路面可能超过普通探测高度。只在轮子或地形上方一小段内补查。
	var base := wheel.y
	if terrain: base = maxf(base, terrain.position.y)
	var low := wheel + Vector3.UP * 0.5
	var road := _cast(Vector3(wheel.x, base + 0.9, wheel.z), low - Vector3.UP * 0.01, ROAD_MASK)
	if terrain and terrain.position.y >= low.y:
		return maxf(terrain.position.y, road.position.y) if road else terrain.position.y
	if road: return road.position.y
	var hit := _cast(low, bottom)
	return hit.position.y if hit else wheel.y

func _cast(a: Vector3, b: Vector3, mask := 1) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, mask, [get_rid()] + _pressed))

# 车旁边站得下人的地方，先看左边
func _spot() -> Vector3:
	var half: Vector3 = _shape.shape.size * 0.5
	var side := (half.z + 0.45) * -near_side
	for q: Vector2 in [Vector2(0.35, -side), Vector2(0.35, side), Vector2(-0.6, -side), Vector2(-0.6, side), Vector2(half.x + 0.45, 0), Vector2(-half.x - 0.45, 0)]:
		var p := _standing(global_transform * Vector3(q.x, 0, q.y))
		if p != Vector3.INF: return p
	return Vector3.INF

func _standing(p: Vector3) -> Vector3:
	var chest := global_position + Vector3.UP * 1.2
	if _cast(chest, Vector3(p.x, chest.y, p.z)): return Vector3.INF  # 隔着墙
	var hit := _cast(p + Vector3.UP * 0.9, p + Vector3.DOWN * 1.5)
	if hit.is_empty(): return Vector3.INF
	var body: CollisionShape3D = rider.get_node("身体")
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body.shape
	q.transform = Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 0.04) * body.transform
	q.collision_mask = 1 | CROWD_MASK
	if basement_ground: q.exclude = [basement_ground.get_rid()]
	return hit.position + Vector3.UP * 0.03 if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() else Vector3.INF

func _hum(gas: float) -> void:
	var k := absf(speed) / max_speed
	_sound.pitch_scale = lerpf(_sound.pitch_scale, 0.8 + k * 1.1 + absf(gas) * 0.12, 0.12)
	_sound.volume_db = lerpf(-13.0, -6.0, k) + muffle

func set_lamp(v: bool) -> void:
	lamp = v
	if v and _light == null:
		# 骑上才造，免得昼夜把它当成各家的灯来管
		_light = SpotLight3D.new()
		_light.light_color = Color(1, 0.88, 0.68)
		_light.light_energy = 18.0
		_light.spot_range = 45.0
		_light.spot_angle = 34.0
		_light.spot_attenuation = 0.8
		_light.shadow_enabled = true
		_frame.add_child(_light)
		_light.transform = Transform3D(Basis.looking_at(Vector3(1, -0.09, 0)), lamp_position)
	if _light: _light.visible = v
	$车架/车身.set_instance_shader_parameter("glow", 3.0 if v else 0.0)
