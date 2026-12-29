extends Node3D
## 实体列车：坐标以车体纵向 X 为轴，中央客厢可自由行动，门只朝站台开启。
const Carry := preload("res://脚本/搬货.gd")
const LINE := preload("res://脚本/铁路线路.gd")
const FLOOR := .54
const LENGTH := 19.0
const HALF := 1.32
const DOOR_X := -5.4
const DOOR_W := 1.35
var railway
var route
var kind := ""
var track := 0
var direction := 1
var station := 0
var distance := 0.0
var dwell := 45.0
var speed := 0.0
var doors_open := false
var passenger_car: Node3D
var cars: Array[Node3D] = []
var door_leafs: Array[Node3D] = []
var door_shapes: Array[CollisionShape3D] = []
var sill: Node3D
var sill_shape: CollisionShape3D
var screen: Label3D
var seats: Array[Node3D] = []
var solid: StaticBody3D
var npc: Node3D

func build(owner, id: int) -> void:
	railway = owner
	track = id
	route = LINE.new(id)
	kind = "高铁" if id==0 else "普速"
	name = kind+"列车"
	station = id
	direction = 1 if id==0 else -1
	distance = route.stops[station]
	for i in 3:
		var car := Node3D.new()
		car.name = ["一端驾驶车","乘客车厢","另一端驾驶车"][i]
		add_child(car)
		cars.append(car)
		if i!=1: _cab_end(car,float(i-1))
		make_car(car,i==1)
	passenger_car = cars[1]
	place()
	set_doors(true)

func block(parent: Node3D, at: Vector3, size: Vector3, color: String, shape := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = .28 if color in ["abc2cd","617687"] else .72
	mat.metallic = .45 if color in ["617687","b8bfc4"] else 0.0
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	node.position = at
	if shape: collider(solid,at,size)
	return node

func collider(parent: Node3D, at: Vector3, size: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	parent.add_child(c)
	c.position = at
	return c

## 只在编组的两个外端加驾驶室面罩，车厢连接处保留贯通门。
func _cab_end(car: Node3D, end: float) -> void:
	var x := end*(LENGTH/2+.185)
	var band := "275e93" if track==0 else "315a45"
	block(car,Vector3(x,2.12,0),Vector3(.13,1.23,2.54),"192e40")
	block(car,Vector3(x,1.18,0),Vector3(.14,.65,2.55),band)
	block(car,Vector3(x,.64,0),Vector3(.16,.40,2.47),"36414a")
	for d: float in [-1,1]:
		block(car,Vector3(x+end*.073,2.115,d*.59),Vector3(.028,.95,1.07),"426278")
		block(car,Vector3(x+end*.08,1.21,d*.92),Vector3(.035,.18,.5),"fff2ce")
		block(car,Vector3(x+end*.08,.94,d*1.06),Vector3(.034,.085,.22),"cc4833")
	block(car,Vector3(x+end*.11,.60,0),Vector3(.31,.19,.45),"1f2930")

func make_car(car: Node3D, open_inside: bool) -> void:
	var colors := ["dee2e5","4672a5","253450"] if track==0 else ["c9c4aa","38694d","63583c"]
	var body: String = colors[0]
	var stripe: String = colors[1]
	solid = StaticBody3D.new()
	solid.collision_layer = 1
	solid.collision_mask = 0
	solid.add_to_group(DriveVehicle.MOVING)
	car.add_child(solid)
	block(car,Vector3(0,.30,0),Vector3(LENGTH,.22,2.48),"34383d")
	block(car,Vector3(0,FLOOR-.10,0),Vector3(LENGTH,.20,2.64),"9d9b91",true)
	block(car,Vector3(0,2.98,0),Vector3(LENGTH,.24,2.64),body,true)
	block(car,Vector3(0,3.12,0),Vector3(LENGTH-.4,.12,2.40),"b8bfc4")
	for roof_x: float in [-5.8,5.8]:
		block(car,Vector3(roof_x,3.28,0),Vector3(3.1,.22,1.75),"828f96")
		block(car,Vector3(roof_x,3.405,0),Vector3(2.82,.042,1.49),"59646e")
	for flank: float in [-1,1]:
		block(car,Vector3(0,2.91,flank*1.324),Vector3(LENGTH-.04,.065,.025),stripe)
		block(car,Vector3(0,.24,flank*1.15),Vector3(8.75,.38,.19),"414c57")
	for x in [-6.6,6.6]:
		block(car,Vector3(x,.24,0),Vector3(2.3,.18,2.2),"32363a")
		for axle in [-.65,.65]:
			for z in [-.74,.74]:
				var wheel := MeshInstance3D.new()
				var wm := CylinderMesh.new()
				wm.top_radius = .20
				wm.bottom_radius = .20
				wm.height = .15
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color("353940")
				mat.metallic = .5
				wheel.mesh = wm
				wheel.material_override = mat
				car.add_child(wheel)
				wheel.position = Vector3(x+axle,.20,z)
				wheel.rotation.x = PI/2
	for x in [-LENGTH/2+.08,LENGTH/2-.08]:
		block(car,Vector3(x,1.73,0),Vector3(.16,2.38,2.64),body,true)
		block(car,Vector3(x*1.02,1.64,0),Vector3(.10,1.9,.92),"617687")
	for side in [-1,1]:
		var z: float = side*(HALF-.05)
		var board_side: bool = open_inside and side == (-1 if track==0 else 1)
		if board_side:
			wall_section(car,-LENGTH/2,DOOR_X-DOOR_W/2,z,body,stripe)
			wall_section(car,DOOR_X+DOOR_W/2,LENGTH/2,z,body,stripe)
			block(car,Vector3(DOOR_X,2.77,z),Vector3(DOOR_W,.28,.10),body,true)
			for k in [-1,1]:
				var leaf := Node3D.new()
				car.add_child(leaf)
				leaf.position = Vector3(DOOR_X+k*DOOR_W/4,1.64,z)
				block(leaf,Vector3.ZERO,Vector3(DOOR_W/2-.035,2.18,.09),"d3dbe0")
				block(leaf,Vector3(0,.37,side*.055),Vector3(.45,.66,.025),"617687")
				door_leafs.append(leaf)
			door_shapes.append(collider(solid,Vector3(DOOR_X,1.6,z),Vector3(DOOR_W,2.15,.16)))
			sill = block(car,Vector3(DOOR_X,FLOOR-.04,side*1.51),Vector3(DOOR_W,.08,.6),"b8bfc4")
			sill_shape = collider(solid,sill.position,Vector3(DOOR_W,.08,.6))
		else: wall_section(car,-LENGTH/2,LENGTH/2,z,body,stripe)
		Carry.text(car,kind+" · 枕川铁路",Vector3(2,1.0,side*(HALF+.015)),.17,Color("eef3f5"),0.0 if side>0 else PI,80)
	if not open_inside: return
	# 车内过道、窗边座椅、行李架、广播屏。碰撞实体与通道配套。
	for x in [-3.6,-1.9,-.2,1.5,3.2,4.9,6.6]:
		for side in [-1,1]:
			var z: float = side*.84
			block(car,Vector3(x,FLOOR+.26,z),Vector3(.72,.50,.76),"40536c",true)
			block(car,Vector3(x+.31,FLOOR+.76,z),Vector3(.16,1.05,.76),"40536c",true)
			block(car,Vector3(x+.41,FLOOR+1.29,z),Vector3(.08,.25,.56),"d8d6ca")
			block(car,Vector3(x-.33,FLOOR+.60,z-side*.38),Vector3(.12,.09,.36),"b8bfc4")
			var seat := Vector3(x,FLOOR,z)
			Carry.handle(car,seat,Vector3(.70,1.10,.68),func(): return "坐下 · 随时可起身" if railway.aboard==self and railway.seated_at==null else "",func(): railway.sit(self,seat))
	for side in [-1,1]:
		block(car,Vector3(1.4,2.58,side*.97),Vector3(13.8,.10,.58),"b8bfc4")
		block(car,Vector3(1.4,2.71,side*1.24),Vector3(13.8,.055,.06),"617687")
	block(car,Vector3(8.6,2.45,0),Vector3(.08,.44,1.8),"253450")
	screen = Carry.text(car,"",Vector3(8.54,2.45,0),.17,Color("82efd0"),-PI/2)
	for x in [-7.5,-2.5,2.5,7.5]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("fff1dc")
		lamp.light_energy = .55
		lamp.omni_range = 5
		car.add_child(lamp)
		lamp.position = Vector3(x,2.78,0)
	# 一位可见的同行旅客，不把玩家的通道堵住。
	npc = preload("res://脚本/旅人.gd").new()
	npc.grown("会计",true,30,63,false)
	car.add_child(npc)
	npc.position = Vector3(-7.9,FLOOR,.80)
	npc.pose.call_deferred(-PI/2,0,0,false,false)

func wall_section(car: Node3D, lo: float, hi: float, z: float, body: String, stripe: String) -> void:
	var w := hi-lo
	var x := (hi+lo)/2
	block(car,Vector3(x,.89,z),Vector3(w,.68,.10),body,true)
	block(car,Vector3(x,1.09,z+signf(z)*.06),Vector3(w,.17,.025),stripe)
	block(car,Vector3(x,2.59,z),Vector3(w,.59,.10),body,true)
	# 分段玻璃窗，可在车内看真实沿途城区；碰撞仍为玻璃墙。
	var count := maxi(1,roundi(w/1.65))
	for i in count:
		var len := w/count
		var at := lo+len*(i+.5)
		var pane := block(car,Vector3(at,1.86,z),Vector3(len-.15,1.00,.06),"abc2cd",true)
		var mat: StandardMaterial3D = pane.material_override
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = .18
		block(car,Vector3(lo+len*i+.07,1.86,z),Vector3(.14,1.03,.11),body,true)
	block(car,Vector3(hi-.045,1.86,z),Vector3(.09,1.03,.11),body,true)

func place() -> void:
	for i in cars.size(): cars[i].transform = route.frame(distance+(i-1)*20.0)

func set_doors(open: bool) -> void:
	doors_open = open
	for i in door_leafs.size():
		var side := -1.0 if i==0 else 1.0
		door_leafs[i].position.x = DOOR_X+side*(DOOR_W/4+(.66 if open else 0.0))
	for c in door_shapes: c.set_deferred("disabled",open)
	sill.visible = open
	sill_shape.set_deferred("disabled",not open)

func inside(at: Vector3) -> bool:
	var p := passenger_car.to_local(at)
	return absf(p.x)<LENGTH/2-.1 and absf(p.z)<HALF+.08 and p.y>=FLOOR-.20 and p.y<2.7

func near_door(at: Vector3) -> bool:
	var p := passenger_car.to_local(at)
	return absf(p.x-DOOR_X)<DOOR_W/2+.45 and absf(p.z)<2.0 and p.y>FLOOR-.25 and p.y<2.6

func tick(dt: float) -> void:
	if dwell>0.0:
		dwell -= dt
		if dwell>0.0: return
		# 站台上或车门中有人时不关门夹人。
		if railway.npc_door_busy(self) or (near_door(railway.player.global_position) and not inside(railway.player.global_position)):
			dwell = 2.0
			return
		set_doors(false)
		direction = 1 if station==0 else -1
		station = -1
	var dest := 1 if direction>0 else 0
	var remaining: float = absf(route.stops[dest]-distance)
	# 游戏时间压缩，车仍逐帧沿实体轨道走，不切场景、不跳过路程。
	var limit := 85.0 if track==0 else 49.0
	speed = move_toward(speed,minf(limit,sqrt(maxf(4.0,remaining*14.0))),dt*8.0)
	distance = move_toward(distance,route.stops[dest],speed*dt)
	place()
	if absf(route.stops[dest]-distance)<.01:
		station = dest
		speed = 0.0
		dwell = 48.0
		set_doors(true)
		railway.arrived(self)

func caption() -> String:
	if station>=0: return "%s · %s停靠 %d秒"%[kind,LINE.NAMES[station],ceili(dwell)]
	var dest := 1 if direction>0 else 0
	return "%s → %s · %.1f km"%[kind,LINE.NAMES[dest],absf(route.stops[dest]-distance)/1000.0]