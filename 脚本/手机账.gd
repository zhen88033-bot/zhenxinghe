extends RefCounted
## 手机里存着的东西：短信、壁纸、勿扰，记在 life.data.phone 里跟着存档走。时间是绝对分钟：日期 * 1440 + 几点几分。
const MOST := 60

static func fresh() -> Dictionary: return {msgs=[],wall=0,quiet=false}

static func of(data: Dictionary) -> Dictionary:
	if data.get("phone",{}).is_empty(): data.phone = fresh()
	return data.phone

static func valid(d: Variant) -> bool:
	if not d is Dictionary: return false
	if d.is_empty(): return true
	if not d.get("wall") is int or d.wall<-1 or d.wall>3 or not d.get("quiet") is bool: return false
	if not d.get("msgs") is Array or d.msgs.size()>MOST: return false
	for q in d.msgs:
		if not q is Dictionary or not q.get("who") is String or q.who.length()>20: return false
		if not q.get("text") is String or q.text.length()>200 or not q.get("at") is int: return false
		if not q.get("me") is bool or not q.get("read") is bool: return false
	return true

static func post(data: Dictionary, who: String, text: String, at: int, me := false, read := false) -> Dictionary:
	var q := {who=who.left(20),text=text.left(200),at=at,me=me,read=me or read}
	var msgs: Array = of(data).msgs
	msgs.append(q)
	while msgs.size()>MOST: msgs.pop_front()
	return q

static func unread(data: Dictionary, who := "") -> int:
	return data.get("phone",{}).get("msgs",[]).filter(func(q): return not q.read and (who=="" or q.who==who)).size()
