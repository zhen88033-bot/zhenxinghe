extends "res://脚本/活计.gd"
## H 行业共享的一张实物单：取货、加工、端到桌边、清洁。每步都是世界内物件；走开可交同事。
const Handles := preload("res://脚本/搬货.gd")
const RECIPES := {
	5:[["领取面团","pick","面团","take",0.0],["和面、填馅收口","prep","案板","put",0.0],["把包子上蒸笼","cook","蒸笼","work",0.0],["看蒸汽，起笼","cook","烧麦","take",6.0],["端上客桌","serve","桌上托盘","put",0.0],["核对客人付款，找零","cash","找零盘","cash",0.0],["擦去桌面油印","clean","油印","work",0.0]],
	7:[["取一盘羊肉","pick","生肉","take",0.0],["切配羊肉和蔬菜","prep","案板","put",0.0],["下锅看火","cook","铁锅","work",0.0],["夹出熟肉装盘","cook","熟肉","take",5.0],["送到等餐桌","serve","桌上托盘","put",0.0],["清理桌面","clean","油印","work",0.0]],
	6:[["拿一只空杯","pick","空杯","take",0.0],["按订单量糖","prep","量杯","sugar",0.0],["按订单量奶","prep","量杯","milk",0.0],["将配好的饮品交到封杯台","prep","量杯","put",0.0],["摇匀封杯","cook","封杯机","work",0.0],["取封口饮品","cook","奶茶","take",3.0],["送到吧台客人手边","serve","桌上托盘","put",0.0],["擦干吧台","clean","油印","work",0.0]],
	4:[["取干净餐盘","pick","餐盘","take",0.0],["在窗口打饭盛菜","prep","菜盘","put",0.0],["取装好的饭菜","cook","饭菜","take",0.0],["把饭端到桌上","serve","桌上托盘","put",0.0],["收回空盘","serve","餐盘","take",0.0],["送回清洗台","clean","清洗盆","put",0.0]],
	14:[["登记住客房号","pick","登记册","work",0.0],["从钥匙架取房卡","prep","房卡","take",0.0],["把房卡交到接待处","serve","登记册","put",0.0],["取干净布草","clean","布草","take",0.0],["进客房铺床","bed","床单","put",0.0],["收好待洗布草","bed","布草","take",0.0],["送回前台洗涤交接","cook","洗衣筐","put",0.0],["核对退房记录","pick","登记册","work",0.0]]
}
const HOTEL_CHECKIN := [["登记住客房号","pick","登记册","work",0.0],["从钥匙架取房卡","prep","房卡","take",0.0],["把房卡交到接待处","serve","登记册","put",0.0]]
const HOTEL_CLEAN := [["核对退房记录","pick","登记册","work",0.0],["取干净布草","clean","布草","take",0.0],["进客房铺床","bed","床单","put",0.0],["收好待洗布草","bed","布草","take",0.0],["送回洗涤交接","cook","洗衣筐","put",0.0]]
static func rows_for(kind:int,venue:String,clean:=false)->Array:
	var r:Array=(HOTEL_CLEAN if clean else HOTEL_CHECKIN).duplicate(true) if kind==14 else RECIPES[kind].duplicate(true)
	if kind==5 and "面" in venue:
		r[1][0]="揉面拉条";r[2][0]="下锅煮面";r[2][2]="铁锅";r[3][0]="看火候，盛出汤面";r[3][2]="面碗"
	if kind==6 and "咖啡" in venue:
		r[3][0]="将配好的咖啡交到出杯台";r[4][0]="萃取、打奶泡";r[5][0]="取咖啡";r[5][2]="咖啡"
	return r
var ticket:Dictionary={}
var rows: Array = []
var stage := 0
var elapsed := 0.0
var target: StaticBody3D
var prop: MeshInstance3D
var held: Node3D
var held_kind := ""
var placed_linen: MeshInstance3D
var delivered: MeshInstance3D
var flag: Label3D
var choices: Array[StaticBody3D] = []
var change_due := 0

## 游戏化剂量：每个物件代表等份，不是现实配方。菜单订单明确写出要求。
static func drink_order(serial:int)->Dictionary:
	var i:=maxi(0,serial-1)
	return {sugar=posmod(i,3),milk=1+posmod(2*i+floori(float(i)/3.0),3)}
static func dose_options(action:String)->Array:
	return [0,1,2] if action=="sugar" else [1,2,3]
static func dose_label(action:String,amount:int)->String:
	return ("糖 %d 份" if action=="sugar" else "奶 %d 份")%amount
static func is_dose(action:String)->bool:
	return action in ["sugar","milk"]


func begin() -> void:
	var u = post.unit
	ticket=u.service.claim_player()
	if ticket.is_empty():
		drop();return
	rows=ticket.rows
	title = {5:"早点单",7:"热菜单",6:"饮品单",4:"食堂餐盘",14:"宾馆接待"}[u.kind]
	if ticket.clean:title="客房退房保洁"
	else:title=ticket.item
	minutes = 2.0
	brief = "手里这份"+title+"，顺着工位的提示亲手完成；随时可以走。"
	if not is_instance_valid(u.room):
		drop()
		return
	u.employee_mode(true)
	_show_step()

func step() -> String:
	if rows.is_empty() or stage>=rows.size(): return "这一份已经做完"
	var q: Array = rows[stage]
	var detail := ""
	if is_dose(q[3]):detail=" · "+String(ticket.item)
	return "%s（%d/%d）%s"%[q[0],stage+1,rows.size(),detail]

func tick(dt: float) -> void:
	elapsed += dt
	if is_instance_valid(flag):
		var wait: float = rows[stage][4]
		flag.text = ("实付 ¥20　应收 ¥%d\n选正确找零"%[20-change_due] if rows[stage][3]=="cash" else step()+("\n还需 %.1f 秒"%maxf(0.0,wait-elapsed) if wait>elapsed else ""))
		# 必须亲手收取，站着等不会自动计件。

func _show_step() -> void:
	var u = post.unit
	if not is_instance_valid(u.room): return
	var q: Array = rows[stage]
	var at: Vector3 = u.positions[q[1]]
	prop = _model(q[2])
	u.room.add_child(prop)
	prop.layers = 1<<13 if u.kind==4 else 1<<11
	prop.position = at
	if q[2] in ["烧麦","熟肉","饭菜","奶茶","咖啡","面碗"]:prop.scale=Vector3.ONE*float(ticket.get("size",1.0))
	var extent := Vector3(.42,.28,.36)
	target = Handles.handle(u.room,at,extent,_prompt,_use)
	flag = Handles.text(prop,step(),Vector3(0,.29,.03),.085,Color("ffedbf"))
	flag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	if q[3]=="cash":
		target.collision_layer=0
		change_due=20-int(ticket.price)
		var amounts: Array[int] = [change_due-1,change_due,change_due+2]
		amounts.shuffle()
		for i in 3:
			var amount: int=amounts[i]
			var coin := _model("找零盘")
			coin.layers = prop.layers
			prop.add_child(coin)
			coin.position=Vector3((i-1)*.24,0,.16)
			Handles.text(coin,"¥%d"%amount,Vector3(0,.10,.05),.075,Color("ffedbf"))
			var h := Handles.handle(coin,Vector3(0,0,.035),Vector3(.20,.17,.13),func(): return "找零 ¥%d"%amount if u.near(coin.global_position) else "",func(): _cash_pick(amount))
			choices.append(h)
	elif is_dose(q[3]):
		# 量杯是实际工作台上的三个可准星操作的物件；不用菜单替代。
		target.collision_layer=0
		var options:=dose_options(q[3])
		var measuring_stage:=stage
		for i in options.size():
			var amount:int=options[i]
			var cup:=_model("量杯")
			cup.layers=prop.layers;prop.add_child(cup)
			cup.position=Vector3((i-1)*.24,0,.20)
			var label:=Handles.text(cup,dose_label(q[3],amount),Vector3(0,.19,.05),.073,Color("ffedbf"))
			label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			var handle:=Handles.handle(cup,Vector3(0,0,.01),Vector3(.20,.17,.14),func():return dose_label(q[3],amount) if stage==measuring_stage and _dose_near() else "",func():_dose_pick(amount,measuring_stage))
			handle.set_meta("dose",amount)
			choices.append(handle)
	elapsed = 0.0

func _dose_near()->bool:
	var u=post.unit
	return not over and stage<rows.size() and is_dose(rows[stage][3]) and is_instance_valid(target) and u.near(target.global_position) and post.piece==self and is_instance_valid(held) and u.player.spare==u.kit and u.kit.thing==held

func _dose_pick(amount:int,measuring_stage:int)->void:
	if stage!=measuring_stage or not _dose_near():return
	if not post.unit.service.step_done(ticket,rows[stage],stage,amount):
		post.say("剂量不合订单，核对订单夹再量；尚未倒入杯中。")
		return
	_advance()

func _prompt() -> String:
	var u = post.unit
	if over or not is_instance_valid(target) or not u.near(target.global_position) or post.piece!=self: return ""
	if float(rows[stage][4])>elapsed: return step()+" · 还没好"
	return step()

func _cash_pick(amount: int) -> void:
	if over or stage>=rows.size() or rows[stage][3]!="cash": return
	if not is_instance_valid(target) or not post.unit.near(target.global_position): return
	if amount!=change_due:
		post.say("找零算错了，核对客人实付和餐费")
		return
	if not post.unit.service.step_done(ticket,rows[stage],stage):return
	_advance()

func _use() -> void:
	var u = post.unit
	if _prompt()=="": return
	var q: Array = rows[stage]
	if q[3]=="cash" or is_dose(q[3]): return
	if not u.service.can_step(ticket):return post.say("原料不足，等同事补货")
	if elapsed<float(q[4]):
		post.say("再等一会儿，不能提前收。")
		return
	if q[3]=="take" and float(q[4])>0 and u.kind in [5,7] and elapsed>float(q[4])+14:
		if not u.service.burnt(ticket):return post.say("没有可重做的原料，先交同事")
		ticket.stage-=1
		post.say("火候过了，真实耗掉一份原料，重新做一份。")
		_clear_target()
		stage-=1
		_show_step()
		return
	match q[3]:
		"take":
			if is_instance_valid(u.player.spare):
				post.say("先腾出双手")
				return
			held_kind = q[2]
			held = prop
			prop = null
			if is_instance_valid(flag): flag.queue_free()
			flag = null
			u.kit.take(held,func(): return "把手里的东西交同事",_give_up,_give_up,.86)
		"put":
			if not is_instance_valid(held) or u.kit.thing!=held:
				post.say("先把这一份拿到手上")
				return
			u.kit.free_hands()
			held.queue_free()
			held = null
		_:
			if is_instance_valid(u.player.spare):
				post.say("先腾出双手")
				return
	# 上桌后留下实物；清桌或回收时移除，不能远程重复领钱。
	if q[1]=="serve" and q[3]=="put":
		if is_instance_valid(delivered): delivered.queue_free()
		delivered = _model(held_kind)
		delivered.layers = 1<<13 if u.kind==4 else 1<<11
		u.room.add_child(delivered)
		delivered.position = u.positions.serve+Vector3(.12,.015,.11)
		delivered.scale=Vector3.ONE*float(ticket.get("size",1.0))
	if q[1]=="bed" and q[3]=="put":
		placed_linen = _model("铺好的床单")
		placed_linen.layers = 1<<11
		u.room.add_child(placed_linen)
		placed_linen.position=u.positions.bed+Vector3(0,.015,.08)
	if q[1]=="serve" and q[3]=="take" and is_instance_valid(delivered):
		delivered.queue_free()
		delivered = null
	if not u.service.step_done(ticket,q,stage):return
	_advance()

func _advance() -> void:
	_clear_target()
	stage += 1
	if stage>=rows.size():
		if post.unit.service.finish_ticket(ticket,true):finish()
	else:
		_show_step()
		post.say(step())

func _give_up() -> void:
	if post.piece==self: post._abandon()

func _clear_target() -> void:
	for h in choices:
		if is_instance_valid(h): h.collision_layer=0
	choices.clear()
	if is_instance_valid(target):
		target.collision_layer = 0
		target.queue_free()
	target = null
	if is_instance_valid(prop):
		prop.hide()
		prop.queue_free()
	prop = null
	flag = null

func clear() -> void:
	post.unit.employee_mode(false)
	_clear_target()
	if post.unit.player.spare==post.unit.kit: post.unit.kit.free_hands()
	var moved:bool=false
	if is_instance_valid(post.unit.service):moved=post.unit.service.handed(ticket,held)
	if is_instance_valid(held) and not moved: held.queue_free()
	held = null
	if is_instance_valid(delivered): delivered.queue_free()
	delivered = null
	if is_instance_valid(placed_linen): placed_linen.queue_free()
	placed_linen = null

static func _model(label: String) -> MeshInstance3D:
	var food:=preload("res://脚本/堂食菜谱.gd")
	for row in food.MENU:
		if label==row[0]:return food.plate(row)
		if label=="原料"+row[0]:return food.ingredients(row,false)
		if label=="下锅"+row[0]:return food.ingredients(row,true)
	var s := Shaper.quick()
	var steel := Color("aabac0")
	var cream := Color("f2e4c7")
	var green := Color("548c4a")
	match label:
		"面团":
			s.box(-.18,0,-.14,.18,.023,.14,Shaper.WOOD,Color("aa8053"))
			for i in 3: s.ell(Vector3((i-1)*.09,.065,0),Vector3(.07,.047,.065),14,8,Shaper.PLAIN,cream)
		"生肉","熟肉","饭菜","餐盘","桌上托盘":
			s.lathe(Vector3.ZERO,[[.04,0],[.17,.014],[.19,.035],[.181,.043],[0,.033]],24,Shaper.GLOSS,Color("e9eff0"))
			if label != "餐盘" and label!="桌上托盘":
				for i in 5: s.ell(Vector3((i-2)*.052,.048,0),Vector3(.042,.021,.058),10,6,Shaper.PLAIN,Color("c7524a") if label=="生肉" else Color("a66c3c"))
				if label=="饭菜":
					s.ell(Vector3(.03,.055,.092),Vector3(.08,.043,.04),12,7,Shaper.PLAIN,cream)
					for i in 4: s.ell(Vector3((i-1.5)*.036,.05,-.092),Vector3(.029,.025,.035),10,6,Shaper.PLAIN,green)
		"案板":
			s.box(-.21,0,-.14,.21,.025,.14,Shaper.WOOD,Color("c5935c"))
			s.box(-.13,.028,-.04,.08,.037,.055,Shaper.METAL,steel)
			s.box(.08,.028,-.025,.19,.06,.025,Shaper.WOOD,Color("533d2e"))
			for i in 4: s.ell(Vector3((i-1.5)*.07,.045,.095),Vector3(.032,.025,.025),10,5,Shaper.PLAIN,green)
		"蒸笼","铁锅","烧麦":
			var c := Color("c79a62") if label!="铁锅" else Color("313a40")
			s.lathe(Vector3.ZERO,[[.15,0],[.18,.02],[.18,.11],[.165,.12],[.155,.04],[0,.035]],20,Shaper.WOOD if label!="铁锅" else Shaper.METAL,c)
			for i in 5: s.ell(Vector3(cos(i*TAU/5)*.09,.09,sin(i*TAU/5)*.09),Vector3(.043,.038,.043),12,7,Shaper.PLAIN,cream if label!="铁锅" else Color("a66b42"))
			if label=="蒸笼": s.lathe(Vector3.ZERO,[[.18,.11],[.17,.14],[.04,.16],[0,.16]],20,Shaper.WOOD,c)
		"空杯","奶茶","咖啡","量杯":
			s.lathe(Vector3.ZERO,[[.04,0],[.055,.14],[.059,.15],[.054,.15],[.05,.01],[0,.01]],20,Shaper.GLOSS,Color("faf1dc") if label=="空杯" else Color("bd9169"))
			if label in ["奶茶","咖啡"]:
				s.lathe(Vector3.ZERO,[[.059,.15],[.06,.162],[0,.162]],20,Shaper.PLAIN,cream)
				s.tube(Vector3(.018,.16,0),Vector3(.018,.24,0),.007,.007,8,Shaper.PLAIN,Color("a24d40"))
		"封杯机":
			s.box(-.12,0,-.09,.12,.19,.09,Shaper.METAL,steel)
			s.box(-.11,.19,-.08,.11,.22,.08,Shaper.PAINT,Color("344852"))
			s.box(.05,.21,-.11,.095,.24,.08,Shaper.GLOSS,Color("d45846"))
		"房卡":
			s.box(-.065,0,-.042,.065,.015,.042,Shaper.PAINT,Color("285c76"))
			s.box(-.055,.016,-.031,.055,.019,-.016,Shaper.GLOSS,Color("d6b975"))
		"登记册":
			s.box(-.14,0,-.09,.14,.024,.09,Shaper.WOOD,Color("524536"))
			s.box(-.13,.024,-.08,.13,.031,.08,Shaper.PLAIN,Color("f6f2e7"))
			for i in 4: s.box(-.11,.032,-.055+i*.03,.105,.034,-.053+i*.03,Shaper.PLAIN,Color("777b80"))
		"布草":
			for i in 3: s.box(-.15,i*.055,-.105,.15,.05+i*.055,.105,Shaper.WOOL,Color("e7e4dc"))
		"铺好的床单":
			s.box(-.36,0,-.57,.36,.018,.57,Shaper.WOOL,Color("e0e7e5"))
			for i in 5: s.box(-.35+i*.14,.018,-.56,-.34+i*.14,.020,.56,Shaper.WOOL,Color("d5dfdf"))
		"床单":
			s.box(-.19,0,-.12,.19,.025,.12,Shaper.WOOL,Color("e4e9e7"))
		"找零盘":
			s.box(-.095,0,-.075,.095,.022,.075,Shaper.WOOD,Color("665947"))
			for i in 3: s.lathe(Vector3((i-1)*.045,.025,0),[[.022,0],[.022,.008],[0,.008]],14,Shaper.METAL,Color("e4c57e"))
		"面碗":
			s.lathe(Vector3.ZERO,[[.08,0],[.15,.065],[.16,.10],[.15,.105],[.145,.04],[0,.04]],24,Shaper.GLOSS,cream)
			s.ell(Vector3(0,.079,0),Vector3(.13,.014,.13),18,6,Shaper.PLAIN,Color("b57c42"))
			for i in 7: s.path([Vector3(-.075,.095,(i-3)*.022),Vector3(0,.10,(i-3)*.018+.015),Vector3(.075,.095,(i-3)*.022)],.007,5,Shaper.PLAIN,cream)
		"洗衣筐","清洗盆":
			s.lathe(Vector3.ZERO,[[.13,0],[.18,.16],[.185,.17],[.168,.17],[.12,.02],[0,.02]],20,Shaper.METAL,steel)
		"油印":
			for i in 4: s.ell(Vector3((i-1.5)*.05,.006,.03*sin(i)),Vector3(.045,.004,.027),10,4,Shaper.PLAIN,Color("926338"))
			s.box(-.11,.01,-.10,.06,.03,-.035,Shaper.WOOL,Color("5c9b9a"))
		_:
			s.lathe(Vector3.ZERO,[[.04,0],[.16,.08],[.16,.09],[0,.08]],18,Shaper.METAL,steel)
	return s.build(label)
