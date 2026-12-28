extends "res://脚本/活计.gd"
## 写字楼里的工单：工作台上查原始单据、选真实部件/数据、做验证、交付。
## 所有输入都是游戏内虚构数据，不涉及真实网络、账务或测绘作业。
const ROLES := {
	"程序员": ["I1", "软件", "缺陷修复", "程序员", "2f6f8f"],
	"通信维护员": ["I2", "软件", "网口维护", "防静电服", "397b89"],
	"机房技术员": ["I3", "软件", "磁盘换件", "防静电服", "435b78"],
	"审计助理": ["L1", "会计师事务所", "凭证核对", "会计", "927345"],
	"律所助理": ["L1", "律师事务所", "案卷归档", "律师", "6c5353"],
	"招聘助理": ["L2", "人力资源", "岗位匹配", "会计", "32765e"],
	"会展设计助理": ["L4", "文化传媒", "灯箱稿校核", "程序员", "855e91"],
	"测绘助理": ["M1", "设计院", "图纸复核", "工程师", "466c7a"],
}

var role := ""
var option := -1
var correct := 0
var stage := 0 # 读单 -> 选件/修改 -> 验证 -> 交付
var ticket := ""
var alternatives: Array[String] = []
var proof := ""
var challenge := 0
var tested := false
var delivered := false
var replaced := false
var source_seen := false  # 实际在主管台的原始凭证盘核对
var recorded := false     # 检测通过后取得相应回执，完成留档
var dispatch := ""
var test_cases: Array[Vector2i] = []

func needs_part() -> bool: return role in ["通信维护员", "机房技术员"]

static func roles(firm: String) -> Array[String]:
	var list: Array[String] = []
	for r: String in ROLES:
		if firm.ends_with(ROLES[r][1]): list.append(r)
	return list

## 已入职的楼宇岗位卸载后仍能从账本辨认楼址；导向楼下而不是楼层间的空中坐标。
static func saved_place(title: String) -> Dictionary:
	var parts := title.rsplit("·",true,3)
	if parts.size()!=4 or not ROLES.has(parts[2]): return {}
	var xy := parts[3].split("_")
	if xy.size()!=2 or not xy[0].is_valid_int() or not xy[1].is_valid_int(): return {}
	return {role=parts[2], center=Vector2(int(xy[0]),int(xy[1]))}

func setup(job: String, serial: int, day: int) -> void:
	role = job
	title = ROLES[role][2]
	minutes = 1.2 if role == "程序员" or role == "测绘助理" else 0.85
	challenge = posmod(serial + day, 3)
	correct = challenge
	match role:
		"程序员":
			# 小程序的三种真实函数。测试要求对三个样本都正确。
			alternatives.assign(["a + b", "a - b", "a * b"])
			# 不同工单用真实的三组确定性样例；玩家对照实际输入与预期值判断算子。
			var a := 5+posmod(serial+day,7)
			var b := 2+posmod(serial*2+day,4)
			test_cases.assign([Vector2i(a,b),Vector2i(a+2,b+1),Vector2i(a+4,b)])
			var lines: Array[String]=["原始验收样例（选合乎样例的函数）"]
			for sample in test_cases: lines.append("输入 %d, %d → 期望 %d"%[sample.x,sample.y,_code(challenge,sample.x,sample.y)])
			ticket="\n".join(lines)
		"通信维护员":
			alternatives.assign(["端口 A", "端口 B", "端口 C"])
			var room_names := ["前台","会议室","档案室"]
			var lines: Array[String]=["现场链路记录·%s报修"%room_names[challenge]]
			for i in 3: lines.append("%s · %s · %s"%[alternatives[i],room_names[i],"断链" if i==challenge else "连通"])
			ticket="\n".join(lines)
		"机房技术员":
			alternatives.assign(["盘位 01", "盘位 02", "盘位 03"])
			var lines: Array[String]=["模拟阵列 · 仅换异常盘位"]
			for i in 3: lines.append("%s · %s"%[alternatives[i],"异常待更换" if i==challenge else "健康"])
			ticket="\n".join(lines)
		"审计助理":
			var total := 70 + posmod(day+serial,9) * 10
			alternatives.assign(["凭证 A", "凭证 B", "凭证 C"])
			var rows: Array[String] = []
			for i in 3:
				var paid := total + i * 15
				rows.append("%s：账 %d / 票 %d" % [alternatives[i], paid, paid - (10 if i == challenge else 0)])
			ticket = "选账款与原始票据不相等的一份\n" + "\n".join(rows)
		"律所助理":
			alternatives.assign(["房屋卷", "劳动卷", "合同卷"])
			ticket = "仅归档，不作裁判\n新来件摘要：%s\n登记对应门类后核对"%[
				"住房租赁资料及房屋清单","用工名册及工资登记","供货约定及采购合同"
			][challenge]
		"招聘助理":
			alternatives.assign(["仓库早班", "保洁白班", "商店晚班"])
			ticket = "模拟求职登记：可上班时间 %s\n选择对应的岗位卡" % ["06:00-10:00", "09:00-17:00", "18:00-22:00"][challenge]
		"会展设计助理":
			alternatives.assign(["600×900", "900×600", "900×900"])
			var sizes := ["30×45","45×30","45×45"]
			ticket="客户订单：原稿宽×高 %s cm\n成品按 2 倍尺寸印制（毫米）\n比对样张后送印"%sizes[challenge]
		"测绘助理":
			# 虚拟设计图上的净高差，不提供现实测量操作指导。
			var lower := 120 + posmod(day+serial,7) * 10
			var upper := lower + 20 + challenge * 10
			alternatives.assign(["20 cm", "30 cm", "40 cm"])
			ticket = "虚拟图纸复核：标高 %d cm 与 %d cm\n选择两点净高差，盖章交图" % [lower, upper]
	dispatch = {
		"程序员": "需求变更 · 从主管台读取原始验收样例",
		"通信维护员": "办公区网络报修 · 核对现场链路记录",
		"机房技术员": "阵列报警 · 到主管台核对盘位记录",
		"审计助理": "报销账异常 · 调阅原始凭证",
		"律所助理": "新案卷到达 · 核对来件分类",
		"招聘助理": "新求职登记 · 核对申请人时间",
		"会展设计助理": "灯箱稿待验收 · 调阅订单规格",
		"测绘助理": "虚拟图纸复核 · 调阅两点原标高",
	}[role]
	brief = title + "：先读工作台左边的工单"

func displayed_ticket() -> String:
	return ticket if source_seen else dispatch

func _code(op: int, a: int, b: int) -> int:
	match op:
		0: return a+b
		1: return a-b
		2: return a*b
	return -999

func step() -> String:
	match stage:
		0: return "先读取工单"
		1: return "根据单据，操作正确的实物" if source_seen else "到主管台左盘，查原始记录"
		2: return "先拿工作台备件更换" if needs_part() and not replaced else "到右边的检测台验证"
		3:
			if recorded: return "已归档检测回执，按交付键"
			return "把手持回执送到主管台右盘" if post and post.unit.holding_receipt() else "验证通过，取走打印出的回执"
	return "工作单完成"

func begin() -> void: post.unit.refresh_order()

func use(which: int) -> void:
	if over: return
	if which == 0:
		if stage == 0: stage = 1
		post.unit.refresh_order()
		return
	if which == 7:
		if stage==0: return post.say(step())
		source_seen = true
		post.unit.refresh_order()
		return
	if which == 8:
		if stage!=3 or not tested: return post.say("检测通过后才有可归档的回执。")
		if not post.unit.holding_receipt(): return post.say("先在打印口取走纸质回执，再放进归档盘。")
		recorded = true
		post.unit.deposit_receipt()
		post.unit.refresh_order()
		return
	if which in [1,2,3]:
		if stage not in [1,2] or not source_seen: return post.say(step())
		option = which-1
		replaced = false
		tested = false
		recorded = false
		proof = "待检测：" + alternatives[option]
		stage = 2
		post.unit.refresh_order()
		return
	if which == 6:
		if stage != 2 or not needs_part(): return post.say(step())
		replaced = true
		proof = "备件已安装 · 等待验证"
		post.unit.refresh_order()
		return
	if which == 4:
		if stage != 2 or needs_part() and not replaced: return post.say(step())
		check_selection()
		post.unit.refresh_order()
		return
	if which == 5:
		if stage != 3 or not tested: return post.say("未通过验证，不能交付")
		if not recorded: return post.say("先到主管台右盘留存检测回执。")
		delivered = true
		finish()

## 玩家和同事用同一核验，不由NPC捷径直接宣告通过。
func check_selection() -> void:
	var valid := option == correct
	if role == "程序员":
		var passed := 0
		for pair in test_cases:
			if _code(option,pair.x,pair.y)==_code(correct,pair.x,pair.y): passed+=1
		valid=not test_cases.is_empty() and passed==test_cases.size()
		proof="单元测试 %d / %d 通过"%[passed,test_cases.size()]
	else:
		proof = "检测通过 · " + alternatives[option] if valid else "核验失败 · 重新核对工单"
	tested = valid
	stage = 3 if valid else 1
	if not valid: replaced = false

func clear() -> void:
	post.unit.clear_order(delivered)
