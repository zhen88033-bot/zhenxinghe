extends Node3D
## 屋里、楼道里的光：不吃户外的天光，自己有一层环境光；窗边补一片天光，随天色变亮变暗、变冷变暖。
## 用法：add_child 以后 room(...) 圈出一块地方，window(...) 在窗里头放一盏天光，lamp(...) 登记白天该收一收的灯。
const STEP := .4          # 隔多久看一次天色，秒
const INDOOR := 1 << 11  # 室内的东西归这个渲染层：设置里关了日光阴影时，太阳和月亮不照它，免得穿墙晒进来
const DAY := Color("f1f1ec")
const LAMP := Color("ffdcb0")
const DUSK := Color("ffc79a")
var _probes := []         # [探针, 白天多亮, 点灯多亮, 点着灯没有（没有就一直算点着）]
var _windows := []        # [灯, 正午多亮]
var _lamps := []          # [灯, 晚上多亮, 白天留几成]
var _day: DayNight
var _wait := 0.0
var _seen := -1.0         # 上回拍反射时的亮度
var _shots := 0
var lamplight := LAMP     ## 点着灯时屋里映出来的颜色，办公楼的灯白一些
var level := 0.0          ## 窗外有多亮，0 到 1

func _ready() -> void:
	name = "室内光"
	var up := get_parent()
	while up and not up is City: up = up.get_parent()
	if up and up.travel: _day = up.travel.day_night
	_update()

## 圈出一块室内。eye 是拍反射的位置，lit 返回屋里点着灯没有
func room(box: AABB, eye: Vector3, day: float, night: float, shine := .5, lit := Callable()) -> void:
	var p := ReflectionProbe.new()
	p.position = box.get_center()
	p.size = box.size
	p.origin_offset = eye - box.get_center()
	p.interior = true
	p.blend_distance = .05
	p.intensity = shine
	p.max_distance = 14
	p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.add_to_group("自管灯")  # 开场就在的，别让 昼夜.gd 也来调
	add_child(p)
	_probes.append([p, day, night, lit])

## node 和它底下的网格都算室内的
static func indoors(node: Node) -> void:
	if node is GeometryInstance3D: node.layers = INDOOR
	for child in node.get_children(): indoors(child)

## 窗里头的天光，朝 look 方向照
func window(at: Vector3, look: Vector3, reach: float, energy: float) -> void:
	var l := SpotLight3D.new()
	l.spot_range = reach
	l.spot_angle = 78
	l.spot_angle_attenuation = .7
	l.spot_attenuation = .9
	l.light_specular = .15
	l.distance_fade_enabled = true
	l.distance_fade_begin = 18
	l.distance_fade_length = 6
	l.add_to_group("自管灯")
	add_child(l)
	l.position = at
	l.basis = Basis.looking_at(look.normalized(), Vector3.UP if absf(look.normalized().y) < .95 else Vector3.BACK)
	_windows.append([l, energy])

func lamp(l: Light3D, by_day: float) -> void:
	_lamps.append([l, l.light_energy, by_day])

func _process(dt: float) -> void:
	_wait -= dt
	if _wait > 0: return
	_wait = STEP
	_update()

func _update() -> void:
	level = 1.0
	var warm := 0.0
	if _day:
		level = smoothstep(-6.0, 16.0, _day.sun_height) * (.55 if _day.sky_state.y > 0 else 1.0)
		for sun: DirectionalLight3D in [_day.sunlight, _day.starlight]:
			sun.light_cull_mask = sun.light_cull_mask | INDOOR if sun.shadow_enabled else sun.light_cull_mask & ~INDOOR
		warm = 1.0 - smoothstep(2.0, 18.0, _day.sun_height)
	var sky := Color("dfe9f5").lerp(DUSK, warm * .7)
	for q in _windows:
		q[0].visible = level > .02
		q[0].light_energy = q[1] * level
		q[0].light_color = sky
	for q in _lamps: q[0].light_energy = q[1] * lerpf(1.0, q[2], level)
	for q in _probes:
		var on: float = 1.0 if not q[3].is_valid() or q[3].call() else .22
		var by_lamp: float = q[2] * on * lerpf(1.0, .5, level)
		var by_sky: float = q[1] * level
		var total := by_lamp + by_sky
		q[0].ambient_color = lamplight.lerp(DAY.lerp(sky, .35), by_sky / maxf(total, .001))
		q[0].ambient_color_energy = maxf(total, .015)
	# 反射是拍下来的，陈设摆齐、天色变了要重拍
	_shots += 1
	if absf(level - _seen) > .25 or _shots == 8:
		_seen = level
		for q in _probes:
			q[0].update_mode = ReflectionProbe.UPDATE_ALWAYS
			q[0].update_mode = ReflectionProbe.UPDATE_ONCE
