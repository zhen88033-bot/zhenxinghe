extends Node3D
## 园里的游客：沿着园路溜达，在设施前头站着看，坐在车上的举着手。只在开园时出来，玩家走远了就不动。
const Models := preload("res://脚本/街景造型.gd")
const COATS := ["d8534a","3f86b8","e0a43c","5b9a68","8a68ae","e07f9e","46707f"]
const LINES := ["过山车翻过去那一下，我眼睛都没敢睁。","摩天轮转到顶上能看见整个星华广场。","先坐木马，再坐碰碰车，最后套圈！","海盗船坐最边上那排才过瘾。",
	"天黑了灯一亮，比白天好看。","我家孩子还差两厘米才能坐跳楼机。","套圈要抬高一点扔，落下来才稳。","对面广场坐会儿，再过来坐摩天轮，正好。"]

class Guest extends StaticBody3D:
	var crowd: Node3D
	var body := Node3D.new()
	var limbs: Array[MeshInstance3D] = []
	var from := 0
	var to := 0
	var t := 0.0
	var pace := 1.2
	var phase := 0.0
	var rest := 0.0
	var dodge := 0.0      # 往哪边让
	var aside := 0.0
	var off := Vector2.ZERO
	var line := ""
	var last := -10000
	func prompt() -> String: return "和游客聊聊"
	func use() -> void:
		last = Time.get_ticks_msec()
		crowd.park.travel.notice.emit(line)

var park: Node3D
var guests: Array[Guest] = []
var figures := []       # 每种打扮的一套零件
var _seated := {}
var _rng := RandomNumberGenerator.new()

func build() -> void:
	_rng.seed = 1023
	for i in 7: figures.append(Models.walker(Color(COATS[i]),i%2==0,"",[Models.DARK,Color("4a5a78"),Color("6b5a48")][i%3],i*3+1))
	for i in 16:
		var g := Guest.new()
		g.crowd = self
		g.line = LINES[i%LINES.size()]
		g.collision_layer = 0
		g.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.56,1.75,0.5)
		cs.shape = box
		cs.position.y = 0.88
		g.add_child(cs)
		var torso := MeshInstance3D.new()
		torso.mesh = figures[i%7][0]
		torso.visibility_range_end = 120
		g.body.add_child(torso)
		g.limbs = Models.pedestrian(g.body,figures[i%7],90)
		g.add_child(g.body)
		if i%5==4: g.body.scale = Vector3.ONE*0.72   # 带来的孩子
		add_child(g)
		g.from = _rng.randi_range(0,park.WALKS.size()-1)
		g.to = park.LINKS[g.from][0]
		g.t = _rng.randf()
		g.pace = _rng.randf_range(0.9,1.35)
		g.off = Vector2(_rng.randf_range(-1.2,1.2),_rng.randf_range(-1.2,1.2))
		guests.append(g)

## 坐着的人合成一个网格，座面中心是原点，朝 -Z。up 是举着手
func seated(kind: int, up: bool) -> Mesh:
	var key := [kind%7,up]
	if _seated.has(key): return _seated[key]
	var root := Node3D.new()
	var torso := MeshInstance3D.new()
	torso.mesh = figures[kind%7][0]
	root.add_child(torso)
	var limbs := Models.pedestrian(root,figures[kind%7])
	for i in 2:
		var leg := limbs[i*2+1]
		leg.rotation.x = 1.45
		(leg.get_child(0) as Node3D).rotation.x = -1.4
		var arm := limbs[i*2]
		arm.rotation = Vector3(2.75,0,(i*2-1)*0.22) if up else Vector3(0.75,0,0)
		(arm.get_child(0) as Node3D).rotation.x = 0.25 if up else 0.7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_gather(root,Transform3D(Basis.IDENTITY,Vector3(0,-0.77,0)),st)
	st.index()
	var maker := ImporterMesh.new()   # 离远了自动换成面少的一档
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES,st.commit_to_arrays(),[],{},torso.mesh.surface_get_material(0))
	maker.generate_lods(60,-1,[])
	_seated[key] = maker.get_mesh()
	root.free()
	return _seated[key]

func _gather(n: Node3D, t: Transform3D, st: SurfaceTool) -> void:
	if n is MeshInstance3D and n.mesh:
		for i in n.mesh.get_surface_count(): st.append_from(n.mesh,i,t)
	for c in n.get_children(): if c is Node3D: _gather(c,t*c.transform,st)

func fill(ride: Node3D, share: float, up := false) -> void:
	for i in ride.seats.size():
		if _rng.randf()>share: continue
		var q = ride.seats[i]
		var mi := MeshInstance3D.new()
		mi.mesh = seated(_rng.randi(),up and _rng.randf()<0.6)
		mi.visibility_range_end = 130
		q.holder.add_child(mi)
		mi.transform = q.at
		q.guest = mi
		q.spot.collision_layer = 0

func tick(dt: float, here: Vector3) -> void:
	for g in guests:
		var a: Vector2 = park.WALKS[g.from]+g.off
		var b: Vector2 = park.WALKS[g.to]+g.off
		var span := maxf(0.1,a.distance_to(b))
		var at := a.lerp(b,g.t)
		var d := a.direction_to(b)
		var you := Vector2(here.x,here.z)-at
		var stop := g.rest>0
		g.rest = maxf(0,g.rest-dt)
		if not stop:
			g.t += g.pace*dt/span
			g.phase += dt*g.pace*4.9
			if g.t>=1:
				var old := g.from
				g.from = g.to
				g.t = 0
				var next: Array = park.LINKS[g.from].duplicate()
				if next.size()>1: next.erase(old)
				g.to = next[_rng.randi()%next.size()]
				if _rng.randf()<0.3: g.rest = _rng.randf_range(3,9)
		var face := atan2(-d.x,-d.y)
		if Time.get_ticks_msec()-g.last<3000: face = atan2(-you.x,-you.y)
		elif g.rest>0 and absf(g.pace*10-roundf(g.pace*10))<0.35: face = atan2(-(20-at.x),-(-20-at.y))   # 站着的朝园子当中看热闹
		# 迎面碰上玩家就侧身让过去，不把人堵住
		var need := 0.0
		if absf(here.y-TOP)<1.5 and absf(you.dot(d))<1.7 and absf(you.dot(d.orthogonal()))<0.95:
			if g.dodge==0: g.dodge = -1.0 if you.dot(d.orthogonal())>0 else 1.0
			need = (0.95+g.dodge*you.dot(d.orthogonal()))*g.dodge
		elif absf(g.aside)<0.05: g.dodge = 0
		g.aside = move_toward(g.aside,need,dt*3.0)
		at += d.orthogonal()*g.aside
		g.position = Vector3(at.x,TOP+0.01,at.y)
		g.rotation.y = lerp_angle(g.rotation.y,face,1-exp(-dt*6))
		var drop := Models.walk_cycle(g.limbs,g.phase,0.0 if stop else 1.0)
		g.body.position.y = -drop*g.body.scale.y
		for i in [1,3]: g.limbs[i].position.y += drop

const TOP := 0.16

func appear(v: bool) -> void:
	visible = v
	for g in guests: g.collision_layer = (2 | DriveVehicle.CROWD_MASK) if v else 0
