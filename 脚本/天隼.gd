class_name SkyFalcon
extends DriveVehicle

const CRUISE := 400.0
var climb := 0.0
var height := 0.0
var boost := false
var flames: Array[MeshInstance3D] = []
var gear := Node3D.new()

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
