extends "res://脚本/活计.gd"
## 模拟柜面业务，顾客的票据与点钞机只在这件活存在，不动玩家的银行存款。
const CASES := [
	["现金存入", [3,2,1], "未发现异常", false],
	["现金补存", [1,3,2], "模拟验钞：发现可疑钞票，交经理复核", true],
	["老人转账", [2,1,4], "来电自称客服，要求转入安全账户", true],
	["零钞换整", [4,1,2], "未发现异常", false],
	["缴费汇款", [2,4,1], "收款人和业务单一致", false],
	["陌生来电催缴", [1,2,4], "来电要求保密，催促马上汇款", true]]
var spec: Array
var ticket := 0
var appointment := -1
var declared_amount := 0
var slip_checked := false
var stage := 0          # 0 叫号 1 等客人来 2 点钞 3 检查 4 办结或复核
var counted := [false,false,false]
var sum_ := 0
var wait := 0.0
var held := -1
var elapsed := 0.0

func setup(n: int,day: int) -> void:
	spec = CASES[posmod(n+day,CASES.size())]
	ticket = 100+posmod(n+day*13,899)
	title = spec[0]
	declared_amount = (spec[1][0]+spec[1][1]+spec[1][2])*100
	# 一份普通缴费单的手写金额有误；顾客本人确认后方可更正。
	if title=="缴费汇款": declared_amount +=100
	minutes = 0.85
	brief = "按叫号器，请下一名客户到业务柜台。"

func step() -> String:
	match stage:
		0: return "按叫号器，叫下一位顾客"
		1: return "等顾客走到柜台"
		2: return "逐叠按住 E 点钞，三叠都要点完"
		3: return "操作验钞及业务核验机，读它的结果" if slip_checked else "先查阅柜面业务单，再操作核验机"
		4: return "按业务单及核验结果，选择正常办结或暂停复核"
	return ""

func begin() -> void:
	post.unit.prepare(self)

func prompt(i: int) -> String:
	match i:
		0: return "叫号"
		1,2,3: return "复查已点钞票" if counted[i-1] else "按住 E 点这叠钞票"
		4: return "按住 E 核验业务及现金"
		5: return "正常办结"
		6: return "暂停业务，请经理复核"
		7: return "核对业务单金额与已点现金"
	return ""

func should_review() -> bool:
	return spec[3] or declared_amount!=sum_

func needs_customer() -> bool:
	return stage==4 and not spec[3] and declared_amount!=sum_

func result() -> String:
	if declared_amount!=sum_: return "单据%d元 · 实点%d元，待复核"%[declared_amount,sum_]
	return spec[2]

func correct_amount() -> void:
	if not needs_customer(): return
	declared_amount = sum_
	slip_checked = false
	stage = 3
	post.unit.refresh_task(self)
	post.unit.customer_sign.text = "我写错了，按实点金额重填"
	post.say("顾客已确认更正业务单，请重新核对、核验",5)

func use(i: int) -> void:
	var u = post.unit
	if i==0 and stage==0:
		stage = 1
		u.called(ticket)
		u.refresh_task(self)
		return
	if i==7 and stage>=3:
		slip_checked = true
		u.refresh_task(self)
		post.say("业务单 %d 元 · 已点 %d 元"%[declared_amount,sum_],5)
		return
	if i in [1,2,3] and counted[i-1]:
		post.say("这一叠已点 %d 张 · ¥%d，不重复计数"%[spec[1][i-1],spec[1][i-1]*100])
		return
	if stage==3 and i==4 and not slip_checked:
		post.say("先查阅台面业务单")
		return
	if stage==2 and i>=1 and i<=3 and not counted[i-1] or stage==3 and i==4:
		held = i
		elapsed = 0
		u._held = u.spots[i]
		return
	if stage==4 and i in [5,6]:
		if (i==6)!=should_review():
			post.say("先看核验机的结果，不能这样办结")
			return
		u.resolved(i==6,title)
		finish()
		return
	post.say(step())

func tick(dt: float) -> void:
	var u = post.unit
	if stage==1:
		if u.customer_arrived():
			stage = 2
			u.refresh_task(self)
		return
	if held<0: return
	if not u.holding(u.spots[held]):
		if held in [1,2,3]: u.progress_notes(held-1,0.0)
		held = -1
		elapsed = 0
		u.refresh_task(self)
		return
	elapsed += dt
	var duration: float = .9+float(spec[1][held-1])*.8 if held in [1,2,3] else 2.6
	if held in [1,2,3]:
		u.progress_notes(held-1,clampf(elapsed/duration,0.0,1.0))
		u.readout.text = "%d 元"%(sum_+100*mini(spec[1][held-1],floori(elapsed/duration*spec[1][held-1])))
	else:
		u.scan_progress(clampf(elapsed/duration,0.0,1.0))
		u.readout.text = "核验中"
	if elapsed<duration: return
	var i := held
	held = -1
	elapsed = 0
	u._held = null
	if i in [1,2,3] and not counted[i-1]:
		counted[i-1] = true
		sum_ += spec[1][i-1]*100
		u.move_notes(i-1)
		if counted.all(func(v): return v): stage = 3
	elif i==4 and stage==3: stage = 4
	u.refresh_task(self)

func clear() -> void:
	post.unit.clear_task()
