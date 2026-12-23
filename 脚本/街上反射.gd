extends ReflectionProbe
## 街上的实景反射：在人身边拍一圈四周的楼和街，车窗、车漆、积水照着映。跟着人走，走出一截、天色变了才重拍。
## 只在城里的室外用：屋里各有各的探针，飞高了、坐地铁时也收起来。挂在市区下面，跟着原点走。
const STEP := 22.0    # 走出多远重拍
const REST := 1.2     # 两次之间至少隔几秒，开快车时不连着拍
const HIGH := 45.0
var travel: Travel
var _at := Vector3.INF
var _sun := INF
var _wet := -1.0
var _wait := 0.0

func setup(world: Travel) -> void:
	travel = world
	size = Vector3(130, 70, 130)
	blend_distance = 12.0
	origin_offset = Vector3.ZERO
	max_distance = 220.0
	mesh_lod_threshold = 6.0
	enable_shadows = false     # 六个面都投影子太贵，映在车窗上也看不出来
	ambient_mode = AMBIENT_DISABLED
	update_mode = UPDATE_ONCE
	visible = false

func _process(dt: float) -> void:
	_wait -= dt
	var p := travel.player.global_position
	var on := travel.in_city and p.y < HIGH and p.y > -2.0 and not travel.indoors(p) and travel.dream.state == Dream.AWAKE and not travel.day_night.on_metro
	if on != visible:
		visible = on
		_at = Vector3.INF
	if not on or _wait > 0: return
	var q := travel.city.to_local(p)
	var day := travel.day_night
	if q.distance_to(_at) < STEP and absf(day.sun_height - _sun) < 4.0 and absf(day.climate.y - _wet) < 0.3: return
	_wait = REST
	_at = q
	_sun = day.sun_height
	_wet = day.climate.y
	position = q + Vector3.UP * 2.5
	update_mode = UPDATE_ALWAYS
	update_mode = UPDATE_ONCE
