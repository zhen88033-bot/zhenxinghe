extends "res://脚本/幼儿道具.gd"
## 躺在原来的小床休息；时间只在躺着时加速，不占用移动输入。
var resting := false
var elapsed := 0.0
var today := -1
var collected := 0
var quilt := Node3D.new()
var stars := []
var caption: Label3D
var anchor: Vector3
var pillow := Node3D.new()

func setup(g) -> void:
	kg = g
	life = g.life
	position = kg._bed(0)
	add_child(pillow)
	pillow.position = Vector3(0,.4,.68)
	add_child(quilt)
	quilt.position = Vector3(0,.12,-.22)
	box(quilt,Vector3.ZERO,Vector3(.77,.16,1.17),"549daa")
	box(quilt,Vector3(0,.06,.44),Vector3(.78,.13,.19),"ffebbd")
	for i in 5:
		box(quilt,Vector3((i-2)*.15,.082,-.11),Vector3(.063,.008,.91),"73b9b6")
		tag(quilt,Vector3((i-2)*.14,.094,.17),"★",.09).rotation.x = -PI/2
	caption = tag(self,Vector3(0,.76,-.91),"",.085)
	caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	for i in 3:
		var at := Vector3((i-1)*.36,.42,-.72)
		var star := tag(self,at,"★",.21)
		star.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		star.modulate = Color("ffda72")
		stars.append(star)
		item(star,Vector3.ZERO,Vector3.ONE*.26,"摘一颗梦星",catch_star.bind(i))
	enable(false)

func toggle() -> void:
	if resting:
		wake()
		return
	if today!=life.day.date:
		today = life.day.date
		collected = 0
		elapsed = 0
	var p: Player = life.player
	resting = true
	anchor = to_global(Vector3(0,.06,.59))
	p.global_position = anchor
	p.pillow_view = pillow
	p.look_to(kg.global_rotation.y,.09)
	enable(true)
	for i in 3:
		stars[i].visible = not (collected & (1<<i))
		spots[i].collision_layer = 2 if stars[i].visible else 0
	kg.bed_spot.label = "掀开被子起身"
	say("盖上被子，慢慢呼吸。伸手摘梦星，移动就能起身。")
	Foley.play(quilt,Foley.CLOTH)

func catch_star(i: int) -> void:
	if not resting or not stars[i].visible: return
	collected |= 1<<i
	stars[i].hide()
	spots[i].collision_layer = 0
	Foley.play(quilt,Foley.RING,-12,1+i*.15)
	say(["一朵云飘到枕边……","云里藏着小兔子……","小兔抱着月亮睡着了。"][collected_count()-1])

func collected_count() -> int:
	return (collected&1)+((collected>>1)&1)+((collected>>2)&1)

func wake() -> void:
	if not resting: return
	resting = false
	if life.player.pillow_view==pillow: life.player.pillow_view = null
	enable(false)
	kg.bed_spot.label = "躺到小床上睡午觉"
	if not life.player.third_person: life.player.cam.position = Vector3.UP*life.player._cam_y

func tick(dt: float) -> void:
	if not resting: return
	var p: Player = life.player
	var d := p.global_position-anchor
	if kg.activity!="午睡" or p.locked or p.steering() or Vector2(d.x,d.z).length()>.16 or Vector2(p.velocity.x,p.velocity.z).length()>.18 or p.velocity.y>1:
		wake()
		return
	elapsed += dt
	var breath := sin(elapsed*1.7)
	quilt.position.y = .13+.012*breath
	if p.third_person:
		p._avatar.pose(0,0,0,false,false)
		p._avatar.global_rotation = Vector3(PI/2,kg.global_rotation.y,0)
		p._avatar.global_position = to_global(Vector3(0,.1,-.48))
	pillow.position.y = .4+.012*breath
	for i in 3: stars[i].position.y = .43+.08*sin(elapsed*1.4+i)
	caption.text = "%s   ·   梦星 %d/3" % ["盖好小被子" if elapsed<3 else ("呼……吸……" if elapsed<10 else "甜甜的梦"),collected_count()]
	if elapsed<3: return
	var left := maxf(0,14.5-life.day.hour)
	var step := minf(left,dt*.085)
	if left-step<.025: step = left
	life.hud.daily.sleeping = true
	life.day.advance_time(step)
	life.hud.daily.sleeping = false
	if left<=step:
		wake()
		kg._napped = true
		p.life.change(5,4+collected_count())
		var snug: String = life.keep.nap()
		say(snug if snug else "午安，小梦醒了！伸伸懒腰，去画下梦里的故事吧。")
		kg._spots()
