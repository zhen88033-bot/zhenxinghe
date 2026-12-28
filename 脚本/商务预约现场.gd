extends RefCounted
## J2车主查勘预约／K1租客带看／K3新居来访独立走点；所有客户与同事真实经过现场。
const Book := preload("res://脚本/服务预约账.gd")
const Errands := preload("res://脚本/派出所差事.gd")
var id := -1
var phase := 0
var wait_ := 0.0
var worker := Errands.Walker.new()
var guest := Errands.Walker.new()
var route: Array[Vector3] = []
var labels: Array[String] = []
var tool: MeshInstance3D
var evidence_done:=0

func cancel(u) -> void:
	if id<0: return
	id=-1
	phase=0
	wait_=0
	if worker.actor: worker.actor.hide()
	if tool: tool.hide()
	if guest.actor: guest.actor.hide()
	if u.door_leaf: u.door_leaf.rotation.y=PI/2

func tick(u,dt: float) -> void:
	if not u.boss_in() or u.post.duty or u.post.piece or u.post.trying or not u.world.in_city:
		cancel(u)
		return
	var req := Book.peek(u.post.row())
	if id>=0 and req.get("id",-1)!=id: cancel(u)
	if id<0:
		if req.is_empty(): return
		id=req.id
		phase=0
		wait_=0
		evidence_done=0
		if not worker.actor:
			worker.actor=u._person(true,"会计",36,920+u.kind)
			guest.actor=u._person(false,"工厂工人",43,930+u.kind)
			var mesh:=BoxMesh.new()
			mesh.size=Vector3(.10,.17,.035) if u.kind==0 else Vector3(.13,.025,.06)
			tool=MeshInstance3D.new()
			tool.mesh=mesh
			var mat:=StandardMaterial3D.new()
			mat.albedo_color=Color("34454d") if u.kind==0 else Color("b89b56")
			tool.material_override=mat
			u.add_child(tool)
			tool.name="Npc查勘记录器" if u.kind==0 else "Npc带看钥匙"
		worker.at=Vector3(-.9,0,2.5)
		guest.at=Vector3(1.4,0,4)
		for a in [worker,guest]:
			a.actor.show()
			u._pose(a)
		match u.kind:
			0:
				route=[Vector3(2.7,0,3.7),Vector3(-2.75,0,3.7),Vector3(-2.75,0,6.1),Vector3(-2.75,0,3.6),Vector3(2.43,0,3.5),Vector3(-.9,0,2.5)]
				labels=["接车主事故单","到左侧","查勘左侧外观","绕车回通道","记录后侧外观","交回记录"]
			1,2:
				route=[Vector3(0,0,3.5),Vector3(0,0,7.5),Vector3(0,0,9.3),Vector3(.3,0,12.6),Vector3(-.3,0,11.2),Vector3(0,0,9.3),Vector3(0,0,7.5),Vector3(0,0,2.5)]
				labels=["沟通预约需求","接钥匙到门口","进门带看","采光与厨卫","介绍预算","离开房间","还钥匙","登记本次带看"]
				if u.kind==1: labels[4]="按预算推荐 "+["基础租","家具配套"][req.kind]
				else:
					labels[0]="沙盘介绍 %d 号楼"%(req.kind+1)
					route[3]=Vector3(1.1,0,12.7)
					route[4]=Vector3(-1.05,0,12.7)
					labels[3]="样板间厨房"
					labels[4]="样板间卧室"
	if phase>=route.size(): return
	var at:=route[phase]
	if u.kind in [1,2] and phase>=1: u.door_leaf.rotation.y=PI/2
	var arrived: bool=u._go(worker,at,1.75,dt)
	if u._awake: u._pose(worker)
	tool.show()
	tool.global_transform=worker.actor.hands[1].global_transform.translated_local(Vector3(0,.04,-.04))
	# 车主在原现场等候，租客随同人员经过门洞而非穿墙。
	var gto:=Vector3(2.7,0,3.7) if u.kind==0 else at+Vector3(.32,0,-.38 if phase in [2,3,4] else .35)
	var guest_here: bool=u._go(guest,gto,1.55,dt)
	if u._awake: u._pose(guest)
	u.board.text="同事 · "+labels[phase]
	if arrived and guest_here:
		wait_+=dt
		if u._awake: worker.actor.reach(1,Vector3(.17,1.06,-.37))
		if wait_>=1.15:
			wait_=0
			if u.kind==0 and phase in [2,4]: evidence_done+=1
			phase+=1
			if phase==route.size():
				if u.kind!=0 or evidence_done==2: Book.finish(u.post.row(true),id,"npc")
				u.board.text="本次预约已办，等候下一位"
				cancel(u)
