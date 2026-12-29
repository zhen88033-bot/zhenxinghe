extends Node3D
## 从西边煤矿来的运煤列车：一天三趟，停在枕钢热电厂煤场边上卸空，再原路退回去。
## 位置按钟点推出来，不存档，什么时候去看都接得上。坐标是市区米。
const Tipper := preload("res://脚本/自卸车.gd")
const Bulk := preload("res://脚本/大宗货.gd")
const Pit := preload("res://脚本/矿坑地形.gd")
const WAGONS := 8
const PITCH := 13.4                      # 一节连车钩多长
const ENGINE := 19.0
const RUN := 2300.0                      # 从多远的地方开过来
const COME := [1.0,9.0,17.0]             # 几点停稳
const TRAVEL := 2.4                      # 路上几个钟头
const STAY := 2.6                        # 卸多久
const COAL := [Color("2b2a2c"),Color("1f1e21"),Color("3a383a")]
const SKY := 0.37                        # 轨面离地

var line := Curve3D.new()
var rest := 0.0                          # 车头停在线上第几米
var cars: Array[Node3D] = []             # 头一个是机车
var heaps: Array[Node3D] = []
var phase := ""                          # 来、卸、走、空 就是线上没车
var done := 0.0                          # 卸了几成
var speed := 0.0
var _sound := AudioStreamPlayer3D.new()
var _was := INF
var _shown := -1.0

func build(track: PackedVector2Array, stop: Vector2) -> void:
	name = "运煤列车"
	line.bake_interval = 4
	for p in track: line.add_point(Vector3(p.x,0,p.y))
	rest = line.get_closest_offset(Vector3(stop.x,0,stop.y))+ENGINE+WAGONS*PITCH/2
	_car(_engine(),ENGINE,3.9)
	var hull := _wagon()
	var coal := Tipper.mound(Vector2(1.35,5.9),0.75,COAL,4,14)
	for i in WAGONS:
		var c := _car(hull,PITCH-1.2,3.0)
		var h := MeshInstance3D.new()
		h.mesh = coal
		h.position.y = 2.75
		h.visibility_range_end = 900
		c.add_child(h)
		heaps.append(h)
	_sound.stream = load("res://资源/声音/engine.wav")
	_sound.unit_size = 14
	_sound.max_distance = 420
	_sound.pitch_scale = 0.45
	cars[0].add_child(_sound)

func _car(mesh: Mesh, long: float, tall: float) -> Node3D:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.collision_layer = DriveVehicle.CROWD_MASK
	b.collision_mask = 0
	b.add_to_group(DriveVehicle.MOVING)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0,tall,long)
	cs.shape = box
	cs.position.y = SKY+tall/2
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = 2600
	b.add_child(mi)
	add_child(b)
	cars.append(b)
	return b

static func _bogie(s: Shaper, z: float) -> void:
	var dark := Color("2a2c2f")
	for x: float in [-0.95,0.95]:
		s.box(x-0.1,SKY+0.62,z-1.35,x+0.1,SKY+0.84,z+1.35,Shaper.METAL,dark)   # 侧架压在轮子上沿，轮面露着
		for k: float in [-0.9,0.9]: s.tube(Vector3(x*0.76-0.06,SKY+0.42,z+k),Vector3(x*0.76+0.06,SKY+0.42,z+k),0.42,0.42,24,Shaper.METAL,Color("8b9094"),true)
		for k: float in [-0.9,0.9]:
			s.tube(Vector3(x*0.76-0.075,SKY+0.42,z+k),Vector3(x*0.76+0.075,SKY+0.42,z+k),0.15,0.15,16,Shaper.METAL,dark,true)

## 车头朝 -Z
static func _engine() -> Mesh:
	var s := Shaper.quick()
	var green := Color("2f5a44")
	var cream := Color("e8dfbf")
	var h := ENGINE/2
	s.box(-1.45,SKY+0.7,-h+0.4,1.45,SKY+1.05,h-0.4,Shaper.METAL,Color("2a2c2f"))
	s.box(-1.45,SKY+1.05,-h+0.5,1.45,SKY+3.6,h-0.5,Shaper.PAINT,green)
	s.box(-1.47,SKY+1.5,-h+0.48,1.47,SKY+1.85,h-0.48,Shaper.PAINT,cream)
	s.box(-1.3,SKY+3.6,-h+0.8,1.3,SKY+3.85,h-0.8,Shaper.METAL,Color("55595c"))
	for side: float in [-1,1]:
		var z := side*(h-0.5)
		s.box(-1.15,SKY+2.45,z-0.03,1.15,SKY+3.3,z+0.03,Shaper.PLAIN,Color("1c2a33"))
		for x: float in [-1.1,0.8]: s.box(x,SKY+1.15,z-0.05,x+0.3,SKY+1.4,z+0.05,Shaper.GLOSS,Color("f6efcf"))
		for k in 6: s.box(side*1.46-0.02,SKY+2.2,-6+k*2.1,side*1.46+0.02,SKY+3.1,-4.8+k*2.1,Shaper.PLAIN,Color("26352c"))
		s.box(-0.05,SKY+2.44,z-0.052,0.05,SKY+3.34,z+0.052,Shaper.METAL,green)
		s.box(-1.33,SKY+3.31,z-0.22,1.33,SKY+3.4,z+0.22,Shaper.METAL,green)
		for x: float in [-1.25,1.25]:
			s.path([Vector3(x,SKY+1.02,z),Vector3(x,SKY+1.08,z+side*0.22),Vector3(x,SKY+2.23,z+side*0.22),Vector3(x,SKY+2.28,z)],0.034,6,Shaper.METAL,cream)
		for k in 6:
			var x := side*1.485
			for j in 4:
				var y := SKY+2.31+j*0.19
				s.box(x-0.02,y,-5.97+k*2.1,x+0.02,y+0.047,-4.83+k*2.1,Shaper.METAL,green)
		s.tube(Vector3(0,SKY+2.13,z),Vector3(0,SKY+2.13,z+side*0.12),0.19,0.16,18,Shaper.CHROME,cream,true,Shaper.GLOSS,Color("fff3ba"))
	for z: float in [-h+4,h-4]: _bogie(s,z)
	s.box(-0.8,SKY+0.35,-2.6,0.8,SKY+0.75,2.6,Shaper.METAL,Color("2a2c2f"))
	return s.mesh()

static func _wagon() -> Mesh:
	var s := Shaper.quick()
	var skin := Color("7b3b2c")
	var h := (PITCH-1.2)/2
	s.box(-1.45,SKY+0.75,-h,1.45,SKY+0.95,h,Shaper.METAL,Color("2a2c2f"))
	for x: float in [-1.5,1.4]:
		s.box(x,SKY+0.95,-h,x+0.1,SKY+2.95,h,Shaper.METAL,skin)
		for k in 9: s.box(x-0.05 if x<0 else x+0.1,SKY+0.95,-h+0.2+k*1.46,x if x<0 else x+0.15,SKY+2.95,-h+0.34+k*1.46,Shaper.METAL,skin.darkened(0.2))
	for z: float in [-h,h-0.1]: s.box(-1.5,SKY+0.95,z,1.5,SKY+2.95,z+0.1,Shaper.METAL,skin)
	s.box(-1.4,SKY+0.95,-h,1.4,SKY+1.0,h,Shaper.METAL,skin.darkened(0.4))
	for side: float in [-1,1]: s.box(side*1.56-0.01,SKY+1.6,-1.2,side*1.56+0.01,SKY+2.2,0.6,Shaper.PLAIN,Color("e8dfcf"))
	for z: float in [-h+1.9,h-1.9]: _bogie(s,z)
	s.box(-0.12,SKY+0.6,-h-0.65,0.12,SKY+0.85,h+0.65,Shaper.METAL,Color("2a2c2f"))
	return s.mesh()

## 离停稳还差几个钟头（负的是还没到），挑最近的那趟
static func since(hour: float) -> float:
	for t: float in COME:
		var d := fposmod(hour-t+12,24)-12
		if d>=-TRAVEL and d<STAY+TRAVEL: return d
	return INF

func tick(hour: float, dt: float) -> void:
	var t := since(hour)
	var back := 0.0
	if t==INF:
		phase = "空"
		if visible:
			hide()
			for c in cars: c.position.y = -80
			_sound.stop()
		return
	if not visible: show()
	if t<0:
		phase = "来"
		back = RUN*pow(-t/TRAVEL,1.5)
		done = 0
	elif t<STAY:
		phase = "卸"
		done = t/STAY
	else:
		phase = "走"
		back = RUN*pow((t-STAY)/TRAVEL,1.5)
		done = 1
	speed = absf(back-_was)/dt if _was!=INF and dt>0 else 0.0
	var moved := absf(back-_was)>0.002
	_was = back
	if moved or cars[0].position.y<-10:
		var s := rest-back
		for i in cars.size():
			var mid := s-(ENGINE/2 if i==0 else ENGINE+(i-0.5)*PITCH)
			var a := line.sample_baked(maxf(0,mid-4))
			var b := line.sample_baked(mid+4)
			cars[i].position = (a+b)/2
			cars[i].rotation.y = atan2(a.x-b.x,a.z-b.z)
	if done!=_shown:
		_shown = done
		for i in WAGONS:
			var left := clampf(1.0-(done*WAGONS-i),0,1)
			heaps[i].visible = left>0.02
			heaps[i].position.y = lerpf(1.45,2.75,left)
	if not _sound.playing: _sound.play()
	_sound.pitch_scale = 0.38+minf(speed,25)*0.012

# 实体线路和八节车只有都已建好才允许产生这条真实固定车次。
# 绝对停稳时刻是跨日的批次ID，近处沿用 tick 的真实状态；离屏同一条线路可按计划推演。
func sync_supply(life,day,visible_: bool) -> Dictionary:
	var t := since(day.hour)
	var trip := -1 if t==INF else roundi(day.date*24+day.hour-t)
	var rail_phase := phase if visible_ else ("空" if t==INF else "来" if t<0.0 else "卸" if t<STAY else "走")
	var route_ok := line.point_count>=2 and line.get_baked_length()>0.0 and cars.size()==WAGONS+1
	return Bulk.sync_coal(life,day,route_ok,visible_,trip,rail_phase)

## 正在卸第几节，没停着是 -1
func at() -> int: return mini(WAGONS-1,int(done*WAGONS)) if phase=="卸" else -1
