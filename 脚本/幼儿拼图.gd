extends "res://脚本/幼儿道具.gd"
## 手里有对应实体才可拼入凹槽；同伴来取一块、拿到板边实际落槽。
const Actor := preload("res://脚本/旅人.gd")
const Book := preload("res://脚本/童年活动账.gd")
const Story := preload("res://脚本/人生档案.gd")
const Npc := preload("res://脚本/NPC人生接入.gd")
const SHAPES:=["圆形","方形","三角形"]
const TONES:=["e7a856","68b8b0","be8cce"]
class HeldPiece extends Node3D:
	var puzzle
	func prompt()->String: return "放回手中的拼图片"
	func use()->void:
		if is_instance_valid(puzzle): puzzle.return_piece()
	func over(other)->bool:
		return is_instance_valid(puzzle) and other not in puzzle.receive
var hand: HeldPiece
var board:Node3D
var tray:Node3D
var sources:Array[Vector3]=[]
var slots:Array[Vector3]=[]
var pieces:Array[MeshInstance3D]=[]
var fields:Array[StaticBody3D]=[]
var pickups:Array[StaticBody3D]=[]
var receive:Array[StaticBody3D]=[]
var title:Label3D
var placed:Array[int]=[]
var held := -1
var partner := -1
var npc_piece := -1
var npc_phase := ""
var npc_carried := false
var npc_time := 0.0
var npc_placed := false
var invited := false
var finished := false
var session_day := -1
var play_enabled := false
func shape(parent:Node3D,at:Vector3,i:int,color:String,size:=.17)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	match i:
		0: 
			var mesh:=CylinderMesh.new()
			mesh.top_radius=size*.52;mesh.bottom_radius=size*.52;mesh.height=.06
			m.mesh=mesh
		1:
			var mesh:=BoxMesh.new()
			mesh.size=Vector3(size,.06,size)
			m.mesh=mesh
		2:
			var mesh:=CylinderMesh.new()
			mesh.top_radius=size*.65;mesh.bottom_radius=size*.65;mesh.height=.06;mesh.radial_segments=3
			m.mesh=mesh
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color(color)
	m.material_override=mat
	parent.add_child(m)
	m.position=at
	return m
func setup(g)->void:
	kg=g
	life=g.life
	name="合作图形拼板"
	position=Vector3(kg.room_x+4.36,.0,-5.15)
	# 靠墙低矮架，过道留空。用原真实准星 E 交互，不锁玩家。
	board=Node3D.new()
	add_child(board)
	box(board,Vector3(0,.35,0),Vector3(.78,.66,1.14),"bc8a5d")
	box(board,Vector3(0,.70,0),Vector3(.85,.06,1.19),"f5dca5")
	tray=Node3D.new()
	add_child(tray)
	tray.position=Vector3(-.19,.74,.0)
	title=tag(board,Vector3(0,1.15,.0),"图形拼图 · 也可请朋友",.09)
	title.rotation.y=-PI/2
	for i in 3:
		var z:float=(i-1)*.32
		slots.append(Vector3(-.05,.745,z))
		sources.append(Vector3(.265,.745,z))
		shape(board,slots[i],i,"8a8375",.20)
		pieces.append(shape(self,sources[i]+Vector3.UP*.035,i,TONES[i]))
		pickups.append(item(self,sources[i]+Vector3.UP*.05,Vector3(.22,.18,.23),"拿"+SHAPES[i],pick.bind(i)))
		receive.append(item(self,slots[i]+Vector3.UP*.045,Vector3(.24,.17,.24),"拼入"+SHAPES[i],insert.bind(i)))
	box(self,Vector3(-.40,.755,.64),Vector3(.19,.05,.19),"75af8c")
	box(self,Vector3(-.40,.755,-.64),Vector3(.19,.05,.19),"d39b6d")
	fields.append(item(self,Vector3(-.40,.75,.64),Vector3(.26,.17,.22),"找小朋友一起拼",request_friend))
	fields.append(item(self,Vector3(-.40,.75,-.64),Vector3(.26,.17,.22),"收好拼图 / 再玩一轮",reset_game))
	tag(self,Vector3(-.40,.94,.63),"一起玩",.09).rotation.y=-PI/2
	tag(self,Vector3(-.40,.94,-.63),"收好",.09).rotation.y=-PI/2
	session_day=life.day.date
	enable(false)
func engaged()->bool: return not finished and (held>=0 or partner>=0 or invited or not placed.is_empty())
func near_at(at:Vector3,dist:=1.7)->bool:
	return play_enabled and kg.inside() and not life.player.locked and life.player.global_position.distance_to(to_global(at))<dist
func _sync()->void:
	for i in 3:
		pickups[i].collision_layer=2 if play_enabled and i not in placed and i!=held and i!=npc_piece and not finished else 0
		receive[i].collision_layer=2 if play_enabled and i not in placed and not finished else 0
	for f in fields: f.collision_layer=2 if play_enabled else 0
	title.text="三块都拼好了！" if finished else "图形拼图 · %d/3"%placed.size()
func pick(i:int)->void:
	if not near_at(sources[i]) or finished or held>=0 or i in placed or i==npc_piece or is_instance_valid(life.player.spare): return
	held=i
	hand=HeldPiece.new()
	hand.puzzle=self
	add_child(hand)
	life.player.spare=hand
	if kg.room.workshop.role>=0: kg.room.workshop.reset_role()
	_sync()
	say("拿着"+SHAPES[i]+"，移到同形状的槽里。想停就收好。")
func insert(i:int)->void:
	if not near_at(slots[i]) or finished or i in placed: return
	if held!=i:
		if held>=0: say("形状不合，换同样的凹槽。")
		return
	placed.append(i)
	pieces[i].position=slots[i]+Vector3.UP*.055
	pieces[i].rotation=Vector3.ZERO
	held=-1
	_release_hand()
	Foley.play(self,Foley.BLOCKS,-9.0)
	_complete()
	_sync()
func request_friend()->void:
	if not near_at(Vector3(-.4,.75,.64)) or finished or held>=0: return
	if partner>=0:
		say("小朋友已经来帮你拿形状了。")
		return
	invited=true
	if kg.room.workshop.role>=0: kg.room.workshop.reset_role()
	say("找一位小朋友，和他一起完成图形拼板。")
func interact(i:int)->bool:
	if not invited or not play_enabled or finished or i==kg._grab or i<0 or i>=kg.kids.size(): return false
	var k: Array=kg.kids[i]
	if not is_instance_valid(k[0]) or not k[0].visible: return false
	if life.player.global_position.distance_to(k[0].global_position)>3.0: return false
	for n in range(2,-1,-1):
		if n not in placed and n!=held:
			npc_piece=n
			break
	if npc_piece<0: return false
	invited=false
	partner=i
	npc_phase="去取"
	npc_time=0.0
	npc_carried=false
	var p:Vector3=kg.to_local(to_global(sources[npc_piece]+Vector3(-.8,-.72,0)))
	kg.act(k[0],kg._route(k[0].position,p)+[{"m":"伸手","d":6.0,"yaw":kg._yaw_to(p,kg.to_local(to_global(sources[npc_piece])))}])
	_sync()
	say(k[1].n+"：我来拿"+SHAPES[npc_piece]+"！")
	return true
func _complete()->void:
	if placed.size()!=3 or finished: return
	finished=true
	var s:Dictionary=kg.story()
	if Book.record(s,"拼图",life.day.date):
		life.player.life.change(5,4)
		if Book.read(s).counts["拼图"]==1: Story.remember(s,life.day.date,"我把圆形、方形和三角形都拼进了对应的槽。")
		if Book.read(s).counts["拼图"]==3: Story.remember(s,life.day.date,"几次拼图之后，我开始喜欢形状和构造。")
	if npc_placed and partner>=0 and Book.record(s,"合作",life.day.date):
		var info:Dictionary=kg.kids[partner][1]
		info.f=mini(100,info.f+5)
		var np:=Npc.mate(life.player.life,s,info,kg.npc_school(),life.day.date)
		Npc.encounter(life.player.life,np,life.day.date,kg.npc_school(),"合拼三形拼图","同学","合作")
		kg._befriend(info)
		if Book.read(s).counts["合作"]==1: Story.remember(s,life.day.date,"和"+info.n+"一起把图形拼齐了。")
		say(info.n+"：我们一起拼完了！")
	else: say("圆、方、三角都放对了！")
func tick(dt:float)->void:
	if not play_enabled: return
	if session_day!=life.day.date:
		session_day=life.day.date
		reset_game()
	if not kg.inside() or life.player.global_position.distance_to(global_position)>9:
		if held>=0 or partner>=0 or invited: reset_game()
		return
	if held>=0:
		var p:Player=life.player
		pieces[held].global_position=p._avatar.hands[1].global_position if p.third_person else p.cam.to_global(Vector3(.24,-.18,-.52))
		pieces[held].rotation.y+=dt*.25
	if partner>=0 and npc_piece>=0 and npc_phase!="":
		var a:Actor=kg.kids[partner][0]
		var at:Vector3=kg.to_local(to_global((sources[npc_piece] if npc_phase=="去取" else slots[npc_piece])+Vector3(-.8,-.72,0)))
		if npc_carried: pieces[npc_piece].global_position=a.hands[1].global_position
		if a.position.distance_to(at)<.45:
			npc_time+=dt
			if npc_time<.7: return
			npc_time=0.0
			if npc_phase=="去取":
				npc_carried=true
				npc_phase="去拼"
				var target:Vector3=kg.to_local(to_global(slots[npc_piece]+Vector3(-.8,-.72,0)))
				kg.act(a,kg._route(a.position,target)+[{"m":"伸手","d":5.0,"yaw":kg._yaw_to(target,kg.to_local(to_global(slots[npc_piece])))}])
			else:
				placed.append(npc_piece)
				pieces[npc_piece].position=slots[npc_piece]+Vector3.UP*.055
				pieces[npc_piece].rotation=Vector3.ZERO
				npc_carried=false;npc_placed=true;npc_phase=""
				Foley.play(self,Foley.BLOCKS,-9.0)
				_complete()
				_sync()
func _release_hand()->void:
	if is_instance_valid(hand):
		if is_instance_valid(life.player) and life.player.spare==hand: life.player.spare=null
		hand.queue_free()
	hand=null
func return_piece()->void:
	if held<0:return
	pieces[held].position=sources[held]+Vector3.UP*.035
	pieces[held].rotation=Vector3.ZERO
	held=-1
	_release_hand()
	_sync()
func _exit_tree()->void:
	if is_instance_valid(hand) and is_instance_valid(life) and is_instance_valid(life.player) and life.player.spare==hand:life.player.spare=null
func reset_game()->void:
	_release_hand()
	if partner>=0 and partner<kg.kids.size() and kg._acts.has(kg.kids[partner][0]):
		kg._acts.erase(kg.kids[partner][0])
		kg._settle(kg.kids[partner][0])
	placed.clear()
	held=-1;partner=-1;npc_piece=-1;npc_phase="";npc_time=0.0;npc_carried=false;npc_placed=false;invited=false;finished=false
	for i in pieces.size():
		pieces[i].position=sources[i]+Vector3.UP*.035
		pieces[i].rotation=Vector3.ZERO
	_sync()
func enable(on:bool)->void:
	play_enabled=on
	if not on and not pieces.is_empty(): reset_game()
	super(on)
	if not pieces.is_empty(): _sync()
