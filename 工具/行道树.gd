extends SceneTree
## 预烘焙市区的树，避免进城时逐片生成叶子。改完重新跑一遍：
##   godot --headless --path . --script res://工具/行道树.gd
## 枝叶0–2 是走到跟前看的，一片片小叶子；枝叶中0–2 是同一棵树的简化版；枝叶远 给百米以外的整片树用。
const CENTER := Vector3(0,4.95,0)
const CROWN := Vector3(2.15,2.55,2.15)  # 整片远树的树冠；近处三棵各有各的形状，见 SHAPES
const SHAPES := [Vector3(2.2,2.45,2.05),Vector3(1.85,2.75,1.9),Vector3(2.45,2.25,2.3)]  # 圆的、瘦高的、摊开的
var crown := CROWN

func _initialize() -> void:
	var list := {"枝叶远": _far()}
	for i in 3:
		crown = SHAPES[i]
		list["枝叶%d"%i] = _tree(48+i,true)
		list["枝叶中%d"%i] = _tree(48+i,false)
	for title: String in list:
		var mesh: Mesh = list[title]
		var faces := 0
		for i in mesh.get_surface_count(): faces += mesh.surface_get_array_index_len(i)/3
		print(title," 三角形 ",faces)
		var error := ResourceSaver.save(mesh,"res://资源/网格/%s.res"%title,ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			quit(error)
			return
	quit()

# 一根弯枝：从 a 长到 b，中间往上拱，越往梢越细
func _limb(s: Shaper,a: Vector3,b: Vector3,r0: float,r1: float,lift: float,steps: int,sides: int,bark: Color) -> void:
	var mid := (a+b)*0.5+Vector3.UP*lift
	var from := a
	for i in steps:
		var t := float(i+1)/steps
		var to := a.lerp(mid,t).lerp(mid.lerp(b,t),t)
		s.tube(from,to,lerpf(r0,r1,float(i)/steps),lerpf(r0,r1,t),sides,Shaper.WOOD,bark)
		from = to

# 一片叶子。法线偏向树冠外侧，整棵树才有受光面和背光面
func _leaf(s: Shaper,p: Vector3,dir: Vector3,l: float,w: float,c: Color,cuts: int) -> void:
	dir = dir.normalized()
	var side := dir.cross(Vector3.UP)
	side = Vector3.RIGHT if side.length()<0.1 else side.normalized()
	side = side.rotated(dir,s.rnd(-0.9,0.9))
	var out := ((p-CENTER)/crown).normalized()
	var n := side.cross(dir).normalized()
	if n.dot(out)<0: n = -n
	n = (n*0.45+out*0.75+Vector3.UP*0.2).normalized()
	for q in Refine.leaf(p,p+dir*l,side*w,n,cuts):
		s.v(q[0],q[1],c,Shaper.LEAF,q[2].x,q[2].y,0.75)

func _tree(seed_value: int,fine: bool) -> Mesh:
	var s := Shaper.new(seed_value)
	var bark := Color("5f4d40")
	var sides := 14 if fine else 7
	# 树干：根部撑开，往上略弯
	s.lathe(Vector3.DOWN*0.08,[[0.42,0],[0.30,0.13],[0.235,0.38],[0.21,0.8]],sides,Shaper.WOOD,bark)
	var lean := Vector3(s.rnd(-0.1,0.1),0,s.rnd(-0.1,0.1))
	var fork := Vector3(0,2.0,0)+lean
	_limb(s,Vector3.UP*0.7,fork,0.21,0.165,0.0,3 if fine else 1,sides,bark)
	_limb(s,fork,Vector3(lean.x*2,5.6,lean.z*2),0.15,0.05,0.0,4 if fine else 2,10 if fine else 5,bark)
	if fine:
		for j in 6:  # 露出地面的根
			var dir := Vector3.RIGHT.rotated(Vector3.UP,j*1.047+s.rnd(-0.25,0.25))
			s.tube(dir*0.15+Vector3.UP*0.2,dir*s.rnd(0.5,0.72)+Vector3.DOWN*0.05,0.1,0.025,7,Shaper.WOOD,bark)
	# 主枝
	var nodes := []
	for j in 8:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,j*2.4+s.rnd(-0.2,0.2))
		var from := Vector3(lean.x,1.75+j*0.27,lean.z)
		var to := dir*s.rnd(1.05,1.4)+Vector3.UP*(3.35+j*0.33)
		_limb(s,from,to,0.105-j*0.005,0.04,0.2,5 if fine else 2,8 if fine else 4,bark)
		nodes.append(to)
		nodes.append((from+to)*0.5+Vector3.UP*0.1)
	nodes.append(Vector3(lean.x*2,5.6,lean.z*2))
	# 小枝伸到树冠各处，每个梢头带一簇叶子。外圈一层撑出轮廓，里面一层填密
	var count := 104
	# 树冠不是一个球：几处鼓出来，几处缺一块，能看见天
	var bumps := []
	for j in 7: bumps.append([Vector3(s.rnd(-1,1),s.rnd(-0.5,1),s.rnd(-1,1)).normalized(),s.rnd(-0.30,0.24)])
	for j in count:
		var shell := j%4!=0
		var y := 1.0-2.0*(j+0.5)/count
		var ring := sqrt(1.0-y*y)
		var a := j*2.39996+seed_value
		var unit := Vector3(cos(a)*ring,y,sin(a)*ring)
		var lobe := 1.0+0.13*sin(a*3.0+y*4.0+seed_value)+s.rnd(-0.09,0.09)
		for q in bumps: lobe += q[1]*pow(maxf(unit.dot(q[0]),0.0),6.0)
		var tip := CENTER+unit*crown*(lobe*0.86 if shell else 0.48)
		tip.y = maxf(tip.y,2.75+s.rnd(0,0.3))
		var near: Vector3 = nodes[0]
		for q: Vector3 in nodes:
			if q.distance_squared_to(tip)<near.distance_squared_to(tip): near = q
		_limb(s,near,tip,0.028,0.008,0.12,3 if fine else 1,5 if fine else 3,bark)
		var light := clampf(0.5+unit.y*0.42+(0.0 if shell else -0.35),0,1)
		var tint := s.vary(Color("3a4e28").lerp(Color("738a40"),light),0.13)
		var r := s.rnd(0.5,0.68)
		if fine: 
			for m in 3:  # 梢头再分几根细枝
				_limb(s,tip,tip+Vector3(s.rnd(-1,1),s.rnd(-0.3,1),s.rnd(-1,1)).normalized()*r*0.8,0.008,0.003,0.03,1,3,bark)
		for m in (84 if fine else 18):
			var v := Vector3(s.rnd(-1,1),s.rnd(-1,1),s.rnd(-1,1))
			v = v.normalized()*pow(s.rf(),0.45)
			var p := tip+v*Vector3(r,r*0.8,r)
			var dir := v+unit*0.5+Vector3(s.rnd(-0.5,0.5),s.rnd(-0.75,0.1),s.rnd(-0.5,0.5))
			var l := s.rnd(0.12,0.20) if fine else s.rnd(0.28,0.46)
			_leaf(s,p,dir,l,l*(0.56 if fine else 0.72),s.vary(tint,0.22),1)
	return s.mesh()

# 远处的树冠：一团团不规则的叶团，轮廓别像三个球。材质与地标、路灯一样，会跟着季节变色
func _far() -> Mesh:
	var s := Shaper.new(3)
	var dull := 58  # 地标.gdshader 里晚上被照得多亮
	s.tube(Vector3.ZERO,Vector3(0,3.4,0),0.24,0.12,6,dull,Color("5a4a3a"))
	for j in 13:
		var y := 1.0-2.0*(j+0.5)/13
		var ring := sqrt(1.0-y*y)
		var a := j*2.39996
		var o := CENTER+Vector3(cos(a)*ring,y,sin(a)*ring)*CROWN*0.6
		var r := s.rnd(0.85,1.12)
		s.ell(o,Vector3(r,r*0.92,r),6,4,dull,s.vary(Color("3a5029").lerp(Color("587038"),0.5+y*0.5),0.08),0.3)
	var mesh := s.mesh()
	mesh.surface_set_material(0,load("res://资源/地标.tres"))
	return mesh
