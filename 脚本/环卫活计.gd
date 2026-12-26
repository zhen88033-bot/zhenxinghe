extends RefCounted
## 环卫工的几样活。场面都在 环卫.gd 摆好的那条街上，这里管每件活怎么算完。
const Piece := preload("res://脚本/活计.gd")

## 扫一段人行道：扫成堆，铲进车斗。下雪天扫完还要撒盐
class Sweep extends Piece:
	const DONE := 0.86         # 收走这么多就算干净，墙角剩几片没人计较
	const CELL := 1.5
	var unit
	var e := 0
	var span := Vector2.ZERO   # 沿路从哪到哪
	var total := 0
	var was := 0               # 开工时车斗里有多少
	var trial := false
	var salty := false
	var cells := {}            # 撒过盐的格子
	var _t := 0.0
	var _told := {}

	func begin() -> void:
		total = maxi(1,unit.litter.count(e,span.x,span.y))
		was = unit.trike.cargo_count
		salty = not trial and unit.world.day_night.weather_mode==6
		minutes = (0.6 if trial else 1.15)+(0.3 if salty else 0.0)
		unit.boards(e,span)
		unit.tool.salted = _salted

	func clear() -> void:
		unit.boards_away()
		unit.tool.salted = Callable()
		unit.twist_off()

	func where() -> Vector3: return unit.spot(e,(span.x+span.y)/2,2.2)
	func left() -> int: return unit.litter.count(e,span.x,span.y)
	func bare() -> bool: return left()<=ceili(total*(1.0-DONE))
	## 光推到隔壁不算，得有一多半装了车
	func clean() -> bool: return bare() and unit.trike.cargo_count-was>=total*0.55
	func _needed() -> int: return ceili((span.y-span.x)/CELL*0.75)

	func step() -> String:
		if bare() and not clean() and not unit.tool.carried: return "你这是推到隔壁去了，铲起来装车里才算"
		if not clean():
			var got := 1.0-left()/float(total)
			if unit.tool.kind=="" and got<0.5: return "扫帚在三轮车后头插着，拿上，把两块黄牌子当中那段扫了"
			return "两块黄牌子当中还没干净，扫成堆拿铁锹铲到车斗里"
		if unit.tool.carried: return "锹上那点倒进车斗里"
		if salty: return "地扫出来了，三轮车后头有盐桶，沿着这段撒一遍，别滑着人"
		return "行了"

	func _salted(at: Vector3) -> void:
		var x: float = unit.along(e,at)
		if x>=span.x and x<=span.y: cells[int((x-span.x)/CELL)] = true

	func tick(dt: float) -> void:
		_t -= dt
		if _t>0: return
		_t = 0.25
		unit.twist_tick(self,0.25)
		if not clean():
			_heap_hint()
			if bare() and unit.tool.carried.is_empty() and not unit.tool._on and not _told.has("推"):
				_told["推"] = true
				post.boss_says(step(),6)
			return
		if unit.tool.carried or unit.tool._on: return
		if salty and cells.size()<_needed():
			if not _told.has("盐"):
				_told["盐"] = true
				post.boss_says(step(),6)
			return
		finish()

	func _heap_hint() -> void:
		if _told.has("堆") or unit.tool.kind!="扫帚" or unit.tool.strokes<14: return
		if unit.litter.heap(unit.tool.front(1.0))[1]<16: return
		_told["堆"] = true
		post.boss_says("堆得不小了，换铁锹铲走，风一来又散了",5)

## 倒桶：把桶推到三轮车尾巴，挂上举起来倒，再放回原地
class Bins extends Piece:
	var unit
	var todo := []             # 要倒哪几只
	func begin() -> void: minutes = 0.45*todo.size()
	func where() -> Vector3:
		for b in todo: if b.full or not b.home(): return b.global_position
		return unit.to_global(Vector3.ZERO)
	func step() -> String:
		var n := todo.filter(func(b): return b.full).size()
		if n>0: return "还有 %d 只桶满着：车开到跟前，把桶推到车尾挂上倒"%n
		for b in todo:
			if b.home() or b.busy(): continue
			var to: String = unit.toward(unit.free_slot(b).spot)
			if unit.pushing==b: return "空桶推回人行道上的黄格子，立着「绿桶放这儿」牌子的就是，在你%s"%to
			return "还有只空桶搁在外头，在你%s，推回立着「绿桶放这儿」牌子的黄格子"%unit.toward(b.position)
		return "桶倒空了，推回立着「绿桶放这儿」牌子的黄格子"
	func tick(_dt: float) -> void:
		if todo.all(func(b): return not b.full and b.home() and not b.busy()): finish()
	func clear() -> void:
		for b in todo: b.send_home()

## 倒车：三轮车装满了，开回班里倒进压缩箱
class Unload extends Piece:
	var unit
	func begin() -> void: minutes = 0.8
	func where() -> Vector3: return unit.trike.global_position
	func step() -> String:
		if unit.docked(): return "车停对了，扳压缩箱旁边那根把手"
		return "车斗满了，开回班里，停到压缩箱跟前的黄框里"
	func tick(_dt: float) -> void:
		if unit.trike.cargo_count==0 and not unit.pressing(): finish()
