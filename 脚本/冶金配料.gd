extends RefCounted
const Feed := preload("res://脚本/冶金原料账.gd")
const Carry := preload("res://脚本/搬货.gd")
const BLUE := Color("294859")
const GOLD := Color("f4ac38")
const DIM := Color("566574")
var mill
var carrier := Carry.new()
var docks: Array[StaticBody3D] = []
var piles: Array[Node3D] = []
var displays: Array[Label3D] = []
var gates: Array[Node3D] = []
var instruction: Label3D
var load_index := -1
var destination := ""

func link(u) -> void:
	mill = u
	u.add_child(carrier)
	carrier.setup(u.player)
	u.player.life.restored.connect(reset)
	for i in 3:
		var site = u.get_parent().get_node_or_null(Feed.SOURCES[i])
		if site:
			var target: Vector3 = site.transform*site.gate
			u.hud.atlas.places[Feed.GOODS[i]+"·领运"] = u.hud.atlas._city+Vector2(target.x,target.z)

func reset() -> void:
	if destination!="" and mill.hud.atlas.destination==destination: mill.hud.atlas.clear()
	destination = ""
	carrier.clear()
	load_index = -1

func pickup(i:int,crew) -> void:
	if carrier.held or Feed.waiting(Feed.book(mill.player.life),i)<=0: return
	if crew.out_spot.global_position.distance_to(mill.player.global_position)>3.6: return
	var title: String = Feed.GOODS[i]
	var why := carrier.take({"title":title,"tag":title,"down_words":"取消自运，退回矿区黄架","down":reset})
	if why:
		mill.post.say(why)
		return
	load_index = i
	var atlas = mill.hud.atlas
	if not atlas.target.is_finite():
		var local: Vector3 = mill.transform*(docks[i].position+Vector3.FORWARD*1.6)
		destination = "枕钢配料站 "+letter(i)+" · "+title
		atlas.navigate(atlas._city+atlas.flat(local),destination)
	carrier._node.mesh = crew.racks[Feed.PRODUCTS[i]][0].mesh
	mill.post.say("已领%s，可抱货上车。到枕钢冶金联合厂左侧 %s 仓按 E 卸货。"%[title,letter(i)],6)

func letter(i:int) -> String: return ["A","B","C"][i]

func prompt(i:int) -> String:
	if load_index>=0: return "卸下"+Feed.GOODS[i] if load_index==i else "请去 "+letter(load_index)+" 仓卸货"
	if mill.post.piece and mill.post.piece.charge<3: return "开启"+Feed.GOODS[i]+"给料闸"
	return "查询"+Feed.GOODS[i]+"货源"

func operate(i:int) -> void:
	if mill.player.global_position.distance_to(docks[i].global_position)>3.6: return
	var d := Feed.book(mill.player.life)
	if load_index>=0:
		if load_index!=i:
			mill.post.say(prompt(i))
			return
		if not carrier.held or mill.player.spare!=carrier._down or Feed.waiting(d,i)<=0: return
		d.received[i-1] += 1
		reset()
		mill.player.life.data.cash += 68
		mill.post.say("%s签收一箱，运费 ¥68，可供 %d 炉"%[Feed.GOODS[i],Feed.left(mill.player.life,i)])
	elif mill.post.piece and mill.post.piece.charge<3:
		if not mill.hands_full(): mill.post.piece.feed(i)
	else:
		if i==0:
			mill.post.say("北山四种铁矿料送到厂门左侧签收棚，每炉用一箱。现有 %d 炉。"%Feed.left(mill.player.life,0))
			return
		mill.post.say("%s · %s复核台旁待运 %d 箱，厂内余 %d 炉"%[Feed.GOODS[i],Feed.SOURCES[i],Feed.waiting(d,i),Feed.left(mill.player.life,i)],5)
	refresh()

func refresh() -> void:
	if not mill or not mill.player or not instruction: return
	var task = mill.post.piece
	var charging: bool = task!=null and task.charge<3
	instruction.text = "原 料 接 收    /    配 料 站" if not charging else "本炉顺序    "+task.sequence()
	for i in 3:
		var n := Feed.left(mill.player.life,i)
		piles[i].visible = n>0
		piles[i].scale.y = clampf(n/9.0,.15,1.0)
		var ready: bool = task!=null and task.order.find(i)<task.charge
		var current: bool = charging and task.order[task.charge]==i
		gates[i].position.y = .43 if ready else 0.0
		displays[i].text = "%s  %s    %d 炉\n%s"%[letter(i),Feed.GOODS[i],n,"已给料" if ready else "缺料" if n==0 else "按 E 给料" if current else "待命"]
		displays[i].modulate = Color("ff8961") if n==0 else Color("72ffbf") if current or ready else Color.WHITE

func build(u) -> void:
	mill = u
	var s := Shaper.quick()
	# 新料仓位于轨道止挡与操作廊之间，面向南侧进厂人行道的反向通道。
	s.box(-36,5.3,-27.9,-23,5.58,-25.7,Shaper.CORRUGATED,BLUE)
	s.box(-36,4.63,-27.97,-23,5.36,-27.83,Shaper.METAL,BLUE)
	s.box(-36,4.63,-25.85,-23,5.36,-25.7,Shaper.METAL,BLUE)
	instruction = u._word("",Vector3(-29.5,5,-28),.36,Color.WHITE,PI)
	for j in 4:
		var x := -35.7+4.1*j
		s.solid_box(x-.11,.13,-27.8,x+.11,5.48,-27.56,Shaper.METAL,BLUE)
		for k in 5: s.box(x-.12,.28+k*.28,-27.82,x+.12,.42+k*.28,-27.55,Shaper.METAL,GOLD)
	for i in 3:
		var x := -25.45-4.1*i
		var z := -26.95
		s.at(x,0,z)
		s.solid_box(-1.7,.12,-.85,1.7,1.07,.85,Shaper.CONCRETE,DIM)
		for side in [-1,1]:
			s.box(side*1.59-.08,1,-.85,side*1.59+.08,4.2,.85,Shaper.METAL,BLUE)
			s.box(-1.55,1,side*.75-.055,1.55,2.1,side*.75+.055,Shaper.METAL,DIM)
		for h in [2.22,4.12]:
			s.box(-1.61,h,.72,1.61,h+.09,.83,Shaper.METAL,DIM)
		for j in 6:
			s.box(-1.52+j*.58,2.2,.74,-1.47+j*.58,4.14,.8,Shaper.METAL,DIM)
		s.box(-.92,4.56,-.81,.92,4.62,-.59,Shaper.GLOW,Color("fff1c3"))
		s.box(-1.62,2.06,-.85,1.62,2.16,.85,Shaper.METAL,GOLD)
		s.box(-1.5,1.0,-.96,1.5,1.98,-.85,Shaper.METAL,Color("152633"))
		s.box(-.8,.21,-.94,.8,.94,-.86,Shaper.METAL,Color("111b22"))
		s.pop()
		var pile := Shaper.quick()
		var rng := RandomNumberGenerator.new()
		rng.seed = 807+i
		# 共用网格边缘，物料表面连续，料位由剩余炉数驱动。
		var previous: Array[Vector3] = []
		for row in 11:
			var line: Array[Vector3] = []
			for col in 23:
				var a := (col-11)/11.0
				var b := (row-5)/5.0
				var h := 1.55-.61*a*a-.56*absf(b)+rng.randf_range(-.14,.14)
				line.append(Vector3(1.5*a,h,.68*b))
				if row>0 and col>0:
					var normal := (line[col-1]-previous[col-1]).cross(previous[col]-previous[col-1]).normalized()
					pile.quad(previous[col-1],line[col-1],line[col],previous[col],normal,Shaper.PLAIN,Feed.COLORS[i].lightened(rng.randf_range(0,.09)))
			if row==0:
				for j in 22:
					pile.quad(line[j]*Vector3(1,0,1),line[j],line[j+1],line[j+1]*Vector3(1,0,1),Vector3.FORWARD,Shaper.PLAIN,Feed.COLORS[i])
			previous = line
		var heap = u._done(pile,"仓存",220)
		heap.position = Vector3(x,2.12,z)
		piles.append(heap)
		var shutter := Shaper.quick()
		for k in 5: shutter.box(-.73,.25+k*.125,-.03,.73,.35+k*.125,.03,Shaper.METAL,GOLD)
		var gate = u._done(shutter,"给料闸",95)
		gate.position = Vector3(x,0,z-.98)
		gates.append(gate)
		displays.append(u._word("",Vector3(x,1.49,z-.98),.21,Color.WHITE,PI))
		docks.append(Carry.handle(u,Vector3(x,.3,z-1.03),Vector3(3,1.84,.4),prompt.bind(i),operate.bind(i)))
	u._done(s,"配料站",320)
	u._word("←  A B C 原料仓   /   卸货给料请绕至背面",Vector3(-29.5,4.94,-25.66),.34)
	refresh()
