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

func begin() -> void:
	u = post.unit
	car = u.car
	fleet = u.hud.transport.flow.buses
	var bus: bool = post.job=="公交司机"
	booked = not bus and post.row().count%2==1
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
		u.town.bus_sign.text = "%s  ·  %s"%[line.n,fleet.names[line.stops[-1]]]
	minutes = 1.9 if not bus else maxf(2,line.at[-1]/570.0)
	guide()
	brief = step()

func where() -> Vector3: return car.global_position

func guide() -> void:
	target = Bus.point(line,line.at[index])
	label = fleet.names[line.stops[index]]
	if post.job=="公交司机" or stage==0 or booked: u.hud.atlas.navigate(Vector2(target.x,target.z),label)

func step() -> String:
	if post.job=="出租车司机":
		if booked: return "网约单 · 到%s接乘客，停稳按逗号键"%label if stage==0 else "网约单 · 送往%s，靠边停稳按逗号键"%label
		return "到%s附近接招手的乘客，停稳按逗号键"%label if stage==0 else "乘客：去%s，到了靠边停车按逗号键"%label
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
			finish()
			return
		stage = 1
		rider.reparent(car.get_node("车架"),false)
		rider.position = Vector3(-.8,-.18,.48)
		rider.sit(-PI/2)
		if u.hud.atlas.destination==label: u.hud.atlas.clear()
		index = mini(index+1+post.today()%3,line.stops.size()-1)
		guide()
	elif stage==0:
		stage = 1
		u.town.bus_sign.text = label+" 到了"
		fleet._bell.play()
	elif stage==1:
		stage = 2
		car.speed = 0
	elif open<.95:
		post.say("等车门打开，让乘客上下车")
		return
	else:
		stage = 0
		index += 1
		if index==line.stops.size():
			finish()
			return
		guide()
		u.town.bus_sign.text = "%s  下一站 %s"%[line.n,label]
	post.say(step(),6)

func doors(v: float) -> void:
	open = v
	for d in u.town.bus_doors: d[0].position.x = d[1]+d[2]*v*.42

func tick(dt: float) -> void:
	if rider and stage==0 and rider.global_position.distance_to(post.player.global_position)<120:
		var to: Vector3 = car.global_position-rider.global_position
		rider.pose(atan2(-to.x,-to.z),0,0,false,false)
		rider.reach(1,Vector3(.38+sin(spent*7)*.13,1.83,-.2))
	if not rider:
		if stage>0 and (absf(car.speed)>.5 or gap()>5): stage = 0
		doors(move_toward(open,1.0 if stage==2 else 0.0,dt*1.8))
		for i in u.town.passengers.size(): u.town.passengers[i].visible = i<mini(4,index+int(open>.65))
	notice -= dt
	if post.player.riding==car and notice<=0:
		notice = 9
		post.say(step())

func clear() -> void:
	if is_instance_valid(rider): rider.queue_free()
	else:
		doors(0)
		u.town.bus_sign.text = "星河 01   ·   万民会堂"
		for a in u.town.passengers: a.hide()
	if u.hud.atlas.destination==label: u.hud.atlas.clear()
