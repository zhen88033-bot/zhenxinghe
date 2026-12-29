class_name DayNight
extends Node
## 昼夜：太阳、月亮东升西落，天色、日光、月光、星星、灯、虫鸣、萤火都跟着时辰走。
## 夜里有两副样子：醒着是真实的夜空，地上只有月光、星光和灯；枕河入梦（脚本/枕河.gd）才是星河夜景。
## 星河夜景的明暗就是 资源/夜.tres、主场景里的“星光”原来的设置；醒着时压到下面“真实的夜”那一组的数。

signal elapsed_hours(hours: float)
signal notice(text: String)
signal flow_changed(on: bool)  ## 按 T 停住或接着走

@export_range(0, 24, 0.01) var hour := 21.5: set = set_hour  ## 进村时的时辰
@export_range(1, 240, 0.5, "or_greater") var day_minutes := 24.0  ## 过完一整天要多少分钟
@export var running := true  ## 时间走不走
@export var scrub_speed := 1.5  ## 按住 Z、X 每秒拨几个小时
var pace := 1.0  ## 钟走多快的倍数。上学赶路时由 上学路.gd 放慢
var locked_time := false  ## 人生里时间不能停、不能拨，天气不能换
@export_range(-66, 66) var latitude := 40.84  ## 呼和浩特的纬度，北纬
@export_range(-180, 180) var longitude := 111.75  ## 呼和浩特的经度，东经：比北京时间的 120 度靠西，正午约在 12:33
@export var altitude := 1050.0  ## 呼和浩特的海拔，米：气压只有海边的九成，日出日落时大气把太阳抬得少一些
@export_group("真实的夜")
@export_range(0, 1, 0.01) var night_starlight := 0.15  ## 醒着时星光有多亮
@export_range(0, 1, 0.01) var night_moonlight := 0.7  ## 满月高挂时月光有多亮
@export_range(1, 8, 0.1) var moon_scale := 3.0  ## 月亮画成真实大小的几倍；3 倍和日轮一样大
@export_range(0, 1, 0.01) var night_ambient := 0.34  ## 醒着时没有灯的地方有多亮，嫌黑就调大
@export_group("节点")
@export var world: WorldEnvironment
@export var starlight: DirectionalLight3D
@export var sunlight: DirectionalLight3D
@export var crickets: AudioStreamPlayer
@export var stars: Node3D
@export var fireflies: Node3D
@export var smoke: Node3D

## 各个太阳高度（度）下的颜色，中间自动过渡。想调朝霞、正午的颜色就改这里。
const COLORS := {
	height =  [-14.0, -9.0, -5.0, -1.5, 2.0, 8.0, 22.0, 60.0],
	zenith =  [Color(0, 0, 0), Color(.005, .011, .034), Color(.016, .036, .105), Color(.036, .080, .210), Color(.060, .130, .320), Color(.085, .200, .480), Color(.090, .235, .600), Color(.075, .210, .580)],
	horizon = [Color(0, 0, 0), Color(.014, .024, .056), Color(.060, .080, .150), Color(.170, .190, .270), Color(.340, .330, .370), Color(.500, .530, .590), Color(.480, .610, .760), Color(.430, .580, .760)],
	glow =    [Color(0, 0, 0), Color(.090, .030, .022), Color(.480, .170, .075), Color(1.050, .380, .120), Color(1.150, .480, .160), Color(.620, .360, .160), Color(.160, .130, .080), Color(.060, .055, .040)],
	cloud =   [Color(0, 0, 0), Color(.020, .018, .034), Color(.130, .075, .095), Color(.560, .260, .200), Color(.900, .520, .360), Color(.980, .820, .680), Color(1.000, .980, .950), Color(1.000, 1.000, 1.000)],
	sun =     [Color(1, .35, .1), Color(1, .35, .1), Color(1, .35, .1), Color(1, .38, .13), Color(1, .50, .22), Color(1, .72, .46), Color(1, .91, .78), Color(1, .95, .87)],
	ambient = [Color(.50, .56, .74), Color(.48, .54, .74), Color(.46, .50, .70), Color(.52, .52, .66), Color(.60, .58, .66), Color(.66, .68, .74), Color(.68, .74, .84), Color(.68, .75, .86)],
}
const TILT := deg_to_rad(23.44)  # 黄赤交角
const LAMP_LOW := -5.0   # 太阳落到这么低，最后一盏灯也亮了
const LAMP_HIGH := -1.0  # 太阳落到这么低，第一盏灯亮
const MOON_DAILY := 12.1907  # 月亮每天比太阳落后多少度，29.53 天一个盈亏
const MOON_COLOR := Color(.70, .79, 1.0)
const ZONE := 8.0  # 钟表走北京时间
## 呼和浩特的四季：冬长夏短。春分入春，六月入夏，九月入秋，十一月入冬
const Climate := preload("res://脚本/日历天气.gd")
const SEASON_START := Climate.SEASON_START

var season := 0.0  ## 今天太阳直射的纬度，由日期算出：夏至 23.4，冬至 -23.4

## 今天零点月亮在太阳东边多少度：0 新月，90 上弦，180 满月，270 下弦。每过一天自己往后走，存档记的就是它
var moon_base := 0.0: set = set_moon_base
## 这几样由 设置.gd 调
var lamp_scale := 1.0:
	set(value):
		if value == lamp_scale: return
		lamp_scale = value
		for lamp in _lamps: lamp[5] = -1.0
		for lamp in _own_lamps: lamp[0].light_energy = lamp[1] * lamp_scale
var cricket_gain_db := 0.0
var show_fireflies := true
var shadow_distance := 72.0  ## 在村里影子画到多远；进了城由 远行.gd 按比例放大

# 真实的日历：date 是北京时间 1970-01-01 以来第几天，从今天开始。气象由日期和时刻决定，倒拨和读档也能重现。
var date := today()
var preview := -1
var climate := Vector4.ZERO # 风、湿度、秋叶、积雪
var sky_state := Vector4.ZERO # 沙尘、雷雨、虹、时刻
var weather_mode := 2
var weather := ""
var flash := 0.0
var snowfall := 0.0 # 只在飘雪时遮光，晴雪仍保留地面积雪

func _forecast() -> void:
	var mode := Climate.forecast(date,hour,preview)
	if weather_mode != mode: _sky_at = INF
	weather_mode = mode
	weather = ["春 · 风起杨柳絮","春 · 沙尘","夏 · 晴","夏 · 雷雨","夏 · 雨后","秋 · 落叶","冬 · 降雪","冬 · 晴雪"][mode]
	var wet := 1.0 if mode == 3 else 0.0
	if mode == 4: wet = 0.85 if preview >= 0 else 1.0-smoothstep(2.0,4.0,Climate.offset(date,hour))
	var awake := 1.0-dream
	climate = Vector4(2.0 if mode == 1 else float(mode in [0,3]),wet,float(mode == 5),float(mode >= 6))*awake
	sky_state = Vector4(float(mode == 1)*awake,float(mode == 3)*awake,float(mode == 4)*wet*awake,hour)
	RenderingServer.global_shader_parameter_set("climate",climate)
	RenderingServer.global_shader_parameter_set("weather_sky",sky_state)
	snowfall = float(mode == 6) * awake
	RenderingServer.global_shader_parameter_set("weather_air", Vector4(snowfall, float(mode == 0) * awake, flash * sky_state.y, float(mode == 2) * awake))

## 北京时间今天是 1970-01-01 以来第几天
static func today() -> int:
	return floori((Time.get_unix_time_from_system() + ZONE * 3600.0) / 86400.0)

## 某年某月某日是第几天
static func day_of(year: int, month: int, day: int) -> int:
	return floori(Time.get_unix_time_from_datetime_dict({year = year, month = month, day = day, hour = 0, minute = 0, second = 0}) / 86400.0)

## 旧存档的日期：每季三天、从夏日数起。换成今年那一季里的某天
static func from_legacy(old: int) -> int:
	if old >= 3650: return old
	var q := posmod(old, 12) / 3
	var year: int = Time.get_date_dict_from_unix_time(today() * 86400).year
	return day_of(year, [4, 7, 10, 1][q], 15) + posmod(old, 3)

## 先等概率选季节，再在当年这一季里抽一天。冬季跨年，绕回同年一月。
static func random_date(year: int) -> int:
	var q := randi_range(0, 3)
	var a: Array = SEASON_START[q]
	var b: Array = SEASON_START[(q + 1) % 4]
	var first := day_of(year, a[0], a[1])
	var end := day_of(year, b[0], b[1])
	if end > first: return randi_range(first, end - 1)
	var jan := day_of(year, 1, 1)
	var days := day_of(year + 1, 1, 1) - jan
	return jan + (randi_range(first, end + days - 1) - jan) % days

## 今天是第几季：0 春，1 夏，2 秋，3 冬
func quarter() -> int:
	return Climate.quarter(date)

## 下一季开头那天
func next_season_day() -> int:
	var start: Array = SEASON_START[(quarter() + 1) % 4]
	var year: int = Time.get_date_dict_from_unix_time(date * 86400).year
	var day := day_of(year, start[0], start[1])
	return day if day > date else day_of(year + 1, start[0], start[1])

## 此刻的世界时，unix 秒
func unix_time() -> float:
	return (date * 24.0 + hour - ZONE) * 3600.0

# 从 2000 年 1 月 1 日正午（世界时）数起的日数
func _days() -> float:
	return unix_time() / 86400.0 + 2440587.5 - 2451545.0

## 换到某一季当中那天，时辰不动：0 春，1 夏，2 秋，3 冬。挑离现在最近的那一天
func set_season(q: int) -> void:
	var year: int = Time.get_date_dict_from_unix_time(date * 86400).year
	var target := date
	for y in [year - 1, year, year + 1]:
		var d := day_of(y, [4, 7, 10, 1][q], [15, 15, 1, 15][q])
		if target == date or absi(d - date) < absi(target - date): target = d
	var jump := target - date
	date = target
	moon_base = fposmod(moon_base + jump * MOON_DAILY, 360.0)
	preview = -1
	_sky_at = INF
	_probe_at = INF
	_apply()
	notice.emit(clock())

func cycle_weather(next_season: bool) -> void:
	var q := quarter()
	if next_season:
		var jump := next_season_day() - date
		date += jump
		moon_base = fposmod(moon_base + jump * MOON_DAILY, 360.0)
		preview = [0,3,5,6][(q+1)%4]
	else:
		var choices: Array = [[0,1],[2,3,4],[5],[6,7]][q]
		preview = -1 if preview == choices.back() else choices[choices.find(preview)+1]
	_sky_at = INF
	_apply()
	notice.emit(("自动  " if preview < 0 else "")+clock())

var sun_height := 0.0  ## 太阳高度角，度
var dream := 0.0: set = set_dream  ## 1 在梦里，0 醒着
var performing := false
var on_metro := false
var dream_transition := false  ## 躺下和起身期间冻结时钟，保留原来的 running
var _awake_hour := 0.0
var _env: Environment
var _sky: ShaderMaterial
var _star_energy := 0.0
var _star_basis: Basis
var _star_color: Color
var _moon_node := 0.0  # 月亮的轨道从哪儿穿过太阳走的那条路，弧度
var _ambient_energy := 0.0
var fog_scale := 1.0
var tone := 3        ## 色调映射，设置.gd 写
var exposure := 1.0  ## 曝光，设置.gd 写
var look := Vector3.ONE  ## 亮度、对比度、饱和度，设置.gd 写
const AGX_EXPOSURE := 1.45  # AgX 压高光，中间调跟着暗，补回来
var volume_scale := 1.0
var _fog_density := 0.0
var _cricket_db := 0.0
var _lamps := []   # [灯, 原来的亮度, 发光的网格, 原来的 glow, 这盏灯亮起来时的太阳高度, 现在的开度]
var _own_lamps := []  # [自己有开关的灯, 原来的亮度]
var _probes := []  # [室内反射探针, 原来的环境光颜色, 原来的强度, 环境光是不是它自己管]
var _smoke_mat: StandardMaterial3D
var _smoke_color: Color
var _sky_at := INF
var _sky_flip := false
var _moon_at := Vector4.ZERO  # 上次重算天光时的 [月亮方向, 月光]
var _probe_at := INF
var _probe_wait := 0.0
var town := 0.0       ## 1 在城里：楼多，日光和天光拉开一些，夜里靠灯。远行.gd 按离城多远写
var shadows := true   ## 设置里开没开日月影子，设置.gd 写
var _scrubbing := false

func _ready() -> void:
	add_to_group("天气时钟")
	var now := real_moon(Time.get_unix_time_from_system())
	_moon_node = deg_to_rad(now.y)
	set_moon(now.x)
	# 复制一份再改，资源文件和编辑器里的夜景不受影响
	_env = world.environment.duplicate()
	_env.sky = _env.sky.duplicate()
	_sky = _env.sky.sky_material.duplicate()
	_env.sky.sky_material = _sky
	world.environment = _env
	_star_energy = starlight.light_energy
	_star_basis = starlight.basis
	_star_color = starlight.light_color
	_ambient_energy = _env.ambient_light_energy
	_fog_density = _env.volumetric_fog_density
	_cricket_db = crickets.volume_db
	var rng := RandomNumberGenerator.new()
	rng.seed = 7  # 每晚各家点灯的先后都一样
	for l: Light3D in owner.find_children("*", "Light3D", true, false):
		if l is DirectionalLight3D: continue
		# 点光源一次要绘制六面阴影。近处保留遮挡，远处只保留灯光和灯具发光。
		if l.shadow_enabled:
			if not l.distance_fade_enabled: l.distance_fade_begin = 95.0
			l.distance_fade_shadow = 8.0
			l.distance_fade_length = 5.0
			l.distance_fade_enabled = true
		if l.is_in_group("自管灯"):  # 楼里的灯有自己的开关，白天也能开着
			_own_lamps.append([l, l.light_energy])
			continue
		var mesh := l.get_parent() as GeometryInstance3D
		var glow = mesh.get_instance_shader_parameter("glow") if mesh else null
		_lamps.append([l, l.light_energy, mesh, 1.0 if glow == null else glow, rng.randf_range(LAMP_LOW + 0.3, LAMP_HIGH - 0.3), -1.0])
	for p: ReflectionProbe in owner.find_children("*", "ReflectionProbe", true, false):
		_probes.append([p, p.ambient_color, p.ambient_color_energy, p.is_in_group("自管灯")])
	_copy_smoke()
	_apply()

# 炊烟共用一个网格，换成可以变色的副本
func _copy_smoke() -> void:
	if smoke == null: return  # 点缀里不喜欢的组可以删掉
	var quad: Mesh
	for p: GPUParticles3D in smoke.get_children():
		if quad == null:
			quad = p.draw_pass_1.duplicate()
			_smoke_mat = quad.surface_get_material(0).duplicate()
			_smoke_color = _smoke_mat.albedo_color
			quad.surface_set_material(0, _smoke_mat)
		p.draw_pass_1 = quad

func refresh_crickets() -> void:
	var daylight := smoothstep(-6.0, 12.0, sun_height)
	crickets.volume_db = (-55.0 if climate.w>0 or sky_state.y>0 else 0.0) + _cricket_db + cricket_gain_db + linear_to_db(maxf(1.0 - daylight, 0.001))

## AgX 的高光收得柔，白墙、红招牌不会死成一片。星河夜景是照 ACES 调的颜色，梦里仍用它
func refresh_tone() -> void:
	var agx := tone == Environment.TONE_MAPPER_AGX and dream <= 0.0
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES if tone == Environment.TONE_MAPPER_AGX and not agx else tone
	_env.tonemap_exposure = exposure * (AGX_EXPOSURE if agx else 1.0)
	var saturation := look.z * (1.08 if agx else 1.0)  # AgX 会把颜色收淡一点
	_env.adjustment_enabled = look.x != 1.0 or look.y != 1.0 or saturation != 1.0
	_env.adjustment_brightness = look.x
	_env.adjustment_contrast = look.y
	_env.adjustment_saturation = saturation
	_env.tonemap_agx_contrast = 1.6

func refresh_settings() -> void:
	_sky_at = INF
	_probe_at = INF
	_apply()

func advance_time(hours: float) -> void:
	hour += hours
	elapsed_hours.emit(hours)

func set_hour(v: float) -> void:
	if _env and (v < 0 or v >= 24):
		date += floori(v/24.0)
		preview = -1
	moon_base = fposmod(moon_base + floorf(v / 24.0) * MOON_DAILY, 360.0)
	hour = fposmod(v, 24.0)
	if _env: _apply()

func set_moon_base(v: float) -> void:
	moon_base = v
	if _env: _apply()

## 把此刻的月相定成 phase 度
func set_moon(phase: float) -> void:
	moon_base = fposmod(phase - hour * MOON_DAILY / 24.0, 360.0)

## 现在的月相，度
func moon_phase() -> float:
	return fposmod(moon_base + hour * MOON_DAILY / 24.0, 360.0)

func set_dream(v: float) -> void:
	dream = v
	_sky_at = INF  # 天光和屋里的反射都要重来
	_probe_at = INF
	if _env: _apply()

## 入梦：梦里永远是深夜，时辰停着
func enter_dream() -> void:
	_awake_hour = hour
	hour = 0.0
	dream = 1.0

func leave_dream() -> void:
	hour = _awake_hour
	dream = 0.0

func _unhandled_key_input(e: InputEvent) -> void:
	if performing or on_metro or dream_transition or not e.pressed or e.echo: return
	if dream > 0:
		if e.physical_keycode in [KEY_T, KEY_X, KEY_Z]: notice.emit("梦里没有时辰")
	elif locked_time and e.physical_keycode in [KEY_T, KEY_X, KEY_Z, KEY_F6, KEY_F7]:
		notice.emit("人生里时间照常走，天气随季节")
	elif e.physical_keycode in [KEY_F6, KEY_F7]:
		cycle_weather(e.physical_keycode == KEY_F6)
	elif e.physical_keycode == KEY_T:
		running = not running
		flow_changed.emit(running)
		notice.emit(("时间继续走　" if running else "时间停在　") + clock())

var touch_turn := 0.0

var _owed := 0.0
func _process(dt: float) -> void:
	if performing or on_metro or dream_transition or dream > 0:
		_scrubbing = false
		return _refresh_probes(dt)
	var turn := 0.0 if locked_time or get_viewport().has_meta("using_pc") else touch_turn + float(Input.is_physical_key_pressed(KEY_X)) - float(Input.is_physical_key_pressed(KEY_Z))
	_scrubbing = turn != 0
	if _scrubbing:
		hour += turn * scrub_speed * dt
		notice.emit(clock())
	elif running:
		# 帧率高时隔一帧走一次钟，天光太阳一秒动六十下足够
		_owed += dt
		if _owed >= 0.012:
			advance_time(_owed * pace * 24.0 / (day_minutes * 60.0))
			_owed = 0.0
	_refresh_probes(dt)

## 现在几点，比如“12月21日 傍晚 18:40”
func clock() -> String:
	var m := int(hour * 60.0)
	var part := "夜里"
	for q in [[5, "凌晨"], [8, "清早"], [11, "上午"], [13, "晌午"], [17, "下午"], [20, "傍晚"]]:
		if hour < q[0]:
			part = q[1]
			break
	var d := Time.get_date_dict_from_unix_time(date * 86400)
	return weather+"  "+"%d月%d日 %s %d:%02d" % [d.month, d.day, part, m / 60, m % 60]

## 指向太阳的方向，人眼看到的：贴着地平线时被大气抬高一点。x 向东，z 向南
func sun_direction() -> Vector3:
	var d := sky_turn() * _ecliptic(_sun_longitude(), 0)
	var h := rad_to_deg(asin(clampf(d.y, -1, 1)))
	var flat := Vector2(d.x, d.z).normalized()
	var a := deg_to_rad(h + _refraction(h))
	return Vector3(flat.x * cos(a), sin(a), flat.y * cos(a))

# 大气折射把太阳抬高多少度（Sæmundsson 公式）。地平线上约半度，所以太阳中心还在地平线下 0.8 度时就“日出”了。
# 呼和浩特海拔高、气压低，空气稀，抬得比海边少一成多
func _refraction(h: float) -> float:
	if h < -5.0: return 0.0
	var at := maxf(h, -1.9)
	var r := maxf(1.02 / tan(deg_to_rad(at + 10.3 / (at + 5.11))) / 60.0, 0.0)
	return r * pow(1.0 - 2.25577e-5 * altitude, 5.25588) * smoothstep(-5.0, -1.9, h)

## 某个真实时刻的月相（度）和升交点黄经（度）。只取最大的几项，误差不到半度
static func real_moon(unix: float) -> Vector2:
	var t := (unix / 86400.0 + 2440587.5 - 2451545.0) / 36525.0
	var d := fposmod(297.8502 + 445267.1115 * t, 360.0)
	var m := deg_to_rad(fposmod(134.9634 + 477198.8676 * t, 360.0))  # 月亮离近地点
	var s := deg_to_rad(fposmod(357.5291 + 35999.0503 * t, 360.0))   # 太阳离近地点
	var dd := deg_to_rad(2.0 * d)
	return Vector2(fposmod(d + 6.289 * sin(m) + 1.274 * sin(dd - m) + 0.658 * sin(dd) - 2.100 * sin(s) + 0.214 * sin(2.0 * m) - 0.110 * sin(deg_to_rad(d)), 360.0),
		fposmod(125.0445 - 1934.1363 * t, 360.0))

# 太阳在黄道上走到哪（视黄经，弧度）。按日期和时刻现算，2000–2050 年误差约 0.01 度
func _sun_longitude() -> float:
	var n := _days()
	var g := deg_to_rad(357.528 + 0.9856003 * n)  # 地球离近日点
	return deg_to_rad(280.460 + 0.9856474 * n + 1.915 * sin(g) + 0.020 * sin(2.0 * g))

# 黄道坐标转到赤道坐标
func _ecliptic(lon: float, lat: float) -> Vector3:
	return Basis(Vector3.RIGHT, TILT) * Vector3(cos(lat) * cos(lon), cos(lat) * sin(lon), sin(lat))

## 指向月亮的方向。轨道和黄道斜着 5 度；人站在地面上，看到的比从地心看略低一点
func moon_direction() -> Vector3:
	var lon := _sun_longitude() + deg_to_rad(moon_phase())
	var d := sky_turn() * _ecliptic(lon, deg_to_rad(5.145) * sin(lon - _moon_node))
	return (d * 60.27 - Vector3.UP).normalized()

## 赤道坐标（Z 指北天极）转到地面上看的方向：星空整晚绕着北极星转
func sky_turn() -> Basis:
	# 呼和浩特的地方恒星时：哪片天在头顶
	var t := deg_to_rad(fposmod(280.46061837 + 360.98564736629 * _days() + longitude, 360.0))
	var lat := deg_to_rad(latitude)
	return Basis(Vector3(-sin(t), cos(lat) * cos(t), sin(lat) * cos(t)),
		Vector3(cos(t), cos(lat) * sin(t), sin(lat) * sin(t)),
		Vector3(0, sin(lat), -cos(lat)))

# 城里的窗户还有几成亮着：晚上都在家，半夜只剩零星几家，天快亮又有人起来
func _city_lights() -> float:
	var h := fposmod(hour - 12.0, 24.0)  # 从晌午数起
	return lerpf(1.0, 0.12, smoothstep(10.0, 14.0, h)) + 0.35 * smoothstep(17.0, 18.5, h)

func _color(key: String) -> Color:
	var hs: Array = COLORS.height
	var cs: Array = COLORS[key]
	if sun_height <= hs[0]: return cs[0]
	for i in range(1, hs.size()):
		if sun_height < hs[i]: return cs[i - 1].lerp(cs[i], inverse_lerp(hs[i - 1], hs[i], sun_height))
	return cs[-1]

func _send(key: String, c: Color) -> void:
	RenderingServer.global_shader_parameter_set(key, Vector3(c.r, c.g, c.b))

# 光源微转也会让整张阴影贴图重新采样。用上次实际投影的方向累积角差，拨钟时直接跟随。
const SHADOW_STEP := deg_to_rad(0.05)

func _aim_light(light: DirectionalLight3D, dir: Vector3) -> void:
	if not light.visible or _scrubbing or not light.shadow_enabled or light.basis.z.angle_to(dir) >= SHADOW_STEP:
		light.basis = Basis.looking_at(-dir)

func set_shadow_reach(reach: float) -> void:
	# 城里视距长，给脚边单独留一层，避免近处和百米外的建筑共用同一张贴图。
	var wide := reach > 120.0
	var mode := DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if wide else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	for light: DirectionalLight3D in [sunlight, starlight]:
		light.directional_shadow_max_distance = reach
		if light.directional_shadow_mode == mode: continue
		light.directional_shadow_mode = mode
		light.directional_shadow_split_1 = 0.04 if wide else 0.25
		if wide:
			light.directional_shadow_split_2 = 0.16
			light.directional_shadow_split_3 = 0.45

## 进城出城慢慢变，变够一点才重算
func set_town(v: float) -> void:
	if v == town or absf(v - town) < 0.01 and v > 0.0 and v < 1.0: return
	town = v
	if _env: _apply()

func _apply() -> void:
	_forecast()
	var shade := 1.0-0.82*sky_state.y-0.63*sky_state.x-0.71*snowfall
	var city := town * (1.0 - dream)
	season = rad_to_deg(asin(sin(TILT) * sin(_sun_longitude())))
	var dir := sun_direction()
	sun_height = rad_to_deg(asin(dir.y))
	var night := 1.0 - smoothstep(-13.0, -4.0, sun_height)  # 星星看得见多少
	var day := smoothstep(-6.0, 12.0, sun_height)
	var sun := smoothstep(-1.2, 9.0, sun_height)  # 早晚斜着照的日光要压得过天光，才分得出向阳背阴

	# 日光和星光不会同时亮，阴影贴图始终只归一盏灯用
	var star := 1.0 - smoothstep(-11.0, -3.0, sun_height)
	# 月亮：被照亮的部分越多、升得越高，地上越亮。真实的弦月只有满月的十分之一亮，这里按人眼的感觉提了一些
	var moon_dir := moon_direction()
	var moon_high := rad_to_deg(asin(moon_dir.y))
	var full := pow((1.0 - moon_dir.dot(dir)) * 0.5, 1.5)
	var moon := full * smoothstep(-1.0, 20.0, moon_high) * (1.0 - dream)
	# 月光和星光共用“星光”这盏灯：月亮够亮时灯移到月亮那边，移的时候正好是灭的，看不出跳
	var by_moon := moon > 0.06
	if by_moon:
		if star > 0: _aim_light(starlight, moon_dir)
	else:
		starlight.basis = _star_basis
	starlight.light_color = MOON_COLOR.lerp(Color(1, .80, .58), 1.0 - smoothstep(0.0, 14.0, moon_high)) if by_moon else _star_color
	starlight.light_energy = star * (night_moonlight * moon * smoothstep(0.06, 0.16, moon) if by_moon else lerpf(night_starlight, _star_energy, dream) * (1.0 - smoothstep(0.02, 0.06, moon)))
	starlight.visible = star > 0
	# 城里没有月亮时，星光的影子淡得看不出来，却要把满城的楼再画一遍
	starlight.shadow_enabled = shadows and (city < 0.5 or starlight.light_energy > 0.2)
	if sun > 0:
		_aim_light(sunlight, dir)
		# 斜阳照进街里更金一些，向阳的墙和背阴的街一暖一冷
		var gold := Color.WHITE.lerp(Color(1.0, .80, .56), city * (1.0 - smoothstep(9.0, 26.0, sun_height)))
		sunlight.light_color = (_color("sun") * gold).linear_to_srgb()
		var season_tint := Color.WHITE.lerp(Color(1,.91,.77),climate.z).lerp(Color(.91,.96,1),climate.w)
		sunlight.light_color *= season_tint.lerp(Color(1,.82,.60),sky_state.x)
		sunlight.light_energy = lerpf(2.35, 2.75, city) * sun * shade
	sunlight.visible = sun > 0

	RenderingServer.global_shader_parameter_set("day_sun_dir", dir)
	RenderingServer.global_shader_parameter_set("star_night", night)
	RenderingServer.global_shader_parameter_set("star_dream", dream)
	RenderingServer.global_shader_parameter_set("town_light", city)
	RenderingServer.global_shader_parameter_set("sky_turn", sky_turn())
	RenderingServer.global_shader_parameter_set("moon_dir", moon_dir)
	RenderingServer.global_shader_parameter_set("moon_up", sky_turn() * _ecliptic(0, PI / 2))
	RenderingServer.global_shader_parameter_set("moon_size", deg_to_rad(0.259 * moon_scale))
	RenderingServer.global_shader_parameter_set("moon_light", moon)
	RenderingServer.global_shader_parameter_set("lamp_night", 1.0 - smoothstep(LAMP_LOW, LAMP_HIGH, sun_height))
	RenderingServer.global_shader_parameter_set("city_lights", _city_lights())
	_send("day_sun", _color("sun") * shade * smoothstep(-2.5, 6.0, sun_height))
	var cloud := _color("cloud")
	_send("day_cloud", cloud)
	for k in ["zenith", "horizon", "glow"]: _send("day_" + k, _color(k))
	# 天空照到地上的光要重算一遍才变。天色在太阳动时变；深夜只看月亮，挪够几度或亮暗变了才算
	var moon_now := Vector4(moon_dir.x, moon_dir.y, moon_dir.z, 12.0 * moon)
	if (absf(sun_height - _sky_at) > 0.05 and (sun_height > -14.0 or _sky_at > -14.0)) or (night * maxf(moon, _moon_at.w / 12.0) > 0.01 and moon_now.distance_to(_moon_at) > 0.06):
		_sky_at = sun_height
		_moon_at = moon_now
		_sky_flip = not _sky_flip  # 值要真的变，引擎才会重算
		_sky.set_shader_parameter("ambient_gain", 1.0001 if _sky_flip else 1.0)

	refresh_tone()
	_env.ambient_light_color = _color("ambient")
	_env.ambient_light_sky_contribution = lerpf(0.5, 0.78, day * (1.0 - dream))  # 白天多用天空和地面映来的光，背光面才有冷暖
	# 日落后、日出前没有直射光，把天光提一点，免得地上比深夜还黑
	var dusk := smoothstep(-11.0, -4.0, sun_height) * (1.0 - smoothstep(-1.0, 6.0, sun_height))
	_env.ambient_light_energy = lerpf(lerpf(night_ambient + 0.22 * moon, _ambient_energy, dream), 0.74, day) + 0.75 * dusk
	_env.ambient_light_energy *= lerpf(0.58,1.0,shade)
	# 街上的背阴处映着对面墙和路面的暖光，没有旷野里那么蓝；夜里天光让一让，灯下和暗处才分得开
	_env.ambient_light_color = _env.ambient_light_color.lerp(Color(.80, .76, .70), 0.6 * city * day)
	_env.ambient_light_sky_contribution = lerpf(_env.ambient_light_sky_contribution, 0.6, city * day)
	_env.ambient_light_energy *= lerpf(1.0, lerpf(0.72, 0.92, day), city)
	_env.ambient_light_energy += flash
	_env.ambient_light_energy += .28*snowfall*day
	_env.volumetric_fog_density = lerpf(_fog_density, _fog_density * 0.35, day) * volume_scale

	for q in _lamps:
		var on := 1.0 - smoothstep(q[4] - 0.2, q[4] + 0.2, sun_height)
		if on == q[5]: continue
		q[5] = on
		q[0].visible = on > 0
		q[0].light_energy = q[1] * on * lamp_scale
		if q[2]: q[2].set_instance_shader_parameter("glow", q[3] * on * lamp_scale)
	# 屋里：晚上是灯照的暖光，白天是窗外透进来的天光
	for q in _probes:
		if q[3]: continue  # 城市的家按灯和窗帘自己算
		q[0].ambient_color = q[1].lerp(Color(0.96, 0.95, 0.92), day)
		q[0].ambient_color_energy = lerpf(q[2], 0.4, day)

	refresh_crickets()
	var dark := 1.0 - smoothstep(-7.0, -3.0, sun_height)
	if fireflies:
		fireflies.visible = show_fireflies and dark > 0 and climate.w==0 and sky_state.y==0
		for p: GeometryInstance3D in fireflies.get_children(): p.transparency = 1.0 - dark
	for n in stars.get_children():
		if n.name == &"真实的星": n.visible = night > 0 and dream < 1
		elif n.name != &"辉光与云": n.visible = night > 0 and dream > 0
	if _smoke_mat: _smoke_mat.albedo_color = _smoke_color * (1.0 - 0.6 * day) * lerpf(lerpf(0.3, 1.0, dream), 1.0, day) + Color(cloud.r, cloud.g, cloud.b) * 0.6

# 屋里的反射是拍下来的照片，天色变了要重拍；一次要画六面，所以隔一阵才拍，拨时间时等停手再拍
func _refresh_probes(dt: float) -> void:
	_probe_wait -= dt
	if _scrubbing: _probe_wait = 0.3
	if _probe_wait > 0 or absf(sun_height - _probe_at) < 4.0 or (sun_height < LAMP_LOW and _probe_at < LAMP_LOW): return
	_probe_at = sun_height
	_probe_wait = 4.0
	for q in _probes:
		q[0].update_mode = ReflectionProbe.UPDATE_ALWAYS
		q[0].update_mode = ReflectionProbe.UPDATE_ONCE
