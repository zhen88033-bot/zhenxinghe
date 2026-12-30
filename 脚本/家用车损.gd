extends Node3D
## 碰撞能点燃引擎舱，单纯磨损和旧档里的低车况不会点火。
const Fire := preload("res://脚本/火场.gd")
const FUSE := 6.0
const END := 11.0
var car: DriveVehicle
var age := -1.0
var hood: Vector3
var originals := {}
var stage := 0
var plume: CPUParticles3D
var flame: Node3D
var light: OmniLight3D
var sound: AudioStreamPlayer3D
var burst: CPUParticles3D
var clouds: Array[MeshInstance3D] = []
var paint := {}
var soot := {}
static var boom: AudioStreamWAV

func setup(v: DriveVehicle):
	car = v
	hood = Vector3(v.lamp_position.x*.72,v.lamp_position.y+.12,0)
	for key in ["车身","外饰"]:
		var part := get_parent().get_node_or_null(key) as MeshInstance3D
		if part and part.mesh: originals[part] = part.mesh

func hit():
	if car.condition > 12 or age >= 0: return
	age = 0
	if car.rider: car.rider.notice.emit("引擎舱起火！立即停车下车，或呼叫道路救援")

func restore(saved: float):
	_clear()
	age = clampf(saved,-1,END) if car.condition <= 12 else -1.0
	if is_inside_tree(): _process(0)

func _clear():
	clouds.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	plume = null
	flame = null
	light = null
	sound = null
	burst = null
	age = -1

func _process(dt: float):
	if not car: return
	if age >= 0 and car.condition > 12: _clear()
	if age >= 0 and age < END:
		var previous := age
		age = minf(END,age+dt)
		if previous < FUSE and age >= FUSE:
			car.condition = 0
			car.lamp = false
			car._sound.stop()
			car._push_life(car._life_state())
			_blast()
		if age >= END:
			_clear()
			age = END
	var level := 4 if age >= FUSE else 3 if car.condition <= 20 else 2 if car.condition <= 55 else 1 if car.condition <= 80 else 0
	if stage != level:
		stage = level
		_scorch(stage == 4)
		for part in originals:
			part.mesh = crumple(part.transform,originals[part],car.lamp_position.x,stage) if stage else originals[part]
	show_effects(car.condition <= 40)

func show_effects(smoking: bool):
	if age >= END: return
	if not smoking:
		if plume: _clear()
		return
	if not plume:
		plume = Fire.puff(Color(.09,.09,.1,.46),72,2.6,.82,1.45)
		plume.emission_sphere_radius = .28
		# 预热首轮粒子，避免尚未发出的面片堆叠在引擎盖上。
		plume.preprocess = plume.lifetime
		plume.position = hood+Vector3.UP*.17
		add_child(plume)
		plume.emitting = true
	if age < 0: return
	if not flame: _ignite()
	var t := age-FUSE
	var flash := exp(-6*t) if t >= 0 else 0.0
	var heat := (.65+.35*minf(age/3,1)) * (1-smoothstep(.35,2.6,t))
	light.light_energy = (5+sin(age*23))*heat + 48*flash
	light.omni_range = 5+5*flash
	for i in clouds.size():
		var cloud := clouds[i]
		cloud.visible = t < .85
		if not cloud.visible: continue
		var extent := 1-exp(-9*t)
		cloud.position = hood + Vector3(cos(2.4*i)*1.24*extent,.2+1.6*t+.33*(i%3),sin(2.4*i)*extent)
		cloud.set_instance_shader_parameter("phase",t/.85)
	for i in flame.get_child_count():
		var tongue := flame.get_child(i) as MeshInstance3D
		tongue.visible = heat > 0
		tongue.set_instance_shader_parameter("heat",heat*(.80+.20*sin(age*12+i))+flash)
	plume.emitting = t < 2.2
	if t > 2.6: sound.stop()

func _scorch(active: bool):
	if not active:
		for node in paint: node.set_instance_shader_parameter("coat",paint[node])
		for node in soot: node.material_overlay = soot[node]
		paint.clear()
		soot.clear()
		return
	var dark := StandardMaterial3D.new()
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_color = Color(.075,.061,.05,.89)
	var body: MeshInstance3D = car.get_node("车架/车身")
	for node in get_parent().find_children("*","MeshInstance3D",true,false):
		if not node.mesh: continue
		if node.get_instance_shader_parameter("coat") != null:
			paint[node] = node.get_instance_shader_parameter("coat")
			node.set_instance_shader_parameter("coat",Color("242221"))
		elif node == body or (car.cabin and car.cabin.is_ancestor_of(node) and node.get_aabb().size.length() > .55):
			soot[node] = node.material_overlay
			node.material_overlay = dark

## 只改这辆车的网格，轮轴、车门和驾驶碰撞盒仍用原来的位置。
static func crumple(local: Transform3D, src: Mesh, nose: float, severity: int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var inv := local.affine_inverse()
	var amount := severity*.25
	for i in src.get_surface_count():
		var a := src.surface_get_arrays(i)
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray
		if a[Mesh.ARRAY_COLOR] != null: colors = a[Mesh.ARRAY_COLOR]
		for j in points.size():
			var p := local*points[j]
			var d := smoothstep(nose-.91,nose+.04,p.x)*amount
			var fold := sin(p.z*9+p.x*6+p.y*4)
			p.x -= d*(.43+.12*fold)
			p.y += d*(.16*fold+.17*smoothstep(.44,.82,p.y))
			p.z += d*.08*sin(p.y*11)
			points[j] = inv*p
			if j < colors.size():
				var c := colors[j]
				colors[j] = c.darkened(.91 if severity==4 else d*(.7+.23*fold))
		a[Mesh.ARRAY_VERTEX] = points
		if colors.size(): a[Mesh.ARRAY_COLOR] = colors
		mesh.add_surface_from_arrays(src.surface_get_primitive_type(i),a)
		mesh.surface_set_material(i,src.surface_get_material(i))
	return mesh

func _ignite():
	plume.color_ramp.set_color(1,Color(.025,.022,.018,.88))
	plume.scale_amount_min = 1.6
	plume.scale_amount_max = 1.9
	flame = Node3D.new()
	add_child(flame)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.55,2.1)
	quad.center_offset.y = .89
	var mat := ShaderMaterial.new()
	mat.shader = Fire.FLAME
	quad.material = mat
	for i in 7:
		var tongue := MeshInstance3D.new()
		tongue.mesh = quad
		tongue.position = hood+Vector3(.36*cos(i*2.4),-.13,.62*sin(i*2.4))
		tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tongue.custom_aabb = AABB(Vector3(-3,-1,-3),Vector3(6,7,6))
		tongue.set_instance_shader_parameter("seed",i*.61)
		flame.add_child(tongue)
	light = OmniLight3D.new()
	light.position = hood+Vector3.UP*.68
	light.light_color = Color("ff842c")
	add_child(light)
	sound = _play(Fire._burning())

func _play(stream: AudioStreamWAV) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.position = hood
	player.stream = stream
	player.unit_size = 5
	player.max_distance = 85
	add_child(player)
	player.play()
	return player

func _blast():
	var ball := QuadMesh.new()
	ball.size = Vector2.ONE*2.55
	var fireball := ShaderMaterial.new()
	fireball.shader = preload("res://着色器/车爆.gdshader")
	ball.material = fireball
	for i in 7:
		var cloud := MeshInstance3D.new()
		cloud.mesh = ball
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloud.set_instance_shader_parameter("seed",.37*i)
		add_child(cloud)
		clouds.append(cloud)
	burst = CPUParticles3D.new()
	burst.one_shot = true
	burst.amount = 110
	burst.lifetime = 1.1
	burst.explosiveness = 1
	burst.direction = Vector3.UP
	burst.spread = 98
	burst.initial_velocity_min = 3
	burst.initial_velocity_max = 10
	burst.gravity = Vector3.DOWN*15
	burst.position = hood
	var shard := BoxMesh.new()
	shard.size = Vector3(.028,.034,.15)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	shard.material = mat
	burst.mesh = shard
	burst.angular_velocity_min = -550
	burst.angular_velocity_max = 550
	burst.color_ramp = Gradient.new()
	burst.color_ramp.colors = PackedColorArray([Color(4,2,.5),Color(1,.22,.03),Color(.04,.03,.02)])
	add_child(burst)
	burst.restart()
	if not boom:
		var rng := RandomNumberGenerator.new()
		rng.seed = 80
		var samples := PackedFloat32Array()
		var low := 0.0
		for i in 24000:
			var t := i/16000.0
			var noise := rng.randf_range(-1,1)
			low = lerpf(low,noise,.065)
			samples.append(tanh(low*4+noise*exp(-19*t)+sin(260*t+15*(1-exp(-25*t)))*.7)*exp(-4*t))
		boom = preload("res://脚本/东院生气.gd")._pack(samples,16000)
	_play(boom)
