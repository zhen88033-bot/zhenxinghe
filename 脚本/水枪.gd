extends Node3D
## 手里的水枪或灭火器。按住 E（或左键）喷，水珠是真的飞出去的，落到火头上才算。节点原点跟着消防站，水珠也用站里的坐标，换原点不受影响。
const Fire := preload("res://脚本/火场.gd")
const Sound := preload("res://脚本/东院生气.gd")
const LENGTH := 50.0      # 水带多长
const MOST := 170         # 最多同时飞着多少颗
const PIECES := 44        # 水带画成多少截
const POWDER := 14.0      # 一瓶干粉能喷几秒

var station: Node3D
var mate: Node3D          # 队友端着的，空的就是玩家手里的，见 消防队友.gd
var power := 1.0          # 浇得有多狠，队友那支只帮着压火
var kind := ""            # "" 空着手，"水带"，"灭火器"
var port := Callable()    # 水带从哪儿接出来，世界坐标
var truck: Node3D         # 接在车上就用车里的水，接在消火栓上水用不完
var powder := POWDER
var spraying := false
var _ready_to := false    # 拿起来那一下 E 还按着，先松开才喷
var _at := PackedVector3Array()
var _v := PackedVector3Array()
var _t := PackedFloat32Array()
var _due := 0.0
var _step := 0.0
var _drops: MultiMeshInstance3D
var _hose: MultiMeshInstance3D
var _nozzle := {}
var _mist: CPUParticles3D
var _noise: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()

func build() -> void:
	name = "水枪"
	_rng.seed = 7
	_drops = _many(MOST,_drop_mesh())
	_hose = _many(PIECES,_hose_mesh())
	for title in ["水带","灭火器"]:
		var s := Shaper.quick()
		call("_draw_"+title,s)
		var mi := MeshInstance3D.new()
		mi.mesh = s.mesh()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.hide()
		_nozzle[title] = mi
	_mist = Fire.puff(Color(0.9,0.94,0.98,0.32),30,0.8,0.45,0.9)
	_mist.emission_sphere_radius = 0.3
	add_child(_mist)
	_noise = AudioStreamPlayer3D.new()
	var out := PackedFloat32Array()
	var low := 0.0
	for i in 16000:
		low = lerpf(low,_rng.randf_range(-1,1),0.45)
		out.append(low)
	_noise.stream = Sound._pack(out,16000,true)
	_noise.unit_size = 4
	_noise.max_distance = 60
	_noise.volume_db = -12
	add_child(_noise)

func _many(n: int, mesh: Mesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE*-1500,Vector3.ONE*3000)
	add_child(mi)
	return mi

func _drop_mesh() -> Mesh:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.72,0.86,0.97,0.72)
	m.roughness = 0.1
	m.emission_enabled = true
	m.emission = Color(0.5,0.6,0.7)
	m.emission_energy_multiplier = 0.25
	var c := SphereMesh.new()
	c.radius = 0.5
	c.height = 1.0
	c.radial_segments = 6
	c.rings = 3
	c.material = m
	return c

func _hose_mesh() -> Mesh:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("b8412c")
	m.roughness = 0.85
	var c := CylinderMesh.new()
	c.top_radius = 0.035
	c.bottom_radius = 0.035
	c.height = 1.0
	c.radial_segments = 8
	c.rings = 1
	c.material = m
	return c

# 枪口朝 -Z，握把在原点
func _draw_水带(s: Shaper) -> void:
	s.tube(Vector3(0,0,0.16),Vector3(0,0,-0.1),0.034,0.034,12,Shaper.PAINT,Color("b8412c"),true)
	s.tube(Vector3(0,0,-0.1),Vector3(0,0,-0.18),0.046,0.046,14,Shaper.CHROME,Color("c9ced0"),true)
	s.tube(Vector3(0,0,-0.18),Vector3(0,0,-0.4),0.04,0.024,14,Shaper.PAINT,Color("23262b"),true)
	s.tube(Vector3(0,0,-0.4),Vector3(0,0,-0.45),0.034,0.034,14,Shaper.PAINT,Color("f2c230"),true)
	s.box(-0.014,-0.14,-0.06,0.014,0,-0.01,Shaper.PAINT,Color("23262b"))
	s.path([Vector3(-0.05,0,-0.14),Vector3(-0.05,0.075,-0.12),Vector3(0.05,0.075,-0.12),Vector3(0.05,0,-0.14)],0.009,6,Shaper.PAINT,Color("f2c230"))

func _draw_灭火器(s: Shaper) -> void:
	s.lathe(Vector3(0,-0.52,0.05),[[0,0],[0.078,0.01],[0.08,0.36],[0.055,0.42],[0.022,0.44],[0.022,0.48]],18,Shaper.GLOSS,Color("c4231c"))
	s.lathe(Vector3(0,-0.52,0.05),[[0.081,0.14],[0.081,0.27]],18,Shaper.PAINT,Color("eceae2"))
	s.box(-0.012,-0.04,-0.02,0.012,-0.02,0.14,Shaper.METAL,Color("23262b"))
	s.box(-0.012,0.0,-0.02,0.012,0.014,0.15,Shaper.METAL,Color("23262b"))
	s.path([Vector3(0,-0.05,0.03),Vector3(0.06,-0.03,-0.04),Vector3(0.05,0,-0.16),Vector3(0,0,-0.3)],0.013,7,Shaper.PLAIN,Color("1a1a1c"))
	s.tube(Vector3(0,0,-0.3),Vector3(0,0,-0.45),0.016,0.034,12,Shaper.PLAIN,Color("1a1a1c"))

func take(what: String, from := Callable(), car: Node3D = null) -> void:
	kind = what
	port = from
	truck = car
	powder = POWDER
	_ready_to = mate!=null   # 队友不用按键
	for t in _nozzle: _nozzle[t].visible = t==what
	_hose.multimesh.visible_instance_count = 0

func drop() -> void:
	var p: Player = station.player
	if kind!="" and p and not mate: p.full = ""
	take("")
	_stop()

func _stop() -> void:
	spraying = false
	_mist.emitting = false
	if _noise.playing: _noise.stop()

func flying() -> bool: return not _t.is_empty()

func pressing() -> bool:
	if mate: return mate.spraying()
	var p: Player = station.player
	if p._key(KEY_E)>0: return true
	return p.preferences.get("mouse_use",true) and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

func _speed() -> float: return 21.0 if kind=="水带" else 10.0

## 枪口在哪、朝哪（世界坐标）。第三人称时枪在人手里，朝准星看着的地方喷
func muzzle() -> Transform3D:
	if mate: return mate.muzzle()
	var p: Player = station.player
	var b := p.cam.global_basis
	if not p.third_person or p._boom<0.65:
		return Transform3D(b*Basis(Vector3.UP,0.02),p.cam.global_position+b*Vector3(0.27,-0.3,-0.62))
	var at := p.global_position+Basis(Vector3.UP,p.facing())*Vector3(0.12,1.08,-0.42)
	# 只是环顾、身子没转过来，枪口还朝身前
	if absf(angle_difference(p.facing(),p._yaw))>0.6: return Transform3D(Basis.from_euler(Vector3(clampf(p._pitch,-0.6,0.6),p.facing(),0)),at)
	var to := p.cam.global_position-b.z*(p._boom+22.0)
	return Transform3D(Basis.looking_at((to-at).normalized(),Vector3.UP if absf(b.z.y)<0.95 else b.y),at)

func _process(_dt: float) -> void:
	if kind=="" or not station.player: return
	_nozzle[kind].global_transform = muzzle()

## 每个物理步：该不该喷，水珠往前飞，水带跟着人走
func tick(dt: float, may: bool) -> void:
	if kind!="":
		var press := pressing()
		if not press: _ready_to = true
		elif not mate: station.player._acting = 0.4   # 往哪儿喷，身子就转向哪儿
		var full: bool = truck==null or truck.water>0
		spraying = may and press and _ready_to and (full if kind=="水带" else powder>0)
		if spraying:
			if kind=="灭火器": powder = maxf(0,powder-dt)
			elif truck: truck.water = maxf(0,truck.water-dt*(0.2 if mate else 0.9))
			var m := muzzle()
			var tip := m*Vector3(0,0,-0.46)
			_due += dt*(58.0 if kind=="水带" else 40.0)
			while _due>=1:
				_due -= 1
				if _t.size()>=MOST: continue
				var loose := 0.022 if kind=="水带" else 0.1
				var d := (m.basis*Vector3(_rng.randfn(0,loose),_rng.randfn(0,loose),-1)).normalized()
				_at.append(station.to_local(tip))
				_v.append(station.global_basis.inverse()*(d*_speed()*_rng.randf_range(0.93,1.05)))
				_t.append(0.0)
			_noise.global_position = tip
			if not _noise.playing: _noise.play()
		elif _noise.playing: _noise.stop()
		if kind=="水带": _lay()
	_step += dt
	if _step>=0.015:
		_fly(_step)
		_step = 0

func _fly(dt: float) -> void:
	_mist.emitting = false
	if _t.is_empty():
		_drops.multimesh.visible_instance_count = 0
		return
	var space := get_world_3d().direct_space_state
	var gas := kind=="灭火器"
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 1
	var keep := 0
	var home := station.global_transform
	for i in _t.size():
		var v := _v[i]
		if gas: v *= exp(-dt*1.6)
		v.y -= (3.0 if gas else 9.8)*dt
		var a := _at[i]
		var b := a+v*dt
		var t := _t[i]+dt
		var wa := home*a
		var wb := home*b
		if t>(1.0 if gas else 3.2) or station.wet(wa,wb,(0.026 if gas else 0.02)*power): continue
		query.from = wa
		query.to = wb
		var hit := space.intersect_ray(query)
		if hit:
			_mist.global_position = hit.position
			_mist.emitting = true
			continue
		_at[keep] = b
		_v[keep] = v
		_t[keep] = t
		keep += 1
	_at.resize(keep)
	_v.resize(keep)
	_t.resize(keep)
	var mm := _drops.multimesh
	for i in keep:
		var d := _v[i].normalized()
		var fat := (0.06+_t[i]*0.09) if not gas else 0.08+_t[i]*0.5
		var long := (0.5+_t[i]*0.25) if not gas else fat
		var side := d.cross(Vector3.UP if absf(d.y)<0.95 else Vector3.RIGHT).normalized()
		mm.set_instance_transform(i,Transform3D(Basis(side*fat,d*long,side.cross(d)*fat),_at[i]))
	mm.visible_instance_count = keep

## 从接口垂到地上，弯弯地拖到人手里
func _lay() -> void:
	var from := station.to_local(port.call())
	var m := muzzle()
	var to := station.to_local(m*Vector3(0,0,0.16))
	var feet := station.to_local((mate if mate else station.player).global_position)
	var ground := feet.y+0.05
	var flat := Vector2(to.x-from.x,to.z-from.z)
	var far := flat.length()
	var side := flat.orthogonal().normalized() if far>0.1 else Vector2.RIGHT
	var slack := minf(1.6,far*0.16)
	var last := from
	var mm := _hose.multimesh
	for i in PIECES:
		var k := float(i+1)/PIECES
		var p := from.lerp(to,k)
		var off := side*sin(k*PI)*sin(k*7.0)*slack
		p.x += off.x
		p.z += off.y
		var near := minf(k*far,(1-k)*far)
		var end := from.y if k<0.5 else to.y
		p.y = lerpf(end,ground,smoothstep(0.0,minf(1.3,far*0.45)+0.01,near))
		var d := p-last
		var long := maxf(0.01,d.length())
		mm.set_instance_transform(i,Transform3D(Basis(Quaternion(Vector3.UP,d/long)).scaled_local(Vector3(1,long*1.04,1)),(p+last)/2))
		last = p
	mm.visible_instance_count = PIECES

func words() -> String:
	if kind=="灭火器": return "按住喷　左键也行　干粉还剩 %d%%"%roundi(powder/POWDER*100) if powder>0 else "干粉喷完了，拿回架子上换一瓶"
	if truck: return "按住喷水　左键也行　车里的水还剩 %d%%"%roundi(truck.water) if truck.water>0 else "车里没水了，回站里加满再来"
	return "按住喷水　左键也行"
