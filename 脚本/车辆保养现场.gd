extends Node3D
## 私家/自驾车辆必须亲自停到加油或汽修车位。准星按住原有实体操作台，松手或开走就撤销。
## 实体对象才是服务对象；旧车队账与原有商店收银只在真正完工时同步，不能远程补满。
const ACTIONS:=["加油","修车","喷漆","改装"]
const DURATIONS:={"加油":2.4,"修车":3.2,"喷漆":2.5,"改装":3.5}
var street
var p:Player
var work:Node3D
var target_car:DriveVehicle
var elapsed:=0.0
var _permit:DriveVehicle
var _permit_action:=""
var signs:Dictionary={}
func setup(owner)->void:
	street=owner
	p=street.player
	name="车辆实体保养"
	var b=street.builder
	# 原加油罩棚空地左右两条车道；原汽修入口外保留中央步行通道。
	var gas:Node3D=street.rooms["加油站"]
	var repair:Node3D=street.rooms["汽修店"]
	for x in [-6.0,6.0]:_bay(gas,Vector3(x,.047,16.7),Vector2(3.8,6.7),"加油车位",b)
	_bay(repair,Vector3(0,.05,8.7),Vector2(4.4,5.9),"汽修临停区",b)
	var label:Label3D=b.sign_text(gas,Vector3(0,2.5,10.9),"车辆停稳 · 下车对准加油机按住 E",.004)
	label.visibility_range_end=30
	signs["加油"]=label
	label=b.sign_text(repair,Vector3(0,2.44,5.3),"停好车辆 · 进店按住对应维修台",.003)
	label.visibility_range_end=30
	signs["修车"]=label
	set_process(true)
func _bay(room:Node3D,at:Vector3,dims:Vector2,title:String,b)->void:
	var node:=Node3D.new()
	node.name=title
	room.add_child(node)
	node.position=at
	for side in [-1,1]:
		b.box(node,Vector3(side*dims.x*.5,0,0),Vector3(.07,.014,dims.y), "efd282")
	b.box(node,Vector3(0,0,-dims.y*.5),Vector3(dims.x,.014,.07),"efd282")
	b.box(node,Vector3(0,0,dims.y*.5),Vector3(dims.x,.014,.07),"efd282")
	var ruler:Label3D=b.sign_text(node,Vector3.ZERO,title,.003)
	ruler.rotation.x=-PI/2
	ruler.modulate=Color("eec970")
	ruler.visibility_range_end=22
func _parked(v:DriveVehicle,action:String,node:Node3D)->bool:
	if not is_instance_valid(v) or not v.is_visible_in_tree() or v.rider or absf(v.speed)>.25 or v.model.begins_with("共享") or v is SkyFalcon:return false
	if v.model!=p.life.data.get("car",""):return false
	var room:Node3D=street.rooms["加油站" if action=="加油" else "汽修店"]
	var a:=room.to_local(v.global_position)
	if absf(a.y)>1.8:return false
	if action=="加油":
		var pump:=room.to_local(node.global_position)
		return absf(a.x-pump.x)<3.3 and absf(a.x)<10.5 and a.z>=13.0 and a.z<=20.3
	return absf(a.x)<2.45 and a.z>=5.8 and a.z<=11.65
func candidate(action:String,node:Node3D)->DriveVehicle:
	if action not in ACTIONS or not is_instance_valid(node) or not p or p.riding or p.locked:return null
	var list:Array=street.cars.duplicate()
	for v in get_tree().get_nodes_in_group("自驾车"):
		if v not in list:list.append(v)
	var best:DriveVehicle
	var dist:=INF
	for v in list:
		if not v is DriveVehicle or not _parked(v,action,node):continue
		var d:float=v.global_position.distance_to(node.global_position)
		if d<dist:dist=d;best=v
	return best
func _need(action:String,v:DriveVehicle)->bool:
	var data:=p.life.vehicle(v.model)
	match action:
		"加油":return v.fuel<99.99
		"修车":return v.condition<99.99
		"改装":return not data.tuned
	return true
func hint(node:Node3D)->String:
	var action:String=node.action
	var v:=candidate(action,node)
	if v==null:return "请先将刚驾驶的自家车辆停在"+("油泵旁黄色车位" if action=="加油" else "汽修门前临停车位")
	if work==node:return action+"　"+"●".repeat(clampi(floori(elapsed/DURATIONS[action]*5),0,5))+"○".repeat(5-clampi(floori(elapsed/DURATIONS[action]*5),0,5))
	if not _need(action,v):return "已加满/保养完毕，无需重复付费"
	return "%s · %s ¥%d · 按住 E · 油量%d%% 车况%d%%"%[v.model,action,street.PRICE[action],v.fuel,v.condition]
func start(node:Node3D)->String:
	if not p or not p.life.data.enabled or not street.daily.world.in_city or p.target!=node or p.global_position.distance_to(node.global_position)>4.5:return "请对准实体操作台"
	var action:String=node.action
	if street.unavailable(action)!="" or not street.shopping.present(node.id):return "店员不在岗，暂不能服务"
	var v:=candidate(action,node)
	if not v:return hint(node)
	if not _need(action,v):return "当前车辆无需该项服务"
	if p.life.data.cash<street.PRICE[action]:return "现金不足"
	work=node;target_car=v;elapsed=0
	return "按住 E 完成"+action+"；松手或走开可以取消"
func cancel()->void:
	work=null;target_car=null;elapsed=0.0
	_permit=null;_permit_action=""
func pressing()->bool:
	return p._key(KEY_E)>0 or p.preferences.get("mouse_use",true) and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
func _process(dt:float)->void:
	if not work:return
	if not is_instance_valid(work) or not is_instance_valid(target_car) or not pressing() or p.target!=work or p.steering() or p.global_position.distance_to(work.global_position)>4.5 or candidate(work.action,work)!=target_car or street.unavailable(work.action)!="" or not street.shopping.present(work.id):
		cancel()
		return
	elapsed+=dt
	if elapsed<DURATIONS[work.action]:return
	var action:String=work.action
	var v:=target_car
	_permit=v;_permit_action=action
	var words:String=street.transact(action)
	p.notice.emit(words)
	# 无论收银成功与否授权都立即销毁，防止隔期/跨车调用。
	cancel()
## 只限本帧确实完工，原商店事务取用一次，不能在普通菜单调用。
func take_permit(action:String)->DriveVehicle:
	if action!=_permit_action or _permit==null or work==null or candidate(action,work)!=_permit:return null
	var v:=_permit
	_permit=null;_permit_action=""
	return v
func sync_vehicle(v:DriveVehicle,data:Dictionary)->void:
	# 原车队保存数与实际车同时更新，避免再次上车时覆盖保养结果。
	v.fuel=data.fuel
	v.condition=data.condition
	v.apply_paint(data.blue)
	v._push_life(data)
