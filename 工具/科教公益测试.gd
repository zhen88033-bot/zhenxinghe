extends SceneTree
## DREAM_TEST=1 --headless --fixed-fps 60 --script res://工具/科教公益测试.gd
## 实拍：DREAM_TEST=1 --windowed --resolution 1280x720 --script res://工具/科教公益测试.gd -- 实拍 <目录>
const Book := preload("res://脚本/行业账.gd")
var ui
var p: Player
var failures := 0
var passed := 0
var output := ""
var reachable := {}
const CELL := .35
func _initialize() -> void: run.call_deferred()
func frames(n: int) -> void:
 for j in n: await physics_frame
func check(ok: bool,s: String) -> void:
 if ok: passed+=1; print("通过 ",s)
 else: failures+=1; print("失败 ",s)
func aim(at: Vector3) -> void:
 var v := (at-p.eye()).normalized()
 p.look_to(atan2(-v.x,-v.z),asin(v.y))
func access_grid(u) -> Dictionary:
 var space := p.get_world_3d().direct_space_state
 var query := PhysicsShapeQueryParameters3D.new()
 var capsule := CapsuleShape3D.new()
 capsule.radius = .25
 capsule.height = 1.75
 query.shape = capsule
 query.collision_mask = 1
 query.exclude = [p.get_rid()]
 var crossed := {}
 var queue: Array[Vector2i] = []
 var begin := Vector2i(Vector2(u.gate.x,u.gate.z)/CELL)
 queue.append(begin)
 crossed[begin] = true
 var inspected := {begin:true}
 var fit := func(v: Vector2) -> bool:
  var foot: Vector3 = u.to_global(Vector3(v.x*CELL,.13,v.y*CELL))
  query.transform = Transform3D(Basis.IDENTITY,foot+Vector3.UP*.875)
  return space.intersect_shape(query,1).is_empty()
 if not fit.call(Vector2(begin)):
  return {}
 var cursor := 0
 while cursor<queue.size():
  var at := queue[cursor]
  cursor+=1
  for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
   var a: Vector2i = at+offset
   if inspected.has(a) or absf(a.x*CELL)>4.3 or a.y*CELL<-5.4 or a.y*CELL>3.5: continue
   inspected[a] = true
   if not fit.call(Vector2(a)) or not fit.call((Vector2(a)+Vector2(at))/2): continue
   crossed[a] = true
   queue.append(a)
 return crossed

func stand(u,spot) -> Vector3:
 var center: Vector3 = spot.global_position+Vector3.UP*.19
 var space := p.get_world_3d().direct_space_state
 var query := PhysicsShapeQueryParameters3D.new()
 var capsule := CapsuleShape3D.new()
 capsule.radius = .25
 capsule.height = 1.75
 query.shape = capsule
 query.collision_mask = 1
 query.exclude = [p.get_rid()]
 # actual capsule clearance + line of sight to 2.7m world interaction.
 for angle in [0.,.65,-.65,1.3,-1.3,PI/2,-PI/2,PI]:
  for r in [1.15,1.45,1.85,2.2]:
   var at: Vector3 = spot.global_position+u.global_basis.z.rotated(Vector3.UP,angle)*r
   at.y = u.global_position.y+.13
   query.transform = Transform3D(Basis.IDENTITY,at+Vector3.UP*.875)
   if not space.intersect_shape(query,1).is_empty(): continue
   var local: Vector3 = u.to_local(at)
   var cell := Vector2i((Vector2(local.x,local.z)/CELL).round())
   if not reachable.has(cell): continue
   var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*1.65,center,3,[p.get_rid()])
   var result := space.intersect_ray(ray)
   if result.get("collider")==spot: return at
 return Vector3.INF
func approach(u,spot) -> bool:
 var at: Vector3 = stand(u,spot)
 if at==Vector3.INF: return false
 p.global_position = at
 p.velocity = Vector3.ZERO
 await frames(7)
 aim(spot.global_position+Vector3.UP*.19)
 await frames(3)
 return p.target==spot
func run() -> void:
 if not OS.has_environment("DREAM_TEST"): quit(2); return
 if "实拍" in OS.get_cmdline_user_args():
  if DisplayServer.get_name()=="headless":
   push_error("实拍必须在有图形显示的窗口运行"); quit(2); return
  var args := OS.get_cmdline_user_args()
  if args.size()<2: quit(2); return
  output = args[1]
  DirAccess.make_dir_recursive_absolute(output)
 change_scene_to_file("res://场景/主场景.tscn")
 await scene_changed
 await frames(3)
 ui = current_scene.get_node("界面")
 p = ui.player
 ui.day_night.running = false
 ui.day_night.hour = 11
 ui.travel.arrange(true)
 p.flying = false
 p.can_drive = true
 await frames(25)
 var units = ui.travel.city.units.filter(func(u): return u.trade=="科教公益")
 check(units.size()==10,"真实场景十处上线")
 for u in units:
  print("地点 ",u.spec[0]," ",u.name," ",u.position)
  p.global_position = u.to_global(u.gate+Vector3.UP*.22)
  p.velocity = Vector3.ZERO
  await frames(45)
  check(u.active and u.chief.actor.visible,"%s 营业可达"%u.spec[0])
  check(ui.atlas.places.has(String(u.name)),"%s 地图"%u.spec[0])
  if output!="":
   p.global_position = u.to_global(u.gate+Vector3.UP*.24)
   aim(u.to_global(Vector3(0,1.05,-3.1)))
   await frames(10)
   for j in 3: await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png(output.path_join(u.spec[0]+"-场所.png"))
   if u.id in [1,5]:
    p.global_position = u.to_global(Vector3(11,.23,-8) if u.id==5 else Vector3(7,.23,.6))
    aim(u.to_global(Vector3(-4,.8,-13) if u.id==5 else Vector3(5.5,1.63,-2.5)))
    await frames(10)
    for j in 3: await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(output.path_join(u.spec[0]+"-设施.png"))
   continue
  u.post._try()
  check(u.post.trying and u.post.piece!=null,"%s 接到现场活"%u.spec[0])
  if not u.post.piece: continue
  if u.id==5:
   var w = u.post.piece
   check(is_instance_valid(u.car) and u.car.is_inside_tree(),"真实可驾驶教练车")
   if not is_instance_valid(u.car): continue
   p.global_position = u.car.global_position+Vector3(0,0,1.7)
   await frames(5)
   u.car.mount(p,false)
   await frames(5)
   for j in 3:
    u.car.global_position = u.to_global(u.drive_points[j])
    u.car.global_basis = u.global_basis
    u.car.speed = .8 if j<2 else -.8
    w.tick(.2)
    u.car.speed = 0
    w.tick(.2)
    check(w.index==j+1,"实车停线%d"%j)
   u.car.release()
   w.tick(.1)
   check(u.post.piece==null and u.post.row().on,"教练车下车完成")
  else:
   var w = u.post.piece
   reachable = access_grid(u)
   check(reachable.size()>60,"%s 入口连续通行网格 %d"%[u.spec[0],reachable.size()])
   var ok := await approach(u,u.spots[0])
   check(ok,"%s 源实物准星"%u.spec[0])
   if not ok: u.post._abandon(); continue
   p.target.use()
   check(p.spare==u.carry and u.carry.thing==u.sample,"%s 手持"%u.spec[0])
   ok = await approach(u,u.spots[1])
   check(ok,"%s 操作台准星"%u.spec[0])
   if not ok: u.post._abandon(); continue
   p.touch_keys[KEY_E]=1.0
   p.target.use()
   w.tick(1.5)
   p.touch_keys.erase(KEY_E)
   check(w.index==2,"%s 核对完成"%u.spec[0])
   var bad = u.spots[(w.variant+1)%3+2]
   ok = await approach(u,bad)
   check(ok,"%s 错格可达"%u.spec[0])
   if ok: p.target.use()
   check(u.post.piece==w,"%s 错格不计薪"%u.spec[0])
   var right = u.spots[w.variant+2]
   ok = await approach(u,right)
   check(ok,"%s 正格准星"%u.spec[0])
   if ok: p.target.use()
   check(u.post.piece==null and u.post.row().on and u.post.row().owed>0,"%s 实物送达录用"%u.spec[0])
   if u.post.piece: u.post._abandon()
  check(Book.valid(p.life.data.trade),"档案校验 "+u.spec[0])
  u.post.reset()
 if output!="": print("实际图形帧已保存到 ",output)
 print("科教公益完整测试 ",passed," 通过 ",failures," 失败")
 quit(1 if failures else 0)
