extends Node3D
## 楼下坐着晒太阳的两位老邻居。跟着这户人家走，每次来都是同样两个人。天好的上午、下午才出来。
## 坐标用家里的，站的地方由 出门.gd 挑。
const Actor := preload("res://脚本/旅人.gd")
const Looks := preload("res://脚本/父母造型.gd")
const Spot := preload("res://脚本/人生互动.gd")
const SURNAMES := ["王","李","张","刘","赵","白","云","郭"]

var life
var title := ""
var actor: Actor
var up := 0.0        # 站起来几成
var arms := false    # 正抱着你
var offer := 0.0     # 伸手要抱你几成
var _t := 0.0
var _seat: MeshInstance3D

func setup(owner_life, i: int) -> void:
	life = owner_life
	var seed_value: int = hash([life.s.home.get("x", 0.0), life.s.home.get("z", 0.0), i])
	title = SURNAMES[posmod(seed_value, SURNAMES.size())] + ["爷爷", "奶奶"][i]
	name = title
	actor = Actor.new()
	actor.gear = false
	actor.look = Looks.look(2 + i, "", 1, posmod(seed_value, 4), 63 + posmod(seed_value, 9), seed_value)
	add_child(actor)
	actor.scale = Vector3.ONE * actor.look.height
	var s := Shaper.new(77)   # 小马扎
	for x: float in [-.17, .17]:
		s.tube(Vector3(x, .02, -.15), Vector3(x, .4, .15), .014, .014, 8, Shaper.WOOD, Color("9b6a43"), true)
		s.tube(Vector3(x, .02, .15), Vector3(x, .4, -.15), .014, .014, 8, Shaper.WOOD, Color("9b6a43"), true)
	s.box(-.2, .39, -.17, .2, .42, .17, Shaper.CLOTH, Color("4f7c86"))
	_seat = MeshInstance3D.new()
	_seat.mesh = s.mesh()
	_seat.position.z = .1
	add_child(_seat)
	Spot.make(self, Vector3(0, 0, 0), Vector3(.7, 1.6, .7), "和%s打招呼" % title, _hello)

func _hello() -> void:
	if life.years() < 1.5: return
	var a: float = life.years()
	life.hud.say("%s：%s" % [title, "哟，宝宝自己下来玩儿啦？慢点儿跑" if a < 6 else "放学啦？书包沉不沉？" if a < 18 else "回来啦？你小时候我还抱过你呢"], 4)
	life.player.life.change(5, 2)

## out：这会儿该不该在外头
func tick(dt: float, out: bool) -> void:
	visible = out or arms
	get_child(-1).collision_layer = 2 if visible and life.years() >= 1.5 else 0
	if not visible: return
	_t += dt
	var want := arms or offer > .05
	up = move_toward(up, 1.0 if want else 0.0, dt * 1.5)
	var k := smoothstep(0, 1, up)
	if k < .5:
		actor.sit(0.0)
		actor.position = Vector3(0, .42 - .83 * actor.scale.y + .4 * k, .1)
		for i in 2: actor.reach(i, Vector3((i * 2 - 1) * .15, 1.0, -.3))
		if sin(_t * .3 + title.length()) > .5:
			var fan := .06 * sin(_t * 6)
			actor.reach(1, Vector3(.2 + fan, 1.15, -.34))
	else:
		actor.position = Vector3.ZERO
		actor.pose(0, 0, 0, false, false)
		if arms:
			actor.reach(0, Vector3(-.12, 1.04, -.28))
			actor.reach(1, Vector3(.03, 1.14, -.29))
			actor.head.rotation = Vector3(-.3, .3, 0)
			return
		for i in 2: actor.reach(i, Vector3((i * 2 - 1) * .22, lerpf(.95, 1.15, offer), lerpf(-.2, -.56, offer)))
	var to: Vector3 = actor.to_local(life.player.eye()) - Vector3(0, 1.5, 0)
	var yaw := atan2(-to.x, -to.z)
	if to.length() < 6 and absf(yaw) < 1.5: actor.head.rotation = Vector3(clampf(atan2(to.y, Vector2(to.x, to.z).length()), -.6, .4), clampf(yaw, -1.0, 1.0), .05 * sin(_t * 2))
