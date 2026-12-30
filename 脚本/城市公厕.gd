extends RefCounted
## 每个隔间的 +Z 朝外。公园广场的十字步道各留出 1.7 米。
const Spot := preload("res://脚本/人生互动.gd")
const Parts := preload("res://脚本/楼房细部.gd")
const OFFSET := Vector3(-4.05,0,4.05)
const SITES := {
	"月城公园公厕":[Vector3(-245,0,1351),2.14],
	"大墨河滨河公园公厕":[Vector3(430,0,9842),.28],
}
const GREEN := Color("155b57")
const TRIM := Color("263e40")
const WHITE := Color("f5f4e9")
const WOOD := Color("bd8453")

static func entrance(at: Vector3, yaw: float) -> Vector2:
	return Vector2(at.x,at.z)+Vector2(sin(yaw),cos(yaw))*2.35

static func install(estate, parent: Node3D, at: Vector3, yaw: float) -> Node3D:
	var house: Node3D = estate._model(parent,"公厕",_shell,at,yaw)
	house.name = "公厕"
	estate._label(house,"WC   公共卫生间",Vector3(0,2.59,1.49),.32,WHITE)
	for k: int in [-1,1]:
		var room := Node3D.new()
		room.name = "左间" if k<0 else "右间"
		house.add_child(room)
		room.position.x = k*1.13
		var door: Node3D = estate._model(room,"公厕移门",_door,Vector3(k*.57,0,1.49))
		door.name = "移门"
		var grip := Spot.make(door,Vector3(0,.12,0),Vector3(1.06,2.1,.16),"",_slide.bind(estate,room,door,k))
		grip.name = "门把手"
		grip.words = func(): return "关上移门" if door.position.x*k>0 else "打开移门"
		estate._label(door,"单间",Vector3(0,1.57,.051),.17,WHITE)
		var toilet := Spot.make(room,Vector3(-k*.34,.09,-.88),Vector3(.56,.82,.76),"上厕所",_use.bind(estate,room,k,false))
		toilet.name = "坐便器"
		var wash := Spot.make(room,Vector3(k*.76,.65,.35),Vector3(.58,.54,.68),"洗手",_use.bind(estate,room,k,true))
		wash.name = "洗手池"
		var stream: Node3D = estate._model(room,"洗手水流",func(s: Shaper) -> void:
			s.tube(Vector3.ZERO,Vector3.UP*.16,.009,.014,8,Shaper.GLOSS,Color("94ddec"),true),Vector3(k*.79,.89,.35))
		stream.name = "水流"
		stream.hide()
	return house

static func _slide(estate, room: Node3D, door: Node3D, k: int) -> void:
	if door.has_meta("移动"): return
	var p = estate.city.travel.player
	var pos := room.to_local(p.global_position)
	var closing := door.position.x*k>0
	if closing and absf(pos.z-1.49)<.5 and pos.x*k<.4:
		p.notice.emit("离门口退一步再关门")
		return
	door.set_meta("移动",true)
	var tween := door.create_tween()
	tween.tween_property(door,"position:x",k*(-.51 if closing else .57),.32).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(door.remove_meta.bind("移动"))

static func _use(estate, room: Node3D, k: int, wash: bool) -> void:
	var p = estate.city.travel.player
	var pos := room.to_local(p.global_position)
	if absf(pos.x)>1.04 or absf(pos.z)>1.32 or absf(pos.y)>1.2: return
	if wash:
		if pos.distance_to(Vector3(k*.76,.1,.35))>1.3:
			p.notice.emit("走近洗手池")
			return
		var stream := room.get_node("水流") as Node3D
		if stream.visible: return
		stream.show()
		stream.create_tween().tween_callback(stream.hide).set_delay(1.4)
		if p.life.data.enabled: p.life.change(4,4)
		p.notice.emit("洗干净了")
	else:
		p.restroom.emit(room.global_transform.translated_local(Vector3(-k*.34,.09,-.88)).rotated_local(Vector3.UP,PI),false)

static func _door(s: Shaper) -> void:
	s.solid_box(-.54,.09,-.04,.54,2.28,.04,Shaper.PAINT,GREEN)
	for x: float in [-.45,.45]:
		s.box(x-.018,.14,-.049,x+.018,2.23,.049,Shaper.METAL,TRIM)
		s.box(x-.023,.85,-.085,x+.023,1.24,.085,Shaper.SATIN_STEEL,WHITE)
	for i in 7:
		s.box(-.35,.26+i*.045,.04,.35,.282+i*.045,.055,Shaper.METAL,TRIM)

static func _shell(s: Shaper) -> void:
	s.solid_box(-2.27,-.09,-1.47,2.27,.085,1.8,Shaper.FLOOR_TILE,Color("bdbab0"))
	s.solid_box(-2.25,.08,-1.45,2.25,2.91,-1.32,Shaper.WALL_TILE,WHITE)
	s.solid_box(-.08,.08,-1.32,.08,2.91,1.43,Shaper.WALL_TILE,WHITE)
	s.solid_box(-2.26,2.26,1.28,2.26,2.91,1.46,Shaper.PAINT,GREEN)
	s.solid_box(-2.53,2.91,-1.7,2.53,3.06,1.99,Shaper.WOOD,WOOD)
	s.box(-2.56,3.04,-1.74,2.56,3.19,2.02,Shaper.METAL,TRIM)
	Parts.lit(s,-2.19,2.89,1.61,2.19,2.91,1.68,WHITE)
	for k: int in [-1,1]:
		var x := k*1.13
		s.at(x,0,0)
		s.solid_box(k*1.055-.065,.08,-1.32,k*1.055+.065,2.91,1.4,Shaper.WALL_TILE,WHITE)
		s.solid_box(.55*k-.57,.08,1.28,.55*k+.57,2.27,1.4,Shaper.PLASTER,TRIM)
		for i in 10:
			var rib := k*(.045+i*.111)
			s.box(rib-.042,.12,1.4,rib+.042,2.26,1.44,Shaper.WOOD,WOOD)
		for i in 21:
			s.box(k*1.14-.023,.17,-1.4+i*.132,k*1.14+.023,2.9,-1.31+i*.132,Shaper.WOOD,WOOD)
		Parts.lit(s,-.42,2.88,-.18,.42,2.91,.18,WHITE)
		s.at(-k*.34,0,-.88)
		s.box(-.24,.12,-.43,.24,.89,-.23,Shaper.GLOSS,WHITE)
		s.box(-.05,.89,-.37,.05,.91,-.31,Shaper.CHROME,TRIM)
		s.tube(Vector3(0,.09,.02),Vector3(0,.46,.02),.17,.255,24,Shaper.GLOSS,WHITE,true)
		s.tube(Vector3(0,.46,.02),Vector3(0,.5,.02),.26,.26,24,Shaper.GLOSS,WHITE,true)
		s.tube(Vector3(0,.5,.02),Vector3(0,.505,.02),.175,.175,24,Shaper.PLAIN,Color("839eaa"),true)
		# 纸巾架和扶手
		s.box(k*.51-.13,.72,-.43,k*.51+.13,.77,-.28,Shaper.METAL,TRIM)
		s.tube(Vector3(k*.51-.09,.63,-.335),Vector3(k*.51+.09,.63,-.335),.075,.075,16,Shaper.PLAIN,WHITE,true)
		s.box(k*.51-.08,.44,-.264,k*.51+.08,.63,-.26,Shaper.PLAIN,WHITE)
		s.tube(Vector3(-k*.62,.82,-.19),Vector3(-k*.62,.82,.55),.025,.025,12,Shaper.SATIN_STEEL,TRIM,true)
		for end: float in [-.19,.55]:
			s.tube(Vector3(-k*.62,.82,end),Vector3(-k*.71,.82,end),.023,.023,12,Shaper.METAL,TRIM)
		s.col(-.24,.08,-.42,.24,.51,.28)
		s.pop()
		s.at(k*.99,0,.35,-k*PI/2)
		s.solid_box(-.34,.73,0,.34,.88,.48,Shaper.QUARTZ,WHITE)
		s.box(-.25,.88,.1,.25,.889,.41,Shaper.GLOSS,Color("bdcfce"))
		s.box(-.34,.88,0,.34,.94,.1,Shaper.GLOSS,WHITE)
		s.box(-.34,.88,.41,.34,.94,.48,Shaper.GLOSS,WHITE)
		for edge: float in [-.295,.295]:
			s.box(edge-.045,.88,.1,edge+.045,.94,.41,Shaper.GLOSS,WHITE)
		s.tube(Vector3(0,.889,.24),Vector3(0,.893,.24),.032,.032,12,Shaper.CHROME,TRIM,true)
		s.box(-.055,.09,.12,.055,.73,.21,Shaper.METAL,WHITE)
		s.box(-.025,.88,.04,.025,1.08,.085,Shaper.CHROME,TRIM)
		s.box(-.025,1.04,.04,.025,1.08,.23,Shaper.CHROME,TRIM)
		s.box(-.33,1.18,0,.33,2.01,.036,Shaper.METAL,TRIM)
		s.box(-.3,1.21,.036,.3,1.98,.04,Shaper.GLOSS,Color("abc8cf"))
		s.pop()
		s.pop()
