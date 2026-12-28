extends Node3D
## 进村农场路西段的小集，星期一上午才搭摊，不阻挡原路。
const Npc:=preload("res://脚本/NPC人生接入.gd")
const NPCBook:=preload("res://脚本/NPC人生账.gd")
const VENDOR_ID:="村集:星兜沟周一集:张婶"
const VENDOR_GROUP:="星兜沟周一集"
const Market:=preload("res://脚本/村集账.gd")
const FarmBook:=preload("res://脚本/农场账.gd")
const Art:=preload("res://脚本/农场造型.gd")
const Carry:=preload("res://脚本/搬货.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const Actor:=preload("res://脚本/旅人.gd")
const Looks:=preload("res://脚本/父母造型.gd")
var farm
var player:Player
var stalls:Node3D
var vendor:Node3D
var guest:Node3D
var boxes:Array[MeshInstance3D]=[]
var signs:Array[Label3D]=[]
var spots:Array[StaticBody3D]=[]
var scale_spot:StaticBody3D
var confirm:StaticBody3D
var cancel:StaticBody3D
var board:Label3D
var readout:Label3D
var selected:=""
var pending_q:Dictionary={}
var pending_n:=0
var pending_what:=""
var active:=false
var timer:=0.0
var walk:=0.0
var guest_target:=0
var guest_points:=[Vector3(-5,0,4.2),Vector3(-2.3,0,2.5),Vector3(2.8,0,2.5),Vector3(5,0,4.2)]
const SCALE=Vector3(-3,0,0)
const PAY=Vector3(-1.55,0,0)

func setup(f)->void:
	farm=f
	player=f.player
	var ground:=Shaper.quick()
	ground.box(-9,.012,-4,9,.025,6,Shaper.SLAB,Color("b8a78a"),{ny=null})
	ground.solid_box(-7.8,0,4.8,-7.72,2.4,4.89,Shaper.WOOD,Color("715b42"))
	ground.box(-8.9,1.65,4.75,-6.45,2.35,4.82,Shaper.WOOD,Color("6f4d36"))
	add_child(ground.build("村集硬地与常设告示"))
	board=Carry.text(self,"周一集 · 7:00—12:00",Vector3(-7.65,2.05,4.9),.13,Color("fff1d5"),0,35)
	stalls=Node3D.new();add_child(stalls)
	var s:=Shaper.quick()
	var wooden:=Color("a38257")
	for x in [-4.9,4.9]:
		for z in [-1.3,.55]:
			s.solid_box(x-.055,0,z-.055,x+.055,2.48,z+.055,Shaper.METAL,Color("6a6961"))
	for x in 20:
		var x0:float=-5.1+x*.51
		s.box(x0,2.45,-1.5,x0+.505,2.53,.85,Shaper.CLOTH,Color("bd5949" if x%2==0 else "e9d6b5"))
	# 称台及单独确认台，玩家一直抱自己的筐，未确认不转货。
	for a in [SCALE,PAY]:
		s.solid_box(a.x-.57,0,-.38,a.x+.57,.82,.38,Shaper.WOOD,wooden)
		s.box(a.x-.61,.82,-.42,a.x+.61,.91,.42,Shaper.METAL,Color("bdc3b6"))
	s.box(SCALE.x-.4,.92,-.3,SCALE.x+.4,1.02,.28,Shaper.METAL,Color("687f86"))
	s.box(SCALE.x-.38,1.03,-.26,SCALE.x+.38,1.31,-.20,Shaper.PLAIN,Color("26352f"))
	for i in Market.GOODS.size():
		var x:float=-.15+i*1.02
		s.solid_box(x-.43,0,-.39,x+.43,.73,.39,Shaper.WOOD,wooden)
		s.box(x-.45,.73,-.43,x+.45,.8,.42,Shaper.WOOD,Color("d0b78e"))
		var m:=Art.show(Art.basket(Market.GOODS[i],0))
		stalls.add_child(m);m.position=Vector3(x,.8,0)
		boxes.append(m)
		signs.append(Carry.text(stalls,Market.GOODS[i],Vector3(x,.53,.405),.094,Color("fff0ce"),0,25))
		var i0:=i
		var point:=Spot.make(stalls,Vector3(x,.82,.25),Vector3(.87,.55,.36),"",choose_buy.bind(i0))
		point.words=hint.bind(i0)
		spots.append(point)
	stalls.add_child(s.build("周一集折叠摊桌与雨篷"))
	readout=Carry.text(stalls,"0.0 斤",Vector3(SCALE.x,1.17,-.185),.095,Color("b4efcb"),0,25)
	scale_spot=Spot.make(stalls,SCALE+Vector3(0,.93,.1),Vector3(.85,.48,.48),"",choose_sell)
	scale_spot.words=func():return "把手中菜筐的一份过秤"
	confirm=Spot.make(stalls,PAY+Vector3(-.28,.91,.2),Vector3(.48,.34,.32),"确认交易",settle)
	cancel=Spot.make(stalls,PAY+Vector3(.28,.91,.2),Vector3(.48,.34,.32),"取消交易",reset)
	spots.append_array([scale_spot,confirm,cancel])
	Carry.text(stalls,"确认",PAY+Vector3(-.28,.7,.42),.11,Color("fff1cc"),0,25)
	Carry.text(stalls,"取消",PAY+Vector3(.28,.7,.42),.11,Color("fff1cc"),0,25)
	vendor=person("张婶",true,"菜市场摊贩",53,Vector3(-2.15,0,-.9))
	vendor.set_meta("npc_id",VENDOR_ID)
	guest=person("赶集乡亲",false,"退休",64,guest_points[0])
	farm.player.life.restored.connect(reset)
	refresh()

func person(title:String,woman:bool,job:String,age:int,at:Vector3)->Node3D:
	var a:=Actor.new()
	a.name=title;a.gear=false;a.look=Looks.look(int(woman),job,1,1,age,hash(title))
	stalls.add_child(a);a.position=at
	Carry.text(a,title,Vector3(0,1.9,0),.085,Color("fff4d6"),0,15)
	return a

func opened()->bool:
	return Market.opened(farm.day.date,farm.day.hour,farm.day.weather_mode) and not farm.world.in_city and farm.day.dream<=0
func nearby()->bool:
	return opened() and player.life.data.enabled and farm.ready_hands() and not player.flying and global_position.distance_to(player.global_position)<8
func near_spot(s:Node3D)->bool:
	return nearby() and s.global_position.distance_to(player.global_position+Vector3.UP*.8)<3.2
func refresh()->void:
	active=opened()
	stalls.visible=active
	for s in spots:s.collision_layer=2 if active else 0
	for n in stalls.find_children("*","StaticBody3D",true,false):
		if n not in spots:n.collision_layer=1 if active else 0
	board.text="周一集营业 · 7:00—12:00" if active else ("风沙雷雨降雪暂停" if farm.day.weather_mode in [1,3,6] else "周一上午赶集 · 今日未开")
	if not active:
		reset()
		return
	var row:=Market.row(farm.book(),farm.day.date)
	for i in Market.GOODS.size():
		var k:String=Market.GOODS[i]
		var n:int=row.stock.get(k,0)
		boxes[i].mesh=Art.basket(k,n)
		signs[i].text="%s ¥%d · %d份"%[k,Market.retail(k),n]
func hint(i:int)->String:
	var k:String=Market.GOODS[i]
	var row:=Market.row(farm.book(),farm.day.date)
	return "%s %.1f斤 ¥%d · %d份"%[k,FarmBook.GOODS[k][0]/10.0,Market.retail(k),row.stock.get(k,0)]
func choose_sell()->void:
	if not near_spot(scale_spot):return
	var q:Dictionary=farm.hand.get("q",{})
	if q.is_empty() or q.what not in Market.GOODS or q.n<1:
		farm.say("先抱本人采收的菜筐过来，每次称一份。")
		return
	pending_q=q;pending_n=q.n;pending_what=q.what;selected="sell"
	readout.text="%.1f斤 ¥%d"%[FarmBook.GOODS[q.what][0]/10.0,Market.offer(q.what)]
	farm.say("称好一份，去右边确认，未确认仍在自己的筐内。")
func choose_buy(i:int)->void:
	if not near_spot(spots[i]) or not farm.empty():return
	pending_q={};pending_n=0;pending_what="";selected=Market.GOODS[i]
	readout.text="%s ¥%d"%[selected,Market.retail(selected)]
	farm.say("选好一份，去确认付款，放进家庭菜篮。")
func settle()->void:
	if not near_spot(confirm) or selected=="":return
	var success:=false
	var trade_what:=pending_what if selected=="sell" else selected
	var seller:=selected=="sell"
	if selected=="sell":
		var q:Dictionary=farm.hand.get("q",{})
		if is_same(q,pending_q) and q.n==pending_n and q.what==pending_what:
			success=Market.sell(player.life,farm.book(),q,farm.day.date,farm.day.hour,farm.day.weather_mode)
			if success:farm.reload(q)
	else:
		if farm.empty():success=Market.buy(player.life,farm.book(),selected,farm.day.date,farm.day.hour,farm.day.weather_mode)
	if success:remember_trade(trade_what,seller)
	farm.say("张婶：货钱两清。" if success else "没有成交：缺货、零钱不足、筐已改变或菜篮已满。")
	reset()
	refresh()
func remember_trade(what:String,player_sells:bool)->void:
	# 仅在实际实体确认结算成功后登记该固定摊主。摊位经营款独立于个人；
	# 无可核实的工资或个人存款，绝不从摊位账复制到NPC账。
	var day:int=farm.day.date
	var profile:=Npc.ensure(player.life,VENDOR_ID,{"name":"张婶","age":53,"sex":"女","job":"菜市场摊贩","group":VENDOR_GROUP,"appearance_seed":hash("张婶"),"income":0,"savings":0,"inferred":["savings"]},day)
	if profile.is_empty() or not profile.alive:return
	var verb:="卖给张婶一份" if player_sells else "向张婶买一份"
	# 同一人同一日同类交易只记首件。不自动晋升朋友、不添加虚构社会关系。
	NPCBook.interaction(profile,Npc.player_id(player.life),day,"合作",VENDOR_GROUP+" · "+verb+what,"%d:村集交易"%day)

func reset()->void:
	selected="";pending_q={};pending_n=0;pending_what=""
	if is_instance_valid(readout):readout.text="0.0 斤"
func _process(dt:float)->void:
	if not farm:return
	timer-=dt
	if timer<=0:
		timer=.6
		refresh()
	if selected!="" and (not nearby() or selected=="sell" and not is_same(farm.hand.get("q",{}),pending_q)):reset()
	if not active or player.global_position.distance_to(global_position)>35:return
	vendor.pose(PI,0,0,false,false)
	vendor.reach(1,Vector3(.22,1.06,-.38))
	var d:Vector3=guest_points[guest_target]-guest.position
	if d.length()<.12:guest_target=(guest_target+1)%guest_points.size()
	else:
		guest.position+=d.limit_length(dt*.9);walk+=dt*3
		guest.pose(atan2(-d.x,-d.z),0,walk,false,false,false,false,false,Vector3(0,0,-.9))
