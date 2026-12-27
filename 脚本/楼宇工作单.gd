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
			var op: Array = ["合计", "剩余", "数量×单价"]
			ticket = "修复函数：%s\n例：输入 7, 3，期望 %d" % [op[challenge], _code(challenge, 7, 3)]
		"通信维护员":
			alternatives.assign(["端口 A", "端口 B", "端口 C"])
			ticket = "模拟工单：会议室网络断开\n交换机 %s 链路故障，换线后测通" % alternatives[challenge]
		"机房技术员":
			alternatives.assign(["盘位 01", "盘位 02", "盘位 03"])
			ticket = "模拟机柜：阵列告警\n%s 状态异常，请更换故障盘" % alternatives[challenge]
		"审计助理":
			var total := 70 + day % 5 * 10
			alternatives.assign(["凭证 A", "凭证 B", "凭证 C"])
			var rows: Array[String] = []
			for i in 3:
				var paid := total + i * 15
				rows.append("%s：账 %d / 票 %d" % [alternatives[i], paid, paid - (10 if i == challenge else 0)])
			ticket = "选账款与原始票据不相等的一份\n" + "\n".join(rows)
		"律所助理":
			alternatives.assign(["房屋卷", "劳动卷", "合同卷"])
			ticket = "仅归档，不作裁判\n把新收到的%s材料归入对应案卷" % ["房屋", "劳动", "合同"][challenge]
		"招聘助理":
			alternatives.assign(["仓库早班", "保洁白班", "商店晚班"])
			ticket = "模拟求职登记：可上班时间 %s\n选择对应的岗位卡" % ["06:00-10:00", "09:00-17:00", "18:00-22:00"][challenge]
		"会展设计助理":
			alternatives.assign(["600×900", "900×600", "900×900"])
			ticket = "灯箱成品宽高（毫米）：%s\n选相同尺寸的样张，核对后送印" % alternatives[challenge]
		"测绘助理":
			# 虚拟设计图上的净高差，不提供现实测量操作指导。
			var lower := 120 + day % 5 * 10
			var upper := lower + 20 + challenge * 10
			alternatives.assign(["20 cm", "30 cm", "40 cm"])
			ticket = "虚拟图纸复核：标高 %d cm 与 %d cm\n选择两点净高差，盖章交图" % [lower, upper]
	brief = title + "：先读工作台左边的工单"

func _code(op: int, a: int, b: int) -> int:
	match op:
		0: return a+b
		1: return a-b
		2: return a*b
	return -999

func step() -> String:
	match stage:
		0: return "先读取工单"
		1: return "根据单据，操作正确的实物"
		2: return "先拿工作台备件更换" if needs_part() and not replaced else "到右边的检测台验证"
		3: return "验证通过，按交付键"
	return "工作单完成"

func begin() -> void: post.unit.refresh_order()

func use(which: int) -> void:
	if over: return
	if which == 0:
		if stage == 0: stage = 1
		post.unit.refresh_order()
		return
	if which in [1,2,3]:
		if stage not in [1,2]: return post.say(step())
		option = which-1
		replaced = false
		tested = false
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
		var valid := option == correct
		if role == "程序员":
			var passed := 0
			for pair in [[7,3],[6,2],[9,4]]:
				if _code(option,pair[0],pair[1]) == _code(correct,pair[0],pair[1]): passed += 1
			valid = passed == 3
			proof = "单元测试 %d / 3 通过" % passed
		else:
			proof = "检测通过 · " + alternatives[option] if valid else "核验失败 · 重新核对工单"
		tested = valid
		stage = 3 if valid else 1
		if not valid: replaced = false
		post.unit.refresh_order()
		return
	if which == 5:
		if stage != 3 or not tested: return post.say("未通过验证，不能交付")
		delivered = true
		finish()

func clear() -> void:
	post.unit.clear_order(delivered)
