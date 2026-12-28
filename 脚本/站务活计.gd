extends "res://脚本/活计.gd"
## 在原有地铁的可步行站厅、车厢里布置，不接管进出站或选票。
const Carry := preload("res://脚本/搬货.gd")
var m
var item: Node3D
var desk: Node3D
var phase := 0
var kind := 0
var car
var route := ""
var poses := [
	[Vector3(-2.17,.74,10.78),Vector3(-4.5,.78,13.5)],
	[Vector3(6,0,14),Vector3(1.9,0,10.5)],
	[Vector3(6,0,0),Vector3(-6,0,0)]]

func begin() -> void:
	m = post.hud.metro
	kind = 2 if post.world.day_night.hour>=22 else (post.row().count+post.today())%2
	title = ["安检","扶老","清末班车"][kind]
	minutes = [.6,.8,1.7][kind]
	brief = ["进站到左侧安检带查包，再到复核台放行","进站到右边扶老人，慢走到安检门","上末班车，从车厢两头捡回遗失物"][kind]
	place()

func where() -> Vector3:
	if m.car: return post.player.global_position
	var here: Vector3 = post.player.global_position
	var best: Vector3 = post.unit.global_position
	for g in m.gates.values():
		if here.distance_squared_to(g.global_position)<here.distance_squared_to(best): best = g.global_position
	return best

func place() -> void:
	if not m.car or over: return
	if not is_instance_valid(car) or car!=m.car or route!=m.station or not is_instance_valid(item):
		clear()
		car = m.car
		route = m.station
		phase = 0
		spawn()
	if kind==1 and phase==1 and m.phase==m.Phase.HALL and m.zone==m.Zone.PUBLIC:
		var p: Vector3 = m.car.camera.position
		p.y = 0
		# 从售票机前绕过来，别穿过机身。
		var goal := p+Vector3(.65,0,0)
		if item.position.x>1.5 and goal.z<13: goal = Vector3(1.35,0,13.2)
		var to := goal-item.position
		if item.position.distance_to(p)<2.6 and to.length()>.15:
			item.position += to.limit_length(.95*get_process_delta_time())
			item.pose(atan2(-to.x,-to.z),0,spent*3.4,false,false,false,true,false,Vector3(0,0,-.8))
		else:
			item.pose(atan2(-to.x,-to.z),0,0,false,false,false,true)
			if item.position.distance_to(p)>2.6: item.reach(1,Vector3(.3,1.35,-.35))

func spawn() -> void:
	var parent: Node3D = car.carriage if kind==2 else car.hall
	if kind==1:
		item = preload("res://脚本/旅人.gd").new()
		item.grown("退休",true,78,76,false)
		parent.add_child(item)
		item.pose(PI,0,0,false,false,false,true)
	else:
		if kind==0 and phase==1:
			desk = car.box(parent,poses[0][1]-Vector3.UP*.39,Vector3(1.35,.78,.75),"215e7a")
			Carry.text(desk,"开包复核",Vector3(0,.15,.39),.15,Color.WHITE)
		item = Carry.carton("送检" if kind==0 else "遗失物")
		parent.add_child(item)
	item.position = poses[kind][phase]
	Carry.text(item,title,Vector3.UP*(2 if kind==1 else .55),.14,Color("ffcb59")).billboard = BaseMaterial3D.BILLBOARD_ENABLED

func prompt() -> String:
	if not is_instance_valid(item) or not is_instance_valid(car) or car!=m.car: return ""
	if kind==2:
		if not m.onboard or m.phase==m.Phase.STOP: return ""
	elif m.phase!=m.Phase.HALL or m.zone!=m.Zone.PUBLIC: return ""
	var at: Vector3 = car.camera.position
	at.y = 0
	if kind==1 and phase==1:
		if at.distance_to(item.position)>2.6: return "回头等老人，她走得慢"
		if item.position.distance_to(poses[1][1])>2: return "慢走，扶到安检口"
		return "E 交给安检员"
	if at.distance_to(item.position)>2.15: return step()
	return "E "+[["开包检查","复核放行"],["搀扶老人","交接"],["捡起遗失物","收好交失物处"]][kind][phase]

func step() -> String:
	return brief if phase==0 else ["左侧安检口复核","陪老人走到安检口","去另一头检查遗失物"][kind]

func interact() -> bool:
	if not prompt().begins_with("E "): return false
	if phase==1: finish()
	else:
		phase = 1
		if kind!=1:
			clear()
			spawn()
	return true

func clear() -> void:
	if is_instance_valid(desk): desk.queue_free()
	if is_instance_valid(item): item.queue_free()
	item = null
