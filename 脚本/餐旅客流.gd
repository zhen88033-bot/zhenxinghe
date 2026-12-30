extends Node3D
## 店内真实客人、同事和交付账。所有工作都在同一店面，玩家不被拴在流程中。
const Book := preload("res://脚本/餐旅营业账.gd")
const Job := preload("res://脚本/餐旅活计.gd")
const Actor := preload("res://脚本/旅人.gd")
const Carry := preload("res://脚本/搬货.gd")
var unit
var ledger:Dictionary={}
var ticket:Dictionary={}
var serial:=0
var guest:Node3D
var worker:Node3D
var held:Node3D
var dish:Node3D
var station_prop:Node3D
var board:Label3D
var badge:Label3D
var order_line:Label3D
var totals:Label3D
var guest_mode:="无"
var wait:=0.0
var npc_wait:=0.0
var work_time:=0.0
var stride:=0.0
var counter:=0.0
var restocking:=false
var stock_box:Node3D
var stopped:=false

func setup(u)->void:
	unit=u
	ledger=Book.row(unit.player.life,String(unit.name),unit.kind)
	serial=ledger.served
	var at:Vector3=u.positions.get("boss",Vector3(0,1,-6))
	# 柜面朝本地 +Z。堂食店挂在传菜窗上方，宾馆给前台还卡牌留出高度。
	var s:=Shaper.quick()
	s.box(-.65,-.29,-.046,.65,.29,0,Shaper.WOOD,Color("683e29"))
	s.box(-.633,-.273,0,.633,.273,.004,Shaper.METAL,Color("d8ac69"))
	s.box(-.626,-.266,.004,.626,.266,.008,Shaper.PLAIN,Color("183b37"))
	s.box(-.626,.122,.008,.626,.266,.010,Shaper.PLAIN,Color("28534b"))
	s.box(-.57,-.026,.008,.57,-.022,.010,Shaper.PLAIN,Color("bd9965"))
	var panel:=s.build("营业看板")
	add_child(panel)
	panel.layers=1<<13 if unit.kind==4 else 1<<11
	panel.position=Vector3(0,.59,-6.59)
	if unit.kind==4:
		panel.position=Vector3(at.x+.81,.61,at.z+.047)
	elif unit.positions.has("pass_at"):
		var f:float=-at.x/1.74
		panel.position=Vector3(1.32*f,2.43,-5.04)
		panel.scale.x=minf(f,1.0)
		if unit.kind==5:
			Carry.text(self,"后 厨",Vector3(0,2.51,-5.04),.114,Color("ffdf99")).shaded=false
			Carry.text(self,"收 银",Vector3(-1.32*f,2.22,-5.04),.103,Color("ffdf99")).shaded=false
	elif unit.kind==14 and unit.positions.has("queue"):
		panel.position=Vector3(-1.29,.38,-2.285)
	var cream:=Color("fff4dc")
	var gold:=Color("ffce80")
	board=Carry.text(panel,"",Vector3(0,.195,.015),.084,cream)
	order_line=Carry.text(panel,"",Vector3(0,.05,.015),.092,gold)
	badge=Carry.text(panel,"",Vector3(0,-.088,.015),.070,cream)
	totals=Carry.text(panel,"",Vector3(0,-.198,.015),.070,cream)
	refresh()

# 长饮品配方及大额账目也要留在边框内，只在内容改变时测量。
func _line(label:Label3D,words:String,height:float)->void:
	if label.text==words:return
	var width:=label.font.get_string_size(words,HORIZONTAL_ALIGNMENT_CENTER,-1,label.font_size).x
	label.pixel_size=minf(height/label.font_size,1.15/maxf(width,1.0))
	label.text=words
func keep()->void:
	var d:=Book.data(unit.player.life,false)
	if d.has(String(unit.name)):
		ledger=d[String(unit.name)];return
	if d.size()<Book.MAX_SITES:
		ledger=Book.row(unit.player.life,String(unit.name),unit.kind,true)
func now()->int:return unit.world.day_night.date*24+floori(unit.world.day_night.hour)
func entry()->Vector3:
	if unit.kind in [5,7]:
		return Vector3(unit.positions.door.x,.11,.15)
	# 门内中轴，保留客人/玩家自由经过通道。
	var d:Vector3=unit.positions.door
	return Vector3(d.x*.30,.02,.15 if unit.kind!=4 else d.z-.4)
func queue_at()->Vector3:
	if unit.kind in [5,7]:
		return Vector3(.24*signf(unit.positions.serve.x),.11,-1.61)
	var v:Vector3=unit.positions.serve
	if unit.kind==14:return unit.positions.get("queue",Vector3(-.48,.02,-5.25))
	return Vector3(clampf(v.x*.76,-1.30,1.30),.02,v.z+.67)
func bed_at()->Vector3:
	var v:Vector3=unit.positions.get("bed",Vector3(-1,.5,-3))
	return Vector3(clampf(v.x*.55,-1.1,1.1),.02,v.z+.46)
func work_at(key:String)->Vector3:
	var pos:Vector3=unit.positions[key]
	if unit.kind==6:
		if key in ["pick","prep","cook"]:
			return Vector3(minf(-.68,pos.x),.11,-7.48)
		return Vector3(signf(pos.x)*.44,.11,pos.z)
	if unit.kind in [5,7]:
		match key:
			"cash":return Vector3(pos.x,.11,-4.33)
			"wash":return Vector3(pos.x*.57,.11,pos.z)
			"pick":return Vector3(pos.x*.56,.11,pos.z)
			"prep","cook":return Vector3(pos.x,.11,-6.72)
			"pass_at":return Vector3(pos.x*.78,.11,-5.88)
		return Vector3(signf(pos.x)*.28,.11,pos.z-.26)
	return Vector3(clampf(pos.x-signf(pos.x)*.58,-1.50,1.50),.02,pos.z+.14)
func character(name_:String,staff:bool,seed_:int)->Node3D:
	var a:=Actor.new()
	a.name=name_;a.gear=false;a.grown("餐饮工服" if staff else "居民",not staff,seed_,35,false)
	add_child(a)
	for m in a.find_children("*","MeshInstance3D",true,false):m.layers|=1<<13 if unit.kind==4 else 1<<11
	return a
func spawn_guest(where:Vector3)->void:
	if is_instance_valid(guest):return
	guest=character("等餐顾客" if unit.kind!=14 else "宾馆住客",false,abs(hash([unit.name,serial]))%999)
	guest.position=where
func ensure_worker()->void:
	if is_instance_valid(worker):return
	worker=character("自主作业同事",true,abs(hash([unit.name,81]))%999)
	worker.position=work_at("pick")
func move(a:Node3D,to:Vector3,dt:float,speed:=1.35)->bool:
	var d:=to-a.position;d.y=0
	if d.length()<.06:return true
	var next:=a.position.move_toward(to,speed*dt)
	# 不挤玩家，手头停一下继续走。不能靠点击跳过店内路径。
	if unit.room.to_global(next).distance_to(unit.player.global_position)<.52:
		a.pose(atan2(-d.x,-d.z),0,0,false,false);return false
	a.position=next;stride+=dt*6.5
	a.pose(atan2(-d.x,-d.z),0,stride,false,false,a==worker and is_instance_valid(held),false,false,Vector3(0,0,-1))
	return false
func work_move(to:Vector3,dt:float)->bool:
	if unit.kind in [5,7]:
		# 进出后厨先走中门，再沿两桌间的通道走。
		if (worker.position.z< -5.14)!=(to.z< -5.14):
			var rear:bool=worker.position.z< -5.14
			if absf(worker.position.x)>.07:
				move(worker,Vector3(0,.11,-5.93 if rear else -4.36),dt)
				return false
			move(worker,Vector3(0,.11,-4.36 if rear else -5.93),dt)
			return false
		return move(worker,to,dt)
	# 吧台前后不能穿过去；和原店员一样从侧边走到后场。
	if unit.kind==6 and absf(to.z-worker.position.z)>.1:
		var rear:bool=to.z< -6.64
		var from_rear:bool=worker.position.z< -6.64
		if rear!=from_rear:
			var side:float=1.50*signf(unit.positions.pick.x)
			if absf(worker.position.x-side)>.08:
				move(worker,Vector3(side,.11,-6.31 if rear else -7.48),dt);return false
			move(worker,Vector3(side,.11,-7.48 if rear else -6.31),dt);return false
	return move(worker,to,dt)
func clear_guest()->void:
	if is_instance_valid(guest):guest.queue_free()
	guest=null;guest_mode="无"
func make_ticket()->bool:
	if stopped or not ticket.is_empty() or restocking:return false
	keep()
	var clean:bool=unit.kind==14 and ledger.room=="待清理"
	if unit.kind==14 and ledger.room=="入住":return false
	if (unit.kind!=14 or clean) and ledger.stock<=0:return false
	serial+=1;wait=0;npc_wait=0
	ticket={id=serial,owner="",stage=0,started=false,served=false,paid=false,done=false,clean=clean,price=Book.price(unit.kind,serial-1),handoff=false}
	ticket.rows=Job.rows_for(unit.kind,unit.venue_title,clean)
	var base_item:String={5:"汤面" if "面" in unit.venue_title else "烧麦",7:"羊肉热菜",6:"咖啡" if "咖啡" in unit.venue_title else "奶茶",4:"餐盘饭菜",14:"单间入住"}[unit.kind]
	if unit.kind==14:
		ticket.item="退房布草" if clean else base_item
		ticket.price=Book.price(unit.kind,abs(hash(unit.name)))
		ticket.size=1.0
	else:
		var kind_idx:int=posmod(serial-1,Book.PRICES[unit.kind].size())
		ticket.item=["小份","标准","加量","套餐"][kind_idx]+base_item
		ticket.size=[.85,1.0,1.12,1.18][kind_idx]
		if unit.kind==6:
			# 每九份形成九种糖奶组合，旧价目、原料库存与份量不变。
			ticket.merge(Job.drink_order(serial))
			ticket.item+=" · 糖%d/奶%d份"%[ticket.sugar,ticket.milk]
	if not clean:
		spawn_guest(entry());guest_mode="入店"
	else:clear_guest()
	refresh();return true
func can_player()->bool:
	if ticket.is_empty():
		if is_instance_valid(guest) or restocking:return false
		make_ticket()
	return not ticket.is_empty() and ticket.owner=="" and not ticket.handoff
func claim_player()->Dictionary:
	if not can_player():return {}
	ticket.owner="player";clear_prop();refresh();return ticket
func can_step(q:Dictionary)->bool:
	return q==ticket and not q.is_empty() and (q.started or (unit.kind==14 and not q.clean) or ledger.stock>0)
func step_done(q:Dictionary,row:Array,at_stage:int,dose: int=-1)->bool:
	if q.is_empty() or q!=ticket or q.stage!=at_stage or at_stage<0 or at_stage>=q.rows.size() or q.rows[at_stage]!=row or not can_step(q):return false
	if Job.is_dose(row[3]):
		if unit.kind!=6 or not q.get("started",false) or dose!=int(q.get(row[3],-2)):return false
		q["measured_"+String(row[3])]=dose
	if unit.kind==6 and row[3]=="put" and (q.get("measured_sugar",-1)!=q.get("sugar",-2) or q.get("measured_milk",-1)!=q.get("milk",-2)):return false
	if not q.started:
		keep()
		if (unit.kind!=14 or q.clean) and not Book.use(ledger):return false
		q.started=true
	if row[1]=="serve" and row[3]=="put":
		q.served=true
		if unit.kind==14:
			if not Book.checkin(ledger,q,now()):return false
			guest_mode="往客房"
		elif unit.kind!=5:Book.paid(ledger,q)
		if unit.kind!=14:guest_mode="用餐";wait=0
	if row[3]=="cash":Book.paid(ledger,q)
	q.stage+=1;refresh();return true
func finish_ticket(q:Dictionary,by_player:bool)->bool:
	if q!=ticket or q.stage!=q.rows.size():return false
	if q.clean and not Book.cleaned(ledger):return false
	if not Book.completed(ledger,q,by_player):return false
	ledger.last=now()
	ticket={};clear_prop();clear_held();restocking=false
	if unit.kind!=14 and is_instance_valid(guest):guest_mode="离店"
	if is_instance_valid(dish):dish.queue_free();dish=null
	npc_wait=0;counter=4.0
	refresh();return true
func handed(q:Dictionary,item:Node3D=null)->bool:
	if q.is_empty() or q!=ticket or q.done:return false
	q.owner="";q.handoff=true
	# 玩家手中这份回到上一次取料台，同事先从台面接过实体，非凭空放下一盘。
	# 配制时空杯始终在手，连续量糖/奶并没有转交物件。
	var carry_stage: int=-1
	for i in range(q.stage-1,-1,-1):
		if q.rows[i][3]=="put":break
		if q.rows[i][3]=="take":
			carry_stage=i;break
		if not Job.is_dose(q.rows[i][3]):break
	if carry_stage>=0:
		q.recover=true;q.recover_stage=carry_stage
		var prev:Array=q.rows[carry_stage]
		if is_instance_valid(item):
			clear_prop();station_prop=item
			item.reparent(self,false);item.position=unit.positions[prev[1]];item.rotation=Vector3.ZERO
		else:put_prop(prev)
	# 同事接剩余工序，原料和已收的款不再重复登记。
	npc_wait=1.0;refresh()
	return is_instance_valid(item) and station_prop==item
func burnt(q:Dictionary)->bool:
	if q!=ticket or q.is_empty() or ledger.stock<=0:return false
	# 已使用的这份作废，重新取一份库存；不以报废次数发工钱。
	if not Book.spoiled(ledger) or not Book.use(ledger):return false
	refresh();return true
func clear_prop()->void:
	if is_instance_valid(station_prop):station_prop.queue_free()
	station_prop=null
func clear_held()->void:
	if is_instance_valid(held):held.queue_free()
	held=null
func put_prop(row:Array)->void:
	clear_prop()
	station_prop=Job._model(row[2])
	add_child(station_prop);station_prop.position=unit.positions[row[1]]
	station_prop.layers=1<<13 if unit.kind==4 else 1<<11
	if row[2] in ["烧麦","熟肉","饭菜","奶茶","咖啡","面碗"]:station_prop.scale=Vector3.ONE*float(ticket.get("size",1.0))
func npc_claim()->void:
	if ticket.is_empty() or ticket.owner!="":return
	ensure_worker();ticket.owner="npc";work_time=0
	if not ticket.get("recover",false) or not is_instance_valid(station_prop):
		put_prop(ticket.rows[ticket.get("recover_stage",ticket.stage-1)] if ticket.get("recover",false) else ticket.rows[ticket.stage])
	refresh()
func npc_tick(dt:float)->void:
	if ticket.is_empty() or ticket.owner!="npc":return
	if ticket.get("recover",false):
		var prev:Array=ticket.rows[ticket.get("recover_stage",ticket.stage-1)]
		if not work_move(work_at(prev[1]),dt):return
		var aim_:Vector3=unit.positions[prev[1]]-worker.position
		worker.pose(atan2(-aim_.x,-aim_.z),-.2,0,false,false)
		for k in 2:worker.reach(k,Vector3((k*2-1)*.20,.95,-.42))
		work_time+=dt
		if work_time<.9:return
		clear_held()
		held=station_prop;station_prop=null
		if is_instance_valid(held):
			held.reparent(worker);held.position=Vector3(0,.86,-.42)
		ticket.recover=false;ticket.erase("recover_stage");work_time=0
		put_prop(ticket.rows[ticket.stage]);return
	var row:Array=ticket.rows[ticket.stage]
	var to:=work_at(row[1])
	if not work_move(to,dt):return
	var focus:Vector3=unit.positions[row[1]]-worker.position
	worker.pose(atan2(-focus.x,-focus.z),-.1,0,false,false,is_instance_valid(held))
	for k in 2:worker.reach(k,Vector3((k*2-1)*.20,1.0,-.40))
	work_time+=dt
	if work_time<maxf(1.2,float(row[4])):return
	if not can_step(ticket):return
	if row[3]=="take":
		clear_held();held=Job._model(row[2]);worker.add_child(held);held.position=Vector3(0,.86,-.42)
		held.layers=1<<13 if unit.kind==4 else 1<<11
		if row[2] in ["烧麦","熟肉","饭菜","奶茶","咖啡","面碗"]:held.scale=Vector3.ONE*float(ticket.get("size",1.0))
	elif row[3]=="put":
		clear_held()
		if row[1]=="serve" and unit.kind!=14:
			if is_instance_valid(dish):dish.queue_free()
			dish=Job._model("饭菜" if unit.kind in [4,7] else ("咖啡" if "咖啡" in unit.venue_title else "奶茶") if unit.kind==6 else "烧麦")
			add_child(dish);dish.position=unit.positions.serve+Vector3(.12,.015,.11)
			dish.layers=1<<13 if unit.kind==4 else 1<<11
			dish.scale=Vector3.ONE*float(ticket.get("size",1.0))
	# NPC 必须实际走到量杯台、持杯后执行订单要求，不给玩家记工。
	var dose: int=-1
	if Job.is_dose(row[3]):
		if not is_instance_valid(held):return
		dose=int(ticket.get(row[3],-1))
	if not step_done(ticket,row,ticket.stage,dose):return
	if ticket.stage==ticket.rows.size():finish_ticket(ticket,false)
	else:put_prop(ticket.rows[ticket.stage])
	work_time=0
func restock_tick(dt:float)->void:
	if not restocking:
		keep();ensure_worker();restocking=true
	if not is_instance_valid(stock_box):
		if not work_move(entry(),dt):return
		stock_box=Carry.carton(Book.TYPES[unit.kind]);worker.add_child(stock_box);stock_box.position=Vector3(0,.76,-.36)
	if not work_move(work_at("pick"),dt):return
	Book.buy(ledger,6)
	if is_instance_valid(stock_box):stock_box.queue_free()
	stock_box=null;restocking=false;counter=1.0;refresh()
func _guest_tick(dt:float)->void:
	if not is_instance_valid(guest):return
	if guest_mode=="入店":
		if move(guest,queue_at(),dt):guest_mode="等";wait=0
	elif guest_mode=="等":
		wait+=dt
	elif guest_mode=="用餐":
		wait+=dt
		if wait>3:
			guest_mode="离店"
	elif guest_mode=="往客房":
		if move(guest,bed_at(),dt):
			guest_mode="客房";guest.sit(PI)
	elif guest_mode=="客房":
		if ledger.room=="入住" and now()>=ledger.checkout:guest_mode="退房"
	elif guest_mode in ["离店","退房"]:
		if move(guest,entry(),dt):
			if guest_mode=="退房":Book.checkout(ledger,now())
			clear_guest();counter=2.0;refresh()
func tick(dt:float)->void:
	if stopped or not is_instance_valid(unit.room) or not unit.room.is_visible_in_tree():return
	# 只在实际流送并离人较近的店里推进，未载入的店不会凭空造销售。
	if unit.player.global_position.distance_to(unit.global_position)>28:return
	guest_tick(dt)
	if unit.kind==14 and ledger.room=="入住" and not is_instance_valid(guest):
		spawn_guest(bed_at());guest_mode="客房"
	if ticket.is_empty():
		counter-=dt
		if counter>0:
			refresh()
			return
		if ledger.stock<2 and not (unit.kind==14 and ledger.room=="入住"):restock_tick(dt);return
		if not is_instance_valid(guest):make_ticket()
	elif ticket.owner=="npc":npc_tick(dt)
	elif ticket.owner=="":
		# 玩家上班时保留一段真实取单时机，没接单/走开才由同事做。
		npc_wait+=dt
		var grace:=12.0 if unit.post.duty or unit.post.trying else 4.0
		if ticket.handoff or npc_wait>=grace:npc_claim()
	refresh()
func refresh()->void:
	if not is_instance_valid(board):return
	var state:String={"入店":"来店","等":"等叫号","用餐":"用餐","离店":"离店","往客房":"已领房卡","客房":"住客","退房":"退房"}.get(guest_mode,"")
	var item:String=ledger.room if unit.kind==14 else "等待新客"
	var progress:="营业中"
	if not ticket.is_empty():
		var who: String={"player":"本人","npc":"同事"}.get(ticket.owner,"待接单")
		progress="%s %d/%d"%[who,ticket.stage,ticket.rows.size()]
		item=String(ticket.item)+("  ¥%d"%ticket.price if not ticket.clean else "")
	if state!="":progress+=" · "+state
	_line(board,"%s %d   |   %s"%[Book.TYPES[unit.kind],ledger.stock,progress],.084)
	_line(order_line,item,.092)
	_line(badge,"实交 %d   ·   本人 %d   同事 %d"%[ledger.served,ledger.player_done,ledger.npc_done],.070)
	_line(totals,"营业 ¥%d    支出 ¥%d"%[ledger.sales,ledger.supply+ledger.wages],.070)
func restore()->void:
	# 读档恢复营业账；当前手里的单不再次收费或产出。
	ticket={};clear_prop();clear_held();clear_guest()
	if is_instance_valid(dish):dish.queue_free()
	dish=null
	if is_instance_valid(stock_box):stock_box.queue_free()
	stock_box=null;restocking=false;counter=1
	ledger=Book.row(unit.player.life,String(unit.name),unit.kind)
	refresh()
func closing()->void:
	stopped=true
	if not ticket.is_empty() and ticket.started and not ticket.paid and not ticket.clean:Book.spoiled(ledger)
	ticket={};clear_prop();clear_held();clear_guest()

func guest_tick(dt:float)->void:
	if unit.kind not in [5,7]:return _guest_tick(dt)
	if not is_instance_valid(guest):return
	if guest_mode in ["入店","离店"]:
		var aisle:=Vector3(0,.11,-.89)
		if (guest_mode=="入店" and guest.position.z>-.82) or (guest_mode=="离店" and guest.position.z<-.96):
			move(guest,aisle,dt)
			return
	_guest_tick(dt)
	if is_instance_valid(guest) and guest_mode in ["等","用餐"]:
		guest.position=Vector3(unit.positions.serve.x/.96*1.27,-.21,-1.61)
		guest.sit(0)
		if guest_mode=="用餐":guest.reach(1,Vector3(.12,1.03,-.41).lerp(Vector3(.08,1.42,-.19),absf(sin(wait*3))))
	elif is_instance_valid(guest) and guest.position.y<0:
		guest.position=queue_at()
