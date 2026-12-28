extends RefCounted
## C6 机械厂职业发展。旧车工计件照常，额外证据来自玩家真实工序及实体管理交接。
const Progress:=preload("res://脚本/代表职业账.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const Hall:=preload("res://脚本/厂房内景.gd")
const Book:=preload("res://脚本/制造订单账.gd")
const F:=Hall.F
const CAL:=Vector3(-9.65,F,-46.2)
const DESK:=Vector3(12.9,F,-25.30)
const RECEIPT:=Vector3(-8.12,F+1.15,-27.25)
const SUPERVISOR:=Vector3(17.92,F+.78,-23.04)
var unit
var root:Node3D
var face:Label3D
var report:Label3D
var dial:MeshInstance3D
var cal_spots:Array[StaticBody3D]=[]
var orders_spots:Array[StaticBody3D]=[]
var choice_spots:Array[StaticBody3D]=[]
var approve_spot:StaticBody3D
var dispatch_spot:StaticBody3D
var sign_spot:StaticBody3D
var cancel_spot:StaticBody3D
var slip:Node3D
var slip_mesh:MeshInstance3D
var slip_stamp:MeshInstance3D
var slip_text:Label3D
var chosen:=-1
var phase:=0 # 0 无单，1 实际领单，2 交到订单工友，3 工友真交货，4 持签收联待核验
var local_day:=-1
var expected_seq:=0
var assigned:=false
var received_variant:=-1
var selected_variant:=-1
var plan:=false
var pointer:=0
var target:=0
var measured:=false
var slow:=0.0
func link(owner)->void:
	unit=owner
	if valid_site():unit.player.life.restored.connect(reset)
func valid_site()->bool:return unit!=null and unit.info.id=="C6"
func day()->int:return unit.world.day_night.date
func rank()->int:return Progress.row(unit.player.life,"工人").rank
func mark(event:String,token:String)->bool:return Progress.mark(unit.player.life,"工人",event,day(),token)
func calibrated()->bool:
	return valid_site() and "设备调整|C6:校验:%d"%day() in Progress.row(unit.player.life,"工人").today and Progress.row(unit.player.life,"工人").last==day()
func _tell(s:String)->void:unit.post.say(s,5)
func _working()->bool:return valid_site() and unit.ready_ and unit.world.in_city and unit.open_now() and unit.post.duty and not unit.post.trying and not unit.player.flying and not unit.player.riding and not unit.player.locked and not unit.outage and unit.running
func _near(n:Node3D)->bool:return _working() and is_instance_valid(n) and unit.player.global_position.distance_to(n.global_position)<2.9
func _free()->bool:return unit.post.piece==null and not is_instance_valid(unit.player.spare)
## 只有正在实体管理区域或持有效派工文件时暂停自动派下一件；离开后原岗位继续。
func hold_assignment()->bool:
	if not valid_site() or not unit.world.in_city:return false
	if phase>0:return true
	var p:Vector3=unit.to_local(unit.player.global_position)
	return (p.z>-26.0 and p.z<-20.0 and p.x>10.0 and p.x<22.0) or p.distance_to(CAL)<3.2
func _spot(at:Vector3,size:Vector3,label:String,fn:Callable)->StaticBody3D:return Spot.make(root,at,size,label,fn)
func _label(at:Vector3,s:String,h:=.13,yaw:=0.0)->Label3D:return unit._word(s,at,h,Color("ebf4e8"),yaw,root)
func _mesh(at:Vector3,size:Vector3,c:Color)->MeshInstance3D:
	var m:=MeshInstance3D.new();var b:=BoxMesh.new();b.size=size;var a:=StandardMaterial3D.new();a.albedo_color=c;b.material=a;m.mesh=b;m.position=at;root.add_child(m);return m
func setup()->void:
	if not valid_site():return
	root=Node3D.new();root.name="机械厂职业实物工作站";unit._inner.add_child(root)
	# 游戏模拟仪表，不更改真实机器工艺参数或伪造产量。
	var s:=Shaper.quick()
	s.solid_box(CAL.x-.44,F,CAL.z-.23,CAL.x+.44,F+1.06,CAL.z+.23,Shaper.INDUSTRIAL_PAINT,Color("506b69"))
	s.box(CAL.x-.38,F+1.06,CAL.z-.22,CAL.x+.38,F+1.63,CAL.z+.07,Shaper.INDUSTRIAL_STEEL,Color("354849"))
	root.add_child(s.build("模拟机床检验仪"))
	face=_label(CAL+Vector3(0,1.39,.09),"",.092)
	dial=_mesh(CAL+Vector3(0,1.12,.13),Vector3(.07,.045,.04),Color("e9bd76"))
	for i in 3:
		var p:=CAL+Vector3(-.28+.28*i,1.04,.19)
		_mesh(p+Vector3.UP*.045,Vector3(.18,.09,.10),Color("83a89c") if i==2 else Color("b6c5c4"))
		cal_spots.append(_spot(p,Vector3(.22,.18,.16),["模拟读数-","模拟读数+","核验仪表零位"][i],_calibrate.bind(i)))
	# 办公室侧墙下的薄桌；不挡原门与栾师傅办公桌。
	s=Shaper.quick();s.solid_box(11.3,F+.76,-25.62,14.53,F+.84,-25.02,Shaper.WOOD,Color("b39773"))
	for x in [11.4,14.4]:s.solid_box(x-.05,F,-25.53,x+.05,F+.76,-25.12,Shaper.METAL,Color("49686a"))
	root.add_child(s.build("真实生产值班文件台"))
	_mesh(DESK+Vector3(0,1.12,-.20),Vector3(3.15,.43,.045),Color("31494a"))
	report=_label(DESK+Vector3(0,1.12,-.171),"",.079)
	for i in 2:
		var p:=DESK+Vector3(-.90+1.2*i,.84,.12)
		_mesh(p+Vector3.UP*.04,Vector3(.48,.06,.30),Color("d0a567") if i==0 else Color("85a6bd"))
		orders_spots.append(_spot(p,Vector3(.54,.18,.33),["领急单协作卡","领常单协作卡"][i],_take_order.bind(i)))
		_label(p+Vector3(0,.20,.12),["急单","常单"][i],.085)
	for i in 2:
		var p:=SUPERVISOR+Vector3(-1.12+.56*i,0,.02)
		_mesh(p+Vector3.UP*.04,Vector3(.35,.06,.23),Color("779783") if i==0 else Color("bc915f"))
		choice_spots.append(_spot(p,Vector3(.42,.20,.25),["核对绿环签","核对橙环签"][i],_review.bind(i)))
	approve_spot=_spot(SUPERVISOR,Vector3(.45,.22,.26),"栾师傅：交验值班单／申请实际晋升",_approve)
	_mesh(SUPERVISOR+Vector3.UP*.04,Vector3(.40,.06,.24),Color("e4e0ce"))
	cancel_spot=_spot(DESK+Vector3(1.27,.84,.13),Vector3(.35,.22,.27),"撤回未完成协作卡",reset)
	_mesh(DESK+Vector3(1.27,.87,.13),Vector3(.30,.07,.22),Color("bc8872"))
	# 交接点贴近现有真正订单工友台，而非另造一个生产工位。
	dispatch_spot=_spot(Vector3(-10.9,F+.85,-27.17),Vector3(.44,.22,.27),"把真实订单协作卡交给工友",_dispatch)
	_mesh(dispatch_spot.position+Vector3.UP*.03,Vector3(.38,.06,.22),Color("d5bd7d"))
	sign_spot=_spot(RECEIPT,Vector3(.42,.22,.23),"领取已完成批次的签收回执",_receipt)
	_mesh(RECEIPT+Vector3.UP*.025,Vector3(.39,.05,.20),Color("8eb1a6"))
	slip=Node3D.new();slip.name="真实协作与签收文件";root.add_child(slip)
	var m:=BoxMesh.new();m.size=Vector3(.34,.035,.25);var mat:=StandardMaterial3D.new();mat.albedo_color=Color("ece8d5");m.material=mat
	slip_mesh=MeshInstance3D.new();slip_mesh.mesh=m;slip.add_child(slip_mesh)
	slip_stamp=_mesh(Vector3(0,.024,-.068),Vector3(.24,.018,.044),Color("b6a478"));slip_stamp.reparent(slip,false)
	slip_text=unit._word("",Vector3(0,.036,.035),.035,Color("264046"),0,slip);slip_text.rotation.x=-PI/2
	slip.hide()
	local_day=-1;tick(.5)
func _calibrate(i:int)->void:
	if i<0 or i>=cal_spots.size() or not _near(cal_spots[i]) or not _free():return
	if i!=2:
		pointer=clampi(pointer+(-1 if i==0 else 1),-3,3);measured=true
	elif not measured or pointer!=target:
		_tell("先对照模拟仪表参考标记，用实体按钮调整至同格，再确认；不影响真实产量。")
	elif mark("设备调整","C6:校验:%d"%day()):
		_tell("模拟车床零位已确认；本日普通件游戏进给速度会更稳定，仍须本人操作到标记。")
	else:_tell("今日设备核验已记录。")
	_update()
func _take_order(i:int)->void:
	if not _near(orders_spots[i]) or not _free() or phase!=0:return
	if rank()<1:
		_tell("先完成实际加工、质检并经过设备核验，在栾师傅处晋升技师。");return
	if unit.orders.pending(i)<=0:
		_tell("该订单已经完成或被占用，先看实际剩余量。");return
	chosen=i;phase=1;plan=rank()>=2
	slip.show();_carry(false)
	_tell("抱着实体协作卡去真实订单工作岛；工友接单并实际完工后才能领取回执。")
	_update()
func _carry(receipt:bool)->void:
	var stamp:=slip_stamp.mesh.material as StandardMaterial3D
	stamp.albedo_color=unit.orders.colors[received_variant] if receipt else Color("d0a567") if chosen==0 else Color("85a6bd")
	slip_text.text=("%s #%d"%[unit.orders.glyphs[received_variant],expected_seq]) if receipt else ["急单派工","常单派工"][chosen]
	unit.tool.hold=Vector3(0,-.62,.60);unit.tool.turn=0;unit.tool.grip=.19
	unit.tool.take(slip,func()->String:return "放弃本次"+("回执" if receipt else "协作卡"),reset,reset)
func _dispatch()->void:
	if not _near(dispatch_spot) or phase!=1 or unit.tool.thing!=slip or rank()<1:return
	if unit.orders.pending(chosen)<=0:
		_tell("当前订单已经由同事接走，不能重复占单。撤回再选。");return
	unit.tool.free_hands();slip.hide();phase=2;expected_seq=0;assigned=false
	_tell("工友收下实际派工卡，会在现有合格品与库存允许时按单完成真实专线、封签及验收。")
	_update()
## 只改变下一次真实订单选择的优先级，不挪用已预留订单、不制造库存。
func preferred()->int:
	return chosen if phase==2 and not assigned and local_day==day() and unit.orders.pending(chosen)>0 else -1
func npc_assigned(i:int)->void:
	if phase==2 and local_day==day() and chosen==i and not assigned:assigned=true;_update()
func npc_cancelled(i:int)->void:
	if phase==2 and chosen==i:assigned=false
## 唯一由真实 NPC 订单物理交验后调用。
func npc_completed(i:int,seq:int,v:int)->void:
	if phase!=2 or not assigned or local_day!=day() or chosen!=i or seq<=0:return
	expected_seq=seq;received_variant=v;phase=3
	_update()
func _receipt()->void:
	if not _near(sign_spot) or not _free() or phase!=3:return
	phase=4;slip.show();_carry(true)
	_tell("实物签收联：%s，已实际完工批次 %d。带到栾师傅办公桌，选择相符环色，再交验。"%[unit.orders.glyphs[received_variant],expected_seq])
	_update()
func _review(i:int)->void:
	if phase!=4 or unit.tool.thing!=slip or not _near(choice_spots[i]):return
	selected_variant=i;_tell("已选择核对标识，交验前可随时更正。");_update()
func _approve()->void:
	if not _near(approve_spot) or not unit.boss_near() or not unit.boss_in():return
	if phase==4 and unit.tool.thing==slip:
		if selected_variant!=received_variant:
			_tell("签收联环色不符，不能确认。请按真实标签核对。");return
		var row:Dictionary=unit.orders.row()
		if local_day!=day() or expected_seq<=0 or row.done[chosen]<expected_seq:
			_tell("这份旧回执不能证明当前真实订单。");reset();return
		var token:="C6:订单:%d:%d:%d"%[day(),chosen,expected_seq]
		var a:=mark("班组协作",token)
		var b:=mark("批次复核",token)
		var c:=mark("生产计划",token) if plan and rank()>=2 else false
		reset()
		_tell("实际批次复核通过。协作%s，复核%s，计划%s；不重复发薪、不造货。"%[str(a),str(b),str(c)])
	elif phase==0 and _free():
		if Progress.advance(unit.player.life,"工人",day(),true):
			_tell("栾师傅确认职业晋升： "+Progress.rank_name(unit.player.life,"工人")+"。仍按原工种实际计件；这不是工厂所有权。")
		else:_tell(Progress.status(unit.player.life,"工人"))
	_update()
func reset()->void:
	if is_instance_valid(slip):
		if unit.tool.thing==slip:unit.tool.free_hands()
		slip.hide()
	chosen=-1;phase=0;expected_seq=0;received_variant=-1;selected_variant=-1;plan=false;assigned=false
func fold()->void:
	reset();root=null;face=null;report=null;slip=null;slip_stamp=null;slip_text=null;dial=null;cal_spots.clear();orders_spots.clear();choice_spots.clear()
	local_day=-1
func tick(dt:float)->void:
	if not is_instance_valid(root):return
	if local_day!=day():
		reset();local_day=day();target=posmod(day(),7)-3;pointer=0 if target!=0 else 1;measured=false;_update()
	if phase!=0 and (not unit.post.duty or not unit.open_now() or not unit.world.in_city or unit.post.piece!=null):
		reset();_update()
	slow-=dt
	if slow<=0:slow=.5;_update()
func _update()->void:
	if not is_instance_valid(root):return
	face.text="游戏模拟零位\n当前 %d  参考 %d"%[pointer,target]+("\n已校验 · 进给稳定" if calibrated() else "")
	dial.position.x=CAL.x+pointer*.084
	var status:=Progress.status(unit.player.life,"工人")
	var row:Dictionary=unit.orders.row()
	report.text="%s\n实单 急 %d/2 常 %d/3 | 合格待装 %d 箱 %d\n%s"%[Progress.rank_name(unit.player.life,"工人"),row.done[0],row.done[1],unit.crew.passed,unit.crew.boxes,["取文件到工友","手持协作卡","等待真实工友完工","领签收回执","核对环色交导师"][phase]]
	approve_spot.label="交验实际签收／"+status
	for i in 2:orders_spots[i].label=("签发实际生产计划" if rank()>=2 else "领取实际班组协作")+[" · 急单"," · 常单"][i]
	report.text+="\n急14:30前 %d / 常21:30前 %d"%[row.ontime[0],row.ontime[1]]
	if plan and phase==1:report.text+="\n计划优先 "+unit.orders.title(chosen)
	dispatch_spot.collision_layer=2 if phase==1 else 0
	sign_spot.collision_layer=2 if phase==3 else 0
	for n in choice_spots:n.collision_layer=2 if phase==4 else 0
	cancel_spot.collision_layer=2 if phase!=0 else 0
