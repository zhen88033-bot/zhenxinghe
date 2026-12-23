extends RefCounted
## 车的影子替身：几十个面的车形轮廓，只投影子、不画出来。精细的车身一辆几万面，拿来投影子太费。
static var _made := {}

## 按车身网格的大小做一个轮廓，略小一圈，免得影子落回车漆上
static func car(body: Mesh) -> Mesh:
	var box := body.get_aabb()
	var key := box.size.snapped(Vector3.ONE*0.05)
	if _made.has(key): return _made[key]
	# 侧面轮廓：x 是从车头到车尾的几成，y 是高的几成。高个子的是面包车、货车
	var side := [Vector2(-.5,.08),Vector2(-.5,.48),Vector2(-.24,.55),Vector2(-.10,1),Vector2(.18,1),Vector2(.36,.6),Vector2(.5,.52),Vector2(.5,.08)]
	if box.size.y>1.85: side = [Vector2(-.5,.08),Vector2(-.5,.55),Vector2(-.38,1),Vector2(.5,1),Vector2(.5,.08)]
	var mid := box.get_center()
	var half := box.size.x*0.45
	if half>1.05: half = 0.95  # 后视镜不算
	var ring := PackedVector2Array()
	var wide := PackedFloat32Array()
	for q: Vector2 in side:
		wide.append(half*(0.74 if q.y>0.9 and box.size.y<=1.85 else 1.0))  # 轿车的车顶往里收
		ring.append(Vector2(mid.z+q.x*box.size.z*0.95,box.position.y+q.y*box.size.y*0.9))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var u := wide[i]
		var w := wide[(i+1)%ring.size()]
		for p: Vector3 in [Vector3(-u,a.y,a.x),Vector3(u,a.y,a.x),Vector3(w,b.y,b.x),Vector3(-u,a.y,a.x),Vector3(w,b.y,b.x),Vector3(-w,b.y,b.x)]:
			st.add_vertex(p+Vector3(mid.x,0,0))
	var flat := Geometry2D.triangulate_polygon(ring)
	for s: float in [-1.0,1.0]:
		for i in flat: st.add_vertex(Vector3(mid.x+s*wide[i],ring[i].y,ring[i].x))
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	_made[key] = st.commit()
	return _made[key]

## 街上开的车：车身不投影子，改由替身投
static func attach(body: MeshInstance3D) -> void:
	var shade := MeshInstance3D.new()
	shade.name = "影子"
	shade.mesh = car(body.mesh)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(shade)
