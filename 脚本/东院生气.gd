extends Node3D
## 东院的活气：晾衣绳上随风摆的被面和衣裳、檐灯下绕圈的飞蛾、院里蹦跶的麻雀、
## 前屋铁炉的火光和水壶的白气、东墙上的摆钟、老树的沙沙声和秋天的落叶。
## 全在进游戏时现造，声音也是现算的，不占资源文件。坐标是东院局部坐标：x 向东，z 向南，北房前墙在 z≈-7.8。
## 人离院子远了就不动也不响；梦里的院子保持原样，这些都收起来。
## 想关掉哪样，把下面对应的开关设成 false。

@export var clothes := true  ## 晾衣绳上的被面、衬衫、毛巾和袜子
@export var moths := true  ## 檐灯下的飞蛾，暖和的夜里才有
@export var sparrows := 5  ## 院里的麻雀，几只；人走近就飞到墙头和晾衣绳上
@export var stove := true  ## 前屋铁炉：火光、噼啪声和水壶白气，冷天生火
@export var clock := true  ## 前屋东墙上的摆钟，指针跟着游戏时辰走，整点敲一下，子夜和正午敲足十二下
@export var tree := true  ## 老树的沙沙声和秋天的落叶

const CENTER := Vector3(9, 1, 0)  # 院子中间
const NEAR := 48.0  # 离院子中间多远以内才动
const BUS := "Yard"
const LAMP := Vector3(6.5, 2.38, -6.8)  # 檐灯灯罩下面
const STOVE := Vector3(7.76, 0.18, -11.515)  # 前屋铁炉底面中心
const KETTLE := Vector3(7.66, 1.1, -11.494)
const CANOPY := Vector3(1.2, 3.6, 2.2)  # 老树树冠

var day: DayNight
var rng := RandomNumberGenerator.new()
var time := 0.0
var awake := true

var _cloth: Array[MeshInstance3D] = []
var _moths: Array[MeshInstance3D] = []
var _moth_seed: Array[Vector3] = []
var _lamp: Light3D
var _birds: Array[Bird] = []
var _chirps: Array[AudioStreamWAV] = []
var _flock_scare := 0.0
var _fire: OmniLight3D
var _slit: MeshInstance3D
var _steam: CPUParticles3D
var _crackle: AudioStreamPlayer3D
var _clock: Node3D
var _hour_hand: Node3D
var _minute_hand: Node3D
var _pendulum: Node3D
var _tick: AudioStreamPlayer3D
var _gong: AudioStreamPlayer3D
var _ticks: Array[AudioStreamWAV] = []
var _beat := 0
var _last_hour := -1.0
var _strikes := 0
var _strike_wait := 0.0
var _rustle: AudioStreamPlayer3D
var _leaves: CPUParticles3D

func _ready() -> void:
	rng.seed = 2611
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
	_lamp = get_node_or_null("../北房/灯/光") as Light3D
	if clothes: _make_clothes()
	if moths: _make_moths()
	if sparrows > 0: _make_sparrows()
	if stove: _make_stove()
	if tree: _make_tree()
	set_physics_process(clock)

# 只在东院挂在场景树时等待碰撞体就绪，进城卸载后随节点一起暂停。
var _clock_frames := 2
func _physics_process(_dt: float) -> void:
	_clock_frames -= 1
	if _clock_frames > 0: return
	set_physics_process(false)
	_make_clock()

func _process(dt: float) -> void:
	if day == null:
		day = get_tree().get_first_node_in_group("天气时钟") as DayNight
		if day == null: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var eye := to_local(cam.global_position)
	var dreaming := day.dream > 0.5
	if dreaming == awake:
		awake = not dreaming
		visible = awake
		for p: AudioStreamPlayer3D in find_children("*", "AudioStreamPlayer3D", true, false):
			p.stream_paused = not awake
	if not awake or eye.distance_to(CENTER) > NEAR: return
	time += dt
	var sun := day.sun_height
	var wet := day.climate.y > 0.5
	var snow := day.climate.w > 0.5
	var season := day.quarter()
	if clothes: _update_clothes(wet)
	if moths: _update_moths(season, wet or snow)
	if not _birds.is_empty(): _update_birds(dt, eye, sun, wet)
	if stove: _update_stove(dt, season)
	if _clock: _update_clock(dt)
	if tree: _update_tree(season, sun)

# ---------------------------------------------------------------- 晾衣
## 晾衣绳从 x=0.1 高 2.85 垂到 x=9 高 2.55，再升到 x=17.75 高 2.85
static func line_y(x: float) -> float:
	return 2.85 - 0.3 * x / 8.9 if x < 9.0 else 2.55 + 0.3 * (x - 9.0) / 8.75

const CLOTH_SHADER := """
shader_type spatial;
render_mode cull_disabled;
global uniform vec4 climate;
uniform vec3 base : source_color;
uniform vec3 second : source_color;
uniform int kind;
uniform vec2 size;
uniform float phase;
uniform float sway = 1.0;
varying vec2 uv;
void vertex(){
	uv = vec2(VERTEX.x / size.x + .5, .5 - VERTEX.y / size.y);
	float d = pow(clamp(uv.y, 0., 1.), 1.3);
	float w = (.35 + climate.x * .5) * sway;
	float t = TIME * 1.7 + phase;
	VERTEX.z += d * w * (.07 + .06 * sin(t + uv.x * 2.3) + .025 * sin(t * 2.7 + uv.x * 6.));
	VERTEX.x += d * w * .02 * sin(t * 1.3 + uv.y * 3.);
	VERTEX.y -= d * w * .015 * (1. + sin(t * .9));
}
void fragment(){
	vec2 p = uv;
	vec3 c = base;
	if (kind == 1) {  // 大花被面：红底大朵粉白花，四边绿缎
		vec2 g = p * size * 3.4;
		vec2 id = floor(g);
		vec2 q = fract(g) - .5 + .12 * vec2(sin(id.y * 2.1), cos(id.x * 1.7));
		float r = length(q), a = atan(q.y, q.x);
		float petal = r - (.25 + .08 * cos(a * 5. + id.x * 1.3 + id.y));
		vec3 pc = mod(id.x + id.y, 2.) < 1. ? second : vec3(.96, .92, .84);
		c = mix(c, pc, smoothstep(.02, -.02, petal));
		c = mix(c, pc * .7, smoothstep(.02, -.02, petal + .1) * .4);
		c = mix(c, vec3(.98, .78, .22), smoothstep(.075, .05, r));
		float leaf = length((q - vec2(.3, .28)) * vec2(1., 2.2));
		c = mix(c, vec3(.12, .42, .22), smoothstep(.13, .1, leaf) * step(.24, r));
		float edge = min(min(p.x, 1. - p.x) * size.x, min(p.y, 1. - p.y) * size.y);
		c = mix(c, vec3(.10, .45, .30), step(edge, .07));
	} else if (kind == 2) {  // 衬衫：袖子在上，领口、门襟和扣子
		float x = abs(p.x - .5);
		bool body = x < .3;
		bool sleeve = x < .5 && p.y < .36 - (x - .3) * .9;
		if (!(body || sleeve) || (x < .07 && p.y < .05)) discard;
		c = mix(c, c * .78, step(abs(p.x - .5), .012) * step(.05, p.y));
		for (int i = 0; i < 5; i++) c = mix(c, vec3(.92), step(length((p - vec2(.5, .14 + float(i) * .17)) * size), .012));
		c = mix(c, second, step(p.y, .11) * step(x, .17));
		c = mix(c, c * .85, step(x, .3) * step(.3 - .025, x) * step(p.y, .36));
	} else if (kind == 3) {  // 毛巾：两头织的横条
		float s = step(p.y, .12) + step(.88, p.y);
		c = mix(c, second, s * step(.5, fract(p.y * 30.)));
		c = mix(c, second, step(abs(p.y - .5), .03));
	} else if (kind == 4) {  // 袜子：脚后跟和脚尖换色
		if (p.x > .55 && p.y < .62) discard;
		c = mix(c, second, step(.82, p.y) + step(p.y, .12));
	}
	float weave = sin(p.x * size.x * 260.) * sin(p.y * size.y * 260.);
	c *= .94 + .06 * weave;
	c *= 1. - .25 * climate.y;
	ALBEDO = c;
	ROUGHNESS = .95;
	BACKLIGHT = c * .4;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
"""

func _make_clothes() -> void:
	var shader := Shader.new()
	shader.code = CLOTH_SHADER
	var pin_mat := _mat(Color("c89a5c"))
	# 名字, 中心 x, 宽, 高, 样子, 底色, 配色
	for c in [
		["被面", 3.85, 1.7, 1.3, 1, Color("c3232b"), Color("f29fb3")],
		["毛巾", 5.05, 0.42, 0.78, 3, Color("2aa3a8"), Color("f4f1e6")],
		["衬衫", 5.75, 0.76, 0.78, 2, Color("4d7fbf"), Color("3a6299")],
		["毛巾2", 6.45, 0.4, 0.72, 3, Color("ee9aa8"), Color("fff7ef")],
		["枕巾", 7.05, 0.56, 0.5, 3, Color("f2d27a"), Color("d0563c")],
		["袜子", 7.55, 0.13, 0.3, 4, Color("9a9da3"), Color("5b5e66")],
		["袜子2", 7.72, 0.13, 0.3, 4, Color("9a9da3"), Color("5b5e66")],
	]:
		var m := MeshInstance3D.new()
		m.name = c[0]
		var plane := PlaneMesh.new()
		plane.orientation = PlaneMesh.FACE_Z
		plane.size = Vector2(c[2], c[3])
		plane.subdivide_width = maxi(2, int(c[2] * 8))
		plane.subdivide_depth = maxi(3, int(c[3] * 10))
		m.mesh = plane
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("base", c[5])
		mat.set_shader_parameter("second", c[6])
		mat.set_shader_parameter("kind", c[4])
		mat.set_shader_parameter("size", Vector2(c[2], c[3]))
		mat.set_shader_parameter("phase", rng.randf() * TAU)
		mat.set_shader_parameter("sway", 1.15 - c[3] * 0.25)
		m.material_override = mat
		var x: float = c[1]
		m.position = Vector3(x, line_y(x) - c[3] * 0.5 - 0.01, -2.7)
		# 下摆朝南轻轻偏一点，正对院子的人能看到花色
		m.rotation.x = -0.04
		add_child(m)
		_cloth.append(m)
		for side in [-0.42, 0.42]:
			var pin := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.018, 0.07, 0.028)
			pin.mesh = box
			pin.material_override = pin_mat
			var px: float = x + float(side) * c[2]
			pin.position = Vector3(px, line_y(px) - 0.01, -2.7)
			add_child(pin)
			_cloth.append(pin)

func _update_clothes(wet: bool) -> void:
	# 下雨收衣裳
	var show := not wet
	if _cloth[0].visible != show:
		for m in _cloth: m.visible = show

# ---------------------------------------------------------------- 飞蛾
func _make_moths() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.06, 0.04)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("9c8a6c")
	mat.albedo_texture = _soft_dot()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color("ffe2b0")
	mat.emission_energy_multiplier = 0.25
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	for i in 7:
		var m := MeshInstance3D.new()
		m.name = "飞蛾%d" % i
		m.mesh = quad
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)
		_moths.append(m)
		_moth_seed.append(Vector3(rng.randf_range(1.6, 3.1), rng.randf_range(0.18, 0.42), rng.randf() * TAU))

func _update_moths(season: int, bad_weather: bool) -> void:
	var lit := _lamp != null and _lamp.visible and _lamp.light_energy > 0.2
	var show := lit and season != 3 and not bad_weather
	for i in _moths.size():
		var m := _moths[i]
		if m.visible != show: m.visible = show
		if not show: continue
		var s := _moth_seed[i]
		var t := time * s.x + s.z
		var r := s.y * (0.8 + 0.3 * sin(t * 0.37))
		var p := LAMP + Vector3(cos(t) * r, sin(t * 1.7 + s.z) * 0.16 - 0.05, sin(t * 1.3) * r * 0.8)
		p += Vector3(sin(time * 23.0 + s.z * 7.0), sin(time * 19.0 + s.z * 3.0), cos(time * 21.0 + s.z)) * 0.012
		p.z = maxf(p.z, -7.7)  # 别钻进墙里
		m.position = p
		m.scale.x = 0.35 + 0.65 * absf(sin(time * 38.0 + s.z * 5.0))

# ---------------------------------------------------------------- 麻雀
class Bird:
	var root: Node3D
	var head: Node3D
	var tail: Node3D
	var wings: Array[Node3D] = []
	var voice: AudioStreamPlayer3D
	var state := 0  # 0 在地上，1 在飞，2 落在墙头
	var from: Vector3
	var to: Vector3
	var t := 0.0
	var dur := 1.0
	var arc := 0.0
	var wait := 0.0
	var peck := 0.0
	var chirp := 0.0
	var landing := 0  # 飞完以后：0 落地，2 落墙头

func _make_sparrows() -> void:
	for v in 3: _chirps.append(_chirp_sound(v))
	var brown := _mat(Color("8a5a36"))
	var dark := _mat(Color("5c3a22"))
	var belly := _mat(Color("d8c7a6"))
	var cheek := _mat(Color("efe9dc"))
	var black := _mat(Color("1e1a17"))
	for i in sparrows:
		var b := Bird.new()
		b.root = Node3D.new()
		b.root.name = "麻雀%d" % i
		add_child(b.root)
		_ball(b.root, Vector3(0, 0.055, 0), Vector3(0.055, 0.047, 0.08), brown)
		_ball(b.root, Vector3(0, 0.043, -0.01), Vector3(0.045, 0.036, 0.062), belly)
		b.head = Node3D.new()
		b.head.position = Vector3(0, 0.085, -0.062)
		b.root.add_child(b.head)
		_ball(b.head, Vector3.ZERO, Vector3(0.033, 0.031, 0.034), dark)
		for x in [-0.024, 0.024]:
			_ball(b.head, Vector3(x, -0.006, 0.002), Vector3(0.012, 0.016, 0.018), cheek)
			_ball(b.head, Vector3(x * 0.95, 0.004, -0.014), Vector3(0.0055, 0.0055, 0.0055), black)
		var beak := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.009
		cone.height = 0.022
		cone.radial_segments = 6
		cone.rings = 1
		beak.mesh = cone
		beak.material_override = black
		beak.rotation.x = -PI / 2
		beak.position = Vector3(0, -0.006, -0.036)
		b.head.add_child(beak)
		b.tail = Node3D.new()
		b.tail.position = Vector3(0, 0.065, 0.07)
		b.root.add_child(b.tail)
		_box(b.tail, Vector3(0, 0, 0.035), Vector3(0.034, 0.007, 0.075), dark)
		b.tail.rotation.x = 0.35
		for side in [-1.0, 1.0]:
			var w := Node3D.new()
			w.position = Vector3(side * 0.04, 0.072, -0.01)
			b.root.add_child(w)
			_box(w, Vector3(side * 0.035, 0, 0.02), Vector3(0.075, 0.006, 0.07), dark)
			b.wings.append(w)
		b.voice = _player3d(b.root, 0.6, 26.0, -9.0)
		b.root.position = _ground_spot()
		b.root.rotation.y = rng.randf() * TAU
		b.wait = rng.randf_range(0.2, 1.5)
		b.chirp = rng.randf_range(1.0, 6.0)
		_birds.append(b)

func _update_birds(dt: float, eye: Vector3, sun: float, wet: bool) -> void:
	# 天黑了、下雨了，麻雀都回窝
	var out := sun > -3.0 and not wet
	if _birds[0].root.visible != out:
		for b in _birds:
			b.root.visible = out
			if out: _settle(b, _ground_spot())
	if not out: return
	_flock_scare = maxf(_flock_scare - dt, 0.0)
	for b in _birds:
		var flat := Vector2(b.root.position.x - eye.x, b.root.position.z - eye.z).length()
		if b.state == 0 and flat < 2.6:
			_flock_scare = 3.0
		b.chirp -= dt
		if b.chirp <= 0:
			b.chirp = rng.randf_range(1.5, 5.0) if b.state == 2 else rng.randf_range(3.0, 9.0)
			b.voice.stream = _chirps[rng.randi() % _chirps.size()]
			b.voice.pitch_scale = rng.randf_range(0.9, 1.15)
			b.voice.play()
	for b in _birds:
		match b.state:
			0:
				if _flock_scare > 0:
					# 一只受惊，一群都飞
					_fly(b, _perch_spot(), 2)
					continue
				_ground(b, dt)
			1:
				b.t += dt / b.dur
				var s := smoothstep(0.0, 1.0, minf(b.t, 1.0))
				b.root.position = b.from.lerp(b.to, s) + Vector3.UP * b.arc * 4.0 * s * (1.0 - s)
				var flap := sin(time * 46.0) * 1.1
				b.wings[0].rotation.z = flap
				b.wings[1].rotation.z = -flap
				if b.t >= 1.0: _settle(b, b.to, b.landing)
			2:
				b.wait -= dt
				b.head.rotation.y = sin(time * 1.3 + b.from.x) * 0.8
				b.tail.rotation.x = 0.35 + 0.15 * maxf(sin(time * 3.1 + b.from.z), 0.0)
				var spot := _ground_spot()
				if b.wait <= 0 and Vector2(spot.x - eye.x, spot.z - eye.z).length() > 5.0:
					_fly(b, spot, 0)

func _ground(b: Bird, dt: float) -> void:
	b.wait -= dt
	if b.peck > 0:
		b.peck -= dt
		b.head.rotation.x = -0.9 * absf(sin(b.peck * 14.0))
		b.head.position.y = 0.085 - 0.02 * absf(sin(b.peck * 14.0))
		b.root.rotation.x = -0.25 * absf(sin(b.peck * 14.0))
		if b.peck <= 0:
			b.head.rotation.x = 0
			b.head.position.y = 0.085
			b.root.rotation.x = 0
	elif b.t < 1.0:
		# 蹦一下
		b.t += dt / b.dur
		var s := minf(b.t, 1.0)
		b.root.position = b.from.lerp(b.to, s) + Vector3.UP * b.arc * 4.0 * s * (1.0 - s)
	if b.wait > 0: return
	b.wait = rng.randf_range(0.25, 1.4)
	var roll := rng.randf()
	if roll < 0.55:
		var step := Vector3.FORWARD.rotated(Vector3.UP, b.root.rotation.y + rng.randf_range(-1.2, 1.2)) * rng.randf_range(0.1, 0.3)
		var dest := b.root.position + step
		var y := _floor_at(dest)
		if is_nan(y): return
		dest.y = y
		b.from = b.root.position
		b.to = dest
		b.t = 0.0
		b.dur = 0.17
		b.arc = 0.05
		b.root.rotation.y = atan2(-step.x, -step.z)
	elif roll < 0.9:
		b.peck = rng.randf_range(0.35, 0.8)
	else:
		b.head.rotation.y = rng.randf_range(-0.9, 0.9)

func _fly(b: Bird, dest: Vector3, landing: int) -> void:
	b.state = 1
	b.landing = landing
	b.from = b.root.position
	b.to = dest
	b.t = 0.0
	var d := b.from.distance_to(dest)
	b.dur = clampf(d / 5.0, 0.5, 3.0)
	b.arc = clampf(d * 0.2, 0.3, 1.5)
	b.root.rotation = Vector3(0, atan2(-(dest.x - b.from.x), -(dest.z - b.from.z)), 0)
	b.head.rotation = Vector3.ZERO
	b.peck = 0.0

func _settle(b: Bird, at: Vector3, state := 0) -> void:
	b.state = state
	b.root.position = at
	b.from = at
	b.to = at
	b.t = 1.0
	b.wait = rng.randf_range(8.0, 22.0) if state == 2 else rng.randf_range(0.3, 1.2)
	for w in b.wings: w.rotation.z = 0
	if state == 2:
		# 落在墙头、绳上，面朝院子
		b.root.rotation.y = atan2(-(CENTER.x - at.x), -(CENTER.z - at.z)) + rng.randf_range(-0.6, 0.6)

## 院子里能落脚的空地：躲开车、三轮、柴垛、猫窝和树根
func _ground_spot() -> Vector3:
	for i in 24:
		var p := Vector3(rng.randf_range(2.0, 11.5), 0, rng.randf_range(-5.2, 6.5))
		if p.x > 12.0 and p.z > -1.8 and p.z < 3.6: continue
		if p.x > 10.0 and p.z < -3.0: continue
		if Vector2(p.x - 3.1, p.z - 1.6).length() < 1.2: continue
		if Vector2(p.x - 1.2, p.z - 2.2).length() < 0.8: continue
		var y := _floor_at(p)
		if is_nan(y): continue
		p.y = y
		return p
	return Vector3(7, 0.0, 3)

## 墙头和空着的那根晾衣绳
func _perch_spot() -> Vector3:
	match rng.randi() % 3:
		0: return Vector3(17.98, 2.08, rng.randf_range(-6.0, 6.5))
		1: return Vector3(0.2, 2.07, rng.randf_range(-6.0, 7.0))
	var x := rng.randf_range(2.5, 15.5)
	return Vector3(x, line_y(x) + 0.005, -4.8)

func _floor_at(p: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to_global(p + Vector3.UP * 1.2), to_global(p + Vector3.DOWN * 0.3), 1))
	if hit.is_empty() or hit.normal.y < 0.8: return NAN
	var y := to_local(hit.position).y
	return y if y < 0.25 else NAN

# ---------------------------------------------------------------- 铁炉
func _make_stove() -> void:
	_slit = MeshInstance3D.new()
	_slit.name = "炉门缝"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.26, 0.045)
	_slit.mesh = quad
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.45, 0.12)
	_slit.material_override = glow
	_slit.position = Vector3(STOVE.x, 0.5, -11.3)
	add_child(_slit)
	var ash := MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(0.2, 0.03)
	ash.mesh = q2
	ash.material_override = glow
	_slit.add_child(ash)
	ash.position = Vector3(0, -0.23, 0)
	_fire = OmniLight3D.new()
	_fire.name = "炉火"
	_fire.add_to_group("自管灯")
	_fire.light_color = Color(1.0, 0.56, 0.26)
	_fire.omni_range = 2.8
	_fire.omni_attenuation = 1.6
	_fire.shadow_enabled = false
	_fire.position = Vector3(STOVE.x, 0.55, -11.0)
	add_child(_fire)
	_steam = CPUParticles3D.new()
	_steam.name = "水壶白气"
	var puff := QuadMesh.new()
	puff.size = Vector2(0.13, 0.13)
	var smoke := StandardMaterial3D.new()
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke.vertex_color_use_as_albedo = true
	smoke.albedo_texture = _soft_dot()
	puff.material = smoke
	_steam.mesh = puff
	_steam.amount = 14
	_steam.lifetime = 2.4
	_steam.direction = Vector3.UP
	_steam.spread = 12.0
	_steam.initial_velocity_min = 0.12
	_steam.initial_velocity_max = 0.24
	_steam.gravity = Vector3(0.02, 0.06, 0.0)
	_steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_steam.emission_sphere_radius = 0.03
	_steam.scale_amount_min = 0.6
	_steam.scale_amount_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 2.6))
	_steam.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	fade.add_point(0.15, Color(1, 1, 1, 0.4))
	_steam.color_ramp = fade
	_steam.position = KETTLE
	add_child(_steam)
	_crackle = _player3d(self, 1.1, 10.0, -11.0)
	_crackle.position = Vector3(STOVE.x, 0.5, -11.2)
	_crackle.stream = _crackle_sound()

## 冬天整天生火；春秋早晚生；夏天不生
func _stove_lit(season: int) -> bool:
	match season:
		3: return true
		0, 2: return day.hour < 9.0 or day.hour >= 17.0
	return false

func _update_stove(dt: float, season: int) -> void:
	var on := _stove_lit(season)
	if _fire.visible != on:
		_fire.visible = on
		_slit.visible = on
		_steam.emitting = on
		if on: _crackle.play()
		else: _crackle.stop()
	if not on: return
	var flicker := 0.55 + 0.25 * sin(time * 7.3) * sin(time * 3.1 + 1.0) + 0.12 * sin(time * 17.0) + rng.randf_range(-0.06, 0.06)
	_fire.light_energy = lerpf(_fire.light_energy, flicker * day.lamp_scale, minf(dt * 12.0, 1.0))
	(_slit.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.36 + 0.2 * flicker, 0.08) * (0.8 + 0.5 * flicker)

# ---------------------------------------------------------------- 摆钟
func _make_clock() -> void:
	# 找前屋东墙：从屋里往东打一条线，钟挂在碰到的墙面上
	var at := Vector3(8.42, 1.92, -9.7)
	var facing := Vector3.LEFT
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to_global(Vector3(7.3, 1.92, -9.7)), to_global(Vector3(9.3, 1.92, -9.7)), 1))
	if not hit.is_empty():
		at = to_local(hit.position)
		facing = (global_basis.inverse() * hit.normal).normalized()
	_clock = Node3D.new()
	_clock.name = "摆钟"
	add_child(_clock)
	_clock.position = at
	_clock.basis = Basis.looking_at(-facing, Vector3.UP)  # 局部 +Z 朝屋里
	var wood := _mat(Color("5b321d"))
	wood.roughness = 0.55
	var brass := _mat(Color("d6a84a"))
	brass.metallic = 0.85
	brass.roughness = 0.3
	var cream := _mat(Color("f4ecd8"))
	var ink := _mat(Color("221a14"))
	var back := _mat(Color("2b1a12"))
	_box(_clock, Vector3(0, 0, 0.045), Vector3(0.34, 0.68, 0.09), wood)
	_box(_clock, Vector3(0, 0.36, 0.05), Vector3(0.4, 0.05, 0.1), wood)
	_box(_clock, Vector3(0, -0.36, 0.05), Vector3(0.38, 0.04, 0.1), wood)
	var face := Vector3(0, 0.16, 0.092)
	_disc(_clock, face - Vector3(0, 0, 0.003), 0.142, brass)
	_disc(_clock, face, 0.128, cream)
	for i in 12:
		var a := TAU * i / 12.0
		var mark := _box(_clock, face + Vector3(sin(a), cos(a), 0) * 0.108 + Vector3(0, 0, 0.002), Vector3(0.007, 0.022 if i % 3 else 0.03, 0.003), ink)
		mark.rotation.z = -a
	_box(_clock, Vector3(0, -0.15, 0.089), Vector3(0.25, 0.32, 0.004), back)
	_hour_hand = Node3D.new()
	_hour_hand.position = face + Vector3(0, 0, 0.006)
	_clock.add_child(_hour_hand)
	_box(_hour_hand, Vector3(0, 0.03, 0), Vector3(0.012, 0.07, 0.003), ink)
	_minute_hand = Node3D.new()
	_minute_hand.position = face + Vector3(0, 0, 0.009)
	_clock.add_child(_minute_hand)
	_box(_minute_hand, Vector3(0, 0.045, 0), Vector3(0.008, 0.1, 0.003), ink)
	_disc(_clock, face + Vector3(0, 0, 0.012), 0.009, brass)
	_pendulum = Node3D.new()
	_pendulum.position = Vector3(0, 0.0, 0.095)
	_clock.add_child(_pendulum)
	_box(_pendulum, Vector3(0, -0.12, 0), Vector3(0.008, 0.22, 0.003), brass)
	_disc(_pendulum, Vector3(0, -0.24, 0.002), 0.045, brass)
	# 玻璃门框
	for x in [-0.13, 0.13]: _box(_clock, Vector3(x, -0.15, 0.093), Vector3(0.014, 0.33, 0.008), wood)
	for y in [0.015, -0.315]: _box(_clock, Vector3(0, y, 0.093), Vector3(0.27, 0.014, 0.008), wood)
	_ticks = [_tick_sound(2500.0), _tick_sound(1900.0)]
	_tick = _player3d(_clock, 0.5, 7.0, -16.0)
	_tick.position = Vector3(0, 0, 0.1)
	_gong = _player3d(_clock, 1.6, 22.0, -6.0)
	_gong.position = Vector3(0, -0.1, 0.1)
	_gong.stream = _gong_sound()

func _update_clock(dt: float) -> void:
	var h := day.hour
	_hour_hand.rotation.z = -TAU * fmod(h, 12.0) / 12.0
	_minute_hand.rotation.z = -TAU * fmod(h, 1.0)
	# 摆两秒一个来回，摆到中间嗒一声
	var swing := sin(time * PI)
	_pendulum.rotation.z = 0.16 * swing
	var beat := floori(time)
	if beat != _beat:
		_beat = beat
		_tick.stream = _ticks[beat % 2]
		_tick.play()
	# 整点敲钟。拨时间时一跳好几个钟头，就不敲了
	if _last_hour >= 0 and floorf(h) != floorf(_last_hour) and absf(h - _last_hour) < 0.25:
		var whole := posmod(int(floorf(h)), 24)
		_strikes = 12 if whole % 12 == 0 else 1
		_strike_wait = 0.0
	_last_hour = h
	if _strikes > 0:
		_strike_wait -= dt
		if _strike_wait <= 0:
			_gong.play()
			_strikes -= 1
			_strike_wait = 1.6

# ---------------------------------------------------------------- 老树
func _make_tree() -> void:
	_rustle = _player3d(self, 3.0, 24.0, -14.0)
	_rustle.position = CANOPY
	_rustle.stream = _rustle_sound()
	_rustle.play()
	_leaves = CPUParticles3D.new()
	_leaves.name = "落叶"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.055)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = _soft_dot()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.45
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.9
	quad.material = mat
	_leaves.mesh = quad
	_leaves.amount = 28
	_leaves.lifetime = 7.0
	_leaves.preprocess = 7.0
	_leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_leaves.emission_box_extents = Vector3(2.4, 0.5, 2.4)
	_leaves.direction = Vector3(1, -0.2, 0.3)
	_leaves.spread = 50.0
	_leaves.initial_velocity_min = 0.05
	_leaves.initial_velocity_max = 0.3
	_leaves.gravity = Vector3(0.05, -0.32, 0.03)
	_leaves.damping_min = 0.2
	_leaves.damping_max = 0.5
	_leaves.angle_min = -180.0
	_leaves.angle_max = 180.0
	_leaves.angular_velocity_min = -160.0
	_leaves.angular_velocity_max = 160.0
	_leaves.scale_amount_min = 0.7
	_leaves.scale_amount_max = 1.3
	var tint := Gradient.new()
	tint.set_color(0, Color("e3a12b"))
	tint.set_color(1, Color("b4521c"))
	tint.add_point(0.5, Color("d9c24a"))
	_leaves.color_initial_ramp = tint
	_leaves.position = CANOPY
	_leaves.emitting = false
	add_child(_leaves)

func _update_tree(season: int, sun: float) -> void:
	var autumn := day.climate.z > 0.5
	if _leaves.emitting != autumn: _leaves.emitting = autumn
	var wind := clampf(day.climate.x, 0.0, 2.0)
	var gain := 0.22 + 0.5 * wind + 0.1 * sin(time * 0.21)
	if season == 3: gain *= 0.35  # 冬天叶子落了，只剩枝条响
	if sun < -6.0: gain *= 0.7
	_rustle.volume_db = -14.0 + linear_to_db(gain)

# ---------------------------------------------------------------- 小工具
func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m

func _ball(parent: Node3D, at: Vector3, radius: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 10
	s.rings = 6
	m.mesh = s
	m.material_override = mat
	m.position = at
	m.scale = radius
	parent.add_child(m)
	return m

func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = at
	parent.add_child(m)
	return m

## 朝 +Z 的圆片
func _disc(parent: Node3D, at: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = 0.004
	c.radial_segments = 32
	c.rings = 1
	m.mesh = c
	m.material_override = mat
	m.position = at
	m.rotation.x = PI / 2
	parent.add_child(m)
	return m

func _player3d(parent: Node3D, unit: float, reach: float, db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = BUS
	p.unit_size = unit
	p.max_distance = reach
	p.volume_db = db
	p.attenuation_filter_cutoff_hz = 9000.0
	parent.add_child(p)
	return p

func _soft_dot() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 32
	t.height = 32
	return t

# ---------------------------------------------------------------- 现算的声音
static func _pack(samples: PackedFloat32Array, rate: int, loop := false) -> AudioStreamWAV:
	var peak := 0.0001
	for v in samples: peak = maxf(peak, absf(v))
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, clampi(int(samples[i] / peak * 26000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav

## 麻雀叫：两到四声往下滑的短哨
func _chirp_sound(variant: int) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = 90 + variant
	var rate := 32000
	var out := PackedFloat32Array()
	var phase := 0.0
	for n in r.randi_range(2, 4):
		var length := r.randf_range(0.045, 0.085)
		var hi := r.randf_range(4300.0, 5600.0)
		var lo := r.randf_range(2700.0, 3500.0)
		var count := int(length * rate)
		for i in count:
			var u := float(i) / count
			var f := lerpf(hi, lo, u * u) + 260.0 * sin(u * 70.0)
			phase += TAU * f / rate
			out.append(sin(phase) * pow(sin(PI * u), 0.6) + 0.25 * sin(phase * 2.0) * sin(PI * u))
		for i in int(r.randf_range(0.03, 0.07) * rate): out.append(0.0)
	return _pack(out, rate)

## 摆钟嗒、嗒
func _tick_sound(pitch: float) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = int(pitch)
	var rate := 22050
	var out := PackedFloat32Array()
	for i in int(0.06 * rate):
		var t := float(i) / rate
		out.append((r.randf_range(-1, 1) * 0.6 * exp(-t * 900.0)) + sin(TAU * pitch * t) * exp(-t * 160.0) * 0.8 + sin(TAU * pitch * 1.7 * t) * exp(-t * 260.0) * 0.3)
	return _pack(out, rate)

## 钟敲一下：当——
func _gong_sound() -> AudioStreamWAV:
	var rate := 22050
	var out := PackedFloat32Array()
	var f0 := 196.0
	var partials := [[1.0, 1.0, 0.9], [2.01, 0.5, 1.4], [2.76, 0.45, 2.0], [5.4, 0.22, 3.2], [8.93, 0.1, 5.0]]
	for i in int(2.8 * rate):
		var t := float(i) / rate
		var v := 0.0
		for p in partials:
			v += sin(TAU * f0 * p[0] * t + 0.4 * sin(TAU * 4.7 * t)) * p[1] * exp(-t * p[2])
		v *= minf(t * 400.0, 1.0)
		out.append(v)
	return _pack(out, rate)

## 炉火：低低的呼呼声，夹着噼啪，再垫一层水壶的嘶嘶
func _crackle_sound() -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = 4417
	var rate := 22050
	var count := 5 * rate
	var out := PackedFloat32Array()
	out.resize(count)
	var low := 0.0
	var low2 := 0.0
	var prev := 0.0
	for i in count:
		var n := r.randf_range(-1, 1)
		low = lerpf(low, n, 0.02)
		low2 = lerpf(low2, low, 0.05)
		var hiss := n - prev
		prev = n
		var t := float(i) / count
		out[i] = low2 * 14.0 * (0.8 + 0.2 * sin(TAU * 3.0 * t)) + hiss * 0.012 * (0.7 + 0.3 * sin(TAU * 2.0 * t))
	var pops := 0
	while pops < 45:
		var at := r.randi_range(0, count - 1)
		var big := r.randf() < 0.2
		var length := int(rate * (0.03 if big else 0.012))
		var gain := r.randf_range(0.5, 1.0) * (1.0 if big else 0.45)
		var tone := r.randf_range(500.0, 1800.0)
		for j in length:
			var k := (at + j) % count
			var tt := float(j) / rate
			out[k] += (r.randf_range(-1, 1) * 0.5 + sin(TAU * tone * tt) * 0.6) * gain * exp(-tt * (140.0 if big else 400.0))
		pops += 1
	return _pack(out, rate, true)

## 树叶沙沙：带通的噪声，一阵紧一阵松，首尾接得上
func _rustle_sound() -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = 3307
	var rate := 22050
	var count := 8 * rate
	var out := PackedFloat32Array()
	out.resize(count)
	var a := 0.0
	var b := 0.0
	for i in count:
		var n := r.randf_range(-1, 1)
		a = lerpf(a, n, 0.18)
		b = lerpf(b, a, 0.06)
		var t := float(i) / count
		var gust := 0.55 + 0.25 * sin(TAU * t + 0.5) + 0.15 * sin(TAU * 3.0 * t + 1.3) + 0.1 * sin(TAU * 7.0 * t)
		var flutter := 0.75 + 0.25 * sin(TAU * 61.0 * t) * sin(TAU * 13.0 * t)
		out[i] = (a - b) * gust * flutter
	return _pack(out, rate, true)
