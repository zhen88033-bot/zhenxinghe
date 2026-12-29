extends Node3D
## 粒子只覆盖观察者附近，浮动原点切换时清空旧发射位置。
@onready var world: Travel = get_parent()
@onready var day := world.day_night
const DENSITY := {0:"pollen",1:"dust",3:"rain",5:"leaves",6:"snow"}
var layers := {}
var breath: CPUParticles3D
var bed := AudioStreamPlayer.new()
var speech := AudioStreamPlayer.new()
var thunder := AudioStreamPlayer.new()
var sheltered := false
var probe := 0.0
var storm_wait := 3.0
var rumble := -1.0
var bell_wait := 3.0
var horn_wait := 9.0
var train_wait := 27.0
var vendor_wait := 15.0
var gust := 0.0
var last := Vector3.INF
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	bed.bus = "Weather"
	speech.bus = "Announcements"
	thunder.bus = "Thunder"
	for audio in [bed,speech,thunder]: add_child(audio)
	layers[0] = _layer(205,Vector3(3.2,-.55,1),Vector2(.081,.072),Color(1,1,.94,.93))
	layers[1] = _layer(360,Vector3(12,-.8,3),Vector2(.21,.085),Color(.91,.64,.38,.42))
	layers[3] = _layer(1750,Vector3(3,-19,4),Vector2(.023,.45),Color(.83,.91,1,.69))
	layers[5] = _layer(115,Vector3(2,-1.6,.65),Vector2(.13,.21),Color.WHITE)
	layers[6] = _layer(780,Vector3(1,-2.1,.6),Vector2(.076,.076),Color.WHITE)
	for mode: int in layers:
		var p: CPUParticles3D = layers[mode]
		var mat := p.mesh.material as StandardMaterial3D
		mat.albedo_texture = _sprite(mode)
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.proximity_fade_enabled = true
		mat.proximity_fade_distance = .17
		p.color_ramp = Gradient.new()
		p.color_ramp.colors = PackedColorArray([Color.TRANSPARENT,Color.WHITE,Color.WHITE,Color.TRANSPARENT])
		p.color_ramp.offsets = PackedFloat32Array([0,.09,.8,1])
		if mode != 3:
			p.emission_box_extents = Vector3(8,4,8)
			p.scale_amount_min = .36
			p.scale_amount_max = 1.55
		if mode == 1:
			p.lifetime = 1.8
			p.angle_min = -15
			p.angle_max = 15
			p.angular_velocity_min = -9
			p.angular_velocity_max = 9
		if mode == 5:
			p.hue_variation_min = -.045
			p.hue_variation_max = .052
	breath = _layer(26,Vector3(0,.13,-.45),Vector2(.18,.14),Color(.94,.98,1,.19))
	breath.emission_box_extents = Vector3.ONE*.017
	breath.lifetime = .96
	breath.local_coords = true
	breath.spread = 17
	breath.scale_amount_curve = Curve.new()
	breath.scale_amount_curve.add_point(Vector2(0,.19))
	breath.scale_amount_curve.add_point(Vector2(1,1))
	breath.color_ramp = Gradient.new()
	breath.color_ramp.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])

# 小贴图只在初始化时绘制一次，远处让 mipmap 滤掉细纹。
func _sprite(mode: int) -> ImageTexture:
	var img := Image.create(48,48,false,Image.FORMAT_RGBA8)
	for j in 48:
		for i in 48:
			var x := (i-23.5)/24.0
			var y := (j-23.5)/24.0
			var r := Vector2(x,y).length()
			var a := atan2(y,x)
			var c := Color.WHITE
			match mode:
				0:
					c.a = (1.0-smoothstep(.05,1,r))*(.76+.24*cos(13*a+3*r))
				1:
					c.a = 1.0-smoothstep(.04,1,r)
				3:
					c.a = (1.0-smoothstep(.04,.95,absf(x)))*(1.0-y*y)*(.76+.24*y)
				5:
					var vein := absf(x-.13*sin(3*y))
					var edge := .73*(1.0-absf(y+.12)*.91)+.055*sin(27*y)
					c = Color("c35618").lerp(Color("ffc045"),.5+.48*x)
					if vein < .042 or absf(sin(15*(y+.48*vein))) < .11:
						c = Color("ffdc70")
					c.a = 1.0-smoothstep(edge-.06,edge,vein)
				6:
					c.a = 1.0-smoothstep(.28,.83+.16*cos(6*a),r)
			img.set_pixel(i,j,c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _layer(count: int, speed: Vector3, size: Vector2, tint: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.set_meta("base_amount", count)
	p.amount = count
	p.lifetime = 1.45 if speed.y < -10 else 3.8
	p.preprocess = p.lifetime*.75 if count != 26 else 0.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(10,5,10)
	p.gravity = Vector3.ZERO
	p.direction = speed.normalized()
	p.spread = 2 if speed.y < -10 else 14
	p.initial_velocity_min = speed.length()*.82
	p.initial_velocity_max = speed.length()
	p.scale_amount_min = .55
	p.scale_amount_max = 1.25
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = size
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = tint
	if count == 26:
		var texture := GradientTexture2D.new()
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(.5,.5)
		texture.fill_to = Vector2(1,.5)
		texture.gradient = Gradient.new()
		texture.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
		texture.gradient.offsets = PackedFloat32Array([.08,1])
		mat.albedo_texture = texture
	if speed.y > -10:
		p.angle_min = -180
		p.angle_max = 180
		p.angular_velocity_min = -190
		p.angular_velocity_max = 190
	quad.material = mat
	p.mesh = quad
	add_child(p)
	return p

func announce() -> void:
	speech.stream = preload("res://资源/街声/到站.wav")
	speech.volume_db = -7
	speech.play()

func _street_sound(clip: AudioStream, pos: Vector3, gain: float) -> void:
	var voice := AudioStreamPlayer3D.new()
	voice.bus = "Street"
	voice.stream = clip
	voice.volume_db = gain
	voice.unit_size = 14
	voice.max_distance = 155
	voice.finished.connect(voice.queue_free)
	add_child(voice)
	voice.global_position = pos
	voice.play()

func _physics_process(dt: float) -> void:
	var cam := world.player.cam
	var eye := cam.global_position
	var outside := not day.on_metro and day.dream == 0.0
	probe -= dt
	if probe <= 0 or last.distance_to(eye)>15:
		probe = .25
		var ray := PhysicsRayQueryParameters3D.create(eye,eye+Vector3.UP*45,1)
		if world.player.riding: ray.exclude = [world.player.riding.get_rid()]
		sheltered = not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	var air := outside and not sheltered
	gust += dt
	for mode: int in layers:
		var p: CPUParticles3D = layers[mode]
		var density := float(world.player.preferences.get(DENSITY[mode], 100))
		var active := air and day.weather_mode == mode and density > 0
		if active:
			var count := maxi(1, roundi(p.get_meta("base_amount") * density / 100.0))
			if p.amount != count: p.amount = count
		p.visible = active
		if active:
			p.local_coords = world.player.riding != null or world.player.flying
			var lift := 2.5 if mode == 3 else .7
			p.global_position = eye + Vector3.UP*lift-p.direction*p.initial_velocity_min*p.lifetime*.46
			if mode == 3:
				# 将风向投到相机横轴，迎风时雨丝趋直，侧风时倾斜。
				var slant := -rad_to_deg(atan2(p.direction.dot(cam.global_basis.x),-p.direction.y))
				p.angle_min = slant-1.5
				p.angle_max = slant+1.5
			else:
				var flutter := .88 if mode in [0,5] else .24
				p.gravity = Vector3(.72*sin(gust*1.6),flutter*sin(gust*2.6),.82*cos(gust*2.1))
			if not p.emitting or eye.distance_to(last)>15: p.restart()
		p.emitting = active
	last = eye
	breath.visible = world.player.preferences.get("breath", true) and air and day.climate.w>0 and not world.player.riding
	breath.emitting = breath.visible and fmod(gust,3.2)<.83
	if breath.visible:
		breath.global_transform = cam.global_transform.translated_local(Vector3(0,-.095,-.16))
		if world.player.third_person:
			breath.global_position = world.player.global_position+Vector3.UP*1.55-cam.global_basis.z*.16
	_sounds(dt,air)

func _sounds(dt: float, air: bool) -> void:
	var rain := day.sky_state.y>0
	var loop := preload("res://资源/街声/雨.wav") if rain else preload("res://资源/街声/风.wav")
	if (rain or day.climate.x>0) and not day.on_metro:
		bed.volume_db = -16 if air else -31
		if bed.stream != loop or not bed.playing:
			bed.stream = loop
			bed.play()
	else: bed.stop()
	if day.flash>0:
		day.flash = maxf(0,day.flash-dt*6)
		day.refresh_settings()
	if rain and not day.on_metro:
		storm_wait -= dt
		if storm_wait<=0:
			storm_wait = rng.randf_range(12,27)
			rumble = rng.randf_range(.8,2.4)
			day.flash = .85 * world.player.preferences.get("flash", 100) / 100.0
			day.refresh_settings()
		if rumble>0:
			rumble -= dt
			if rumble<=0:
				thunder.stream = preload("res://资源/街声/雷声.wav")
				thunder.volume_db = -4 if air else -14
				thunder.play()
	else:
		rumble = -1
		storm_wait = 3
	if not air or not world.in_city: return
	bell_wait -= dt
	if bell_wait <= 0:
		bell_wait = 1.0
		for rider in world.get_node("街上").riders:
			if not rider.visible or rider.speed < 1.5 or rider.limbs[0].get_meta("motor"): continue
			var ahead: Vector3 = last - rider.global_position
			if ahead.length_squared() < 100 and ahead.dot(-rider.global_basis.z) > 1.5:
				Foley.play(rider, Foley.BELL, -5.0, 1.0, Vector3.UP, &"Street")
				bell_wait = 18.0
				break
	train_wait -= dt
	if train_wait<=0:
		train_wait = rng.randf_range(65,125)
		_street_sound(preload("res://资源/街声/汽笛.wav"),last+Vector3(30,4,-67),-9)
	horn_wait -= dt
	if horn_wait<=0:
		horn_wait = rng.randf_range(12,32)
		for car in world.get_node("街上").cars:
			if car.visible and car.global_position.distance_to(last)<85:
				_street_sound(preload("res://资源/街声/鸣笛.wav"),car.global_position,-10)
				break
	if day.hour>=7 and day.hour<19 and not rain and day.sky_state.x==0:
		vendor_wait -= dt
		if vendor_wait<=0:
			vendor_wait = rng.randf_range(45,85)
			var clip := preload("res://资源/街声/叫卖.wav") if rng.randf()<.5 else preload("res://资源/街声/叫卖二.wav")
			_street_sound(clip,last+Vector3(rng.randf_range(-16,16),0,-12),-9)
