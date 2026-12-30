extends Node3D
## 派出所里要走到外头去办的事，坐标跟着 派出所.gd：+Z 朝望山路，人行道在 z 21 到 25，往北是 -x。
## 院门在 x 10，门北边是公交站棚，巡逻往南走。
##   捡东西：每天有一件落在附近人行道上，拾起来拿在手里，送到报案台。
##   送孩子：白天大厅长椅上坐着走散的妞妞，牵上她，沿人行道一直往北走到便民药房，奶奶在门口。
##   巡逻：跟着韩警官沿街走一趟，倒了的单车、小广告、翻了的路锥由你动手；不跟他，自己走过去也能弄。
## 三样都能半路撂下：东西能一直带着，孩子会站在原地等，过一阵民警接她回来。
const Spot := preload("res://脚本/人生互动.gd")
const Actor := preload("res://脚本/旅人.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Props := preload("res://脚本/街边造型.gd")
const THINGS := ["钱包","钥匙","手机","书包"]
const DROPS := [Vector2(-28,22.6),Vector2(29.5,22.9),Vector2(-72,22.6),Vector2(16,22.6),Vector2(-108,22.6)]
const KERB := 23.6                        # 人行道当中，路灯和行道树之间
const GRAN := Vector3(-246,0.1,21.6)      # 便民药房门口
const BENCH := Vector3(-4.2,0.32,-1.75)
const POST := Vector3(5.2,0.16,1.6)       # 韩警官站在门外哪儿
const BIKE := Vector3(25,0.1,21.6)
const BOX := Vector3(32.5,0.1,20.9)
const CONE := Vector3(40.2,0.1,21.9)
const BEAT := [Vector3(5.2,0,9.8),Vector3(10,0,10.6),Vector3(10,0,KERB),Vector3(23.4,0,KERB),Vector3(32.5,0,KERB),Vector3(38.6,0,KERB),Vector3(10,0,KERB),Vector3(10,0,10.6),Vector3(5.2,0,9.8),POST]
const STOPS := {3:0,4:1,5:2}              # 走到第几个点该弄哪一样
const TALK := ["妞妞：我跟奶奶去买药，出来就找不着她了","妞妞：叔叔阿姨给我喝了热水","妞妞：奶奶穿着深色棉袄，头发是白的","妞妞：快到了，我认得这条路"]

class Walker:
	var actor: Node3D
	var at := Vector3.ZERO
	var yaw := 0.0
	var phase := 0.0
	var speed := 0.0

var station: Node3D
var kid := Walker.new()
var gran := Walker.new()
var cop := Walker.new()
var kid_state := "坐"      # 坐、跟、等、团圆、走了
var beat := -1             # 巡逻走到第几个点，-1 没在巡
var trail: Array[Vector3] = []
var _kid_spot: StaticBody3D
var _cop_spot: StaticBody3D
var _gran_spot: StaticBody3D
var _wait := 0.0
var _hold := 0.0
var _said := 0
var _gone := 0.0           # 孩子离开长椅后走了多远
var _drop := MeshInstance3D.new()
var _drop_spot: StaticBody3D
var _hand := MeshInstance3D.new()
var _shown := ""
var held := ""             # 出警、调解时手里临时拿的：挎包、水杯。不存档
var _card := 0.0
var _bike: MeshInstance3D
var _bike_spot: StaticBody3D
var _ads: Array[MeshInstance3D] = []
var _ads_spot: StaticBody3D
var _torn := 0
var _cone := MeshInstance3D.new()
var _cone_spot: StaticBody3D
var _tilt := [1.0,1.0]     # 单车、路锥还倒着几成
var _meshes := {}
var _day := -1
var _alone := false        # 玩家不跟了，他自己巡完

func build() -> void:
	name = "差事"
	var a := Actor.new()
	a.gear = false
	a.classmate({k=8,s="女"})
	a.coat = Color("d9804a")
	add_child(a)
	a.scale = Vector3.ONE*0.64
	kid.actor = a
	_kid_spot = Spot.make(a,Vector3.ZERO,Vector3(0.9,1.9,0.9),"",_kid_use)
	a = Actor.new()
	a.gear = false
	a.look = Looks.look(3,"",1,1,68,77)
	add_child(a)
	a.scale = Vector3.ONE*a.look.height
	gran.actor = a
	_gran_spot = Spot.make(a,Vector3.ZERO,Vector3(0.7,1.8,0.7),"问问这位奶奶",_gran_use)
	cop.actor = station.officer(false,43)
	_cop_spot = Spot.make(cop.actor,Vector3.ZERO,Vector3(0.7,1.8,0.7),"",_cop_use)
	for person in [kid,gran,cop]: preload("res://脚本/沿街居民.gd").street_body(person.actor)
	add_child(_drop)
	_drop.visibility_range_end = 60
	_drop_spot = Spot.make(_drop,Vector3(0,-0.05,0),Vector3(0.7,0.6,0.7),"",_pick)
	add_child(_hand)
	_hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_street()

# 街上要收拾的三样
func _street() -> void:
	_bike = MeshInstance3D.new()
	_bike.mesh = Props.new().model("单车")
	_bike.visibility_range_end = 120
	add_child(_bike)
	_bike_spot = Spot.make(self,BIKE,Vector3(2.0,1.0,1.3),"扶起倒在路上的单车",_fix.bind(0))
	var s := Shaper.quick()
	s.solid_box(-0.55,0,-0.25,0.55,1.45,0.25,Shaper.PAINT,Color("8fa39a"))
	s.box(-0.62,1.45,-0.32,0.62,1.52,0.32,Shaper.PAINT,Color("71857c"))
	s.box(-0.01,0.1,0.25,0.01,1.4,0.256,Shaper.PLAIN,Color("52645c"))
	var box := s.build("配电箱")
	box.position = BOX
	box.visibility_range_end = 150
	add_child(box)
	for i in 3:
		s = Shaper.quick()
		s.quad(Vector3(-0.13,-0.18,0),Vector3(0.13,-0.18,0),Vector3(0.13,0.18,0),Vector3(-0.13,0.18,0),Vector3.BACK,Shaper.PLAIN,[Color("f1e36b"),Color("f0b7c2"),Color("e9ece8")][i])
		for k in 4: s.box(-0.09,0.1-k*0.075,0,0.09-0.03*(k%2),0.125-k*0.075,0.002,Shaper.PLAIN,Color("a23a30") if k==0 else Color("4a4a4a"))
		var ad := s.build("小广告")
		ad.position = BOX+Vector3(-0.33+i*0.32,0.95+0.12*(i%2),0.262)
		ad.rotation.z = [0.12,-0.08,0.2][i]
		ad.visibility_range_end = 60
		add_child(ad)
		_ads.append(ad)
	_ads_spot = Spot.make(self,BOX+Vector3(0,0.4,0.3),Vector3(1.2,1.1,0.5),"撕掉小广告",_fix.bind(1))
	s = Shaper.quick()
	s.lathe(CONE+Vector3(-0.2,0,-0.7),[[0.4,0.0],[0.4,0.055],[0.34,0.06],[0.34,0.035],[0,0.035]],24,Shaper.PLAIN,Color("5a5f63"))
	s.lathe(CONE+Vector3(-0.12,0,-0.66),[[0.24,0.03],[0.2,0.045],[0,0.045]],7,Shaper.PLAIN,Color("131416"))
	add_child(s.build("塌了的井盖"))
	s = Shaper.quick()
	s.box(-0.2,0,-0.2,0.2,0.04,0.2,Shaper.PLAIN,Color("2b2b2e"))
	s.lathe(Vector3.ZERO,[[0.15,0.04],[0.115,0.2],[0.115,0.2],[0.08,0.36],[0.08,0.36],[0.03,0.62],[0,0.62]],16,Shaper.PLAIN,Color("e2571f"))
	s.lathe(Vector3.ZERO,[[0.119,0.2],[0.084,0.36]],16,Shaper.PLAIN,Color("f1f1ee"))
	_cone.mesh = s.mesh()
	_cone.visibility_range_end = 120
	add_child(_cone)
	_cone_spot = Spot.make(self,CONE,Vector3(1.0,0.8,1.0),"把翻倒的路锥摆回井边",_fix.bind(2))

func link() -> void:
	reset()
	appear(false)

## 读档、换了一天：各样东西回到该在的地方
func reset() -> void:
	beat = -1
	_day = -1
	cop.at = POST
	cop.yaw = PI
	gran.at = GRAN
	gran.yaw = PI/2
	_bench()

func _bench() -> void:
	kid_state = "坐" if station.book().get("kid",-1)!=station.date() else "走了"
	kid.at = BENCH
	kid.yaw = 0
	trail.clear()
	_wait = 0
	_gone = 0
	_said = 0

func appear(on: bool) -> void:
	visible = on
	if not on:
		cop.actor.hide()
		if kid_state in ["跟","等"]: _bench()
		if beat>=0: _home()

func _home() -> void:
	beat = -1
	cop.at = POST
	cop.yaw = PI

func daytime() -> bool:
	var h: float = station.travel.day_night.hour
	return h>=8.5 and h<20

## 人挡在自动门跟前没有
func at_door() -> bool:
	return kid_state=="跟" and Vector2(kid.at.x,kid.at.z+1).length()<2.2 and kid.at.y<3

## 报案台问一句，说今天有什么事
func news() -> String:
	if kid_state=="坐" and daytime(): return "高警官：长椅上的妞妞跟奶奶走散了，奶奶在便民药房门口等，你要是顺路，牵她过去"
	if _left()>0 and beat<0 and daytime(): return "高警官：韩警官在门口，正要出去巡一圈，想跟就跟他走"
	if station.book().get("lost",-1)!=station.date(): return "高警官：有人来说东西丢在这条街的人行道上了，你走路留意着点"
	return "高警官：今天太平，有事随时来"

# ───────── 捡到东西 ─────────
func thing(kind: String) -> Mesh:
	if _meshes.has(kind): return _meshes[kind]
	var s := Shaper.quick()
	match kind:
		"钱包":
			s.box(-0.1,0,-0.06,0.1,0.028,0.06,Shaper.CLOTH,Color("6b3f28"))
			s.box(-0.1,0.012,0.058,0.1,0.016,0.063,Shaper.PLAIN,Color("d8c79a"))
			s.box(0.05,0.028,-0.02,0.1,0.033,0.02,Shaper.GLOSS,Color("8a5636"))
		"钥匙":
			for k in 14:
				var a := k*TAU/14
				var b := (k+1)*TAU/14
				s.tube(Vector3(cos(a),0.2,sin(a))*Vector3(0.035,0.05,0.035),Vector3(cos(b),0.2,sin(b))*Vector3(0.035,0.05,0.035),0.004,0.004,5,Shaper.CHROME,Color("c9ced0"))
			for k in 3: s.box(-0.008+k*0.022,0.004+k*0.004,0.03,0.006+k*0.022,0.008+k*0.004,0.1+k*0.01,Shaper.CHROME,Color("d9b45a") if k==1 else Color("c9ced0"))
			s.ell(Vector3(-0.05,0.015,0.02),Vector3(0.03,0.014,0.03),12,6,Shaper.GLOSS,Color("c0392b"))
		"手机":
			s.box(-0.038,0,-0.08,0.038,0.01,0.08,Shaper.GLOSS,Color("23262b"))
			s.box(-0.035,0.01,-0.076,0.035,0.0115,0.076,Shaper.GLOSS,Color("31475a"))
		"书包":
			s.ell(Vector3(0,0.13,0),Vector3(0.19,0.15,0.13),16,10,Shaper.CLOTH,Color("2f6d8c"))
			s.box(-0.12,0.02,0.09,0.12,0.15,0.15,Shaper.CLOTH,Color("3d85a8"))
			s.path([Vector3(-0.06,0.26,0),Vector3(-0.03,0.33,0),Vector3(0.03,0.33,0),Vector3(0.06,0.26,0)],0.012,6,Shaper.CLOTH,Color("21475a"))
		"挎包":
			s.box(-0.16,0,-0.05,0.16,0.21,0.05,Shaper.CLOTH,Color("9c3f4a"))
			s.box(-0.165,0.1,-0.056,0.165,0.215,0.056,Shaper.CLOTH,Color("b04c58"))
			s.box(-0.02,0.085,0.055,0.02,0.125,0.062,Shaper.CHROME,Color("d8c07a"))
			s.path([Vector3(-0.15,0.2,0),Vector3(-0.1,0.36,0),Vector3(0,0.42,0),Vector3(0.1,0.36,0),Vector3(0.15,0.2,0)],0.009,6,Shaper.CLOTH,Color("7c313b"))
		"水杯":
			s.lathe(Vector3.ZERO,[[0,0.004],[0.026,0],[0.036,0.095],[0.033,0.095],[0.031,0.078],[0,0.078]],16,Shaper.PLAIN,Color("f2f3f0"))
			s.lathe(Vector3.ZERO,[[0.0312,0.079],[0,0.0795]],16,Shaper.GLOSS,Color("bcd6e2"))
		"证件":
			s.box(-0.043,0,-0.027,0.043,0.002,0.027,Shaper.GLOSS,Color("dbe7ee"))
			s.box(0.014,0.002,-0.018,0.036,0.003,0.012,Shaper.PLAIN,Color("9fb4c4"))
			for k in 3: s.box(-0.036,0.002,-0.016+k*0.013,0.004,0.003,-0.011+k*0.013,Shaper.PLAIN,Color("4a5a68"))
	_meshes[kind] = s.mesh()
	return _meshes[kind]

func _pick() -> void:
	var b: Dictionary = station.book()
	if b.get("carry","")!="": return
	b.carry = THINGS[posmod(hash([station.date(),"丢"]),THINGS.size())]
	b.lost = station.date()
	station.say("捡到%s　往院子里走，交给报案台"%b.carry)

func hand_in() -> void:
	var b: Dictionary = station.book()
	station.say("高警官：%s登记好了，失主来领我告诉他是你送的，谢谢"%b.carry)
	b.carry = ""
	b.found = mini(b.get("found",0)+1,100000)
	station.cheer(8)

func show_card() -> void: _card = 4.0

# 手里的东西：第一人称在视线右下角，第三人称在右手里
func _holding() -> void:
	var p: Player = station.player
	var kind: String = "证件" if _card>0 else held if held!="" else station.book().get("carry","")
	_hand.visible = kind!="" and not p.riding and not p.flying and not p.locked and not p.held
	if not _hand.visible: return
	if _shown!=kind:
		_shown = kind
		_hand.mesh = thing(kind)
	if p.third_person:
		_hand.global_transform = Transform3D(Basis(Vector3.UP,p.facing()),p._avatar.hands[1].global_position+Vector3.DOWN*(0.36 if kind in ["书包","挎包"] else 0.08))
	else:
		var low := Vector3(0.36,-0.56,-0.95) if kind in ["书包","挎包"] else Vector3(0.17,-0.17,-0.42)
		_hand.global_transform = p.cam.global_transform*Transform3D(Basis.from_euler(Vector3(0.75,0.25,0)),low)

# ───────── 街上的三样 ─────────
func _left() -> int:
	var b: Dictionary = station.book()
	var mask: int = b.get("mask",0) if b.get("day",-1)==station.date() else 0
	return 3-(mask&1)-(mask>>1&1)-(mask>>2&1)

func done(i: int) -> bool:
	var b: Dictionary = station.book()
	return b.get("day",-1)==station.date() and int(b.get("mask",0))>>i&1==1

func _fix(i: int, mine := true) -> void:
	if done(i): return
	if i==1 and mine and _torn<2:
		_torn += 1
		station.say("撕下一张，还有 %d 张"%(3-_torn))
		return
	var b: Dictionary = station.book()
	if b.get("day",-1)!=station.date():
		b.day = station.date()
		b.mask = 0
	b.mask = b.mask|1<<i
	if not mine: return
	station.cheer(4)
	station.say(["单车扶正了，靠边停好","小广告清干净了","路锥摆回井边，走路的人看得见了"][i]+("　这条街都收拾好了" if _left()==0 else ""))

func _show_street(dt: float) -> void:
	if _day!=station.date():
		_day = station.date()
		_torn = 0
		for i in 2: _tilt[i] = 0.0 if done(i*2) else 1.0
	for i in 2: _tilt[i] = move_toward(_tilt[i],0.0 if done(i*2) else 1.0,dt*1.8)
	var k := smoothstep(0,1,_tilt[0])
	_bike.transform = Transform3D(Basis(Vector3.UP,0.25*k)*Basis(Vector3.RIGHT,k*1.42),BIKE+Vector3(0,0.1*k,0.75*k-0.5*(1-k)))
	k = smoothstep(0,1,_tilt[1])
	_cone.transform = Transform3D(Basis(Vector3.FORWARD,k*1.5),CONE+Vector3(0.35*k-0.2,0.15*k,0.2*k-0.25))
	for i in 3: _ads[i].visible = not done(1) and i>=_torn
	for q in [[_bike_spot,0],[_ads_spot,1],[_cone_spot,2]]: q[0].collision_layer = 0 if done(q[1]) else 2

# ───────── 走路 ─────────
func _ground(w: Walker) -> void:
	var from := station.to_global(w.at+Vector3.UP*1.1)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+Vector3.DOWN*2.6,1))
	if hit: w.at.y = lerpf(w.at.y,station.to_local(hit.position).y,0.25)

func _walk(w: Walker, to: Vector3, pace: float, dt: float) -> bool:
	var d := Vector2(to.x-w.at.x,to.z-w.at.z)
	if d.length()<0.06:
		w.speed = 0
		return true
	w.speed = pace
	var step := d.limit_length(pace*dt)
	w.at += Vector3(step.x,0,step.y)
	w.yaw = lerp_angle(w.yaw,atan2(-d.x,-d.y),1-exp(-dt*8))
	w.phase += dt*pace*2.9/w.actor.scale.y
	_ground(w)
	return false

func _face(w: Walker, to: Vector3, dt: float) -> void:
	w.speed = 0
	w.yaw = lerp_angle(w.yaw,atan2(w.at.x-to.x,w.at.z-to.z),1-exp(-dt*6))

func _show(w: Walker, here: Vector3) -> void:
	w.actor.visible = w.at.distance_to(here)<90
	if not w.actor.visible: return
	w.actor.position = w.at
	w.actor.pose(w.yaw,0,w.phase,false,false,false,false,false,Vector3(0,0,-w.speed))

# ───────── 妞妞 ─────────
func _kid_use() -> void:
	match kid_state:
		"坐","等":
			if station.player.life.data.has("story") and station.player._cam_y<1.1:
				station.say("你也还小，让警察叔叔送她吧")
				return
			var first := kid_state=="坐"
			kid_state = "跟"
			trail.clear()
			_wait = 0
			if not first:
				station.say("妞妞又跟上来了")
				return
			var at: Vector3 = station.transform*GRAN+station.travel._city_at   # 地图用村庄坐标
			station.atlas.navigate(Vector2(at.x,at.z),"便民药房门口的奶奶")
			station.say("妞妞跟上你了　出院门往右，沿人行道一直走到便民药房")
		"跟":
			kid_state = "等"
			_wait = 0
			station.say("妞妞：那我在这儿等你")

func _gran_use() -> void:
	station.say("奶奶：见着我孙女没有？穿橙色衣裳，这么高，一转眼就不见了" if kid_state!="团圆" else "奶奶：真不知道怎么谢你")

func _tick_kid(dt: float, here: Vector3) -> void:
	if kid_state=="走了":
		kid.actor.hide()
		_kid_spot.collision_layer = 0
		if station.book().get("kid",-1)!=station.date(): _bench()
		return
	var shown := daytime() or kid_state!="坐"
	_kid_spot.collision_layer = 2 if shown and kid_state!="团圆" else 0
	_kid_spot.label = {"坐":"牵上妞妞，送她去找奶奶","跟":"让妞妞在这儿等等","等":"牵上妞妞"}.get(kid_state,"")
	var gap := Vector2(kid.at.x-here.x,kid.at.z-here.z).length()
	match kid_state:
		"坐":
			kid.actor.visible = shown and gap<60
			kid.actor.position = Vector3(BENCH.x,BENCH.y+0.52-0.83*0.64,BENCH.z)
			if kid.actor.visible: kid.actor.sit(0.25*sin(Time.get_ticks_msec()*0.0006))
			return
		"跟":
			var p: Player = station.player
			if p.riding or p.flying or p.held or gap>18:
				kid_state = "等"
				station.say("妞妞没跟上，站在原地等你")
			else:
				if trail.is_empty() or trail[-1].distance_to(here)>0.5: trail.append(here)
				if trail.size()>80: trail.pop_front()
				if gap>1.5 and trail:
					if _walk(kid,trail[0],2.4 if gap<3 else 5.2 if gap>5 else 3.6,dt): trail.pop_front()
					elif trail.size()>1 and Vector2(trail[0].x-kid.at.x,trail[0].z-kid.at.z).length()<0.3: trail.pop_front()
					_gone += kid.speed*dt
				else:
					_face(kid,here,dt)
					while trail.size()>3: trail.pop_front()
				if _said<TALK.size() and _gone>12+_said*62:
					station.say(TALK[_said])
					_said += 1
				if kid.at.distance_to(gran.at)<5.5:
					kid_state = "团圆"
					_wait = 0
					station.book().kid = station.date()
					station.cheer(15)
					if station.atlas.destination=="便民药房门口的奶奶": station.atlas.clear()
					station.say("妞妞：奶奶！　奶奶：可算找着了，多亏你，好人哪")
		"等":
			_face(kid,here,dt)
			_wait += dt
			if _wait>60 and gap>12:
				station.say("值班民警把妞妞接回派出所了，想送她再去大厅找她")
				_bench()
				return
		"团圆":
			_wait += dt
			var side := gran.at+Vector3(0.62,0,0.1)
			if _wait<7:
				if _walk(kid,side,3.0,dt): _face(kid,gran.at,dt)
				_face(gran,kid.at,dt)
			else:   # 祖孙俩接着往北走，走远了就看不见了
				_walk(gran,Vector3(-330,0,KERB),1.0,dt)
				_walk(kid,Vector3(-329.4,0,KERB-0.7),1.0,dt)
				if _wait>30 and (gap>30 or gran.at.x<-320):
					kid_state = "走了"
					gran.at = GRAN
					gran.yaw = PI/2
					return
	_show(kid,here)

# ───────── 韩警官 ─────────
func _cop_use() -> void:
	if beat>=0:
		_alone = true
		station.say("韩警官：行，你忙你的，剩下的我来")
	elif not daytime(): station.say("韩警官：天黑了，车多眼杂，明天白天再带你走一圈")
	elif _left()==0: station.say("韩警官：这条街今天收拾利索了，明天见")
	else:
		beat = 0
		_hold = 0
		station.say("韩警官：跟上，沿街走一趟，看见不对的搭把手")

func _tick_cop(dt: float, here: Vector3) -> void:
	_cop_spot.label = "跟韩警官去巡一圈" if beat<0 else "跟韩警官说先不跟了"
	if beat<0:
		_alone = false
		if cop.at.distance_to(here)<4: _face(cop,here,dt)
		else:
			cop.speed = 0
			cop.yaw = lerp_angle(cop.yaw,PI,1-exp(-dt*3))
		return
	var gap := cop.at.distance_to(here)
	if not _alone and gap>45:
		_alone = true
		station.say("韩警官自己接着巡去了")
	if not _alone and gap>8 and beat<BEAT.size()-1:   # 落下了就站住等
		_face(cop,here,dt)
		return
	if not _walk(cop,BEAT[beat],1.75,dt): return
	if STOPS.has(beat) and not done(STOPS[beat]):
		var i: int = STOPS[beat]
		_face(cop,[BIKE,BOX,CONE][i],dt)
		if _hold==0 and not _alone: station.say("韩警官："+["这车倒在道上，谁走过来都得绊一下，扶一把","又贴上小广告了，撕了吧，一张一张来","井盖塌了一角，路锥还让风刮倒了，摆回去"][i])
		_hold += dt
		if _hold<(4.0 if _alone else 40.0): return
		_fix(i,false)
		if not _alone: station.say("韩警官：这个我来吧")
	_hold = 0
	beat += 1
	if beat<BEAT.size(): return
	beat = -1
	if not _alone:
		station.cheer(5)
		station.say("韩警官：一圈走完了，辛苦，进屋喝口水")

# ───────── 每一步，派出所.gd 叫 ─────────
func tick(dt: float, here: Vector3) -> void:
	_card = maxf(0,_card-dt)
	_show_street(dt)
	var lost: bool = station.book().get("lost",-1)!=station.date() and station.book().get("carry","")==""
	_drop.visible = lost
	_drop_spot.collision_layer = 2 if lost else 0
	if lost:
		var kind: String = THINGS[posmod(hash([station.date(),"丢"]),THINGS.size())]
		var at: Vector2 = DROPS[posmod(hash([station.date(),"哪"]),DROPS.size())]
		_drop.mesh = thing(kind)
		_drop.position = Vector3(at.x,0.12,at.y)
		_drop_spot.label = "捡起地上的"+kind
	_tick_cop(dt,here)
	_show(cop,here)
	_tick_kid(dt,here)
	var home := kid_state!="走了" and (daytime() or kid_state!="坐")
	_gran_spot.collision_layer = 2 if home else 0
	if home:
		if kid_state!="团圆":
			_ground(gran)
			if gran.at.distance_to(here)<5: _face(gran,here,dt)
		_show(gran,here)
	else: gran.actor.hide()

func _process(_dt: float) -> void:
	if visible and station and station.travel: _holding()
