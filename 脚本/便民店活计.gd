extends RefCounted
## 便民店的三样活。货架、柜台、客人都在 便民店.gd，这里管每件活怎么算完。
const SpotCareer:=preload("res://脚本/店员职业.gd")
const Piece := preload("res://脚本/活计.gd")

## 理货：库房里搬出来，一件件码上货架，空箱压扁放回笼子
class Stock extends Piece:
	var unit
	var names: Array = []
	var trial := false
	var _told := false
	func begin() -> void:
		title = "理货"
		minutes = 0.42*names.size()
		for i in names.size(): unit.add_box(names[i],i)
		brief = "架上缺%s，库房左手边有整箱的。抱出来，对准那一层按住 E 码满"%"、".join(names)
	func clear() -> void:
		for b in unit.boxes: if is_instance_valid(b) and not b.flat:   # 剩下的周姐码
			unit.stock[b.good] = mini(unit.CAP,unit.stock[b.good]+b.left)
			unit._show(b.good)
		unit.clear_boxes()
	func step() -> String:
		var full: Array = unit.boxes.filter(func(b): return not b.flat)
		if full: return "还剩%s没码，库房里找箱子，货架第几层看价签"%"、".join(full.map(func(b): return b.good))
		return "空纸箱压扁，放进库房门里头那个笼子"
	func tick(_dt: float) -> void:
		if unit.boxes.is_empty(): finish()
		elif not _told and unit.boxes.all(func(b): return b.flat):
			_told = true
			post.boss_says(step(),5)

## 收银：三个客人，扫码、收钱、找零
class Till extends Piece:
	const MANY := 3
	var unit
	var served := 0
	var _sent := 0
	var _t := 0.5
	func begin() -> void:
		title = "收银"
		minutes = 1.15
		brief = "我去理理账，你站会儿柜台。东西一件件对准了扫，扫完对着收银机收钱找零"
		unit._total()
	func clear() -> void: unit.send_away()
	func step() -> String:
		if unit.laid: return "柜台上的东西一件件扫，扫完对着收银机按 E 收钱"
		return "客人挑好了自己会过来，你在柜台里头等着"
	func tick(dt: float) -> void:
		_t -= dt
		if _sent<MANY and _t<=0 and unit.Guests.ready():
			_t = 7.0
			var kid: bool = _sent==1 and posmod(unit.world.day_night.date+int(post.row().count),3)==0
			unit.shopper(post.row().count*MANY+_sent,2 if kid else 2+(_sent+int(post.row().count))%2,kid)
			_sent += 1
		if served>=MANY: finish()

## 送货：拎上一袋，送到广场长椅上那个人手里
class Deliver extends Piece:
	const WHO := [[2,"戴老花镜的大爷"],[5,"一位奶奶"],[1,"看手机的大姐"]]
	var unit
	var who := 0
	var seat := Vector3.ZERO
	var actor: Node3D
	var carrying := false
	var _spot: StaticBody3D
	var _wave := 0.0
	var _done := 0.0
	func begin() -> void:
		title = "送货"
		minutes = 1.0
		var n: int = unit.world.day_night.date+post.row().count
		who = posmod(n,WHO.size())
		seat = unit.BENCHES[posmod(n,unit.BENCHES.size())]
		brief = "%s打电话要两瓶水、一包瓜子，坐在出门%s那条长椅上。袋子在柜台上，给送过去"%[WHO[who][1],"往右数过去" if seat.x<0 else "往左数过去"]
		if absf(seat.x)>40: brief = brief.replace("那条长椅","最远那条长椅")
		actor = unit.Guests.make(WHO[who][0],unit)
		actor.position = seat+Vector3.UP*(0.45-0.83*actor.scale.y)
		_spot = unit.Spot.make(actor,Vector3(0,0.4,0),Vector3(0.9,1.4,1.4),"",_give)   # 比长椅自己的「坐会儿」往外探一截
		_spot.words = func() -> String: return "把袋子递过去" if carrying else "这位在等人送东西"
		unit._bag.show()
		unit._bag.transform = Transform3D(Basis.IDENTITY,unit.BAG)
		unit._bag_spot.collision_layer = 2
	func clear() -> void:
		if carrying: unit.tool.free_hands()
		carrying = false
		unit._bag.hide()
		unit._bag_spot.collision_layer = 0
		if is_instance_valid(actor): actor.queue_free()
	func where() -> Vector3:
		# 店里到长椅这一路都算在干活
		var a: Vector3 = unit.global_position
		var b: Vector3 = unit.to_global(seat)
		return Geometry3D.get_closest_point_to_segment(unit.player.global_position,a,b)
	func step() -> String: return "%s在长椅上等着呢，举着手那个"%WHO[who][1] if carrying else brief
	func pick() -> void:
		if unit.hands_full(): return
		carrying = true
		unit._bag_spot.collision_layer = 0
		unit.tool.hold = Vector3(0.34,-0.98,0.42)
		unit.tool.turn = 0
		unit.tool.grip = 0.05
		unit.tool.lift = 0.37
		unit.tool.take(unit._bag,func() -> String: return "把袋子放下",put,put,1.0)
	func put() -> void:
		if not carrying: return
		carrying = false
		var at: Vector3 = unit.to_local(unit.player.global_position+unit.tool.ahead()*0.6)
		unit.tool.free_hands()
		unit.tool.lift = 0.12
		unit._bag.transform = Transform3D(Basis.IDENTITY,Vector3(at.x,unit._floor(at),at.z))
		unit._bag_spot.collision_layer = 2
	func _give() -> void:
		if not carrying: return
		carrying = false
		unit.tool.free_hands()
		unit.tool.lift = 0.12
		_done = 1.6
		SpotCareer.job(unit,"接待","送达长椅顾客")
		_spot.collision_layer = 0
		post.say("%s接过袋子：可算来了，渴坏了。钱你们店里记着账呢，谢谢啊"%WHO[who][1])
	func tick(dt: float) -> void:
		var to: Vector3 = unit.to_local(unit.player.global_position)-seat
		_wave += dt
		actor.sit(PI)
		if _done>0:
			_done -= dt
			unit._bag.transform = Transform3D(Basis.IDENTITY,seat+Vector3(0,0.5,0.35))
			actor.reach(0,Vector3(-0.08,0.95,-0.35))
			actor.reach(1,Vector3(0.08,0.95,-0.35))
			if _done<=0: finish()
		elif carrying and to.length()<26: actor.reach(1,Vector3(0.28+0.06*sin(_wave*7),1.72,-0.1))   # 老远招手
