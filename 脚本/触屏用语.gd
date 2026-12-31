extends RefCounted
## 把提示里的键盘说法换成触屏上的按钮。各处照旧写“按 E”，手机上显示成“点「互动」”。
const NAMES := {"E":"互动", "Tab":"人生", "I":"生活", "O":"出行", "Y":"手机", "N":"地图", "V":"视角", "F":"飞行",
	"R":"醒来", "L":"车灯", "C":"下降", "X":"快进", "Z":"倒时", "P":"地图 → 星河枕", "G":"更多 → 进城／回村",
	"J":"更多 → 回家", "回车":"眯会儿", "Esc":"设置", "F1":"设置 → 指南"}
const STICK := {"W":"前", "S":"后", "A":"左", "D":"右"}
static var _press: RegEx
static var _use: RegEx

## space、use 是“空格”和“E”这会儿对应的按钮名
static func words(s: String, space := "跳跃", use := "互动") -> String:
	if _press == null:
		_press = RegEx.create_from_string("按(住)? ?(Tab|Esc|F1|空格|回车|[A-Z])(?![A-Za-z0-9]) ?")
		_use = RegEx.create_from_string("(?<![A-Za-z0-9])E (起身离开|起身|下车|返回站台|松手)")
	var out := s.replace("R旋转","点「旋转」").replace("Q取消","点「取消」").replace("E放下","点「放下」").replace("E 放下","点「放下」").replace("AD 转臂 WS 变幅 RF 升降 E 离开","摇杆转臂变幅 · 提钩 / 放钩 · 离开").replace("按 R 提箱","按住「提钩」提箱")
	out = out.replace("按住 Shift 和 W", "向前推满摇杆").replace("用 WASD", "用摇杆").replace("用 W A D", "推摇杆").replace("按 A D", "左右推摇杆").replace("W 迈步，A D", "向前推摇杆迈步，左右推").replace("S 坐下", "向后推坐下").replace("按住 C 钻", "按住「趴下」钻")
	var hits := _press.search_all(out)
	hits.reverse()
	for m in hits:
		var key := m.get_string(2)
		var hold := m.get_string(1) != ""
		var to := ""
		if STICK.has(key): to = ("按住摇杆往%s推" if hold else "摇杆往%s推") % STICK[key]
		else: to = ("按住「%s」" if hold else "点「%s」") % (space if key == "空格" else use if key == "E" else NAMES.get(key, key))
		var rest := out.substr(m.get_end())
		if key == "E": rest = rest.trim_prefix(use)  # “按 E 起身”不说成“点「起身」起身”
		out = out.substr(0, m.get_start()) + to + rest
	out = _use.sub(out, "点「%s」$1" % use, true).replace("点「起身」起身", "点「起身」").replace("点「下车」下车", "点「下车」")
	return out.replace("点一下空格", "点一下「%s」" % space).replace("跟节拍按 1", "跟节拍点「跟拍」").replace("空格", "「%s」" % space).replace("回车", "点「眯会儿」").replace("鼠标", "滑动").replace("　左键也行", "")
