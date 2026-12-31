extends Node3D
## 城里的路灯：人身边最近的几十盏是真的灯，路面、步道、墙、车和人一起照亮；远处由 街道.gdshader、楼房.gdshader 画出光斑。
## 灯的位置取自 市区近景.gd 收好的烘焙实例。挂在市区下面，跟着市区一起挪。
const COUNT := 24
const FAR := 80.0       # 多远完全由着色器接手，和着色器里的 80 一致
const NEAR := 45.0
const HEAD := Vector3(0,9.35,-2.5)  # 灯头在灯杆的哪儿，灯臂朝 -Z
const ENERGY := 17.0
const SHADED := 2       # 最近的几盏投影子，灯下的人、车和树才落得到地上
const SHADE_FAR := 20.0
const COLOR := Color(1.0,0.80,0.56)
var _lights: Array[SpotLight3D] = []
var _wait := 0.0
var _day: DayNight

func setup(day: DayNight) -> void:
	_day = day
	for i in COUNT:
		var l := SpotLight3D.new()
		l.spot_angle = 70
		l.spot_angle_attenuation = 1.1
		l.spot_range = 24
		l.spot_attenuation = 1.0
		l.light_color = COLOR
		l.light_specular = 0.35
		l.light_cull_mask = 1  # 屋里的东西在别的层，不透过墙照进去
		l.shadow_enabled = false
		l.shadow_bias = 0.06
		l.shadow_normal_bias = 1.5
		l.visible = false
		add_child(l)
		_lights.append(l)

## 每秒重挑几次最近的灯；亮度随远近渐变，换灯时那盏正好是暗的
func follow(details: RefCounted, p: Vector3, dt: float) -> void:
	_wait -= dt
	if _wait>0: return
	_wait = 0.1
	var on := 1.0-smoothstep(DayNight.LAMP_LOW,DayNight.LAMP_HIGH,_day.sun_height)
	var found := []
	var o: Vector4 = get_parent().outage
	if on>0 and details.center!=Vector2i.MAX:
		var k := Vector2i((Vector2(p.x,p.z)/details.CELL).floor())
		for x in range(k.x-2,k.x+3):
			for z in range(k.y-2,k.y+3):
				for e: Array in details.cells.get(Vector2i(x,z),[]):
					if e[0]!="路灯" or not is_instance_valid(e[3]) or details.broken.has(e[1].origin): continue
					var at: Vector3 = e[1].orthonormalized()*HEAD
					var d := at.distance_to(p)
					if o.w>0.5 and Vector2(e[1].origin.x-o.x,e[1].origin.z-o.y).length()<o.z: continue   # 这一片停着电
					if d<FAR: found.append([d,at])
	found.sort_custom(func(a: Array,b: Array) -> bool: return a[0]<b[0])
	var edge: float = minf(FAR,found[COUNT][0] if found.size()>COUNT else FAR)
	for i in COUNT:
		var l := _lights[i]
		l.visible = i<found.size()
		if not l.visible: continue
		l.transform = Transform3D(Basis(Vector3.RIGHT,-PI/2),found[i][1])
		# 影子随远近淡入淡出，换灯时看不出跳
		l.shadow_opacity = 1.0-smoothstep(SHADE_FAR*0.6,SHADE_FAR,found[i][0])
		l.shadow_enabled = i<SHADED and _day.shadows and l.shadow_opacity>0
		l.light_energy = ENERGY*on*_day.lamp_scale*(1.0-smoothstep(minf(NEAR,edge*0.7),edge,found[i][0]))
	RenderingServer.global_shader_parameter_set("lamp_real",1.0 if found else 0.0)
