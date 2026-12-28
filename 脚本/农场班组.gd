extends RefCounted
## 公共农事协作：玩家可以接力搬送实体物资；工友巡护、取料、到实际作业点完成。
## 独立于玩家包地/自家菜园。只在到场时演出动作，账上每天有限的公共物资。
const Art := preload("res://脚本/农场造型.gd")
const LIMIT := 2
const SPEC := {
	"菜地":{"who":"小魏","boss":"老田","label":"水渠检修","load":"备件箱","model":"箱","src":Vector3(-6.5,0,-4.5),"drop":Vector3(-7.3,0,-7.0),"path":[Vector3(-8.0,0.03,-7.7),Vector3(-9.1,0.03,-9.2)],"face":PI/2},
	"大棚":{"who":"小秦","boss":"段姨","label":"棚外巡护","load":"棚膜备件","model":"箱","src":Vector3(-19.0,0,7.3),"drop":Vector3(-16.4,0,7.6),"path":[Vector3(-15.6,0.03,7.0),Vector3(-15.6,0.03,6.2)],"face":0.0},
	"牧场":{"who":"阿兰","boss":"乌兰","label":"牧场添饲","load":"饲草包","model":"草","src":Vector3(-14.6,0,-21.2),"drop":Vector3(-14.6,0,-25.3),"path":[Vector3(-14.6,0.03,-28.5),Vector3(-13.4,0.03,-29.4)],"face":-PI/2},
	"羊圈":{"who":"小贺","boss":"石大爷","label":"羊圈补草","load":"草捆","model":"草","src":Vector3(-9.8,0,4.7),"drop":Vector3(-8.7,0,2.7),"path":[Vector3(-8.4,0.03,1.5),Vector3(-8.0,0.03,-0.6)],"face":-PI/2},
	"苗圃":{"who":"小林","boss":"林师傅","label":"苗床养护","load":"树盘覆盖料","model":"草","src":Vector3(16.7,0,-2.0),"drop":Vector3(15.6,0,-4.5),"path":[Vector3(16.5,0.03,-4.25),Vector3(18.6,0.03,-7.4)],"face":PI/2},
	"鱼塘":{"who":"小于","boss":"于叔","label":"塘口喂养","load":"鱼食桶","model":"食桶","src":Vector3(-3.6,0,-15.8),"drop":Vector3(-1.0,0,-15.8),"path":[Vector3(0,0.03,-14.9),Vector3(0,0.72,-10.5),Vector3(0,0.72,-6.8)],"face":PI}
}
var farm
var sites := {}
var held := ""
var held_day := -1

func _mesh(kind: String) -> Mesh:
	if kind!="箱": return Art.load_mesh(kind)
	return Art.kept("农场班组备件箱",func(s: Shaper) -> void:
		s.box(-0.30,0,-0.19,0.30,0.29,0.19,Shaper.WOOD,Color("b68c56"))
		for x in [-0.22,0.22]: s.box(x-0.035,0.002,-0.201,x+0.035,0.298,0.201,Shaper.METAL,Color("687b77"))
		s.box(-0.18,0.125,0.192,0.18,0.245,0.199,Shaper.PLAIN,Color("ecddbd")))

func setup(owner) -> void:
	farm = owner
	for key in SPEC:
		var area = owner.areas[key]
		var d: Dictionary = SPEC[key]
		var s := {"key":key,"area":area,"data":d,"phase":"待命","mode":"","route":[],"time":2.0,"carrying":false,"chat":0.0,"waiting":false,"mesh":_mesh(d.model),"prop":null,"stock":[],"sources":[]}
		sites[key] = s
		var home: Vector3 = d.drop+Vector3(0,0.03,1.3)
		s.home = home
		s.worker = area.person(d.who,key in ["大棚","牧场"],"农工",29+int(hash(key)%18),home,0.0,_talk_words.bind(key),_talk.bind(key))
		s.worker.shift = Vector2(7,19)
		# 独立交接货架，不占用玩家原来的农具、磅秤或作业交互。
		var board := Shaper.quick()
		for at: Vector3 in [d.src,d.drop]:
			board.box(at.x-0.46,0.015,at.z-0.35,at.x+0.46,0.13,at.z+0.35,Shaper.WOOD,Color("94784d"))
			for x in [-0.34,0.34]: board.box(at.x+x-0.045,0.02,at.z-0.32,at.x+x+0.045,0.15,at.z+0.32,Shaper.WOOD,Color("766342"))
			board.box(at.x-0.035,0.02,at.z-0.36,at.x+0.035,1.34,at.z-0.29,Shaper.WOOD,Color("766342"))
		var drop: Vector3 = d.drop
		board.box(drop.x-0.86,0.79,drop.z-0.34,drop.x+0.86,1.49,drop.z-0.26,Shaper.WOOD,Color("716042"))
		board.box(drop.x-0.82,0.83,drop.z-0.257,drop.x+0.82,1.45,drop.z-0.251,Shaper.PAINT,Color("45674c"))
		area.put(board,"协作物资托盘",45)
		for i in 2:
			var src: MeshInstance3D = Art.show(s.mesh,40)
			src.position = d.src+Vector3((-0.22+0.44*i),0.13,0)
			src.scale = Vector3.ONE*0.75
			area.add_child(src)
			s.sources.append(src)
		for i in 4:
			var stock: MeshInstance3D = Art.show(s.mesh,40)
			stock.position = d.drop+Vector3((-0.22+0.44*(i%2)),0.13+0.34*(i/2),0)
			stock.scale = Vector3.ONE*0.75
			area.add_child(stock)
			s.stock.append(stock)
		area.plaque("备料 · "+d.load,d.src+Vector3(0,1.18,-0.33),0.13,1.45,Color("45674c"),Color("f7e9cb"),0,45)
		s.panel = area.sign_("",d.drop+Vector3(0,1.14,-0.23),0.105,Color("f5e8cb"),0,35)
		s.take_spot = area.spot(d.src+Vector3(0,0.13,0),Vector3(0.94,0.75,0.75),_take_words.bind(key),_take.bind(key))
		s.drop_spot = area.spot(d.drop+Vector3(0,0.13,0),Vector3(1.0,0.85,0.75),_drop_words.bind(key),_deliver.bind(key))
		_refresh(s)

func record(key: String) -> Dictionary:
	var day: int = farm.day.date
	var book: Dictionary = farm.book()
	var all: Dictionary = book.cooperation
	if all.date!=day:
		all.date = day
		all.zones = {}
	if not all.zones.has(key):
		all.zones[key] = {"ready":0,"delivered":0,"done":0,"auto":0}
	return all.zones[key]

func _open() -> bool: return farm.day.hour>=7 and farm.day.hour<19
func _take_words(key: String) -> String:
	var s: Dictionary = sites[key]
	var r := record(key)
	if not farm.empty(): return ""
	if not _open(): return "协作物资 · 工友已收工"
	if r.delivered>=LIMIT: return "今日协作物资已送齐"
	if not s.area.coop_need(): return "此处已暂时不缺物资"
	return "搬一份%s给%s"%[s.data.load,s.data.who]

func _drop_words(key: String) -> String:
	var r := record(key)
	if farm.holds("班组物资"):
		return "把物资放在交接托盘" if held==key else ""
	if not farm.empty(): return ""
	return "班组交接：待用 %d　今日已完成 %d"%[r.ready,r.done]

func _take(key: String) -> void:
	var s: Dictionary = sites[key]
	var r := record(key)
	if not farm.empty() or not _open() or r.delivered>=LIMIT or not s.area.coop_need() or held!="": return
	if farm.take({"kind":"班组物资","title":s.data.load,"mesh":s.mesh,"two":true,"coop_area":key,"back":_return_supply}):
		held = key
		held_day = farm.day.date
		farm.say("把%s送到旁边的班组交接托盘；也可以随时放回去。"%s.data.load,4)
		_refresh(s)

func _return_supply() -> void:
	var key := held
	held = ""
	held_day = -1
	if key in sites: _refresh(sites[key])

func _deliver(key: String) -> void:
	var r := record(key)
	if held!=key or not farm.holds("班组物资"): return
	if held_day!=farm.day.date or not _open() or r.delivered>=LIMIT:
		farm.clear()
		_return_supply()
		farm.say("已收工，物资放回备料处。")
		return
	farm.clear()
	_return_supply()
	r.delivered += 1
	r.ready += 1
	farm.owe(sites[key].data.boss,"帮工友交接了"+sites[key].data.load,0.35)
	_refresh(sites[key])

func _talk_words(key: String) -> String:
	var s: Dictionary = sites[key]
	return "跟%s说话 · %s"%[s.data.who,"等你让一下" if s.waiting else s.data.label+"　"+s.phase]

func _talk(key: String) -> void:
	var s: Dictionary = sites[key]
	var r := record(key)
	s.chat = 2.5
	farm.say("%s：%s，交接台还有%d份料，今天完成了%d趟。你可随时去备料托盘帮我搬，或者自己去干活。"%[s.data.who,s.data.label,r.ready,r.done],5)

func _refresh(s: Dictionary) -> void:
	var r := record(s.key)
	var left: int = LIMIT-r.delivered-int(held==s.key)
	for i in s.sources.size(): s.sources[i].visible = i<left or (i==0 and r.auto<LIMIT)
	var visible_stock: int = r.ready-int(s.mode=="接力" and s.carrying)
	for i in s.stock.size(): s.stock[i].visible = i<visible_stock
	var words := "%s\n协作 %d/%d　待用 %d\n完成 %d"%[s.data.label,r.delivered,LIMIT,r.ready,r.done]
	if s.panel.text!=words: s.panel.text = words

func _route(s: Dictionary,points: Array,phase: String) -> void:
	s.route = points.duplicate()
	s.phase = phase
	s.waiting = false

func _go_work(s: Dictionary) -> void:
	var points: Array = [s.data.drop+Vector3(0,0.03,0.9)]
	s.work_path = s.area.coop_path(s.data.path)
	points.append_array(s.work_path)
	_route(s,points,"去作业点")

func _go_home(s: Dictionary) -> void:
	var points: Array = s.work_path.duplicate()
	points.reverse()
	if not points.is_empty(): points.pop_front()
	points.append(s.data.drop+Vector3(0,0.03,0.9))
	points.append(s.home)
	s.carrying = false
	_route(s,points,"回交接处")

func _walk(s: Dictionary,dt: float) -> bool:
	if s.route.is_empty(): return true
	var q = s.worker
	var to: Vector3 = s.route[0]
	var d: Vector3 = to-q.at
	var player_at: Vector3 = s.area.mine()
	var gap: Vector3 = player_at-q.at
	s.waiting = absf(gap.y)<1.4 and Vector2(gap.x,gap.z).length()<0.9 and d.dot(gap)>0
	if s.waiting:
		q.speed = 0
		s.area.pose(q)
		return false
	if s.area.walk(q,to,1.05,dt):
		s.route.pop_front()
		return s.route.is_empty()
	return false

func _draw(s: Dictionary,dt: float) -> void:
	var q = s.worker
	if not q.actor: return
	if not is_instance_valid(s.prop):
		var m: MeshInstance3D = Art.show(s.mesh,35)
		m.position = Vector3(0,0.87,-0.43)
		m.scale = Vector3.ONE*0.8
		q.actor.add_child(m)
		s.prop = m
	s.prop.visible = q.present() and s.carrying
	if s.carrying:
		q.actor.reach(0,Vector3(-0.22,1.0,-0.43))
		q.actor.reach(1,Vector3(0.22,1.0,-0.43))
	elif s.phase=="作业":
		q.actor.head.rotation.x = -0.3
		var k := sin(farm.clock*2.4)
		q.actor.reach(0,Vector3(-0.14,0.98+0.13*k,-0.42))
		q.actor.reach(1,Vector3(0.2,1.08-0.13*k,-0.48))
	# 玩家正在做旧有互动时，不让路过工友抢准星。
	q.handle.collision_layer = 2 if q.present() and farm.empty() else 0

func tick(key: String,dt: float) -> void:
	if not key in sites: return
	var s: Dictionary = sites[key]
	var r := record(key)
	var q = s.worker
	if held!="" and (not farm.holds("班组物资") or held_day!=farm.day.date):
		if farm.holds("班组物资"): farm.clear()
		_return_supply()
	if s.get("date",-1)!=farm.day.date:
		s.date = farm.day.date
		pause(key)
	_refresh(s)
	if not q.present(): return
	s.chat = maxf(0,s.chat-dt)
	if s.chat>0:
		q.speed = 0
		var d: Vector3 = s.area.mine()-q.at
		q.yaw = atan2(-d.x,-d.z)
		s.area.pose(q)
		_draw(s,dt)
		return
	match s.phase:
		"待命":
			s.time -= dt
			if s.time<=0:
				if r.ready>0 and s.area.coop_need():
					s.mode = "接力"
					_route(s,[s.data.drop+Vector3(0,0.03,0.85)],"领物资")
				elif farm.day.hour>=16.5 and r.auto<LIMIT and s.area.coop_need():
					s.mode = "自行"
					_route(s,[s.data.src+Vector3(0,0.03,0.85)],"领物资")
				else:
					s.mode = "巡护"
					_go_work(s)
		"领物资":
			if _walk(s,dt):
				s.carrying = true
				_go_work(s)
		"去作业点":
			if _walk(s,dt):
				q.speed = 0
				q.yaw = s.data.face
				q.face = q.yaw
				s.area.pose(q)
				s.phase = "作业"
				s.time = 2.8 if s.mode!="巡护" else 2.0
		"作业":
			s.time -= dt
			if s.time<=0:
				if s.mode!="巡护" and s.area.coop_need() and s.area.coop_perform(s.mode=="接力"):
					if s.mode=="接力": r.ready -= 1
					else: r.auto += 1
					r.done += 1
				_go_home(s)
		"回交接处":
			if _walk(s,dt):
				s.phase = "待命"
				s.mode = ""
				s.time = 4.0
				q.face = 0.0
	_draw(s,dt)

func pause(key: String) -> void:
	if not key in sites: return
	var s: Dictionary = sites[key]
	s.phase = "待命"
	s.mode = ""
	s.carrying = false
	s.waiting = false
	s.time = 2.0
	s.route = []
	s.worker.at = s.home
	s.worker.speed = 0
	if is_instance_valid(s.prop): s.prop.hide()

func reset() -> void:
	_return_supply()
	for key in sites: pause(key)
