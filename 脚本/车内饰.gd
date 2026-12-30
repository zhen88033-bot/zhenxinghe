extends Node3D
## 车里能动、能操作的东西。模型由 工具/车内.gd 做好，这里让指针、方向盘、踏板、挡把跟着车走，
## 坐在车里时准星对着哪样东西，按 E 或点左键就动哪样；不对着东西时按 E 照旧下车。都不占手，边开边能按。
## 名字以「开关_」打头的节点是能对准的地方，「字_」是屏上会变的字，「针_」是表针。
const FONT := preload("res://资源/字体.tres")
const HORN := preload("res://资源/街声/鸣笛.wav")
const WIND := preload("res://资源/街声/风.wav")
const CLICK := preload("res://资源/声音/click.wav")
const STATIONS := [["收音机 关", "", ""], ["FM 88.6", "星兜沟人民广播", "res://资源/声音/星兜沟.ogg"], ["FM 102.1", "青城音乐台", "res://资源/声音/青城漫步.ogg"]]
const REACH := 1.5           # 坐着伸手、探身够得着多远
const SWEEP := deg_to_rad(270.0)
const GEARS := {"皮卡":4, "跑车":6, "流星":7, "逐日":7, "破晓":8, "面包":5, "货车":5, "消防车":5}   # 没写的是六挡
const TOP := {"皮卡":[140.0, 6.0], "跑车":[240.0, 8.0], "流星":[320.0, 8.0], "逐日":[480.0, 8.0], "破晓":[1200.0, 8.0], "面包":[140.0, 5.0], "货车":[140.0, 5.0], "消防车":[140.0, 5.0]}   # 没写的到 200
const TINTS := {"皮卡":[Color("ffbe78"), Color("ffc466")], "跑车":[Color("ff6a4a"), Color("ffe9e0")], "流星":[Color("4fa8ff"), Color("dff1ff")], "逐日":[Color("ffa23c"), Color("ffe6c0")], "破晓":[Color("37cfff"), Color("a9f2ff")],
	"越野":[Color("ffb765"), Color("ffe9cf")], "两厢":[Color("6fe3e0"), Color("d9fffb")], "出租":[Color("7fe0c8"), Color("ff7a5a")], "警车":[Color("6ea2ff"), Color("dbe7ff")], "消防车":[Color("ff8a4a"), Color("ffd9b8")]}   # 腿边的光、屏上的字
const MANUAL := ["皮卡", "面包", "货车", "消防车"]
const OPEN_TOP := ["跑车", "流星", "逐日"]
## 四挡手动挡的位置：前后、左右
const GATE := {"P":Vector2.ZERO, "1":Vector2(-1,-1), "2":Vector2(1,-1), "3":Vector2(-1,0), "4":Vector2(1,0), "R":Vector2(1,1)}

class Spot extends Node3D:
	var cabin
	var kind := ""
	var r := 0.05
	func prompt() -> String: return cabin.prompt_of(kind)
	func use() -> void: cabin.operate(kind)

var kind := ""               # 哪辆车
var car: DriveVehicle
var spots: Array[Spot] = []
var open := {}               # 手套箱、遮阳板、车窗：0 关 1 开，正在往那边走
var _at := {}                # 眼下开到哪儿了
var station := 0
var hazard := false
var dome := false
var aside := false           # 坐在副驾
var gas := 0.0
var braking := false
var gear := "P"
var rev := 0.0
var _idle := 9.0
var _blink := 0.0
var _lit := 0.0
var _greet := 0.0            # 天黑上车，顶灯先替你亮一会儿
var _said := 0.0
var _parts := {}
var _labels := {}
var _lamps: Array[MeshInstance3D] = []
var _amber: StandardMaterial3D
var _dome_light: OmniLight3D
var _dash_light: OmniLight3D
var _radio: AudioStreamPlayer3D
var _horn: AudioStreamPlayer3D
var _tick: AudioStreamPlayer3D
var _wind: AudioStreamPlayer
var _mirrors: Array[RearMirror] = []
var _frame := 0
var day: DayNight
var floor_y := 0.0           # 脚底下的地板
var meter := -1.0             # 出租车计价器跳到多少，负的是没打表
var _ran := 0.0

func setup(which: String, vehicle: DriveVehicle) -> void:
	kind = which
	car = vehicle
	for n in find_children("*", "", true, false):
		var t := str(n.name)
		if n is MeshInstance3D:
			if not t.begins_with("皮") or t == "皮卡": _parts[t] = n
		elif t.begins_with("开关_") or t.begins_with("换座"):
			var s := Spot.new()
			s.cabin = self
			s.kind = t.trim_prefix("开关_")
			s.r = n.get_meta("r")
			n.add_child(s)
			spots.append(s)
	for k in ["手套箱", "遮阳板左", "遮阳板右", "车窗左", "车窗右"]:
		if _parts.has(k):
			open[k] = false
			_at[k] = 0.0
	var seat := get_node_or_null("换座左")
	if seat:
		var under: AABB = _parts["静"].mesh.get_aabb()
		floor_y = maxf(under.position.y,seat.position.y-0.45)
	_rest()
	set_process(false)

## 有人坐进来：灯、声音、镜子这时才建，停着的车不占这些
func enter() -> void:
	day = get_tree().get_first_node_in_group("天气时钟")
	if not _horn: _build()
	aside = false
	meter = -1.0
	_idle = 9.0
	_greet = 5.0 if day and day.sun_height < 0.0 else 0.0
	_said = 0.0
	set_process(true)
	_write()

func leave() -> void:
	set_process(false)
	if aside: _slide()
	hazard = false
	dome = false
	_greet = 0.0
	tune(0)
	_wind.stop()
	_dome_light.hide()
	_dash_light.hide()
	for l in _lamps: l.hide()
	car.muffle = 0.0
	_shine(0.0)
	_rest()
	for n in _labels.values(): n.hide()
	_mirror(false)

func _build() -> void:
	_horn = _sound(HORN, Vector3(1.6, 0.6, 0), 4.0)
	_horn.unit_size = 14
	_tick = _sound(CLICK, Vector3(0.5, 0.9, -0.3), -14.0)
	_radio = _sound(null, Vector3(0.5, 0.9, 0), 0.0)
	_radio.unit_size = 3.0
	_radio.max_distance = 40
	_radio.finished.connect(func(): if station: _radio.play())
	_wind = AudioStreamPlayer.new()
	_wind.stream = WIND
	_wind.volume_db = -60
	add_child(_wind)
	_wind.finished.connect(func(): if is_processing(): _wind.play())
	_dome_light = OmniLight3D.new()
	_dome_light.light_color = Color(1, 0.88, 0.70) if kind != "破晓" else Color(0.80, 0.93, 1)
	_dome_light.light_energy = 0.9
	_dome_light.omni_range = 1.7
	_dome_light.light_specular = 0.3
	add_child(_dome_light)
	_dome_light.position = to_local(_parts["灯片"].global_position) + Vector3(-0.02, -0.06, 0)
	_dash_light = OmniLight3D.new()   # 仪表、氛围灯映在腿边的那点光
	_dash_light.light_color = TINTS.get(kind,[Color("ffd9a0")])[0]
	_dash_light.light_energy = 0.0
	_dash_light.omni_range = 1.3
	_dash_light.light_specular = 0.0
	add_child(_dash_light)
	_dash_light.position = Vector3(get_node("盘座").position.x + 0.20, get_node("盘座").position.y - 0.20, 0)
	for l in [_dome_light, _dash_light]:
		l.shadow_enabled = false
		l.hide()
	_amber = StandardMaterial3D.new()
	_amber.albedo_color = Color("ff9a1c")
	_amber.emission_enabled = true
	_amber.emission = Color("ff8a10")
	_amber.emission_energy_multiplier = 5.0
	for n in get_children():
		var t := str(n.name)
		if t.begins_with("闪_"):
			var mi := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.024, 0.04, 0.16)
			b.material = _amber
			mi.mesh = b
			mi.hide()
			n.add_child(mi)
			_lamps.append(mi)
		elif t.begins_with("字_"):
			var l := Label3D.new()
			l.font = FONT
			l.font_size = 48
			l.outline_size = 0
			l.pixel_size = n.get_meta("size") / 48.0
			l.line_spacing = -6
			l.shaded = false
			l.double_sided = false
			l.modulate = TINTS.get(kind,[0,Color("f0f4ff")])[1]
			l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			l.basis = Basis(Vector3.UP, n.get_meta("turn")) * Basis(Vector3.BACK, n.get_meta("tilt")) * Basis(Vector3.UP, -PI / 2)
			n.add_child(l)
			_labels[t.trim_prefix("字_")] = l

func _sound(what: AudioStream, at: Vector3, db: float) -> AudioStreamPlayer3D:
	var s := AudioStreamPlayer3D.new()
	s.stream = what
	s.volume_db = db
	s.bus = "Trike" if AudioServer.get_bus_index("Trike") >= 0 else "Master"
	add_child(s)
	s.position = at
	return s

# ───────── 对准、操作 ─────────
## 从 from 往 way 看，手边最正对着的那样东西
func pick(from: Vector3, way: Vector3) -> Node3D:
	var best: Spot = null
	var close := 1.0
	for s in spots:
		if s.kind.begins_with("换座"):   # 只能换到另一个座上，别的东西优先
			if (s.kind == "换座右") == aside or s.r == 0: continue
		var v := s.global_position - from
		var along := v.dot(way)
		if along < 0.08 or along > (1.95 if kind in ["货车", "消防车"] else REACH): continue
		var off := (v - way * along).length() / s.r
		if s.kind.begins_with("换座"): off = off * 0.2 + 0.79 if off < 1 else 9.0
		if off < close:
			close = off
			best = s
	return best

func prompt_of(what: String) -> String:
	match what:
		"喇叭": return "按喇叭"
		"收音机": return "换台" if station else "打开收音机"
		"双闪": return "关双闪" if hazard else "开双闪"
		"顶灯": return "关顶灯" if dome or _greet > 0 else "开顶灯"
		"车灯", "车灯钮": return "关车灯" if car.lamp else "开车灯"
		"雨刷", "雨刷钮": return "雨刷：" + ("停" if _wiping() else "刮")
		"开门左", "开门右", "开门盖": return "开门下车" if what != "开门盖" else "掀开座舱盖下车"
		"计价器": return "停表，清零" if meter >= 0 else "按下计价器"
		"警灯": return "关警笛" if car.siren else "拉警笛"
		"换座左": return "坐回驾驶位"
		"换座右": return "坐到副驾"
	var name_ := what.left(-1) if what.right(1) in ["左", "右"] else what
	if name_ == "车窗": return "升起车窗" if open[what] else "摇下车窗"
	if name_ == "遮阳板": return "收起遮阳板" if open[what] else "放下遮阳板"
	return ("合上" if open.get(what, false) else "打开") + name_

func operate(what: String) -> void:
	match what:
		"喇叭": honk()
		"收音机": tune((station + 1) % STATIONS.size())
		"双闪":
			hazard = not hazard
			_blink = 0.0
		"顶灯":
			dome = not (dome or _greet > 0)
			_greet = 0.0
		"车灯", "车灯钮": car.lamp = not car.lamp
		"雨刷", "雨刷钮":
			var w := _wiper()
			if w: w.manual = not w.manual
		"开门左", "开门右", "开门盖":
			car.near_side = 1.0 if what == "开门右" else -1.0
			car.leave()
			if car.rider: car.near_side = 1.0 if aside else -1.0
			return
		"计价器":
			meter = -1.0 if meter >= 0 else 0.0
			_ran = 0.0
			_write()
		"警灯":
			car.siren = not car.siren
			car.by_hand = true
		"换座左", "换座右":
			if absf(car.speed) > 0.5:
				car.rider.notice.emit("停稳了再换座")
				return
			_slide()
			car.rider.notice.emit("坐到了副驾，要开车得坐回驾驶位" if aside else "坐回驾驶位")
		_: open[what] = not open[what]
	if what != "喇叭": _tick.play()

func _wiper() -> Node: return car.get_node_or_null("车架/雨刷")
func _wiping() -> bool:
	var w := _wiper()
	return w != null and w.manual

func honk() -> void:
	_horn.play()
	_press = 1.0
	# 车头前面走路的人听见了，停下来看你一眼
	var dream := get_tree().get_first_node_in_group("枕河")
	var flow = dream.get_parent().get_node_or_null("远行/街上") if dream else null
	if flow == null: return
	for a in flow.people:
		var v: Vector3 = car.global_transform.affine_inverse() * a.global_position
		if a.visible and not a.fall and v.x > 0 and v.x < 16 and absf(v.z) < 4.5: a.stun = maxf(a.stun, 1.6)
var _press := 0.0

func tune(n: int) -> void:
	station = n
	var music := get_node_or_null("/root/BackgroundMusic")
	if music: music.duck(n > 0)   # 车里放着歌，背景音乐先停
	_radio.stop()
	if n:
		_radio.stream = load(STATIONS[n][2])
		_radio.volume_linear = maxf(0.2, float(car.rider.preferences.get("music", 35)) / 100.0) * 1.3 if car.rider else 0.4
		_radio.play()
	if is_processing(): _write()

## 在两个前座之间挪
func _slide() -> void:
	var eye: Marker3D = car.get_node("车架/眼睛")
	var from := eye.global_position
	aside = not aside
	eye.position.z = -eye.position.z
	car.near_side = 1.0 if aside else -1.0
	if car.rider: car.rider.shift_eye(from - eye.global_position)

# ───────── 每一帧 ─────────
func _process(dt: float) -> void:
	if not car or not car.rider: return
	var going := absf(car.speed)
	_idle = 0.0 if going > 0.15 or gas != 0 else _idle + dt
	var kmh := going * 3.6
	# 挡位、转速：按极速平分几挡，换挡时转速落一下
	var many: int = GEARS.get(kind,6)
	var share := clampf(going / car.max_speed, 0, 1) * many
	var n := mini(floori(share), many - 1)
	gear = "P" if _idle > 0.8 else ("R" if car.speed < -0.05 or gas < 0 and going < 0.1 else str(n + 1))
	var want := 0.13 if gear == "P" else 0.13 + 0.10 * absf(gas) + 0.62 * (share - n) * (0.8 + 0.2 * absf(gas)) + (0.10 if n else 0.0)
	if car.fuel <= 0 or car.condition <= 0: want = 0.0
	rev = lerpf(rev, want, 1 - exp(-dt * 9))
	_needle("车速", kmh / TOP.get(kind,[200.0])[0])
	_needle("转速", rev)
	_needle("油量", car.fuel / 100.0)
	_needle("水温", 0.46 + 0.12 * going / car.max_speed)
	if kind == "消防车": _needle("水量", car.water / 100.0)
	if meter >= 0: _ran += going * dt
	(_parts["盘"] as Node3D).rotation.x = car.steer * 2.4
	_press = move_toward(_press, 0, dt * 4)
	_parts["盘"].position.x = 0.006 * _press
	_ease("油门", -0.30 * maxf(0, absf(gas) if not braking else 0.0), dt, 12)
	_ease("刹车", -0.28 * float(braking or gas * car.speed < -0.2), dt, 12)
	if _parts.has("离合"): _ease("离合", -0.3 * float(gear != "P" and share - n < 0.08), dt, 14)
	if _parts.has("手刹"): _ease("手刹", -0.42 if gear == "P" else 0.0, dt, 6)
	if _parts.has("推杆"): _ease("推杆", (0.45 if gear == "P" else 0.2 - 0.35 * maxf(0, gas)) - (0.35 if car.get("boosting") else 0.0), dt, 7)
	if _parts.has("挡把"):
		var lever: Node3D = _parts["挡把"]
		if kind in MANUAL:
			var g: Vector2 = GATE.get(gear, Vector2.ZERO)
			lever.rotation.z = lerpf(lever.rotation.z, 0.12 + g.x * 0.13, 1 - exp(-dt * 12))
			lever.rotation.x = lerpf(lever.rotation.x, g.y * 0.10, 1 - exp(-dt * 12))
		else: _ease("挡把", {"P":-0.20, "R":-0.06}.get(gear, 0.20), dt, 10)
	for k: String in open:
		_at[k] = move_toward(_at[k], float(open[k]), dt * (0.55 if k.begins_with("车窗") else 2.6))
		_pose(k)
	for k in ["车灯", "双闪", "雨刷", "顶灯"]:
		if _parts.has("拨_" + k): _ease("拨_" + k, -0.42 if {"车灯":car.lamp, "双闪":hazard, "雨刷":_wiping(), "顶灯":dome}[k] else 0.42, dt, 18)
	_lights(dt)
	_hush(going)
	_said -= dt
	if _said <= 0:
		_said = 0.2
		_write()
	_reflect()

func _needle(name_: String, v: float) -> void:
	var n: Node3D = _parts.get("针_" + name_)
	if n: n.rotation.x = (clampf(v, 0, 1.03) - 0.5) * SWEEP

func _ease(name_: String, to: float, dt: float, k: float) -> void:
	var n: Node3D = _parts[name_]
	n.rotation.z = lerpf(n.rotation.z, to, 1 - exp(-dt * k))

func _pose(k: String) -> void:
	var t := smoothstep(0, 1, _at[k])
	if k == "手套箱": _parts[k].rotation.z = 1.25 * t
	elif k.begins_with("遮阳板"): _parts[k].rotation.z = 1.75 * t
	else: _parts[k].position.y = -0.52 * _at[k]

## 熄火时各样东西的样子
func _rest() -> void:
	for k in ["车速", "转速", "油量", "水温", "水量"]: _needle(k, 0)
	_parts["盘"].rotation.x = 0
	for k in ["油门", "刹车", "离合"]: if _parts.has(k): _parts[k].rotation.z = 0
	if _parts.has("手刹"): _parts["手刹"].rotation.z = -0.42
	if _parts.has("推杆"): _parts["推杆"].rotation.z = 0.45
	if _parts.has("挡把"): _parts["挡把"].rotation = Vector3(0, 0, 0.12 if kind in MANUAL else -0.20)
	for k in ["车灯", "双闪", "雨刷", "顶灯"]: if _parts.has("拨_" + k): _parts["拨_" + k].rotation.z = 0.42
	for k in open: _pose(k)
	_parts["灯片"].hide()
	gear = "P"
	rev = 0.0

func _shine(v: float) -> void:
	_lit = v
	for n: MeshInstance3D in _parts.values(): n.set_instance_shader_parameter("lit", v)

func _lights(dt: float) -> void:
	_greet = maxf(0, _greet - dt)
	var on := dome or _greet > 0
	_dome_light.visible = on
	_dome_light.light_energy = 0.9 * (1.0 if dome else minf(1, _greet))
	_parts["灯片"].visible = on
	var want := 1.0 if car.lamp else 0.30
	if absf(want - _lit) > 0.001: _shine(move_toward(_lit, want, dt * 2.5))
	_dash_light.visible = car.lamp
	_dash_light.light_energy = 0.30 * _lit
	var flash := false
	if hazard:
		var old := _blink
		_blink = fposmod(_blink + dt / 0.72, 1.0)
		flash = _blink < 0.5
		if flash != (old < 0.5): _tick.play()
	for l in _lamps: l.visible = flash
	if _parts.has("双闪"): _parts["双闪"].set_instance_shader_parameter("lit", 1.6 if flash else maxf(_lit, 0.3) * 0.5)

## 关着窗发动机声闷一些；敞篷或者摇下窗，跑快了灌风
func _hush(going: float) -> void:
	var airy := 1.0 if kind in OPEN_TOP else 0.0
	if _at.has("车窗左"): airy = maxf(_at["车窗左"], _at["车窗右"])
	var inside := not car.rider.third_person
	car.muffle = lerpf(-6.0, 0.0, airy) if inside else 0.0
	var blow := clampf(going / 38.0, 0, 1) * lerpf(0.12, 1.0, airy) * float(inside)
	_wind.volume_db = linear_to_db(maxf(0.0001, blow * 0.5))
	if blow > 0.01 and not _wind.playing: _wind.play()
	elif blow <= 0.01 and _wind.playing: _wind.stop()

# ───────── 屏上的字 ─────────
func _put(k: String, what: String) -> void:
	var l: Label3D = _labels.get(k)
	if l:
		if l.text != what: l.text = what
		l.visible = not car.rider or not car.rider.third_person

func _write() -> void:
	var s: Array = STATIONS[station]
	if kind == "皮卡" or not _labels.has("续航"): _put("收音机", (s[0] + "\n" + s[1]) if station else (_clock() + "\nAM  FM"))
	else: _put("收音机", ("%s  %s" % [s[0], s[1]]) if station else "收音机  轻触打开")
	_put("时刻", _clock())
	_put("天气", str(day.weather).replace(" · ", " ") if day else "")
	_put("挡位", gear if gear in ["P", "R"] else "D" + gear)
	var far := car.fuel * 12.0 / maxf(0.01, car._rate("fuel_rate"))
	_put("续航", "续航 %d km" % roundi(far) if car._rate("fuel_rate") > 0 else "续航 不限")
	_put("车况", "车况 %d%%" % ceili(car.condition))
	_put("油", "油量\n%d%%\n\n车况\n%d%%" % [roundi(car.fuel), ceili(car.condition)])
	if kind == "出租": _put("计价", "空 车" if meter < 0 else "¥ %.1f" % (8.0 + 1.5 * ceilf(maxf(0, _ran / 1000.0 - 3.0))))
	if kind == "消防车": _put("水", "水 %d%%" % roundi(car.water))
	if _labels.has("车速"):
		var unit: int = car.rider.preferences.get("units", 0) if car.rider else 0
		_put("车速", "%d" % roundi(absf(car.speed) * [3.6, 2.236936, 1.0][unit]))
		_put("单位", "%s   %s" % [["km/h", "mph", "m/s"][unit], gear if gear in ["P", "R"] else "D" + gear])
		if kind == "破晓": _put("充能", "%s %d%%" % ["喷气" if car.get("boosting") else "充能", roundi(car.get("charge") * 100)])

func _clock() -> String:
	if not day: return "--:--"
	return "%02d:%02d" % [int(day.hour) % 24, int(fposmod(day.hour, 1.0) * 60)]

# ───────── 后视镜 ─────────
class RearMirror:
	var face: MeshInstance3D
	var size: Vector2
	var side: float
	var normal: Vector3
	var view: SubViewport
	var camera: Camera3D
	var original_layers: int

	func _init(surface: MeshInstance3D, dimensions: Vector2, d: float, eye: Vector3) -> void:
		face = surface
		size = dimensions
		side = d
		original_layers = face.layers
		normal = Vector3.LEFT
		if side:
			# 外镜的光轴调向相邻车道，保留内缘的一小段车身。法线随门转动。
			var rear := Vector3(-1,-0.10,side*0.18).normalized()
			normal = (face.global_basis.inverse() * ((eye-face.global_position).normalized() + face.get_parent().global_basis * rear)).normalized()

	func start(parent: Node, mobile: bool) -> void:
		view = SubViewport.new()
		var width := 384 if not side else 192
		if mobile: width = width * 2 / 3
		view.size = Vector2i(width, roundi(width * size.y / size.x))
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		view.positional_shadow_atlas_size = 0
		view.mesh_lod_threshold = 4.0
		view.gui_disable_input = true
		view.handle_input_locally = false
		parent.add_child(view)
		camera = Camera3D.new()
		camera.far = 260
		camera.near = 0.05
		# 镜子互相看见时也不能读正在写入的纹理。
		face.layers = 1 << 19
		camera.set_cull_mask_value(20,false)
		view.add_child(camera)
		var glass := ShaderMaterial.new()
		glass.shader = preload("res://着色器/车内镜.gdshader")
		glass.set_shader_parameter("size",size)
		glass.set_shader_parameter("scene",view.get_texture())
		glass.set_shader_parameter("rounded",face.has_meta("rounded"))
		face.material_override = glass
		face.show()

	func draw(eye: Vector3, up: Vector3, sky: Environment) -> void:
		var at := face.global_position
		var ray := at - eye
		var way := ray.normalized().bounce((face.global_basis * normal).normalized())
		var distance := ray.length()
		# 凸面外镜以较短的虚像距离拓宽视野，内镜保留后窗和头枕的视差。
		var focal := distance / (1.0 + distance * (3.0 if side else 1.8))
		camera.global_transform = Transform3D(Basis.looking_at(way,up),at-way*focal)
		# 斜置的内镜边框会伸进取景范围，近裁面越过镜壳。
		camera.near = focal + (0.015 if side else 0.11)
		camera.fov = rad_to_deg(2.0 * atan(size.y * 0.5 / focal))
		camera.environment = sky
		view.render_target_update_mode = SubViewport.UPDATE_ONCE

var _mirror_sky: Environment

func _outside(d: float) -> void:
	var at: Vector3
	var size: Vector2
	var angle := 0.0
	var rounded := false
	var anchor: Node3D = self
	match "楔形铲车" if car.model=="楔形铲车" else kind:
		"楔形铲车":
			at = Vector3(.591,1.3075,d*1.2175)
			size = Vector2(.155,.127)
			anchor = get_node("门左" if d < 0 else "门右")
		"皮卡":
			at = Vector3(.8,1.29,d*1.035)
			size = Vector2(.124,.168)
			angle = -d*.10
		"跑车","流星","逐日":
			at = Vector3(.489,.846,d*1.045)
			size = Vector2(.16,.062)
		"消防车":
			at = Vector3(3.976,2.16,d*1.42)
			size = Vector2(.18,.42)
		"破晓": return # 车外只有摄像头
		_:
			var model := preload("res://脚本/街车造型.gd").model(car.get("style"))
			var point: Vector3 = model.mirror_at
			at = Vector3(-point.z,point.y,d*point.x)
			size = model.mirror_size
			rounded = true
	if kind in ["皮卡","跑车","流星","逐日"] or rounded:
		anchor = get_node("门左" if d < 0 else "门右")
	var face := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.orientation = PlaneMesh.FACE_X
	plane.size = size
	face.mesh = plane
	face.hide()
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if rounded: face.set_meta("rounded",true)
	anchor.add_child(face)
	face.position = at - anchor.position if anchor != self else at
	face.rotation.y = angle
	face.translate_object_local(Vector3.LEFT*.002)
	_mirrors.append(RearMirror.new(face,size,d,car.eye()))

func _mirror(on: bool) -> void:
	if on == not _mirrors.is_empty(): return
	if not on:
		for m in _mirrors:
			if m.view: m.view.queue_free()
			if m.side: m.face.queue_free()
			else:
				m.face.material_override = null
				m.face.layers = m.original_layers
		_mirrors.clear()
		_mirror_sky = null
		return
	var face: MeshInstance3D = _parts["镜面"]
	_mirrors.append(RearMirror.new(face,Vector2(face.get_meta("w"),face.get_meta("h")),0,car.eye()))
	_outside(-1)
	_outside(1)
	_frame = 0

func _reflect() -> void:
	var p := car.rider
	_mirror(not p.third_person and p.preferences.get("mirror",true) and DisplayServer.get_name() != "headless")
	if _mirrors.is_empty(): return
	var observer := get_viewport().get_camera_3d()
	if not observer: return
	var mobile := DisplayServer.is_touchscreen_available()
	if _frame % 60 == 0:
		var world := get_world_3d().environment
		if world:
			_mirror_sky = world.duplicate()
			_mirror_sky.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			_mirror_sky.tonemap_exposure *= 0.6
			_mirror_sky.glow_enabled = false
			_mirror_sky.ssao_enabled = false
			_mirror_sky.ssil_enabled = false
			_mirror_sky.ssr_enabled = false
			_mirror_sky.sdfgi_enabled = false
			_mirror_sky.volumetric_fog_enabled = false
	# 每帧至多重画一面，视野外的镜片不提交渲染。
	var index := _frame % _mirrors.size()
	_frame += 1
	if mobile and _frame % 2 == 0: return
	var m := _mirrors[index]
	for plane in observer.get_frustum():
		if plane.distance_to(m.face.global_position) > m.size.length()*.5: return
	if not m.view: m.start(self,mobile)
	m.draw(observer.global_position,global_basis.y,_mirror_sky)
