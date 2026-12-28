extends RefCounted
## 石料场的四样活。场面都在 石料场.gd，这里管每件活怎么算完。
const Piece := preload("res://脚本/活计.gd")
const Bulk := preload("res://脚本/大宗货.gd")

## 洒水压尘：拿水枪把划出来的那片路面浇湿
class Spray extends Piece:
	const DONE := 0.88
	var unit
	var zone := Rect2i()       # 地面格子里的哪一片
	var trial := false
	var _t := 0.0
	var _told := {}
	func begin() -> void:
		minutes = 0.6 if trial else 1.1
		unit.dry_out(zone)
	func clear() -> void:
		unit.dust_off()
		if unit.gun.kind!="": unit.put_hose()
	func where() -> Vector3: return unit.to_global(unit.cell_at(zone.position+zone.size/2))
	func share() -> float: return unit.wetness(zone)
	func step() -> String:
		if unit.gun.kind=="": return "水枪在院子西边那根黄桩子上，摘下来，把发白的那片路浇透"
		return "还有发白的地方，浇到颜色都深了才压得住灰"
	func tick(dt: float) -> void:
		_t -= dt
		if _t>0: return
		_t = 0.25
		if share()>=DONE:
			finish()
			return
		if share()<0.5 or _told.has("变"): return
		match twist:
			"起风":
				_told["变"] = true
				unit.dry_out(Rect2i(zone.position,Vector2i(zone.size.x,zone.size.y/2)))
				post.say("平地一阵山风，刚浇的半边又吹干了")
			"过车":
				_told["变"] = true
				unit.dry_out(Rect2i(zone.position+Vector2i(zone.size.x/2-1,0),Vector2i(2,zone.size.y)))
				post.say("一辆车碾过去，当中两道辙又翻出干土来")

## 过磅：看牌子上的净重和车门上的限载，按绿灯放行，按红灯退回去卸
class Weigh extends Piece:
	var unit
	var many := 3
	var trial := false
	var right := 0
	var wrong := 0
	var truck                  # 正在秤上的那辆
	var sent := 0
	var waiting := false       # 停稳了，等你按
	var stander := false       # 司机站在秤上
	var plea := false          # 正跟你说情
	var _t := 0.0
	func begin() -> void:
		minutes = 0.45*many
		unit.weighing = self
	func clear() -> void:
		unit.weighing = null
		unit.board("")
		if stander: unit.driver_off()
		if plea and unit.hud.asks.visible: unit.hud.asks.close()
		if truck: truck.stage = "走"
		for h in unit.hauls: if h.stage=="等磅": h.stage = "走"
	func where() -> Vector3: return unit.to_global(unit.BUTTONS)
	func step() -> String:
		if waiting: return "看牌子上的净重，再看车门上的限载。没超按绿灯放行，超了按红灯退回去卸"
		return "车这就上来，在磅房窗口外头的灯桩边上等着"
	func net() -> float: return truck.body.load_t+(0.1 if stander else 0.0)
	func over_limit() -> bool: return truck.body.load_t>truck.body.limit+0.001
	func tick(dt: float) -> void:
		if truck==null:
			_t -= dt
			if _t>0: return
			if right>=many: 
				finish()
				return
			var cap: float = [30.0,20.0,25.0][(sent+int(post.row().count))%3]
			var heavy: bool = posmod(sent+hash([post.row().count,post.today()])/7,2)==0
			var amount := cap+(1.3+0.7*(sent%3) if heavy else -0.6-0.5*(sent%2))
			if twist=="站人" and sent==0: amount = cap-0.04
			if twist=="说情" and sent==0: amount = cap+2.2
			truck = unit.send_loaded(cap,snappedf(amount,0.02))
			sent += 1
			waiting = false
			return
		if not waiting and truck.stage=="磅" and truck.body.there() and truck.body.speed==0:
			waiting = true
			if twist=="站人" and sent==1:
				stander = true
				unit.driver_on(truck)
			unit.board("净重 %.2f 吨"%net())
			unit.ding()
	func judge(pass_it: bool) -> void:
		if not waiting or plea: return
		if stander:
			post.boss_says("司机还站在秤上呢，先叫他下来再看")
			return
		if not pass_it and over_limit() and twist=="说情" and sent==1:
			plea = true
			unit.hud.asks.ask(truck.body.driver,"师傅，就超了两吨多，跑一趟不容易，通融通融？",["不行，压坏了路谁都走不成","那……你走吧"],func(i: int) -> void:
				plea = false
				if waiting: _send(i==1),func() -> bool:
				var near: bool = waiting and unit.to_global(unit.BUTTONS).distance_to(unit.player.global_position)<6
				if not near: plea = false   # 走开就当没谈
				return near)
			return
		_send(pass_it)
	func _send(pass_it: bool) -> void:
		var good := pass_it!=over_limit()
		waiting = false
		unit.board("")
		if good:
			right += 1
			post.say("%s，还差 %d 车"%["绿灯，放行，这车拉去东篱水泥厂" if pass_it else "红灯，这车回去卸点再来",many-right] if right<many else "都过完了",3)
		else:
			wrong += 1
			minutes = maxf(0.45,minutes-0.3)   # 看错一车少算一车的钱
			post.boss_says("超了还往外放？路要压坏的，这车不算" if pass_it else "没超你拦人家干啥，白跑一圈，这车不算")
		truck.stage = "走" if pass_it else "退"
		if pass_it:
			if over_limit(): Bulk.ship(post.player.life,post.world.day_night,truck.body.load_t,true)
			else: unit.authorize_haul(truck,true)
			if good: unit.mine_crew.record_player(1)
		truck = null
		_t = 2.5

## 装车：开装载机，从石堆铲、往车厢里倒
class Load extends Piece:
	var unit
	var truck
	var need := 22.0
	var spilled := 0.0
	var _told := {}
	func begin() -> void:
		minutes = 1.9          # 装载机算熟练工，比站着的多三成
		truck = unit.send_empty()
	func clear() -> void:
		if truck:
			if truck.body.load_t>=need and unit.loader.tip<0.1:
				truck.body.goal = truck.body.offset(Vector3(8,0,24))
				truck.stage = "去磅" # 装够后由同事实际复核，不凭装车工资生成货单。
			else:
				truck.body.goal = truck.body.length()
				truck.stage = "走"
		if unit.player and unit.player.riding==unit.loader: unit.loader.load_t = 0
	func where() -> Vector3: return unit.to_global(unit.BAY)
	func step() -> String:
		var l = unit.loader
		if unit.player.riding!=l: return "装载机停在院子西边，上去开。Q 举斗，C 落斗，按住 R 翻斗"
		if not ready(): return "车还没停稳，先把斗装满"
		if l.boulder: return "斗里是块大石头，装车要砸坏车厢，翻到石堆边上去"
		if l.load_t>1: return "斗举过车厢沿，对正了，按住 R 倒进去"
		return "斗落到底，对着石堆慢慢往里拱"
	func ready() -> bool: return truck.body.there() and truck.body.speed==0
	func tick(_dt: float) -> void:
		if unit.player.riding==unit.loader and not _told.has("上"):
			_told["上"] = true
			post.boss_says("Q 举斗，C 落斗，按住 R 翻斗。斗落到底再往石堆里拱",7)
		if truck.body.load_t>=need and unit.loader.tip<0.1:
			post.say("司机按了两下喇叭，装够了")
			finish()
	func spill(amount: float) -> void:
		spilled += amount
		if spilled>4 and not _told.has("洒"):
			_told["洒"] = true
			minutes -= 0.3
			post.boss_says("都倒地上了！斗再往前探点，对准了车厢再翻")

## 放炮前拉警戒线，把人清出来，看着响了再收
class Cordon extends Piece:
	var unit
	var stage := "拿"          # 拿、拉、清、等、响、收
	var done := 0              # 拉到第几根桩
	var count := 0.0
	var _said := -1
	func begin() -> void:
		minutes = 1.5
		if twist=="闯入": unit.hiker_in()
	func clear() -> void:
		unit.tape_away()
		unit.hiker_off()
		unit.blasting = false
	func where() -> Vector3: return unit.to_global(Vector3(0,0,-8))
	func step() -> String:
		match stage:
			"拿": return "警戒带在西头第一根红桩上，拿上往东拉，四根桩都挂上"
			"拉": return "接着往东，还有 %d 根桩没挂"%(unit.POSTS.size()-done)
			"清": return "线里头还有人，进去叫他出来" if unit.hiker_inside() else "看看线里没人了，到老郑那儿说一声"
			"等","响": return "退到线外头，别往里走"
			_: return "响过了，石头也稳了，从哪根桩都行，把警戒带收了"
	## 按了第 i 根桩
	func post_used(i: int) -> void:
		if stage=="收":
			finish()
			return
		if stage=="拿":
			if i!=0:
				post.say("警戒带挂在西头第一根桩上")
				return
			stage = "拉"
			done = 1
			unit.tape(done,true)
			post.say("带子头拴在桩上了，拿着往东走，挂到下一根桩")
		elif stage=="拉":
			if i!=done:
				post.say("挨着来，先挂西边数第 %d 根"%(done+1))
				return
			done += 1
			unit.tape(done,done<unit.POSTS.size())
			if done==unit.POSTS.size():
				stage = "清"
				post.boss_says(step(),5)
	## 跟老郑说人都清了
	func report() -> void:
		if stage in ["等","响"]:
			post.say("老郑：捂好耳朵")
			return
		if stage=="收":
			post.say("老郑：没哑炮，收带子吧")
			return
		if stage!="清":
			post.say("老郑：警戒线还没拉好，我可不敢合闸")
			return
		if unit.hiker_inside():
			post.say("老郑：你瞧里头，还有个举相机的！先把人请出来")
			return
		stage = "等"
		count = 6.0
		_said = 7
		unit.whistle()
		unit.clear_zone()
		post.say("老郑吹了三声哨：要响了，都别往里走！")
	func tick(dt: float) -> void:
		if stage=="等":
			if unit.inside(unit.player.global_position):
				stage = "清"
				post.say("老郑一把松开闸：你怎么又进去了！出来再说")
				return
			count -= dt
			var n := ceili(count)
			if n<_said and n in [3,2,1]:
				_said = n
				post.say("老郑：%s！"%["一","二","三"][n-1],1.0)
			if count<=0:
				stage = "响"
				count = 6.0
				unit.blast()
		elif stage=="响":
			count -= dt
			if count<=0:
				stage = "收"
				post.boss_says("响得好，塌下来一大片。把警戒带收了，这件就完")
