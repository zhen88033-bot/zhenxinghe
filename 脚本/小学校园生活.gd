extends RefCounted

const Growth := preload("res://脚本/校园成长账.gd")
const Spot := preload("res://脚本/人生互动.gd")
const Actor := preload("res://脚本/旅人.gd")
const GOODS := {"卡牌":1,"贴纸":1,"漫画":5,"玩具":4,"零食":2,"铅笔":1}
const GAMES := ["跳绳","踢毽子","足球","篮球","乒乓球","跳皮筋","弹弹珠","拍卡片","捉迷藏","翻花绳","折纸飞机"]
const PALETTE := ["d85544","e9b343","267569","31669e","86569a","e48451"]
var day:
	get: return life.schoolday
var life
var yard:Node3D
var house:Node3D
var nodes:Dictionary={}
var friend:Node3D
var peer:Dictionary={}
var trail:Array[Vector3]=[]
var next_tick:=0.0
var playing:=""
var step:=0
var clock:=0.0
var start:=0.0
var ball:Node3D
var velocity:=Vector3.ZERO
var active:Node3D
var activity_origin:=Vector3.ZERO
var movement:=""
var beat_time:=0.0
var hands:Node3D
var outfit:Node3D
var guide:Node3D
var booth:Node3D
var mascot:Node3D

func clear() -> void:
	for n in [yard,house,friend,hands,outfit]:
		if is_instance_valid(n): n.queue_free()
	yard=null
	house=null
	movement=""
	friend=null
	peer={}
	nodes.clear()
	trail.clear()
	playing=""
	ball=null
	active=null

func setup(controller) -> void:
	life=controller.life
	var home=life.world.birth_home
	if is_instance_valid(house) and house.get_parent()==home:
		refresh()
		return
	clear()
	if home==null: return
	house=Node3D.new()
	home.add_child(house)
	yard=Node3D.new()
	life.world.city.get_node(life.PRIMARY).add_child(yard)
	hands=Actor.new()
	hands.gear=false
	hands.coat=Color("28568e")
	life.player.cam.add_child(hands)
	hands.hide()
	hands.body.hide()
	hands.scale=Vector3.ONE*.73
	hands.position=Vector3(0,-1.14,0)
	outfit=Node3D.new()
	life.player._avatar.body.add_child(outfit)
	for side in [-1,1]:
		part(outfit,Vector3(.051*side,1.235,-.184),Vector3(.059,.225,.024),"dc3831").rotation.z=-side*.52
	build_home(home)
	build_yard()
	refresh()

func part(parent:Node3D,pos:Vector3,size:Vector3,hex:String,round_shape:=false) -> MeshInstance3D:
	var piece:=MeshInstance3D.new()
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color(hex)
	var shape:PrimitiveMesh
	if round_shape:
		shape=SphereMesh.new()
		shape.radial_segments=16
		shape.rings=8
	else: shape=BoxMesh.new()
	shape.material=material
	piece.mesh=shape
	piece.scale=size
	piece.position=pos
	piece.visibility_range_end=55
	parent.add_child(piece)
	return piece

func caption(parent:Node3D,words:String,pos:Vector3,pixel:=.005) -> Label3D:
	var text:=Label3D.new()
	text.font=preload("res://资源/字体.tres")
	text.font_size=28
	text.pixel_size=pixel
	text.text=words
	text.position=pos
	text.visibility_range_end=25
	parent.add_child(text)
	return text

func point(parent:Node3D,pos:Vector3,title:String,size:Vector3,label:="") -> Node3D:
	var n:=Node3D.new()
	parent.add_child(n)
	n.position=pos
	n.name=title
	nodes[title]=n
	var hit:=Spot.make(n,Vector3(0,-.03,0),size,title if label=="" else label,use.bind(title))
	hit.name="互动"
	return n

func book(n:Node3D,color:String) -> void:
	part(n,Vector3(0,.025,0),Vector3(.17,.035,.18),"f9eccd")
	part(n,Vector3(0,.05,0),Vector3(.18,.009,.19),color)
	part(n,Vector3(0,.057,-.04),Vector3(.13,.005,.06),"fff3cc")

func build_home(home) -> void:
	var bed:Vector3=home.bed.position
	var desk:Vector3=home.desk.position
	var alarm:=point(house,bed+Vector3(-.22,.15,.4),"闹钟",Vector3(.38,.32,.38),"起床 / 午休 / 睡觉　1 赖床")
	part(alarm,Vector3(0,.1,0),Vector3(.22,.22,.1),"c23d31",true)
	part(alarm,Vector3(0,.1,.025),Vector3(.18,.18,.08),"fff7d4",true)
	part(alarm,Vector3(0,.13,.07),Vector3(.012,.065,.01),"282330")
	part(alarm,Vector3(.025,.1,.07),Vector3(.06,.012,.01),"282330")
	var coat:=point(house,bed+Vector3(.19,.13,.75),"穿衣",Vector3(.43,.3,.42))
	part(coat,Vector3(0,.045,0),Vector3(.35,.09,.33),"28568e")
	for i in [-1,1]: part(coat,Vector3(i*.055,.1,0),Vector3(.06,.015,.22),"e34936").rotation.y=-i*.45
	var brush:=point(house,home.spots["洗手"].look+Vector3(0,.04,.06),"洗漱",Vector3(.45,.45,.38))
	part(brush,Vector3(0,.09,0),Vector3(.1,.18,.1),"439fa6")
	part(brush,Vector3(.01,.2,0),Vector3(.018,.23,.02),"f3eee2").rotation.z=.2
	part(brush,Vector3(-.015,.3,.016),Vector3(.02,.045,.025),"3e77bf")
	var meal:=point(house,home.spots["饭桌0"].look+Vector3(.23,0,0),"饭菜",Vector3(.39,.34,.4))
	part(meal,Vector3(0,.05,0),Vector3(.31,.11,.31),"eaf6f4",true)
	for i in 8: part(meal,Vector3(.078*cos(i),.1,.078*sin(i)),Vector3(.07,.07,.07),["f2cf68","7cad42","bb5533"][i%3],true)
	var bag:=point(house,desk+Vector3(-.23,.33,.03),"整理书包",Vector3(.32,.45,.28))
	part(bag,Vector3(0,.19,0),Vector3(.28,.37,.16),"255485")
	part(bag,Vector3(0,.12,.105),Vector3(.23,.15,.08),"4f96bb")
	part(bag,Vector3(0,.2,.15),Vector3(.19,.02,.01),"f0bd3f")
	for i in 3:
		var title:String=["复习","预习","阅读"][i]
		book(point(house,desk+Vector3(-.31+i*.21,.725,-.116),title,Vector3(.2,.23,.26)),PALETTE[i])
	var console_node:=point(house,desk+Vector3(.33,.725,-.1),"掌机",Vector3(.28,.23,.22))
	part(console_node,Vector3(0,.025,0),Vector3(.23,.04,.13),"dd4536")
	part(console_node,Vector3(0,.047,0),Vector3(.14,.01,.11),"32404b")
	for i in [-1,1]: part(console_node,Vector3(.094*i,.055,0),Vector3(.027,.012,.027),"fcda69",true)
	point(house,home.spots["电视"].look+Vector3(.1,-.15,0),"电视",Vector3(.4,.65,.88),"开关电视")
	var box:=point(house,desk+Vector3(.25,0,.1),"收藏盒",Vector3(.42,.52,.44),"收藏盒　1 代买贴纸　2 存钱　3 取钱　4 代买漫画　5 代买玩具")
	part(box,Vector3(0,.15,0),Vector3(.37,.29,.36),"a06236")
	part(box,Vector3(0,.31,0),Vector3(.4,.045,.39),"d39458")
	part(box,Vector3(0,.27,.19),Vector3(.065,.09,.018),"f1c85e")
	for i in 6:
		var piece:=part(box,Vector3(-.12+.12*(i%3),.376,-.085+(i/3)*.16),Vector3(.095,.077,.11),PALETTE[i],i>=3)
		piece.name=["卡牌","贴纸","漫画","玩具","漂亮石头","纪念品"][i]

func table(pos:Vector3) -> Node3D:
	var top:=Node3D.new()
	yard.add_child(top)
	top.position=pos
	part(top,Vector3(0,.68,0),Vector3(1.48,.09,.82),"ad7448")
	for x in [-.62,.62]:
		for z in [-.31,.31]: part(top,Vector3(x,.34,z),Vector3(.08,.68,.08),"33494a")
	return top

func build_yard() -> void:
	booth=Node3D.new()
	yard.add_child(booth)
	booth.position=Vector3(-53.6,.05,-1)
	booth.rotation.y=-PI/2
	part(booth,Vector3(0,1.2,-.56),Vector3(4.9,2.4,.12),"23716d")
	part(booth,Vector3(0,.43,0),Vector3(4.8,.86,1),"d9b581")
	part(booth,Vector3(0,.89,0),Vector3(5,.08,1.1),"76452c")
	for i in 15: part(booth,Vector3((i-7)*.34,2.46,.12),Vector3(.34,.13,1.65),"cf4530" if i%2 else "fff3c2").rotation.x=.12
	caption(booth,"星 河 小 卖 铺",Vector3(0,2.05,-.45),.012)
	for i in GOODS.size():
		var name:String=GOODS.keys()[i]
		var n:=point(booth,Vector3((i-2.5)*.76,.94,.25),name,Vector3(.65,.65,.53),"买%s　%d 元"%[name,GOODS[name]])
		for j in 3:
			part(n,Vector3((j-1)*.14,.17,0),Vector3(.135,.34,.16),PALETTE[i])
			part(n,Vector3((j-1)*.14,.19,.085),Vector3(.1,.12,.01),"fff0bd")
		caption(n,"%s %d元"%[name,GOODS[name]],Vector3(0,-.21,.32),.004)
	var vendor:=Actor.new()
	vendor.gear=false
	vendor.grown("开小卖部的",false,11,46,false)
	booth.add_child(vendor)
	vendor.position=Vector3(0,.1,-.25)
	vendor.pose(PI,0,0,false,false)
	for i in day.CLUBS.size():
		var station:=table(Vector3(-37+i*3,.08,-8))
		var title:String=day.CLUBS[i]
		var n:=point(station,Vector3(0,.73,0),title,Vector3(1,.65,.75),"参加"+title+"社")
		part(n,Vector3(0,.29,-.29),Vector3(1.27,.56,.065),PALETTE[i])
		caption(n,title+"社",Vector3(0,.33,-.248),.007)
		if i==5:
			part(n,Vector3(0,.02,0),Vector3(.51,.04,.51),"e3b675")
			for j in 9: part(n,Vector3(j%3*.075-.075,.05,j/3*.075),Vector3(.06,.03,.06),"262731" if j%2 else "fffff6",true)
		elif i==2:
			part(n,Vector3(0,.16,.15),Vector3(.04,.32,.04),"303438")
			part(n,Vector3(0,.34,.15),Vector3(.105,.14,.11),"202531",true)
		elif i==0:
			part(n,Vector3(0,.04,.09),Vector3(.55,.05,.25),"303744")
			for j in 3: part(n,Vector3(0,.07,.03+j*.06),Vector3(.43,.01,.025),"dce2e7")
		else:
			book(n,PALETTE[i])
			for j in 4: part(n,Vector3(.2+j*.04,.025,.1),Vector3(.024,.027,.27),PALETTE[j])
	for i in GAMES.size():
		var title:String=GAMES[i]
		var n:=point(yard,Vector3(-35+i*3.3,.12,5),title,Vector3(1,.95,.96))
		part(n,Vector3(0,.02,0),Vector3(1,.04,.9),"296969")
		caption(n,title,Vector3(0,.065,.28),.005).rotation.x=-PI/2
		match title:
			"跳绳","跳皮筋","翻花绳":
				for j in 24:
					var angle:=TAU*j/24
					part(n,Vector3(.295*cos(angle),.09,.295*sin(angle)),Vector3(.087,.031,.032),PALETTE[i%6]).rotation.y=-angle-PI/2
			"拍卡片": book(n,"d94331")
			"折纸飞机":
				for j in [-1,1]: part(n,Vector3(j*.068,.12,0),Vector3(.14,.015,.36),"fff7da").rotation=Vector3(0,j*.37,j*.23)
			"踢毽子":
				part(n,Vector3(0,.1,0),Vector3(.11,.09,.11),"eeae44",true)
				for j in [-1,0,1]: part(n,Vector3(.043*j,.22,0),Vector3(.052,.23,.03),PALETTE[j+1],true).rotation.z=-j*.42
			"捉迷藏":
				for j in [-1,1]: part(n,Vector3(.09*j,.2,0),Vector3(.16,.16,.11),"ee6534",true)
			_:
				var radius:float={"篮球":.25,"足球":.23,"乒乓球":.06,"弹弹珠":.045}[title]
				part(n,Vector3(0,.06+radius/2,0),Vector3.ONE*radius,"e8762d" if title=="篮球" else "fff0bc",true)
				if title=="乒乓球":
					part(n,Vector3(.22,.09,0),Vector3(.19,.03,.21),"b82d25",true)
					part(n,Vector3(.22,.09,.15),Vector3(.045,.03,.15),"cd935e")
	guide=Actor.new()
	guide.gear=false
	guide.coat=Color("d44c35")
	guide.grown("公务员",false,23,32)
	yard.add_child(guide)
	guide.position=Vector3(-14,.08,-1)
	guide.pose(PI,0,0,false,false)
	var radio:=point(yard,Vector3(-16,.08,-1),"广播体操",Vector3(.9,1.2,.65))
	part(radio,Vector3(0,.55,0),Vector3(.65,1.1,.43),"2b404a")
	for y in [.32,.8]: part(radio,Vector3(0,y,.22),Vector3(.41,.41,.08),"171e23",true)
	caption(radio,"课间操",Vector3(0,1.25,0))
	for row in [["秘密角落",-46,-33],["观察昆虫",-48,9],["遗失的笔袋",11,-9],["漂亮石头",49,12],["失物招领",-30,-8]]:
		var name:String=row[0]
		var n:=point(yard,Vector3(row[1],.1,row[2]),name,Vector3(.65,.55,.6))
		match name:
			"观察昆虫":
				part(n,Vector3(0,.07,0),Vector3(.44,.1,.22),"4e9036",true)
				part(n,Vector3(0,.15,0),Vector3(.105,.085,.13),"cf251d",true)
				for j in [-1,1]: part(n,Vector3(.027*j,.181,0),Vector3(.022,.022,.022),"141a1b",true)
			"失物招领":
				part(n,Vector3(0,.2,0),Vector3(.64,.4,.48),"36786f")
				caption(n,name,Vector3(0,.22,.25))
			_: part(n,Vector3(0,.075,0),Vector3(.3,.14,.15),"9bb2bf" if name=="漂亮石头" else "d9503a",true)
	mascot=point(yard,Vector3(-43,.1,-27),"找到伙伴",Vector3(.65,1.5,.65))
	var child:=Actor.new()
	child.gear=false
	mascot.add_child(child)
	child.scale=Vector3.ONE*.78
	child.pose(PI,0,0,false,false)
	toggle(mascot,false)

func toggle(node:Node3D,on:bool) -> void:
	node.visible=on
	node.get_node("互动").collision_layer=2 if on else 0

func refresh() -> void:
	if not is_instance_valid(house): return
	var h:float=life.day.hour
	var d:Dictionary=day.today()
	var meal:="早餐" if h<10 else ("午饭" if h<16 else "晚餐")
	nodes["饭菜"].get_node("互动").label="吃"+meal+" · 家人做的饭菜"
	toggle(nodes["饭菜"],meal not in d.done and (h>=6 and h<10 or h>=11 and h<14 or h>=17 and h<22))
	toggle(nodes["穿衣"],"穿衣" not in d.done)
	toggle(nodes["遗失的笔袋"],"遗失的笔袋" not in d.done)
	toggle(nodes["漂亮石头"],"漂亮石头" not in d.done)
	for item in ["卡牌","贴纸","漫画","玩具","漂亮石头","纪念品"]:
		nodes["收藏盒"].get_node(item).visible=life.s.pupil.items.has(item)
	outfit.visible="穿衣" in d.done
	guide.visible=day.recess()=="课间操"
	if not d.has("growth"):
		d.growth=true
		for m in life.s.mates:
			if not m.has("growth"): continue
			if m.growth.size()<day.grade():
				m.growth.append([day.grade(),m.ability,m.friends.duplicate()])
			m.ability=clampf(m.ability+(.09 if m.trait_name=="好胜" else .04)+sin(m.k+d.date)*.12,1,99)
			if (m.k+d.date)%30==0: m.friends[2]=(m.friends[2]+1)%49
	if peer and is_instance_valid(friend):
		if life.at_home() and peer.get("visit",false) and friend.global_position.distance_to(life.player.global_position)<3:
			day.bond(peer,"做客")
		if life.classroom.inside() and life.day.hour<16.5:
			day.bond(peer,"结伴上学")
			dismiss()
		elif life.at_home() and h>=16.5 and not peer.get("visit",false):
			day.bond(peer,"结伴回家")
			dismiss()
	if h>=6 and h<8 and life.at_home() and not friend and (not day.permitted("独行") or life.s.pupil.has("partner")) and not d.has("escort"):
		d.escort=true
		var who:Dictionary=life.s.mates[0]
		for m in life.s.mates:
			if m.k==life.s.pupil.get("partner",-1): who=m
		follow(who,life.world.birth_home.outside.global_position)
		life.hud.say(who.n+"在楼下等你，可以一起上学。",4)

func collect(name:String,count:=1) -> void:
	var bag:Dictionary=life.s.pupil.items
	bag[name]=bag.get(name,0)+count
	if bag[name]<=0: bag.erase(name)

func buy(name:String,at_home:=false) -> void:
	var p:Dictionary=life.s.pupil
	if not at_home and not day.permitted("购物"):
		life.hud.say("还不能独自购物，回家可以托家人买贴纸。")
		return
	if p.money<GOODS[name]:
		life.hud.say("还差 %d 元"%(GOODS[name]-p.money))
		return
	gesture("购物")
	p.money-=GOODS[name]
	collect(name)
	life.hud.say("收好%s，还剩 %s 元。"%[name,preload("res://脚本/生存.gd").yuan(p.money)])

func use(name:String) -> void:
	if life.stage()!="小学" or life.player.locked: return
	var h:float=life.day.hour
	var d:Dictionary=day.today()
	var n:Node3D=nodes[name]
	if name in GOODS:
		buy(name)
		return
	if name in GAMES or name in day.CLUBS or name in ["广播体操","掌机"]:
		begin(name)
		return
	var words:=name
	match name:
		"闹钟":
			if h>=20 or h<5:
				life.day.advance_time(fposmod(6.5-h,24))
				life.player.life.change(3,80)
				words="早上好！"
			elif h>=11 and h<14:
				life.day.advance_time(minf(.5,14-h))
				life.player.life.change(3,20)
				words="睡了个午觉"
			else:
				day.reward("起床")
				words="关掉闹钟，床边有校服，洗手池旁有牙刷。"
		"饭菜":
			var meal:="早餐" if h<10 else ("午饭" if h<16 else "晚餐")
			if day.reward(meal):
				day.meal()
				words=meal+"吃饱了，走近家人按 E 聊聊。"
		"洗漱":
			if day.reward("晚间洗漱" if h>17 else "洗漱"): life.player.life.change(5,3)
			words="刷牙洗脸"
		"穿衣":
			life.player.set_outerwear(true)
			day.reward(name)
			words="穿好蓝白校服"
		"整理书包":
			day.reward("晚间整理" if h>=16 else name)
			words="书包已整理，%d 科作业待写。"%life.s.get("hw",[]).size()+(life.commute.words() if h<11.5 else "")
			if h<14: life.classroom.guide()
		"复习","预习","阅读":
			var subject:="数学" if name!="阅读" else "语文"
			var row:Array=day.Course.lesson(subject,day.grade(),life.day.date+int(name=="预习"))
			if day.reward(name): day.gain(subject,.25 if day.grade()==2 else .12)
			words="%s · %s　%s　%s"%[name,row[0],row[1],row[2]]
		"电视":
			var screen=life.world.birth_home.tv_glow
			life.world.birth_home.controls["电视"].use()
			words="电视开了" if screen.visible else "电视关了"
		"收藏盒":
			var items:PackedStringArray=[]
			for item in life.s.pupil.items: items.append("%s × %d"%[item,life.s.pupil.items[item]])
			words="　".join(items)
		"漂亮石头","遗失的笔袋":
			if day.reward(name): collect(name)
			words="捡到"+name
		"失物招领":
			if life.s.pupil.items.has("遗失的笔袋"):
				collect("遗失的笔袋",-1)
				day.reward("归还失物")
				words="笔袋已交到失物招领处。"
		"观察昆虫":
			if day.reward(name): day.gain("理科",.3)
			words="瓢虫有六条腿，是昆虫。"
		"秘密角落":
			if day.reward(name): collect("纪念品")
			words="教学楼后面藏着一枚校徽。"
		"找到伙伴":
			if playing=="捉迷藏" and n.visible and n.global_position.distance_to(life.player.global_position)<3: finish()
			return
	if name in ["饭菜","洗漱","穿衣","整理书包","阅读","复习","预习","观察昆虫","失物招领","漂亮石头"]: gesture(name)
	if name!="电视":
		var tween:=n.create_tween()
		tween.tween_property(n,"rotation:x",-.32,.16)
		tween.tween_property(n,"rotation:x",0.0,.19)
	refresh()
	life.hud.say(words,4)

func dismiss() -> void:
	if is_instance_valid(friend): friend.queue_free()
	friend=null
	peer={}
	trail.clear()

func follow(m:Dictionary,pos:Vector3) -> void:
	dismiss()
	peer=m
	friend=Actor.new()
	friend.gear=true
	friend.classmate(m)
	life.world.city.add_child(friend)
	friend.scale=Vector3.ONE*life.player._avatar.scale.x
	friend.global_position=pos
	caption(friend,m.n,Vector3(0,1.87,0)).billboard=BaseMaterial3D.BILLBOARD_ENABLED
	Spot.make(friend,Vector3.ZERO,Vector3(.6,1.7,.6),"和"+m.n+"暂时分开",dismiss)

func social(m:Dictionary,code:int) -> void:
	var items:Dictionary=life.s.pupil.items
	var event:=""
	match code:
		KEY_1:
			var offer:="卡牌" if m.item!="卡牌" else "贴纸"
			if not items.has(offer):
				life.hud.say("拿一张%s来换我的%s吧。"%[offer,m.item])
				return
			collect(offer,-1)
			collect(m.item)
			event="交换"+m.item
			m.item=offer
		KEY_2:
			if m.get("loan",false):
				collect("铅笔")
				m.loan=false
				event="还文具"
			elif items.has("铅笔"):
				collect("铅笔",-1)
				m.loan=true
				event="借文具"
			else:
				life.hud.say("铅笔都借出去了。")
				return
		KEY_3:
			if not items.has("零食"):
				life.hud.say("书包里没有零食。")
				return
			collect("零食",-1)
			event="分享零食"
		KEY_4,KEY_5:
			if code==KEY_5 and (not day.permitted("外出") or m.trust<25):
				life.hud.say("先和同学熟悉起来，等家长允许一起外出。")
				return
			m.visit=code==KEY_5
			event="邀请做客" if m.visit else "结伴"
			follow(m,life.player.global_position+life.player.global_basis.x*.7)
			life.s.pupil.partner=m.k
		KEY_6:
			if day.grade()!=6:
				life.hud.say("到六年级再互写毕业留言吧。")
				return
			if m.get("signed",false): return
			m.signed=true
			event="毕业留言"
			collect("纪念品")
			day.Story.remember(life.s,life.day.date,m.n+"：毕业以后也要一起玩"+m.interest+"！")
	gesture(event)
	day.bond(m,event)
	life.hud.say(m.n+" · "+event)

func key(code:int) -> bool:
	if not is_instance_valid(yard) or code<KEY_1 or code>KEY_6: return false
	if playing!="" and code<=KEY_3:
		press(code-KEY_1)
		return true
	var target=life.player.target
	if not is_instance_valid(target): return false
	if code==KEY_1 and target==nodes["闹钟"].get_node("互动"):
		life.day.advance_time(1.0/6)
		day.reward("赖床")
		life.hud.say("又躺了十分钟。")
		return true
	if target==nodes["收藏盒"].get_node("互动"):
		if code in [KEY_1,KEY_4,KEY_5]:
			buy({KEY_1:"贴纸",KEY_4:"漫画",KEY_5:"玩具"}[code],true)
		elif code in [KEY_2,KEY_3]:
			if not day.permitted("管钱"):
				life.hud.say("家人还在帮你保管零花钱。")
				return true
			var p:Dictionary=life.s.pupil
			var amount:=1 if code==KEY_2 else -1
			if p.money>=amount and p.get("savings",0)+amount>=0:
				p.money-=amount
				p.savings=p.get("savings",0)+amount
			var level:=Growth.saves(life.s)
			life.hud.say("口袋 %s 元　存钱盒 %d 元 · 累计存钱目标 %d/3（5/15/30元）"%[preload("res://脚本/生存.gd").yuan(p.money),p.get("savings",0),level])
		return true
	for m in life.classroom.mates:
		if target==m[3]:
			social(m[1],code)
			return true
	return false

const TASKS := {
	"编程":["前进两格，再右转，再前进。1 前进  2 右转  3 左转","1121"],
	"绘画":["调橙色，再落笔。1 红  2 黄  3 画","123"],
	"合唱":["跟唱 do mi re do。1 do  2 re  3 mi","1321"],
	"科技制作":["连通电路。1 电池  2 灯泡  3 闭合开关","123"],
	"书法":["写一个大字。1 横  2 撇  3 捺","123"],
	"棋类":["走马日字。1 右  2 上  3 左，走到右二上一","112"],
	"折纸飞机":["1 对折  2 折翼  3 放飞","1223"],
	"翻花绳":["1 挑线  2 交叉  3 翻腕","1213"],
	"广播体操":["1 伸展  2 扩胸  3 踢腿","11223321"],
	"掌机":["记住顺序，按亮色键。",""]}

func begin(title:String) -> void:
	if title=="广播体操" and day.recess()!="课间操":
		life.hud.say("上午 09:30 到 09:50 做操。")
		return
	if title=="掌机" and not day.permitted("电子"):
		life.hud.say("家人还没允许使用掌机。")
		return
	cancel()
	active=nodes[title]
	playing=title
	activity_origin=active.global_position
	start=clock
	step=0
	if title=="捉迷藏":
		mascot.position=Vector3(-45+posmod(life.day.date,5),.1,-29-posmod(life.day.date,8))
		toggle(mascot,true)
		life.hud.say("同学藏在教学楼西边，找到后按 E。",5)
	elif title in TASKS:
		sequence=TASKS[title][1]
		if title=="掌机":
			for i in 5: sequence+=str(randi_range(1,3))
		life.hud.say(TASKS[title][0]+"　"+sequence,7)
	elif title in ["足球","篮球","乒乓球","弹弹珠"]:
		life.hud.say("瞄准前方，1 发力，2 轻推。把球送到白圈里。",5)
		var goal:=Node3D.new()
		active.add_child(goal)
		goal.name="目标"
		goal.position=Vector3(0,1.7 if title=="篮球" else .04,4)
		if title=="篮球":
			part(goal,Vector3(0,.34,.59),Vector3(1.46,.94,.07),"e8efe2")
			part(goal,Vector3(0,-.67,.71),Vector3(.09,2.14,.09),"22504b")
		elif title=="足球":
			for side in [-1,1]: part(goal,Vector3(side*.58,.4,0),Vector3(.055,.8,.055),"ffffff")
			part(goal,Vector3(0,.8,0),Vector3(1.22,.055,.055),"ffffff")
		for j in 18:
			var a:=TAU*j/18
			part(goal,Vector3(.55*cos(a),0,.55*sin(a)),Vector3(.21,.04,.04),"fff7d6").rotation.y=-a-PI/2
	else: life.hud.say("跟节拍按 1，连续三次。跳绳和皮筋也可以按空格跳。",5)

var sequence:=""

func cancel() -> void:
	if is_instance_valid(active):
		var goal:=active.get_node_or_null("目标")
		if goal:
			active.remove_child(goal)
			goal.queue_free()
		active.rotation=Vector3.ZERO
		if active.has_meta("base"):
			for obj in active.get_children():
				if obj.has_meta("rest"): obj.position=obj.get_meta("rest")
		if active.get_child_count()>2: active.get_child(2).show()
	if is_instance_valid(ball): ball.queue_free()
	if is_instance_valid(mascot): toggle(mascot,false)
	ball=null
	active=null
	playing=""

func finish() -> void:
	var club:bool=playing in day.CLUBS
	if club and playing not in life.s.pupil.clubs: life.s.pupil.clubs.append(playing)
	if day.reward(playing):
		Growth.record(life.s,life.day.date,"小学社团·"+playing if club else "小学游戏",":"+playing)
		day.gain("手艺" if club else "运动",.45 if club and day.grade()==3 else .2)
		life.player.life.change(5,5)
		if peer: day.bond(peer,playing)
		if playing=="广播体操" and day.grade()>=5:
			for m in life.s.mates:
				if m.trait_name=="热心": day.bond(m,"集体操")
		if club:
			for m in life.s.mates:
				if m.interest==playing: day.bond(m,playing+"社")
	var growth: String = " · 参加%d次"%Growth.count(life.s,"小学社团·"+playing) if club else " · 游戏累计%d次"%Growth.count(life.s,"小学游戏")
	life.hud.say(playing+"完成！"+growth)
	cancel()

func press(button:int) -> void:
	if ball or playing=="捉迷藏": return
	if playing in TASKS:
		if str(button+1)!=sequence[step]:
			step=0
			life.hud.say("从头再试　"+sequence)
			return
		step+=1
		active.rotation.z=.08*[-1,1,0][button]
		match playing:
			"折纸飞机": Foley.play(active, Foley.PAPER)
			"书法": Foley.play(active, Foley.PENCIL, -14.0)
			"掌机", "科技制作", "编程": Foley.play(active, Foley.CLICK, -12.0)
			"棋类": Foley.play(active, Foley.BLOCKS)
		if playing == "绘画" and button == 2: Foley.play(active, Foley.PENCIL, -12.0)
		if playing=="广播体操":
			day.ring()
			gesture(["伸展","扩胸","踢腿"][button])
		else: gesture(playing)
		if step==sequence.length():
			if playing=="折纸飞机":
				ball=active.get_child(2).duplicate()
				yard.add_child(ball)
				ball.global_position=activity_origin+Vector3.UP
				velocity=-life.player.cam.global_basis.z*6+Vector3.UP*2
			else: finish()
		else: life.hud.say("%s　%s"%[TASKS[playing][0],sequence.substr(step)])
	elif active.has_node("目标"):
		if ball: return
		gesture(playing)
		ball=active.get_child(2).duplicate()
		yard.add_child(ball)
		ball.global_position=activity_origin+Vector3.UP*.22
		active.get_child(2).hide()
		var aim:Vector3=-life.player.cam.global_basis.z
		aim.y=0
		velocity=aim.normalized()*(4.7 if button==0 else 3.4)+Vector3.UP*(6.0 if playing=="篮球" else 4.2)
	else:
		var beat:=fmod(clock-start,1.0)
		if beat<.3 or beat>.7:
			if clock<next_tick: return
			next_tick=clock+.65
			step+=1
			gesture(playing)
			if step==3: finish()
			else: life.hud.say("连中 %d 次"%step)
		else:
			step=0
			life.hud.say("等器材落下再试。")

func tick(dt:float) -> void:
	if not is_instance_valid(yard): return
	clock+=dt
	animate(dt)
	var pos:Vector3=life.player.global_position
	if is_instance_valid(friend):
		var gap:=friend.global_position.distance_to(pos)
		if gap<7 and (trail.is_empty() or trail.back().distance_to(pos)>.35): trail.append(pos)
		if trail.size()>3:
			var to:Vector3=trail[0]-friend.global_position
			friend.global_position=friend.global_position.move_toward(trail[0],dt*5)
			friend.pose(atan2(-to.x,-to.z),0,clock*10,false,false,false,false,false,Vector3(0,0,-3))
			if to.length()<.16: trail.pop_front()
	if playing=="": return
	if playing=="广播体操" and day.recess()!="课间操":
		cancel()
		return
	if playing=="捉迷藏":
		if pos.distance_to(activity_origin)>80: cancel()
		return
	if pos.distance_to(activity_origin)>3.8 or life.player.locked:
		cancel()
		return
	if ball:
		ball.global_position+=velocity*dt
		velocity.y-=dt*(3 if playing=="折纸飞机" else 9.8)
		if playing!="折纸飞机" and ball.global_position.distance_to(active.get_node("目标").global_position)<.58:
			if playing == "篮球": Foley.play(active.get_node("目标"), Foley.NET, -7.0)
			finish()
		elif ball.global_position.y<activity_origin.y:
			if playing in ["篮球", "足球"]:
				Foley.play(yard, Foley.BALL, -8.0, 1.0 if playing=="篮球" else .81, yard.to_local(ball.global_position))
			ball.queue_free()
			ball=null
			if playing=="折纸飞机": finish()
			else:
				active.get_child(2).show()
				life.hud.say("差一点，调整方向再试。")
	elif playing not in TASKS and not active.has_node("目标"):
		if not active.has_meta("base"): active.set_meta("base",active.position)
		for obj in active.get_children():
			if obj.get_index()<2 or obj is Label3D: continue
			if not obj.has_meta("rest"): obj.set_meta("rest",obj.position)
			var base:Vector3=obj.get_meta("rest")
			var phase:float=(clock-start)*TAU
			if playing=="跳绳":
				obj.position=Vector3(base.x,.46+sin(phase)*(base.z+.38),cos(phase)*(base.z+.38))
			elif playing=="拍卡片": obj.position.y=base.y+.12*absf(sin(phase*.5))
			else: obj.position.y=base.y+absf(sin(phase*.5))*.44
		if playing in ["跳绳","跳皮筋"] and life.player._key(KEY_SPACE) > 0 and not life.player.is_on_floor(): press(0)


# 短暂改变手臂、腿和道具姿态，不接管移动和镜头。
func gesture(action:String) -> void:
	movement=action
	beat_time=0.0

func animate(dt:float) -> void:
	if movement=="": return
	beat_time+=dt
	var span:=1.25 if movement in ["饭菜","洗漱","复习","预习","阅读"] else .55
	if beat_time>=span or life.player.locked:
		movement=""
		hands.hide()
		if guide.visible:
			guide.pose(PI,0,0,false,false)
			if life.classroom.period<0 and day.recess()=="课间操":
				for m in life.classroom.mates: m[0].pose(0,0,0,false,false)
		return
	hands.visible=not life.player.third_person
	var actor=hands if hands.visible else life.player._avatar
	if hands.visible: actor.reset_pose(true)
	var k:=sin(PI*beat_time/span)
	var wave:=sin(beat_time*18)*k
	var right:=Vector3(.17,.89,-.31).lerp(Vector3(.15,1.25,-.48),k)
	var left:=Vector3(-.22,.9,-.31)
	match movement:
		"饭菜":
			left=Vector3(-.15,.9+k*.33,-.41)
			right=Vector3(.15,1.06+.33*k,-.42+.17*k)
			actor.props.put("便当",left)
			actor.props.put("筷子",right,Vector3(0,0,.25*wave))
		"洗漱":
			right=Vector3(.12+wave*.09,1.08+.32*k,-.29)
			actor.props.put("毛巾",right,Vector3(-.4,0,wave*.25))
			actor.props.put("水花",right-Vector3.UP*.08)
		"阅读","复习","预习","整理书包":
			left=Vector3(-.17,.92+.31*k,-.4)
			right=left+Vector3(.32,.03+wave*.04,0)
			actor.props.put("书",(left+right)*.5,Vector3(-.46,0,0))
		"伸展","扩胸","踢腿":
			right=Vector3(.24+.56*k,.92+.36*k,-.12) if movement=="扩胸" else Vector3(.23,.95+.84*k,-.23)
			left=Vector3(-right.x,right.y,right.z)
			guide.reach(0,left)
			guide.reach(1,right)
			for m in life.classroom.mates:
				m[0].reach(0,left)
				m[0].reach(1,right)
				if movement=="踢腿": m[0].legs[1].rotation.x=1.15*k
			if movement=="踢腿":
				guide.legs[0].rotation.x=1.15*k
				actor.legs[1].rotation.x=1.15*k
		"踢毽子","足球": actor.legs[1].rotation.x=1.05*k
		"篮球","跳绳","翻花绳","穿衣":
			right.y+=.27*k
			left=Vector3(-right.x,right.y,right.z)
		"绘画","书法","编程","掌机": right.x+=wave*.11
	actor.reach(0,left)
	actor.reach(1,right)

