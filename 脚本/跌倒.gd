extends RefCounted
## 被车撞倒：顺着撞来的方向滑一段、倒地、躺一会儿，再自己爬起来。街上的行人、骑手和街坊共用。
const SOFT := 2.0      # 车速低于这个只是挡住，不会撞倒
const DOWN := 0.42     # 倒下用多久
const RISE := 1.4      # 爬起来用多久
const DRAG := 7.0
var t := 0.0
var lying := 2.0
var push := Vector3.ZERO
var facing := 0.0      # 倒下时脸朝哪
var side := -1.0       # -1 向前扑倒，1 向后仰倒
var hop := 0.0
var room := INF        # 前面多远有墙、树或路边物件，滑到那儿为止

func _init(v: Vector3, yaw: float, space: PhysicsDirectSpaceState3D, from: Vector3) -> void:
	v.y = 0
	push = v.limit_length(14.0)*1.05  # 比撞人的车快一点，刹得住就压不着人
	lying += minf(v.length()*0.08,1.6)
	hop = minf(v.length()*0.02,0.3)
	var away := push.normalized()
	side = -1.0 if away.dot(Vector3(-sin(yaw),0,-cos(yaw)))>=0 else 1.0
	facing = atan2(away.x*side,away.z*side)
	var chest := from+Vector3.UP*0.7
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(chest,chest+away*16,1 | DriveVehicle.CROWD_MASK))
	if hit: room = maxf(0,chest.distance_to(hit.position)-0.4)

## 从脚指向头
func along() -> Vector3:
	return Vector3(sin(facing),0,cos(facing))*side

## 推进 dt 秒，返回这一步滑出去多少。out 是从压在身上的车底下往外挪的方向，没挪出来就不起身
func step(dt: float, out := Vector3.ZERO) -> Vector3:
	var up := DOWN+lying
	t = minf(t+dt,up) if out!=Vector3.ZERO and t<=up else t+dt
	var move := push*dt
	if move.length()>room: move = move.normalized()*room
	room -= move.length()
	push = push.move_toward(Vector3.ZERO,DRAG*dt)
	return move+out*2.5*dt if t>=DOWN else move

func done() -> bool:
	return t>=DOWN+lying+RISE

## 起身到哪一步了，0 还躺着，1 站好了
func risen() -> float:
	return smoothstep(DOWN+lying,DOWN+lying+RISE,t)

## 倒了几成
func amount() -> float:
	var k := minf(t/DOWN,1)
	return k*k*(1-risen())

func _crouch() -> float:
	return sin(PI*risen())

## 身子离地多高：躺着时垫起半个身厚，起身时先蹲着
func lift() -> float:
	return 0.13*amount()+hop*sin(PI*minf(t/DOWN,1))-0.3*_crouch()

func lean() -> float:
	return side*PI/2*amount()

## limbs 依次是左臂、左腿、右臂、右腿
func sprawl(limbs: Array[MeshInstance3D]) -> void:
	var k := amount()
	var bend := _crouch()
	for i in 2:
		var arm := limbs[i*2]
		var leg := limbs[i*2+1]
		arm.rotation = Vector3((2.3 if side<0 else 0.4)*k+0.7*bend,0,(i*2-1)*(0.1+0.75*k))
		arm.get_child(0).rotation.x = 0.25+0.6*k*(1-i*0.6)
		leg.rotation = Vector3(0.3*k*i+1.05*bend,0,(i*2-1)*0.13*k)
		leg.get_child(0).rotation = Vector3(-0.5*k*i-1.75*bend,0,0)
