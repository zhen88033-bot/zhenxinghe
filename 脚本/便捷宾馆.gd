extends Node3D
## 原门脸局部坐标，+Z 朝街。营业和旅客房卡分开，保留一楼原有的 H5 单间工位。
const Card:=preload("res://脚本/宾馆房卡.gd")
const Spot:=preload("res://脚本/人生互动.gd")
const Block:=preload("res://脚本/住宅楼.gd")
const H:=2.95
const WOOD:=Color("87573f")
const IVORY:=Color("eee6d6")
const INK:=Color("204846")
const BRASS:=Color("d5ab6e")
var lift:Lift
var site:Vector3
var folk
var player:Player
var day
var count:int
var half:float
var rooms:Dictionary={}
var desk
var placard:Label3D
var art:=Shaper.quick()

func _lamp(parent:Node3D,at:Vector3,r:float)->OmniLight3D:
	var l:=OmniLight3D.new()
	l.position=at;l.omni_range=r;l.light_color=Color("ffe4bb");l.light_energy=1.25
	parent.add_child(l)
	return l

func _lift()->void:
	var parts:=Block.new()
	lift=Lift.new()
	parts.lift=lift
	lift.name="电梯"
	lift.rotation.y=PI
	lift.position=Vector3(-1.02,0,-6.68)
	var stops:Array[float]=[]
	var floors:Array[int]=[]
	for i in count:
		stops.append(H*i)
		floors.append(i+1)
	lift.stops=stops
	lift.floors=floors
	lift.floor_height=H
	var car: StaticBody3D = parts._solid("轿厢", 1, [[-.9, -.1, -.86, .9, 0, .8], [-.9, 2.3, -.86, .9, 2.4, .8], [-.9, 0, .75, .9, 2.3, .85], [-.95, 0, -.8, -.85, 2.3, .8],
		[.85, 0, -.8, .95, 2.3, .8], [-.9, 0, -.78, -.47, 2.3, -.74], [.47, 0, -.78, .9, 2.3, -.74]])
	lift.add_child(car)
	for part in ["轿厢", "轿厢灯"]:
		var mi := MeshInstance3D.new()
		mi.mesh = load("res://资源/网格/城家_%s.res" % part)
		car.add_child(mi)
	_lamp(car, Vector3(0, 2.1, .05), 3.2)
	car.add_child(parts._lift_doors("轿门", -.80, "轿门"))
	car.add_child(parts._sound("运行声", "lift", -9))
	car.add_child(parts._sound("到站声", "ding", -8))
	car.add_child(parts._screen(Vector3(.828, 1.8, -.53), -PI / 2, 78))
	car.add_child(parts._screen(Vector3(0, 2.2, -.733), 0, 78, "楼层显示2"))
	var plate := Shaper.new()
	plate.box(.825, .62, -.68, .84, 1.66, -.36, Shaper.CHROME, Color("c4c8ca"))
	car.add_child(plate.build("按键板"))
	var gap := minf(.095, .94 / ceilf(floors.size() / 3.0))
	for i in floors.size():
		var words := "按 1 层　大堂" if i == 0 else "按 %d 层　%s" % [floors[i], "客房"]
		parts._button(car, "按钮%d" % floors[i], words, i, Vector3(.823, 1.10 + i / 3 * gap, -.43 - i % 3 * .095), -PI / 2, str(floors[i]))
		if gap < .09: car.get_node("按钮%d" % floors[i]).scale = Vector3(1, gap / .09, 1)
	for i in floors.size():
		var hall: Node3D = parts._lift_doors("层门%d" % floors[i], -.845, "层门1")
		hall.position.y = stops[i]
		lift.add_child(hall)
		hall.add_child(parts._screen(Vector3(0, 2.39, -1.16), PI, 110))
		parts._button(hall, "叫梯", "叫电梯", i, Vector3(.75, 1.05, -1.13), PI, "▲" if i == 0 else "▼")
	parts.lift = null
	parts.gate.free()
	parts.free()
	add_child(lift)

func _label(words:String,at:Vector3,size:float,back:=false)->Label3D:
	var l:=Label3D.new()
	l.font=preload("res://资源/字体.tres")
	l.font_size=64;l.pixel_size=size/64;l.text=words
	l.position=at;l.modulate=Color("ffedc7");l.outline_size=6
	if back:l.rotation.y=PI
	add_child(l)
	return l

func _box(at:Vector3,d:Vector3,c:Color,mat:=Shaper.WOOD,solid:=true)->void:
	var a:=at-d*.5
	var b:=at+d*.5
	art.box(a.x,a.y,a.z,b.x,b.y,b.z,mat,c)
	if solid:art.col(a.x,a.y,a.z,b.x,b.y,b.z)

func _stairs(y:float)->void:
	# 双跑楼梯，踏面与连续坡碰撞共用起止点，中间平台可掉头。
	var run:=1.96
	var rise:=H*.5
	var width:=(half-.14)/2
	_box(Vector3(half*.5,y+rise-.065,-7.43),Vector3(half-.08,.13,.94),IVORY,Shaper.TERRAZZO)
	for j in 2:
		var x:=.05+width*(j+.5)
		var z:=-5.0 if j==0 else -6.96
		var sign_z:=-1 if j==0 else 1
		var base:=Vector3(x,y+rise*j,z)
		for i in 9:
			var p:=base+Vector3(0,rise*(i+1)/9,sign_z*run*(i+.5)/9)
			_box(p-Vector3.UP*.09,Vector3(width,.18,run/9+.002),Color("c1b4a1"),Shaper.TERRAZZO,false)
			_box(p+Vector3(0,.002,-sign_z*.09),Vector3(width,.006,.025),BRASS,Shaper.METAL,false)
		var dir:=Vector3(0,rise,sign_z*run)
		art.push(Transform3D(Basis(Vector3.RIGHT,-sign_z*atan2(rise,run)),base+dir*.5))
		art.col(-width*.5,-.13,-dir.length()*.5,width*.5,0,dir.length()*.5)
		art.pop()
		var rail:=base+Vector3((1-2*j)*(width*.5-.03),.88,0)
		art.tube(rail,rail+dir,.035,.035,10,Shaper.WOOD,WOOD,true)
		for k in 5:
			var a:=rail+dir*k/4.0
			art.tube(a-Vector3.UP*.88,a,.018,.018,8,Shaper.METAL,BRASS)
	_box(Vector3(.05+width,y+rise,-5.96),Vector3(.06,H,1.91),INK,Shaper.PAINT)

func _core()->void:
	_box(Vector3(0,H*count*.5,-7.95),Vector3(half*2,H*count,.10),IVORY,Shaper.PLASTER)
	for side in [-1,1]:
		_box(Vector3(side*(half-.045),H*count*.5,-4),Vector3(.09,H*count,8),IVORY,Shaper.PLASTER)
	_box(Vector3(-.025,H*count*.5,-6.46),Vector3(.09,H*count,2.9),IVORY,Shaper.PLASTER)
	for i in count:
		var y:=H*i
		_box(Vector3(0,y-.06,-2.5),Vector3(half*2,.12,5),IVORY,Shaper.TERRAZZO)
		_box(Vector3(-half*.5,y-.06,-5.4),Vector3(half,.12,.8),IVORY,Shaper.TERRAZZO)
		for side in [-1,1]:
			_box(Vector3(-1.02+side*.75,y+1.1,-5.79),Vector3(.51,2.2,.1),INK,Shaper.PAINT)
		_box(Vector3(-1.02,y+2.54,-5.79),Vector3(2,.8,.1),INK,Shaper.PAINT)
		_label("%dF"%[i+1],Vector3(-1.73,y+1.65,-5.71),.22)
		_lamp(self,Vector3(.1,y+2.52,-4.49),3.4)
		_box(Vector3(.1,y+2.76,-4.49),Vector3(1.4,.055,.18),IVORY,Shaper.GLOW,false)
		if i<count-1:_stairs(y)
		else:
			_box(Vector3(.55,y+.52,-5),Vector3(1.05,1.04,.09),INK)
	_box(Vector3(0,count*H-.07,-4),Vector3(half*2,.14,8),IVORY,Shaper.PLASTER)
	_lift()

func now()->float:return day.date*24.0+day.hour

func _desk_words()->String:
	var c:=Card.current(player.life)
	if c.is_empty():return "办理入住 · ¥46 / 24小时"
	if not c.site.is_equal_approx(site):return "请先到原宾馆归还房卡"
	return "归还 %d 房卡 · 办理退房"%c.room

func _show_card(reader:Vector3,returning:bool)->void:
	var model:=preload("res://脚本/餐旅活计.gd")._model("房卡")
	add_child(model)
	var hand:=to_local(player.global_position)+Vector3.UP*1.18
	var motion:=model.create_tween()
	model.position=hand.lerp(reader,.42) if returning else reader
	motion.tween_property(model,"position",reader if returning else hand.lerp(reader,.25),.48)
	motion.tween_interval(.25)
	motion.tween_callback(model.queue_free)

func _desk_use()->void:
	if not _near(desk) or not folk.shops.has(site) or folk.shops[site].clerk.is_empty():return
	var c:=Card.current(player.life)
	if not c.is_empty():
		if Card.checkout(player.life,site):
			_show_card(Vector3(-1.52,1.08,-2.39),true)
			_refresh()
			player.notice.emit("房卡已归还，退房成功。")
		else:player.notice.emit(_desk_words())
		return
	var room:int=Card.ROOMS[posmod(day.date+floori(day.hour),2*(count-1))]
	if Card.issue(player.life,site,room,now(),folk.pay):
		_show_card(Vector3(-1.52,1.08,-2.39),false)
		_refresh()
		player.notice.emit("已领 %d 房卡 · %d 楼，明日 %02d:%02d 前请到前台还卡。"%[room,room/100,int(day.hour),int(day.hour*60)%60])

func _near(body:Node3D)->bool:
	return is_visible_in_tree() and not player.riding and body.global_position.distance_to(player.global_position+Vector3.UP)<2.55

func _use(room:int,key:String)->void:
	var r:Dictionary=rooms[room]
	if not _near(r[key]):return
	var pos:=to_local(player.global_position)
	if absf(pos.y-H*(room/100-1))>.65:return
	var inside:bool=pos.z> -3.74 and pos.x*r.side>0
	var c:=Card.current(player.life)
	var ok:=Card.matches(c,site,room,now())
	if key in ["door","bath"] and inside and not ok:
		_slide(r,key,true)
		return
	if not ok:
		player.notice.emit("请先在一楼前台领卡。" if c.is_empty() else "房卡过期，请到前台还卡。" if now()>=c.until else "房卡与客房不符。")
		return
	if key!="door" and not inside:return
	match key:
		"door","bath":
			if c[key] and absf(pos.z+3.74)<.42 and key=="door":return
			if c[key] and absf(absf(pos.x)-1.05)<.38 and key=="bath":return
			if key=="door" and not inside and not c.door:
				_show_card(Vector3(1.17*r.side,H*(room/100-1)+1.23,-3.87),true)
			c[key]=not c[key]
			_slide(r,key,c[key])
		"lamp","curtain":
			c[key]=not c[key]
			_refresh()
		"bed":
			var hours:=minf(8,c.until-now())
			var ui=folk.city.travel.get_parent().get_node_or_null("界面") if folk.city.travel.get_parent() else null
			if ui:ui.daily.sleeping=true
			day.advance_time(hours)
			if ui:ui.daily.sleeping=false
			else:player.life.advance(hours,false,true)
			player.notice.emit("在 %d 房休息了 %.1f 小时。"%[room,hours])
		"toilet":
			if absf(pos.x)<1.05 or pos.z> -2.26:return
			day.advance_time(.08)
			folk.feel(4,12)
			player.notice.emit("如厕后冲水、洗手。")

func _slide(r:Dictionary,key:String,opened:bool)->void:
	var panel:Node3D=r[key+"Panel"]
	var dest:Vector3=r[key+"Home"]
	if opened:dest+=Vector3(r.side*.96,0,0) if key=="door" else Vector3(0,0,.96)
	if panel.has_meta("motion"):panel.get_meta("motion").kill()
	var tween:=panel.create_tween()
	panel.set_meta("motion",tween)
	tween.tween_property(panel,"position",dest,.32)

func _refresh()->void:
	var c:=Card.current(player.life)
	var local:bool=not c.is_empty() and c.site.is_equal_approx(site)
	placard.text="前台  ·  入住 / 退房" if not local else "%d  ·  还卡退房"%c.room
	for number in rooms:
		var r:Dictionary=rooms[number]
		var mine:bool=local and c.room==number
		r.light.visible=mine and c.lamp
		r.drape.visible=mine and c.curtain
		for key in ["door","bath"]:
			_slide(r,key,mine and c[key])

func _panel(r:Dictionary,key:String,at:Vector3,size:Vector3)->void:
	var s:=Shaper.quick()
	var a:=size*.5
	s.solid_box(-a.x,-a.y,-a.z,a.x,a.y,a.z,Shaper.VENEER,WOOD if key=="door" else INK)
	if key=="door":
		s.box(-.36,-.8,-.049,.36,.8,-.04,Shaper.WOOD,INK)
		s.box(-.25,-.03,-.067,.25,.01,-.05,Shaper.METAL,BRASS)
	else:s.box(-.055,-.03,-.22,.055,.02,.22,Shaper.METAL,BRASS)
	var panel:=s.build("房门" if key=="door" else "浴室门")
	add_child(panel);panel.position=at
	r[key+"Panel"]=panel
	r[key+"Home"]=at

func _room(i:int,k:int)->void:
	var num:=(i+1)*100+(1 if k<0 else 2)
	var y:=i*H
	var r:Dictionary={side=k}
	rooms[num]=r
	# 单间临街，卫生间靠走廊，入户和卫生间用移门留足过道。
	var x:=k*half*.5
	_box(Vector3(x,y+.41,-.07),Vector3(half,.82,.14),INK,Shaper.PAINT)
	_box(Vector3(x,y+2.57,-.07),Vector3(half,.76,.14),IVORY,Shaper.PLASTER)
	for u in [.12,half-.14]:
		_box(Vector3(k*u,y+1.5,-.07),Vector3(.24,1.4,.14),INK)
	_box(Vector3(x,y+1.51,-.07),Vector3(.045,1.42,.08),BRASS,Shaper.METAL)
	art.col(minf(0,2*x),y+.8,-.065,maxf(0,2*x),y+2.24,.01)
	_box(Vector3(x,y+.81,-.14),Vector3(half,.06,.27),WOOD)
	var drape:=Shaper.quick()
	for j in 22:
		var u:float=half*(j+.5)/22
		drape.box(u-.055,.62,-.05,u+.055,2.39,-.01+(j%2)*.04,Shaper.CLOTH,INK.lightened(.08*(j%2)))
	r.drape=drape.build("遮光帘");add_child(r.drape)
	r.drape.position=Vector3(minf(0,x*2),y,-.29)
	_box(Vector3(k*(half+1.02)*.5,y+1.4,-3.67),Vector3(half-1.02,2.8,.09),IVORY,Shaper.WALL_TILE)
	_box(Vector3(k*.53,y+2.52,-3.71),Vector3(1.05,.72,.14),INK)
	_label(str(num),Vector3(k*.55,y+2.4,-3.8),.18,true)
	_box(Vector3(k*1.17,y+1.23,-3.75),Vector3(.18,.24,.08),INK)
	_box(Vector3(k*1.17,y+1.26,-3.8),Vector3(.12,.02,.02),BRASS,Shaper.GLOW,false)
	_panel(r,"door",Vector3(k*.535,y+1.08,-3.78),Vector3(.96,2.16,.07))
	_panel(r,"bath",Vector3(k*1.04,y+1.08,-3.12),Vector3(.065,2.16,.98))
	_box(Vector3(k*1.09,y+1.4,-2.43),Vector3(.08,2.8,.43),IVORY,Shaper.WALL_TILE)
	_box(Vector3(k*1.09,y+2.46,-3.11),Vector3(.08,.6,1.03),IVORY)
	_box(Vector3(k*(half+1.05)*.5,y+1.4,-2.22),Vector3(half-1.05,2.8,.08),IVORY,Shaper.WALL_TILE)
	_box(Vector3(k*1.58,y+.4,-2.42),Vector3(.42,.8,.24),Color.WHITE,Shaper.CERAMIC)
	art.ell(Vector3(k*1.58,y+.34,-2.59),Vector3(.215,.17,.31),18,8,Shaper.CERAMIC,Color.WHITE)
	art.ell(Vector3(k*1.58,y+.495,-2.59),Vector3(.15,.025,.22),18,6,Shaper.GLOSS,Color("96b4b4"))
	_box(Vector3(k*1.58,y+.2,-2.55),Vector3(.32,.4,.4),IVORY,Shaper.CERAMIC)
	_box(Vector3(k*1.67,y+.85,-3.53),Vector3(.57,.13,.19),IVORY,Shaper.CERAMIC)
	_box(Vector3(k*1.67,y+1.39,-3.6),Vector3(.52,.66,.025),BRASS,Shaper.CHROME,false)
	_box(Vector3(k*1.55,y+.19,-1.17),Vector3(.88,.38,1.93),WOOD)
	_box(Vector3(k*1.55,y+.45,-1.17),Vector3(.89,.16,1.93),IVORY,Shaper.QUILT)
	_box(Vector3(k*1.55,y+.55,-1.49),Vector3(.91,.09,1.27),Color("91b6b2"),Shaper.CLOTH)
	_box(Vector3(k*1.55,y+.602,-1.85),Vector3(.92,.025,.31),INK,Shaper.RUG,false)
	art.ell(Vector3(k*1.55,y+.6,-.56),Vector3(.365,.103,.225),20,8,Shaper.QUILT,Color.WHITE)
	_box(Vector3(k*.073,y+1.17,-2.46),Vector3(.06,.13,.11),BRASS,Shaper.METAL,false)
	_box(Vector3(x,y+2.76,-1.56),Vector3(.54,.08,.54),IVORY,Shaper.CERAMIC,false)
	r.light=_lamp(self,Vector3(x,y+2.53,-1.65),2.95)
	for spec in [
		["door","%d · 刷卡 / 开关门"%num,Vector3(k*.62,1.08,-3.78),Vector3(1.15,2.12,.22)],
		["bath","开关卫生间门",Vector3(k*1.04,1.06,-3.12),Vector3(.16,2.1,.95)],
		["toilet","如厕、冲水洗手",Vector3(k*1.58,.45,-2.65),Vector3(.55,1,.6)],
		["lamp","开关客房灯",Vector3(k*.14,1.17,-2.46),Vector3(.24,.32,.32)],
		["curtain","拉开 / 合上窗帘",Vector3(x,1.5,-.27),Vector3(half-.18,1.7,.2)],
		["bed","睡觉 · 最多八小时",Vector3(k*1.55,.37,-1.17),Vector3(1,.76,1.93)]]:
		r[spec[0]]=Spot.make(self,spec[2]+Vector3.UP*(y-spec[3].y*.5),spec[3],spec[1],_use.bind(num,spec[0]))

func _lobby(b:Dictionary)->void:
	for k in [-1,1]:
		var edge:float=b.door+k*b.w*.71/4.2
		var width:float=half-k*edge
		_box(Vector3((edge+k*half)*.5,.37,-.06),Vector3(width,.74,.12),INK)
		art.col(minf(edge,k*half),0,-.09,maxf(edge,k*half),2.9,.01)
		_box(Vector3(edge,1.4,-.07),Vector3(.055,2.8,.1),BRASS,Shaper.METAL)
	_box(Vector3(0,2.58,-.05),Vector3(half*2,.62,.14),INK)
	# 前台、房卡格、台灯和皮箱。
	_box(Vector3(-1.29,.46,-2.59),Vector3(1.38,.92,.5),WOOD)
	_box(Vector3(-1.29,.955,-2.59),Vector3(1.46,.07,.59),IVORY,Shaper.QUARTZ)
	for i in 20:_box(Vector3(-1.95+.069*i,.44,-2.33),Vector3(.032,.8,.025),INK,Shaper.WOOD,false)
	_box(Vector3(-1.34,.84,-3.81),Vector3(1.38,1.68,.2),WOOD)
	for i in 4:
		for j in 3:
			_box(Vector3(-1.82+.32*i,.82+.31*j,-3.69),Vector3(.27,.26,.05),INK)
			_box(Vector3(-1.82+.32*i,.81+.31*j,-3.65),Vector3(.125,.08,.02),BRASS)
	_box(Vector3(-1.25,2.14,-3.83),Vector3(1.62,.64,.12),INK)
	_label("便捷宾馆",Vector3(-1.25,2.15,-3.75),.24)
	_box(Vector3(-1.52,1.01,-2.39),Vector3(.43,.04,.22),INK)
	_box(Vector3(-1.52,1.04,-2.39),Vector3(.19,.025,.13),BRASS)
	placard=_label("前台",Vector3(-1.37,.76,-2.30),.111)
	desk=Spot.make(self,Vector3(-1.52,.77,-2.29),Vector3(.73,.53,.38),"",_desk_use)
	desk.words=_desk_words
	_box(Vector3(0,.008,-2.83),Vector3(1.06,.014,4.05),INK,Shaper.RUG,false)
	for k in [-1,1]:_box(Vector3(.46*k,.017,-2.83),Vector3(.022,.005,3.94),BRASS,Shaper.WOOL,false)
	_box(Vector3(1.54,.22,-2.89),Vector3(.93,.44,1.99),WOOD)
	_box(Vector3(1.54,.5,-2.89),Vector3(.96,.14,1.99),IVORY,Shaper.QUILT)
	_box(Vector3(1.54,.61,-2.59),Vector3(.97,.09,1.39),INK,Shaper.CLOTH)
	art.ell(Vector3(1.54,.635,-3.59),Vector3(.38,.11,.2),16,8,Shaper.QUILT,Color.WHITE)
	_box(Vector3(1.55,.76,-3.91),Vector3(1,1.52,.08),WOOD)
	_box(Vector3(1.98,1.75,-2.84),Vector3(.09,.87,1.3),WOOD)
	_box(Vector3(1.92,1.75,-2.84),Vector3(.05,.77,1.2),IVORY,Shaper.PLANK,false)
	for z in [-1.24,-3.23]:
		art.tube(Vector3(0,2.52,z),Vector3(0,2.81,z),.018,.018,10,Shaper.METAL,BRASS)
		art.tube(Vector3(0,2.48,z),Vector3(0,2.65,z),.24,.09,20,Shaper.METAL,INK,true)
		art.ell(Vector3(0,2.48,z),Vector3(.105,.07,.105),16,8,Shaper.GLOW,IVORY)
		_lamp(self,Vector3(0,2.32,z),3.2)
	_label("客房  ↑  2–%dF"%count,Vector3(.99,2.33,-4.87),.14)

func setup(b:Dictionary,staff)->void:
	name="便捷宾馆"
	b.root.add_child(self)
	position.y=.11
	site=b.key;half=b.w*.5;count=b.hotel_floors
	folk=staff;player=folk.city.travel.player;day=folk.city.travel.day_night
	_core()
	_lobby(b)
	for i in range(1,count):
		_box(Vector3(0,H*i+1.4,-1.87),Vector3(.09,2.8,3.76),IVORY,Shaper.PLASTER)
		for k in [-1,1]:_room(i,k)
	add_child(art.build("客房与大堂"))
	art=null
	player.life.restored.connect(_restore)
	_restore()

func _restore()->void:
	_refresh()
	# 玩家在轿厢中途存档时，按脚下高度恢复轿厢并驶向最近一层。
	var p:=lift.to_local(player.global_position)
	if absf(p.x)<.86 and absf(p.z)<.86 and p.y>=-.1 and p.y<H*(count-1)+.2:
		var stop:=clampi(roundi(p.y/H),0,count-1)
		if absf(p.y-stop*H)<.08:lift.restore(Vector3(stop*H,stop,-1))
		else:lift.restore(Vector3(p.y,stop+1 if p.y>stop*H else stop-1,stop))
