extends "res://脚本/活计.gd"
## 一单一件真实实体物。玩家能放回、走开、再取；错误物件不记工。
const Orders := preload("res://脚本/居民服务订单账.gd")
const Carry := preload("res://脚本/搬货.gd")
const Folk := preload("res://脚本/户籍.gd")
const Actor := preload("res://脚本/旅人.gd")
const POS := [Vector3(-1,0,2),Vector3(3,0,2),Vector3(5,0,6)]
const DROP := [Vector3(-1,0,-5.9),Vector3(1.5,0,-5.9),Vector3(4,0,-5.9)]
const MATERIALS := ["纸板","塑料瓶","金属罐"]
var service_order := {}
var u
var hand
var batch: Node3D
var objects := []
var handles := []
var finished := []
var phase := 0
var kind := 0
var progress := 0.0
var aim_handle: Node3D
var elder: Node3D
var weight := 0.0
var weighed := []
var pressed := false
var home := {}
var room: Node3D
var house_order := ""
var gauge: Label3D
var press_plate: Node3D

static func decorate(unit,site: Node3D,id: int) -> void:
	match id:
		0:
			unit.cub(site,Vector3(2.5,1.4,-8.9),Vector3(4.9,1.9,.14),"bed8e8",Shaper.GLOSS)
			for x in [0,2.5,5]:
				unit.cub(site,Vector3(x,1.4,-8.79),Vector3(.055,1.95,.07),"7c8d94",Shaper.METAL)
			unit.cub(site,Vector3(2.5,.55,-8.35),Vector3(5,.09,.95),"d9d8ce",Shaper.PAVE)
			unit.cub(site,Vector3(4,.35,7),Vector3(2.2,.13,.55),"a98b68",Shaper.WOOD)
			for x in [3.1,4.9]: unit.cub(site,Vector3(x,.16,7),Vector3(.1,.32,.38),"364943",Shaper.METAL)
			Carry.text(site,"邻里休息处",Vector3(4,1.05,6.9),.15,Color("2f544b"))
		1:
			for i in 3:
				var at: Vector3 = DROP[i]
				for dx in [-.63,.63]: unit.cub(site,at+Vector3(dx,.34,0),Vector3(.08,.68,1.1),"536d59",Shaper.METAL)
				unit.cub(site,at+Vector3(0,.08,0),Vector3(1.3,.16,1.1),"708474",Shaper.METAL)
				unit.cub(site,at+Vector3(0,.4,-.55),Vector3(1.3,.64,.08),"536d59",Shaper.METAL)
				Carry.text(site,MATERIALS[i],at+Vector3(0,.94,.08),.18,Color("f4e8d9"))
			unit.cub(site,Vector3(3.75,.15,-2.25),Vector3(1.15,.3,1.15),"45565d",Shaper.METAL)
			unit.cub(site,Vector3(4.25,.77,-2.8),Vector3(.08,1.3,.08),"708681",Shaper.METAL)
			unit.cub(site,Vector3(4.25,1.36,-2.8),Vector3(.6,.27,.16),"253f36",Shaper.GLOSS)
			unit.cub(site,Vector3(-1.8,.46,-2.2),Vector3(1.35,.92,1.05),"b6a587",Shaper.METAL)
			Carry.text(site,"纸板手压台",Vector3(-1.8,1.4,-2.2),.15,Color.WHITE)
		2:
			# 左边婚礼用花架，右边独立安静纪念区；中间屏风不堵中央通道。
			for z in [-3.8,-6.8]:
				unit.cub(site,Vector3(2.0,1.14,z),Vector3(.10,2.28,2.4),"d3cdc2",Shaper.WOOD)
			unit.cub(site,Vector3(-.5,.04,-5.3),Vector3(2.8,.08,4.5),"ac656b",Shaper.CLOTH)
			unit.cub(site,Vector3(4.65,.5,-7.3),Vector3(2.3,1,1.12),"b0aaa0",Shaper.WOOD)
			for x in [-1.7,.7]:
				unit.cub(site,Vector3(x,1.38,-7.3),Vector3(.1,2.76,.12),"d7b886",Shaper.METAL)
			unit.cub(site,Vector3(-.5,2.73,-7.3),Vector3(2.5,.11,.12),"d7b886",Shaper.METAL)
			Carry.text(site,"婚礼花架",Vector3(-.5,2.38,-7.23),.18,Color("f5e1cd"))
			Carry.text(site,"静思 · 纪念",Vector3(4.65,1.9,-7.9),.18,Color("eeede7"))

func begin() -> void:
	u = post.unit
	kind = (post.today()+post.row().count)%2
	service_order = Orders.reserve(post.player.life,String(u.name),u.id,post.today(),false,kind)
	if service_order.is_empty():
		post.call_deferred("_abandon")
		return
	hand = u.hud.freight.carry
	title = ["家政照料","废品回收","礼仪布置"][u.id]
	minutes = [1.8,2.2,1.6][u.id]
	batch = Node3D.new()
	u.add_child(batch)
	match u.id:
		0:
			if kind==0:
				brief = "拿清洁布擦净窗面，再拿拖把清理地面两处；工具用完放回"
				if not address(): cleaning(batch)
			else:
				brief = "先征得老人同意，再慢慢陪他到院里长椅休息"
				companion()
		1:
			brief = "逐件收纸板、塑料瓶和金属罐，先过秤；纸板压平，然后分拣归位"
			recycling()
		2:
			brief = "按照花架编号逐件取花饰放上。纪念区请安静布置" if kind else "为婚礼逐件摆好两组鲜花"
			ceremony()

func object(tag: String, at: Vector3, size: Vector3, tint: String) -> Node3D:
	var n := Node3D.new()
	batch.add_child(n)
	n.position = at
	var s := Shaper.quick(65)
	match tag:
		"清洁布":
			for i in 4:
				s.box(-.16,.015+i*.012,-.13,.16,.029+i*.012,.13,Shaper.CLOTH,Color(tint).lightened(i*.025))
			for x in range(-14,15,2): s.box(x*.01,.063,-.119,x*.01+.008,.066,-.11,Shaper.PLAIN,Color("afc3c5"))
		"拖把":
			s.tube(Vector3(0,.13,0),Vector3(0,1.27,0),.018,.015,10,Shaper.METAL,Color("a5afb2"),true)
			s.tube(Vector3(0,1.1,0),Vector3(0,1.3,0),.024,.024,10,Shaper.PLAIN,Color("477b83"),true)
			s.box(-.16,.075,-.075,.16,.10,.075,Shaper.PLAIN,Color("477b83"))
			for i in 17:
				var x := -.15+i*.018
				s.tube(Vector3(x,.075,0),Vector3(x,.015,.075*cos(i*1.9)),.010,.012,6,Shaper.CLOTH,Color("cabda8"),true)
		"纸板":
			for i in 8:
				s.box(-.22,i*.040,-.17,.22,.025+i*.040,.17,Shaper.PLASTER,Color(tint).darkened(i*.018))
				for k in 9:
					s.box(-.215+k*.048,i*.04+.025,.163,-.198+k*.048,i*.04+.04,.17,Shaper.PLAIN,Color("8e6841"))
		"塑料瓶":
			s.lathe(Vector3.ZERO,[[0.0,0.0],[.085,.0],[.105,.025],[.10,.22],[.065,.29],[.035,.31],[.035,.35]],14,Shaper.GLOSS,Color("7ca9b2"))
			s.tube(Vector3.UP*.345,Vector3.UP*.382,.039,.039,12,Shaper.PLAIN,Color("2d7566"),true)
			s.tube(Vector3.UP*.095,Vector3.UP*.19,.105,.105,14,Shaper.PLAIN,Color("e5e0c5"),true)
		"金属罐":
			s.lathe(Vector3.ZERO,[[0.,0.],[.077,0.],[.092,.018],[.092,.26],[.075,.28],[0.,.28]],16,Shaper.METAL,Color("a9b5ba"))
			s.tube(Vector3.UP*.06,Vector3.UP*.21,.093,.093,16,Shaper.PLAIN,Color("a45146"),true)
			s.tube(Vector3.UP*.28,Vector3.UP*.286,.078,.078,16,Shaper.METAL,Color("d6d6cd"),true)
			s.ell(Vector3(.014,.291,0),Vector3(.033,.007,.015),9,4,Shaper.METAL,Color("6f7778"))
		_: s.box(-size.x/2,0,-size.z/2,size.x/2,size.y,size.z/2,Shaper.PLAIN,Color(tint))
	n.add_child(s.build(tag))
	Carry.text(n,tag,Vector3(0,size.y+.08,0),.15,Color.WHITE)
	objects.append(n)
	return n

func tool(_id: int) -> int:
	return hand.held.get("slot",-1) if hand.held.get("owner")==get_instance_id() else -1

func ready(i: int) -> bool:
	return (u.id==0 or i not in finished) and i!=tool(i)

func add_handle(at: Vector3, size: Vector3, words: Callable, act: Callable, parent: Node3D = batch) -> Node3D:
	var h := Carry.handle(parent,at,size,words,act)
	handles.append(h)
	return h

func pickup(i: int) -> void:
	if not ready(i): return
	var n: Node3D = objects[i]
	var why: String = hand.take({kind="便民服务",owner=get_instance_id(),slot=i,title=n.name,tag=n.name,down_words="放回"+String(n.name),down=put_back})
	if why: return post.say(why)
	if n.get_child(0) is MeshInstance3D: hand._node.mesh = n.get_child(0).mesh
	n.hide()

func put_back() -> void:
	var i := tool(0)
	if i<0: return
	hand.clear()
	objects[i].show()

func hold_action(h: Node3D) -> void:
	aim_handle = h
	u._held = h

## 真实开门入户，使用既有可步行住宅系统。没有可用住户时在服务站清洁公共区域。
func address() -> bool:
	if not u.world: return false
	var city = u.world.city
	for b in Folk.around(city,u.door(),260,"homes"):
		if b.units.is_empty() or city.tenants._denied.has(b.at) or b.storeys<1: continue
		var col: int = b.units[0]
		home = {b=b.at,col=col,floor=1,at=Folk.doorstep(b,col)}
		house_order = "家政预约住户 · 1楼"
		u.hud.atlas.navigate(u.hud.atlas._city+home.at,house_order)
		brief = "去预约住户的一楼，打开家门后拿清洁工具，擦窗、拖地"
		return true
	return false

func where() -> Vector3:
	if home:
		return u.world.city.to_global(Vector3(home.at.x,0,home.at.y))
	return u.global_position

func enter_house() -> bool:
	var now: Dictionary = u.world.city.tenants.house
	if not now or now.b.at!=home.b or now.col!=home.col or now.floor!=home.floor or not is_instance_valid(now.room):
		# 屋子随玩家开门加载/卸载。退出不计费，已经擦好的区域保留。
		if tool(0)>=0: hand.clear()
		if is_instance_valid(batch): batch.queue_free()
		room = null
		aim_handle = null
		u._held = null
		return false
	if is_instance_valid(room) and room==now.room and is_instance_valid(batch): return true
	if tool(0)>=0: hand.clear()
	if is_instance_valid(batch): batch.queue_free()
	objects.clear()
	handles.clear()
	room = now.room
	batch = Node3D.new()
	room.add_child(batch)
	cleaning(batch)
	post.say("工具放在进门一侧，擦客厅窗面、拖两处地面")
	return true

func cleaning(parent: Node3D) -> void:
	var tool_at := [Vector3(-2,0,2),Vector3(-.6,0,2)]
	var dirt_at := [Vector3(.8,1.1,-8.52),Vector3(1.3,0,-4),Vector3(3.3,0,-4)]
	var return_at := Vector3(-3.4,0,2)
	if is_instance_valid(room):
		var entry: Vector3 = room.entry.position
		var rug: Vector3 = room.rug.position
		tool_at = [entry+Vector3(-.95,-.06,.15),entry+Vector3(.95,-.06,.15)]
		dirt_at = [Vector3(.55,1.1,.07),rug+Vector3(.6,-.03,.45),entry+Vector3(0,-.06,-.85)]
		return_at = entry+Vector3(1.3,-.06,.65)
	for i in 2:
		var n := object(["清洁布","拖把"][i],tool_at[i],Vector3(.32,.16,.28) if i==0 else Vector3(.28,1.25,.10),["648e9c","8c7960"][i])
		n.name = ["清洁布","拖把"][i]
		add_handle(n.position,Vector3(.7,1.5,.6),func(): return "拿"+String(n.name) if ready(i) else "",pickup.bind(i),parent)
	for i in 3:
		var at: Vector3 = dirt_at[i]
		var dirt: Node3D = u.cub(batch,at+Vector3.UP*.025,Vector3(.85,.7,.015) if i==0 else Vector3(.82,.018,.6),"99917f",Shaper.EARTH)
		var h := add_handle(at-Vector3.UP*.1 if i==0 else at,Vector3(1,.85,1),func(): return ["按住E擦窗","按住E拖地","按住E拖地"][i] if i not in finished else "",func(): pass,parent)
		h.call_ = hold_action.bind(h)
		h.set_meta("dirt",dirt)
		h.set_meta("index",i)
		h.set_meta("required",0 if i==0 else 1)
		h.set_meta("progress",1.0 if i in finished else 0.0)
		dirt.visible = i not in finished
	add_handle(return_at,Vector3(.7,1.4,.7),func(): return "归还清洁工具" if tool(0)>=0 else "",func(): put_back())

func companion() -> void:
	elder = Actor.new()
	elder.grown("退休",true,78,76,false)
	batch.add_child(elder)
	elder.position = Vector3(-2,0,5)
	elder.pose(PI,0,0,false,false,false,true)
	add_handle(Vector3.ZERO,Vector3(.85,1.7,.85),func(): return "问老人是否想去晒太阳" if phase==0 else "",func(): phase=1; post.say("好，慢点走，我跟着你"),elder)
	add_handle(Vector3(4,0,6.5),Vector3(1.6,1.1,.6),func(): return "陪老人坐下休息" if phase==1 else "",seat_elder)

func seat_elder() -> void:
	if elder.position.distance_to(Vector3(4,0,6.5))>1.6:
		post.say("慢些走，等老人到长椅边")
		return
	elder.sit(PI)
	finish()

func recycling() -> void:
	for i in 3:
		var n := object(MATERIALS[i],POS[i],Vector3(.44,.32,.34) if i==0 else Vector3(.24,.37,.23),["b78e54","77b4bf","c1c8c5"][i])
		n.name = MATERIALS[i]
		add_handle(n.position,Vector3(.85,1.0,.85),func(): return "捡起"+MATERIALS[i] if ready(i) else "",pickup.bind(i))
	gauge = Carry.text(batch,"0.00 kg",Vector3(4.25,1.38,-2.70),.13,Color("b3ecb7"))
	add_handle(Vector3(3.75,0,-2.25),Vector3(1.2,1.4,1.2),func(): return "把废品过秤",weigh)
	press_plate = u.cub(batch,Vector3(-1.8,1.3,-2.2),Vector3(1.29,.09,1.0),"596963",Shaper.METAL)
	add_handle(Vector3(-1.8,0,-2.2),Vector3(1.35,1.7,1.05),func(): return "压平纸板",compress)
	for i in 3:
		add_handle(DROP[i],Vector3(1.25,1.3,1.15),func(): return "放入"+MATERIALS[i]+"框" if i not in finished else "",deliver.bind(i))

func weigh() -> void:
	var i := tool(0)
	if i<0: return post.say("先拿起一件废品")
	if i in weighed: return post.say("这一件已经称过")
	weighed.append(i)
	weight += [1.8,.35,.42][i]
	gauge.text = "%.2f kg"%weight
	post.say("已记重量 "+gauge.text+"，纸板需压平")

func compress() -> void:
	if tool(0)!=0 or 0 not in weighed: return post.say("先称重，再拿纸板到压台")
	if pressed: return
	pressed = true
	press_plate.position.y = 1.04
	objects[0].scale.y = .24
	hand._node.scale.y = .24

func bloom(n: Node3D, i: int, memorial: bool) -> void:
	var s := Shaper.quick(31+i)
	s.tube(Vector3.ZERO,Vector3.UP*.58,.07,.04,9,Shaper.WOOD,Color("64825a"),true)
	for j in 9:
		var a := j*2.4
		var at := Vector3(cos(a)*.18,.45+j*.018,sin(a)*.15)
		s.tube(Vector3.UP*.17,at,.009,.009,6,Shaper.PLAIN,Color("5b824b"))
		for k in 5:
			var t := k*TAU/5
			s.ell(at+Vector3(cos(t)*.052,.025,sin(t)*.052),Vector3(.053,.035,.047),7,5,Shaper.CLOTH,Color("eee8dd") if memorial else Color(["e9b4c2","d97c86","f4e0ac"][j%3]))
		s.ell(at+Vector3.UP*.04,Vector3(.025,.017,.025),7,4,Shaper.PLAIN,Color("ccae71"))
	n.add_child(s.build("鲜花"))

func ceremony() -> void:
	for i in 2:
		var n := Node3D.new()
		batch.add_child(n)
		n.name = "纪念花束 "+str(i+1) if kind else "婚礼花束 "+str(i+1)
		n.position = POS[i]
		bloom(n,i,kind==1)
		Carry.text(n,str(i+1),Vector3.UP*.8,.17,Color.WHITE)
		objects.append(n)
		add_handle(n.position,Vector3(.8,1.2,.8),func(): return "拿"+String(n.name) if ready(i) else "",pickup.bind(i))
		var at := Vector3(4.1+i*1.05,1,-7.15) if kind else Vector3(-1.7+i*2.4,0,-7.1)
		u.cub(batch,at+Vector3.UP*.04,Vector3(.5,.08,.5),"c2b5a3",Shaper.WOOD)
		Carry.text(batch,"号位 "+str(i+1),at+Vector3(0,.20,.28),.13,Color.WHITE)
		add_handle(at,Vector3(.85,1.45,.9),func(): return "放到 "+str(i+1)+" 号位" if i not in finished else "",deliver.bind(i))

func deliver(i: int) -> void:
	if i in finished: return
	if tool(0)!=i: return post.say("核对物件和号位，别放错")
	if u.id==1 and (i not in weighed or i==0 and not pressed): return post.say("先过秤，纸板还要压平")
	hand.clear()
	var n: Node3D = objects[i]
	n.position = DROP[i]+Vector3.UP*.18 if u.id==1 else Vector3(4.1+i*1.05,1.1,-7.15) if kind else Vector3(-1.7+i*2.4,.12,-7.1)
	n.show()
	finished.append(i)
	if finished.size()==objects.size(): phase = 99; progress = 0.0

func tick(dt: float) -> void:
	if home and not enter_house(): return
	if phase==99:
		progress += dt
		if progress>=1.1: finish()
		return
	if elder and phase==1:
		var p: Vector3 = batch.to_local(post.player.global_position)
		p.y = 0
		var d: Vector3 = p-elder.position
		if d.length()<4.5 and d.length()>1.0:
			elder.position += d.limit_length(dt*.85)
			elder.pose(atan2(-d.x,-d.z),0,spent*3,false,false,false,true,false,Vector3(0,0,-.85))
	if is_instance_valid(aim_handle):
		if not u.holding(aim_handle):
			aim_handle = null
		else:
			var h := aim_handle
			if tool(0)!=h.get_meta("required"): post.say("先拿正确的清洁工具"); aim_handle = null; return
			var t: float = minf(1.0,h.get_meta("progress")+dt*.5)
			h.set_meta("progress",t)
			h.get_meta("dirt").scale.x = maxf(.02,1-t)
			if t>=1:
				h.get_meta("dirt").hide()
				finished.append(h.get_meta("index"))
				aim_handle = null
	if u.id==0 and not elder and finished.size()==3 and tool(0)<0: finish()

func finish() -> void:
	if over: return
	Orders.settle(post.player.life,String(u.name),service_order,"完成")
	super()

func clear() -> void:
	if not service_order.is_empty() and not service_order.closed: Orders.settle(post.player.life,String(u.name),service_order,"取消")
	if not is_instance_valid(hand): return
	if tool(0)>=0: hand.clear()
	if is_instance_valid(batch): batch.queue_free()
	if house_order and u.hud.atlas.destination==house_order: u.hud.atlas.clear()
	u._held = null
