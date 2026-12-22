class_name SkyFalcon
extends DriveVehicle

const CRUISE := 400.0
var climb := 0.0
var height := 0.0
var boost := false
var flames: Array[MeshInstance3D] = []
var gear := Node3D.new()
var beacons: Array[MeshInstance3D] = []
const K := preload("res://脚本/车饰.gd")

func _ready() -> void:
	super()
	_build()

# 保留地形和桥面碰撞，飞机不使用轮胎贴地逻辑。
func set_terrain(_village: StaticBody3D, _wild: StaticBody3D, _roads: StaticBody3D) -> void:
	pass

func _reset_controls() -> void:
	super()
	climb = 0
	boost = false
	_frame.rotation = Vector3.ZERO
	for flame in flames: flame.visible = false

func prompt() -> String:
	return "驾驶天隼 · 空格垂直起飞"

func clearance() -> float:
	var top := global_position + Vector3.UP * 0.25
	var floor_hit := _cast(top, top + Vector3.DOWN * 10000)
	return maxf(0, global_position.y - floor_hit.position.y) if floor_hit else 10000.0

func leave() -> void:
	if clearance() > 0.16 or absf(climb) > 0.2 or speed > 0.2:
		rider.notice.emit("按 S 悬停，再按 C 落地离机")
		return
	super()

var touch_down := false

func drive(gas: float, turn: float, rise: bool, dt: float, afterburner := false) -> void:
	fly(gas, turn, float(rise) - float(touch_down or Input.is_physical_key_pressed(KEY_C)), dt, afterburner)

func fly(gas: float, turn: float, lift: float, dt: float, afterburner: bool) -> void:
	height = clearance()
	boost = gas > 0 and afterburner and height > 15
	var limit := max_speed if boost else CRUISE
	if height < 3: limit = 12
	# 松开油门保持巡航，低空自动减速，S 可刹停悬浮。
	var target := limit if gas > 0 else (0.0 if gas < 0 else minf(speed, limit))
	speed = move_toward(speed, target, dt * (210 if speed > target else (105 if boost else 52)))
	var vertical := lift * (120.0 if lift > 0 else clampf(height * 1.8, 2, 120))
	climb = move_toward(climb, vertical, dt * (65 if lift else 250))
	if climb < 0: climb = maxf(climb, -clampf(height * 2, 2, 120))
	steer = move_toward(steer, -turn, dt * 3.5)
	var heading := global_basis.rotated(Vector3.UP, steer * dt * lerpf(1.5, 0.44, speed / max_speed))
	if not _blocked(heading): global_basis = heading.orthonormalized()
	var motion := (global_basis.x * speed + Vector3.UP * climb) * dt
	var destination := global_position + motion
	var bounded := rider.bounded(destination)
	if bounded.y != destination.y: climb = 0
	if bounded.x != destination.x or bounded.z != destination.z: speed = 0
	var hit := move_and_collide(bounded - global_position)
	if hit:
		if hit.get_collider().has_method("bumped"): hit.get_collider().bumped(motion / dt, hit.get_normal())
		if absf(hit.get_normal().y) > 0.65: climb = 0
		else: speed = 0
		if lift > 0 and climb > 0: move_and_collide(Vector3.UP * maxf(0, hit.get_remainder().y))
	height = clearance()
	var blend := 1 - exp(-5 * dt)
	var airborne := smoothstep(0.3, 8, height)
	_frame.rotation.x = lerpf(_frame.rotation.x, -steer * .62 * airborne, blend)
	_frame.rotation.z = lerpf(_frame.rotation.z, climb * .002 * airborne, blend)
	gear.visible = height < 6
	for flame in flames:
		flame.visible = speed > 1 or climb > 0
		flame.scale.x = (3.5 if boost else .35 + speed / CRUISE) * (1 + .07 * sin(Time.get_ticks_msec() * .05))
	_hum(float(boost))

func display(speed_text := "") -> String:
	var mode := "加力" if boost else ("巡航" if speed > 12 else ("悬停" if height > .16 else "地面"))
	if absf(climb) > 0.2: mode = "爬升" if climb > 0 else "下降"
	if speed_text.is_empty(): speed_text = "%d km/h" % roundi(speed * 3.6)
	return "天隼  %s  %s  离地 %d 米" % [mode, speed_text, roundi(height)]

# 截面依次是纵向位置、中心高度、半高、半宽。翼面也用同一套截面沿翼展放样。
func _skin(sections: Array, mat: Material, side := 0.0) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last: Array[Vector3] = []
	for s: Vector4 in sections:
		var ring: Array[Vector3] = []
		for i in 12:
			var a := TAU * i / 12
			var p := Vector3(s.x, s.y + s.z * cos(a), s.w * sin(a))
			if side: p = Vector3(p.z + s.y, s.z * cos(a), side * s.x)
			ring.append(p)
		if last:
			for i in 12:
				var j := (i + 1) % 12
				for p in [last[i], ring[i], ring[j], last[i], ring[j], last[j]]:
					surface.add_vertex(p)
		last = ring
	surface.generate_normals()
	surface.set_material(mat)
	return surface.commit()

func _paint(hex: String, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.metallic = .38
	m.roughness = .27
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = glow
	return m

func _piece(mesh: Mesh, at: Vector3, parent: Node3D = _frame) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	parent.add_child(part)
	part.position = at
	return part

func _build() -> void:
	var shell := _paint("d8e6f2")
	var carbon := _paint("182d47")
	var gold := _paint("ffac38", .45)
	var ice := _paint("41cfff", 4)
	var glass := _paint("197da2")
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.08, 0.36, 0.5, 0.38)
	glass.metallic = 0.7
	glass.roughness = 0.04
	$车架/车身.mesh = _skin([Vector4(-5,1.4,.01,.01),Vector4(-4.7,1.4,.36,.68),
		Vector4(-1,1.4,.77,1.42),Vector4(2,1.45,.6,.85),Vector4(4,1.37,.33,.46),
		Vector4(6.1,1.26,.01,.01)], shell)
	_piece(_skin([Vector4(-1,1.94,.03,.03),Vector4(.65,2,.61,.61),
		Vector4(1.65,1.92,.59,.54),Vector4(3.4,1.68,.02,.02)], glass),Vector3.ZERO)
	_frame.add_child(gear)
	for side in [-1.0, 1.0]:
		_piece(_skin([Vector4(.4,.1,.28,3.65),Vector4(2,-.65,.18,2.72),
			Vector4(5,-2.53,.07,.89),Vector4(5.45,-2.88,.01,.44)],shell,side),Vector3.UP * 1.38)
		_piece(_skin([Vector4(1.4,-.75,.18,1.29),Vector4(5.32,-2.79,.035,.39)],carbon,side),Vector3.UP * 1.46)
		_piece(_skin([Vector4(1.5,-.62,.07,.24),Vector4(5.27,-2.76,.02,.085)],gold,side),Vector3.UP * 1.565)
		var fin := _piece(_skin([Vector4(0,-3.23,.14,1.54),Vector4(2.06,-4.5,.025,.5)],carbon,side),Vector3(0,1.55,side * 1.32))
		fin.rotation.x = -side * 1.22
		var cap := _piece(_skin([Vector4(1.93,-4.42,.05,.67),Vector4(2.19,-4.59,.02,.54)],gold,side),fin.position)
		cap.rotation = fin.rotation
		var engine := Vector3(0,1.36,side * 1.06)
		_piece(_skin([Vector4(-5.12,0,.44,.44),Vector4(-4.42,0,.62,.62),
			Vector4(-1,0,.63,.63),Vector4(1.3,0,.42,.38),Vector4(1.35,0,.01,.01)],carbon),engine)
		_piece(_skin([Vector4(-5.16,0,.01,.01),Vector4(-5.14,0,.39,.39),Vector4(-5,0,.4,.4)],ice),engine)
		flames.append(_piece(_skin([Vector4(-1.45,0,.01,.01),Vector4(-.3,0,.27,.27),
			Vector4(0,0,.34,.34)],ice),engine + Vector3.LEFT * 5.14))
	for pos in [Vector3(2.65,.3,0),Vector3(-2,.3,1.1),Vector3(-2,.3,-1.1)]:
		var strut := BoxMesh.new()
		strut.size = Vector3(.13,.94,.13)
		strut.material = shell
		_piece(strut,pos + Vector3.UP * .42,gear)
		var tire := CylinderMesh.new()
		tire.top_radius = .3
		tire.bottom_radius = .3
		tire.height = .22
		tire.material = carbon
		_piece(tire,pos,gear).rotation.x = PI / 2
		# 减震支柱、扭力臂、舱门
		var piston := CylinderMesh.new()
		piston.top_radius = .045
		piston.bottom_radius = .045
		piston.height = .42
		piston.material = _paint("c9ced2")
		_piece(piston,pos + Vector3.UP * .25,gear)
		var door := BoxMesh.new()
		door.size = Vector3(.9,.5,.03)
		door.material = shell
		_piece(door,pos + Vector3(0,.72,.16),gear)
	_cabin()
	_lights(carbon)

# 透过座舱盖看得见的：串列双座、座舱沿、多功能屏、平显、盖框。
func _cabin() -> void:
	var s := Shaper.new(77)
	var ice := Color("41cfff")
	var deck := Color("1a2230")
	K.box(s,Vector3(.85,2.04,0),Vector3(2.7,.08,.9),Shaper.PAINT,deck)
	for z: float in [-.44,.44]: K.box(s,Vector3(.85,2.085,z),Vector3(2.6,.02,.04),Shaper.PAINT,Color("2c3a50"))
	for x: float in [1.6,.55]:
		K.seat(s,Vector3(x,2.06,0),.5,Color("263244"),Color("ffac38"),true,.25,.45,.22)
		s.path([Vector3(x-.32,2.36,-.07),Vector3(x-.1,2.2,-.09),Vector3(x+.05,2.07,-.05)],.012,4,Shaper.CLOTH,Color("e0a93a"))
		s.path([Vector3(x-.32,2.36,.07),Vector3(x-.1,2.2,.09),Vector3(x+.05,2.07,.05)],.012,4,Shaper.CLOTH,Color("e0a93a"))
		s.tube(Vector3(x-.29,2.3,-.12),Vector3(x-.31,2.38,-.12),.012,.012,6,Shaper.PAINT,Color("ffd13a"))  # 弹射拉环
		s.tube(Vector3(x-.31,2.38,-.12),Vector3(x-.31,2.38,.12),.012,.012,6,Shaper.PAINT,Color("ffd13a"))
	# 前后舱各一道仪表遮光罩和两块屏
	for q in [[2.1,.5],[1.06,.46]]:
		var x: float = q[0]
		K.box(s,Vector3(x,2.1,0),Vector3(.22,.08,q[1]),Shaper.PAINT,deck)
		K.box(s,Vector3(x-.04,2.145,0),Vector3(.28,.012,q[1]+.04),Shaper.PAINT,Color("10151d"))
		for z: float in [-.12,.12]: K.screen(s,Vector3(x-.12,2.1,z*q[1]/.5),.16,.1,ice,-.35)
	s.glass(Vector3(2.16,2.15,-.12),Vector3(2.16,2.15,.12),Vector3(2.11,2.27,.12),Vector3(2.11,2.27,-.12),Vector3(-.92,.38,0).normalized())
	K.panel(s,Vector3(2.135,2.21,0),Vector3(-.92,.38,0).normalized(),.12,.06,Color("6dff9a"),Shaper.SCREEN,.25)
	# 盖框：中间一道弓形，两侧窗槛
	var bow := []
	for i in 13:
		var a := PI * (float(i) / 12 - .5)
		bow.append(Vector3(1.12,1.97 + .6 * cos(a),.58 * sin(a)))
	s.path(bow,.025,6,Shaper.GLOSS,Color("182d47"))
	for z: float in [-.56,.56]: s.path([Vector3(-.6,2.0,z*.6),Vector3(.65,2.03,z),Vector3(1.65,2.0,z),Vector3(2.2,1.95,z*.6)],.02,6,Shaper.GLOSS,Color("182d47"))
	var part := MeshInstance3D.new()
	part.name = "座舱"
	part.mesh = s.mesh()
	_frame.add_child(part)

# 航行灯：左红右绿、尾白；机背、机腹各一盏红色防撞灯一闪一闪。
func _lights(carbon: StandardMaterial3D) -> void:
	for q in [[Vector3(-2.88,1.38,-5.5),"ff2a2a"],[Vector3(-2.88,1.38,5.5),"32ff6a"],[Vector3(-5.06,1.4,0),"ffffff"]]:
		var bulb := SphereMesh.new()
		bulb.radius = .07
		bulb.height = .14
		bulb.material = _paint(q[1],5)
		_piece(bulb,q[0])
	for at in [Vector3(-1.8,2.19,0),Vector3(-.5,.66,0)]:
		var lamp_mesh := SphereMesh.new()
		lamp_mesh.radius = .085
		lamp_mesh.height = .1
		lamp_mesh.material = _paint("ff2010",7)
		beacons.append(_piece(lamp_mesh,at))
	# 空速管、刀形天线
	var pitot := CylinderMesh.new()
	pitot.top_radius = .008
	pitot.bottom_radius = .025
	pitot.height = .7
	pitot.material = _paint("c9ced2")
	_piece(pitot,Vector3(6.35,1.26,0)).rotation.z = -PI / 2
	for at in [Vector3(-2.6,2.2,0),Vector3(1.0,.72,0)]:
		var blade := BoxMesh.new()
		blade.size = Vector3(.26,.14,.025)
		blade.material = carbon
		_piece(blade,at).rotation.z = .25
	# 进气口：黑色风扇面、一圈唇口、整流锥
	for side in [-1.0,1.0]:
		var s := Shaper.new(78)
		var at := Vector3(1.36,1.36,side * 1.06)
		K.disc(s,at,Vector3.RIGHT,.37,Color("0e1219"),Shaper.PLAIN,0.0,28)
		K.ring(s,at + Vector3.RIGHT * .005,Vector3.RIGHT,.38,.03,Color("c9ced2"),Shaper.CHROME,28)
		for i in 14:
			var a := i * TAU / 14
			s.tube(at + Vector3(.004,cos(a) * .1,sin(a) * .1),at + Vector3(.004,cos(a + .3) * .34,sin(a + .3) * .34),.012,.012,4,Shaper.METAL,Color("3a4250"))
		s.tube(at,at + Vector3(.16,0,0),.1,.006,14,Shaper.CHROME,Color("d0d5da"))
		var fan := MeshInstance3D.new()
		fan.mesh = s.mesh()
		_frame.add_child(fan)

func _process(_dt: float) -> void:
	var on := Time.get_ticks_msec() % 1200 < 120
	for b in beacons: b.visible = on
