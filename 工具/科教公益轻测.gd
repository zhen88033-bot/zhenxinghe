extends SceneTree
const Unit := preload("res://脚本/科教公益.gd")
const Data := preload("res://脚本/科教公益数据.gd")
const Book := preload("res://脚本/行业账.gd")
class Hud:
 var atlas := {"places":{},"_city":Vector2.ZERO}
 var asks := {"visible":false,"who":""}
 func say(_s: String,_sec := 0.0) -> void: pass
var pass_count := 0
var fails := 0
var p: Player
var travel: Travel
var day: DayNight
var ui := Hud.new()
func _initialize() -> void:
 run.call_deferred()
func check(ok: bool,s: String) -> void:
 if ok: pass_count+=1; print("通过 ",s)
 else: fails+=1; print("失败 ",s)
func run() -> void:
 if not OS.has_environment("DREAM_TEST"): quit(2); return
 p = load("res://场景/玩家.tscn").instantiate()
 root.add_child(p)
 p.set_physics_process(false)
 p.life.data.enabled = false
 p.can_drive = true
 day = DayNight.new()
 day.hour = 11
 day.running = false
 travel = Travel.new()
 travel.player = p
 travel.day_night = day
 travel.in_city = true
 check(Book.valid({}),"老档")
 for i in Data.SITES.size():
  var u = Unit.new()
  u.configure(i)
  u.inside = i in [0,2,4]
  root.add_child(u)
  u.build()
  u.link_post(u.spec[2],travel,ui)
  u.carry.player = p
  u.set_physics_process(false)
  u.post.set_physics_process(false)
  p.position = Vector3(0,.15,.2)
  check(u.spots.size()==5 and u.equip.mesh!=null,"%s 实物场所"%u.spec[0])
  check(u.post.info().trade==u.spec[0],"%s 工种"%u.spec[0])
  if i==5:
   u.car = preload("res://脚本/街车驾驶.gd").of("轿车")
   root.add_child(u.car)
   u.car.set_physics_process(false)
   u.post._start(u.make_piece(0))
   var w = u.post.piece
   p.riding = u.car
   u.car.global_position = u.to_global(u.drive_points[1])
   w.tick(1)
   check(w.index==0,"驾校错序不计")
   for j in 3:
    u.car.global_position = u.to_global(u.drive_points[j])
    u.car.global_basis = u.global_basis
    u.car.speed = 1 if j<2 else -.8
    w.tick(.5)
    u.car.speed = 0
    w.tick(.5)
    check(w.index==j+1,"停车标线%d"%j)
   p.riding = null
   w.tick(1)
   check(u.post.piece==null and u.post.row().count==1,"下车结算")
   u.car.free()
  else:
   u.post._start(u.make_piece(0))
   var w = u.post.piece
   var other := Node3D.new()
   root.add_child(other)
   p.spare = other
   u.use(0)
   check(w.index==0 and p.spare==other,"不覆盖他物 "+u.spec[0])
   p.spare = null
   other.free()
   p.stride = .93
   u.use(0)
   check(p.spare==u.carry and u.carry.thing==u.sample and w.index==1,"真实拿物 "+u.spec[0])
   var before: Vector3 = u.sample.global_position
   p.position+=Vector3(1,0,1)
   u.carry._physics_process(.1)
   check(u.sample.global_position.distance_to(before)>.8,"手物跟随 "+u.spec[0])
   u.carry.use()
   check(w.index==0 and p.spare==null and is_equal_approx(p.stride,.93),"放回重试 "+u.spec[0])
   u.use(0)
   p.target = u.spots[1]
   p.touch_keys[KEY_E]=1.0
   u.use(1)
   w.tick(.5)
   p.touch_keys.erase(KEY_E)
   w.tick(.5)
   check(w.index==1 and w.elapsed==0,"松手复位 "+u.spec[0])
   p.touch_keys[KEY_E]=1.0
   u.use(1)
   w.tick(1.5)
   p.touch_keys.erase(KEY_E)
   check(w.index==2,"实物核对 "+u.spec[0])
   u.use((w.variant+1)%3+2)
   check(w.index==2 and p.spare==u.carry,"错格拦截 "+u.spec[0])
   u.use(w.variant+2)
   check(u.post.piece==null and p.spare==null and u.post.row().count==1 and u.post.row().owed>0,"正确送达计薪 "+u.spec[0])
   u.post._start(u.make_piece(1))
   u.use(0)
   var wage: int = u.post.row().owed
   u.post.reset()
   check(p.spare==null and u.post.piece==null and wage==u.post.row().owed,"读档/离开归还不计薪 "+u.spec[0])
  u.free()
  await process_frame
 check(Book.valid(p.life.data.trade),"十类存档校验")
 p.free()
 day.free()
 travel.free()
 print("科教公益轻测 ",pass_count," 通过 ",fails," 失败")
 quit(1 if fails else 0)
