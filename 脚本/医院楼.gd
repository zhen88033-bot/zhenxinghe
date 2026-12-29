extends Node3D
## 别的医院里走得进去的楼：门诊楼、住院楼、急诊、医技、发热门诊、体检中心。外头有几层，里头就有几层。
## 坐标以楼底正中为原点，+Z 是朝院门的正面。外墙还是原来那套（楼房.gdshader 只画朝外的面，从里头看出去是通的），
## 正门那一段开成真门洞；人走到哪层，哪层才摆出来（医院楼层.gd），楼梯电梯在正中靠背面（医院楼芯.gd）。
const Tower := preload("res://脚本/写字楼.gd")
const Near := preload("res://脚本/市区近景.gd")
const Floor := preload("res://脚本/医院楼层.gd")
const Core := preload("res://脚本/医院楼芯.gd")
const Plan := preload("res://脚本/医院分科.gd")
const Art := preload("res://脚本/医院陈设.gd")
const Yard := preload("res://脚本/小区.gd")
const F := .08
const HALF := {"门诊":1.9,"住院":1.35}      ## 走廊半宽
const FULL := {"门诊":"门诊楼","住院":"住院楼","急诊":"急诊楼","医技":"医技楼","发热":"发热门诊","体检":"体检中心"}

var info: Dictionary       # {at, form, size, color, data, storeys, seed, kind, hospital, tone}
var world: Travel
var city: City
var hx: float
var hz: float
var fh: float
var core: Core
var floors := {}           # 第几层（从 1 数）-> 医院楼层
var storey := 0            # 人在哪层，0 是还在外头
var door := []             # 门洞 [半宽, 高]
var _cols := 0
var _leaves: Array[Node3D] = []
var _open := 0.0
var _swapped: Array[Node3D] = []   # 收起来的假门脸
var _wait := 0.0

func setup(t: Dictionary,town: City,travel: Travel) -> void:
	info = t
	city = town
	world = travel
	name = "医院楼"
	transform = (t.form as Transform3D)*Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)
	hx = t.size.x/2
	hz = t.size.z/2
	fh = t.data.g
	_cols = maxi(1,floori(t.size.x/3.9+.001))
	var hall := _middle(11.0)
	door = [minf(8.9,(hall[1]-hall[0])*bay()/2-.35),2.72] if t.kind=="门诊" else [2.4,2.5]
	_shell()
	core = Core.new()
	core.position = Vector3(-Core.W/2,0,-half())
	var levels: Array[float] = []
	var names: Array[String] = []
	for n in range(1,t.storeys+1):
		levels.append((n-1)*fh+F)
		names.append(Plan.title(t.kind,n,t.storeys,t.seed))
	core.setup(levels,names,Plan.plan(t.kind,1,t.storeys,t.seed).tint,world)
	add_child(core)
	_entrance()
	for sun: Light3D in [world.day_night.sunlight,world.day_night.starlight]: sun.light_cull_mask &= ~Floor.LAYER
	_need(1)

func half() -> float: return HALF.get(info.kind,1.3)
func bay() -> float: return info.size.x/_cols
func height() -> float: return .8*fh+.15-F     ## 屋里净高
func step() -> Vector3: return transform*Vector3(0,0,hz+1.8)

## 正中几个开间，至少 w 米宽，跟总数同奇偶，左右才对称
func _middle(w: float) -> Array:
	var n := ceili(w/bay()-.02)
	if n%2!=_cols%2: n += 1
	return [(_cols-n)/2,(_cols+n)/2]

func inside(p: Vector3) -> bool:
	var o := to_local(p)
	return absf(o.x)<hx and absf(o.z)<hz+.1 and o.y>-.6 and o.y<info.size.y+.2

# ───────── 外壳 ─────────
func _shell() -> void:
	var s := Shaper.new(1)
	var gap: float = door[0]/info.size.x
	var body := Node3D.new()
	body.name = "外墙"
	body.rotation.y = PI
	add_child(body)
	for side in 4:
		if side!=2:
			Tower._wall(s,side,-.5,.5,0,1)
			continue
		Tower._wall(s,side,-.5,-gap,0,1)
		Tower._wall(s,side,gap,.5,0,1)
		Tower._wall(s,side,-gap,gap,door[1]/info.size.y,1)
	s.quad(Vector3(-.5,1,-.5),Vector3(.5,1,-.5),Vector3(.5,1,.5),Vector3(-.5,1,.5),Vector3.UP,Tower.LIT,Color.WHITE)
	var m := s.mesh()
	m.surface_set_material(0,preload("res://资源/楼房.tres"))
	var it := {size=info.size,y=0.0,color=info.color,data=info.data}
	for q in [["墙",m],["体块",Near.new().mass_mesh(func(part: int,_n: int) -> bool: return part>0)]]:
		var mi := MultiMeshInstance3D.new()
		mi.name = q[0]
		mi.multimesh = Tower._paint_mm(q[1],[it])
		mi.custom_aabb = AABB(Vector3(-hx,0,-hz),info.size).grow(12)
		body.add_child(mi)
	s = Shaper.new()
	var top: float = info.size.y
	s.col(-hx,-.1,-hz,hx,top,-hz+.12)
	for k: float in [-1.0,1.0]:
		s.col(minf(k*hx,k*(hx-.12)),-.1,-hz,maxf(k*hx,k*(hx-.12)),top,hz)
		s.col(minf(k*door[0],k*hx),-.1,hz-.12,maxf(k*door[0],k*hx),top,hz)
	s.col(-door[0],door[1],hz-.12,door[0],top,hz)
	s.col(-hx,top-.15,-hz,hx,top,hz)
	s.box(-door[0],-.1,hz-.4,door[0],F,hz+.02,Shaper.QUARTZ,Color("8d8b84"))
	s.col(-door[0],-.3,hz-.4,door[0],F,hz+.3)
	# 门洞里侧的收口：外墙到大厅那道墙之间
	for k: float in [-1.0,1.0]: s.box(minf(k*door[0],k*(door[0]+.06)),F,hz-.32,maxf(k*door[0],k*(door[0]+.06)),door[1],hz,Shaper.GLOSS,Color("eceeea"))
	s.box(-door[0],door[1],hz-.32,door[0],door[1]+.05,hz,Shaper.GLOSS,Color("eceeea"))
	add_child(s.build("挡"))

func _entrance() -> void:
	var s := Shaper.quick()
	if info.kind=="门诊": city.estates._clinic_door(s,true)
	else: city.estates._side_door(s,info.tone,true)
	var mi := s.build("真门脸")
	mi.position = Vector3(0,0,hz)
	add_child(mi)
	var w := 1.5 if info.kind=="门诊" else 1.2
	var l := Shaper.quick()
	Art.glass_leaf(l,w,2.6 if info.kind=="门诊" else 2.44)
	var mesh := l.mesh()
	for k in 2:
		var leaf := MeshInstance3D.new()
		leaf.name = "自动门"
		leaf.mesh = mesh
		# 固定侧窗框最外沿在 .16，门扇框厚 .06，沿外侧独立轨道滑动。
		leaf.position = Vector3(-w if k==0 else 0.0,-.03,hz+.20)
		leaf.set_meta("x",leaf.position.x)
		leaf.set_meta("k",(-1.0 if k==0 else 1.0)*w*.94)
		add_child(leaf)
		_leaves.append(leaf)
	_swap()

## 小区.gd 挂的那扇画着玻璃的假门收起来；片区重挂了就再收一次
func _swap() -> void:
	for n: Node3D in get_tree().get_nodes_in_group("医院门") if is_inside_tree() else []:
		if n in _swapped or not n.is_visible_in_tree(): continue
		if to_local(n.global_position).distance_to(Vector3(0,0,hz))>1.0: continue
		_swapped.append(n)
		_fake(n,false)

static func _fake(n: Node3D,on: bool) -> void:
	n.visible = on
	for b: StaticBody3D in n.find_children("*","StaticBody3D",true,false): b.collision_layer = 1 if on else 0

func close() -> void:
	for n in _swapped: if is_instance_valid(n): _fake(n,true)
	_swapped.clear()

# ───────── 楼层 ─────────
func _spec(n: int) -> Dictionary:
	var edges := []
	for i in _cols+1: edges.append(-hx+i*bay())
	edges[0] = -hx+.25
	edges[-1] = hx-.25
	var wins := []
	for i in _cols: wins.append([-hx+(i+.2)*bay(),-hx+(i+.8)*bay(),.28*fh,.8*fh])
	var c := _middle(Core.W)
	var m := _middle(11.0 if n==1 else 7.4)
	var x := Core.W/2
	var p := Plan.plan(info.kind,n,info.storeys,info.seed)
	var spec := {kind=info.kind,storey=n,total=info.storeys,seed=info.seed,x0=-hx+.25,x1=hx-.25,z0=-hz+.25,z1=hz-.25,h=height(),zc=0.0,c=half(),edges=[edges,edges],wins=[wins,wins],core=0.0,
		segs=[{side=0,i0=0,i1=c[0],dir=-1},{side=0,i0=c[1],i1=_cols,dir=1},{side=1,i0=0,i1=m[0],dir=-1},{side=1,i0=m[1],i1=_cols,dir=1}],
		mid={side=1,i0=m[0],i1=m[1],kind="大厅" if n==1 else "护士站",name=p.name if n==1 else "护士站"},gaps=[[0,-x,x]],where=where,guide=guide}
	if n==1: spec.entry = door
	return spec

func _need(n: int) -> void:
	if floors.has(n): return
	var f := Floor.new()
	f.setup(_spec(n),world)
	f.position.y = (n-1)*fh
	add_child(f)
	floors[n] = f

## 某一步在这栋楼的几层
func where(action: String) -> String:
	if action=="服药": return "护士站对面的饮水机就能接水"
	for n in range(1,info.storeys+1):
		for item: String in Plan.plan(info.kind,n,info.storeys,info.seed).items:
			if item.ends_with("|"+action): return "在这栋楼 %d 层%s" % [n,item.split("|")[1]]
	return "请到院门口那栋门诊楼" if info.kind!="门诊" else "看院区指引牌"

func guide() -> String:
	var lines := PackedStringArray()
	for n in mini(4,info.storeys): lines.append("%d 层%s" % [n+1,core.names[n]])
	return "导诊：%s%s" % ["，".join(lines),"……再往上看电梯口的牌子" if info.storeys>4 else ""]

func _process(dt: float) -> void:
	if world==null: return
	var you := to_local(world.player.global_position)
	var want := absf(you.x)<2.6 and absf(you.z-hz)<3.0 and you.y>-1 and you.y<2.5
	_open = move_toward(_open,float(want),dt*1.7)
	for l in _leaves: l.position.x = l.get_meta("x")+l.get_meta("k")*smoothstep(0,1,_open)
	_wait -= dt
	if _wait<=0:
		_wait = .5
		_swap()

## 每个物理帧：人到哪层，哪层摆出来；坐电梯时先备好要去的那层
func follow() -> void:
	var p := world.player.global_position
	var y := to_local(p).y
	storey = core.storey_at(y)+1 if inside(p) else 0
	var keep := {}
	keep[maxi(1,storey)] = true
	if storey and core.lift.moving and core.lift.inside(): keep[core.lift.want+1] = true
	for n in keep: _need(n)
	for n in floors.keys():
		var f: Node3D = floors[n]
		if n!=storey and storey>0 or storey==0 and n>1:
			f.visible = false
			if not keep.has(n):
				floors.erase(n)
				remove_child(f)
				f.queue_free()
		else: f.visible = true
	if storey and absf(y-core.levels[storey-1])<1.0: floors[storey].finish()

## 读档、瞬移进来：站的那层马上全摆好
func arrive() -> void:
	core.settle(world.player.global_position)
	follow()
	if storey: floors[storey].finish(true)
