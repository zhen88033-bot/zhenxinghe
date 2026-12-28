extends RefCounted
## F1 原实体三轮配送的真实批次；已发运的原单不会因离岗/读档退回原料。
const Supply := preload("res://脚本/供货链账.gd")
const Carry := preload("res://脚本/搬货.gd")
const Freight := preload("res://脚本/货运车.gd")
var unit
var player_id := -1
var npc_id := -1
var truck
var load: MeshInstance3D
var worker: Node3D
var carried: MeshInstance3D
var step := ""
var timer := 0.0
var stride := 0.0
var last := 0.0
var source_pos := Vector3.ZERO
var note: Label3D
func setup(u) -> void:
	unit=u
	note=unit._word("农场实货待发",Vector3(-4.0,2.25,1.65),.12)
	note.outline_size=5
func now() -> int:return unit.world.day_night.date*24+floori(unit.world.day_night.hour)
func room() -> int:
	var life=unit.player.life
	var incoming:=0
	for q in Supply.shipments(life):
		if q.leg=="veg_market" and q.stage in ["reserved","loaded","transit","arrived"]:incoming+=q.qty
	return maxi(0,96-Supply.available(life,"f2","veg")-incoming)
func available() -> int:return mini(24,mini(room(),Supply.available(unit.player.life,"f1","veg")))
func record() -> String:return "光明菜车|%d|%d"%[now(),Supply.data(unit.player.life,false).get("next",1)]
func player_load() -> bool:
	if player_id>=0:return false
	var qty:=available()
	if qty<=0:return false
	var id:=Supply.reserve(unit.player.life,"veg_market",qty,record(),now())
	if id<0:return false
	if not Supply.loaded(unit.player.life,id):
		Supply.cancel(unit.player.life,id,now());return false
	player_id=id
	source_pos=unit.trike.global_position
	return true
func tick_player() -> void:
	if player_id<0:return
	var q:=Supply.get_shipment(unit.player.life,player_id)
	if q.get("stage")=="loaded" and unit.post.piece and unit.post.piece.driven and unit.trike.global_position.distance_to(source_pos)>3.0:
		Supply.depart(unit.player.life,player_id,now(),now()+2)
func player_deliver() -> int:
	if player_id<0:return 0
	tick_player()
	var life=unit.player.life
	var q:=Supply.get_shipment(life,player_id)
	if q.get("stage")=="transit":
		if not Supply.arrive(life,player_id,"f2",now(),true):return 0
	if not Supply.accept(life,player_id,"f2",now()):return 0
	player_id=-1
	return q.qty
func cancel_player() -> void:
	if player_id<0 or not unit.world:return
	var q:=Supply.get_shipment(unit.player.life,player_id)
	if q.get("stage") in ["reserved","loaded"]:Supply.cancel(unit.player.life,player_id,now())
	player_id=-1 # transit 由下一班同事沿真实路线接手；未出发才返仓
func reset() -> void:
	player_id=-1
	npc_id=-1
	_clean()
	if not unit.world:return
	for q in Supply.shipments(unit.player.life):
		if q.leg=="veg_market" and q.stage in ["reserved","loaded"]:Supply.cancel(unit.player.life,q.id,now())
func _clean() -> void:
	if is_instance_valid(truck):truck._drop()
	if is_instance_valid(worker):worker.queue_free()
	worker=null;carried=null;load=null;step="";timer=0
func _destination() -> Vector3:
	return unit.world.city.to_global(unit.destination)
static func route_ok(driver,path: Dictionary,from: Vector3,to: Vector3) -> bool:
	return not path.get("pts",[]).is_empty() and driver.place(path,path.stop).distance_to(from)<=80 and driver.place(path,path.goal).distance_to(to)<=80
func _spawn_route(id: int) -> bool:
	if not is_instance_valid(truck):
		truck=Freight.new();unit.world.add_child(truck);truck.prepare(unit.world,unit.hud)
	# Freight 的路网使用村庄绝对坐标，City 本体会随原点移动。
	var from:Vector3=unit.world.city.to_local(unit.global_position)+unit.world._city_at
	var to:Vector3=unit.destination+unit.world._city_at
	if not truck.dispatch("货车",Vector2(from.x,from.z),Vector2(to.x,to.z)):return false
	var path:Dictionary=truck._routes.get("去",{})
	# pts 两端还含供平滑转角用的前后道路；这里只查真正的停靠点。
	if not route_ok(truck,path,from,to):
		truck._drop();return false
	load=Carry.carton("东篱蔬菜")
	truck.ride.add_child(load);load.position=Vector3(0,1.0,1.0);load.scale=Vector3.ONE*1.6
	var life=unit.player.life
	var q:=Supply.get_shipment(life,id)
	if q.stage=="loaded" and not Supply.depart(life,id,now(),now()+2):
		truck._drop();return false
	npc_id=id;step="运输";return true
func _start() -> void:
	var life=unit.player.life
	for q in Supply.shipments(life):
		if q.leg!="veg_market" or q.id==player_id:continue
		if q.stage=="arrived":
			# 已到站未验收的读档恢复为实体接货工位。
			npc_id=q.id;_begin_unload(_destination()+Vector3(2,.1,0));return
		if q.stage=="transit":
			_spawn_route(q.id);return
		if q.stage=="loaded":
			if not _spawn_route(q.id): Supply.cancel(life,q.id,now())
			return
	if unit.post.piece or not unit.boss_in():return
	var qty:=available()
	if qty<=0:return
	var id:=Supply.reserve(life,"veg_market",qty,record(),now())
	if id<0:return
	if not Supply.loaded(life,id) or not _spawn_route(id):Supply.cancel(life,id,now())
func _begin_unload(from: Vector3) -> void:
	if is_instance_valid(load):load.hide()
	worker=unit._person(false,"物流员",40,904)
	# 工人独立挂在城市里：接货地不跟源柜台可见性一起隐藏。
	worker.reparent(unit.world.city);worker.global_position=from
	carried=Carry.carton("蔬菜")
	worker.add_child(carried);carried.position=Vector3(0,.89,-.44)
	step="验收";timer=0
func tick(dt: float,_near: bool) -> void:
	if not unit.world:return
	if is_instance_valid(note):note.text="农场已到 %d 份 · 实发 %d 份"%[Supply.available(unit.player.life,"f1","veg"),Supply.totals(unit.player.life,"f1","veg").sent]
	if step=="运输" and is_instance_valid(truck) and truck.arrived:
		var life=unit.player.life
		if Supply.arrive(life,npc_id,"f2",now(),true):_begin_unload(truck.ride.global_position+Vector3(1.5,0,0))
	elif step=="验收" and is_instance_valid(worker):
		var to:=_destination()+Vector3(1.0,.1,1.0)
		var d:=to-worker.global_position
		d.y=0
		if d.length()>.6:
			var next:=worker.global_position.move_toward(to,dt*1.25)
			if unit.player.global_position.distance_to(next)>.65:
				worker.global_position=next;stride+=dt*6
			worker.pose(atan2(-d.x,-d.z),0,stride,false,false,true,false,false,Vector3(0,0,-1))
			for k in 2:worker.reach(k,Vector3((k*2-1)*.18,1.0,-.42))
		else:
			timer+=dt
			if timer>1.0 and Supply.accept(unit.player.life,npc_id,"f2",now()):
				var seller=unit.world.city._details.interiors.sellers
				if seller:seller.refill()
				_clean();npc_id=-1
	if npc_id<0 and unit.world.dream.state==Dream.AWAKE:
		last+=dt
		if last>12:
			last=0;_start()
