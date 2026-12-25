extends SceneTree
## 找叠在一起会闪的面：同一个模型里，两个颜色不同的面在同一平面上、朝同一边、又露在外面。镜头一动，显卡就分不清该画哪个。
##   godot --path . --headless --script res://工具/重叠面测试.gd [-- 只查名字里带这个字的]
const NEAR := 0.0006     # 隔多近算叠在一起（米）
const LEAST := 0.001     # 露出来的重叠不到这么大（平方米）就不管
const Portal := preload("res://脚本/菜市场.gd")
var failed := false
var only := ""
var seen := 0

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	if OS.get_cmdline_user_args(): only = OS.get_cmdline_user_args()[0]
	var began := Time.get_ticks_msec()
	var props := preload("res://脚本/街边造型.gd").new()
	var source := FileAccess.get_file_as_string("res://脚本/街边造型.gd")
	var pick := RegEx.create_from_string("(?m)^\t\t((?:\"[^\"]+\",?)+):")
	for line in pick.search_all(source.get_slice("func model(",1).get_slice("\nconst ",0)):
		for key in line.get_string(1).replace("\"","").split(",",false): check("路边·"+key,func(): return props.model(key))
	var signs := preload("res://脚本/招牌.gd").new()
	for key: String in signs.names(): check(key,func(): return signs.model(key))
	var market := Portal.new()
	for kind: String in Portal.GOODS: check("摊位·"+kind,func(): return market.stall_mesh(kind))
	for fh: float in [3.6,3.9]:
		var p := {wide=17.2,span=4,unit=4.3,fh=fh}
		for part: Callable in [Portal.portal,Portal.shutter]:
			var s := Shaper.new()
			part.call(s,p)
			check("菜市场·%s·%.1f"%[part.get_method(),fh],s.mesh)
	var kit: Dictionary = load("res://脚本/公交造型.gd").kit()
	for part: String in ["body","door"]: check("公交·"+part,func(): return kit[part])
	var school := preload("res://脚本/小学楼.gd").new()
	for piece: String in ["_pupil_desk","_class_back","_library","_studio","_music","_lecture"]:
		check("小学·"+piece,func() -> Mesh:
			var s := Shaper.new(5)
			school.primary_desks = false
			match piece:
				"_pupil_desk": school._pupil_desk(s,0,0,3)
				"_class_back": school._class_back(s,5,-5.35,-10.44)
				"_library": school._library(s,6,-10.44)
				"_lecture": school._lecture(s,5,-5.35,-10.44,"教室")
				_: school.call(piece,s,6,-5.35)
			return s.mesh())
	for level in 2: check("小学·外墙%d"%level,func() -> Mesh:
		school._level = level
		return school._walls(34,14,level==0,true).mesh())
	check("小学·走廊",func() -> Mesh:
		var n: MeshInstance3D = school._storey(26,14,1,4,1,10,"")
		var m := n.mesh
		n.free()
		return m)
	school.free()
	print("重叠面测试 ","有要改的" if failed else "全过","，查了 %d 样，用 %.1f 秒"%[seen,(Time.get_ticks_msec()-began)/1000.0])
	quit(int(failed))

## 单看这个模型露着、放到游戏里其实看不见的地方，别的测试接着写
func hidden(_title: String, _at: Vector3, _n: Vector3) -> bool: return false

func check(title: String, make: Callable) -> void:
	if only and not only in title: return
	seen += 1
	var m: Mesh = make.call()
	var tris := []
	var bins := {}
	var near := {}   # 一米一格 -> 碰到这格的三角面，看露没露出来时只比附近的
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] else PackedInt32Array(range(v.size()))
		if not arr[Mesh.ARRAY_NORMAL] or not arr[Mesh.ARRAY_COLOR]: continue
		var clear := m is ArrayMesh and (m as ArrayMesh).surface_get_name(s)=="玻璃"
		for i in range(0,idx.size(),3):
			var a := v[idx[i]]
			var b := v[idx[i+1]]
			var c := v[idx[i+2]]
			var n := (b-a).cross(c-a)
			if n.length()<1e-6: continue
			n = n.normalized()
			var real: Vector3 = arr[Mesh.ARRAY_NORMAL][idx[i]]
			if n.dot(real)<0: n = -n
			var tri := {a=a,b=b,c=c,n=n,d=n.dot(a),axis=n.abs().max_axis_index(),clear=clear,
				ink="玻璃" if clear else Color(arr[Mesh.ARRAY_COLOR][idx[i]]).to_html()}
			tris.append(tri)
			tri.lo = a.min(b).min(c)
			tri.hi = a.max(b).max(c)
			if not clear:
				var lo := Vector3i(tri.lo.floor())
				var hi := Vector3i(tri.hi.floor())
				for x in range(lo.x,hi.x+1): for y in range(lo.y,hi.y+1): for z in range(lo.z,hi.z+1): near.get_or_add(Vector3i(x,y,z),[]).append(tri)
			if n.y<-0.9: continue   # 朝下的贴着地，看不见
			var key := Vector4i(roundi(n.x*50),roundi(n.y*50),roundi(n.z*50),roundi(tri.d*500))
			for k in 2:
				var slot := key+Vector4i(0,0,0,k)
				if not bins.has(slot): bins[slot] = []
				bins[slot].append(tri)
	var found := {}
	var done := {}
	for slot in bins:
		var l: Array = bins[slot]
		for i in l.size():
			for j in range(i+1,l.size()):
				var p: Dictionary = l[i]
				var q: Dictionary = l[j]
				if p.ink==q.ink: continue
				# 拿另一片的三个角来量，斜面离原点远了，光比 d 不准
				if maxf(absf(p.n.dot(q.a)-p.d),maxf(absf(p.n.dot(q.b)-p.d),absf(p.n.dot(q.c)-p.d)))>NEAR: continue
				var gap: Vector3 = p.lo.max(q.lo)-p.hi.min(q.hi)
				if maxf(gap.x,maxf(gap.y,gap.z))>NEAR: continue
				var pair := [p.a,p.b,p.c,q.a,q.b,q.c]
				if done.has(pair): continue
				done[pair] = true
				for cut in Geometry2D.intersect_polygons(_flat(p),_flat(q)):
					var area := 0.0
					var mid := Vector2.ZERO
					for k in cut.size():
						area += (cut[k]-cut[0]).cross(cut[(k+1)%cut.size()]-cut[0])/2
						mid += cut[k]/cut.size()
					area = absf(area)/maxf(absf(p.n[p.axis]),0.1)
					if area<1e-5: continue
					# 正中和靠近每个角各看一眼，露出来几成就算几成
					var at := Vector3.INF
					var shown := 0
					for k in cut.size()+1:
						var spot := _lift(mid.lerp(cut[k],0.9) if k<cut.size() else mid,p)
						if hidden(title,spot,p.n) or not _seen(spot+p.n*0.002,p.n,near): continue
						shown += 1
						at = spot
					if shown==0: continue
					area *= float(shown)/(cut.size()+1)
					var name := "%s 和 %s"%[p.ink,q.ink]
					var was: Array = found.get(name,[0.0,at,p.n])
					was[0] += area
					found[name] = was
	for name in found:
		if found[name][0]<LEAST: continue
		failed = true
		print("叠着 %s：%.4f 平方米，%s，在 %s 朝 %s"%[title,found[name][0],name,found[name][1].snappedf(0.001),found[name][2].snappedf(0.01)])

static func _flat(t: Dictionary) -> PackedVector2Array:
	var r := PackedVector2Array()
	for p: Vector3 in [t.a,t.b,t.c]: r.append([Vector2(p.y,p.z),Vector2(p.x,p.z),Vector2(p.x,p.y)][t.axis])
	return r

static func _lift(p: Vector2, t: Dictionary) -> Vector3:
	match t.axis:
		0: return Vector3((t.d-t.n.y*p.x-t.n.z*p.y)/t.n.x,p.x,p.y)
		1: return Vector3(p.x,(t.d-t.n.x*p.x-t.n.z*p.y)/t.n.y,p.y)
	return Vector3(p.x,p.y,(t.d-t.n.x*p.x-t.n.y*p.y)/t.n.z)

# 从这一点往外看九个方向，有一个方向两米内没东西挡着，就算露在外面
static func _seen(at: Vector3, n: Vector3, near: Dictionary) -> bool:
	var tris := []
	var lo := Vector3i((at-Vector3.ONE*2).floor())
	var hi := Vector3i((at+Vector3.ONE*2).floor())
	var box := AABB(at-Vector3.ONE*2,Vector3.ONE*4)
	var had := {}
	for x in range(lo.x,hi.x+1): for y in range(lo.y,hi.y+1): for z in range(lo.z,hi.z+1):
		for t: Dictionary in near.get(Vector3i(x,y,z),[]):
			# 正面朝外的点，只有伸到它前头的面才挡得住
			if t.n.dot(at)==t.d or maxf((t.a-at).dot(n),maxf((t.b-at).dot(n),(t.c-at).dot(n)))<=0 or not box.intersects(AABB(t.lo,t.hi-t.lo).grow(0.001)): continue
			var id := [t.a,t.b,t.c]
			if had.has(id): continue
			had[id] = true
			tris.append(t)
	var u := n.cross(Vector3.UP if absf(n.y)<0.9 else Vector3.RIGHT).normalized()
	var w := n.cross(u)
	for k in 9:
		var d := n if k==0 else (n+(u*cos(k*PI/4)+w*sin(k*PI/4))*1.2).normalized()
		var shut := false
		for t: Dictionary in tris:
			var hit = Geometry3D.ray_intersects_triangle(at,d,t.a,t.b,t.c)
			if hit!=null and at.distance_to(hit)<2.0:
				shut = true
				break
		if not shut: return true
	return false
