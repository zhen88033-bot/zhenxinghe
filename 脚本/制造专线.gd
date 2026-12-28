extends RefCounted
## 九厂各自的实体专线。规则是可复现的游戏演示规格，不是现实工业标准或危险设备操作指导。
const Hall := preload("res://脚本/厂房内景.gd")
const Cell := preload("res://脚本/制造合装.gd")
const Spot := preload("res://脚本/人生互动.gd")
const F := Hall.F
const STAFF := Vector3(-11.25,F,-28.2)
const CENTER := Vector3(-13.55,F,-27.03)
const WHITE := Color("f4f2e8")
const DARK := Color("303a40")
const TITLES := {
	"C1":"冷链装箱 · 计数与保温衬垫", "C2":"礼盒排布 · 三格花样", "C3":"样衣整叠 · 袖口与折面",
	"C4":"家具试装 · 面板朝向与横撑", "C5":"建材装载 · 模拟左右均衡", "C6":"民用样轴 · 展示量规测配",
	"C7":"印色试样 · 两向套印对齐", "C8":"模拟外包装 · 批次追溯", "C9":"民用灯板 · 三灯组合测试"}
const STEPS := {
	"C1":["放入一瓶","取出一瓶","放取保温衬垫","秤台验箱"],
	"C2":["选甲花样","选乙花样","取回最后一格","礼盒检验"],
	"C3":["折展左袖","折展右袖","翻面整平","叠衣验收"],
	"C4":["旋转样板","装取横撑","试配定位","试装确认"],
	"C5":["左垛加一块","右垛加一块","取回上一块","平衡验收"],
	"C6":["读取样件刻格","量规减一格","量规加一格","测配复核"],
	"C7":["水平偏移调整","竖直偏移调整","查看套印样","套印验收"],
	"C8":["复核左侧模拟标签","复核中间模拟标签","复核右侧模拟标签","追溯确认"],
	"C9":["切换左灯","切换中灯","切换右灯","灯板检验"]}
const VERBS := {"C1":"冷链计数", "C2":"排列礼盒", "C3":"折叠样衣", "C4":"试装定位", "C5":"均衡码料", "C6":"测配样轴", "C7":"套印对齐", "C8":"复核标签", "C9":"灯板测试"}
var station
var unit
var root: Node3D
var code := ""
var active := false
var done := false
var v := 0
var state := {}
var npc_state := {}
var nv := 0
var npc_active := false
var buttons: Array[StaticBody3D] = []
var meshes: Array[MeshInstance3D] = []
var npc_meshes: Array[MeshInstance3D] = []
var note: Label3D
var npc_note: Label3D
var names: Array[Label3D] = []
var markers: Array[Label3D] = []
var npc_markers: Array[Label3D] = []
var feedback := ""
var mistakes := 0
var npc_progress := 0

func _block(s: Shaper,x: float,y: float,z: float,dx: float,dy: float,dz: float,col: Color,solid:=false) -> void:
	if solid: s.solid_box(x-dx/2,y-dy/2,z-dz/2,x+dx/2,y+dy/2,z+dz/2,Shaper.INDUSTRIAL_PAINT,col)
	else: s.box(x-dx/2,y-dy/2,z-dz/2,x+dx/2,y+dy/2,z+dz/2,Shaper.INDUSTRIAL_PAINT,col)
func _label(words: String,p: Vector3,h: float,col: Color=WHITE) -> Label3D:
	return unit._word(words,p,h,col,PI,root)
func _mesh_box(size: Vector3,col: Color) -> Mesh:
	var m := BoxMesh.new()
	m.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = .77
	m.material = mat
	return m
func _make_mesh(where_: Vector3,m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.position = where_
	mi.mesh = m
	root.add_child(mi)
	mi.hide()
	return mi
func setup(owner,where_: Node3D) -> void:
	# 车间收搭会重建全部节点，数组只允许指向这一代实体，不能保留已释放对象。
	buttons.clear()
	meshes.clear()
	npc_meshes.clear()
	names.clear()
	markers.clear()
	npc_markers.clear()
	active = false
	done = false
	npc_active = false
	station = owner
	unit = owner.unit
	code = unit.info.id
	root = Node3D.new()
	root.name = "专属工序·"+VERBS[code]
	where_.add_child(root)
	var s := Shaper.quick()
	_block(s,-12.68,F+.84,-27.03,4.18,.10,.74,Color("b5c4c6"),true)
	for x in [-14.63,-12.72,-10.73]:
		for z in [-27.33,-26.74]: _block(s,x,F+.39,z,.09,.78,.09,Color("53686f"),true)
	_block(s,-12.68,F+1.56,-26.66,4.12,.89,.055,Color("2e454b"))
	# 四个实体动作点按各厂对应物件分布，独立专线操作区，不使用菜单。
	for i in 4:
		var x: float = -14.52+i*.72
		var c: Color = unit.info.tint.lightened(.14) if i<3 else Color("7b9f88")
		_block(s,x,F+.93,-27.27,.56,.09,.30,c)
		# 确认台有实体绿色灯块，前三个为各厂本身的操作件。
		if i==3: _block(s,x,F+1.005,-27.23,.34,.08,.18,Color("cce5cb"))
		buttons.append(Spot.make(root,Vector3(x,F+.90,-27.27),Vector3(.54,.19,.28),"",operate.bind(i)))
		buttons[i].words = _words.bind(i)
		_label(STEPS[code][i],Vector3(x,F+.94,-27.43),.087,DARK)
	for x in [-14.65,-12.36,-11.52,-10.78]:
		_block(s,x,F+.91,-26.99,.045,.14,.60,Color("6c8587"))
	# 独特可视化工装本身由下面的模型构成；静态支架与实际操作物分开。
	_fixture(s)
	root.add_child(s.build("专线实体工装"))
	_label(TITLES[code],Vector3(-13.50,F+1.90,-26.70),.125)
	note = _label("等订单牌派来合格品",Vector3(-13.48,F+1.54,-26.70),.111)
	npc_note = _label("工友专线",Vector3(-11.17,F+1.80,-26.70),.095)
	for i in 9:
		meshes.append(_make_mesh(Vector3.ZERO,_mesh_box(Vector3(.15,.15,.15),unit.info.tint)))
		npc_meshes.append(_make_mesh(Vector3.ZERO,_mesh_box(Vector3(.15,.15,.15),unit.info.tint)))
	for i in 3:
		markers.append(_label("",Vector3(-14.10+i*.54,F+1.23,-26.82),.10))
		npc_markers.append(_label("",Vector3(-11.48+i*.27,F+1.22,-26.83),.063))
	_clear()

func _fixture(s: Shaper) -> void:
	# 固定可视工装随厂别改变，模型不增加额外行走碰撞。
	var x := -13.50
	var z := -26.73
	var y := F+.93
	var a: Color = unit.info.tint
	match code:
		"C1":
			for q in [-.55,.55]: _block(s,x+q,y+.10,z,.045,.20,.39,Color("97afb9"))
			_block(s,x+.65,y+.21,z,.25,.40,.14,Color("a9d5df"))
		"C2":
			for q in [-.64,.64]: _block(s,x+q,y+.095,z,.045,.15,.38,Color("b58e60"))
			_block(s,x,y+.12,z-.05,1.23,.10,.05,Color("c69d70"))
		"C3":
			for q in [-.59,.59]: _block(s,x+q,y+.06,z,.06,.10,.46,a.lightened(.23))
			_block(s,x,y+.025,z,1.20,.035,.46,Color("b3a995"))
		"C4":
			for q in [-.49,.49]: _block(s,x+q,y+.12,z,.10,.24,.36,Color("6f827c"))
			_block(s,x,y+.025,z,1.18,.038,.46,Color("b69166"))
		"C5":
			for q in [-.32,.32]: _block(s,x+q,y+.02,z,.55,.04,.46,Color("ac8c65"))
			_block(s,x,y+.09,z,.06,.16,.43,Color("d2a846"))
		"C6":
			for q in [-.56,.56]: _block(s,x+q,y+.10,z,.08,.20,.17,Color("757f83"))
			_block(s,x,y+.05,z,1.24,.06,.18,Color("a5b2b7"))
		"C7":
			for q in [-.46,.46]: _block(s,x+q,y+.05,z,.045,.09,.43,a)
			_block(s,x,y+.025,z,.95,.035,.49,Color("b8c3c5"))
		"C8":
			for q in [-.7,0.0,.7]: _block(s,x+q,y+.05,z,.06,.10,.35,Color("aabcb7"))
			_block(s,x,y+.23,z-.045,.45,.30,.13,Color("4a6966"))
		"C9":
			_block(s,x,y+.025,z,1.22,.04,.49,Color("456854"))
			for q in [-.6,.6]: _block(s,x+q,y+.09,z,.055,.16,.42,Color("718a73"))

func virgin(variant_: int) -> Dictionary:
	match code:
		"C1": return {"n":0,"pad":false}
		"C2": return {"slots":[]}
		"C3": return {"left":false,"right":false,"flat":false}
		"C4": return {"angle":1-variant_,"brace":false,"fitted":false}
		"C5": return {"left":0,"right":0,"history":[]}
		"C6": return {"measured":false,"gauge":0}
		"C7": return {"x":0 if variant_==0 else 2,"y":2 if variant_==0 else 0,"proof":false}
		"C8": return {"fixed":false,"bad":posmod(variant_+1,3)}
		"C9": return {"bits":[false,false,false]}
	return {}
func begin(variant_: int) -> void:
	v = variant_
	state = virgin(v)
	active = true
	done = false
	mistakes = 0
	feedback = ""
	_refresh()
func clear() -> void:
	active = false
	done = false
	feedback = ""
	if is_instance_valid(note):
		_render(virgin(0),0,meshes,markers,false)
		note.text = "参观样板 · 等订单牌派来合格品"
	for b in buttons: b.collision_layer = 2
func _clear() -> void:
	clear()
	for m in npc_meshes: m.hide()
	for l in npc_markers: l.text = ""
func _words(i: int) -> String:
	return STEPS[code][i] if active and not done else STEPS[code][i]+" · "+("已通过" if done else "先接订单")
func target_bits(variant_: int) -> Array: return [true,false,true] if variant_==0 else [false,true,true]
func target_slots(variant_: int) -> Array: return [0,1,0] if variant_==0 else [1,0,1]
func target_count(variant_: int) -> int: return 2+variant_
func require(s: Dictionary,variant_: int) -> bool:
	match code:
		"C1": return s.n==target_count(variant_) and s.pad
		"C2": return s.slots==target_slots(variant_)
		"C3": return s.left and s.right and s.flat
		"C4": return s.angle==variant_ and s.brace and s.fitted
		"C5": return s.left==target_count(variant_) and s.right==target_count(variant_)
		"C6": return s.measured and s.gauge==2+variant_*2
		"C7": return s.x==1 and s.y==1 and s.proof
		"C8": return s.fixed
		"C9": return s.bits==target_bits(variant_)
	return false
func _verb(s: Dictionary,variant_: int,i: int) -> bool:
	# 返回是否做了有效操作；每个工厂的状态结构和成功判定不同。
	match code:
		"C1":
			if i==0: s.n = mini(3,s.n+1)
			elif i==1: s.n = maxi(0,s.n-1)
			else: s.pad = not s.pad
		"C2":
			if i<2 and s.slots.size()<3: s.slots.append(i)
			elif i==2 and not s.slots.is_empty(): s.slots.pop_back()
		"C3":
			if i==0: s.left = not s.left; s.flat = false
			elif i==1: s.right = not s.right; s.flat = false
			elif s.left and s.right: s.flat = not s.flat
			else: return false
		"C4":
			if i==0: s.angle = 1-s.angle; s.fitted = false
			elif i==1: s.brace = not s.brace; s.fitted = false
			elif s.angle==variant_ and s.brace: s.fitted = true
			else: return false
		"C5":
			if i<2 and s.left+s.right<6 and s["left" if i==0 else "right"]<3:
				s["left" if i==0 else "right"] += 1
				s.history.append(i)
			elif i==2 and not s.history.is_empty(): s["left" if s.history.pop_back()==0 else "right"] -= 1
		"C6":
			if i==0: s.measured = true
			elif i==1: s.gauge = maxi(0,s.gauge-1)
			elif i==2: s.gauge = mini(5,s.gauge+1)
		"C7":
			if i==0: s.x = (s.x+1)%3; s.proof = false
			elif i==1: s.y = (s.y+1)%3; s.proof = false
			elif s.x==1 and s.y==1: s.proof = true
			else: return false
		"C8":
			if i==s.bad: s.fixed = true
			else: return false
		"C9": s.bits[i] = not s.bits[i]
	return true
func operate(i: int) -> void:
	if not active or done or not station.working() or station.job!=unit.post.piece or unit.hands_full(): return
	if i==3:
		if require(state,v):
			done = true
			feedback = "专线通过 · 去封签机"
			station.special_done()
		else:
			mistakes += 1
			feedback = "未达到订单要求，再观察实物"
	elif not _verb(state,v,i):
		mistakes += 1
		feedback = "这一步不满足当前工序"
	else: feedback = ""
	_refresh()

func _status(s: Dictionary,variant_: int) -> String:
	match code:
		"C1": return "目标 %d 瓶＋保温衬垫\n现有 %d 瓶 · 衬垫%s"%[target_count(variant_),s.n,"已放" if s.pad else "未放"]
		"C2":
			var names_ := ["甲","乙"]
			var want := target_slots(variant_).map(func(i): return names_[i])
			var now_: Array = s.slots.map(func(i): return names_[i])
			return "目标 %s\n从左填三格：%s"%["-".join(want),"-".join(now_) if now_.size()>0 else "空"]
		"C3": return "双袖折入后翻面整平\n左%s 右%s · %s"%["已折" if s.left else "展开","已折" if s.right else "展开","整平" if s.flat else "待整平"]
		"C4": return "订单长边朝%s · 配横撑\n当前%s · %s"%["左/右" if variant_==0 else "前/后","左/右" if s.angle==0 else "前/后","定位通过" if s.fitted else "待试配"]
		"C5": return "目标左右各 %d 块\n左 %d · 右 %d · %s"%[target_count(variant_),s.left,s.right,"平衡" if s.left==s.right else "偏载"]
		"C6": return "测配：先读模拟样件刻格\n读数 %s 格 · 量规 %d 格"%[str(2+variant_*2) if s.measured else "?",s.gauge]
		"C7": return "两色十字重合，才可打样\n横 %s · 竖 %s · %s"%[[-1,0,1][s.x],[-1,0,1][s.y],"已打样" if s.proof else "待打样"]
		"C8": return "模拟批号 %s · 找出错签\n%s"%["展示-A" if variant_==0 else "展示-B","已修正标签" if s.fixed else "观察三个外包装码"]
		"C9": return "展示订单 %s\n当前灯 %s"%["101" if variant_==0 else "011","".join(s.bits.map(func(b):return "1" if b else "0"))]
	return ""

func _place(list_: Array[MeshInstance3D],i: int,mesh: Mesh,p: Vector3,scale_: float=1.0,yaw:=0.0) -> void:
	var m := list_[i]
	m.mesh = mesh
	m.position = p
	m.scale = Vector3.ONE*scale_
	m.rotation = Vector3(0,yaw,0)
	m.show()
func _render(s: Dictionary,variant_: int,list_: Array[MeshInstance3D],labs: Array[Label3D],npc_: bool) -> void:
	for m in list_: m.hide()
	for l in labs: l.text = ""
	var center := Vector3(-13.50,F+.90,-26.94) if not npc_ else Vector3(-11.20,F+.90,-26.94)
	var k := 1.0 if not npc_ else .48
	var pale := Color("d8e6dd")
	var blue := Color("4888bc")
	var amber := Color("d69a49")
	var a: Color = unit.info.tint
	match code:
		"C1":
			_place(list_,0,_mesh_box(Vector3(1.15,.055,.48),Color("7a9caa")),center,k)
			for i in s.n: _place(list_,i+1,Hall.piece(unit.info.make),center+Vector3((i-1)*.30*k,.06*k,0),1.15*k)
			if s.pad: _place(list_,4,_mesh_box(Vector3(.20,.095,.36),blue),center+Vector3(.64*k,.06*k,0),k)
		"C2":
			for i in 3:
				_place(list_,i,_mesh_box(Vector3(.34,.05,.36),Color("b8996a")),center+Vector3((i-1)*.37*k,0,0),k)
				if i<s.slots.size():
					_place(list_,i+3,Cell.mesh(unit.info.make,1,s.slots[i],true),center+Vector3((i-1)*.37*k,.05*k,0),.85*k)
					_place(list_,i+6,_mesh_box(Vector3(.27,.025,.12),blue if s.slots[i]==0 else amber),center+Vector3((i-1)*.37*k,.04*k,-.19*k),k)
		"C3":
			_place(list_,0,_mesh_box(Vector3(.46,.075,.47),a),center,k)
			_place(list_,1,_mesh_box(Vector3(.34,.08,.16),a.lightened(.20)),center+Vector3((-.12 if s.left else -.40)*k,(.07 if s.left else 0.0)*k,0),k,PI/2 if s.left else 0.0)
			_place(list_,2,_mesh_box(Vector3(.34,.08,.16),a.lightened(.20)),center+Vector3((.12 if s.right else .40)*k,(.07 if s.right else 0.0)*k,0),k,PI/2 if s.right else 0.0)
			if s.flat: _place(list_,3,_mesh_box(Vector3(.46,.06,.42),a.darkened(.17)),center+Vector3(0,.16*k,0),k)
		"C4":
			_place(list_,0,Cell.mesh(unit.info.make,0,variant_,true),center,k)
			_place(list_,1,_mesh_box(Vector3(.70,.075,.35),Color("bea075")),center+Vector3(0,.25*k,0),k,PI/2 if s.angle else 0.0)
			if s.brace: _place(list_,2,_mesh_box(Vector3(.44,.07,.07),Color("654b30")),center+Vector3(0,.14*k,0),k)
			if s.fitted: _place(list_,3,_mesh_box(Vector3(.16,.03,.16),Color("73b68a")),center+Vector3(0,.38*k,0),k)
		"C5":
			_place(list_,0,_mesh_box(Vector3(1.14,.09,.47),Color("a6865c")),center,k)
			for side in 2:
				var count: int = s.left if side==0 else s.right
				for j in count: _place(list_,1+side*3+j,Hall.piece(unit.info.make),center+Vector3((-.29 if side==0 else .29)*k,(.06+j*.16)*k,0),1.12*k)
			_place(list_,7,_mesh_box(Vector3(.64,.055,.035),Color("79bd88") if s.left==s.right else amber),center+Vector3(0,.45*k,-.10*k),k,0.0)
			list_[7].rotation.z = float(s.left-s.right)*.13
		"C6":
			_place(list_,0,Cell.mesh(unit.info.make,0,variant_,true),center+Vector3(-.30*k,.02,0),.78*k)
			_place(list_,1,_mesh_box(Vector3(1.04,.065,.10),Color("b5c2c4")),center+Vector3(0,.09*k,-.18*k),k)
			for i in 6: _place(list_,i+2,_mesh_box(Vector3(.018,.029,.11),DARK),center+Vector3((i-2.5)*.17*k,.14*k,-.18*k),k)
			_place(list_,8,_mesh_box(Vector3(.035,.17,.18),amber),center+Vector3((s.gauge-2.5)*.17*k,.20*k,-.18*k),k)
		"C7":
			_place(list_,0,_mesh_box(Vector3(.86,.04,.43),pale),center,k)
			_place(list_,1,_mesh_box(Vector3(.64,.025,.022),blue),center+Vector3(0,.04*k,0),k)
			_place(list_,2,_mesh_box(Vector3(.023,.025,.38),blue),center+Vector3(0,.04*k,0),k)
			var off := Vector3((s.x-1)*.12*k,.07*k,(s.y-1)*.08*k)
			_place(list_,3,_mesh_box(Vector3(.64,.025,.018),Color("b63c53")),center+off,k)
			_place(list_,4,_mesh_box(Vector3(.018,.025,.38),Color("b63c53")),center+off,k)
			if s.proof: _place(list_,5,_mesh_box(Vector3(.24,.025,.28),Color("90bb9a")),center+Vector3(.57*k,.03*k,0),k)
		"C8":
			for i in 3:
				var bad: bool = not s.fixed and i==s.bad
				_place(list_,i,_mesh_box(Vector3(.41,.12,.29),Color("d8d5c7")),center+Vector3((i-1)*.47*k,0,0),k)
				_place(list_,i+3,_mesh_box(Vector3(.20,.025,.16),amber if bad else blue),center+Vector3((i-1)*.47*k,.08*k,0),k)
				labs[i].text = ("B" if variant_==0 else "A") if bad else ("A" if variant_==0 else "B")
		"C9":
			_place(list_,0,_mesh_box(Vector3(1.13,.07,.43),Color("35644f")),center,k)
			for i in 3:
				_place(list_,i+1,_mesh_box(Vector3(.19,.13,.20),Color("7fde8c") if s.bits[i] else Color("334c41")),center+Vector3((i-1)*.34*k,.08*k,0),k)
				labs[i].text = "亮" if s.bits[i] else "暗"
func _refresh() -> void:
	if not active: return
	_render(state,v,meshes,markers,false)
	note.text = _status(state,v)+("\n"+feedback if feedback else "")

func npc_begin(variant_: int) -> void:
	nv = variant_
	npc_state = virgin(nv)
	npc_active = true
	npc_progress = 0
	npc_note.text = VERBS[code]
	_render(npc_state,nv,npc_meshes,npc_markers,true)
func steps(variant_: int) -> Array:
	match code:
		"C1": return [0,0,2] if variant_==0 else [0,0,0,2]
		"C2": return target_slots(variant_)
		"C3": return [0,1,2]
		"C4": return [0,1,2]
		"C5": return [0,1,0,1] if variant_==0 else [0,1,0,1,0,1]
		"C6": return [0,2,2] if variant_==0 else [0,2,2,2,2]
		"C7": return [0,1,1,2] if variant_==0 else [0,0,1,2]
		"C8": return [posmod(variant_+1,3)]
		"C9": return [0,2] if variant_==0 else [1,2]
	return []
func npc_step() -> bool:
	var seq := steps(nv)
	if npc_progress<seq.size():
		_verb(npc_state,nv,seq[npc_progress])
		npc_progress += 1
		_render(npc_state,nv,npc_meshes,npc_markers,true)
		npc_note.text = VERBS[code]+" %d/%d"%[npc_progress,seq.size()]
	return npc_progress>=seq.size() and require(npc_state,nv)
func npc_clear() -> void:
	npc_active = false
	npc_progress = 0
	for m in npc_meshes: if is_instance_valid(m): m.hide()
	for l in npc_markers: if is_instance_valid(l): l.text = ""
	if is_instance_valid(npc_note): npc_note.text = "工友专线"
