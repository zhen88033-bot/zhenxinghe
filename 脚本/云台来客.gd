extends Node3D
## 每组共用路线和发车批次。每个成员从街边走到座位，停稳前不释放占位。
const People := preload("res://脚本/NPC人生接入.gd")
const Models := preload("res://脚本/街景造型.gd")
const CAST := [
	[["林青",36],["林柚",9]], [["陈砚",22]], [["金禾",65]], [["方遥",19]],
	[["苏梅",43],["苏禾",12]], [["许清",28]], [["丁小满",17]], [["周远",32]],
	[["魏平",57]], [["田乐",25]], [["齐雨",34]], [["罗晓",21]]]
const GAMES := [1,0,2,2,1,0,2,1,0,2,1,0]
const Y := 4.16
const GROUND := 0.2
const STREET := Vector3(-84,0.16,78)
const CROSS := Vector3(-84,GROUND,13)

class Walker extends StaticBody3D:
	var limbs: Array[MeshInstance3D]
	var info: Array
	var party
	var body := Node3D.new()
	func prompt() -> String: return "和%s聊聊 · %s"%[info[0],party.state]
	func use() -> void: party.host.chat(self)
	func identity() -> String: return "星河乐园:"+str(info[0])

class Party:
	var host: Node3D
	var members: Array[Walker] = []
	var game: Node3D
	var path: Array = []
	var trail: Array = []
	var state := "未到"
	var pos := STREET
	var delay := 0.0
	var pace := 1.3
	var phase := 0.0
	var batch := 0
	var bench := -1
	var pass_by := false
	var lane := 0.0
	var ramp := -54.0

var deck: Node3D
var groups: Array[Party] = []
var benches := {}
var elapsed := 0.0
var limit := 0

func setup(platform: Node3D) -> void:
	deck = platform
	for i in CAST.size():
		var g := Party.new()
		g.host = self
		g.game = deck.games[GAMES[i]]
		g.pass_by = i in [3,8]
		g.ramp = deck.RAMPS[i%2]
		g.lane = (i%4-1.5)*0.5
		g.delay = i*4.3
		g.pace = 1.12+0.14*(i%5)
		groups.append(g)
		for info in CAST[i]:
			var w := Walker.new()
			w.party = g
			w.info = info
			w.name = info[0]
			w.collision_layer = 0
			w.collision_mask = 0
			w.hide()
			add_child(w)
			w.add_child(w.body)
			var shape := CollisionShape3D.new()
			shape.shape = CapsuleShape3D.new()
			shape.shape.radius = 0.31
			shape.shape.height = 1.65
			shape.position.y = 0.82
			w.add_child(shape)
			w.limbs = Models.pedestrian(w.body,deck.park.crowd.figures[(i+g.members.size()*4)%7],105)
			if info[1]<14: w.scale = Vector3.ONE*0.76
			g.members.append(w)

func chat(w: Walker) -> void:
	var life = deck.park.player.life
	var day: int = deck.park.travel.day_night.date
	var members: Array = w.party.members
	for m: Walker in members:
		People.ensure(life,m.identity(),{"name":m.info[0],"age":m.info[1]},day)
	if members.size()==2: People.link(life,members[0].identity(),members[1].identity(),"子女",day)
	var profile := People.get_(life,w.identity())
	People.encounter(life,profile,day,"星河乐园",w.party.state)
	deck.park.travel.notice.emit(People.personal_line(life,profile,day))

func tick(dt: float, here: Vector3) -> void:
	elapsed += dt
	if elapsed<(0.033 if here.distance_to(Vector3(-40,4,-20))<100 else 0.25): return
	var step := elapsed
	elapsed = 0
	var clock = deck.park.travel.day_night
	var weekend: bool = Time.get_date_dict_from_unix_time(clock.date*86400).weekday in [0,6]
	limit = 12 if weekend else 8
	if clock.hour<10 or clock.hour>=20: limit = 5
	if clock.climate.y>0.45: limit = 4
	if not deck.park.open or clock.hour>=21.5: limit = 0
	for i in groups.size():
		var g := groups[i]
		_update(g,step,i<limit and (g.pass_by or deck.park.runs(g.game)))
		_draw(g,here)

func _update(g: Party, dt: float, allowed: bool) -> void:
	g.delay -= dt
	var r := g.game
	match g.state:
		"未到":
			if not allowed or g.delay>0: return
			for w in g.members:
				if not People.get_(deck.park.player.life,w.identity()).get("alive",true): return
			g.pos = STREET+Vector3.RIGHT*(g.lane*3)
			g.trail = [g.pos]
			g.state = "路过" if g.pass_by else "入园"
			g.path = [Vector3(-84+g.lane,GROUND,32)]
			if not g.pass_by:
				g.path.append_array([CROSS,Vector3(g.ramp,GROUND,13),Vector3(g.ramp,GROUND,10),Vector3(g.ramp,Y,-10),Vector3(g.ramp,Y,-24),Vector3(r.position.x,Y,-24)])
		"乘坐":
			if r.running or g.batch==r.round_id and deck.park.runs(r): return
			for j in g.members.size(): r.seats[j].guest = null
			g.pos = r.position+Vector3(2.6,0,6.6)
			g.path = [Vector3(g.pos.x,Y,-24),g.trail.back()]
			g.state = "下车"
			g.delay = 32
		"排队":
			if not allowed:
				r.line.erase(g)
				_return(g)
				return
			var rank: int = r.line.find(g)
			var front: Vector3 = r.position+Vector3(0,0,7.2+rank*1.4)
			if g.pos!=front: g.phase += dt*g.pace*4.9
			g.pos = g.pos.move_toward(front,dt*g.pace)
			if rank==0 and g.pos==front and not r.running and r.rider<0 and not r.seats[0].guest:
				r.line.pop_front()
				g.state = "乘坐"
				g.batch = r.round_id
				r.wait = 2.5
				for j in g.members.size(): r.seats[j].guest = g.members[j]
			return
		"休息":
			if allowed and g.delay>0: return
			benches.erase(g.bench)
			g.state = "下车"
			g.path = [Vector3(g.pos.x,Y,-24),g.trail.back()]
	if not g.path.is_empty():
		if not allowed and g.state in ["入园","路过"]:
			_return(g)
			return
		g.phase += dt*g.pace*4.9
		g.pos = g.pos.move_toward(g.path[0],dt*g.pace)
		if g.pos==g.path[0]:
			if g.state in ["入园","路过"]: g.trail.append(g.pos)
			g.path.pop_front()
		return
	match g.state:
		"入园":
			g.state = "排队"
			r.line.append(g)
		"下车":
			if g.bench<0 and allowed:
				for j in deck.BENCHES.size():
					if benches.has(j) or deck.park.to_local(deck.park.player.global_position).distance_to(Vector3(deck.BENCHES[j],Y,-13))<1.4: continue
					benches[j] = g
					g.bench = j
					var x: float = deck.BENCHES[j]
					g.path = [Vector3(x,Y,-24),Vector3(x,Y,-13)]
					g.state = "找座"
					return
				if g.delay>0: return
			_return(g)
		"找座":
			g.state = "休息"
			g.delay = 9+g.pace*4
		"路过": _return(g)
		"离园":
			g.state = "未到"
			g.delay = 15
			g.bench = -1

func _return(g: Party) -> void:
	g.state = "离园"
	g.path = g.trail.duplicate()
	g.path.reverse()

func _draw(g: Party, here: Vector3) -> void:
	for j in g.members.size():
		var w := g.members[j]
		var sitting := g.state in ["乘坐","休息"]
		w.visible = g.state!="未到"
		w.collision_layer = 2 if w.visible and not sitting else 0
		if not w.visible: continue
		if g.state=="乘坐":
			var frame: Transform3D = g.game.seats[j].frame()
			w.global_position = frame.origin-Vector3.UP*0.77*w.scale.y
			w.global_rotation = frame.basis.get_euler()
		else:
			w.position = g.pos+Vector3.RIGHT*(j-0.5)*(g.members.size()-1)*0.86
			if g.state=="休息":
				w.position.y += 0.46-0.77*w.scale.y
				w.rotation.y = 0
			elif not g.path.is_empty():
				var d: Vector3 = g.path[0]-g.pos
				w.rotation.y = atan2(-d.x,-d.z)
			else: w.rotation.y = 0
		if here.distance_to(w.position)>110: continue
		if sitting:
			for k in 2:
				w.limbs[k*2+1].rotation.x = 1.45
				w.limbs[k*2+1].get_child(0).rotation.x = -1.4
				w.limbs[k*2].rotation.x = 0.7
		else: Models.walk_cycle(w.limbs,g.phase,0 if g.path.is_empty() else 1)

func clear_visit() -> void:
	benches.clear()
	for g in groups:
		g.game.line.clear()
		for seat in g.game.seats: seat.guest = null
		g.state = "未到"
		g.bench = -1
		g.delay = groups.find(g)*4.3
		for w in g.members:
			w.hide()
			w.collision_layer = 0
