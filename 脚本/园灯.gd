extends Node3D
## 公园里庭院灯的光：灯有几十盏，只给人身边最近的几盏点真的灯，走动时淡入淡出地换。
## 步道上更远的光斑由 着色器/实体.gdshader 画（步道的 UV.x 是走了多远，每 24 米一盏）。
const FAR := 62.0
const NEAR := 30.0
const RANGE := 17.0
var count := 3 if OS.has_feature("mobile") else 8
var spots := PackedVector3Array()   # 灯头的位置，自己的坐标
var city: City      # 昼夜从这里取，搭公园时 travel 还没接上
var _lights: Array[OmniLight3D] = []
var _wait := 0.0

func setup(parent: City, at: PackedVector3Array) -> void:
	name = "园灯"
	city = parent
	spots = at
	for i in mini(count,spots.size()):
		var l := OmniLight3D.new()
		l.omni_range = RANGE
		l.omni_attenuation = 1.15
		l.light_color = Color("ffcf94")
		l.light_specular = 0.3
		l.light_cull_mask = 1
		l.shadow_enabled = false   # 灯在灯罩里头，开了影子会被自己的灯罩挡住
		l.visible = false
		add_child(l)
		_lights.append(l)

func _process(dt: float) -> void:
	_wait -= dt
	if _wait>0 or not city.travel: return
	_wait = 0.1
	var day := city.travel.day_night
	var on := 1.0-smoothstep(DayNight.LAMP_LOW,DayNight.LAMP_HIGH,day.sun_height)
	var eye := get_viewport().get_camera_3d()
	var found := []
	if on>0 and eye:
		var p := to_local(eye.global_position)
		for q in spots:
			var d := q.distance_to(p)
			if d<FAR: found.append([d,q])
	found.sort_custom(func(a: Array,b: Array) -> bool: return a[0]<b[0])
	var edge: float = minf(FAR,found[count][0] if found.size()>count else FAR)
	for i in _lights.size():
		var l := _lights[i]
		l.visible = i<found.size()
		if not l.visible: continue
		l.position = found[i][1]
		var d: float = found[i][0]
		l.light_energy = 8.0*on*day.lamp_scale*(1.0-smoothstep(minf(NEAR,edge*0.7),edge,d))
