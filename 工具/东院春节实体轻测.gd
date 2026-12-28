extends SceneTree
const H:=preload("res://脚本/东院春节年货.gd")
const B:=preload("res://脚本/乡村春节账.gd")
const C:=preload("res://脚本/社区节日历.gd")
const City:=preload("res://脚本/市民档案.gd")
var count:=0
var failures:=0
var p:Player
var w:Travel
var h:Node3D
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	count+=1
	print("通过 " if ok else "失败 ",what)
	if not ok:failures+=1
func aim(node:Node3D)->bool:
	p.global_position=h.global_position+Vector3(0,0,1.25)
	for i in 3:await physics_frame
	var point:=node.global_position+Vector3.UP*.2
	var d:Vector3=(point-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
	for i in 3:await physics_frame
	p._find_target()
	if p.target!=node:print("命中 ",p.target," 目标 ",node);return false
	node.use();return true
func run()->void:
	p=preload("res://场景/玩家.tscn").instantiate()
	root.add_child(p);p.set_physics_process(false)
	var yard:=preload("res://场景/东院.tscn").instantiate();root.add_child(yard)
	w=Travel.new();w.player=p;w.day_night=DayNight.new()
	var spring:=C.day_of(2027,C.SPRING[2027-1901])
	w.day_night.date=spring-20
	h=H.new();yard.add_child(h);h.setup({"world":w})
	p.life.data.enabled=true;p.life.data.cash=100
	var city:Dictionary=p.life.data.city.duplicate(true);p.life.data.city=city
	h.refresh()
	check(not h.visible and h.stand.collision_layer==0 and h.box_spot.collision_layer==0,"非节日无不可见碰撞")
	check(not B.can_order(city,w.day_night.date),"普通日不能重复伪造春节")
	w.day_night.date=spring-7
	check(B.can_order(city,w.day_night.date) and B.order(city,w.day_night.date) and not B.can_order(city,w.day_night.date),"春节前真实一次置办（手机单独扣现钱）")
	h.refresh()
	check(not h.visible and not B.unpack(city,w.day_night.date),"未到节日不会提前发餐")
	w.day_night.date=spring;h.refresh()
	check(h.visible and h.package.visible and h.stand.collision_layer==1,"春节实际年货箱出现")
	p.target=h.box_spot;p.global_position=Vector3(80,0,80);h.box_spot.use()
	check(city.spring_home.stage==1,"远程交互拒绝")
	check(await aim(h.box_spot) and city.spring_home.stage==2 and not h.package.visible and h.bowls[0].visible,"真实东院准星拆包上桌")
	var original_need:float=p.life.data.needs[1]
	for i in 3:
		check(await aim(h.food_spot) and city.spring_home.bites==i+1 and not h.bowls[i].visible,"实际吃掉第%d份"%[i+1])
	check(city.spring_home.stage==3 and p.life.data.needs[1]>=original_need and p.life.data.cash==100,"完成实际团圆餐，不凭空发压岁钱")
	h.eat();check(city.spring_home.bites==3 and not B.can_order(city,spring),"同年不能再吃再买")
	check(City.valid(city),"真实消费记录可保存")
	w.day_night.date=spring+3;h.refresh()
	check(not h.visible and h.stand.collision_layer==0,"节日结束移走年货桌，不堵院子")
	var legacy:Dictionary=City.START.duplicate(true);legacy.festival=1
	var r:=B.current(legacy,spring)
	check(r.stage==1 and not B.can_order(legacy,spring) and City.valid(legacy),"旧版已付款年货迁移，不重复收费")
	var partial:Dictionary=City.START.duplicate(true)
	check(B.order(partial,spring) and B.unpack(partial,spring) and B.eat(partial,spring),"另一份已拆餐实际吃一份")
	var future:=C.day_of(2028,C.SPRING[2028-1901])
	var expired:=B.current(partial,spring+3)
	check(expired.stage==4 and expired.bites==1 and City.valid(partial) and not B.eat(partial,spring+3),"过期旧餐记实际剩余，不假装吃完")
	check(B.can_order(partial,future) and not B.unpack(partial,future) and B.order(partial,future),"跨年不会免费再发三份新餐，需重新置办")
	print("东院春节实体 ",count," 项，失败 ",failures)
	quit(1 if failures else 0)
