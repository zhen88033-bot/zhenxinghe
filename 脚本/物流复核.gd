extends RefCounted
## 遗漏件从传送带末端进异常台；码址由实体扫码复核，不靠猜色。NPC 与玩家争用同一件。
const Carry := preload("res://脚本/搬货.gd")
const Actor := preload("res://脚本/旅人.gd")
const HOME := Vector3(20.9,.14,-38.8)
const TABLE := Vector3(20.9,.14,-40.0)
const SCAN := Vector3(19.12,.14,-40.0)
const LIMIT := 3
var unit
var rack: Array[Dictionary] = []
var worker: Node3D
var display: Label3D
var state := "等候"
var at := HOME
var npc_slot := -1
var todo := []
var timer := 4.0
var stride := 0.0
var carried: MeshInstance3D
var count_player := 0
var count_npc := 0
var slow := 0.0
var heading := 0.0

func setup(depot) -> void:
	unit = depot
	var s := Shaper.new(812)
	var steel := Color("3c6973")
	s.solid_box(18.65,.14,-40.47,22.65,1.04,-39.57,Shaper.INDUSTRIAL_PAINT,steel)
	s.box(18.62,1.04,-40.50,22.68,1.12,-39.54,Shaper.INDUSTRIAL_STEEL,Color("d3d6cf"))
	# 扫码器和实体读数屏
	s.box(18.92,1.12,-40.22,19.33,1.24,-39.77,Shaper.GLOSS,Color("354850"))
	s.box(18.90,1.4,-40.44,19.35,1.78,-40.35,Shaper.INDUSTRIAL_PAINT,Color("234047"))
	s.box(18.93,1.43,-40.34,19.32,1.75,-40.33,Shaper.GLOW,Color("6ec79b"))
	for i in LIMIT:
		var x := 20.15+i*.83
		s.box(x-.36,1.12,-40.42,x+.36,1.15,-39.60,Shaper.INDUSTRIAL_PAINT,Color("c49044"))
		for side in [-1,1]: s.box(x+side*.35-.025,1.15,-40.36,x+side*.35+.025,1.27,-39.65,Shaper.INDUSTRIAL_PAINT,steel)
	unit.add_child(s.build("异常件复核台"))
	Carry.text(unit,"异常件复核  ·  等待扫码",Vector3(20.7,2.02,-40.45),.25,Color("335255"))
	display = Carry.text(unit,"尚无记录",Vector3(19.14,1.88,-40.29),.14,Color("335255"))
	for i in LIMIT:
		var p := Vector3(20.15+i*.83,1.16,-40.0)
		var m := Carry.carton("异常",Color("9d522a"))
		unit.add_child(m)
		m.position = p
		m.hide()
		var h: StaticBody3D = Carry.handle(unit,p,Vector3(.69,.45,.7),words.bind(i),pick.bind(i))
		rack.append({"state":"空","to":-1,"node":m,"spot":h})
	Carry.handle(unit,SCAN+Vector3.UP*.98,Vector3(.62,.55,.65),scan_words,scan)
	worker = Actor.new()
	worker.gear = false
	worker.grown("物流员",true,36,81,false)
	unit.add_child(worker)
	worker.position = HOME
	carried = Carry.carton("异常",Color("9d522a"))
	worker.add_child(carried)
	carried.position = Vector3(0,.94,-.44)
	carried.hide()
	Carry.handle(worker,Vector3.ZERO,Vector3(.65,1.75,.65),func() -> String: return "复核员 · "+state,func() -> void: unit.system.say("复核员：遗落面单的先扫码，再按读数送实际笼车。手里有件就不用着急，先找清地址。",5))
	# 起始班组已有两件遗落待复核；后续只由皮带尾部遗漏件补位。
	add(1)
	add(3)

func add(to: int) -> bool:
	for i in LIMIT:
		var q := rack[i]
		if q.state!="空": continue
		q.state = "待核"
		q.to = to
		q.node.show()
		return true
	return false
func words(i: int) -> String:
	return "拿异常件 %d号"%(i+1) if rack[i].state=="待核" else ""
func player_slot() -> int:
	if not unit.system: return -1
	var h: Dictionary = unit.system.carry.held
	return int(h.get("review_slot",-1)) if h.get("kind","")=="分拣" else -1
func pick(i: int) -> void:
	var q := rack[i]
	if q.state!="待核" or not unit.system: return
	var why: String = unit.system.may_work()
	if not why:
		why = unit.system.carry.take({"kind":"分拣","title":"异常待核件","tag":"待核","tint":Color("b75524"),"to":q.to,"review_slot":i,"verified":false,"down_words":"归还异常件到复核台","down":return_player})
	if why:
		unit.system.say(why,3)
		return
	q.state = "玩家"
	q.node.hide()
func scan_words() -> String:
	var i := player_slot()
	return "扫码核对异常面单" if i>=0 and not unit.system.carry.held.verified else ""
func scan() -> void:
	var i := player_slot()
	if i<0 or rack[i].state!="玩家" or unit.system.carry.held.verified: return
	var h: Dictionary = unit.system.carry.held
	h.verified = true
	h.tag = unit.BINS[h.to]
	h.title = "已核："+h.tag
	for l in unit.system.carry._node.get_children():
		if l is Label3D:
			l.text = h.tag
			l.modulate = unit.TINTS[h.to]
	display.text = "请送："+h.tag
	unit.system.say("扫码结果：寄往%s；请亲手归入对应笼车。"%h.tag,4)
func return_player() -> void:
	if unit.to_local(unit.player.global_position).distance_to(TABLE)>4:
		unit.system.say("把待核包裹送回复核台。",3)
		return
	cancel_player()
func cancel_player() -> void:
	var i := player_slot()
	if i<0: return
	if i<LIMIT and rack[i].state=="玩家":
		rack[i].state = "待核"
		rack[i].node.show()
	unit.system.carry.clear()
func finish_player(i: int) -> bool:
	var h: Dictionary = unit.system.carry.held
	var n := player_slot()
	if n<0: return true
	if n>=LIMIT or rack[n].state!="玩家" or not h.verified:
		unit.system.say("异常件必须先到复核台扫码。",3)
		return false
	if h.to!=i: return false
	rack[n].state = "空"
	rack[n].to = -1
	count_player += 1
	return true
func _walk(dt: float) -> bool:
	if todo.is_empty(): return true
	var goal: Vector3 = todo[0]
	var d := goal-at
	if d.length()<.05:
		todo.pop_front()
		return todo.is_empty()
	var next := at.move_toward(goal,dt*1.6)
	var rel: Vector3 = unit.to_local(unit.player.global_position)-next
	if absf(rel.y)<1.6 and Vector2(rel.x,rel.z).length()<.78 and (rel+next-at).dot(d)>0: return false
	at = next
	heading = atan2(-d.x,-d.z)
	stride += dt*8
	return false
func tick(dt: float, near: bool) -> void:
	if not is_instance_valid(worker): return
	worker.visible = near
	for i in rack.size():
		if rack[i].state=="玩家" and player_slot()!=i:
			rack[i].state = "待核"
			rack[i].node.show()
	if not near: return
	match state:
		"等候":
			timer -= dt
			if timer<=0:
				for i in LIMIT:
					if rack[i].state=="待核":
						npc_slot = i
						rack[i].state = "工友"
						todo = [Vector3(rack[i].node.position.x,.14,-38.85)]
						state = "领件"
						break
				timer = 2.0
		"领件":
			if _walk(dt):
				rack[npc_slot].node.hide()
				carried.show()
				state = "送扫码"
				todo = [Vector3(SCAN.x,.14,-38.85)]
		"送扫码":
			if _walk(dt):
				state = "核对面单"
				timer = 1.8
		"核对面单":
			timer -= dt
			if timer<=0:
				var idx: int = rack[npc_slot].to
				for l in carried.get_children(): if l is Label3D: l.text = unit.BINS[idx]
				display.text = "工友核对："+unit.BINS[idx]
				todo = [Vector3(17,.14,-40.2),Vector3(unit.bin_at(idx).x,.14,-40.2),unit.bin_at(idx)+Vector3(0,0,-1.05)]
				state = "送笼车"
		"送笼车":
			if _walk(dt):
				unit.fill(rack[npc_slot].to)
				rack[npc_slot].state = "空"
				rack[npc_slot].to = -1
				npc_slot = -1
				count_npc += 1
				carried.hide()
				for l in carried.get_children(): if l is Label3D: l.text = "异常"
				todo = [Vector3(at.x,.14,-40.2),Vector3(17,.14,-40.2),HOME]
				state = "返回"
		"返回":
			if _walk(dt):
				state = "等候"
				timer = 3.0
	worker.position = at
	var moving: bool = state in ["领件","送扫码","送笼车","返回"] and not todo.is_empty()
	worker.pose(heading if moving else 0.0,0,stride,false,false,carried.visible,false,false,Vector3(0,0,-1) if moving else Vector3.ZERO)
	if carried.visible:
		for i in 2: worker.reach(i,Vector3((i*2-1)*.21,1.03,-.40))
	elif state=="核对面单": worker.reach(1,Vector3(.25,.98,-.45))
