extends Node3D
## 原星华广场真实退休居民在春节/中秋的自愿活动。无弹窗、奖励或空闲自动完成。
const Cal:=preload("res://脚本/社区节日历.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const Story:=preload("res://脚本/人生档案.gd")
const Npc:=preload("res://脚本/NPC人生接入.gd")
const Carry:=preload("res://脚本/手上动作/搬.gd")
const FONT:=preload("res://资源/字体.tres")
const SITE:="星华广场"
const OFFSET:=Vector3(-25,0,7)
const HOST:=Vector3(3.2,0,-1.6)
const RED:=Color("b83933")
const GOLD:=Color("e7bb67")
const PAIRS:=[["春风送暖百花开","瑞雪迎新万户欢","海上明月生","秋雨落梧桐"],["一院春光添喜气","千家笑语贺新年","青山入画屏","长街灯火夜"],["岁岁平安家家乐","年年如意户户欢","明月照窗前","风吹落叶黄"]]
const RIDDLES:=[["山楂果圆圆，秋日挂枝。寻它的颜色。","月盘圆圆如霜雪。寻它的颜色。","圆饼出炉，色似成熟秋穗。"],["团圆月盘，色如初霜。","刚出炉的月饼像秋穗。","辞旧迎新，颜色像熟石榴。"]]
var world:Travel
var host
var kind:=""
var day:=-1
var opened:=false
var read_it:=false
var choice:=-1
var lantern_step:=0
var done:=false
var last_weather:=-1
var board:Label3D
var upper:Label3D
var lower:Label3D
var lower_strip:MeshInstance3D
var cards:Array[StaticBody3D]=[]
var card_labels:Array[Label3D]=[]
var lanterns:Array[StaticBody3D]=[]
var bulbs:Array[MeshInstance3D]=[]
var lantern_labels:Array[Label3D]=[]
var paper:Node3D
var paper_text:Label3D
var stick:StaticBody3D
var reader:StaticBody3D
var submit:StaticBody3D
var solid:StaticBody3D
var lantern_solid:StaticBody3D
var carry:=Carry.new()
var lantern_group:Node3D
var spring_group:Node3D
var lamps:Array[OmniLight3D]=[]
func setup(w:Travel,site_at:Transform3D,person)->void:
	world=w;host=person;transform=site_at*Transform3D(Basis.IDENTITY,OFFSET)
	name="社区真实节日工坊"
	add_child(carry);carry.player=w.player;carry.build();carry.hold=Vector3(0,-.56,.55);carry.grip=.16
	solid=StaticBody3D.new();add_child(solid)
	var s:=Shaper.quick()
	s.box(-4,2.7,-2.2,4,2.84,1.55,Shaper.CORRUGATED,Color("9c413c"))
	for x in [-3.8,3.8]:
		for z in [-2.05,1.4]:
			s.box(x-.06,0,z-.06,x+.06,2.7,z+.06,Shaper.METAL,Color("80574a"))
			_collider(Vector3(x,1.35,z),Vector3(.14,2.7,.14))
	s.box(-3.65,.68,-.65,-.3,.78,.2,Shaper.WOOD,Color("a77d58"));_collider(Vector3(-1.97,.4,-.225),Vector3(3.35,.8,.85))
	for x in [-3.45,-.52]:
		s.box(x-.07,0,-.52,x+.07,.68,.07,Shaper.WOOD,Color("855f41"))
	s.box(1.55,0,-2.0,3.05,2.05,-1.89,Shaper.WOOD,Color("6b4640"));_collider(Vector3(2.30,1.0,-1.945),Vector3(1.5,2.05,.11))
	add_child(s.build("真实节庆服务棚"))
	board=_label(self,"",Vector3(-1.75,1.68,-.88),.12)
	reader=Spot.make(self,Vector3(-1.75,.78,-.53),Vector3(.52,.27,.25),"阅读实际节日活动牌",_read)
	# 春节：实物下联选择、抱纸到展示门框再张贴。
	spring_group=Node3D.new();add_child(spring_group)
	_box(spring_group,Vector3(1.86,1.15,-1.85),Vector3(.40,1.5,.024),RED)
	lower_strip=_box(spring_group,Vector3(2.72,1.15,-1.85),Vector3(.40,1.5,.024),RED);lower_strip.hide()
	upper=_label(spring_group,"",Vector3(1.86,1.15,-1.82),.13)
	lower=_label(spring_group,"",Vector3(2.72,1.15,-1.82),.13)
	for i in 3:
		var pos:=Vector3(-3.18+i*.94,.80,.04)
		var n:=Spot.make(spring_group,pos,Vector3(.81,.19,.25),"领取下联",_take.bind(i));cards.append(n)
		_box(spring_group,pos+Vector3.UP*.023,Vector3(.76,.04,.22),RED)
		card_labels.append(_label(spring_group,"",pos+Vector3(0,.18,.04),.09))
	stick=Spot.make(spring_group,Vector3(2.72,.78,-1.75),Vector3(.48,.95,.19),"把手里的实际下联贴在门框",_paste)
	paper=Node3D.new();add_child(paper);_box(paper,Vector3.ZERO,Vector3(.42,.023,.27),RED)
	paper_text=_label(paper,"",Vector3(0,.018,0),.047);paper_text.rotation.x=-PI/2
	paper.hide()
	# 中秋：实际走到三盏灯，按板上的顺序亲自点亮；不做自动播放。
	lantern_group=Node3D.new();add_child(lantern_group)
	lantern_solid=StaticBody3D.new();lantern_group.add_child(lantern_solid);lantern_solid.collision_layer=0
	var colors:=[Color("ef6551"),Color("eaf2ff"),Color("f7ca65")]
	var pts:=[Vector3(-3.5,0,3.5),Vector3(0,0,5.6),Vector3(3.5,0,3.5)]
	for i in 3:
		var at:Vector3=pts[i]
		_box(lantern_group,at+Vector3.UP*.95,Vector3(.10,1.9,.10),Color("705242"))
		var col:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(.12,1.9,.12);col.shape=shape;col.position=at+Vector3.UP*.95;lantern_solid.add_child(col)
		var sphere:=MeshInstance3D.new();var mesh:=SphereMesh.new();mesh.radius=.25;mesh.height=.5
		var mat:=StandardMaterial3D.new();mat.albedo_color=colors[i];mat.emission_enabled=true;mat.emission=colors[i];mat.emission_energy_multiplier=.08
		mesh.material=mat;sphere.mesh=mesh;sphere.position=at+Vector3(0,1.65,0);lantern_group.add_child(sphere);bulbs.append(sphere)
		var l:=OmniLight3D.new();l.position=sphere.position;l.light_color=colors[i];l.omni_range=3.5;l.light_energy=1.0;l.hide();lantern_group.add_child(l);lamps.append(l)
		lanterns.append(Spot.make(lantern_group,at+Vector3.UP*1.35,Vector3(.63,.62,.63),"点亮"+["红灯","白灯","金灯"][i],_light.bind(i)))
		lantern_labels.append(_label(lantern_group,["红灯","白灯","金灯"][i],at+Vector3(0,2.03,.04),.11))
	submit=Spot.make(self,HOST+Vector3(0,.70,.5),Vector3(.63,.31,.35),"向实际活动主持人交验",_review)
	_box(self,submit.position+Vector3.UP*.04,Vector3(.55,.10,.29),Color("b9a583"))
	hide();solid.collision_layer=0;_update()
func _collider(at:Vector3,size:Vector3)->void:
	var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=size;c.shape=sh;c.position=at;solid.add_child(c)
func _box(parent:Node3D,at:Vector3,size:Vector3,color:Color)->MeshInstance3D:
	var n:=MeshInstance3D.new();var m:=BoxMesh.new();m.size=size;var a:=StandardMaterial3D.new();a.albedo_color=color;m.material=a;n.mesh=m;n.position=at;parent.add_child(n);return n
func _label(parent:Node3D,text:String,at:Vector3,h:float)->Label3D:
	var l:=Label3D.new();l.font=FONT;l.font_size=64;l.pixel_size=h/64;l.outline_size=4;l.modulate=Color("fff1d2");l.text=text;l.position=at;parent.add_child(l);return l
func _tell(s:String)->void:world.notice.emit(s)
func _near(n:Node3D)->bool:
	var p:=world.player
	return opened and world.in_city and p.global_position.distance_to(n.global_position)<2.9 and not p.riding and not p.flying and not p.locked and not p.held and p.can_open
func _reset()->void:
	if is_instance_valid(carry.thing):carry.free_hands()
	if is_instance_valid(paper):paper.hide()
	read_it=false;choice=-1;lantern_step=0;done=false
func _read()->void:
	if not _near(reader):return
	read_it=true
	_tell("领一份下联，亲手贴到门框后交主持人。" if kind=="春节" else "读提示，走到对应三盏灯依次操作。错序会熄灯，可以重试。")
	_update()
func _pair()->Array:return PAIRS[posmod(day,PAIRS.size())]
func _vertical(s:String)->String:
	var chars:PackedStringArray=[]
	for i in s.length():chars.append(s[i])
	return "\n".join(chars)
func _correct()->int:return posmod(day,3)
func _take(i:int)->void:
	if kind!="春节" or not _near(cards[i]) or not read_it or done or is_instance_valid(world.player.spare):return
	choice=i;paper_text.text=card_labels[i].text;paper.show()
	carry.take(paper,func()->String:return "放回下联",_return_paper,_return_paper)
	_update()
func _return_paper()->void:
	carry.free_hands();paper.hide();choice=-1;_update()
func _paste()->void:
	if not _near(stick) or carry.thing!=paper or kind!="春节":return
	if choice!=_correct():_tell("下联和上联意思不相配，拿回桌边重选。");_return_paper();return
	_return_paper();done=true;_update()
func _lantern_order()->Array:return [0,1,2] if posmod(day,2)==0 else [1,2,0]
func _light(i:int)->void:
	if kind!="中秋" or not _near(lanterns[i]) or not read_it or done or is_instance_valid(world.player.spare):return
	if i!=_lantern_order()[lantern_step]:
		lantern_step=0;_tell("灯序错了，三盏灯熄下；重新看牌。")
	else:
		lantern_step+=1
		if lantern_step==3:done=true
		else:_tell("这盏灯亮了，走到下一盏。")
	_update()
func _review()->void:
	if not _near(submit) or not done or not is_instance_valid(host) or not host.visible or host.activity!="节日主持" or host.global_position.distance_to(world.player.global_position)>3.5:return
	var life=world.player.life;var action:="春节亲手选贴春联并向"+String(host.name)+"拜年" if kind=="春节" else "中秋亲手点亮三盏灯并和"+String(host.name)+"猜灯谜"
	if Npc.encounter(life,host.npc_profile,day,SITE+kind+"活动",action,"","合作"):
		var s:Dictionary=life.data.get("story",{})
		if not s.is_empty():Story.remember(s,day,action)
		_tell(String(host.name)+"：过节好！今天这份活动真是你自己完成的。")
	else:_tell(String(host.name)+"：今天已经一起庆祝过啦。")
func tick(near:bool)->void:
	var d:int=world.day_night.date
	var k:=Cal.event(d)
	var on:bool=near and world.in_city and Cal.is_open(k,world.day_night.hour,world.day_night.weather_mode)
	if d!=day or k!=kind or on!=opened:
		_reset();day=d;kind=k;opened=on;_update()
	elif world.day_night.weather_mode!=last_weather:_update()
	last_weather=world.day_night.weather_mode
	visible=near and not kind.is_empty()
	solid.collision_layer=3 if visible else 0
	lantern_solid.collision_layer=3 if visible and kind=="中秋" else 0
func host_active(person)->bool:return opened and person==host
func _closed_text()->String:
	if kind=="":return ""
	var hours:="10:00–17:00" if kind=="春节" else "17:00–21:30"
	var reasons:={1:"沙尘暂歇",3:"雷雨暂歇",6:"降雪暂歇"}
	var why:String=reasons.get(world.day_night.weather_mode,"未到开放时间")
	return kind+"活动 "+hours+"\n"+why+" · 可改天或天气好转再来"
func _update()->void:
	if not is_instance_valid(board):return
	spring_group.visible=kind=="春节";lantern_group.visible=kind=="中秋"
	board.text=("春节写春联 · "+_pair()[0]+"\n选下联→贴门框→拜年" if kind=="春节" else "中秋灯谜 · "+(RIDDLES[posmod(day,2)][mini(lantern_step,2)])+"\n亲手点灯 %d/3"%lantern_step) if opened else _closed_text()
	if kind=="春节":
		upper.text=_vertical(_pair()[0]);lower.text=_vertical(_pair()[1]) if done else _vertical("待贴下联")
		lower_strip.visible=done
		for i in 3:card_labels[i].text=_pair()[1] if i==_correct() else _pair()[2+(i if i<_correct() else i-1)]
	for i in 3:
		cards[i].collision_layer=2 if opened and kind=="春节" and not done else 0
		lanterns[i].collision_layer=2 if opened and kind=="中秋" and not done else 0
		var lit:bool=kind=="中秋" and opened and i in _lantern_order().slice(0,lantern_step)
		lamps[i].visible=lit
		bulbs[i].mesh.material.emission_energy_multiplier=1.5 if lit else .08
	reader.collision_layer=2 if opened else 0
	stick.collision_layer=2 if opened and kind=="春节" and not done else 0
	submit.collision_layer=2 if opened and done else 0
