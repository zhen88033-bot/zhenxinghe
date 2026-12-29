class_name CityHome
extends Node3D
## 城市的家：呼和浩特东北部一栋高层的 13 层。由 工具/城市的家.gd 生成。
## 市区里那栋随手摆的楼就在这块地上，进场景时把它挪走，换成这栋能进去的。

@export var site := Vector2(14.7, 7.25)      ## 楼的半宽、半深
@export var rooms := AABB()                  ## 13 层家里的范围
@export var building := AABB()               ## 整栋楼里能走的地方

## 每间屋的漫反射光：灯开着时墙面互相照亮，白天再加窗外的天光，窗帘拉着只透进来一点
## [反射探针, 管它的灯, 窗帘, 窗有多亮]；没写灯的一直亮着
const ROOMS := [["室内卧室", "家/卧室灯", "家/卧室窗帘", 0.8], ["室内客厅", "家/客厅灯", "家/客厅窗帘", 0.8], ["室内入户", "家/入户灯", "", 0.35], ["室内卫生间", "家/卫生间灯", "", 0.4],
	["室内厨房", "家/厨房灯", "", 0.75], ["室内厨房南", "家/厨房灯", "", 0.6], ["室内楼道", "", "", 0.0], ["室内门厅", "", "", 0.5]]
const HALL_LAYER := 1 << 12  # 封闭门厅和楼道由顶灯、反射探针照亮，门口天光由 ROOMS 控制
const LAMP_AMBIENT := 0.38

var _rooms := []  # [探针, 灯, 窗帘, 窗有多亮, 灯下的颜色, 现在的灯, 现在的强度]
const NEAR := 60.0  # 走到这么近，重拍一次各间屋的反射

var furniture:Node3D

func setup_furniture(city_life)->void:
	if furniture==null:
		furniture=preload("res://脚本/住宅家具布置.gd").new()
		furniture.setup(self,city_life)

var _near := false
var _day: DayNight
var _clock_t := 0.0
@onready var lift: Lift = $电梯
@onready var _hour: Node3D = $家/挂钟/时针
@onready var _minute: Node3D = $家/挂钟/分针

func _ready() -> void:
	var city := get_parent() as City
	if city: city.clear_site(transform, site + Vector2(2.5, 4.0))
	$单元门厅.layers = HALL_LAYER
	$楼道.layers = HALL_LAYER
	for q in ROOMS:
		var p: ReflectionProbe = get_node(q[0])
		_rooms.append([p, get_node(q[1] + "/光") if q[1] else null, get_node(q[2]) if q[2] else null, q[3], p.ambient_color, true, 0.0])
	# 几百个小零件一百多米外就看不清了
	for g: GeometryInstance3D in $家.find_children("*", "GeometryInstance3D", true, false): g.visibility_range_end = 220.0

## 人在楼里：影子改成画近处的，墙角才不漏光
func indoors(p: Vector3) -> bool:
	return building.has_point(to_local(p))

func at_home(p: Vector3) -> bool:
	return rooms.has_point(to_local(p))

# 反射是拍下来的照片。进城时整座城都挪过位置，要在跟前重拍才对
func _capture(p: ReflectionProbe) -> void:
	p.update_mode = ReflectionProbe.UPDATE_ALWAYS
	p.update_mode = ReflectionProbe.UPDATE_ONCE

func _light_rooms(now: bool, dt := 0.0) -> void:
	var sky := smoothstep(-5.0, 22.0, _day.sun_height)
	$楼.set_instance_shader_parameter("glow", 1.0 - smoothstep(-4.0, 8.0, _day.sun_height))  # 邻居家的灯天黑才亮
	for q in _rooms:
		var on: bool = q[1] == null or q[1].visible
		var lamp := LAMP_AMBIENT * _day.lamp_scale if on else 0.0
		var window: float = 0.6 * q[3] * sky * (0.22 if q[2] and not q[2].is_open else 1.0)
		var e := 0.06 + maxf(lamp, window) + 0.25 * minf(lamp, window)  # 大白天开灯亮不了多少
		e = e if now else move_toward(q[6], e, dt * 3.0)
		if on != q[5] and not now:  # 开关灯以后反射里的样子也要重拍
			_capture(q[0])
		q[5] = on
		if e == q[6] and not now: continue
		q[6] = e
		q[0].ambient_color = (q[4] as Color).lerp(Color(0.80, 0.88, 1.0), clampf(window / (lamp + window + 0.01), 0, 1))
		q[0].ambient_color_energy = e

func _process(dt: float) -> void:
	if _day: _light_rooms(false, dt)
	_clock_t -= dt
	if _clock_t > 0.0: return
	_clock_t = 0.5
	var cam := get_viewport().get_camera_3d()
	var near := cam != null and cam.global_position.distance_to($家.global_position) < NEAR
	if near and not _near:
		for q in _rooms: _capture(q[0])
	_near = near
	if _day == null:
		var dream := get_tree().get_first_node_in_group("枕河") as Dream
		if dream == null: return
		_day = dream.day_night
		for sun: Light3D in [_day.sunlight, _day.starlight]: sun.light_cull_mask &= ~HALL_LAYER
		_light_rooms(true)
	_hour.rotation.z = -TAU * fposmod(_day.hour, 12.0) / 12.0
	_minute.rotation.z = -TAU * fposmod(_day.hour, 1.0)
