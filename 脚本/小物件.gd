extends RigidBody3D
## 婴儿抓得住的小东西：玩具，还有床底、桌底藏着的旧物。真的会掉、会滚，大人要走过去捡。
## 谁抓、怎么扔在 小手.gd；大人捡、收在 抱娃.gd。

## 名字 -> [碰撞盒大小, 塞进嘴里什么味]
const KINDS := {
	"布老虎":[Vector3(.1, .11, .17), "软乎乎的，一股太阳味"],
	"摇铃":[Vector3(.07, .06, .17), "凉凉的，嗑在牙床上咯咯响"],
	"皮球":[Vector3(.13, .13, .13), "太大了，只啃到一层皮"],
	"木勺":[Vector3(.05, .035, .19), "木头味，有一点点甜"],
	"积木":[Vector3(.07, .07, .07), "硬邦邦的，正好磨牙"],
	"小鸭子":[Vector3(.07, .08, .095), "软软的胶皮，一咬就“吱”地叫"],
	"小勺":[Vector3(.03, .016, .14), "凉凉的，硌着牙床"],
	"旧照片":[Vector3(.11, .02, .08), "纸味，软了一个角"],
	"玻璃弹珠":[Vector3(.036, .036, .036), "滑溜溜的"],
	"旧胸牌":[Vector3(.08, .02, .055), "塑料味"],
	"粉笔头":[Vector3(.026, .026, .055), "一嘴白灰"],
	"铜扣子":[Vector3(.04, .02, .04), "又凉又腥"],
	"钥匙扣":[Vector3(.05, .02, .08), "铁锈味"],
	"平安结":[Vector3(.07, .02, .1), "一嘴红线头"],
	"瓶起子":[Vector3(.04, .02, .12), "铁锈味"],
	"发卡":[Vector3(.03, .02, .08), "有洗发水的香味"],
	"螺丝帽":[Vector3(.045, .026, .045), "机油味，苦的"],
	"木夹子":[Vector3(.03, .025, .08), "木头味，晒得干干的"],
	"硬币":[Vector3(.03, .02, .03), "又凉又咸"],
	"电话卡":[Vector3(.086, .02, .054), "塑料味"],
	"毛线团":[Vector3(.08, .08, .08), "一嘴毛"],
	"曲别针":[Vector3(.025, .02, .05), "凉丝丝的"],
	"书本":[Vector3(.13, .03, .18), "一嘴油墨味"],
	"算盘":[Vector3(.2, .025, .1), "珠子在嘴边滑来滑去"],
	"听诊器":[Vector3(.12, .02, .2), "冰凉的一小片"],
	"炒勺":[Vector3(.08, .04, .26), "有股葱花味"],
	"小汽车":[Vector3(.075, .06, .14), "轱辘还在转"],
	"蜡笔":[Vector3(.018, .018, .085), "一嘴蜡味，牙都染上色了"],
	"饼干":[Vector3(.052, .014, .052), "又脆又甜"],
	"拖鞋":[Vector3(.19, .07, .24), "一股鞋味儿"]}
const PILE := 1 << 20     ## 积木占的物理层：别的东西扔过来能砸倒，不绊人
const SHADES := [Color("5a8fc0"), Color("d6564a"), Color("6fa860"), Color("e8b23a"), Color("8a6fb0"), Color("e08a4a")]   ## 积木各刷一个颜色
const PLAYTHINGS := ["布老虎", "摇铃", "皮球", "木勺", "积木", "小鸭子"]

var title := ""
var hand                  # 小手.gd
var lay_at := Vector3.ZERO    # 本来放在家里哪儿
var told := ""            # 旧物的来历，%s 是「我」或「你爸爸」这样的称呼；玩具是空的
var firm := false         # 摞稳了的积木：先定住，有东西碰才散，见 学步.gd
var shade := 0            # 积木、蜡笔是第几个颜色
var owner_who := -1       # 旧物是谁的
var outdoors := false     # 楼下小朋友的球，不归家里收拾
var away := 0.0           # 被大人收走，还有多少秒才放回来

static func make(what: String, tint := 0) -> RigidBody3D:
	var toy: RigidBody3D = load("res://脚本/小物件.gd").new()
	toy.title = what
	toy.name = what
	toy.shade = tint
	var shape := CollisionShape3D.new()
	var size: Vector3 = KINDS[what][0]
	if what in ["皮球", "玻璃弹珠", "毛线团"]:
		shape.shape = SphereShape3D.new()
		shape.shape.radius = size.x / 2
	else:
		shape.shape = BoxShape3D.new()
		shape.shape.size = size
	toy.add_child(shape)
	var look := MeshInstance3D.new()
	look.mesh = _model(what, tint)
	look.visibility_range_end = 25
	toy.add_child(look)
	toy.mass = .12
	toy.hold_still(false)        # 只给手和准星碰，不绊人
	toy.continuous_cd = true
	toy.linear_damp = .25
	toy.angular_damp = 1.6 if shape.shape is SphereShape3D else .8
	return toy

func small() -> bool: return title not in PLAYTHINGS and title not in ["旧照片", "毛线团", "书本", "算盘", "听诊器", "炒勺", "小汽车", "饼干", "拖鞋"]

func can_use() -> bool: return hand.can_grab(self)

func prompt() -> String: return "抓" + title

func use() -> void: hand.grab(self)

## 停在手里或柜子上：不受力，也碰不着
func hold_still(on: bool) -> void:
	firm = false
	freeze = on
	collision_layer = 0 if on else (2 | PILE if title == "积木" else 2)
	collision_mask = 0 if on else 1 | PILE
	if not on: sleeping = false

## 摞稳了定住，照样抓得着、砸得到
func settle(on: bool) -> void:
	if firm == on: return
	firm = on
	freeze = on
	if not on: sleeping = false

func put(at: Vector3) -> void:
	hold_still(false)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = at
	reset_physics_interpolation()

## 每样职业会在家里掉下什么：[东西, 来历]
static func keepsake(job: String) -> Array:
	var has := func(words: Array) -> bool: return words.any(func(w): return job.contains(w))
	if has.call(["在外地"]): return ["电话卡", "这是%s走那年买的电话卡，打回来的头一个电话，就用的它"]
	if has.call(["医", "护", "药"]): return ["旧胸牌", "这是%s头一年上班戴的胸牌，照片上还那么瘦"]
	if has.call(["老师"]): return ["粉笔头", "%s兜里老揣着半截粉笔，一掏钥匙就掉一地白"]
	if has.call(["警察", "保安"]): return ["铜扣子", "这是%s制服上的扣子，找了大半年，原来在你这儿"]
	if has.call(["外卖", "快递", "搬家", "理货"]): return ["钥匙扣", "这是%s头一辆车的钥匙扣，那辆车跑了三年，都跑散架了"]
	if has.call(["司机", "出租", "货车", "运输", "车行", "公交"]): return ["平安结", "%s车里挂过的平安结，你奶奶给编的，说是保平安"]
	if has.call(["饭", "早点", "羊肉", "厨"]): return ["瓶起子", "这是%s店里开汽水的起子，头一天开张就丢了"]
	if has.call(["理发", "美容", "服装", "导购"]): return ["发卡", "%s上班别头发的，一盒十二个，就剩这一个了"]
	if has.call(["工", "装修", "修车", "五金"]): return ["螺丝帽", "这是%s从工地上带回来的，说留着总有用，看，这不就用上了"]
	if has.call(["保洁", "家政", "钟点", "服务员"]): return ["木夹子", "%s晾衣裳的夹子，少一个，袜子就老丢一只"]
	if has.call(["店", "摊", "收银", "老板", "生意", "会计", "银行"]): return ["硬币", "这是%s头一天开张找零剩下的，说要留着当本钱"]
	if job == "在家照顾你": return ["毛线团", "%s怀你那会儿给你织毛衣，就剩了这一小团"]
	return ["曲别针", "%s天天跟纸打交道，口袋里总能掏出两个这个"]

static func _model(what: String, tint := 0) -> ArrayMesh:
	var s := Shaper.new()
	match what:
		"布老虎":
			var skin := Color("efa63a")
			s.ell(Vector3(0, -.005, .02), Vector3(.045, .042, .065), 18, 10, Shaper.CLOTH, skin)
			s.ell(Vector3(0, .015, -.05), Vector3(.045, .04, .036), 18, 10, Shaper.CLOTH, skin)
			for d in [-1, 1]:
				s.ell(Vector3(.032 * d, .05, -.045), Vector3(.014, .014, .008), 10, 6, Shaper.CLOTH, Color("c8402f"))
				s.ell(Vector3(.017 * d, .022, -.083), Vector3(.007, .008, .004), 10, 6, Shaper.PLAIN, Color("2b2526"))
				for z in [-.02, .06]: s.ell(Vector3(.028 * d, -.042, z), Vector3(.016, .015, .018), 10, 6, Shaper.CLOTH, Color("c8402f"))
			s.ell(Vector3(0, .006, -.085), Vector3(.018, .012, .006), 10, 6, Shaper.CLOTH, Color("fff0ce"))
			for i in 3: s.ell(Vector3(0, .036, -.002 + i * .028), Vector3(.03, .004, .006), 10, 5, Shaper.CLOTH, Color("3a2a26"))
			s.tube(Vector3(0, .0, .08), Vector3(0, .045, .1), .009, .006, 8, Shaper.CLOTH, skin, true)
		"摇铃":
			s.tube(Vector3(0, 0, -.005), Vector3(0, 0, .08), .009, .009, 12, Shaper.GLOSS, Color("f3efe2"), true)
			s.ell(Vector3(0, 0, -.045), Vector3(.034, .03, .036), 18, 10, Shaper.GLOSS, Color("e0605a"))
			s.ell(Vector3(0, 0, -.045), Vector3(.0352, .009, .0372), 18, 6, Shaper.GLOSS, Color("f2c84b"))
			s.ell(Vector3(0, 0, .08), Vector3(.017, .017, .012), 12, 8, Shaper.GLOSS, Color("5a9fc8"))
		"皮球":
			s.ell(Vector3.ZERO, Vector3.ONE * .065, 24, 14, Shaper.GLOSS, Color("d6564a"))
			s.ell(Vector3.ZERO, Vector3(.0656, .014, .0656), 24, 6, Shaper.GLOSS, Color("fff0ce"))
		"木勺":
			s.tube(Vector3(0, .004, -.03), Vector3(0, .004, .095), .007, .006, 10, Shaper.WOOD, Color("c99a62"), true)
			s.ell(Vector3(0, 0, -.058), Vector3(.024, .012, .036), 16, 8, Shaper.WOOD, Color("c99a62"))
			s.ell(Vector3(0, .009, -.058), Vector3(.017, .005, .027), 14, 6, Shaper.WOOD, Color("8d6236"))
		"小鸭子":
			var yellow := Color("f6c62f")
			s.ell(Vector3(0, -.012, .006), Vector3(.034, .027, .043), 22, 12, Shaper.GLOSS, yellow)
			s.ell(Vector3(0, .003, .044), Vector3(.013, .013, .012), 12, 8, Shaper.GLOSS, yellow)
			s.ell(Vector3(0, .026, -.016), Vector3(.023, .022, .023), 20, 12, Shaper.GLOSS, yellow)
			s.ell(Vector3(0, .021, -.040), Vector3(.012, .0045, .011), 14, 6, Shaper.GLOSS, Color("e8702a"))
			for d in [-1, 1]:
				s.ell(Vector3(.0125 * d, .032, -.0345), Vector3(.0042, .005, .003), 10, 6, Shaper.PLAIN, Color("26211f"))
				s.ell(Vector3(.032 * d, -.006, .012), Vector3(.006, .013, .024), 14, 8, Shaper.GLOSS, yellow.darkened(.1))
		"小勺":
			s.box(-.0045, -.003, -.028, .0045, .003, .07, Shaper.GLOSS, Color("f0a64a"))
			s.ell(Vector3(0, -.001, -.047), Vector3(.0165, .006, .024), 16, 6, Shaper.GLOSS, Color("f6c67c"))
		"积木":
			s.box(-.035, -.035, -.035, .035, .035, .035, Shaper.PAINT, SHADES[tint])
			for n in [[0, 1, .036], [1, 0, .036]]:
				for d in [-1, 1]:
					s.ell(Vector3(n[0], n[1], 0) * n[2] * d, Vector3(.018, .018, .018) - Vector3(n[0], n[1], 0) * .0165, 14, 6, Shaper.PAINT, Color("f2c84b"))
		"蜡笔":
			var wax: Color = load("res://脚本/学步.gd").TINTS[tint]
			s.tube(Vector3(0, 0, -.028), Vector3(0, 0, .042), .0088, .0088, 14, Shaper.PLAIN, wax.lightened(.12), true)
			s.tube(Vector3(0, 0, -.028), Vector3(0, 0, -.043), .0075, .003, 12, Shaper.PLASTER, wax, true)
			for z: float in [-.02, .034]: s.tube(Vector3(0, 0, z), Vector3(0, 0, z + .003), .0091, .0091, 14, Shaper.PLAIN, Color("2b2526"), true)
		"饼干":
			s.tube(Vector3(0, -.006, 0), Vector3(0, .005, 0), .026, .025, 20, Shaper.PLASTER, Color("d9a55e"), true)
			for i in 7: s.ell(Vector3(cos(i * 2.4) * .0065 * (i % 4), .0055, sin(i * 2.4) * .0065 * (i % 4)), Vector3(.0028, .0018, .0028), 8, 5, Shaper.PLAIN, Color("7a4a26"))
		"拖鞋":
			for d in [-1, 1]:
				s.ell(Vector3(.05 * d, -.024, -.05), Vector3(.042, .011, .066), 18, 8, Shaper.PLAIN, Color("e9dcc0"))
				s.ell(Vector3(.05 * d, -.024, .05), Vector3(.035, .011, .062), 18, 8, Shaper.PLAIN, Color("e9dcc0"))
				s.ell(Vector3(.05 * d, -.008, -.055), Vector3(.043, .034, .052), 18, 10, Shaper.CLOTH, Color("4a7f8c"))
				s.ell(Vector3(.05 * d, .02, -.075), Vector3(.014, .009, .012), 10, 6, Shaper.CLOTH, Color("efaa42"))
		"旧照片":
			s.box(-.055, -.002, -.04, .055, .001, .04, Shaper.PLAIN, Color("f3efe2"))
			s.box(-.048, .001, -.033, .048, .0016, .033, Shaper.PLAIN, Color("b69a78"))
			for d in [-1, 1]:
				s.ell(Vector3(.016 * d, .002, -.008), Vector3(.008, .0008, .009), 12, 4, Shaper.PLAIN, Color("ecd2b4"))
				s.ell(Vector3(.017 * d, .002, .017), Vector3(.015, .0008, .015), 12, 4, Shaper.PLAIN, Color("5a4a44") if d > 0 else Color("a8564c"))
		"玻璃弹珠":
			s.ell(Vector3.ZERO, Vector3.ONE * .018, 18, 12, Shaper.GLOSS, Color("7cc4b4"))
			s.ell(Vector3(0, 0, 0), Vector3(.0183, .005, .0183), 16, 5, Shaper.GLOSS, Color("e8743c"))
		"旧胸牌", "电话卡":
			var card := what == "电话卡"
			s.box(-.042, -.004, -.027, .042, 0, .027, Shaper.GLOSS, Color("3f7fb0") if card else Color("f3f5f4"))
			s.box(-.036, 0, -.02, -.012, .001, .01, Shaper.PLAIN, Color("d5ab64") if card else Color("a9835f"))
			for i in 3: s.box(-.004, 0, -.017 + i * .012, .034, .001, -.012 + i * .012, Shaper.PLAIN, Color("e9eef0") if card else Color("4a5a68"))
		"粉笔头": s.tube(Vector3(0, 0, -.026), Vector3(0, 0, .026), .0095, .0115, 14, Shaper.PLASTER, Color("fbfaf4"), true)
		"铜扣子":
			s.tube(Vector3(0, -.006, 0), Vector3(0, .002, 0), .018, .018, 18, Shaper.METAL, Color("d5ab64"), true)
			s.ell(Vector3(0, .002, 0), Vector3(.013, .005, .013), 16, 6, Shaper.METAL, Color("e6c274"))
		"钥匙扣":
			for i in 14:
				var a := TAU * i / 14
				var b := TAU * (i + 1) / 14
				s.tube(Vector3(cos(a) * .016, 0, -.022 + sin(a) * .016), Vector3(cos(b) * .016, 0, -.022 + sin(b) * .016), .002, .002, 6, Shaper.CHROME, Color("c9ced0"))
			s.box(-.014, -.004, -.006, .014, .004, .038, Shaper.GLOSS, Color("e0a628"))
		"平安结":
			var red := Color("c22f2a")
			s.push(Transform3D(Basis(Vector3.UP, PI / 4), Vector3(0, 0, -.012)))
			for i in 4:
				s.box(-.024, -.004, -.024 + i * .013, .024, .002, -.015 + i * .013, Shaper.CLOTH, red)
				s.box(-.024 + i * .013, -.002, -.024, -.015 + i * .013, .004, .024, Shaper.CLOTH, red.lightened(.12))
			s.pop()
			for i in 5: s.tube(Vector3(-.008 + i * .004, 0, .02), Vector3(-.014 + i * .007, 0, .055), .0016, .0016, 5, Shaper.CLOTH, red)
		"瓶起子":
			s.box(-.008, -.003, -.02, .008, .003, .058, Shaper.CHROME, Color("b9bfc2"))
			for d in [-1, 1]: s.box(minf(.008 * d, .018 * d), -.003, -.052, maxf(.008 * d, .018 * d), .003, -.02, Shaper.CHROME, Color("b9bfc2"))
			s.box(-.018, -.003, -.06, .018, .003, -.05, Shaper.CHROME, Color("b9bfc2"))
		"发卡":
			for d in [-1, 1]: s.tube(Vector3(.004 * d, 0, -.036), Vector3(.007 * d, 0, .036), .0025, .0025, 8, Shaper.METAL, Color("2b2526"), true)
			for i in 3: s.ell(Vector3(0, .005, -.028 + i * .013), Vector3(.007, .005, .006), 10, 6, Shaper.GLOSS, Color("d88aa0"))
		"螺丝帽":
			for i in 6:
				var a := TAU * i / 6
				var b := TAU * (i + 1) / 6
				var p := Vector3(cos(a), 0, sin(a))
				var q := Vector3(cos(b), 0, sin(b))
				s.quad(p * .021 - Vector3.UP * .008, q * .021 - Vector3.UP * .008, q * .021 + Vector3.UP * .008, p * .021 + Vector3.UP * .008, (p + q).normalized(), Shaper.METAL, Color("9aa1a5"))
				for d in [-1, 1]: s.quad(p * .011 + Vector3.UP * .008 * d, q * .011 + Vector3.UP * .008 * d, q * .021 + Vector3.UP * .008 * d, p * .021 + Vector3.UP * .008 * d, Vector3.UP * d, Shaper.METAL, Color("aab0b3"))
				s.quad(p * .011 - Vector3.UP * .008, q * .011 - Vector3.UP * .008, q * .011 + Vector3.UP * .008, p * .011 + Vector3.UP * .008, -(p + q).normalized(), Shaper.METAL, Color("6f7679"))
		"木夹子":
			for d in [-1, 1]: s.box(-.006, minf(.001 * d, .008 * d), -.038, .006, maxf(.001 * d, .008 * d), .038, Shaper.WOOD, Color("d3ab74"))
			s.tube(Vector3(-.009, 0, .004), Vector3(.009, 0, .004), .006, .006, 10, Shaper.CHROME, Color("b9bfc2"), true)
		"硬币":
			s.tube(Vector3(0, -.002, 0), Vector3(0, .001, 0), .0135, .0135, 20, Shaper.CHROME, Color("d8dcde"), true)
			s.ell(Vector3(0, .001, 0), Vector3(.007, .0008, .007), 12, 4, Shaper.METAL, Color("aab0b3"))
		"毛线团":
			s.ell(Vector3.ZERO, Vector3.ONE * .038, 18, 12, Shaper.WOOL, Color("d88a7a"))
			for i in 5:
				s.push(Transform3D(Basis(Vector3(sin(i * 2.1), .4, cos(i * 1.7)).normalized(), i * 1.3), Vector3.ZERO))
				s.ell(Vector3.ZERO, Vector3(.0395, .004, .0395), 16, 5, Shaper.WOOL, Color("e8a596") if i % 2 else Color("c47463"))
				s.pop()
		"曲别针":
			var pts := [Vector3(-.005, 0, .012), Vector3(-.005, 0, -.016), Vector3(.004, 0, -.016), Vector3(.004, 0, .02), Vector3(-.009, 0, .02), Vector3(-.009, 0, -.022), Vector3(.008, 0, -.022), Vector3(.008, 0, .012)]
			s.path(pts, .0013, 6, Shaper.CHROME, Color("c9ced0"))
		"书本":
			s.box(-.063, -.013, -.088, .063, .011, .088, Shaper.PLAIN, Color("f3efe2"))
			for y in [-.015, .011]: s.box(-.066, y, -.091, .066, y + .004, .091, Shaper.PLAIN, Color("35608a"))
			s.box(-.069, -.015, -.091, -.063, .015, .091, Shaper.PLAIN, Color("2a4c6e"))
			s.box(-.035, .015, -.055, .04, .0156, -.02, Shaper.PLAIN, Color("e8c04a"))
		"算盘":
			for x in [-.1, .092]: s.box(x, -.01, -.05, x + .008, .01, .05, Shaper.WOOD, Color("6a3f28"))
			for z in [-.05, -.018, .043]: s.box(-.1, -.01, z, .1, .01, z + .007, Shaper.WOOD, Color("6a3f28"))
			for i in 9:
				var x := -.08 + i * .02
				s.tube(Vector3(x, 0, -.045), Vector3(x, 0, .045), .0014, .0014, 5, Shaper.METAL, Color("b9bfc2"))
				for z in [-.034, .002, .012, .022, .034 if i % 2 else .032]: s.ell(Vector3(x, 0, z), Vector3(.0088, .0088, .0046), 10, 6, Shaper.GLOSS, Color("2f2320"))
		"听诊器":
			s.path([Vector3(-.045, 0, -.09), Vector3(-.04, 0, -.04), Vector3(0, 0, -.005), Vector3(.04, 0, -.04), Vector3(.045, 0, -.09)], .004, 8, Shaper.GLOSS, Color("2f6f8a"))
			s.path([Vector3(0, 0, -.005), Vector3(.01, 0, .035), Vector3(-.015, 0, .065), Vector3(0, 0, .085)], .004, 8, Shaper.GLOSS, Color("2f6f8a"))
			for d in [-1, 1]: s.ell(Vector3(.044 * d, 0, -.094), Vector3.ONE * .007, 10, 6, Shaper.PLAIN, Color("26292c"))
			s.tube(Vector3(0, -.008, .09), Vector3(0, .005, .09), .019, .016, 18, Shaper.CHROME, Color("c9ced0"), true)
		"炒勺":
			s.tube(Vector3(0, .012, -.03), Vector3(0, .016, .13), .007, .009, 10, Shaper.WOOD, Color("8d6236"), true)
			s.tube(Vector3(0, .006, -.055), Vector3(0, .012, -.03), .005, .005, 8, Shaper.CHROME, Color("b9bfc2"), true)
			s.lathe(Vector3(0, -.018, -.088), [[.0, .0], [.022, .003], [.036, .014], [.04, .026], [.037, .026], [.02, .007], [.0, .004]], 20, Shaper.CHROME, Color("b9bfc2"))
		"小汽车":
			s.box(-.032, -.016, -.066, .032, .008, .066, Shaper.GLOSS, Color("d6564a"))
			s.box(-.027, .008, -.03, .027, .03, .036, Shaper.GLOSS, Color("fff0ce"))
			for d in [-1, 1]:
				s.box(minf(.0275 * d, .0268 * d), .012, -.024, maxf(.0275 * d, .0268 * d), .026, .03, Shaper.PLAIN, Color("35506a"))
				for z in [-.042, .042]: s.tube(Vector3(.026 * d, -.017, z), Vector3(.037 * d, -.017, z), .0135, .0135, 14, Shaper.PLAIN, Color("26292c"), true)
	return s.mesh()
