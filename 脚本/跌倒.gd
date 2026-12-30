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
	# 抵达障碍物后直接停下，避免浮点误差令剩余距离变负、每帧反向翻倍。
	if move.length()>=room:
		move = move.normalized()*room
		room = 0.0
		push = Vector3.ZERO
	else:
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

# 俯卧先撑胸收膝，仰卧先坐起后撑。每个关键帧依次为髋、左脚踝、右脚踝、手臂。
# 前三项用地面坐标 (Z、高度、俯仰)，手臂用相对躯干的角度、屈肘、外展。
const HIP := .846
const Gait := preload("res://脚本/步态.gd")
const STAND := [Vector3(0,HIP,0),Vector3(0,.11,0),Vector3(0,.11,0),Vector3(-.105,.21,.095)]
const PRONE := [
	[Vector3(-HIP,.13,-PI/2),Vector3(-.11,.13,-PI/2),Vector3(-.11,.13,-PI/2),Vector3(2.3,.6,.85)],
	[Vector3(-.81,.16,-1.27),Vector3(-.1,.17,-1.1),Vector3(-.09,.17,-1.1),Vector3(.13,2.15,.73)],
	[Vector3(-.68,.33,-1.12),Vector3(-.05,.2,-.62),Vector3(-.04,.2,-.65),Vector3(.66,.98,.21)],
	[Vector3(-.49,.46,-1.17),Vector3(-.18,.22,-.36),Vector3(.02,.2,-.56),Vector3(.99,.51,.18)],
	[Vector3(-.23,.49,-1.02),Vector3(-.36,.11,0),Vector3(.15,.21,-.57),Vector3(.9,.49,.26)],
	[Vector3(-.06,.52,-.84),Vector3(-.28,.11,0),Vector3(.22,.19,-.44),Vector3(.94,.61,.28)],
	[Vector3(.025,.69,-.59),Vector3(-.22,.11,0),Vector3(.13,.11,0),Vector3(.57,.52,.19)],
	[Vector3(.01,.82,-.23),Vector3(-.13,.15,-.1),Vector3(.11,.11,0),Vector3(.04,.35,.13)],
	STAND]
const SUPINE := [
	[Vector3(HIP,.13,PI/2),Vector3(.11,.13,PI/2),Vector3(.11,.13,PI/2),Vector3(.4,.6,.85)],
	[Vector3(.82,.14,1.14),Vector3(.1,.12,1.13),Vector3(.12,.12,1.13),Vector3(-1.32,1.56,.56)],
	[Vector3(.76,.15,.59),Vector3(.06,.11,.52),Vector3(.14,.11,.52),Vector3(-1.03,.57,.27)],
	[Vector3(.65,.16,.12),Vector3(.02,.11,.11),Vector3(.19,.11,.11),Vector3(-.55,.37,.23)],
	[Vector3(.48,.23,-.42),Vector3(-.04,.11,0),Vector3(.18,.11,0),Vector3(-.18,.34,.28)],
	[Vector3(.24,.39,-.86),Vector3(-.08,.11,0),Vector3(.14,.11,0),Vector3(.42,.74,.36)],
	[Vector3(.065,.62,-.73),Vector3(-.11,.11,0),Vector3(.11,.11,0),Vector3(.91,.49,.25)],
	[Vector3(.01,.81,-.31),Vector3(-.04,.12,0),Vector3(.09,.11,0),Vector3(.19,.29,.15)],
	STAND]

func sample(keys: Array, frame: float, joint: int) -> Vector3:
	var i := mini(int(frame),keys.size()-2)
	return keys[i][joint].cubic_interpolate(keys[i+1][joint],keys[maxi(i-1,0)][joint],keys[mini(i+2,keys.size()-1)][joint],frame-i)

# 返回脚底原点的偏移，动作绕髋部展开，不移动碰撞和寻路位置。
func pose(body: Node3D, limbs: Array[MeshInstance3D]) -> Vector3:
	var keys := PRONE if side<0 else SUPINE
	var frame := clampf((t-DOWN-lying)/RISE,0,1)*(keys.size()-1)
	var k := minf(t/DOWN,1)
	k *= k
	var hip := sample(keys,frame,0)
	var pitch := hip.z*k
	body.rotation.x = pitch
	var blend := smoothstep(0,1,frame)
	var reach := sample(keys,frame,3)
	for i in 2:
		var arm := limbs[i*2]
		var leg := limbs[i*2+1]
		var knee := leg.get_child(0) as Node3D
		var shoe := knee.get_child(0) as Node3D
		var sign_x := i*2-1
		var elbow := .25+.6*k*(1-i*.6)
		arm.rotation = Vector3(lerpf(-.105,reach.x,k),0,sign_x*lerpf(.095,reach.z,k))
		arm.get_child(0).rotation.x = lerpf(elbow,reach.y,blend)
		if side<0 and frame<3:
			# 俯卧收手时向外绕，避免手腕从地底穿过。
			var tilt := Basis(Vector3.RIGHT,pitch)
			var forearm := arm.get_child(0) as Node3D
			var wrist := tilt*arm.basis*(forearm.transform*Vector3.DOWN*.26)
			var limit := .105-hip.y-(arm.position.y-HIP)*cos(pitch)
			limit = lerpf(wrist.y,limit,k*(1-smoothstep(2,3,frame)))
			if wrist.y<limit:
				var target := Vector3(sign_x*sqrt(maxf(0,wrist.length_squared()-limit*limit-wrist.z*wrist.z)),limit,wrist.z)
				arm.basis = tilt.inverse()*Basis(Quaternion(wrist.normalized(),target.normalized()))*tilt*arm.basis
		leg.position.y = HIP
		leg.rotation = Vector3(.3*k*i,0,sign_x*.13*k*(1-blend))
		knee.rotation.x = -.5*k*i
		shoe.rotation.x = 0
		if frame<=0: continue
		var foot := sample(keys,frame,i+1)
		# 两段腿反解，鞋底的朝向独立于躯干。
		var delta := Vector2(hip.y-foot.y,hip.x-foot.x)
		var a := Gait.THIGH
		var b := HIP-Gait.ANKLE-a
		var flex := acos(clampf((delta.length_squared()-a*a-b*b)/(2*a*b),-1,1))
		var thigh := delta.angle()+atan2(b*sin(flex),a+b*cos(flex))
		leg.rotation.x = lerpf(.3*i,thigh-pitch,blend)
		knee.rotation.x = lerpf(-.5*i,-flex,blend)
		shoe.rotation.x = (foot.z-thigh+flex)*blend
	if frame<=0:
		return Vector3.UP*(.13*k+hop*sin(PI*minf(t/DOWN,1)))
	return Vector3(0,hip.y,hip.x)-Basis(Vector3.RIGHT,pitch).y*HIP
