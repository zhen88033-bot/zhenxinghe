extends "res://脚本/活计.gd"
const Folk := preload("res://脚本/户籍.gd")
const Carry := preload("res://脚本/搬货.gd")
var homes := []
var u
var van
var hand
var port: Node3D
var room: Node3D
var cargo := {}
var boxes := {}
var placed := []
var packed := []
var aboard := []
var heading := ""
var unloading := false
var tags := ["书","餐具"]

func begin() -> void:
	u = post.unit
	van = u.car
	hand = u.hud.freight.carry
	title = "搬家"
	tags = [["书","餐具"],["衣物","被褥"],["相册","茶具"]][(post.today()+post.row().count)%3]
	minutes = 4
	if homes.is_empty(): choose()
	if homes.size()!=2:
		brief = "今天两边住户还没约好"
		return
	port = Carry.handle(van.get_node("车架"),Vector3(-3.08,.38,0),Vector3(.82,2,2.3),rear,transfer)
	navigate()
	brief = step()

func choose() -> void:
	var near := Folk.around(u.world.city,u.door(),1200,"homes")
	var offset: int = (post.today()+post.row().count)%4
	for b in near:
		if b.units.is_empty() or u.world.city.tenants._denied.has(b.at): continue
		if offset>0:
			offset -= 1
			continue
		var at := Folk.doorstep(b,b.units[0])
		if homes and at.distance_to(homes[0].at)<100: continue
		homes.append({at=at,b=b.at,col=b.units[0],floor=mini(2+homes.size(),b.storeys)})
		if homes.size()==2: break

func where() -> Vector3: return van.global_position

func navigate() -> void:
	var h: Dictionary = homes[int(unloading)]
	heading = ("新家" if unloading else "老家")+" · %d楼"%h.floor
	u.hud.atlas.navigate(u.hud.atlas._city+h.at,heading)

func step() -> String:
	return "开蓝货车到"+heading+("，车尾取箱，上楼按标签摆好" if unloading else "，进门打包两箱，分左右装车")

func tick(_dt: float) -> void:
	if homes.size()!=2:
		post._abandon()
		return
	var h: Dictionary = homes[int(unloading)]
	var now: Dictionary = u.world.city.tenants.house
	if not now or now.b.at!=h.b or now.col!=h.col or now.floor!=h.floor or not now.room: return
	arrange(now.room)

func arrange(home: Node3D) -> void:
	if is_instance_valid(room) and room==home: return
	room = home
	boxes.clear()
	for i in 2:
		if not unloading and (i in aboard or held()==i): continue
		var node := Node3D.new()
		room.entry.add_child(node)
		node.position = Vector3(.42 if i else -.42,0,-.45)
		boxes[i] = node
		if unloading and not i in placed:
			var s := Shaper.quick()
			s.box(-.25,0,-.2,.25,.01,.2,Shaper.PAINT,Color("efa947"))
			node.add_child(s.build("落位"))
			Carry.text(node,tags[i],Vector3.UP*.25,.12,Color.WHITE)
		else: node.add_child(Carry.carton(tags[i] if i in packed else "待封箱"))
		Carry.handle(node,Vector3.ZERO,Vector3(.52,.65,.46),words.bind(i),touch.bind(i))

func held() -> int: return hand.held.get("slot",-1) if hand.held.get("kind")=="搬家" else -1

func words(i: int) -> String:
	if unloading: return "" if i in placed else "摆放"+tags[i]
	return "抱起"+tags[i] if i in packed else "打包"+tags[i]

func take(i: int) -> bool:
	var why: String = hand.take({kind="搬家",slot=i,title=tags[i],tag=tags[i],down_words="放回原处",down=put_back})
	if why: post.say(why)
	return why==""

func put_back() -> void:
	var i := held()
	if i<0: return
	hand.clear()
	if unloading: load_box(i)
	else: rebuild()

func rebuild() -> void:
	for n in boxes.values():
		if is_instance_valid(n): n.queue_free()
	boxes.clear()
	room = null

func touch(i: int) -> void:
	if over: return
	if unloading:
		if held()!=i:
			post.say("这儿摆"+tags[i])
			return
		hand.clear()
		placed.append(i)
		for old in boxes[i].get_children():
			if not old is StaticBody3D: old.queue_free()
		boxes[i].add_child(Carry.carton(tags[i]))
		if placed.size()==2:
			for n in boxes.values():
				for child in n.get_children():
					if child is StaticBody3D: child.queue_free()
			boxes.clear()
			finish()
	elif not i in packed:
		packed.append(i)
		rebuild()
	elif take(i): rebuild()

func rear() -> String:
	if unloading: return "从车尾卸货" if aboard else ""
	return "装车 · 限高一层，靠左或靠右站"

func load_box(i: int) -> void:
	aboard.append(i)
	cargo[i] = Carry.carton(tags[i])
	van.get_node("车架").add_child(cargo[i])
	cargo[i].position = Vector3(-3.02,.9,.48 if i else -.48)

func transfer() -> void:
	if over or absf(van.speed)>.25: return
	var at := Vector2(van.position.x,van.position.z)
	if at.distance_to(homes[int(unloading)].at)>50:
		post.say("先把车停到单元门附近")
		return
	if unloading:
		if aboard and take(aboard.back()):
			var i: int = aboard.pop_back()
			cargo[i].queue_free()
			cargo.erase(i)
		return
	var i := held()
	if i<0:
		post.say(step())
		return
	var side := signf(van.to_local(post.player.global_position).z)
	if cargo and side*cargo.values()[0].position.z>=0:
		post.say("这边再摞就超高了，换到另一边")
		return
	hand.clear()
	load_box(i)
	cargo[i].position.z = .48*(1 if side>=0 else -1)
	if aboard.size()==2:
		unloading = true
		rebuild()
		navigate()
		post.say(step(),7)

func clear() -> void:
	if held()>=0: hand.clear()
	if is_instance_valid(port): port.queue_free()
	for c in cargo.values(): c.queue_free()
	rebuild()
	if heading and u.hud.atlas.destination==heading: u.hud.atlas.clear()
