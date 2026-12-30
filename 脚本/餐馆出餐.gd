extends "res://脚本/餐旅客流.gd"
## 顾客与帮厨共享一条灶线。堂食由后厨交到传菜窗，店员接同一只盘子送到桌边。
const Food := preload("res://脚本/堂食菜谱.gd")
var shop:Dictionary
var folk:Node
var selected:=0
var waiting:=-1

func connect_shop(store:Dictionary,street:Node) -> void:
	shop=store
	folk=street
	var f:float=(shop.b.w-.08)/4.2
	shop.clerk.home=Vector3(1.26*f,.11,-4.32)
	shop.clerk.node.position=shop.clerk.home
	board.position=Vector3(1.27*f,2.39,-5.04)
	badge.position=Vector3(1.27*f,2.19,-5.04)
	for sign_ in [board,badge]:
		sign_.billboard=BaseMaterial3D.BILLBOARD_DISABLED
		sign_.pixel_size=.055/72
	Carry.text(self,"后 厨",Vector3(0,2.45,-5.04),.114,Color("ffdf99")).shaded=false
	Carry.text(self,"点 餐  ·  收 银",Vector3(-1.32*f,2.22,-5.04),.103,Color("ffdf99")).shaded=false
	for i in Food.MENU.size():
		var r:Array=Food.MENU[i]
		var pos:=Vector3(-1.32*f,1.94-i*.143,-5.04)
		var line:=Carry.text(self,"%s   ¥%d"%[r[0],r[1]],pos,.086,Color("fff0d3"))
		line.shaded=false
		Carry.handle(self,pos-Vector3.UP*.058,Vector3(1.13*f,.135,.06),
			func():return "" if unit.player.baby or unit.player.riding or unit.player.flying else "选%s · %s · %s · 入座确认"%[r[0],r[6],r[5]],
			func():
				selected=i
				folk.say("选了%s，找空座对准桌面下单"%r[0]))

func request(i:int) -> void:
	if waiting>=0 or ticket.has("table") or shop.orders.has(i):
		folk.say("上一单还在做")
		return
	var row:Array=Food.MENU[selected]
	var d:Dictionary=unit.player.life.data
	if d.enabled and d.cash<row[1]:
		folk.say("钱不够，还差 ¥%d"%(row[1]-d.cash))
		return
	keep()
	if not Book.data(unit.player.life,false).has(String(unit.name)) or ledger.stock<int(row[8])+int(not ticket.is_empty() and not ticket.started):
		folk.say("切配食材不足，等店里到货")
		return
	shop.orders[i]={row=row,step="排队",left=4,dish=null}
	waiting=i
	counter=0
	folk.say("%s · 上桌收款 ¥%d · 可随时起身"%[row[0],row[1]])

func make_ticket() -> bool:
	if waiting<0:
		if not super():return false
		# 其他顾客的单人份沿用一次领料；实际门店与堂食使用同一组工位。
		if shop:
			var meal:Array=Food.MENU[1+serial%2]
			ticket.item=meal[0]
			ticket.price=meal[1]
			ticket.size=1.0
			ticket.rows=recipe(meal)
			guest_note.text=ticket.item
			refresh()
		return true
	if stopped or ticket or restocking or is_instance_valid(guest): return false
	var order:Dictionary=shop.orders[waiting]
	var row:Array=order.row
	if ledger.stock<row[8]:return false
	serial+=1
	var steps:=recipe(row)
	steps.pop_back()
	steps.back()[1]="pass_at"
	ticket={id=serial,owner="",stage=0,started=false,served=false,paid=false,done=false,clean=false,
		price=row[1],handoff=false,rows=steps,item=row[0],table=waiting,amount=row[8]}
	order.step="做"
	waiting=-1
	npc_claim()
	return true

func recipe(row:Array) -> Array:
	var steps:=Job.rows_for(7,unit.venue_title)
	steps[0]=["取"+row[6],"pick","原料"+row[0],"take",0.0]
	steps[1][0]="切配"+row[6]
	steps[2][2]="下锅"+row[0]
	steps[3][0]="起锅装盘 · "+row[0]
	steps[3][2]=row[0]
	steps.insert(1,["洗菜池清洗配菜","wash","清洗盆","put",0.0])
	steps.insert(2,["捞出沥水","wash","原料"+row[0],"take",0.0])
	return steps

func queue_at() -> Vector3:
	return Vector3(.24*signf(unit.positions.serve.x),.11,-1.61)

func entry() -> Vector3:
	return Vector3(unit.positions.door.x,.11,.15)

func guest_tick(dt:float) -> void:
	if not is_instance_valid(guest):return
	if guest_mode in ["入店","离店"]:
		var aisle:=Vector3(0,.11,-.89)
		if (guest_mode=="入店" and guest.position.z>-.82) or (guest_mode=="离店" and guest.position.z<-.96):
			move(guest,aisle,dt)
			return
	super(dt)
	if is_instance_valid(guest) and guest_mode in ["等","用餐"]:
		guest.position=Vector3(unit.positions.serve.x/.96*1.27,-.21,-1.61)
		guest.sit(0)
		if guest_mode=="用餐":guest.reach(1,Vector3(.12,1.03,-.41).lerp(Vector3(.08,1.42,-.19),absf(sin(wait*3))))
	elif is_instance_valid(guest) and guest.position.y<0:
		guest.position=queue_at()

func work_at(key:String) -> Vector3:
	var pos:Vector3=unit.positions[key]
	match key:
		"wash":return Vector3(pos.x*.57,.11,pos.z)
		"pick":return Vector3(pos.x*.56,.11,pos.z)
		"prep","cook":return Vector3(pos.x,.11,-6.72)
		"pass_at":return Vector3(pos.x*.78,.11,-5.88)
	return Vector3(signf(pos.x)*.28,.11,pos.z-.26)

func work_move(to:Vector3,dt:float) -> bool:
	# 进出后厨先走中门，再沿两桌间的通道走。
	if (worker.position.z< -5.14)!=(to.z< -5.14):
		var rear:bool=worker.position.z< -5.14
		if absf(worker.position.x)>.07:
			move(worker,Vector3(0,.11,-5.93 if rear else -4.36),dt)
			return false
		move(worker,Vector3(0,.11,-4.36 if rear else -5.93),dt)
		return false
	return move(worker,to,dt)

func step_done(q:Dictionary,row:Array,at_stage:int,dose:int=-1) -> bool:
	if not super(q,row,at_stage,dose):return false
	if at_stage==0 and q.get("amount",1)==2:Book.use(ledger)
	if shop and row[1]=="serve" and q.owner=="npc" and is_instance_valid(dish):
		dish.queue_free()
		dish=Job._model(q.item)
		add_child(dish)
		dish.position=unit.positions.serve
	return true

func can_step(q:Dictionary) -> bool:
	return super(q) and (q.started or ledger.stock>=int(q.get("amount",1)))

func put_prop(row:Array) -> void:
	if row[1]=="cook" and row[3]=="take":
		# 等到火候再装盘，期间保留锅里的菜。
		return
	if row[1]=="pass_at":
		clear_prop()
		return
	super(row)

func npc_tick(dt:float) -> void:
	if not ticket.has("table") or ticket.stage<ticket.rows.size()-1:
		super(dt)
		if ticket and ticket.rows[ticket.stage][1]=="cook" and work_time>0:
			worker.reach(1,Vector3(.12*sin(work_time*6),1.04+.06*cos(work_time*6),-.45))
		return
	if ticket.has("passed"):return
	if not work_move(work_at("pass_at"),dt):return
	worker.pose(PI,-.22,0,false,false)
	var c:Dictionary=shop.clerk
	held.reparent(self)
	held.transform=Transform3D(Basis.IDENTITY,unit.positions.pass_at)
	c.job={kind="接菜",i=ticket.table,t=0.0}
	ticket.passed=true

func collect() -> void:
	var c:Dictionary=shop.clerk
	c.dish=held
	held=null
	c.dish.reparent(c.node,false)
	c.dish.rotation=Vector3.ZERO
	folk._bear(c.node,c.dish)
	c.job.kind="送"
	var plate:Vector3=folk._plate(shop,shop.seats[ticket.table])
	c.path=[Vector3(0,.11,-4.32),Vector3(signf(plate.x)*.27,.11,plate.z)]

func settle() -> bool:
	var ok:bool=folk.pay(ticket.price)
	if ok:
		ticket.served=true
		if not unit.player.life.data.enabled:ticket.price=0
		Book.paid(ledger,ticket)
		ticket.stage=ticket.rows.size()
		finish_ticket(ticket,false)
	else:
		discard()
		ticket={}
		shop.orders.erase(shop.clerk.job.i)
	return ok

func discard() -> void:
	if ticket.get("started",false) and not ticket.paid:
		for i in ticket.get("amount",1):Book.spoiled(ledger)
		ticket.started=false

func closing() -> void:
	discard()
	super()

func restore() -> void:
	waiting=-1
	if shop:
		if folk.seat and folk.seat.shop==shop:folk.stand()
		for o in shop.orders.values():
			if is_instance_valid(o.dish):o.dish.queue_free()
		shop.orders.clear()
		var c:Dictionary=shop.clerk
		if is_instance_valid(c.dish):c.dish.queue_free()
		c.dish=null
		c.job={}
		c.path=[]
	super()
