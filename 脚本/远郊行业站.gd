extends "res://脚本/单位.gd"
## 新增八处可自由进出的实体岗位。山地平台取实际三角面高程，坡道接回地面，不挖真实矿井。
const Data := preload("res://脚本/远郊行业表.gd")
const Art := preload("res://脚本/远郊行业陈设.gd")
const Work := preload("res://脚本/远郊行业活计.gd")
const Carry := preload("res://脚本/搬货.gd")
const Mine := preload("res://脚本/矿区陈设.gd")
const Equipment := preload("res://脚本/矿区设备.gd")
const Scenery := preload("res://脚本/矿区场景.gd")
const Detail := preload("res://脚本/矿区近景.gd")
const Samples := preload("res://脚本/矿用样件.gd")
const MiningCrew := preload("res://脚本/矿区班组.gd")
const NO_TRIAL := "师傅已经下班，白天再来"
const PITCH := "安全工作面可参观，也能在岗领实物、到现场处理、最后验收按件结钱。"
const ASK := ["想来帮忙？以前干过吗？","好，注意现场牌子。","可以跟着任务说明练习。","先在工具台领一件实物，走到相应工作面操作，再去交接架验收；底薪45，另算计件。试一件？"]
var code := ""
var job := ""
var tint := Color.WHITE
var site_index := 0
var board: Label3D
var source_label: Label3D
var delivery_label: Label3D
var source: StaticBody3D
var delivery: StaticBody3D
var locker: StaticBody3D
var source_items: Array[MeshInstance3D] = []
var result_items: Array[Mesh] = []
var targets: Array[Node3D] = []
var points: Array[StaticBody3D] = []
var active_parts: Array[Node3D] = []
var repaired_parts: Array[Node3D] = []
var state_labels: Array[Label3D] = []
var lights: Array[OmniLight3D] = []
var completed: Array[bool] = []
var carry := Carry.new()
var mine_crew
var provisional_index := -1
var chief_lamp: OmniLight3D
var ramp_end := Vector3.ZERO
var terrain_samples: Array[float] = []
var _slow := 0.0
var _terrain_meshes := []
var _working := -1
var visitor := Errands.Walker.new()
var _visitor_depart := false
var mine_checks: Array[StaticBody3D] = []
var _check_status: Array[Label3D] = []
var _mine_lamps: Array[Light3D] = []
var _water_jet: CPUParticles3D
var _spring_trickle: CPUParticles3D
var sample_spots: Array[Array] = []
var _sample_models: Array[Array] = []
var _sample_labels: Array[Array] = []
var _borrowed_sample := Vector2i(-1,-1)

class Shift extends "res://脚本/岗位.gd":
	func locker() -> void:
		if trying: return say("先完成试工或离开工作区")
		super()
	func _refuse() -> String:
		for u in world.city.units:
			if u!=unit and u.post.trying: return "先完成手里的试工"
		return super()

static func settle() -> Array[Node3D]:
	var list: Array[Node3D] = []
	for i in Data.SITES.size():
		var u = load("res://脚本/远郊行业站.gd").new()
		u.setup(i)
		list.append(u)
	return list

func setup(i: int) -> void:
	site_index = i
	var spec: Array = Data.SITES[i]
	code = spec[0]
	if code.begins_with("B"): mine_crew = MiningCrew.new()
	name = spec[1]
	job = spec[2]
	boss = spec[3]
	trade = spec[7]
	tint = Data.TINTS[i]
	transform = Transform3D(Basis(Vector3.UP,float(spec[5])),Vector3(spec[4].x,0.08,spec[4].y))
	shift = Vector2(7,19)
	gate = Vector3(0,0,8.25)
	doorway = 2.0
	post.free()
	post = Shift.new()
	set_meta("远郊行业原点",true)
	set_meta("行业编号",code)

func link(t: Travel,owner_hud) -> void:
	link_post(job,t,owner_hud)
	carry.setup(player)
	if code.begins_with("B"): mine_crew.link(player)

# 实际地形三角面取样。轻量夹具没有烘焙山地时用地面高度。
func _sample(at: Vector3) -> float:
	var city := get_parent() as Node3D
	var p := city.to_global(transform*Vector3(at.x,0,at.z))
	var height := 0.08
	for row in _terrain_meshes:
		var m: MeshInstance3D = row[0]
		var q := m.to_local(Vector3(p.x,p.y,p.z))
		var box: AABB = m.mesh.get_aabb()
		if q.x<box.position.x-0.001 or q.x>box.end.x+0.001 or q.z<box.position.z-0.001 or q.z>box.end.z+0.001: continue
		var tri: TriangleMesh = row[1]
		if not tri:
			tri = m.mesh.generate_triangle_mesh()
			row[1] = tri
		if not tri: continue
		var hit := tri.intersect_ray(Vector3(q.x,4000,q.z),Vector3.DOWN)
		if not hit.is_empty(): height = maxf(height,m.to_global(hit.position).y-city.global_position.y)
	return height

func _foundation() -> void:
	var city := get_parent() as Node3D
	for base in [city.get_node_or_null("大地"),city.get_parent().get_node_or_null("旷野/大地")]:
		if base:
			for m in base.get_children():
				if m is MeshInstance3D and m.mesh: _terrain_meshes.append([m,null])
	var hi := 0.08
	var lo := 4000.0
	for x: float in [-7.4,0,7.4]:
		for z: float in [-8.0,0,8.0]:
			var h := _sample(Vector3(x,0,z))
			terrain_samples.append(h)
			hi = maxf(hi,h)
			lo = minf(lo,h)
	var down := _sample(Vector3(0,0,19.0))
	terrain_samples.append(down)
	position.y = hi+0.075
	ramp_end = Vector3(0,down+0.09-position.y,19.0)
	var s := Shaper.quick()
	var side := -1 if code=="B4" else 1
	Art.pad(s,lo-position.y-0.08,tint,side if mine_crew else 0)
	if mine_crew:
		mine_crew.yard_height = preload("res://脚本/矿产品场.gd").extend_yard(self,s,side)
		mine_crew.lines.foundation(self,s,mine_crew.yard_height)
	# 由平台向外延伸的可走坡道，不悬浮、不锁人；同源采样。
	var a := Vector3(0,0.005,8.0)
	var b := ramp_end
	var d := (b-a).normalized()
	s.push(Transform3D(Basis(Vector3.RIGHT,d.cross(Vector3.RIGHT).normalized(),d),(a+b)*0.5))
	var half := a.distance_to(b)/2
	s.solid_box(-1.65,-0.17,-half-0.06,1.65,0.0,half+0.05,Shaper.SLAB,Color("a29e93"))
	for x: float in [-1.58,1.58]: s.box(x-0.04,0.004,-half,x+0.04,0.012,half,Shaper.PAINT,Color("dacfad"))
	s.pop()
	_done(s,"随地形工作平台与步行坡道")
	_terrain_meshes.clear()
	# 只避让新单位范围内的程序生成草树，不清现有建筑/道路。
	var lot := transform.translated_local(Vector3(0,0,3.5))
	var half_lot := Vector2(7.6,12.6)
	var area := PackedVector2Array()
	for p: Vector3 in [Vector3(-half_lot.x,0,-half_lot.y),Vector3(half_lot.x,0,-half_lot.y),Vector3(half_lot.x,0,half_lot.y),Vector3(-half_lot.x,0,half_lot.y)]:
		var g := lot*p
		area.append(Vector2(g.x,g.z))
	city.clear_props(area)
	city.cleared.append([lot,half_lot,[],lot.affine_inverse()])

func build() -> void:
	_foundation()
	add_child(carry)
	var s := Shaper.quick()
	Art.hut(s,tint,code.begins_with("N"))
	Art.scenic(s,code,tint)
	if Mine.CHECKS.has(code):
		Mine.site(s,code,tint)
		Scenery.remote(s,code,tint)
		Detail.remote(s,code,tint)
		Scenery.remote_surface(self,code)
		Equipment.station(self,s,code)
		_build_mine_checks(s)
	_done(s,"独立工区与值班房")
	_word(String(name),Vector3(-4.7,2.205,5.72),0.185,DARK)
	_word("安全工作面 · 非生产控制" if code.begins_with("B") else "公共作业 · 保持通行",Vector3(-4.7,2.535,5.83),0.12,WHITE)
	_word("更衣柜",Vector3(-3.28,1.4,3.92),0.102,WHITE)
	_word("7:00 — 19:00  ·  当面结算",Vector3(-4.85,1.92,3.29),0.085,DARK)
	_chief(_person(code in ["B7","N3","N5"],"社区网格员" if code=="N5" else "工程师",44,8302+site_index),Vector3(-4.95,0.0,4.05),PI)
	_red_paper(Transform3D(Basis.from_scale(Vector3.ONE*0.58),Vector3(-6.16,1.61,3.29)),"招 "+job,"试工 · 工服 · 计件\n随时离开不锁人")
	locker = Spot.make(self,Vector3(-3.28,0.02,3.94),Vector3(0.70,1.8,0.15),"",post.locker)
	locker.words = post.locker_words
	board = _word("找领班试工",Vector3(-4.7,1.86,5.63),0.095,WHITE)
	board.outline_size = 5
	chief_lamp = _lamp(Vector3(-4.8,2.3,4.3),4.4,0.8)
	chief_lamp.hide()
	# 工具架与验收架分居中轴两侧，完成任务必须动身在现场走动。
	s = Shaper.quick()
	s.at(-4.7,0,1.45)
	Art.table(s,tint,0.82)
	s.pop()
	s.at(4.6,0,1.45)
	Art.table(s,tint,0.86)
	s.box(-0.75,0.83,-0.45,0.75,1.16,-0.30,Shaper.VENEER,Art.WOOD)
	s.pop()
	_done(s,"取件与交接工作台")
	_word("工具与样件",Vector3(-4.7,1.52,1.93),0.12,WHITE)
	_word("验收交接架",Vector3(4.6,1.52,1.93),0.12,WHITE)
	source_label = _word("待领",Vector3(-4.7,1.23,1.94),0.085,WHITE)
	delivery_label = _word("未交接",Vector3(4.6,1.24,1.94),0.085,WHITE)
	source_label.outline_size = 5
	delivery_label.outline_size = 5
	source = Spot.make(self,Vector3(-4.7,0.80,1.45),Vector3(1.5,0.63,1.05),"",_source)
	source.words = func() -> String: return "领"+str(post.piece.spec[1]) if post.piece and post.piece.stage==0 else "归还工具" if post.piece and carry.held else "先找领班领工单"
	delivery = Spot.make(self,Vector3(4.6,0.8,1.45),Vector3(1.6,0.62,1.05),"",_deliver)
	delivery.words = func() -> String: return "验收 "+str(post.piece.spec[4]) if post.piece and post.piece.stage==2 else "交接架 · 完成现场任务后来"
	var specs: Array = Data.TASKS[code]
	for i in specs.size():
		var x: float = [-3.8,3.8][i] if specs.size()==2 else [-4.4,0.0,4.4][i]
		# B5 首个实物位于展巷内，展巷前后仍可步行。
		var n := Node3D.new()
		add_child(n)
		var z := -4.7
		if code=="B4" and i==1 or code=="B7" and i==0: z = -4.15
		if code=="B6" and i==0: z = -5.28
		n.position = Vector3(x,0,z)
		targets.append(n)
		var height := 2.45 if code=="N4" and i==0 else 1.68
		if code=="N4" and i==1 or code=="N5" and i==0 or code=="N3" and i==0 or code=="B6" and i==1: height = 0.72
		var target_spot := Spot.make(n,Vector3(0,0.015,0.015),Vector3(1.84,height,1.26),"",_use.bind(i))
		target_spot.words = _prompt.bind(i)
		points.append(target_spot)
		var title_at := Vector3(0,0.700,0.58) if code=="B5" else Vector3(0,height+0.16,0.58)
		var status_at := Vector3(0,0.579,0.58) if code=="B5" else Vector3(0,height+0.03,0.66)
		_word(str(specs[i][3]),title_at,0.095 if code=="B5" else 0.12,WHITE,0,n).outline_size = 6
		state_labels.append(_word("待作业",status_at,0.082 if code=="B5" else 0.09,Color("f2ca82"),0,n))
		state_labels[-1].outline_size = 5
		for ok: bool in [false,true]:
			s = Shaper.quick(1300+site_index*4+i)
			Art.target(s,code,i,ok,tint)
			if ok: s.solids.clear() # 同一设备只留一套稳定碰撞体
			var m := s.build("已处理" if ok else "待处理")
			n.add_child(m)
			if code=="N5" and i==1:
				_word("大昙寺  ←  老街入口" if ok else "老街入口  ·  待校核",Vector3(0,1.35,0.08),0.075,DARK,0,m)
			if code=="N4" and i==2:
				_word("月城公园  ←" if ok else "导向待校核",Vector3(0,1.35,0.08),0.085,DARK,0,m)
			if code=="B4" and i==1:
				_word("待交接" if not ok else "停放已核验",Vector3(0,0.92,0.61),0.075,WHITE,0,m)
			if ok: repaired_parts.append(m)
			else: active_parts.append(m)
		var ll: OmniLight3D = null
		if code=="N4" and i==0:
			ll = OmniLight3D.new()
			ll.position = Vector3(0,2.19,0)
			ll.omni_range = 8.5
			ll.light_color = Color("fff0c6")
			ll.light_energy = 1.8
			n.add_child(ll)
		lights.append(ll)
		completed.append(false)
		set_state(i,false)
		s = Shaper.quick()
		Art.sample(s,specs[i][1],tint)
		var item := MeshInstance3D.new()
		item.mesh = s.mesh()
		item.position = Vector3(-4.7,0.87,1.45)
		add_child(item)
		item.hide()
		source_items.append(item)
		s = Shaper.quick()
		Art.sample(s,specs[i][4],tint)
		result_items.append(s.mesh())
	if Samples.RECORDS.has(code): _build_sample_benches()
	if code=="N5":
		visitor.actor = _person(true,"会计",32,8450)
		visitor.at = Vector3(1.9,0,-4.4)
		visitor.yaw = PI
		visitor.actor.position = visitor.at
		visitor.actor.pose(PI,0,0.0,false,false)
		var greet := Spot.make(visitor.actor,Vector3(0,0.25,0),Vector3(0.68,1.4,0.68),"游客 · 问去老街的路",func(): post.say("我想沿老街去大昙寺，麻烦确认导览牌方向。"))
		visitor.actor.set_meta("visitor_spot",greet)
	if code=="B5":
		for z: float in [-3.1,-5.9,-7.5]:
			var lamp := _lamp(Vector3(-3.8,2.18,z),3.6,0.86)
			lamp.light_color = Color("f0d0a1") if z>-5 else Color("ddd9c6")
		_mine_lamps.append(Scenery.flood(self,Vector3(-3.81,2.28,-3.0),Vector3(-3.81,0.6,-5.3),Color("ffd5a3"),8.1,2.9))
	if code=="B7":
		_build_water_jet()
		_spring_trickle = Scenery.spring_trickle(self)
	var area_lamp := Scenery.remote_lamp(self,code)
	if area_lamp: _mine_lamps.append(area_lamp)
	if code.begins_with("B"): mine_crew.setup(self,code,Vector3(4.45,0,5.45))
	_word("自由通行 · 入口",Vector3(0,0.16,7.74),0.1,WHITE)
	_changed()

func _build_mine_checks(s: Shaper) -> void:
	for x: float in [-6.65,6.65]:
		var lamp := _lamp(Vector3(x,3.15,-0.06),8.5,2.6)
		lamp.light_color = Color("e1ebdf") if code in ["B3","B6"] else Color("ffe2b4")
		lamp.hide()
		_mine_lamps.append(lamp)
	for i in Mine.CHECKS[code].size():
		var at := Vector3(-5.67 if i==0 else 5.67,0,-2.65 if i==0 else -3.08)
		Mine.check_marker(s,at,i)
		var words: String = Mine.CHECKS[code][i]
		_word(words,at+Vector3(0,1.172,0.071),0.105,WHITE)
		var status := _word("本单记录",at+Vector3(0,1.002,0.071),0.084,Color("f2d285"))
		_check_status.append(status)
		var spot := Spot.make(self,at+Vector3(0,0.82,0.07),Vector3(1.16,0.51,0.17),words,_read_mine_check.bind(i))
		mine_checks.append(spot)

func _read_mine_check(i: int) -> void:
	var words: String = Mine.CHECKS[code][i]
	if not post.piece: return post.say(words+" · 上岗后查当班记录")
	post.piece.read_check(i)

func _build_sample_benches() -> void:
	for i in targets.size():
		var at := Vector3(-2.01 if i==0 else 2.01,0,targets[i].position.z+1.46)
		if code=="B5" and i==0: at.z = -1.16
		var s := Shaper.quick()
		s.at(at.x,0,at.z)
		Samples.bench(s,tint)
		s.pop()
		_done(s,"配对架 · "+str(Data.TASKS[code][i][3]),28)
		_word("配对架",at+Vector3(0,0.965,-0.285),0.095,WHITE)
		var spots := []
		var models := []
		var labels := []
		for slot in Samples.RECORDS[code][i].size():
			var p := at+Vector3((slot-1)*0.58,0.824,0.048)
			s = Shaper.quick(6151+slot)
			Samples.model(s,code,i,slot)
			var model := _done(s,"候选样件",24)
			model.position = p
			models.append(model)
			var words: String = Samples.RECORDS[code][i][slot]
			labels.append(_word(words,p+Vector3(0,-0.038,0.31),0.085,WHITE))
			var spot := Spot.make(self,p,Vector3(0.48,0.34,0.48),words,_take_sample.bind(i,slot))
			spot.words = _sample_prompt.bind(i,slot)
			spots.append(spot)
		sample_spots.append(spots)
		_sample_models.append(models)
		_sample_labels.append(labels)

func _sample_prompt(i: int,slot: int) -> String:
	var words: String = Samples.RECORDS[code][i][slot]
	if _borrowed_sample==Vector2i(i,slot): return words+" · 已取出"
	return "取 "+words if post.piece and post.piece.index==i and post.piece.checked and not post.piece.sample_taken else words

func _take_sample(i: int,slot: int) -> void:
	if post.piece: post.piece.take_sample(i,slot)
	else: post.say(_sample_prompt(i,slot))

func borrow_sample(i: int,slot: int) -> void:
	_borrowed_sample = Vector2i(i,slot)
	var model: MeshInstance3D = _sample_models[i][slot]
	model.hide()
	carry._node.mesh = model.mesh
	carry.held.title = Samples.RECORDS[code][i][slot]
	_sample_labels[i][slot].modulate = Color("ade3ac")

func _return_sample() -> void:
	if _borrowed_sample.x<0: return
	_sample_models[_borrowed_sample.x][_borrowed_sample.y].show()
	_sample_labels[_borrowed_sample.x][_borrowed_sample.y].modulate = WHITE
	_borrowed_sample = Vector2i(-1,-1)

func _build_water_jet() -> void:
	_water_jet = CPUParticles3D.new()
	_water_jet.position = targets[0].position+Vector3(0,1.18,0)
	_water_jet.emitting = false
	_water_jet.amount = 26
	_water_jet.lifetime = 0.24
	_water_jet.direction = Vector3.DOWN
	_water_jet.spread = 6.0
	_water_jet.initial_velocity_min = 0.35
	_water_jet.initial_velocity_max = 0.55
	var drop := SphereMesh.new()
	drop.radius = 0.013
	drop.height = 0.052
	drop.radial_segments = 6
	drop.rings = 3
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("97d3df")
	material.roughness = 0.16
	drop.material = material
	_water_jet.mesh = drop
	add_child(_water_jet)

func geared(_on: bool) -> void: pass
func trial(): return order(0) if boss_in() else null
func next_piece():
	if not boss_in(): return null
	return order((post.row().done+post.today())%Data.TASKS[code].size())
func order(i: int):
	var w := Work.new()
	w.setup(code,i)
	return w

func _changed() -> void:
	if not player: return
	super()
	if board and not post.piece: board.text = "找"+boss+"试工" if post.hiring() else "换衣上岗 · 当面结钱"

func _show_item(i := -1) -> void:
	for j in source_items.size(): source_items[j].visible = j==i

func set_state(i: int,ok: bool) -> void:
	completed[i] = ok
	active_parts[i].visible = not ok
	repaired_parts[i].visible = ok
	state_labels[i].text = "已验收" if ok else "待作业"
	state_labels[i].modulate = Color("a3e1a0") if ok else Color("f2ca82")
	if lights[i]: lights[i].visible = ok

func begin_site(i: int) -> void:
	clear_order()
	set_state(i,false)
	if code=="N5" and i==1 and visitor.actor:
		_visitor_depart = false
		visitor.at = Vector3(1.9,0,-4.4)
		visitor.actor.position = visitor.at
		visitor.actor.show()
		visitor.actor.get_meta("visitor_spot").collision_layer = 2
	_show_item(i)
	source_label.text = str(post.piece.spec[1])
	delivery_label.text = "未交接"
	update_instruction()

func _source() -> void:
	if not post.piece: return post.say("先找领班试工")
	if post.piece.stage==0: post.piece.take()
	elif carry.held: drop_item()
	else: post.say(post.piece.step())

func take_item(i: int) -> bool:
	var why := carry.take({title=post.piece.spec[1],down_words="放下样件 · 本单尚未完成",down=drop_item})
	if why: post.say(why); return false
	carry._node.mesh = source_items[i].mesh
	_show_item()
	return true

func drop_item() -> void:
	if carry.held: carry.clear()
	_return_sample()
	if provisional_index>=0:
		set_state(provisional_index,false)
		provisional_index = -1
	if post.piece:
		var i: int = post.piece.index
		reset_feedback(i)
		post.piece.stage = 0
		post.piece.checked = false
		post.piece.sample_taken = false
		post.piece.progress = 0.0
		_show_item(i)
		update_instruction()
	_held = null

func _use(i: int) -> void:
	if post.piece: post.piece.use(i)
	else: post.say("现场工作件 · "+str(state_labels[i].text))

func _deliver() -> void:
	if post.piece: post.piece.deliver()
	else: post.say("还没有需要交接的活")

func _prompt(i: int) -> String:
	if not post.piece: return str(Data.TASKS[code][i][3])+" · "+str(state_labels[i].text)
	if post.piece.index!=i: return "不是这单的对象"
	return "按住 E "+str(post.piece.spec[2]) if post.piece.can_operate() else post.piece.step()

func update_instruction() -> void:
	if not post.piece: return
	board.text = post.piece.step()
	source_label.text = "待领 "+str(post.piece.spec[1]) if post.piece.stage==0 else "工具已领"
	delivery_label.text = "待验收 "+str(post.piece.spec[4]) if post.piece.stage==2 else "未交接"
	for i in _check_status.size():
		var is_current: bool = i==post.piece.index
		_check_status[i].text = post.piece.check_reading if is_current else "本单记录"
		_check_status[i].modulate = Color("a3e1a0") if is_current and post.piece.checked else Color("f2d285")

func feedback(i: int,t: float) -> void:
	_working = i
	if _water_jet and i==0: _water_jet.emitting = true
	board.text = "%s %d%%"%[post.piece.spec[2],int(t*100)]
	state_labels[i].text = "处理中 %d%%"%int(t*100)
	if t>0.70:
		active_parts[i].visible = false
		repaired_parts[i].visible = true
		if lights[i]: lights[i].visible = int(t*26)%3!=0

func reset_feedback(i: int) -> void:
	if not completed[i] and provisional_index!=i: set_state(i,false)
	if _water_jet: _water_jet.emitting = false
	_working = -1

func provisional(i: int) -> void:
	if _water_jet: _water_jet.emitting = false
	_working = -1
	provisional_index = i
	active_parts[i].visible = false
	repaired_parts[i].visible = true
	state_labels[i].text = "待验收"
	if lights[i]: lights[i].visible = true
	if carry.held:
		carry._node.mesh = result_items[i]
		carry.held.title = post.piece.spec[4]
	_held = null

func ready_for_delivery(i: int) -> bool:
	return provisional_index==i and not completed[i] and repaired_parts[i].visible and not active_parts[i].visible and (not lights[i] or lights[i].visible)

func accept(i: int) -> void:
	provisional_index = -1
	set_state(i,true)
	if carry.held: carry.clear()
	_return_sample()
	_idle_mine_records()
	delivery_label.text = "已验收 · 工钱入账"
	if code.begins_with("B"): mine_crew.record_player(i)
	if code=="N5" and i==1 and visitor.actor:
		_visitor_depart = true
		post.say("游客收到导览卡，沿入口走向老街。")

func clear_order() -> void:
	if carry.held: carry.clear()
	_return_sample()
	if provisional_index>=0: set_state(provisional_index,false)
	provisional_index = -1
	if _working>=0: reset_feedback(_working)
	_working = -1
	_idle_mine_records()
	_show_item()
	_held = null
	if board: board.text = "等下一单 · 领钱找领班"

func _idle_mine_records() -> void:
	for label in _check_status:
		label.text = "本单记录"
		label.modulate = Color("f2d285")

func _physics_process(dt: float) -> void:
	if not world or not board: return
	_slow -= dt
	if _slow<=0:
		_slow=0.4
		_awake=world.in_city and global_position.distance_to(player.global_position)<180.0
		visible = _awake
		var dark := world.day_night.hour<7.3 or world.day_night.hour>17.8
		for lamp in _mine_lamps: lamp.visible = _awake and dark
		if _spring_trickle: _spring_trickle.emitting = _awake and _spring_trickle.global_position.distance_to(player.global_position)<55.0
		if not _awake and post.duty and not post.piece: post.leave()
		if _awake: post.remind()
	if _working>=0 and (not _awake or player.global_position.distance_to(targets[_working].global_position)>4.0):
		reset_feedback(_working)
		if post.piece: post.piece.progress = 0.0
		_held = null
	if code.begins_with("B"): mine_crew.tick(dt,_awake)
	if _awake:
		_tick_chief(dt)
		chief_lamp.visible = world.day_night.hour<7.3 or world.day_night.hour>17.8
		if code=="N5" and visitor.actor and _visitor_depart and visitor.actor.visible:
			if _go(visitor,Vector3(1.9,0,7.1),1.1,dt):
				visitor.actor.hide()
				visitor.actor.get_meta("visitor_spot").collision_layer=0
			else: _pose(visitor)
	else: chief_lamp.hide()
