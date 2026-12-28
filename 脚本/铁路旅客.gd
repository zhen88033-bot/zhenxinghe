extends RefCounted
## 一位具备持续身份的旅客。走过真实车门和天桥后才改变所处容器，车上沿车厢坐标同行。
const Train := preload("res://脚本/铁路车厢.gd")
var railway
var person: Node3D
var track: int
var origin: int
var destination: int
var stage := "候车"
var path: Array[Vector3] = []
var cursor := 0
var phase := 0.0
var pose_elapsed := 0.0
var identity := 0
var crossings := 0
var departed := false
var ridden_meters := 0.0
var last_distance := -1.0
var waited_for_player := 0.0

func _init(owner, human: Node3D, id: int) -> void:
	railway = owner
	person = human
	track = id
	origin = id
	destination = 1-id
	identity = person.get_instance_id()

func assign(next: String, way: Array[Vector3]) -> void:
	stage = next
	path = way
	cursor = 0

func train(): return railway.trains[track]
func station(index: int): return railway.stations[index]

func busy(value) -> bool:
	return value==train() and stage in ["走向车门","登车","下车"]

func step(dt: float) -> bool:
	if cursor>=path.size(): return true
	var at: Vector3 = path[cursor]
	var delta := at-person.position
	if delta.length()<.07:
		person.position = at
		cursor += 1
		return cursor>=path.size()
	var movement := delta.normalized()*minf(delta.length(),dt*1.60)
	var proposed: Vector3 = person.get_parent().to_global(person.position+movement)
	var player: Player = railway.player
	# 玩家在旅客前方时短暂停步，不碰撞、不挤开玩家、不抢同一位置。
	# 在窄通道内条件只与实际当前位置有关，玩家转开就继续。
	var difference := proposed-player.global_position
	var current: Vector3 = person.global_position-player.global_position
	if absf(difference.y)<1.15 and Vector2(difference.x,difference.z).length()<.60 and Vector2(difference.x,difference.z).length()<Vector2(current.x,current.z).length():
		waited_for_player += dt
		if person.is_node_ready() and pose_elapsed>=.15:
			person.pose(person.rotation.y,0,phase,false,false)
			pose_elapsed = 0.0
		return false
	person.position += movement
	phase += dt*5.0
	pose_elapsed += dt
	if person.is_node_ready() and pose_elapsed>=.055:
		var flat := Vector3(movement.x,0,movement.z).normalized()
		person.pose(atan2(flat.x,flat.z),0,phase,false,false,false,false,false,flat*1.60)
		pose_elapsed = 0.0
	return false

func rest() -> void:
	if person.is_node_ready(): person.pose(person.rotation.y,0,phase,false,false)

func tick(dt: float) -> void:
	var t = train()
	var s = station(origin)
	var side := -1.0 if track==0 else 1.0
	match stage:
		"候车":
			if t.station==origin and t.doors_open:
				var entry: Vector3 = s.platform.to_local(t.passenger_car.to_global(Vector3(Train.DOOR_X,Train.FLOOR,side*1.76)))
				assign("走向车门",[Vector3(-9.0,.92,0),Vector3(entry.x,.92,0),Vector3(entry.x,.92,entry.z)])
		"走向车门":
			if step(dt):
				# 实际开门位置停稳之后才跨门槛；站台与车厢坐标取同一个真实世界点。
				if t.station!=origin or not t.doors_open: return
				assign("登车",[s.platform.to_local(t.passenger_car.to_global(Vector3(Train.DOOR_X,Train.FLOOR,side*.61)))])
		"登车":
			if step(dt):
				person.reparent(t.passenger_car,true)
				crossings += 1
				assign("找座位",[Vector3(Train.DOOR_X,Train.FLOOR,0),Vector3(7.8,Train.FLOOR,0),Vector3(7.8,Train.FLOOR,-.72)])
		"找座位":
			if t.station<0: departed = true
			if last_distance>=0: ridden_meters += absf(t.distance-last_distance)
			last_distance = t.distance
			if t.station==destination and t.doors_open:
				assign("下车",[Vector3(person.position.x,Train.FLOOR,0),Vector3(Train.DOOR_X,Train.FLOOR,0),Vector3(Train.DOOR_X,Train.FLOOR,side*1.83)])
			elif step(dt):
				stage = "乘车"
				rest()
		"乘车":
			if t.station<0: departed = true
			if last_distance>=0: ridden_meters += absf(t.distance-last_distance)
			last_distance = t.distance
			if t.station==destination and t.doors_open:
				assign("下车",[Vector3(7.8,Train.FLOOR,0),Vector3(Train.DOOR_X,Train.FLOOR,0),Vector3(Train.DOOR_X,Train.FLOOR,side*1.83)])
		"下车":
			if step(dt):
				var dest = station(destination)
				person.reparent(dest.platform,true)
				crossings += 1
				assign("站台出站",[Vector3(person.position.x,.92,0),Vector3(-5.4,.92,1.10),Vector3(13.5,.92,1.10),Vector3(13.5,.92,0),Vector3(12.38,.90,0),Vector3(1.50,5.05,0),Vector3(0,5.05,0)])
		"站台出站":
			if step(dt):
				var dest = station(destination)
				person.reparent(dest,true)
				var z0: float = -dest.depth+11.8
				assign("天桥出站",[Vector3(0,5.05,z0-14.6),Vector3(0,5.39,z0-12.6),Vector3(0,.08,z0),dest.gate+Vector3(0,.08,2.0),Vector3(-5.25,.08,dest.depth-12.0)])
		"天桥出站":
			if step(dt):
				stage = "已到站厅"
				rest()