extends Node3D
## 农场里一片地方的底子：菜地、大棚、羊圈、牧场、苗圃、鱼塘都从这儿来。管事的人怎么坐班、怎么走路，按得动的地方怎么摆。
## 各片自己写 build（搭东西）、staff（谁在这儿）、tick（跟前有人时每步推进）、refresh（读档、过夜后照账重摆）。
const Career := preload("res://脚本/人生职业账.gd")
const Dress := preload("res://脚本/农场陈设.gd")
const Carry := preload("res://脚本/搬货.gd")
const Book := preload("res://脚本/农场账.gd")
const Art := preload("res://脚本/农场造型.gd")
const Actor := preload("res://脚本/旅人.gd")
const Looks := preload("res://脚本/父母造型.gd")

class Person:
	var title := ""
	var actor: Node3D
	var at := Vector3.ZERO
	var home := Vector3.ZERO
	var yaw := 0.0
	var face := 0.0        # 没人理时朝哪边
	var phase := 0.0
	var speed := 0.0
	var handle: StaticBody3D
	var words := Callable()
	var act := Callable()
	var idle := Callable()  # 手里忙什么，收 (人, 秒)
	var shift := Vector2(5.5,20.0)
	var here := Callable()  # 今天来不来，不给就天天来
	var look := {}
	var made := {}
	var task := -1
	var paying := 0.0
	func present() -> bool: return actor!=null and actor.visible

var farm                   # 农场.gd
var player: Player
var reach := 32.0          # 人离这片中间多远算到了跟前
var near := false          # 这会儿人在不在跟前
var people: Array[Person] = []

func build() -> void: pass
func staff() -> void: pass
func tick(_dt: float) -> void: pass
func refresh() -> void: pass
## 过了多少个钟头
func pass_time(_hours: float) -> void: pass
## 人走远了，收拾没干完的
func leave() -> void: pass

func book() -> Dictionary: return farm.book()
func today() -> Dictionary: return farm.today()
func mine() -> Vector3: return to_local(player.global_position)

func put(s: Shaper, title: String, far := 0.0, shadow := true) -> MeshInstance3D:
	var m := s.build(title)
	m.visibility_range_end = far
	if not shadow: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m

func spot(at: Vector3, extent: Vector3, words: Callable, act: Callable, parent: Node3D = self) -> StaticBody3D:
	return Carry.handle(parent,at,extent,func() -> String: return words.call() if farm.ready_hands() else "",act)

func sign_(words: String, at: Vector3, h: float, tint := Color("f4ecd8"), yaw := 0.0, far := 60.0) -> Label3D:
	var l := Carry.text(self,words,at,h,tint,yaw,far)
	l.outline_size = 9            # 同色描一圈，字就粗了，远处认得出
	l.outline_modulate = tint
	return l

## 挂在墙上的招牌：底板加字
func plaque(words: String, at: Vector3, h: float, w: float, back: Color, tint := Color("fff2d0"), yaw := 0.0, far := 80.0) -> void:
	var m := Art.show(Art.kept(["招牌",w,h,back],func(s: Shaper) -> void:
		s.box(-w/2-0.05,-h*0.85-0.05,-0.05,w/2+0.05,h*0.85+0.05,-0.02,Shaper.WOOD,Color("6a4a30"))
		s.box(-w/2,-h*0.85,-0.02,w/2,h*0.85,0.0,Shaper.PAINT,back)),far+20)
	add_child(m)
	m.position = at
	m.rotation.y = yaw
	sign_(words,at+Basis(Vector3.UP,yaw)*Vector3(0,0,0.012),h,tint,yaw,far)

func person(title: String, woman: bool, job: String, age: int, at: Vector3, face: float, words: Callable, act: Callable) -> Person:
	var q := Person.new()
	q.title = title
	q.at = at
	q.home = at
	q.yaw = face
	q.face = face
	q.words = words
	q.act = act
	q.look = Looks.look(int(woman),job,1,hash(title)%4,age,hash(title)%100000)
	people.append(q)
	return q

## 衣裳在别的线程里做，做好了人才出来，不卡
func _dress(q: Person) -> void:
	if q.task<0:
		var look := q.look
		var made := q.made
		q.task = WorkerThreadPool.add_task(func() -> void: made.merge(Actor.tailor_data(look)),false,"农场衣裳")
		return
	if not WorkerThreadPool.is_task_completed(q.task): return
	WorkerThreadPool.wait_for_task_completion(q.task)
	q.task = -1
	var a := Actor.new()
	a.gear = false
	a.look = q.look
	a.long_hair = q.look.woman
	a.prepared = q.made
	a.name = q.title
	add_child(a)
	a.scale = Vector3.ONE*q.look.height
	q.actor = a
	q.handle = spot(Vector3(0,0.2,0),Vector3(0.7,1.6,0.7),q.words,q.act,a)
	pose(q)

func _exit_tree() -> void:
	for q in people:
		if q.task>=0: WorkerThreadPool.wait_for_task_completion(q.task)
		q.task = -1

## 每步叫：人到了跟前才请出来
func tick_people(dt: float) -> void:
	var h: float = farm.day.hour
	for q in people:
		if not q.actor:
			_dress(q)
			continue
		var on: bool = h>=q.shift.x and h<q.shift.y and (not q.here.is_valid() or q.here.call())
		if q.actor.visible!=on:
			q.actor.visible = on
			q.handle.collision_layer = 2 if on else 0
		if not on: continue
		if q.speed>0: continue     # 正走着，走路的那段自己摆姿势
		var to := mine()-q.at
		var near := Vector2(to.x,to.z).length()<4.0
		q.yaw = lerp_angle(q.yaw,atan2(-to.x,-to.z) if near else q.face,1-exp(-dt*5))
		pose(q)
		if q.paying>0:
			q.paying -= dt
			q.actor.reach(1,Vector3(0.08,1.1,-0.5))
		elif not near and q.idle.is_valid(): q.idle.call(q,farm.clock)

func pose(q: Person) -> void:
	q.actor.position = q.at
	q.actor.pose(q.yaw,0,q.phase,false,false,false,false,false,Vector3(0,0,-q.speed))

## 走一步，到了返回 true
func walk(q: Person, to: Vector3, pace: float, dt: float) -> bool:
	if not q.actor: return false
	var d := Vector2(to.x-q.at.x,to.z-q.at.z)
	if d.length()<0.1:
		q.speed = 0
		return true
	q.speed = pace
	var step := d.limit_length(pace*dt)
	q.at += Vector3(step.x,0,step.y)
	q.at.y = lerpf(q.at.y,to.y,minf(1,dt*6))
	q.yaw = lerp_angle(q.yaw,atan2(-d.x,-d.y),1-exp(-dt*8))
	q.phase += dt*pace*2.9/q.actor.scale.y
	pose(q)
	return false

## 管事的跟你说话；欠着工钱就先结
func boss_words(who: String, else_ := "") -> String:
	var owed: int = book().owed.get(who,0)
	return "领工钱 ¥%d"%owed if owed>0 else (else_ if else_ else "跟%s说话"%who)

## 结清返回 true
func settle(q: Person) -> bool:
	var owed: int = book().owed.get(q.title,0)
	if owed<=0: return false
	book().owed[q.title] = 0
	farm.earn(owed)
	Career.paid(player.life,farm.NAME+"·"+q.title,farm.day.date,owed)
	q.paying = 2.4
	farm.say("%s：拿好，¥%d，你点点"%[q.title,owed],4)
	return true

## 班组独立保养公共设施和动物，不动玩家租来的地与私人菜园。
func coop_need() -> bool: return false
func coop_perform(_assisted: bool) -> bool: return false
func coop_path(path: Array) -> Array: return path.duplicate()
