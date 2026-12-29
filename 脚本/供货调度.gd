extends Node3D
## 统一供货实际货物交接。坐标统一为 Travel.where 的村庄坐标；车辆沿街上车道移动。
const Book := preload("res://脚本/供货链账.gd")
const Truck := preload("res://脚本/货运车.gd")
const Carry := preload("res://脚本/搬货.gd")
const Finder := preload("res://脚本/探路.gd")
const Actor := preload("res://脚本/旅人.gd")
const MAX_ACTIVE := 2
const OFFSCREEN := 420.0
const RURAL_GATE := Vector3(102,0,-185.6)
var world: Travel
var player: Player
var hud
var street
var yard
var driver_business
var city_origin := Vector3.ZERO
var planner: Node
var stations := {}
var active := {}
var plans := {}
var retry := {}
var auto := true
var delay := 0.0
var label_delay := 0.0
var search_cursor := 0
var milk_offer_time := 0.0
var milk_offer_present := false

func setup(logistics) -> void:
	world = logistics.world
	player = world.player
	hud = logistics.hud
	street = logistics.street
	yard = logistics.depot
	city_origin = Vector3(hud.atlas._city.x,0,hud.atlas._city.y)
	name = "真实供货调度"
	world.add_child(self)
	position = -world.origin()
	process_physics_priority = 23
	planner = Truck.new()
	add_child(planner)
	planner.prepare(world,hud)
	make_sites()
	player.life.restored.connect(reset)

func now() -> int: return world.day_night.date*24+floori(world.day_night.hour)
func flat(v: Vector3) -> Vector2: return Vector2(v.x,v.z)
func here() -> Vector3: return world.where()
func say(words: String) -> void: hud.say(words,4.0)
func urban(local: Vector3) -> Vector3: return city_origin+local

func unit(title: String) -> Node3D:
	for u in world.city.units:
		if String(u.name)==title: return u
	return null

func make_sites() -> void:
	# 场部称重/装货硬地旁；三种货独立挂牌，共用农场实际出入口及公路。
	for spec in [["farm_veg",Vector3(192.0,.06,-196.0)],["farm_wool",Vector3(192.0,.06,-198.7)],["farm_fish",Vector3(192.0,.06,-201.4)]]:
		var out := [Vector3(195,.07,-192),Vector3(195,.06,-188),Vector3(190,.07,-185.6),Vector3(102,.06,-185.6)]
		make_site(spec[0],spec[1],RURAL_GATE,PI/2,out,[])
	for id in ["c1","c2","c3","c4","c5","c7","c9","c6","c10"]:
		var u := unit(Book.SITES[id])
		if u:
			var gate: Vector3 = u.transform*u.gate
			# C1 发货交接架位于厂门外侧公共装卸边缘，而非门柱背后的封闭厂区。
			# 厂内真实叉车入库仍是原统一货账；司机不需要穿越关闭的厂门或门卫碰撞。
			var rack:=Vector3(-5.3,.12,2.65) if id in ["c1","c6","c10"] else Vector3(-5.3,.12,-3.0)
			make_site(id,urban(u.transform*rack),urban(gate),u.rotation.y,[],[])
	var hub_point: Vector3 = yard.transform*Vector3(-27.3,.14,-13.3)
	var hub_gate: Vector3 = yard.transform*Vector3(0,.14,3)
	var hub_out: Array = [Vector3(-23,.14,-13.3),Vector3(-15,.14,-8.0),Vector3(-4,.14,-5.0),Vector3(-3,.14,1.5)].map(func(p): return urban(yard.transform*p))
	var hub_in: Array = [Vector3(3,.14,1.5),Vector3(2,.14,-6),Vector3(-12,.14,-8),Vector3(-23,.14,-13.3)].map(func(p): return urban(yard.transform*p))
	make_site("hub",urban(hub_point),urban(hub_gate),yard.rotation.y,hub_out,hub_in)
	for pair in [["f1","光明农产品批发市场"],["f2","东篱菜摊"],["f3","星华便利夜柜"],["f4","云裳专柜"]]:
		var u := unit(pair[1])
		if not u: continue
		var gate: Vector3 = u.transform*u.gate
		var p: Vector3 = u.transform*Vector3(3.5,.12,1.9)
		if pair[0]=="f3" and street.sites.entries.has("便利店"):
			gate=street.sites.entries["便利店"]
			p=gate+street.rooms["便利店"].basis.x*2.8+Vector3.UP*.10
		if pair[0]=="f4" and street.sites.entries.has("商场"):
			gate=street.sites.entries["商场"]
			p=gate+street.rooms["商场"].basis.x*3.4+Vector3.UP*.10
		make_site(pair[0],urban(p),urban(gate),u.rotation.y,[],[])
	if street.rooms.has("饭店"):
		var house: Node3D = street.rooms["饭店"]
		var gate: Vector3 = street.sites.entries["饭店"]
		make_site("h",urban(gate+house.basis.x*2.8+Vector3.UP*.10),urban(gate),house.rotation.y,[],[])
	for spec in [["e1","春晖新居工地",Vector3(-19,0,-5.5)],["e3","春晖装修队",Vector3(24,0,-13)]]:
		var u := unit(spec[1])
		if u:
			make_site(spec[0],urban(u.transform*(spec[2]+Vector3(1.5,.10,0))),urban(u.transform*u.gate),u.rotation.y,[],[])
	for row in world.city.schools.sites:
		if row.name=="桃李实验小学":
			make_site("p",urban(row.at*Vector3(6.6,.08,-7)),urban(row.at*Vector3(0,0,3)),row.at.basis.get_euler().y,[],[])
			break
	var park: Transform3D = preload("res://脚本/公用园.gd").SITE
	make_site("d3",urban(park*Vector3(-12,.06,-5.5)),urban(park*Vector3(0,0,3)),park.basis.get_euler().y,[],[])

func make_site(id: String,p: Vector3,gate: Vector3,yaw: float,out: Array,inside: Array) -> void:
	var node := Node3D.new()
	node.name = Book.SITES[id]+"供货收发台"
	add_child(node)
	node.position = p
	node.rotation.y = yaw
	var s := Shaper.quick(193)
	var steel := Color("477482")
	var wood := Color("b7a37d")
	# 小托架贴边，不占通道；分开储量样件与待核面单位置。
	s.solid_box(-.90,0,-.48,.90,.11,.49,Shaper.PLAIN,steel)
	s.solid_box(-.90,.43,-.48,.90,.52,.49,Shaper.METAL,steel)
	for x in [-.83,.83]:
		for z in [-.40,.40]: s.solid_box(x-.04,.0,z-.04,x+.04,1.72,z+.04,Shaper.METAL,steel)
	s.box(-.90,1.70,-.49,.90,2.17,-.42,Shaper.PLAIN,Color("213d51"))
	s.box(-.87,.54,-.40,.87,.57,.39,Shaper.PLAIN,wood)
	var mesh := s.build("收发托架")
	mesh.visibility_range_end=180
	node.add_child(mesh)
	Carry.text(node,"供货收发 · "+Book.SITES[id],Vector3(0,1.94,-.39),.115,Color.WHITE,0.0,60)
	var label := Carry.text(node,"",Vector3(0,1.40,-.36),.105,Color("183f50"),0.0,40)
	var inventory := Node3D.new()
	node.add_child(inventory)
	inventory.position = Vector3(-.42,.57,0)
	for i in 2:
		var box := Carry.carton("在库",Color("234e67"))
		inventory.add_child(box)
		box.position = Vector3(0,i*.31,0)
	Carry.handle(node,Vector3(.40,.51,.15),Vector3(.9,1.1,.70),func(): return prompt(id),func(): accept_at(id))
	stations[id] = {node=node,point=p,gate=gate,out=out,inside=inside,label=label,inventory=inventory}
	if hud.atlas: hud.atlas.places[Book.SITES[id]+"·供货收发"] = flat(p)

## 只读调度反馈：库存、未完成真实运单与路线状态分开，不能把在途当可领新货。
func dispatch_state(leg: String) -> Dictionary:
	if not Book.LEGS.has(leg): return {}
	var l: Array=Book.LEGS[leg]
	var stock:=Book.available(player.life,l[0],l[2])
	var qty:=mini(Book.dispatchable(player.life,leg),l[4])
	var pending:=0
	var queued:=0
	var blocked:=""
	for row in Book.shipments(player.life):
		if row.leg!=leg or row.stage not in ["reserved","loaded","transit","arrived"]:continue
		pending+=row.qty
		queued+=1
		if active.has(row.id) and active[row.id].phase in ["卸货受阻","装货受阻"]:blocked=active[row.id].phase
	var reason:="现货待派"
	if not blocked.is_empty():reason=blocked
	elif queued>0:reason="原运单待完成"
	elif qty<l[3]:reason="缺货"
	elif active.size()>=MAX_ACTIVE or site_busy(leg):reason="车辆/站点忙"
	elif retry.get(leg,-1)>now():reason="路线待重试"
	elif not stations.has(l[0]) or not stations.has(l[1]):reason="站点未接入"
	return {"stock":stock,"qty":qty,"pending":pending,"orders":queued,"reason":reason,"claimable":qty if reason=="现货待派" else 0}

func update_labels() -> void:
	for id in stations:
		var lines: PackedStringArray = []
		var qty := 0
		for sku in Book.GOODS:
			var q := Book.available(player.life,id,sku)
			if q>0:
				lines.append("%s %d%s"%[Book.GOODS[sku][0],q,Book.GOODS[sku][1]])
				qty += q
		for j in active.values():
			var l: Array = Book.LEGS[j.leg]
			if id==l[0] or id==l[1]: lines.append("#%d %s"%[j.id,j.phase])
		if id in ["c1","hub"]:
			var state:=dispatch_state("milk_out" if id=="c1" else "milk_shop")
			lines.insert(0,"乳品 %s · 源库%d箱 / 在单%d箱"%[state.reason,state.stock,state.pending])
		if id=="f3" and Book.available(player.life,id,"milk_box")==0:
			var state:=dispatch_state("milk_shop")
			lines.insert(0,"乳品待到货 · 在单%d箱"%state.pending)
		stations[id].label.text = "暂无在库货" if lines.is_empty() else "\n".join(lines.slice(0,4))
		stations[id].inventory.visible = qty>0

func prompt(id: String) -> String:
	for j in active.values():
		if j.phase=="待验收" and Book.LEGS[j.leg][1]==id: return "验收货单 #%d（真实到货）"%j.id
		if j.phase=="玩家搬运" and Book.LEGS[j.leg][1]==id: return "放下并验收货单 #%d"%j.id
	for leg in Book.LEGS:
		var l: Array = Book.LEGS[leg]
		if l[0]==id and l[5]!="external" and Book.dispatchable(player.life,leg)>=l[3]: return "申请装运现有货物"
	return ""

func accept_at(id: String) -> bool:
	if not stations.has(id) or here().distance_to(stations[id].point)>3.4 or player.locked or player.riding or player.flying: return false
	for j in active.values():
		if j.phase=="待验收" and Book.LEGS[j.leg][1]==id: return accept_job(j,id)
		if j.phase=="玩家搬运" and Book.LEGS[j.leg][1]==id:
			if unload_to_rack(j): return accept_job(j,id)
			return false
	for leg in Book.LEGS:
		var l: Array=Book.LEGS[leg]
		if l[0]==id and l[5]!="external" and Book.dispatchable(player.life,leg)>=l[3]: return start(leg)
	return false

func route_for(leg: String) -> Dictionary:
	if plans.has(leg): return plans[leg]
	if not Book.LEGS.has(leg): return {}
	var l: Array=Book.LEGS[leg]
	if l[5]=="external" or not stations.has(l[0]) or not stations.has(l[1]): return {}
	var a: Dictionary=stations[l[0]]
	var b: Dictionary=stations[l[1]]
	var p: Dictionary=planner.supply_plan(flat(a.gate),flat(b.gate),l[5]=="rural",a.out,b.inside)
	if not p.is_empty(): plans[leg]=p
	return p

func site_busy(leg: String) -> bool:
	var l: Array=Book.LEGS[leg]
	for j in active.values():
		var old: Array=Book.LEGS[j.leg]
		if old[0] in [l[0],l[1]] or old[1] in [l[0],l[1]]: return true
	return false

## 没货不生成车、错腿不抢专属司机、路未通不扣库存。
func start(leg: String) -> bool:
	if not Book.LEGS.has(leg) or active.size()>=MAX_ACTIVE or site_busy(leg): return false
	var l: Array=Book.LEGS[leg]
	if l[5]=="external": return false
	if leg in ["milk_out","milk_shop"] and dispatch_state(leg).claimable<l[3]: return false
	var qty := mini(Book.dispatchable(player.life,leg),l[4])
	if qty<l[3]: return false
	var plan := route_for(leg)
	if plan.is_empty():
		retry[leg]=now()+1
		return false
	var event := "供货调度:%s:%d"%[leg,Book.data(player.life).get("next",1)]
	var id := Book.reserve(player.life,leg,qty,event,now())
	if id<0: return false
	if not restore_job(Book.get_shipment(player.life,id).merged({id=id}),plan):
		Book.cancel(player.life,id,now())
		return false
	return true

func parcel(row: Dictionary) -> Node3D:
	var l: Array=Book.LEGS[row.leg]
	var sku: String=l[2]
	var cargo := Node3D.new()
	cargo.name = "实物货单#%d"%row.id
	var tone := Color("37647c")
	if sku in ["veg","fish"]: tone=Color("378351")
	elif sku in ["wool","clothes"]: tone=Color("8a497c")
	elif sku in ["block","furniture"]: tone=Color("876349")
	if sku in ["round_bar","rebar"]:
		var bundle := Shaper.quick()
		var steel := Color("839aa9") if sku=="round_bar" else Color("66544d")
		for layer in 3:
			for k in 5-layer:
				var y := .06+layer*.105
				var z := (k+.5*layer-2)*.12
				bundle.tube(Vector3(-.72,y,z),Vector3(.72,y,z),.058,.058,10,Shaper.METAL,steel,true)
				if sku=="rebar":
					for n in 14:
						var x := -.68+.1*n
						bundle.tube(Vector3(x,y,z),Vector3(x+.014,y,z),.063,.063,8,Shaper.METAL,steel.lightened(.18))
		for x in [-.45,.45]:
			bundle.box(x-.035,0,-.31,x+.035,.34,.31,Shaper.METAL,Color("eca437"))
		cargo.add_child(bundle.build(Book.GOODS[sku][0]))
		Carry.text(cargo,Book.GOODS[sku][0],Vector3(0,.46,.1),.14,tone,0.0,25)
	else:
		for i in 2:
			var c := Carry.carton(Book.GOODS[sku][0],tone)
			cargo.add_child(c)
			c.position = Vector3(0,i*.32,0)
	cargo.scale = Vector3(.86,.86,.86)
	for side: float in [-1,1]:
		Carry.text(cargo,"#%d · %d%s"%[row.id,row.qty,Book.GOODS[sku][1]],Vector3(0,.78,side*.18),.16,tone,0.0 if side>0 else PI,25)
	return cargo

func rack_front(id: String) -> Vector3:
	return stations[id].node.transform*Vector3(.40,0,1.10)

func worker_at(j: Dictionary, at: Vector3) -> void:
	if j.worker.get_parent()!=self: j.worker.reparent(self,false)
	j.worker.position=at
	j.worker.show()

func restore_job(row: Dictionary,plan: Dictionary) -> bool:
	if plan.is_empty() or active.has(row.id) or active.size()>=MAX_ACTIVE: return false
	var l: Array=Book.LEGS[row.leg]
	var t := Truck.new()
	add_child(t)
	t.prepare(world,hud)
	if not t.supply_spawn(plan):
		t.queue_free()
		return false
	var cargo := parcel(row)
	add_child(cargo)
	var person := Actor.new()
	person.grown("物流员",false,874+row.id,35,false)
	add_child(person)
	var j := {id=row.id,leg=row.leg,truck=t,cargo=cargo,worker=person,plan=plan,phase="等装车",timer=0.0,path=[],cursor=0,finder=null,goal=Vector3.ZERO,pose=0.0,labels=[],drop=null,manual=null,reroute=0.0,load_failures=0,loader=null,waypoints=[]}
	active[row.id]=j
	j.manual=Carry.handle(person,Vector3(0,0,-.22),Vector3(.9,1.8,.9),func(): return cargo_prompt(j),func(): take_from_worker(j))
	if row.leg=="milk_out":
		j.loader=Carry.handle(t.ride,Vector3(t.ride.wide+.9,0,t.ride.half+.6),Vector3(1.2,1.6,1.2),func():return "把手中的乳品货单装上这辆货车" if j.phase=="玩家装货" else "",func():load_at_truck(j))
		j.loader.collision_layer=0
	j.drop=Carry.handle(self,Vector3.ZERO,Vector3(.2,.2,.2),func(): return "把供货货单还给货员",func(): return_to_worker(j))
	j.drop.collision_layer=0
	if row.stage in ["reserved","loaded"]:
		t.supply_hold()
		var at: Vector3=stations[l[0]].point
		cargo.position = at+Vector3(0,.57,0)
		worker_at(j,rack_front(l[0]))
	elif row.stage=="transit":
		load_visual(j)
		j.phase="在途"
		t.supply_resume()
		catch_up(j,row)
	elif row.stage=="arrived":
		# 此状态只来自实物已抵收发台的历史事件，读档保持当时待签收的位置，不重搬一次。
		t.supply_resume()
		t.supply_advance(plan.route.goal)
		t.supply_hold()
		worker_at(j,rack_front(l[1]))
		j.cargo.position=stations[l[1]].point+Vector3(0,.57,0)
		j.phase="待验收"
	else:
		clear_job(j)
		return false
	return true

func cargo_on_worker(j: Dictionary) -> void:
	j.cargo.reparent(j.worker,false)
	j.cargo.position=Vector3(0,.83,-.52)
	j.cargo.rotation=Vector3.ZERO
	j.cargo.show()

func load_visual(j: Dictionary) -> void:
	var t = j.truck
	j.cargo.reparent(t.ride,false)
	j.cargo.position=Vector3(0,.75,1.9)
	j.cargo.rotation=Vector3.ZERO
	j.worker.reparent(t.ride,false)
	j.worker.position=Vector3(-.4,.67,-1.6)
	j.worker.hide()
	var row := Book.get_shipment(player.life,j.id)
	var l: Array=Book.LEGS[j.leg]
	for side in [-1,1]:
		j.labels.append(Carry.text(t.ride,"供货 #%d · %s %d%s"%[j.id,Book.GOODS[l[2]][0],row.qty,Book.GOODS[l[2]][1]],Vector3(side*1.07,1.75,.8),.19,Color("154e66"),side*PI/2,110))
		if is_instance_valid(driver_business):
			var carrier:String=driver_business.carrier_name(j.id)
			if not carrier.is_empty():j.labels.append(Carry.text(t.ride,carrier,Vector3(side*1.07,2.04,.8),.18,Color("315f5d"),side*PI/2,110))

func truck_rear(j: Dictionary) -> Vector3:
	var t = j.truck
	return t.ride.transform*Vector3(t.ride.wide+.9,0,t.ride.half+.6)

## Factory entrance and the nearest drivable 18m street are 307m apart.
## These intermediate sidewalk/estate-gap points come from the baked C1 city collision footprint;
## each segment is independently routed by Finder and physically walked, never a straight-line jump.
const C1_WALK := [Vector2(7244,-2520),Vector2(7204,-2508),Vector2(7164,-2475),Vector2(7124,-2435),Vector2(7084,-2395),Vector2(7050,-2366),Vector2(7030,-2356)]

func find_segment(j: Dictionary,to: Vector3) -> void:
	j.goal=to
	j.path=[]
	j.cursor=0
	j.finder=Finder.new(world.city,player)
	j.finder.start(j.worker.position-world._city_at,to-world._city_at)

func begin_path(j: Dictionary,to: Vector3,phase: String,rural:=false) -> void:
	j.phase=phase
	j.goal=to
	j.path=[]
	j.cursor=0
	j.timer=0.0
	j.waypoints=[]
	if rural:
		# 场部门前硬地连接真实农场路；不穿过砖房与原三轮车。
		j.path=[Vector3(193.5,.06,-194.0),to]
		j.finder=null
	else:
		# Only the actual C1 factory and its known curb use these surveyed walking gates.
		# On a restored/alternate map or a relocated stop use the normal obstacle-aware path.
		var curb:=flat(to-world._city_at)
		var gate:=flat(stations.c1.gate-world._city_at) if stations.has("c1") else Vector2.INF
		if j.leg=="milk_out" and phase=="实际装货" and gate.distance_to(Vector2(7262,-2525))<25 and curb.distance_to(Vector2(7008,-2353))<45:
			var at:=flat(j.worker.position-world._city_at)
			var nearest:=0
			var dist:=at.distance_to(C1_WALK[0])
			for i in range(1,C1_WALK.size()):
				var d:=at.distance_to(C1_WALK[i])
				if d<dist:dist=d;nearest=i
			if at.distance_to(curb)>dist:
				for i in range(nearest,C1_WALK.size()):
					var v:Vector2=C1_WALK[i]
					if at.distance_to(v)>1.0:j.waypoints.append(world._city_at+Vector3(v.x,0,v.y))
		j.waypoints.append(to)
		find_segment(j,j.waypoints.pop_front())

func segment_done(j: Dictionary) -> int:
	if j.waypoints.is_empty():return 1
	find_segment(j,j.waypoints.pop_front())
	return 0

func path_tick(j: Dictionary,dt: float) -> int:
	if j.finder:
		if not j.finder.work(2.0): return 0
		var f = j.finder
		j.finder=null
		if f.short or f.path.is_empty():
			if OS.has_environment("DREAM_TEST") and j.leg=="milk_out":print("奶链寻路不通 ",j.phase," from ",j.worker.position," goal ",j.goal)
			return -1
		for p in f.path: j.path.append(p+world._city_at)
		if flat(j.path[-1]).distance_to(flat(j.goal))>1.4:
			if OS.has_environment("DREAM_TEST") and j.leg=="milk_out":print("奶链目标不可达 ",j.phase," path end ",j.path[-1]," goal ",j.goal)
			return -1
		j.path.append(j.goal)
	if j.cursor>=j.path.size(): return segment_done(j)
	var target: Vector3=j.path[j.cursor]
	var at: Vector3=j.worker.position
	var d := Vector3(target.x-at.x,0,target.z-at.z)
	if d.length()<.22:
		j.cursor+=1
		return segment_done(j) if j.cursor>=j.path.size() else 0
	var dir := d.normalized()
	var step := dir*minf(dt*1.8,d.length())
	if here().distance_to(at+step)<.70 and here().distance_to(at+step)<here().distance_to(at): return 0
	# 进入玩家当前可见范围时，重新检查真实碰撞，先前远处的寻路不穿过新加载的墙。
	if here().distance_to(at)<130:
		var chest := to_global(at+Vector3.UP*.85)
		var ray := PhysicsRayQueryParameters3D.create(chest,chest+dir*maxf(.5,step.length()+.25),1,[player.get_rid()])
		var wall := player.get_world_3d().direct_space_state.intersect_ray(ray)
		if not wall.is_empty():
			j.reroute+=dt
			if j.reroute>2.0:
				if OS.has_environment("DREAM_TEST") and j.leg=="milk_out":print("奶链实碰撞阻塞 ",j.phase," at ",j.worker.position," hit ",wall.collider.name," goal ",j.goal)
				j.reroute=0.0
				return -1
			return 0
	j.reroute=0.0
	j.worker.position += step
	if here().distance_to(j.worker.position)<180:
		var p: Vector3=to_global(j.worker.position)
		var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.5,p+Vector3.DOWN*2.2,1))
		if not hit.is_empty(): j.worker.position.y = to_local(hit.position).y
	j.pose+=dt*5.0
	if j.worker.is_node_ready():
		j.worker.pose(atan2(-dir.x,-dir.z),0,j.pose,false,false,false,false,false,Vector3(0,0,-1.8))
		if j.cargo.get_parent()==j.worker:
			for i in 2: j.worker.reach(i,Vector3((i*2-1)*.22,1.02,-.45))
	return 0

func catch_up(j: Dictionary,row: Dictionary) -> void:
	if now()<row.created or here().distance_to(j.truck.ride.position)<OFFSCREEN: return
	var r: Dictionary=j.plan.route
	var duration := maxi(1,row.due-row.created)
	var f := clampf(float(now()-row.created)/duration,0,1)
	var dest: Vector3=stations[Book.LEGS[j.leg][1]].point
	var final := 480.0 if here().distance_to(dest)<500.0 else 70.0
	var want := lerpf(r.stop,maxf(r.stop,r.goal-final),f)
	while want>j.truck.at+150.0 and here().distance_to(j.truck._sample(r,want))<320.0: want-=150.0
	if want>j.truck.at+100.0 and here().distance_to(j.truck._sample(r,want))>320.0: j.truck.supply_advance(want)

func begin_unload(j: Dictionary) -> void:
	var l: Array=Book.LEGS[j.leg]
	var t = j.truck
	t.supply_hold()
	worker_at(j,truck_rear(j))
	cargo_on_worker(j)
	for label in j.labels: if is_instance_valid(label): label.queue_free()
	j.labels=[]
	begin_path(j,rack_front(l[1]),"搬入收发点")

func cargo_prompt(j: Dictionary) -> String:
	if is_instance_valid(player.spare):return ""
	if j.phase in ["搬入收发点","卸货受阻"]:return "接过实物货单 #%d 亲自搬到收发点"%j.id
	if j.leg=="milk_out" and j.phase in ["实际装货","装货受阻"]:return "接过乳品货单 #%d 亲自搬到货车尾"%j.id
	return ""

func take_from_worker(j: Dictionary) -> bool:
	if cargo_prompt(j).is_empty() or player.held or player.locked or player.riding or player.flying or player.baby: return false
	var loading:bool=j.phase in ["实际装货","装货受阻"]
	if here().distance_to(j.worker.position)>2.5 or j.cargo.get_parent()!=j.worker: return false
	j.cargo.reparent(player.cam,false)
	j.cargo.position=Vector3(0,-.59,-.66)
	j.cargo.rotation=Vector3.ZERO
	j.phase="玩家装货" if loading else "玩家搬运"
	j.finder=null
	j.path=[]
	player.spare=j.drop
	if loading:say("把同一张乳品货单搬到停在街边的供货车尾。")
	else:say("把这张货单亲自搬到 "+Book.SITES[Book.LEGS[j.leg][1]]+" 供货收发台验收。")
	return true

func return_to_worker(j: Dictionary) -> void:
	if j.phase not in ["玩家搬运","玩家装货"]: return
	var loading:bool=j.phase=="玩家装货"
	if player.spare==j.drop: player.spare=null
	cargo_on_worker(j)
	if loading:begin_path(j,truck_rear(j),"实际装货")
	else:begin_path(j,rack_front(Book.LEGS[j.leg][1]),"搬入收发点")

func depart_loaded(j: Dictionary) -> bool:
	var row:=Book.get_shipment(player.life,j.id)
	if row.stage=="reserved" and not Book.loaded(player.life,j.id):fail_before_depart(j);return false
	if not Book.depart(player.life,j.id,now(),now()+maxi(1,ceili(j.plan.meters/28000.0))):fail_before_depart(j);return false
	load_visual(j)
	j.phase="在途"
	j.timer=0.0
	j.truck.supply_resume()
	return true

func load_at_truck(j: Dictionary) -> bool:
	if j.phase!="玩家装货" or player.spare!=j.drop or player.riding or player.flying or player.locked:return false
	if here().distance_to(truck_rear(j))>3.4 or j.cargo.get_parent()!=player.cam:return false
	player.spare=null
	return depart_loaded(j)

func unload_to_rack(j: Dictionary) -> bool:
	var l: Array=Book.LEGS[j.leg]
	var row:=Book.get_shipment(player.life,j.id)
	# 车停在路边不算到站：最后一段实际人行搬运完成，货在正确架上才确认到货。
	var physical: Vector3=here() if j.phase=="玩家搬运" else j.worker.position
	if physical.distance_to(stations[l[1]].point)>3.4: return false
	if j.phase=="玩家搬运" and player.spare==j.drop: player.spare=null
	j.cargo.reparent(self,false)
	j.cargo.position=stations[l[1]].point+Vector3(0,.57,0)
	j.cargo.rotation=Vector3.ZERO
	if row.stage=="transit" and not Book.arrive(player.life,j.id,l[1],now(),true):
		cargo_on_worker(j)
		j.phase="卸货受阻"
		j.timer=0.0
		return false
	j.phase="待验收"
	j.timer=0.0
	return true

func accept_job(j: Dictionary,id: String) -> bool:
	if j.phase!="待验收" or Book.LEGS[j.leg][1]!=id: return false
	if j.cargo.position.distance_to(stations[id].point+Vector3(0,.57,0))>1.5: return false
	if not Book.accept(player.life,j.id,id,now()): return false
	if is_instance_valid(driver_business):driver_business.accepted(j.id)
	j.phase="签收完成"
	j.timer=0.0
	if here().distance_to(stations[id].point)<35: say("供货 #%d 已实际验收入库 · %s"%[j.id,Book.SITES[id]])
	return true

func clear_job(j: Dictionary) -> void:
	active.erase(j.id)
	if player.spare==j.drop: player.spare=null
	if is_instance_valid(j.drop): j.drop.queue_free()
	if is_instance_valid(j.loader): j.loader.queue_free()
	if is_instance_valid(j.cargo): j.cargo.queue_free()
	if is_instance_valid(j.worker): j.worker.queue_free()
	if is_instance_valid(j.truck):
		j.truck._drop()
		j.truck.queue_free()

func fail_before_depart(j: Dictionary) -> void:
	# 装运失败仍未发车，原始库存完整退回，不把路阻当作供货完成。
	Book.cancel(player.life,j.id,now())
	if is_instance_valid(driver_business):driver_business.cancelled(j.id)
	retry[j.leg]=now()+1
	clear_job(j)

func tick_job(j: Dictionary,dt: float) -> void:
	var l: Array=Book.LEGS[j.leg]
	var row:=Book.get_shipment(player.life,j.id)
	if row.is_empty(): clear_job(j);return
	j.timer+=dt
	j.manual.collision_layer=2 if not cargo_prompt(j).is_empty() else 0
	if is_instance_valid(j.loader):j.loader.collision_layer=2 if j.phase=="玩家装货" else 0
	match j.phase:
		"等装车":
			if j.timer>=2.0:
				cargo_on_worker(j)
				begin_path(j,truck_rear(j),"实际装货",l[5]=="rural")
		"实际装货":
			var done := path_tick(j,dt)
			if done<0:
				# C1 requires a long industrial footpath to a connected street. Try the same real cargo again,
				# or let the player walk it to the truck. Other legacy routes keep their existing cancellation.
				if j.leg!="milk_out" or j.load_failures>=3:fail_before_depart(j);return
				j.load_failures+=1
				j.phase="装货受阻";j.timer=0.0;return
			if done!=1: return
			depart_loaded(j)
		"装货受阻":
			if j.timer>=12:begin_path(j,truck_rear(j),"实际装货")
		"玩家装货":
			if player.spare!=j.drop or player.locked or player.flying or player.riding:return_to_worker(j)
		"在途":
			if j.truck.arrived:
				if absf(j.truck.at-j.plan.route.goal)>8.0: return
				begin_unload(j)
			elif j.timer>=1.0:
				catch_up(j,row)
				j.timer=0.0
		"搬入收发点":
			var done := path_tick(j,dt)
			if done<0:
				j.phase="卸货受阻"
				j.timer=0.0
				return
			if done==1: unload_to_rack(j)
		"玩家搬运":
			if player.spare!=j.drop or player.locked or player.flying: return_to_worker(j)
		"卸货受阻":
			if j.timer>=12: begin_path(j,rack_front(l[1]),"搬入收发点")
		"待验收":
			if j.timer>=(12.0 if here().distance_to(stations[l[1]].point)<30 else 4.0): accept_job(j,l[1])
		"签收完成":
			if j.timer>4.0: clear_job(j)

func reset() -> void:
	for j in active.values(): clear_job(j)
	delay=0.0
	plans.clear()
	retry.clear()

func _physics_process(dt: float) -> void:
	if not world or world.dream.state!=Dream.AWAKE: return
	if position!=-world.origin(): position=-world.origin()
	for j in active.values(): tick_job(j,dt)
	label_delay+=dt
	if label_delay>=1.0:
		update_labels()
		label_delay=0.0
	var offer_here:bool=is_instance_valid(driver_business) and driver_business.present() and driver_business.owns() and driver_business.rank()>=1
	if offer_here and not milk_offer_present:milk_offer_time=9.0
	milk_offer_present=offer_here
	milk_offer_time=maxf(0,milk_offer_time-dt) if offer_here else 0.0
	if not auto or active.size()>=MAX_ACTIVE or not player.life.data.enabled: return
	delay-=dt
	if delay>0: return
	delay=3.0
	for row in Book.shipments(player.life):
		if row.stage in ["reserved","loaded","transit","arrived"] and Book.LEGS[row.leg][5]!="external" and not active.has(row.id) and not site_busy(row.leg):
			var resume := route_for(row.leg)
			if not resume.is_empty(): restore_job(row,resume);return
	var keys: Array=Book.LEGS.keys()
	for offset in keys.size():
		var i := (search_cursor+offset)%keys.size()
		var leg: String=keys[i]
		if retry.get(leg,-1)>now(): continue
		# At the physical counter a qualified carrier can claim the real milk freight before automatic dispatch.
		if leg in ["milk_out","milk_shop"] and milk_offer_time>0:continue
		if start(leg):
			search_cursor=i+1
			return