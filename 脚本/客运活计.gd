extends "res://脚本/活计.gd"
const Bus := preload("res://脚本/公交.gd")
const Actor := preload("res://脚本/旅人.gd")
var u
var car
var fleet
var line := {}
var index := 0
var stage := 0
var target := Vector3.ZERO
var label := ""
var rider: Node3D
var notice := 0.0
var open := 0.0
var booked := false
# 实际站台候车队、下车人、已乘车人数和出租乘客舒适度。
var waiting: Array[Node3D] = []
var alight: Node3D
var boarded := 0
var boarding_started := false
var riding_count := 0
var comfort := 100.0
var previous_speed := 0.0
var taxi_moved := 0.0
var told_comfort := false
var alight_remaining := 0
var ride_style := "平稳"

func begin() -> void:
	u = post.unit
	car = u.car
	fleet = u.hud.transport.flow.buses
	var bus: bool = post.job=="公交司机"
	booked = not bus and post.row().count%2==1
	ride_style = ["平稳","赶时间但不冒险","带行李慢一点"][(post.row().count+post.today())%3]
	title = "公交行车" if bus else "送客"
	var start: Vector3 = u.hud.freight.at_(car)
	var near := INF
	var choices := []
	for route in fleet.lines:
		if not fleet.running(route) or route.own or route.stops.size()<2: continue
		var d := start.distance_to(Bus.point(route,route.at[0]))
		if d<near:
			near = d
			line = route
		if d<1800: choices.append(route)
	if choices: line = choices[(post.today()+post.row().count)%choices.size()]
	if not bus:
		# 路边候车人就近选站，目的地在同一条路线上，乘客上车才开口。
		near = INF
		for i in line.stops.size()-1:
			var d := start.distance_to(Bus.point(line,line.at[i]))
			if d<near:
				near = d
				index = i
		rider = Actor.new()
		rider.grown("会计",true,42+post.row().count%14,32,false)
		u.world.city.add_child(rider)
		var road := Bus.point(line,line.at[index])
		var ahead := Bus.point(line,line.at[index]+2)-road
		rider.position = road-u.world._city_at+ahead.normalized().cross(Vector3.UP)*3.1
		rider.position.y = .17
	else:
		car.set_route(line,fleet.bound(line))
	minutes = 1.9 if not bus else maxf(2,line.at[-1]/570.0)
	guide()
	if bus: car.report("下一站  "+label)
	brief = step()

func where() -> Vector3: return car.global_position

func guide() -> void:
	target = Bus.point(line,line.at[index])
	label = fleet.names[line.stops[index]]
	if post.job=="公交司机" or stage==0 or booked: u.hud.atlas.navigate(Vector2(target.x,target.z),label)

func step() -> String:
	if post.job=="出租车司机":
		if booked: return "网约单 · 到%s接乘客，停稳按逗号键"%label if stage==0 else "网约单 · 送往%s · %s · 舒适%d，停稳按逗号键"%[label,ride_style,int(comfort)]
		return "到%s附近接招手的乘客，停稳按逗号键"%label if stage==0 else "乘客：去%s · %s · 舒适%d，到站按逗号键"%[label,ride_style,int(comfort)]
	if stage==2 and not boarding_ready(): return "%s · %s · 等待%d位上下车"%[line.n,label,waiting.size()+int(is_instance_valid(alight))]
	return "%s · %s  停准按逗号键 %s"%[line.n,label,["报站","开门","关门"][stage]]

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_COMMA and post.player.riding==car and not over:
		service()
		get_viewport().set_input_as_handled()

func gap() -> float:
	var delta: Vector3 = u.hud.freight.at_(car)-target
	return Vector2(delta.x,delta.z).length() if absf(delta.y)<4 else INF

func service() -> void:
	if post.player.riding!=car or over: return
	var taxi: bool = post.job=="出租车司机"
	if absf(car.speed)>.25 or gap()>(12 if taxi else 5):
		post.say("靠边停稳，离站点还有 %d 米"%int(minf(gap(),9999)))
		return
	if not taxi:
		var forward := Bus.point(line,line.at[index]+1)-Bus.point(line,line.at[index]-1)
		if car.global_basis.x.dot(forward.normalized())<.65:
			post.say("方向不对，顺着站台靠右停")
			return
	if taxi:
		if stage==1:
			# 舒适反馈影响本次行程的游戏工资，不鼓励赶速度。
			minutes *= lerpf(.78,1.15,comfort/100.0)
			finish()
			return
		if rider.global_position.distance_to(car.global_position)>5.0:
			post.say("让乘客先走近车边再上车")
			return
		stage = 1
		previous_speed = absf(car.speed)
		rider.reparent(car.get_node("车架"),false)
		rider.position = Vector3(-.8,-.18,.48)
		rider.sit(-PI/2)
		if u.hud.atlas.destination==label: u.hud.atlas.clear()
		index = mini(index+1+[1,3,2][["平稳","赶时间但不冒险","带行李慢一点"].find(ride_style)],line.stops.size()-1)
		guide()
	elif stage==0:
		stage = 1
		queue_stop()
		car.report(label+" 到了",true)
	elif stage==1:
		stage = 2
		car.speed = 0
	elif open<.95 or not boarding_ready():
		post.say("车门开启后，等待实际候车人上完、下车人离开")
		return
	else:
		stage = 0
		clear_queue()
		index += 1
		if index==line.stops.size():
			finish()
			return
		guide()
		car.report("下一站  "+label)
	post.say(step(),6)

func doors(v: float) -> void:
	open = v
	car.open_doors(v)

func clear_queue() -> void:
	for a in waiting:
		if is_instance_valid(a): a.queue_free()
	waiting.clear()
	if is_instance_valid(alight): alight.queue_free()
	alight = null
	boarding_started = false
	boarded = 0
	alight_remaining = 0

func queue_stop() -> void:
	clear_queue()
	if index==line.stops.size()-1: return # 终点只下车，不生成新的候车人。
	var count: int = mini(4-riding_count+int(riding_count>0),1+(post.today()+index)%3)
	for i in count:
		var a := Actor.new()
		a.grown("退休" if (index+i)%4==0 else "会计",i%2==0,68 if (index+i)%4==0 else 33+i,48+index%17+i,false)
		u.world.city.add_child(a)
		a.global_position = car.to_global(Vector3(4.55-i*.82,0,2.35+i*.34))
		a.pose(car.global_rotation.y-PI/2,0,0,false,false)
		waiting.append(a)

func boarding_ready() -> bool:
	return boarding_started and waiting.is_empty() and not is_instance_valid(alight) and alight_remaining==0

func tick_queue(dt: float) -> void:
	if not boarding_started:
		boarding_started = true
		alight_remaining = riding_count if index==line.stops.size()-1 else mini(riding_count,1)
	if not is_instance_valid(alight) and alight_remaining>0:
		alight = Actor.new()
		alight.grown("会计",false,38,91+index%12+alight_remaining,false)
		u.world.city.add_child(alight)
		alight.global_position = car.to_global(Vector3(-.35,0,1.4))
		riding_count -= 1
		alight_remaining -= 1
	if is_instance_valid(alight):
		var goal: Vector3 = car.to_global(Vector3(-1.2,0,3.65))
		var d := goal-alight.global_position
		alight.global_position = alight.global_position.move_toward(goal,dt*1.6)
		alight.pose(atan2(-d.x,-d.z),0,spent*7,false,false,false,false,false,Vector3(0,0,-1))
		if d.length()<.12:
			alight.queue_free()
			alight = null
	if waiting.is_empty(): return
	var a: Node3D = waiting.front()
	var target_: Vector3 = car.to_global(Vector3(4.72,0,1.28))
	var d := target_-a.global_position
	var speed := 1.05 if (index+boarded)%4==0 else 1.55
	a.global_position = a.global_position.move_toward(target_,dt*speed)
	a.pose(atan2(-d.x,-d.z),0,spent*7,false,false,false,false,false,Vector3(0,0,-1))
	if d.length()<.1:
		a.queue_free()
		waiting.pop_front()
		boarded += 1
		riding_count = mini(4,riding_count+1)

func tick(dt: float) -> void:
	if rider and stage==0 and rider.global_position.distance_to(post.player.global_position)<120:
		var to: Vector3 = car.global_position-rider.global_position
		rider.pose(atan2(-to.x,-to.z),0,0,false,false)
		rider.reach(1,Vector3(.38+sin(spent*7)*.13,1.83,-.2))
		if absf(car.speed)<.25 and gap()<12.0:
			var door: Vector3 = car.to_global(Vector3(-.7,0,1.35))
			var delta: Vector3 = door-rider.global_position
			if delta.length()>.3:
				rider.global_position = rider.global_position.move_toward(door,dt*1.25)
				rider.pose(atan2(-delta.x,-delta.z),0,spent*6,false,false,false,false,false,Vector3(0,0,-1))
	elif rider and stage==1 and post.player.riding==car:
		var speed := absf(car.speed)
		var sensitivity: float = 3.2 if ride_style=="带行李慢一点" else 4.5 if ride_style=="平稳" else 5.0
		if taxi_moved>1.0 and dt>0 and absf(speed-previous_speed)/dt>sensitivity:
			comfort = maxf(40.0,comfort-dt*12.0)
			if comfort<75 and not told_comfort:
				told_comfort = true
				post.say("乘客：麻烦开稳一些。",3)
		taxi_moved += dt
		previous_speed = speed
	if not rider:
		if stage>0 and (absf(car.speed)>.5 or gap()>5):
			stage = 0
			clear_queue()
		doors(move_toward(open,1.0 if stage==2 else 0.0,dt*1.8))
		if stage==2 and open>.95: tick_queue(dt)
		car.show_passengers(riding_count)
	notice -= dt
	if post.player.riding==car and notice<=0:
		notice = 9
		post.say(step())

func clear() -> void:
	if is_instance_valid(rider): rider.queue_free()
	else:
		clear_queue()
		doors(0)
		car.reset_route()
		car.show_passengers(0)
	if u.hud.atlas.destination==label: u.hud.atlas.clear()
