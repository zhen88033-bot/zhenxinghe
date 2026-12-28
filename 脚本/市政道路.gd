extends "res://脚本/建筑班组.gd"
const Street := preload("res://脚本/街上.gd")
const SECTIONS := [-25,18,-58,51]
const LANE_Z := 3.45
var repaired: Array[Node3D] = []
var lane := Node3D.new()
var roller: Node3D
var strip: Node3D
var stripe: Node3D
var cones: Array[Node3D] = []
var tiles: Array[Node3D] = []
var ghost: Street.Actor
var section := -1
var speed := 0.0
var furthest := -7.0

func _init() -> void:
	setup("春晖市政养护班","道路工","齐班长",Vector3(7,0,-5))
	ASK[3] = "跟着黄标把路锥摆好，留出另一条车道。"

func construct() -> void:
	add_child(lane)
	for x in SECTIONS:
		var s := Shaper.quick()
		Art.block(s,Vector3(0,0.065,0),Vector3(21,0.04,2.9),Color("454a50"))
		Art.block(s,Vector3(0,0.095,0.94),Vector3(18,0.018,0.16),WHITE)
		for i in 5: Art.block(s,Vector3(i*0.92,0.14,-1.4),Vector3(0.89,0.19,0.48),Art.SLAB)
		var segment := _done(s,"已修路面",260)
		segment.position = Vector3(x,0,LANE_Z)
		segment.hide()
		repaired.append(segment)
	Art.part(lane,"铣刨路面",Vector3(0,0.04,0),Vector3(21,0.06,2.9),Color("766e63"))
	strip = Art.part(lane,"新沥青",Vector3.ZERO,Vector3(1,0.03,2.82),Color("454a50"))
	stripe = Art.part(lane,"标线",Vector3.ZERO,Vector3(1,0.02,0.16),WHITE)
	for x in [-10,-5,0,5,10]:
		var s := Shaper.quick()
		Art.block(s,Vector3(0,0.05,0),Vector3(0.58,0.1,0.58),DARK)
		s.tube(Vector3(0,0.1,0),Vector3(0,0.92,0),0.26,0.05,10,Shaper.PLAIN,Color("fa541e"),true)
		s.tube(Vector3(0,0.46,0),Vector3(0,0.65,0),0.18,0.13,10,Shaper.PLAIN,WHITE)
		var c := s.build("路锥")
		lane.add_child(c)
		c.position = Vector3(x,0.08,1.32)
		cones.append(c)
	for i in 5: tiles.append(Art.part(lane,"路缘砖",Vector3(i*0.92,0.14,-1.4),Vector3(0.89,0.19,0.48),Art.SLAB))
	for x in [-11,11]:
		var board := Art.part(lane,"围栏",Vector3(x,0.83,0),Vector3(0.12,0.66,2.5),Art.SUN,true)
		for z in [-1,1]: Art.part(board,"脚",Vector3(0,-0.35,z),Vector3(0.12,0.9,0.12),DARK)
		for i in 5: Art.part(board,"警示",Vector3(0,0,i*0.5-1),Vector3(0.14,0.6,0.24),DARK).rotation.x = 0.28
	roller = Art.roller()
	lane.add_child(roller)
	preload("res://脚本/建筑协作样板.gd").install(self,self,Vector3(11.8,.02,-12.0),1)
	reset_lane()

func reset_lane() -> void:
	for c in cones: c.visible = absf(c.position.x)==10
	for t in tiles: t.hide()
	roller.position = Vector3(-7,0.09,0)
	furthest = -7
	surface()
	stripe.hide()

func surface() -> void:
	strip.scale.x = maxf(0.1,furthest+8.5)
	strip.position = Vector3(-8.5+strip.scale.x/2,0.09,0)

func update_day() -> void:
	var count: int = post.row().count
	var next: int = SECTIONS[floori(count/4.0)%4]
	if section!=next:
		section = next
		lane.position = Vector3(section,0,LANE_Z)
		for i in 4: repaired[i].visible = count>=(i+1)*4 and SECTIONS[i]!=section
		reset_lane()
		if count%4>=1:
			for c in cones: c.show()
		if count%4>=2:
			furthest = 7
			roller.position.x = 7
			surface()
		if count%4>=3:
			for t in tiles: t.show()
	if not ghost:
		var flow = world.get_node("街上")
		ghost = Street.Actor.new()
		ghost.edge = -1
		ghost.kind = "car"
		ghost.half = 11
		ghost.wide = 1.45
		flow.add_child(ghost)
		flow.guests.append(ghost)
	ghost.position = lane.global_position+world.origin()
	ghost.rotation.y = global_rotation.y+PI/2
	signboard.text = "%s · %d 段\n路锥 → 碾压 → 铺砖 → 标线"%["带班师傅" if count>=8 else "养护工",floori(count/4.0)+1]

func work(_dt: float) -> void:
	coworker(lane.position+Vector3(-9,0,-1.7),PI)
	if post.piece and post.piece.title=="压实路面":
		post.piece.point.position.x = section+roller.position.x
		post.piece.marker.position.x = section+roller.position.x
		post.piece.guide.position.x = section+roller.position.x

func next_piece() -> Task:
	var o := lane.position
	var tasks := []
	var count: int = post.row().count
	var factor := 1.3 if count>=8 else 1.0
	match count%4:
		0:
			for i in [1,2,3]:
				tasks.append(["从围栏取锥",o+Vector3(-10.5,1,0),"取"])
				tasks.append(["摆路锥",o+cones[i].position+Vector3.UP*0.22,str(i)])
			return Task.new("摆路锥",tasks,1.2*factor)
		1: return Task.new("压实路面",[["上压路机",o+roller.position+Vector3.UP*1.45,"开车"]],1.3*factor)
		2:
			for i in 5: tasks.append(["铺路缘砖",o+tiles[i].position+Vector3.UP*0.15,str(i)])
			return Task.new("铺砖",tasks,0.9*factor)
		_:
			for i in 6: tasks.append(["沿线刷漆",o+Vector3(-7.5+3*i,0.24,0.94),str(i)])
			return Task.new("画线",tasks,1.2*factor)

func perform(action: String) -> bool:
	var i := int(action)
	match post.piece.title:
		"摆路锥":
			if action=="取":
				if hands_full(): return false
				var c := cones[0].duplicate()
				add_child(c)
				c.scale = Vector3.ONE*0.66
				carry.take(c,func(): return "放下路锥",post._abandon,post._abandon)
			else:
				if not carry.thing: return false
				release_load()
				cones[i].show()
		"铺砖": tiles[i].show()
		"画线":
			stripe.show()
			stripe.scale.x = (i+1)*3
			stripe.position = Vector3(-9+stripe.scale.x/2,0.12,0.94)
	return true

func mount() -> void:
	super()
	if driving: player.look_to(global_rotation.y-PI/2,-0.35)

func dismount() -> void:
	if driving:
		speed = 0
		if world.in_city and player.global_position.distance_to(roller.global_position)<6:
			player.global_position = roller.to_global(Vector3(0,0.2,-1.65))
	super()

func drive(dt: float) -> bool:
	if leaving(): return false
	var way := player._key(KEY_W)-player._key(KEY_S)
	speed = move_toward(speed,way*2.6,dt*3)
	roller.position.x = clampf(roller.position.x+speed*dt,-7,7)
	furthest = maxf(furthest,roller.position.x)
	surface()
	player.carried(roller.to_global(Vector3(0,2.46,0)),0,dt)
	player.hint.emit("W 前进　S 倒车　E 随时下车　还差 %.1f 米"%(7-furthest))
	return furthest>=7

func cleanup() -> void:
	section = -1
