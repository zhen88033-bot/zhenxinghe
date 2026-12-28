extends Node3D
## 公用事业的客户与供需业务。仅使用游戏内虚构积分、抄表样签及预约记录，不操作真实设备参数。
const Book := preload("res://脚本/行业账.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Carry := preload("res://脚本/搬货.gd")
const F := 0.06
const GREEN := Color("347968")
const AMBER := Color("c49547")
const INK := Color("273c42")
const WHITE := Color("f4f0e4")
const SITES := {
	"D1":{"name":"电热供应计划室","title":"合成负荷排班","tint":Color("49796b"),"at":Vector3(20.1,F,44.9),"uniform":"电厂工","npc":"周调度","pay":18,"points":[]},
	"D2":{"name":"风光观测工作站","title":"场区天气巡察","tint":Color("3e7e9e"),"at":Vector3(11.5,F,-69.7),"uniform":"电力工","npc":"小苏","pay":15,"points":[Vector3(12,F,-76),Vector3(40,F,-77),Vector3(46,F,-94)]},
	"D3":{"name":"供电服务受理处","title":"用户报障调度","tint":Color("386d61"),"at":Vector3(-13.6,F,-15.7),"uniform":"电力工","npc":"何工","pay":17,"points":[Vector3(-12,F,-8.8),Vector3(-39,F,-7.1),Vector3(-54,F,-7.1)]},
	"D4":{"name":"供水营业核账处","title":"三片区用量核账","tint":Color("397d9d"),"at":Vector3(34.5,F,-8.0),"uniform":"水务工","npc":"丁记录员","pay":18,"points":[Vector3(24,F,-9.8),Vector3(43,F,-10.7),Vector3(66,F,-10.4)]},
	"D5":{"name":"供热客户服务处","title":"住户舒适度回访","tint":Color("9a5141"),"at":Vector3(-111,F,-6.8),"uniform":"热力工","npc":"小赵","pay":16,"points":[Vector3(-94,F,-24.3),Vector3(-86.4,F,-24.3),Vector3(-78.8,F,-24.3)]},
	"D6":{"name":"燃气营业预约厅","title":"入户安全预约","tint":Color("9b793e"),"at":Vector3(-79,F,-12.4),"uniform":"燃气工","npc":"白师傅","pay":18,"points":[]}
}
const CLIENTS := ["居民","公共服务","商户"]
const TIMES := ["上午","中午","下午"]
var unit
var code := ""
var cfg: Dictionary
var carry := Carry.new()
var active := false
var date := -1
var req := [0,0,0]
var played := [0,0,0]
var observations := []
var sequence := []
var readings := []
var slots := [-1,-1,-1]
var chosen := -1
var digits := [0,0]
var free_team := 0
var report_site := 0
var confirmed := false
var board: Label3D
var labels: Array[Label3D] = []
var handles: Array[StaticBody3D] = []
var field: Array[StaticBody3D] = []
var field_labels: Array[Label3D] = []
var tokens: Array[Array] = []
var start_spot: StaticBody3D
var submit_spot: StaticBody3D
var actor: Node3D
var actor_hand: MeshInstance3D
var actor_spot: StaticBody3D
var actor_phase := "等待"
var actor_at := Vector3.ZERO
var actor_yaw := 0.0
var actor_walk := 0.0
var actor_timer := 5.0
var actor_chat := 0.0
var actor_targets: Array[Vector3] = []
var actor_index := 0
var actor_wait := false
var dispatching := false
var slow := 0.0

func setup(host,kind: String) -> void:
	unit = host
	code = kind
	cfg = SITES[code]
	name = code+"实体营业工作台"
	position = cfg.at
	unit._inner.add_child(self)
	carry.setup(unit.player)
	add_child(carry)
	unit.player.life.restored.connect(reset)
	_build()
	actor = unit._person(code in ["D2","D4","D6"],cfg.uniform,34,670+int(code.substr(1)))
	actor.reparent(self,false)
	actor.position = Vector3(-2.25,0,0.75)
	actor_at = actor.position
	actor_hand = Carry.carton("业务",cfg.tint)
	actor.add_child(actor_hand)
	actor_hand.position = Vector3(0,.9,-.42)
	actor_hand.scale = Vector3.ONE*.62
	actor_hand.hide()
	actor_spot = Spot.make(actor,Vector3.ZERO,Vector3(.65,1.6,.65),"",_chat)
	actor_spot.words = func() -> String: return "与%s说话 · %s"%[cfg.npc,actor_phase]
	_new_day()
	_refresh()

func _block(s: Shaper,x: float,y: float,z: float,dx: float,dy: float,dz: float,c: Color,real := false) -> void:
	if real: s.solid_box(x-dx/2,y-dy/2,z-dz/2,x+dx/2,y+dy/2,z+dz/2,Shaper.INDUSTRIAL_PAINT,c)
	else: s.box(x-dx/2,y-dy/2,z-dz/2,x+dx/2,y+dy/2,z+dz/2,Shaper.INDUSTRIAL_PAINT,c)
func _label(words: String,at: Vector3,size:=.125,color:=WHITE,parent_: Node3D=self) -> Label3D:
	return unit._word(words,at,size,color,0,parent_)
func _button(at: Vector3,text: String,action: Callable) -> StaticBody3D:
	var sp := Spot.make(self,at,Vector3(.50,.28,.38),text,action)
	return sp
func _build() -> void:
	var s := Shaper.quick(72)
	var tint: Color = cfg.tint
	# 紧贴地面且保持工作台四周开放：实体台板、独立按钮、档案牌、收货架。
	_block(s,0,.84,0,3.55,.10,.72,Color("abb7b6"),true)
	for x: float in [-1.65,1.65]:
		for z: float in [-.28,.28]: _block(s,x,.39,z,.10,.78,.09,tint,true)
	_block(s,0,.38,-.22,3.3,.10,.09,tint)
	_block(s,0,1.55,-.34,3.68,1.14,.065,INK)
	_block(s,0,2.18,-.34,3.76,.13,.08,tint)
	for i in 3:
		var x := -.88+i*.88
		_block(s,x,.95,.05,.62,.12,.46,tint.lightened(.25))
		_block(s,x,.92,.28,.59,.05,.04,Color("dfdccb"))
	for x: float in [-1.54,1.54]:
		_block(s,x,.93,.05,.48,.10,.44,Color("b49961") if x<0 else GREEN)
	# 各站不是换皮：室内负荷台使用抽象积分格；风光站为天气读数屏；配电为调度票夹；
	# 供水营业柜台有计数器；供热台有三户回访卡；燃气预约厅配封闭档案格和等候座椅。
	match code:
		"D1":
			for i in 3:
				for n in 4: _block(s,-.88+i*.88+(.13*n-.20),1.03,-.13,.1,.045,.11,Color("3d4b4a"))
		"D2":
			for x in [-.8,.8]: _block(s,x,1.12,-.15,.60,.27,.09,Color("264953"))
		"D3":
			for x in [-.9,.0,.9]:
				_block(s,x,1.04,-.18,.57,.12,.18,Color("eee7d6"))
				for i in 3: _block(s,x-.2+i*.12,1.103,-.18,.08,.004,.11,Color("65706e"))
		"D4":
			for x in [-.9,0.0]:
				_block(s,x,1.08,-.14,.62,.30,.18,Color("263a42"))
				_block(s,x,1.10,-.035,.50,.15,.012,Color("b0c7bd"))
		"D5":
			for x in [-.88,0.0,.88]: _block(s,x,1.06,-.18,.6,.2,.10,Color("dfc7a1"))
		"D6":
			# 独立公共营业亭：明亮雨棚、三格预约档案架、开放等候区；不描绘现实燃气控制部件。
			_block(s,0,2.75,-.55,5.1,.13,2.4,tint)
			for x in [-2.39,2.39]: _block(s,x,1.38,-1.49,.10,2.67,.10,tint,true)
			_block(s,0,1.55,-1.55,4.85,2.45,.10,Color("e1ded2"))
			for i in 3:
				_block(s,-.88+i*.88,1.10,-.19,.62,.31,.19,tint.darkened(.10))
				for y in [1.04,1.15]: _block(s,-.88+i*.88,y,-.085,.46,.05,.02,Color("e4d7bd"))
			_block(s,-3.25,.44,-.6,1.25,.10,.5,Color("ab9f85"),true)
			for x in [-3.7,-2.8]: _block(s,x,.2,-.6,.08,.4,.08,tint,true)
	var art := s.build("营业实体设备")
	add_child(art)
	_label(cfg.name,Vector3(0,2.01,-.283),.15,WHITE)
	board = _label("",Vector3(0,1.62,-.295),.127)
	for i in 3:
		var x := -.88+i*.88
		labels.append(_label("",Vector3(x,1.01,.31),.105,INK))
		handles.append(_button(Vector3(x,.90,.02),"",_press.bind(i)))
		handles[i].words = _words.bind(i)
		if code=="D1":
			var row_tokens := []
			for n in 4:
				var m := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = Vector3(.11,.075,.12)
				var mat := StandardMaterial3D.new()
				mat.albedo_color = [Color("e1b459"),Color("6ab2a3"),Color("8fbacf")][i]
				box.material = mat
				m.mesh = box
				m.position = Vector3(x+.13*n-.20,1.10,-.13)
				add_child(m)
				m.hide()
				row_tokens.append(m)
			tokens.append(row_tokens)
	start_spot = _button(Vector3(-1.54,.9,.02),"领取业务文件",begin)
	_label("领取",Vector3(-1.54,.99,.30),.105,INK)
	submit_spot = _button(Vector3(1.54,.90,.02),"交验业务记录",finish)
	_label("交验",Vector3(1.54,.99,.30),.105,INK)
	for i in cfg.points.size():
		var at: Vector3 = cfg.points[i]-cfg.at
		var f := Shaper.quick()
		_block(f,0,.48,0,.12,.96,.12,tint,true)
		_block(f,0,1.14,-.03,.92,.48,.09,INK,true)
		_block(f,0,.04,0,.60,.08,.54,tint,true)
		var stand := f.build("公众业务观察牌%d"%i)
		stand.position = at
		add_child(stand)
		field_labels.append(_label("",at+Vector3(0,1.14,.024),.105))
		var sp := Spot.make(self,at+Vector3(0,.82,.09),Vector3(.88,.62,.20),"",_observe.bind(i))
		sp.words = func() -> String: return _field_words(i)
		field.append(sp)

func row(keep:=true) -> Dictionary: return Book.row(unit.player.life,"供用事业营业"+code,keep)
func _new_day() -> void:
	date = unit.world.day_night.date
	cancel(false)
	var seed_: int = posmod(date+int(code.substr(1))*9,19)
	req = [1+seed_%3,1+(seed_+1)%3,1+(seed_+2)%3]
	readings = []
	for i in 3:
		var old := 21+seed_*2+i*27
		readings.append([old,old+req[i]+i+1])
	# 风光记录路线随当天虚构天气索引变化；供热按客户舒适积分从低到高访问。
	sequence = [1,2,0] if unit.world.day_night.climate.x>.45 else [0,1,2]
	if code=="D5":
		sequence = [0,1,2]
		sequence.sort_custom(func(a,b): return req[a]<req[b])
	free_team = seed_%2
	report_site = seed_%3
	actor_timer = 5.0
	actor_phase = "等待"
	actor_at = Vector3(-2.25,0,.75)
	actor_index = 0
	if is_instance_valid(actor): actor.position = actor_at
	if is_instance_valid(actor_hand): actor_hand.hide()
	actor_targets.clear()
	dispatching=false

func _free() -> bool:
	if unit.player.baby or not unit.player.can_drive or not unit.world.in_city: return false
	if unit.hiring_post() and (unit.post.duty or unit.post.trying or unit.post.piece): return false
	if "help" in unit and unit.help.piece: return false
	return true
func say(t: String) -> void: unit.hud.say(cfg.npc+"："+t,4.5)
func begin() -> void:
	if active: say("正在办理，眼前是待完成的记录。放下文件可退出。"); return
	if row(false).last==date: say("你今天的这项客户业务已经交验了。"); return
	if not _free(): say("先结束手里的岗位工作，营业项目为成年玩家开放。"); return
	var why := carry.take({"title":cfg.title+"业务文件","tag":"业务","down_words":"放下业务文件，停止办理","down":cancel})
	if why!="": say(why); return
	active = true
	played = [0,0,0]
	observations.clear()
	slots = [-1,-1,-1]
	chosen = -1
	digits = [0,0]
	confirmed = false
	say({"D1":"为三类客户分配抽象服务积分，合计预算为六。各类正好匹配当日需求。","D2":"按今天天气要求走访三个观测牌，记录后回来。","D3":"先调查今天点名的客户报障牌，再选择空闲外勤队。","D4":"读取三处模拟历史/当前用量卡，填写三个差值之和。","D5":"先回访舒适分最低的两户，留下记录再回来。","D6":"按照看板上三位客户的可用时间安排预约，每时段仅一户。点击三块客户档案牌轮换时段。"}[code])
	_refresh()
func cancel(refresh:=true) -> void:
	if carry.held: carry.clear()
	active = false
	confirmed = false
	played = [0,0,0]
	observations.clear()
	slots = [-1,-1,-1]
	digits = [0,0]
	chosen = -1
	if refresh and is_instance_valid(board): _refresh()
func reset() -> void:
	cancel()
	date = -1

func _words(i: int) -> String:
	if not active: return ""
	match code:
		"D1": return "调整%s服务积分"%CLIENTS[i]
		"D2": return "复核天气巡察路线" if i==0 else ""
		"D3": return "分派给%d队"%(i+1) if i<2 else "撤回本次分派"
		"D4": return "十位 +1" if i==0 else ("个位 +1" if i==1 else "归零计数")
		"D5": return "查看回访优先级" if i==0 else ""
		"D6": return "轮换客户%s时段"%["甲","乙","丙"][i]
	return ""
func _field_words(i: int) -> String:
	if not active: return "查看营业公开记录牌"
	return {"D2":"记录场区观察","D3":"核实用户报障记录","D4":"抄记模拟用量卡","D5":"回访住户舒适分"}.get(code,"查看")+" %d"%(i+1)
func _press(i: int) -> void:
	if not active or not _free(): return
	match code:
		"D1":
			var next_: int = (played[i]+1)%5
			if played[0]+played[1]+played[2]-played[i]+next_>6: next_=0
			# 超额时回到零格，允许自由调整预算。
			played[i] = next_
		"D2":
			if i==0: say("观测顺序：%s"%str(sequence.map(func(n): return n+1)))
		"D3":
			if i==2: chosen=-1
			elif not confirmed: say("先到指定的客户报障牌核实，不能凭猜测派队。")
			elif i!=free_team: say("这支队伍正出勤，选择空闲队。")
			else: chosen=i
		"D4":
			if i==2: digits=[0,0]
			else: digits[i]=(digits[i]+1)%10
		"D5":
			if i==0: say("优先由低舒适分两户：%d号、%d号。"%[sequence[0]+1,sequence[1]+1])
		"D6": slots[i]=(slots[i]+1)%3
	_refresh()
func _observe(i: int) -> void:
	if not active or not _free(): say("这里是日常业务记录，领了文件可参与。"); return
	match code:
		"D2":
			if i in observations: say("该观察牌已记入文件。")
			elif observations.size()<3 and i==sequence[observations.size()]: observations.append(i); say("已记录现场观察。")
			else: say("今天的巡察按看板顺序进行，先完成前一观察点。")
		"D3":
			if i!=report_site: say("这片区没有今天的待核投诉。")
			else: confirmed=true; say("已核实该片区服务报告，回营业处选空闲外勤队。")
		"D4":
			if i not in observations: observations.append(i)
			say("本卡历史 %d，当前 %d；差值已抄记。"%[readings[i][0],readings[i][1]])
		"D5":
			if i in observations: say("这户已经回访了。")
			elif observations.size()<2 and i==sequence[observations.size()]: observations.append(i); say("客户回访记录已收，按优先级继续。")
			else: say("先回访更需要帮助的客户，舒适分低者优先。")
	_refresh()
func _appointment_ok() -> bool:
	# 每天某一时段甲必须预约，乙/丙各有两项可选；不可撞预约。
	var a: int = req[0]-1
	var b: int = (a+1)%3
	return slots[0]==a and slots[1] in [a,b] and slots[2] in [b,(a+2)%3] and slots[0]!=slots[1] and slots[0]!=slots[2] and slots[1]!=slots[2]
func finish() -> void:
	if not active or not _free(): return
	if row(false).last==date: cancel(); return
	var ok := false
	match code:
		"D1": ok=played==req
		"D2": ok=observations==sequence
		"D3": ok=confirmed and chosen==free_team
		"D4":
			var total := 0
			for pair in readings: total+=pair[1]-pair[0]
			ok=observations.size()==3 and digits[0]*10+digits[1]==total
		"D5": ok=observations==sequence.slice(0,2)
		"D6": ok=_appointment_ok()
	if not ok: say("记录不完整或分派不符合看板要求，核对后再交。没有计件。 "); return
	var r := row()
	if r.day!=date: r.day=date; r.done=0
	r.last=date
	r.count=mini(1000000,r.count+1)
	r.done+=1
	unit.player.life.data.cash+=int(cfg.pay)
	cancel()
	say("业务交验完成，¥%d 计入收入。另一个窗口由同事自行处理。"%cfg.pay)

func _refresh() -> void:
	if not is_instance_valid(board): return
	var r := row(false)
	var accepted: bool = r.last==date
	var done := "你已交验" if accepted else ("办理中" if active else "可领文件")
	var col := ["","",""]
	var info := ""
	match code:
		"D1":
			info="今日六分服务预算：%d / %d / %d\n已分配 %d / 6 · %s"%[req[0],req[1],req[2],6 if accepted else played[0]+played[1]+played[2],done]
			for i in 3:
				col[i]="%s %d"%[CLIENTS[i],req[i] if accepted else played[i]]
				for n in 4: tokens[i][n].visible=n<(req[i] if accepted else played[i])
		"D2": info="天气观测路线 %s\n已记 %d / 3 · %s"%[str(sequence.map(func(i): return i+1)),3 if accepted else observations.size(),done]; col=["查看路线","光伏区","风机区"]
		"D3": info="%d号片区 · %s\n外勤 %d 队%s · %s"%[report_site+1,"已核" if accepted or confirmed else "未核",free_team+1,"已派" if accepted else "空闲",done]; col=["一队","二队","撤回"]
		"D4":
			var total: int = digits[0]*10+digits[1]
			if accepted:
				total=0
				for pair in readings: total+=pair[1]-pair[0]
			info="抄记三张用量卡：%d / 3\n合计读数 %02d · %s"%[3 if accepted else observations.size(),total,done]
			col=["十位","个位","归零"]
		"D5": info="三户舒适分 %d / %d / %d\n低分优先回访两户 %d / 2 · %s"%[req[0],req[1],req[2],2 if accepted else observations.size(),done]; col=["查优先级","二户","三户"]
		"D6":
			var a: int=req[0]-1; var b: int=(a+1)%3
			info="甲：%s  乙：%s / %s\n丙：%s / %s · 不可撞期 · %s"%[TIMES[a],TIMES[a],TIMES[b],TIMES[b],TIMES[(a+2)%3],done]
			for i in 3: col[i]="%s:%s"%[["甲","乙","丙"][i],TIMES[(a+i)%3] if accepted else (TIMES[slots[i]] if slots[i]>=0 else "未排")]
	board.text=cfg.title+"\n"+info+"\n同事："+("等人让路" if actor_wait else actor_phase)
	for i in 3:
		labels[i].text=col[i]
		handles[i].collision_layer=2 if _words(i)!="" else 0
	for i in field.size():
		field_labels[i].text={"D2":"观测点 %d\n%s"%[i+1,["光照","云况","风况"][i]],"D3":"用户片区 %d\n%s"%[i+1,"待核报告" if i==report_site else "常态"],"D4":"%d号用量卡\n%d → %d"%[i+1,readings[i][0],readings[i][1]],"D5":"%d号客户\n舒适分 %d"%[i+1,req[i]]}.get(code,"")

func _chat() -> void:
	actor_chat=2.0
	say("我现在%s，先做客户记录，设备安全区不要进入。"%actor_phase)
func _route_npc() -> void:
	# 在服务区域而非生产设备旁活动。站内核对与各类现场观察走不同路。
	var home := Vector3(-2.25,0,.75)
	match code:
		"D1": actor_targets.assign([Vector3(-1.05,0,1.0),Vector3(.85,0,1.0),home])
		"D2": actor_targets.assign([Vector3(-2.2,0,-2.0),Vector3(.5,0,-5.4),Vector3(-2.2,0,-2.0),home])
		"D3": actor_targets.assign([Vector3(1.0,0,2.0),Vector3(1.6,0,7.9),Vector3(1.0,0,2.0),home])
		"D4": actor_targets.assign([Vector3(-2.4,0,2.1),Vector3(-5.5,0,2.1),Vector3(-2.4,0,2.1),home])
		"D5": actor_targets.assign([Vector3(12,0,2.5),Vector3(12,0,-16.2),Vector3(17,0,-16.2),Vector3(12,0,-16.2),Vector3(12,0,2.5),home])
		"D6": actor_targets.assign([Vector3(7.0,0,1.4),Vector3(7.0,0,-10.7),Vector3(7.0,0,1.4),home])
	actor_index=0
	actor_phase={"D1":"审核班次","D2":"巡视天气牌","D3":"领取外勤记录","D4":"核对用量记录","D5":"整理回访单","D6":"分送预约卡"}[code]
	actor_hand.show()
func _dispatch_route() -> void:
	var home := Vector3(-2.25,0,.75)
	var nodes: Array[Vector3] = []
	match code:
		"D3":
			var f: Vector3 = cfg.points[report_site]-cfg.at
			nodes.assign([Vector3(1.1,0,9.7),Vector3(f.x,0,9.7),f+Vector3(0,0,1.1)])
			actor_phase="派出的%d队送报障回执"%(free_team+1)
		"D5":
			var f: Vector3 = cfg.points[sequence[0]]-cfg.at
			nodes.assign([Vector3(12,0,2.5),Vector3(12,0,-16.2),Vector3(f.x,0,f.z+1.1)])
			actor_phase="给优先客户送回访回执"
		"D6":
			var x: float = [-94.0,-86.4,-78.8][req[0]-1]-cfg.at.x
			nodes.assign([Vector3(5.5,0,1.4),Vector3(5.5,0,-10.7),Vector3(x,0,-10.7)])
			actor_phase="给预约客户送上门通知"
	actor_targets.assign(nodes)
	nodes.reverse()
	if not nodes.is_empty(): nodes.pop_front()
	actor_targets.append_array(nodes)
	actor_targets.append(home)
	actor_index=0
	actor_timer=1.2
	dispatching=true
	actor_hand.show()
func _npc_tick(dt: float) -> void:
	if not is_instance_valid(actor): return
	var r := row(false)
	# 玩家核实后的外勤分派/回访/预约会产生实际送件；已送日戳保证读档不重复执行。
	var request: bool = code in ["D3","D5","D6"] and r.last==date and r.tried!=date
	if r.called==date and actor_targets.is_empty():
		if request: _dispatch_route()
		else:
			actor_phase="已送达回执" if r.tried==date else "今日已处理"
			return
	if actor_chat>0:
		actor_chat=maxf(0.0,actor_chat-dt)
		var toward := to_local(unit.player.global_position)-actor.position
		actor.pose(atan2(-toward.x,-toward.z),0,actor_walk,false,false,actor_hand.visible,false,false)
		return
	if actor_targets.is_empty():
		actor_timer-=dt
		if actor_timer<=0: _route_npc()
		return
	var to: Vector3 = actor_targets[actor_index]
	var dif := to-actor.position
	if dif.length()>.045:
		var next := actor.position.move_toward(to,dt*1.15)
		var p := to_local(unit.player.global_position)
		actor_wait=absf(p.y-next.y)<1.7 and Vector2(p.x-next.x,p.z-next.z).length()<.68 and (p-actor.position).dot(dif)>0
		if not actor_wait:
			actor.position=next
			actor_yaw=lerp_angle(actor_yaw,atan2(-dif.x,-dif.z),1-exp(-dt*8))
			actor_walk+=dt*7
			actor_timer=1.2
	else:
		actor_wait=false
		actor_timer-=dt
		if actor_timer<=0:
			actor_index+=1
			if actor_index>=actor_targets.size():
				var rr:=row()
				if dispatching:
					rr.tried=date
					dispatching=false
					actor_phase="已送达回执"
				else:
					if rr.day!=date: rr.day=date; rr.done=0
					rr.called=date
					rr.done+=1
					actor_phase="今日已处理"
				actor_targets.clear()
				actor_hand.hide()
	actor.pose(actor_yaw,0,actor_walk,false,false,actor_hand.visible,false,false,Vector3(0,0,-1.15) if dif.length()>.045 and not actor_wait else Vector3.ZERO)
	if actor_hand.visible:
		actor.reach(0,Vector3(-.21,1.02,-.40))
		actor.reach(1,Vector3(.21,1.02,-.40))
func _physics_process(dt: float) -> void:
	if not is_instance_valid(unit) or not unit.world: return
	if unit.world.day_night.date!=date: _new_day()
	var distance: float = global_position.distance_to(unit.player.global_position)
	if active and (not _free() or unit.player.flying or unit.player.riding or distance>100): cancel()
	if unit.world.in_city and distance<85 and unit.world.day_night.hour>=7 and unit.world.day_night.hour<21:
		_npc_tick(dt)
		actor.show()
		actor_spot.collision_layer=2
	else:
		if is_instance_valid(actor): actor.hide()
		actor_spot.collision_layer=0
	slow-=dt
	if distance<100 and slow<=0:
		slow=.4
		_refresh()
