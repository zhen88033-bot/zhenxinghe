extends StaticBody3D
## 同一段路共用静态体，按形状所属的物件处理。禁用而不删除，避免同帧第二个命中下标错位。
const LIMIT := {
	"树":15.0,"路灯":14.0,"监控杆":12.0,"护栏":15.0,"配电箱":12.0,"消防栓":10.0,
	"路牌":7.0,"单车":3.0,"电动车":4.0,"垃圾桶":5.0,"长椅":7.0,"花箱":7.0,
	"石墩":18.0,"邮筒":6.0,"阅报栏":7.0,"灯箱":7.0,"外摆":4.0,"餐桌":4.0,"广告牌":3.0,
	"花桶":3.0,"果摊":5.0,"米袋":4.0,"蒸笼":6.0,"药柜":7.0,"转灯":4.0
}
var parts := {}

func register(ids: Array,key: String,at: Transform3D,detach: Callable) -> void:
	if not LIMIT.has(key) or not detach.is_valid(): return
	var item := {ids=ids,key=key,at=at,detach=detach,broken=false}
	for id in ids: parts[id] = item

# 按法向速度和车重估算冲击。擦边时保留沿街方向的速度。
func strike_prop(index: int,motion: Vector3,normal: Vector3,tonnes: float,vehicle_at: Vector3) -> float:
	var item: Dictionary = parts.get(shape_find_owner(index),{})
	if item.is_empty() or absf(normal.y)>0.7: return 0.0
	if item.broken: return 1.0
	var speed := -motion.dot(normal)
	var limit: float = LIMIT[item.key]
	if item.key=="树": limit *= clampf(item.at.basis.x.length(),0.75,1.45)
	var strength := speed*sqrt(clampf(tonnes/1.5,0.18,4.0))
	if speed<2.5 or strength<limit: return 0.0
	item.broken = true
	for id in item.ids: shape_owner_set_disabled(id,true)
	var mesh: Mesh = item.detach.call()
	item.detach = Callable()
	var forward := Vector3(motion.x,0,motion.z).normalized()
	var lateral := Vector3.UP.cross(forward)
	var offset := (to_global(item.at.origin)-vehicle_at).dot(lateral)
	var dir := global_basis.inverse()*(forward+lateral*clampf(offset*1.5,-1.0,1.0)).normalized()
	var timber: bool = item.key=="树"
	var tall: bool = timber or item.key in ["路灯","监控杆","路牌"]
	var at: Transform3D = item.at
	if mesh:
		var piece := Debris.new()
		add_child(piece)
		piece.launch(mesh,at,dir,speed,tall,timber)
	# 折口和碎片跟着街区一起移动、卸载，不额外生成物理刚体。
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at.origin)
	for i in (12 if timber else 7):
		var chip := BoxMesh.new()
		chip.size = Vector3(rng.randf_range(0.04,0.1),rng.randf_range(0.08,0.34),rng.randf_range(0.03,0.08))
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("dbad71") if timber else Color("53636b")
		if i%2: mat.albedo_color = mat.albedo_color.darkened(0.36)
		chip.material = mat
		var splinter := Debris.new()
		add_child(splinter)
		splinter.launch(chip,Transform3D(Basis.IDENTITY,at.origin),dir.rotated(Vector3.UP,rng.randf_range(-1.25,1.25)),rng.randf_range(5,20),false,false,true)
	if timber:
		var stump := MeshInstance3D.new()
		var base := CylinderMesh.new()
		base.top_radius = 0.21
		base.bottom_radius = 0.32
		base.height = 0.26
		var bark := StandardMaterial3D.new()
		bark.albedo_color = Color("835c39")
		base.material = bark
		stump.mesh = base
		stump.transform = at.translated_local(Vector3.UP*0.13)
		add_child(stump)
	return clampf(1.0-0.51*pow(limit/strength,2)*speed/motion.length(),0.44,0.94)

class Debris extends MeshInstance3D:
	var axis: Vector3
	var drift: Vector3
	var spin: float
	var lift: float
	var height := 0.0
	var floor_y: float
	var angle := 0.0
	var tall: bool
	var rest: float
	var age := 0.0
	var center: Vector3
	var initial: Basis

	func launch(source: Mesh,at: Transform3D,d: Vector3,speed: float,pole: bool,tree: bool,chip := false) -> void:
		mesh = source
		transform = at
		initial = at.basis
		tall = pole
		axis = Vector3.UP.cross(d).normalized()
		floor_y = at.origin.y
		var bounds := source.get_aabb()
		center = Vector3.ZERO if pole else bounds.get_center()
		if pole:
			spin = clampf(speed*0.14,1.25,4.0)
			rest = 1.28 if tree else 1.54
			drift = d*0.55
		else:
			spin = 11.0 if chip else 6.0
			rest = PI*1.5 if chip else PI/2
			lift = speed*0.24 if chip else minf(4.0,speed*0.16)
			drift = d*minf(7.0,speed*0.38)
			height = 0.6 if chip else center.y

	func _physics_process(dt: float) -> void:
		age += dt
		if age>14:
			queue_free()
			return
		if age>12: scale = initial.get_scale()*maxf(0.001,(14-age)*0.5)
		if age>3: return
		if tall: spin += 2.4*sin(angle)*dt
		var next := minf(rest,angle+spin*dt)
		var pivot := transform*center + drift*dt
		angle = next
		basis = Basis(axis,angle)*initial
		if tall:
			drift = drift.move_toward(Vector3.ZERO,dt*1.8)
			pivot.y = floor_y+0.18*sin(angle)
		else:
			lift -= 9.8*dt
			height += lift*dt
			var support := (Transform3D(basis,Vector3.ZERO)*get_aabb()).size.y*0.5
			if height<=support:
				height = support
				lift = -lift*0.27 if lift < -1.0 else 0.0
				drift = drift.move_toward(Vector3.ZERO,dt*10.0)
			pivot.y = floor_y+height
		position = pivot-basis*center
