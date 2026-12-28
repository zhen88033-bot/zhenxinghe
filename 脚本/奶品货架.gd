extends Node3D
## x01 冷柜：真实奶链库存与普通饮品完全分开；买一件、付一次、顾客随时能离开。
const Chain := preload("res://脚本/供货零售.gd")
const Shop := preload("res://脚本/店铺经营.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Art := preload("res://脚本/卖场造型.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Actor := preload("res://脚本/旅人.gd")
var shop
var p:Player
var labels:Array[Label3D]=[]
var boxes:Array[Array]=[[],[]]
var points:Array[Node3D]=[]
var customer:Node3D
var customer_name:Label3D
var customer_id:=""
var route_step:=0
var phase:=0.0
var timer:=0.0
var slow:=0.0
var serial:=0
var selected:=""
var active:=true
var payment:Node3D
var status:Label3D
var paid_item:MeshInstance3D
var day_seen:=-1000001
var seen:Dictionary={}
const DAILY_CUSTOMERS:=3
const KINDS:=["milk","drink"]
const TITLES:=["真实牛奶","普通饮料"]

func setup(owner_shop)->void:
	shop=owner_shop
	p=shop.p
	# 便利店右前沿空位，保留中央门口、购物通道和既有收银台。
	position=Vector3(3.94,0,2.85)
	rotation.y=-PI/2
	var b=shop.layout.b
	var shell:=StaticBody3D.new()
	add_child(shell)
	b.box(shell,Vector3(0,1,-.26),Vector3(2.12,2,.12),"405a60",true)
	for x in [-1.05,0.0,1.05]:
		b.box(shell,Vector3(x,.98,0),Vector3(.055,1.95,.48),"c8d6d5",true)
	for y in [.24,.68,1.12,1.56]:
		b.box(shell,Vector3(0,y,0),Vector3(2.12,.05,.52),"d6ddd9",true)
	b.box(shell,Vector3(0,1.95,0),Vector3(2.17,.19,.56),"226b70",true)
	b.sign_text(shell,Vector3(0,2.03,.29),"冷藏饮品 · 按件结算",.0037)
	for i in 2:
		var x:float=(i-.5)*1.04
		labels.append(b.sign_text(shell,Vector3(x,1.77,.30),TITLES[i],.0021))
		var spot:=Spot.make(self,Vector3(x,.28,.30),Vector3(.95,1.35,.16),"",choose.bind(i))
		spot.words=hint.bind(i)
		points.append(spot)
		for j in 12:
			var mi:MeshInstance3D=shop.layout.pack("饮料",i==0)
			add_child(mi)
			mi.position=Vector3(x+(j%4-1.5)*.20,.27+(j/4)*.44,.05)
			mi.scale=Vector3.ONE*.8
			boxes[i].append(mi)
	payment=Spot.make(self,Vector3(0,.025,.78),Vector3(.72,.65,.42),"",pay)
	payment.words=func(): return "确认购买一件 "+selected if selected!="" else "冷柜付款 · 先选商品"
	b.box(payment,Vector3(0,.33,0),Vector3(.65,.64,.37),"37565d")
	status=b.sign_text(payment,Vector3(0,.68,.24),"请选商品",.0021)
	paid_item=shop.layout.pack("饮料",true)
	payment.add_child(paid_item)
	paid_item.position=Vector3(0,.68,0)
	paid_item.hide()
	hide()
	refresh()
	set_process(true)

func hint(i:int)->String:
	var m=Chain.market(p.life)
	if not m:return ""
	var n:int=m.milk_available(p.life) if i==0 else m.ordinary_available(p.life)
	return "%s ¥%d · %s"%[TITLES[i],m.quote(p.life,shop.street.clock.date,KINDS[i]),"余 %d 件 · 取一件"%n if n>0 else "缺货（仍可询价）"]

func ready_to_buy()->bool:
	return active and p.life.data.enabled and not p.riding and not p.locked and shop.present("x01") and shop.street.daily.world.in_city and shop.street.inside("x01")

func choose(i:int)->void:
	if not ready_to_buy():return
	selected=KINDS[i]
	status.text=TITLES[i]+" · 到付款台确认"
	p.notice.emit(hint(i))

func pay()->void:
	if not ready_to_buy() or selected=="":return
	if p.life.data.water>=9:
		p.notice.emit("背包饮品已满")
		return
	if p.life.held.get("饮料",0)>0:
		p.notice.emit("请先结算普通饮料篮单")
		return
	var m=Chain.market(p.life)
	if not m:return
	var day:int=shop.street.clock.date
	var tick:int=Chain.now(shop.street.clock)
	serial+=1
	var receipt:Dictionary=m.purchase(p.life,day,tick,"player","retail:%d:%d:%d"%[tick,Time.get_ticks_usec(),serial],selected,false)
	status.text="已付款 ¥%s"%receipt.get("price",0) if receipt.get("ok",false) else String(receipt.get("reason","暂不能购买"))
	p.notice.emit(status.text)
	if receipt.get("ok",false):
		p.life.data.water+=1
		paid_item.mesh=shop.layout.look("饮料",selected=="milk")
		paid_item.show()
		timer=1.7
	selected=""
	refresh()

func refresh()->void:
	var m=Chain.market(p.life)
	var on:bool=m!=null and not p.life.data.shops.is_empty()
	if on!=active:
		active=on
		visible=on
		for node in points:node.collision_layer=2 if on else 0
		payment.collision_layer=2 if on else 0
		# 隐藏时不得留下不可见碰撞。
		get_child(0).collision_layer=1 if on else 0
	if not active:return
	for i in 2:
		var n:int=m.milk_available(p.life) if i==0 else m.ordinary_available(p.life)
		labels[i].text="%s ¥%d\n%s"%[TITLES[i],m.quote(p.life,shop.street.clock.date,KINDS[i]),"余 %d 件"%n if n>0 else "缺货"]
		for j in boxes[i].size():boxes[i][j].visible=j<n
	shop.stock("饮料","x01")

func reset()->void:
	selected=""
	seen.clear()
	day_seen=-1000001
	leave_customer()

func leave_customer()->void:
	if customer_id!="" and not p.life.data.get("trade",{}).get("milk_market",{}).get("attempts",{}).has(str(customer_id.length())+":"+customer_id+"npc-retail:%d"%shop.street.clock.date):
		seen.erase(customer_id)
	if is_instance_valid(customer):customer.queue_free()
	customer=null
	customer_id=""
	route_step=0

func local_candidate(id:String,data:Dictionary,day:int)->bool:
	# 只接受当前城市已有户籍住址中、步行可达的住户ID；不调用远方
	# 同学、家人、工作单位负责人或未确认地址的匿名人。
	if not id.begins_with("居民:住_") or String(data.get("home","")).is_empty():return false
	var parts:=id.trim_prefix("居民:住_").split("_")
	if parts.size()<5 or not parts[0].is_valid_int() or not parts[1].is_valid_int():return false
	var site:=Vector2(global_position.x,global_position.z)
	var world=shop.street.daily.world
	if world is Travel and is_instance_valid(world.city):
		var at:Vector3=world.city.to_local(global_position)
		site=Vector2(at.x,at.z)
		if world.city.tenants._has(id.trim_prefix("居民:")):return false
	if Vector2(float(parts[0]),float(parts[1])).distance_to(site)>650:return false
	var hour:float=shop.street.clock.hour
	var habits:Dictionary=data.get("habits",{})
	if hour<maxf(9,float(habits.get("rise",7))) or hour>=minf(21,float(habits.get("sleep",22))):return false
	if data.get("job","") in ["学生","大学生","小学生","初中生","高中生"]:return false
	var rest_day:=Shop.weekday(day)>=6
	if data.get("phase","")=="就业" and not rest_day and hour<17.5:return false
	return true

func next_customer(day:int)->String:
	var token:="npc-retail:%d"%day
	var attempts:Dictionary=p.life.data.trade.milk_market.attempts
	var visits:=0
	for k in attempts:
		if String(k).ends_with(token):visits+=1
	if visits>=DAILY_CUSTOMERS:return ""
	var all:Dictionary=p.life.data.get("npc_lives",{}).get("people",{})
	var ids:Array=all.keys()
	ids.sort()
	for id in ids:
		var data:Dictionary=all[id]
		if not data.get("alive",false) or data.get("name","")=="" or day-int(data.get("born",day))<18*365 or seen.has(id) or not local_candidate(String(id),data,day):continue
		var key:=str(String(id).length())+":"+String(id)+token
		if attempts.has(key):continue
		seen[id]=true
		return String(id)
	return ""

func begin_customer(day:int)->void:
	var id:=next_customer(day)
	if id=="":return
	var data:Dictionary=p.life.data.npc_lives.people[id]
	customer_id=id
	customer=Actor.new()
	customer.look=Looks.look(1 if data.get("sex")=="女" else 0,data.get("job","未确认"),1,1,clampi(floori((day-data.born)/365.25),18,85),data.get("appearance_seed",hash(id)))
	shop.room("x01").add_child(customer)
	customer.position=Vector3(.1,0,4.4)
	customer_name=shop.layout.b.sign_text(customer,Vector3(0,1.95,0),data.name,.0023)
	customer_name.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	route_step=0

## 玩家不在附近时的分层日常：只从已登记住户预算产生，明确标记离屏，
## 绝不生成假到场演员、共同记忆或子弹式批量补货；每天与实际步行顾客共用3位上限。
func offscreen_visit(day:int,tick:int)->bool:
	if shop.street.daily.world.in_city and global_position.distance_to(p.global_position)<80:return false
	if not Shop.opened(Shop.SHOPS.x01,day,floori(shop.street.clock.hour)) or int(p.life.held.get("饮料",0))>0:return false # 离屏使用真实店铺班次，而非要求演员渲染出来
	var m=Chain.market(p.life)
	if not m:return false
	var r:Dictionary=m.state(p.life)
	if r.get("day",-1)!=day or r.get("remote_last",-1)>=tick:return false
	r.remote_last=tick
	var id:=next_customer(day)
	if id=="":return false
	var result:Dictionary=m.purchase(p.life,day,tick,id,"npc-retail:%d"%day,"milk",true,true)
	if result.get("ok",false):
		var person:Dictionary=p.life.data.npc_lives.people[id]
		person.mood=mini(100,int(person.mood)+1)
		refresh()
	return result.get("ok",false)

func move_customer(dt:float)->void:
	var data:Dictionary=p.life.data.get("npc_lives",{}).get("people",{}).get(customer_id,{})
	if data.is_empty() or not data.get("alive",false) or not local_candidate(customer_id,data,shop.street.clock.date):
		leave_customer()
		return
	var route:=[Vector3(1.45,0,3.65),Vector3(2.70,0,3.2),Vector3(2.45,0,2.45),Vector3(1.45,0,3.65),Vector3(.1,0,4.9)]
	var dest:Vector3=route[route_step]
	var d:Vector3=dest-customer.position
	if d.length()>.08:
		customer.position+=d.limit_length(dt*1.1)
		phase+=dt*4
		customer.pose(atan2(-d.x,-d.z),0,phase,false,false,false,false,false,Vector3(0,0,-1.1))
		return
	if route_step==2:
		var m=Chain.market(p.life)
		var day:int=shop.street.clock.date
		var tick:int=Chain.now(shop.street.clock)
		if m:
			if p.life.held.get("饮料",0)>0:return
			var result:Dictionary=m.purchase(p.life,day,tick,customer_id,"npc-retail:%d"%day,"milk",true)
			customer_name.text+=(" · "+("改买普通饮料" if result.get("substituted",false) else "已购牛奶")) if result.get("ok",false) else " · 未购买"
			if result.get("ok",false):
				var person:Dictionary=p.life.data.npc_lives.people[customer_id]
				person.mood=mini(100,int(person.mood)+1)
			refresh()
	route_step+=1
	if route_step>=route.size():leave_customer()

func _process(dt:float)->void:
	if not p or p.life.data.shops.is_empty():return
	slow-=dt
	if slow<=0:
		slow=.5
		refresh()
	if not active:return
	if timer>0:
		timer-=dt
		if timer<=0:paid_item.hide()
	var day:int=shop.street.clock.date
	if day!=day_seen:
		day_seen=day
		seen.clear()
	if not ready_to_buy():selected=""
	if not shop.present("x01") or not shop.street.daily.world.in_city or not shop.street.inside("x01") or global_position.distance_to(p.global_position)>18:
		leave_customer()
		offscreen_visit(day,Chain.now(shop.street.clock))
		return
	if is_instance_valid(customer):move_customer(dt)
	elif int(shop.elapsed)%19==0:begin_customer(day)
