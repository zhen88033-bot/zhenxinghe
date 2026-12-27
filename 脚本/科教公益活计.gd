extends "res://脚本/活计.gd"
var index := 0
var variant := 0
var elapsed := 0.0
var readout := ""
var reversed := false
var moved := false

func setup(i: int,n: int,day: int) -> void:
 var q := preload("res://脚本/科教公益数据.gd").row(i)
 variant = posmod(n+day+i,3)
 title = q[6]
 minutes = 2.0 if i==5 else .75
 brief = "到现场操作 · "+q[10]

func begin() -> void:
 post.unit.prepare(variant)
 if post.unit.id==1:
  var day: DayNight = post.world.day_night
  variant = 2 if day.climate.w>.12 else (1 if day.weather_mode in [3,4,6] else 0)
  post.unit.prepare(variant)
  readout = "%s | 太阳高度 %.1f° | 风 %.2f | 积雪 %.2f"%[day.weather,day.sun_height,day.climate.x,day.climate.w]
 post.unit.refresh()

func step() -> String:
 var u = post.unit
 if u.id==5:
  return ["上教练车，低速开到一号停车线","低速开到二号交通锥标线，停稳","倒车进入三号车位，停稳再下车"][mini(index,2)]
 if index==0: return u.spec[10]
 if index==1: return u.spec[11]
 return u.spec[12]+" · "+u.spec[9][variant]

func use(i: int) -> void:
 var u = post.unit
 if u.id==5:
  if i==0: post.say(step())
  return
 if i==0:
  if index!=0: return post.say(step())
  if u.hands_full() or post.player.riding or post.player.flying: return
  u.pick()
  index = 1
  u.refresh()
 elif i==1:
  if index!=1 or not u.carry.thing: return post.say(step())
  u._held = u.spots[1]
 elif index==2 and u.carry.thing:
  if i!=variant+2: return post.say("与实物标签不一致，请看台上记录再放")
  u.deliver()
  finish()
 else: post.say(step())

func tick(dt: float) -> void:
 var u = post.unit
 if u.id==5:
  var car = u.car
  if not is_instance_valid(car): return
  if post.player.riding!=car:
   if index==3 and not car.rider: finish()
   return
  if absf(car.speed)>.5: moved = true
  if index==2 and car.speed<-.4: reversed = true
  if index>=3: return
  var at: Vector3 = u.to_local(car.global_position)
  var goal: Vector3 = u.drive_points[index]
  if moved and absf(car.speed)<.35 and Vector2(at.x-goal.x,at.z-goal.z).length()<1.5:
   if index==2:
    if not reversed or absf(car.global_basis.x.dot(u.global_basis.x))<.95: return
   index += 1
   moved = false
   u.refresh()
  return
 if index!=1: return
 if not u.holding(u.spots[1]):
  elapsed = 0
  u.progress(0)
  return
 elapsed += dt
 u.progress(minf(1,elapsed/1.25))
 if elapsed>=1.25:
  u._held = null
  elapsed = 0
  index = 2
  u.refresh()

func dropped() -> void:
 index = 0
 elapsed = 0
 reversed = false
 moved = false
 post.unit.refresh()

func clear() -> void: post.unit.reset_props()
