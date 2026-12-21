extends RefCounted
## 一张就诊单随生存数据保存。只有结疗时才消除本次急性伤病。
const Story := preload("res://脚本/人生档案.gd")
const STEPS := ["就诊","手术室","复苏室","药房","服药"]
const FEES := {"挂号":5,"就诊":12,"手术室":30,"药房":8}

static func valid(v: Variant) -> bool:
	if not v is Dictionary: return false
	if v.is_empty(): return true
	return v.get("step") in STEPS and v.get("dept") in ["内科","儿科","骨科","急诊外科"] \
		and v.get("ill") is String and v.ill.length() < 64 and v.get("acute") is String

static func symptom(d: Dictionary) -> String:
	var st: Dictionary = d.get("story",{})
	if st.get("injury","") != "": return st.injury
	if d.needs[0] < 100: return "身体不适"
	if not st.get("ills",[]).is_empty(): return st.ills.back()
	return ""

static func department(ill: String, age: float) -> String:
	if ill == "骨折": return "骨科"
	if ill == "重伤": return "急诊外科"
	return "儿科" if age < 14 else "内科"

static func next(v: Dictionary) -> String:
	if v.is_empty(): return "挂号"
	return v.dept if v.step == "就诊" else v.step

static func visit(d: Dictionary, age: float, action: String, date: int) -> String:
	var st: Dictionary = d.get("story",{})
	var v: Dictionary = d.get("visit",{})
	var acute: String = st.get("injury","")
	if not v.is_empty() and v.acute != acute:
		d.erase("visit")
		v = {}
	if action != next(v): return "请先到%s" % next(v)
	var ill := symptom(d) if v.is_empty() else str(v.ill)
	if ill.is_empty(): return "目前无需治疗，人生模式可到体检室检查"
	var step := "挂号" if v.is_empty() else str(v.step)
	var fee: int = FEES.get(step,0)
	if age < 18: fee = 0
	if d.cash < fee: return "现金不足，还差 ¥%d" % (fee-d.cash)
	d.cash -= fee
	var paid := "家人代付" if age < 18 else "支付 ¥%d" % fee
	match step:
		"挂号":
			var dept := department(ill,age)
			d.visit = {"ill":ill,"acute":acute,"dept":dept,"step":"就诊"}
			return "%s · %s挂号成功，请到%s就诊" % [paid,ill,dept]
		"就诊":
			if ill in ["重伤","骨折"]:
				v.step = "手术室"
				return "%s · %s，已开手术单，请到手术室确认手术" % [paid,ill]
			v.step = "药房"
			return "%s · %s，医生已开处方，请到大厅右侧药房取药" % [paid,ill]
		"手术室":
			v.step = "复苏室"
			return "%s · %s手术完成，请到复苏室观察" % [paid,ill]
		"复苏室":
			v.step = "药房"
			return "术后观察结束，已开术后处方，请到药房取药"
		"药房":
			v.step = "服药"
			return "%s · 已领到%s处方药，去药房旁饮水处服药" % [paid,ill]
		"服药":
			d.needs[0] = 100.0
			if not st.is_empty():
				st.injury = ""
				st.heal = 0.0
				for i in Story.RISKS.size():
					if ill in Story.ILLS[Story.RISKS[i]]:
						st.risks[i] = maxf(0,st.risks[i]-5)
				Story.remember(st,date,"在附属医院%s完成%s%s" % [v.dept,ill,"手术和术后治疗" if ill in ["骨折","重伤"] else "治疗"])
			d.erase("visit")
			return "已服药，健康恢复。慢性病仍需随访" if ill in st.get("ills",[]) else "已服药，健康恢复，可以出院了"
	return ""
