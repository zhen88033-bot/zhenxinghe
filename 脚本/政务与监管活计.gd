extends "res://脚本/活计.gd"
## 领走实体业务袋 -> 连续按住核验 -> 找到正确交接台。走开仍可回来，不锁视角。
var inspect := false
var variant := 0
var stage := 0
var checked := false
var elapsed := 0.0
var result := ""
var request := ""
var wrong := 0
const VALUES := ["500","460","530"]
const PAPERS := ["A-蓝","B-绿","C-红"]
func setup(kind: bool,n: int) -> void:
	inspect = kind
	variant = posmod(n,3)
	title = "样秤核验" if inspect else "便民窗口"
	request = ["北摊","南摊","东摊"][variant] if inspect else ["商铺登记演练","社保登记样本","婚姻登记样本"][variant]
	minutes = 1.2
	brief = request+" · 取样"
func begin() -> void: refresh()
func refresh() -> void:
	var u = post.unit
	u.board.text = step()
	u.tags[0].text = request
	u.tags[1].text = ("模拟读数 "+VALUES[variant]+" g" if inspect else "业务码 "+PAPERS[variant]) if stage>=2 else "待核验"
	u.tags[2].text = ("合格 / 复核" if inspect else "交接归档") if stage>=2 else "待交接"
func step() -> String:
	match stage:
		0: return "领取："+request
		1: return "带着样本走到核验台，按住 E"
		2: return "核验结果："+result+" · 到相符分格交接"
		_: return "完成"
func prompt(i: int) -> String:
	if i==0: return "领取 "+request if stage==0 else "取样台"
	if i==1: return "核验样本（按住 E）" if stage==1 else "核验台"
	return "提交 "+result if stage==2 else "交接台"
func take_packet() -> void:
	var u = post.unit
	var why: String = u.carry.take({title=request, tag="检样" if inspect else PAPERS[variant],down_words="放下样本袋",down=drop_packet})
	if why!="":
		post.say(why)
		return
	u.hide_packet()
	if stage==0: stage=1
	refresh()
func drop_packet() -> void:
	var u = post.unit
	if not u.carry.held: return
	u.carry.clear()
	var local: Vector3 = u.to_local(post.player.global_position)
	# 玩家可把袋子放回取样台，或在可达的当前位置放下。
	u.place_packet(Vector3(local.x,0.08,local.z))
	u.board.text = "样本袋已放下 · 可重新拾取"
func use(i: int) -> void:
	var u = post.unit
	if stage==0:
		if i!=0: return post.say(step())
		take_packet()
		return
	if not u.carry.held: return post.say("先捡回样本袋")
	if stage==1 and i==1:
		u._held = u.points[1]
		return
	wrong += 1
	post.say(step())
func submit(i: int) -> void:
	var u = post.unit
	if stage!=2 or not u.carry.held: return post.say("先持样本完成核验")
	var expected := (0 if variant==0 else 1) if inspect else variant
	if i!=expected:
		wrong += 1
		return post.say("分格与核验结果不符，重新看台面记录")
	u.carry.clear()
	u.archive(i)
	stage=3
	finish()
func tick(dt: float) -> void:
	if stage!=1: return
	var u = post.unit
	if not u.carry.held or not u.holding(u.points[1]):
		if elapsed>0:
			elapsed=0
			if u.weight: u.weight.hide()
			refresh()
		return
	elapsed += dt
	if u.weight: u.weight.show()
	u.board.text = "核验 %d%%"%mini(100,int(elapsed/1.1*100))
	if elapsed>=1.1:
		stage=2
		checked=true
		result = ("标准500g · 实测"+VALUES[variant]+"g") if inspect else "业务码 "+PAPERS[variant]+" 归档"
		u._held = null
		refresh()
func clear() -> void: post.unit.clear_order()
