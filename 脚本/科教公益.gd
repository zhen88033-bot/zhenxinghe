extends "res://脚本/单位.gd"
const D := preload("res://脚本/科教公益数据.gd")
const Art := preload("res://脚本/科教公益陈设.gd")
const Work := preload("res://脚本/科教公益活计.gd")
const Carry := preload("res://脚本/手上动作/搬.gd")
const NO_TRIAL := "等开放时段再来"
const PITCH := "来现场帮忙，按件记工钱，离开随时都行。"
var ASK := []
var id := 0
var ilm_lab_crew
var spec: Array
var inside := false
var lot_half := Vector2(4.5,4.8)
var lot_offset := Vector3(0,0,-1.6)
var spots: Array[Node3D] = []
var sample: Node3D
var equip: Node3D
var board: Label3D
var status: Label3D
var labels: Array[Label3D] = []
var cargo_at := Vector3(-2.65,.78,-1.2)
var carry := Carry.new()
var car: DriveVehicle
var drive_points := [Vector3(-7,0,-16),Vector3(9,0,-16),Vector3(3,0,-10)]
var markers := []
var helper: Node3D
var helper2: Node3D
var kids: Array[Node3D] = []
var flash: MeshInstance3D
var indicator: StandardMaterial3D
var delivered := 0.0
var tempo := 0.0
var hold_stride := 1.0
var active := false

class Shift extends "res://脚本/岗位.gd":
 func _refuse() -> String:
  for other in world.city.units:
   if other!=unit and other.post.trying: return "先结束当前试工"
  return super()

## 新的职业场所从现有规划里预留地块；确认四角全部在厂房地块内，不占马路或已落成单位。
static func parcel(city: City,target: Vector2,half: Vector2,used: Array) -> Dictionary:
 var chosen := {}
 var best := INF
 for q: Dictionary in city.places:
  if q.k!="厂房" or not q.has("gx") or q.has("quiet") or q.poly.size()<4 or q.n in used: continue
  var face := Transform3D(Basis(Vector3.UP,q.gyaw),Vector3(q.gx,0,q.gz))
  var room := face.translated_local(Vector3(0,0,-half.y-9))
  var fit := true
  for x in [-half.x,half.x]:
   for z in [-half.y,half.y]:
    var p := room*Vector3(x,0,z)
    if not Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),q.poly): fit = false
  if not fit: continue
  var taken := false
  for u in city.units:
   if Vector2(u.position.x,u.position.z).distance_to(Vector2(q.gx,q.gz))<170: taken = true
  if taken: continue
  var dist := target.distance_to(Vector2(q.gx,q.gz))
  if dist<best:
   best = dist
   chosen = q
 return chosen

static func settle(city: City) -> Array[Node3D]:
 var all: Array[Node3D] = []
 var used := []
 for i in D.SITES.size():
  var u = load("res://脚本/科教公益.gd").new()
  u.configure(i)
  match i:
   0:
    var campus := city.get_node("星河大学南校区")
    u.transform = campus.transform*campus.get_node("卓越楼内景").transform*Transform3D(Basis.IDENTITY,Vector3(10.0,.06,-2.2))
    u.inside = true
    u.gate = Vector3(0,0,1.0)
   2:
    u.transform = city.get_node("星河幼儿园").transform.translated_local(Vector3(7.9,.075,5.7))
    u.inside = true
   4:
    var campus := city.get_node("星河大学南校区")
    u.transform = campus.transform*campus.get_node("图书馆内景").transform*Transform3D(Basis.IDENTITY,Vector3(8.0,.06,-3.5))
    u.inside = true
   7:
    var best := INF
    for q in city.places:
     if q.k!="卫生站" or not q.has("gx"): continue
     var d := Vector2(3400,-1200).distance_to(Vector2(q.gx,q.gz))
     if d<best:
      best = d
      u.name = q.n+"登记室"
      u.transform = Transform3D(Basis(Vector3.UP,q.gyaw),Vector3(q.gx,.03,q.gz)).translated_local(Vector3(0,0,-3.3))
   9:
    # 在星华广场附近另设一间开放的志愿帐亭；不占广场核心地标和车队。
    var p := parcel(city,Vector2(-400,600),Vector2(9,9),used)
    if p.is_empty(): u.free(); continue
    used.append(p.n)
    u.transform = Transform3D(Basis(Vector3.UP,p.gyaw),Vector3(p.gx,.02,p.gz)).translated_local(Vector3(0,0,-14))
    u.name = "枕川公益献血服务亭"
   _:
    var targets := {1:Vector2(-550,-1900),3:Vector2(-600,4100),5:Vector2(5140,7260),6:Vector2(3400,-1200),8:Vector2(-1600,6500)}
    var h := Vector2(18,25) if i==5 else Vector2(8,9)
    var q := parcel(city,targets[i],h,used)
    if q.is_empty(): u.free(); continue
    used.append(q.n)
    u.transform = Transform3D(Basis(Vector3.UP,q.gyaw),Vector3(q.gx,.02,q.gz)).translated_local(Vector3(0,0,-15))
    if i==5:
     u.lot_half = Vector2(18,25)
     u.lot_offset = Vector3(0,0,-13)
    elif i==1:
     u.lot_half = Vector2(8,9)
     u.lot_offset = Vector3(0,0,-3)
  all.append(u)
 return all

func configure(i: int) -> void:
 id = i
 spec = D.row(i)
 name = spec[1]
 boss = spec[3]
 trade = "科教公益"
 post.free()
 post = Shift.new()
 shift = Vector2(7,20)
 gate = Vector3(0,0,2.5)
 ASK = ["想做%s？"%spec[2],"有经验就好。","看台上标签，先试试就行。","现场操作、自由离开，做完按件结钱。试一单？"]
 process_physics_priority = 5

func build() -> void:
 if not inside:
  if get_parent() is City: get_parent().clear_site(transform.translated_local(lot_offset),lot_half)
 add_child(Art.building(id,inside))
 if not inside: _word(String(name),Vector3(0,2.71,2.36),.25)
 else: _word(String(name),Vector3(0,2.12,-4.5),.17,DARK)
 board = _word("找"+boss+"试工",Vector3(0,1.95,-4.05),.13,DARK)
 status = _word("",Vector3(2.65,1.4,-1.49),.11,Color("ebf8c9"))
 status.outline_size = 5
 _word("工服",Vector3(3.6,1.4,1.17),.105)
 var locker := Spot.make(self,Vector3(3.6,.25,1.17),Vector3(.61,1.65,.14),"",post.locker)
 locker.words = post.locker_words
 _red_paper(Transform3D(Basis.from_scale(Vector3.ONE*.64),Vector3(-2.03,1.7,.85)),"招"+spec[2],"7:00 — 20:00\n满18岁 · 计件另付\n找"+boss+"试工")
 _chief(_person(id%2==0,spec[5],41,741+id),Vector3(-3.28,0,.16),PI)
 helper = _person(true,"护士" if id>=7 else "大学老师",68 if id==8 else (5 if id==2 else 27),851+id)
 helper.position = Vector3(3.2,0,-2.5)
 helper.pose(PI/2,0,0,false,false)
 if id==2 or id==9:
  helper2 = _person(false,"学生" if id==2 else "会计",5 if id==2 else 35,989+id)
  helper2.position = Vector3(-3.35,0,-2.5)
  helper2.pose(-PI/2,0,0,false,false)
 if id==2:
  kids = [helper,helper2]
  for j in 2:
   var kid := _person(j==0,"学生",5,1060+j)
   kid.position = Vector3(3.25 if j==0 else -3.25,0,-3.28)
   kid.pose(0,0,0,false,false)
   kids.append(kid)
 for j in 5:
  var at: Vector3 = D.STEPS[j]
  var y := .78 if j==0 else (.8 if j==1 else 1.23)
  var target := Spot.make(self,at+Vector3(0,y+.005,.10),Vector3(.80,.38,.68),"",use.bind(j))
  target.words = prompt.bind(j)
  spots.append(target)
  labels.append(_word(spec[7] if j==0 else spec[8] if j==1 else spec[9][j-2],at+Vector3(0,y+.04,.285),.10,Color("26363d")))
 equip = Art.equipment(id)
 add_child(equip)
 equip.position = D.STEPS[1]+Vector3.UP*.8
 # Separate small indicator responds to the manipulation (doesn't rotate the whole machine).
 flash = MeshInstance3D.new()
 var led := SphereMesh.new()
 led.radius = .026
 led.height = .035
 flash.mesh = led
 indicator = StandardMaterial3D.new()
 indicator.albedo_color = Color("3e5051")
 indicator.emission_enabled = true
 indicator.emission = Color("3e5051")
 indicator.emission_energy_multiplier = .12
 flash.material_override = indicator
 equip.add_child(flash)
 flash.position = Vector3(.20,.14,.16)
 add_child(carry)
 carry.build()
 carry.hold = Vector3(0,-.64,.66)
 carry.grip = .12
 carry.lift = .03
 var l := _lamp(Vector3(0,2.7,-2.7),8,1.4)
 l.light_color = Color("fff0d3") if id in [2,4,6,8] else Color("e5f5ff")
 _place_name(Vector2(4.2,5.0))
 # Areas bearing the site name are placed in actual world, not separate scenes.
 if id==5: build_track()
 if id==1: build_sky()
 prepare(0)
 reset_props()

func build_sky() -> void:
 var s := Shaper.quick()
 Art.b(s,Vector3(5.5,.06,-2.5),Vector3(3,.12,3),Color("9faba0"),Shaper.CONCRETE,true)
 for x in [-.38,.38]:
  Art.tube(s,Vector3(5.5,1.44,-2.5),Vector3(5.5+x,.12,-2.8),.025,STEEL)
 Art.tube(s,Vector3(5.5,1.44,-2.5),Vector3(5.5,.12,-2.0),.025,STEEL)
 Art.tube(s,Vector3(5.5,1.44,-2.5),Vector3(5.5,2.05,-3.28),.10,Color("e5ebed"))
 Art.tube(s,Vector3(5.5,1.93,-3.13),Vector3(5.5,2.06,-3.32),.115,DARK)
 _done(s,"望远镜观测支架")
 Spot.make(self,Vector3(5.5,1.35,-2.5),Vector3(.7,.72,.7),"望向真实天空 · 读取太阳高度",func():
  # 一次主动观测转向，玩家可立刻继续走、转视角，不锁定。
  player.look_to(player.facing(),.56)
  post.say("望远镜观测：太阳高度 %.1f°；夜晚可自行仰望星空"%world.day_night.sun_height))

func build_track() -> void:
 var s := Shaper.quick()
 Art.b(s,Vector3(0,-.025,-13),Vector3(34,.095,29),Color("777f80"),Shaper.SLAB,true)
 for x in [-16.5,16.5]: Art.b(s,Vector3(x,.03,-13),Vector3(.09,.018,27),WHITE)
 for j in drive_points.size():
  var p: Vector3 = drive_points[j]
  for x in [-2.5,2.5]: Art.b(s,p+Vector3(x,.05,0),Vector3(.075,.018,2.75),Color("f1e3a2"))
  for z in [-1.375,1.375]: Art.b(s,p+Vector3(0,.05,z),Vector3(5,.018,.075),WHITE)
  for x in [-2.6,2.6]:
   s.tube(p+Vector3(x,.06,1.5),p+Vector3(x,.52,1.5),.17,.045,12,Shaper.PAINT,Color("de8c42"),true)
   s.tube(p+Vector3(x,.28,1.5),p+Vector3(x,.34,1.5),.105,.09,12,Shaper.PAINT,WHITE)
  markers.append(_word("%s · 停稳"%["一号","二号","三号"][j],p+Vector3(0,.06,1.8),.22,WHITE))
 _done(s,"封闭驾校练习场")
 # Two walk-through openings remain; no barriers lock the player or vehicle in.
 for x in [-17,17]:
  var w := Shaper.quick()
  Art.b(w,Vector3(x,.35,-14),Vector3(.2,.7,27),Color("adb3b2"),Shaper.CONCRETE,true)
  _done(w,"场地侧护栏")

func link(travel: Travel,owner_hud) -> void:
 link_post(spec[2],travel,owner_hud)
 if id<=1: _ilm_link()
 carry.player = player
 if id==5:
  car = preload("res://脚本/街车驾驶.gd").of("轿车",Color("e9e6d5"),Color("d4aa45"),38)
  car.name = "青途教练车"
  car.transform = transform.translated_local(Vector3(-13,.10,-9))
  travel.city.add_child.call_deferred(car)
  _car_ready.call_deferred()

func _car_ready() -> void:
 if not is_instance_valid(car) or not car.is_inside_tree(): return
 car.max_speed = 7
 car.back_speed = 2.2
 car.set_terrain(world.get_node("../村子/地面/碰撞"),world.wild.get_node("碰撞"),world.wild.get_node("公路碰撞"))
 for j in [-1,1]:
  var l := _word("青途教练车",Vector3.ZERO,.14,DARK,PI/2 if j>0 else -PI/2)
  l.reparent(car.get_node("车架"))
  l.position = Vector3(0,.86,j*.92)

func geared(on: bool) -> void:
 if not on and board:
  delivered = 0
  reset_props()
func trial(): return make_piece(0) if boss_in() else null
func next_piece(): return make_piece(post.row().count) if boss_in() else null
func make_piece(n: int):
 if ilm_lab_crew: ilm_lab_crew.cancel()
 var w := Work.new()
 w.setup(id,n,post.today())
 return w

func prepare(n: int) -> void:
 if is_instance_valid(sample):
  sample.free()
 sample = Art.sample(id,n)
 add_child(sample)
 sample.position = cargo_at
 _word(spec[9][n],Vector3(0,.13,.17),.10,WHITE,0,sample).outline_size = 6
 sample.visible = id!=5
 delivered = 0
 if id==2:
  for j in kids.size(): kids[j].visible = j<2+n
 status.text = "等待操作"
 equip.rotation = Vector3.ZERO
 for j in 3: labels[j+2].modulate = DARK

func prompt(i: int) -> String:
 if not post.piece: return ""
 if id==5: return post.piece.step() if i==0 else ""
 if i==0 and post.piece.index==0: return spec[10]
 if i==1 and post.piece.index==1: return spec[11]+"（按住 E）"
 if i>=2 and post.piece.index==2: return "放到 "+spec[9][i-2]
 return ""

func use(i: int) -> void:
 if post.piece: post.piece.use(i)

func pick() -> void:
 hold_stride = player.stride
 carry.take(sample,func(): return "放下"+spec[7],drop_sample,drop_sample,player.stride)
 spots[0].collision_layer = 0

func drop_sample() -> void:
 return_sample()
 if post.piece: post.piece.dropped()

func return_sample() -> void:
 if carry.thing:
  var owned := player.spare==carry
  var stride: float = player.stride
  carry.free_hands()
  player.stride = hold_stride if owned else stride
 if is_instance_valid(sample):
  sample.position = cargo_at
  sample.rotation = Vector3.ZERO
 if not spots.is_empty(): spots[0].collision_layer = 2

func deliver() -> void:
 return_sample()
 var j: int = post.piece.variant
 sample.position = D.STEPS[j+2]+Vector3.UP*1.28
 if id==4:
  sample.rotation.x = PI/2
  sample.position += Vector3(.28,.12,0)
 labels[j+2].modulate = Color("39844c")
 delivered = 2.8

func reset_props() -> void:
 # A completed delivery stays visibly on the actual destination for a moment.
 # Early abandon/reset never leaves an item in a hand.
 if carry.thing or delivered<=0:
  return_sample()
  delivered = 0
 _held = null
 if equip: equip.rotation = Vector3.ZERO
 if board: board.text = "已交付 · 可以自由离开" if delivered>0 else "找"+boss+"接活 · 随时离开"
 if status: status.text = "交付登记完成" if delivered>0 else "等待操作"
 if indicator:
  indicator.emission_energy_multiplier = .1
 if delivered<=0:
  for j in 3:
   if labels.size()>j+2: labels[j+2].modulate = DARK

func refresh() -> void:
 var w = post.piece
 if not w: return
 board.text = "下车结束练习" if id==5 and w.index==3 else w.step()
 if id==5:
  for j in markers.size(): markers[j].modulate = Color("e8b650") if j==w.index else WHITE
  return
 if w.index==0:
  status.text = "等待操作"
 elif w.index==1:
  status.text = "将手中实物对照"
 else:
  var answer: String = spec[9][w.variant]
  match id:
   0: status.text = "模拟色样 "+answer+"（无试剂）"
   1: status.text = w.readout+"\n"+answer
   2: status.text = "%s组 · %d人"%[answer,2+w.variant]
   3: status.text = "模型槽 "+answer
   4: status.text = "书脊类别 "+answer
   6: status.text = ["2 + 2 = ?","3 + 3 = ?","4 + 4 = ?"][w.variant]
   7: status.text = "虚构档案编号 "+answer
   8: status.text = "本轮同伴选择 "+answer
   9: status.text = "等候服务组 "+answer
   _: status.text = answer
 equip.rotation = Vector3.ZERO
 if indicator:
  indicator.emission = Color("84ce84") if w.index==2 else Color("427b9b")
  indicator.albedo_color = indicator.emission
  indicator.emission_energy_multiplier = 1.0 if w.index==2 else .16

func progress(r: float) -> void:
 if not post.piece: return
 if r<=0:
  equip.rotation = Vector3.ZERO
  status.text = "将手中实物对照"
  return
 if id in [1,3,8]: equip.rotation.y = sin(r*PI*2)*.08
 if indicator:
  indicator.albedo_color = Color("91d4bf")
  indicator.emission = indicator.albedo_color
  indicator.emission_energy_multiplier = .18+.8*sin(r*PI)
 status.text = "实物核对 %d%%"%int(r*100)

func _physics_process(dt: float) -> void:
 if not world or not board: return
 if delivered>0:
  delivered -= dt
  if delivered<=0 and not post.piece: reset_props()
 tempo -= dt
 if tempo<=0:
  tempo = .2
  var distance := global_position.distance_to(player.global_position)
  active = world.in_city and distance<42
  # 不隐藏建筑和地名；只休眠人物、照明。玩家离场马上归还手上道具。
  if not active or not boss_in():
   if post.duty: post.leave("已离开现场，未完成的交给同事")
   elif post.trying: post._abandon()
  if is_instance_valid(car) and car.is_inside_tree() and not car.rider and distance>90 and car.position.distance_to(car.initial_transform.origin)>2:
   car.park(car.initial_transform)
  chief.actor.visible = active and boss_in()
  chief.actor.get_meta("spot").collision_layer = 2 if chief.actor.visible else 0
  helper.visible = active and boss_in()
  if helper2: helper2.visible = helper.visible
  if id==2:
   var count: int = 2+post.piece.variant if post.piece else 2
   for j in kids.size(): kids[j].visible = active and boss_in() and j<count
  for l in _lamps: l.visible = active
  if active: post.remind()
 if ilm_lab_crew: ilm_lab_crew.tick(dt,active)
 if not active: return
 _tick_chief(dt)
 if helper.visible:
  helper.pose(PI/2,0,0,false,false,false,false,false,Vector3.ZERO)
  if post.piece and id==8 and post.piece.index==2: helper.reach(0,Vector3(.15,1.05,-.35))

func _notification(what: int) -> void:
 if what==NOTIFICATION_PREDELETE:
  if is_instance_valid(_cash) and not _cash.is_inside_tree() and not _cash.get_parent(): _cash.free()

# M2/M3 检测、气象辅助同事；其他科教公益站使用自己的流程。
func _ilm_link() -> void:
 ilm_lab_crew = preload("res://脚本/ILM同事.gd").new()
 ilm_lab_crew.setup(self,"lab")
