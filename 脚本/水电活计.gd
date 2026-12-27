extends RefCounted
## 热电厂、供电所、自来水厂的九样活。机器和场面在各自的单位脚本里，这里管每件活怎么算完。
## 干得糙的地方记在 loss 里，这件的工钱最多扣掉六成，见 厂子活计.gd 的 Task。
const Base := preload("res://脚本/厂子活计.gd")
const Spot := preload("res://脚本/人生互动.gd")
const F := 0.06

class Task extends Base.Task:
	var _rng := RandomNumberGenerator.new()
	func where() -> Vector3: return unit.to_global(unit.centre)
	func dice(salt: String) -> void: _rng.seed = hash([unit.name,post.world.day_night.date,int(post.row().count),salt])
	func clear() -> void:
		if not unit.ready_: return
		if props.has(unit.tool.thing): unit.tool.free_hands()
		for n in props: if is_instance_valid(n): n.queue_free()
		props.clear()
		unit._held = null
		tidy()
	func put_down() -> void:
		var b = unit.tool.free_hands()
		if not is_instance_valid(b): return
		var at: Vector3 = unit.to_local(unit.player.global_position+unit.tool.ahead()*0.7)
		at.y = unit.level(at)
		b.transform = Transform3D(Basis(Vector3.UP,unit.player.facing()-unit.global_rotation.y),at)
		b.collision_layer = 2

# ═════════ 热电厂 ═════════
## 巡检：五块表挨个看，针在绿格的抄数，出了绿格的挂红牌，再回去跟值长说
class Patrol extends Task:
	var seen := [0,0,0,0,0]        # 0 没看，1 抄了，2 挂了牌
	var bad := {}
	func set_up() -> void:
		title = "巡检抄表"
		minutes = 1.1
		dice("巡")
		bad[_rng.randi_range(1,4)] = true
		if int(post.row().count)%2: bad[_rng.randi_range(0,4)] = true
		for i in 5:
			var d = unit.dials[i]
			d.value = _rng.randf_range(0.43,0.59) if not bad.has(i) else ([0.16,0.88][_rng.randi_range(0,1)] if i in [1,3] else 0.14)
		brief = "拿上本子，厂房里五块表走一圈。针在绿格就抄数，出了绿格把红牌挂上"
	func tidy() -> void:
		for i in 5:
			unit.dials[i].value = 0.5
			unit.tags[i].hide()
	func left() -> int: return seen.count(0)
	func dial_words(i: int) -> String: return "抄下%s"%unit.POINTS[i][0] if seen[i]==0 else ["","抄过了","挂着红牌，等检修"][seen[i]]
	func tag_words(i: int) -> String: return "挂红牌，叫检修" if seen[i]==0 else "看过了"
	func note(i: int) -> void:
		if seen[i]: return
		if bad.has(i):
			loss += 0.15
			post.boss_says("你念的这个数不对劲吧？%s，再看看针在哪儿"%unit.POINTS[i][3])
			return
		seen[i] = 1
		Foley.play(unit.player,Foley.PENCIL,-10)
		_next()
	func tag(i: int) -> void:
		if seen[i]: return
		if not bad.has(i):
			loss += 0.1
			post.say("针好好的在绿格里，用不着挂",2.5)
			return
		seen[i] = 2
		unit.tags[i].show()
		post.boss_says("收到，%s。检修的这就过去"%unit.POINTS[i][3])
		_next()
	func _next() -> void:
		if left()==0: finish()
		elif loss<0.01: post.say("还差 %d 块表"%left(),1.6)
	func step() -> String:
		var names := []
		for i in 5: if seen[i]==0: names.append(unit.POINTS[i][0])
		return "还没看的：%s。针在绿格按 E 抄，出了绿格对准底下的钩子挂红牌"%"、".join(names)

## 盯汽压：负荷上上下下，按住加煤、减煤，把针留在绿格里
class Steam extends Task:
	const NEED := 26.0
	var good_ := 0.0
	var fire := 0.5                # 炉子里烧多旺
	var demand := 0.5
	var _t := 0.0
	var _push := 0.0
	var _wave := 4.0
	var _blown := 0.0
	func set_up() -> void:
		title = "盯汽压"
		minutes = 1.0
		dice("压")
		unit.press.value = 0.5
		twist = ["做饭","电炉","列车"][int(post.row().count)%3]
		brief = "坐到控制台跟前，看着主汽压力。针往下掉就按住加煤，往上窜就减煤，别出绿格"
	func step() -> String: return "集控室控制台，左手绿把加煤，右手红把减煤，针留在绿格里（%d%%）"%roundi(good_/NEED*100)
	func tidy() -> void: unit.steam.emitting = false
	func tick(dt: float) -> void:
		_t += dt
		_wave -= dt
		if _wave<=0:
			_wave = _rng.randf_range(5,8)
			_push = _rng.randf_range(0.16,0.3)*(1.0 if demand<0.5 else -1.0)
			if _push>0: post.say({"做饭":"全城都在做饭，负荷上来了，针要掉","电炉":"枕钢那台电炉合闸了，负荷猛地往上顶","列车":"电力机车进站，负荷跳了一下"}[twist],2.6)
			else: post.say("负荷下来了，汽用不完，针要往上窜",2.4)
		demand = lerpf(demand,0.5+_push,1-exp(-dt*0.6))
		if unit.holding(unit.feed): fire = minf(1,fire+dt*0.22)
		elif unit.holding(unit.cut): fire = maxf(0,fire-dt*0.22)
		unit.load_ = demand
		var d = unit.press
		d.value = clampf(d.value+(fire-demand)*dt*0.32,0.02,1)
		if d.value>0.9:                # 安全门顶开了
			_blown += dt
			unit.steam.emitting = true
			if _blown>0.4 and _blown-dt<=0.4:
				loss += 0.2
				post.boss_says("安全门都顶开了！减煤，快减煤！")
				d.value = 0.86
		else:
			_blown = 0
			unit.steam.emitting = false
		var near: bool = unit.to_local(unit.player.global_position).distance_to(unit.DESK)<5
		if d.good() and near: good_ += dt
		if good_>=NEED: finish()
		elif _t>120:
			loss += 0.3
			finish()

## 通落煤管：哪根不掉煤、亮红灯，就按住 E 敲哪根
class Tube extends Task:
	const ROUNDS := 3
	var done_ := 0
	var _t := 1.5
	var _hit := 0.0
	var _beat := 0.0
	func set_up() -> void:
		title = "通落煤管"
		minutes = 0.9
		dice("煤")
		brief = "煤湿，老堵。北墙三根落煤管，哪根亮红灯不掉煤，你就拿锤子敲哪根，敲到哗啦一声下来为止"
	func tidy() -> void: unit.blocked = -1
	func tube_words(i: int) -> String:
		if unit.blocked<0: return "煤正往下走，听着哗哗响"
		return "按住，敲开它（%d%%）"%roundi(_hit/2.4*100) if i==unit.blocked else "这根是通的"
	func step() -> String: return "北墙哪根管子亮红灯就敲哪根，还差 %d 回"%(ROUNDS-done_)
	func tick(dt: float) -> void:
		if unit.blocked<0:
			_t -= dt
			if _t<=0:
				var last := done_
				unit.blocked = (_rng.randi_range(0,2)+last)%3
				_hit = 0
				_beat = 0
				_t = 14.0
				post.say("%d 号给煤灯红了，不掉煤了"%(unit.blocked+1),3)
			return
		_t -= dt
		if _t<=0 and _t+dt>0:
			loss += 0.15
			post.boss_says("炉膛那边火都暗了，%d 号管快点！"%(unit.blocked+1))
		if unit.holding(unit.tubes[unit.blocked]):
			_hit += dt
			_beat -= dt
			if _beat<=0:
				_beat = 0.42
				unit.player._acting = 0.4
				Foley.play(unit.tubes[unit.blocked],Foley.HIT,-5,0.7+0.1*_rng.randf())
			if _hit>=2.4:
				unit.blocked = -1
				unit._held = null
				done_ += 1
				_t = _rng.randf_range(2,4)
				post.say("哗啦一声，煤下来了　%d / %d"%[done_,ROUNDS],2.5)
				if done_>=ROUNDS: finish()

# ═════════ 供电所 ═════════
## 查跳闸：四路都拉下来，合总闸，再一路一路往上合。哪路一合就跳，就是哪路坏了，挂牌留着，别的送上
class Trip extends Task:
	var box                        # 供电所.gd 的 Cabinet
	var bangs := 0
	var known := false
	func set_up() -> void:
		title = "查跳闸"
		minutes = 1.1
		dice("跳")
		box = unit.cabinets[int(post.row().count)%unit.cabinets.size()]
		box.bad = _rng.randi_range(0,3)
		box.tag = -1
		box.main = false
		box.on = [true,true,true,true]
		unit.show_cabinet(box)
		unit.dark(box.at,150.0)
		brief = "%s那只配电箱跳了，半条街没电。四路全拉下来，先合总闸，再一路一路合，哪路一合就跳就是它"%side()
	func side() -> String: return "大门东边" if box.at.x>0 else "大门西边"
	func where() -> Vector3: return unit.to_global(box.at)
	func tidy() -> void:
		box.bad = -1
		box.tag = -1
		box.main = true
		box.on = [true,true,true,true]
		unit.show_cabinet(box)
		unit._open(box,false)
		unit.lit()
	func flipped(_k: int, bang: bool) -> void:
		if bang:
			bangs += 1
			known = _k>0
			if bangs==1: post.say("啪！总闸又跳了"+("，毛病就在「%s」这路。拉下来，挂上检修牌"%unit.FEEDS[box.bad] if known else "。四路先全拉下来再合总闸"),4)
			else:
				loss += 0.15
				post.boss_says("又放炮了？合总闸之前，先把坏的那路拉下来")
			return
		_check()
	func hang(k: int) -> void:
		if box.on[k]:
			post.say("先把这路拉下来再挂牌",2.5)
			return
		if k!=box.bad:
			loss += 0.08
			post.say("这路没坏，挂错了",2.5)
			return
		if not known:
			post.say("还没试出来呢，先合上看它跳不跳",2.5)
			return
		box.tag = k
		unit.show_cabinet(box)
		_check()
	func _check() -> void:
		if box.tag!=box.bad or not box.main: return
		for k in 4: if k!=box.bad and not box.on[k]: return
		unit.lit()
		post.say("灯一片一片亮起来了，对面楼上有人喊：来电喽！" if unit.night else "电来了，街对面的卷帘哗啦一声拉起来",4.5)
		finish()
	func step() -> String:
		if not box.open: return "%s的绿铁箱子，打开看看"%side()
		if not known: return "四路全拉下来，合总闸，再一路一路往上合"
		if box.tag<0: return "「%s」坏了，拉下来，对准底下挂检修牌"%unit.FEEDS[box.bad]
		return "坏的那路别动，总闸和别的三路都合上"

## 换保险：拉刀闸，拿新保险管，爬上杆，拔旧的装新的，下来合闸
class Fuse extends Task:
	var pole                       # 供电所.gd 的 Pole
	var have := false
	var stage := "拉"              # 拉、爬、拔、装、合
	var _pack: StaticBody3D
	func set_up() -> void:
		title = "换保险"
		minutes = 1.3
		pole = unit.poles[int(post.row().count)%unit.poles.size()]
		twist = "鸟窝" if int(post.row().count)%3==1 else ""
		pole.nest.visible = twist!=""
		pole.off = false
		unit.show_pole(pole)
		_burn(true)
		unit.dark(pole.at,95.0)
		var s := Shaper.quick()
		s.box(-0.3,0,-0.2,0.3,0.3,0.2,Shaper.PAINT,Color("e07b2a"))
		s.tube(Vector3(-0.2,0.34,0),Vector3(0.2,0.34,0),0.035,0.035,10,Shaper.GLOSS,Color("c98a4a"),true)
		_pack = Spot.make(unit._inner,pole.at+Vector3(-1.1,0.02,0.1),Vector3(0.7,0.5,0.5),"",func() -> void:
			if have: return
			have = true
			Foley.play(_pack,Foley.CLICK,-6)
			post.say("新保险管揣兜里了，腰带扣好",2.5))
		_pack.words = func() -> String: return "工具包" if have else "拿一根新保险管"
		_pack.add_child(s.build("工具包"))
		props.append(_pack)
		brief = "%s那根变压器杆子，保险烧了。先拉底下的刀闸，带上新保险管，爬上去换"%("大门东边" if pole.at.x>0 else "大门西边")
	func where() -> Vector3: return unit.to_global(pole.at)
	func _burn(v: bool) -> void:
		pole.burnt = v
		pole.tube.rotation.z = 0.55 if v else 0.0
		pole.tube.visible = true
		pole.tube.material_overlay = null
		if v: unit.film(pole.tube,Color("17120f"),0.8)
	func tidy() -> void:
		unit.climb.let_go()
		_burn(false)
		pole.off = false
		pole.nest.hide()
		unit.show_pole(pole)
		unit.lit()
	func switch() -> void:
		if not pole.off:
			pole.off = true
			unit.show_pole(pole)
			Foley.play(pole.root,Foley.CLICK,-3,0.7)
			if stage=="拉": stage = "爬"
			post.say("刀闸拉开了，线上没电了"+("" if have else "。新保险管在工具包里，带上"),3)
			return
		if stage!="合":
			loss += 0.1
			unit.flash(pole.at+Vector3(0.4,1.3,0.3))
			post.boss_says("上头保险还没装好，你合什么闸！")
			return
		pole.off = false
		unit.show_pole(pole)
		unit.lit()
		post.say("变压器嗡的一声，灯亮了" if unit.night else "变压器嗡的一声，来电了",4)
		finish()
	func at_top(h: float) -> Array:
		if h<unit.RISE-0.7: return []
		if pole.nest.visible: return ["把鸟窝挪到横担上，别压着保险",func() -> void:
			pole.nest.hide()
			post.say("三只蛋一个没碎。喜鹊在线上冲你叫唤",3)]
		if stage=="爬": return ["拔下烧断的保险管",func() -> void:
			stage = "拔"
			pole.tube.hide()
			Foley.play(pole.root,Foley.WRENCH,-6)
			post.say("里头都烧黑了",2)]
		if stage=="拔":
			if not have: return ["新的没带上来，按 E 松手下去拿",func() -> void: unit.climb.let_go()]
			return ["装上新保险管，推到底",func() -> void:
				stage = "合"
				_burn(false)
				Foley.play(pole.root,Foley.CLICK,-3)
				post.say("咔哒，卡住了。下去合刀闸",2.5)]
		return []
	func step() -> String:
		match stage:
			"拉": return "先拉杆子底下那个绿箱子上的刀闸"
			"爬": return "踩着脚钉爬上去，拔下烧断的保险管" if have else "工具包里拿一根新保险管，再爬杆"
			"拔": return "把新保险管装上去"
		return "下来，把底下的刀闸合上"

## 擦瓷瓶：挂上接地线再动手，六只挨个擦亮，完了把线取下来
class Wipe extends Task:
	const MANY := 6
	func set_up() -> void:
		title = "擦瓷瓶"
		minutes = 0.95
		twist = "起雾" if int(post.row().count)%2 else "刮风"
		for q in unit.balls: _show(q,0.0)
		brief = "变电站东边停了一排，瓷瓶上全是泥灰，%s就要放电。先挂接地线，再一只只擦"%{"起雾":"一起雾","刮风":"一潮"}[twist]
	func _show(q: Array, v: float) -> void:
		q[2] = v
		q[1].albedo_color.a = 0.85*(1-v)+0.03
	func tidy() -> void:
		for q in unit.balls: _show(q,1.0)
		unit.earthed = false
		unit.earth.hide()
	func left() -> int: return unit.balls.filter(func(q): return q[2]<1).size()
	func ball_words(i: int) -> String:
		var q: Array = unit.balls[i]
		return "擦亮了" if q[2]>=1 else "按住，擦瓷瓶（%d%%）"%roundi(q[2]*100)
	func ground() -> void:
		if not unit.earthed:
			unit.earthed = true
			unit.earth.show()
			post.say("接地线挂好了，这会儿能动手了",2.5)
		elif left()==0:
			unit.earthed = false
			unit.earth.hide()
			finish()
		else: post.say("还有 %d 只没擦，线先挂着"%left(),2.5)
	func step() -> String:
		if not unit.earthed: return "变电站西头的黄桩子，先把接地线挂上" if left() else "行了"
		return "还有 %d 只瓷瓶没擦"%left() if left() else "都亮了，把接地线取下来"
	func tick(dt: float) -> void:
		for q in unit.balls:
			if q[2]>=1 or not unit.holding(q[0]): continue
			if not unit.earthed:
				unit._held = null
				loss += 0.08
				post.boss_says("手放下！接地线挂了没有？")
				return
			unit.player._acting = 0.4
			_show(q,minf(1,q[2]+dt/1.1))
			if q[2]>=1:
				unit._held = null
				Foley.play(q[0],Foley.CLOTH,-8)
				if left()==0: post.say("一溜雪白。把接地线取下来",3)

# ═════════ 自来水厂 ═════════
## 抢修：关阀、挖开、卸旧管、换新管、拧两头、试压、回填
class Burst extends Task:
	const LONG := 1.2              # 坏的那截半长
	var at := Vector3.ZERO
	var stage := "关"              # 关、挖、卸、换、拧、填
	var valve: Node3D
	var dirt := []                 # [互动, 土, 挖了几成]
	var ends := []                 # [互动, 箍, 拧了几成]
	var old_: StaticBody3D
	var fresh: StaticBody3D
	var bed: StaticBody3D
	var jet: CPUParticles3D
	var seep: Array[CPUParticles3D] = []
	var noise := AudioStreamPlayer3D.new()
	var hold := 0.0
	var _t := 0.0
	var _told := false
	func where() -> Vector3: return unit.to_global(at)
	func set_up() -> void:
		title = "抢修水管"
		minutes = 1.8
		at = unit.LEAKS[int(post.row().count)%unit.LEAKS.size()]
		twist = ["锈死","提桶","早高峰"][int(post.row().count)%3]
		var in_: Node3D = unit._inner
		jet = _spray(60,3.6)
		jet.position = at+Vector3(0.1,0.1,0)
		noise.stream = load("res://脚本/东院生气.gd")._pack(_hiss(),16000,true)
		noise.unit_size = 4
		noise.volume_db = -10
		noise.position = at
		in_.add_child(noise)
		noise.play()
		props.append(noise)
		valve = unit.Valve.make(unit,"街上的阀门",at+Vector3(unit.REACH,0.75,0),in_,0.2,Color("2f6fa8"))
		valve.put(1.0)
		valve.way = -1.0
		valve.rate = 0.2 if twist=="锈死" else 0.42
		var s := Shaper.quick()
		s.tube(Vector3(0,-0.75,-0.1),Vector3(0,0,-0.1),0.03,0.03,8,Shaper.METAL,Color("5d6165"),true)
		s.tube(Vector3(0.7,-0.74,0.1),Vector3(0.7,-0.7,0.1),0.42,0.42,20,Shaper.METAL,Color("5d6165"),true)
		s.tube(Vector3(0,-0.745,0),Vector3(0,-0.735,0),0.4,0.4,20,Shaper.PLAIN,Color("101214"),true)
		valve.add_child(s.build("阀杆"))
		props.append(valve)
		# 围起来：路锥、水洼
		s = Shaper.quick()
		for q in [[-2.6,-1.2],[-2.6,1.3],[2.4,-1.2],[2.4,1.3],[0,1.6]]:
			s.lathe(Vector3(q[0],0,q[1]),[[0.2,0],[0.2,0.03],[0.13,0.04],[0.03,0.6],[0,0.6]],14,Shaper.PLAIN,Color("e8641c"))
			s.lathe(Vector3(q[0],0,q[1]),[[0.098,0.25],[0.072,0.38]],14,Shaper.PLAIN,Color("f1f1ec"))
		s.lathe(Vector3(0.1,0.004,0.1),[[1.7,0],[0,0.002]],26,Shaper.GLOSS,Color("6d7f86"))
		# 沟：深色的底、四边翻起来的土
		s.box(-LONG-0.3,0.008,-0.42,LONG+0.3,0.014,0.42,Shaper.SOIL,Color("3a2c20"))
		for z: float in [-0.5,0.5]:
			for k in 9: s.ell(Vector3(-LONG-0.2+k*0.33,0.03,z+0.05*sin(k*2.0)),Vector3(0.24,0.14+0.03*sin(k*3.1),0.16),9,5,Shaper.SOIL,Color("6b4c33"))
		for x: float in [-1,1]: s.tube(Vector3(x*(LONG+0.35),0.16,0),Vector3(x*(LONG-0.1),0.16,0),0.1,0.1,16,Shaper.PAINT,Color("4a5a60"),true)
		props.append(unit._put(s,"沟",at))
		for i in 4:
			var b: StaticBody3D = unit.hold_spot(at+Vector3(-0.9+i*0.6,0.0,0),Vector3(0.6,0.55,0.8),func() -> String: return "水还喷着，先关阀" if stage=="关" else "按住，挖开（%d%%）"%roundi(dirt[i][2]*100) if stage=="挖" else "按住，把土填回去（%d%%）"%roundi((1-dirt[i][2])*100))
			s = Shaper.quick()
			s.ell(Vector3(0,0.05,0),Vector3(0.4,0.32,0.46),12,7,Shaper.SOIL,Color("6b4c33"))
			for k in 5: s.box(-0.25+k*0.11,0.26-0.02*absf(k-2),-0.2+0.09*(k%3),-0.13+k*0.11,0.34-0.02*absf(k-2),-0.06+0.09*(k%3),Shaper.SLAB,Color("b9b3a6"))
			var mi := s.build("土")
			b.add_child(mi)
			dirt.append([b,mi,0.0])
			props.append(b)
		old_ = _pipe(at+Vector3(0,0.06,0),Color("7a4a2c"),true)
		old_.collision_layer = 0
		old_.action = _pull
		old_.words = func() -> String: return "把裂了的旧管拽出来" if loose() else "两头的箍还咬着呢"
		fresh = _pipe(at+Vector3(-1.2,0.02,-1.6),Color("2f6fa8"),false)
		fresh.words = func() -> String: return "抱起新管"
		bed = Spot.make(in_,at+Vector3(0,0.02,0),Vector3(1.6,0.5,0.7),"",_lay)
		bed.words = func() -> String: return "把新管放进沟里" if carrying() else "新管在墙根，抱过来"
		bed.collision_layer = 0
		props.append(bed)
		for x: float in [-1,1]:
			var i := ends.size()
			var b: StaticBody3D = unit.hold_spot(at+Vector3(x*LONG,0.0,0),Vector3(0.36,0.5,0.6),func() -> String: return end_words(i))
			s = Shaper.quick()
			s.tube(Vector3(-0.09,0.16,0),Vector3(0.09,0.16,0),0.15,0.15,16,Shaper.METAL,Color("8f979a"),true)
			for k in 4: s.tube(Vector3(-0.13,0.16+0.12*cos(k*PI/2+0.7),0.12*sin(k*PI/2+0.7)),Vector3(0.13,0.16+0.12*cos(k*PI/2+0.7),0.12*sin(k*PI/2+0.7)),0.018,0.018,6,Shaper.CHROME,Color("c9ced0"),true)
			var mi := s.build("箍")
			b.add_child(mi)
			b.collision_layer = 0
			ends.append([b,mi,1.0])
			props.append(b)
			var p := _spray(18,1.1)
			p.position = at+Vector3(x*LONG,0.2,0)
			p.emitting = false
			seep.append(p)
		brief = "大门%s人行道上水管爆了，水都蹿起来了。先关阀，再挖开换管。新管和铁锹都撂在边上"%("东边" if at.x>0 else "西边")
	func _hiss() -> PackedFloat32Array:
		var out := PackedFloat32Array()
		var low := 0.0
		for i in 12000:
			low = lerpf(low,_rng.randf_range(-1,1),0.4)
			out.append(low)
		return out
	func _spray(n: int, up: float) -> CPUParticles3D:
		var p := CPUParticles3D.new()
		var q := SphereMesh.new()
		q.radius = 0.035
		q.height = 0.09
		q.radial_segments = 6
		q.rings = 3
		q.material = StandardMaterial3D.new()
		q.material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		q.material.albedo_color = Color(0.8,0.9,0.97,0.7)
		q.material.roughness = 0.1
		p.mesh = q
		p.amount = n
		p.lifetime = 0.35+up*0.2
		p.direction = Vector3.UP
		p.spread = 16
		p.gravity = Vector3(0,-9.8,0)
		p.initial_velocity_min = up*1.2
		p.initial_velocity_max = up*1.9
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		unit._inner.add_child(p)
		props.append(p)
		return p
	func _pipe(p: Vector3, tint: Color, split: bool) -> StaticBody3D:
		var s := Shaper.quick()
		s.tube(Vector3(-LONG+0.05,0.1,0),Vector3(LONG-0.05,0.1,0),0.1,0.1,18,Shaper.PAINT,tint,true)
		if split: s.box(-0.16,0.17,-0.03,0.3,0.203,0.025,Shaper.PLAIN,Color("0d0f10"))
		return thing(s.mesh(),p,"",Vector3(1.7,0.4,0.5))
	func loose() -> bool: return ends.all(func(q): return q[2]<=0)
	func end_words(i: int) -> String:
		var v: float = ends[i][2]
		if stage=="卸": return "松开了" if v<=0 else "按住，松这头的螺栓（%d%%）"%roundi((1-v)*100)
		if v>=0.9: return "拧紧了，再拧垫圈要裂"
		return "按住，拧紧这头（%d%%）"%roundi(v/0.9*100)
	func _pull() -> void:
		if stage!="卸": return
		if not loose():
			post.say("两头的箍还咬着，先松螺栓",2.5)
			return
		old_.collision_layer = 0
		old_.position = at+Vector3(0.6,0.02,-1.95)
		stage = "换"
		bed.collision_layer = 2
		post.say("裂了这么长一道。抱新管过来",3)
	func _lay() -> void:
		if stage!="换" or not carrying(): return
		var b = unit.tool.free_hands()
		b.transform = Transform3D(Basis.IDENTITY,at+Vector3(0,0.06,0))
		b.collision_layer = 0
		bed.collision_layer = 0
		stage = "拧"
		valve.way = 1.0
		post.say("严丝合缝。两头拧紧，再开阀试压",3)
	func step() -> String:
		return {"关":"沟东边四五步有个阀门井，按住 E 把阀门关死","挖":"把沟上的土都挖开","卸":"松开两头的箍，把旧管拽出来" if not loose() else "旧管拽出来","换":"墙根那截蓝的是新管，抱过来放进沟里","拧":"两头都拧紧，然后去开阀，看漏不漏","填":"不漏了，把土填回去"}[stage]
	func tick(dt: float) -> void:
		_t += dt
		var turning: bool = valve.run(dt)
		if turning and twist=="锈死" and not _told:
			_told = true
			post.say("锈得嘎吱响，使点劲慢慢来",2.5)
		if twist!="锈死" and not _told and _t>16:
			_told = true
			post.say("楼上探出个脑袋：师傅，啥时候来水啊？　头发刚抹上洗发膏" if twist=="早高峰" else "提着桶的大爷：不急不急，我就问问，中午能做上饭不",4)
		var sound: float = valve.open if stage=="关" else 0.0
		jet.emitting = sound>0.05
		jet.initial_velocity_max = 2.0+5.0*sound
		jet.initial_velocity_min = 1.0+3.4*sound
		match stage:
			"关":
				if valve.open<=0:
					stage = "挖"
					post.say("水落下去了。开挖",2.5)
			"挖","填":
				for q in dirt:
					if not unit.holding(q[0]): continue
					unit.player._acting = 0.4
					q[2] = clampf(q[2]+dt/1.0*(1 if stage=="挖" else -1),0,1)
					q[1].scale = Vector3(1,maxf(0.02,1-q[2]),1)
					q[1].visible = q[2]<1
					Foley.play(q[0],Foley.DIG,-8)
					if q[2]>=1 or q[2]<=0: unit._held = null
				if stage=="挖" and dirt.all(func(q): return q[2]>=1):
					stage = "卸"
					for q in dirt: q[0].collision_layer = 0
					for q in ends: q[0].collision_layer = 2
					old_.collision_layer = 2
					post.say("管子露出来了，裂了道口子。先松两头",3)
				elif stage=="填" and dirt.all(func(q): return q[2]<=0): finish()
			"卸","拧":
				for q in ends:
					if not unit.holding(q[0]): continue
					unit.player._acting = 0.4
					Foley.play(q[0],Foley.WRENCH,-7)
					var was: float = q[2]
					q[2] = clampf(q[2]+dt/1.3*(1 if stage=="拧" else -1),0,1.35)
					q[1].rotation.x = q[2]*4
					if stage=="卸" and q[2]<=0: unit._held = null
					if q[2]>=1.3 and was<1.3:
						loss += 0.2
						q[2] = 0.0
						unit._held = null
						post.say("嘎嘣一声，垫圈裂了。换个新的重拧",3)
				if stage=="拧": _test(dt)
	func _test(dt: float) -> void:
		var tight := true
		for i in 2:
			var bad: bool = ends[i][2]<0.9
			seep[i].emitting = bad and valve.open>0.08
			tight = tight and not bad
		if valve.open>0.3 and not tight and hold>=0:
			hold = -1
			loss += 0.1
			post.say("接头还滋水呢，哪头喷就拧哪头",3)
		if valve.open>=1 and tight:
			hold = maxf(hold,0)+dt
			if hold>1.6:
				stage = "填"
				for q in ends: q[0].collision_layer = 0
				for q in dirt: q[0].collision_layer = 2
				post.say("压力上来了，一滴不漏。填土",3)
		elif hold>0: hold = 0

## 反冲滤池：关进水、开反冲，水从浑翻到清，关反冲、开进水
class Backwash extends Task:
	var which := 0
	var stage := "关进"            # 关进、开冲、看、开进
	var _clear := 0.0
	var _late := 0.0
	func set_up() -> void:
		title = "冲滤池"
		minutes = 0.95
		which = int(post.row().count)%2
		pool().mud = 0.8
		brief = "%d 号滤池的砂子糊住了，水都浑了。先关进水阀，再开反冲阀，翻到水清了就停"%(which+1)
	func pool(): return unit.pools[which]
	func tidy() -> void:
		var p = pool()
		p.valves["进水阀"].put(1.0)
		p.valves["反冲阀"].put(0.0)
		p.mud = 0.2
		p.full = 1.0
	func step() -> String:
		return {"关进":"关死 %d 号池的蓝色进水阀"%(which+1),"开冲":"开足绿色的反冲阀","看":"站边上看着水，黄汤翻到清亮了就关反冲阀","开进":"反冲阀关死，再把进水阀开足"}[stage]
	func tick(dt: float) -> void:
		var p = pool()
		var a: float = p.valves["进水阀"].open
		var b: float = p.valves["反冲阀"].open
		p.full = move_toward(p.full,1.0 if a>0.5 or b>0.3 else 0.2,dt*0.25)
		if b>0.3:
			if a>0.5:
				if _late>=0:
					_late = -1
					loss += 0.15
					post.boss_says("进水还开着呢，两股水顶上了！先关进水")
				return
			p.mud = move_toward(p.mud,0.0,dt*(0.02 if p.mud>0.95 else 0.075)*b)
			if stage!="看":
				stage = "看"
				p.mud = 1.0
				post.say("砂子翻腾起来了，黄汤往外涌",3)
			if p.mud<0.12:
				_late = maxf(_late,0)+dt
				if _late>7 and _late-dt<=7:
					loss += 0.12
					post.boss_says("早清了，还冲？那可都是好水")
			_clear = p.mud
			return
		match stage:
			"关进": if a<=0: stage = "开冲"
			"看":
				if b<=0:
					if _clear>0.2:
						loss += 0.12
						post.say("水还发黄呢，再冲一会儿",3)
						stage = "开冲"
					else: stage = "开进"
			"开进": if a>=1: finish()

## 投药：搅一搅、等矾花沉下去，挑头一杯清的，把加药阀开到那个数
class Dose extends Task:
	var best := 1
	var state := "搅"              # 搅、等、挑、调
	var tries := 0
	var _t := 0.0
	func set_up() -> void:
		title = "投药"
		minutes = 0.95
		dice("药")
		best = _rng.randi_range(0,3)
		unit.pump.put(0.0)
		unit.pump_dial.low = -1.0
		brief = "%s，得重新定投多少矾。烧杯搅一搅，看哪杯最先清，就照那杯投"%["上游下过雨，来水发浑","天冷，矾花不爱结","河里起了藻"][int(post.row().count)%3]
	func tidy() -> void:
		unit.beaker_look(-1,0)
		unit.pump.put(0.0)
	func stir() -> void:
		if state!="搅": return
		state = "等"
		_t = 0
		Foley.play(unit.player,Foley.WATER,-8)
		post.say("四根小桨转起来了，等矾花沉下去",3)
	func beaker_words(i: int) -> String:
		if state=="挑": return "就照这杯，每升 %d 毫克"%unit.DOSES[i]
		return "%d 毫克那杯"%unit.DOSES[i]
	func pick(i: int) -> void:
		if state!="挑": return
		if i<best:
			loss += 0.12
			post.say("这杯还浑着呢，你端起来照照",2.5)
			return
		if i>best:
			loss += 0.08
			post.say("小沈：这杯是清，可前头那杯少投十毫克也清了，药贵着呢",3.5)
			return
		state = "调"
		post.say("就 %d 毫克。后头药泵上按住开阀，针到 %d 松手"%[unit.DOSES[best],unit.DOSES[best]],4)
	func confirm() -> void:
		if state!="调": return
		var got: float = unit.pump.open*50
		if absf(got-unit.DOSES[best])<=2.5:
			post.say("药水顺着白管子走了，矾花一会儿就上来",3)
			finish()
			return
		tries += 1
		loss += 0.08
		post.say("现在是 %d，%s"%[roundi(got),"多了，往回关点" if got>unit.DOSES[best] else "还少，再开点"],3)
		unit.pump.way = -1.0 if got>unit.DOSES[best] else 1.0
	func step() -> String:
		return {"搅":"滤池东头的化验台，打开搅拌器","等":"等矾花沉底","挑":"哪杯最先清（药最少的那杯清的），对准它按 E","调":"加药阀按住开到 %d，再按绿钮（现在 %d）"%[unit.DOSES[best],roundi(unit.pump.open*50)]}[state]
	func tick(dt: float) -> void:
		if state!="等": return
		_t += dt
		unit.beaker_look(best,clampf((_t-2)/6.0,0,1))
		if _t>8.5:
			state = "挑"
			post.say("沉下去了。哪杯先清，就挑哪杯",3)
