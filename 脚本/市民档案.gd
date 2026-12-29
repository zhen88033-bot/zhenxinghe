extends RefCounted

const START := {
	"hours":0.0, "route":"", "stage":0, "fares":0,
	"owned":false, "lease":0.0, "car":false, "items":[], "contacts":[0,0,0],
	"chat":["","",""], "guest":-1, "date":"", "course":-1, "exam":0,
	"fish":0, "festival":0, "year":-1, "ledger":[], "camp":false
}
const RIDES := {"出租":["星华广场","望山路"],"公交":["附属医院","星华广场","万民会堂"]}
const GOODS := {"茶几":65,"矮凳":32,"地毯":45,"落地灯":80,"盆栽":38,"纸鸢摆件":24}
const COLORS := ["cf7858","42a89a","e6b964","7293bc"]

static func valid(a: Variant) -> bool:
	if not a is Dictionary: return false
	for k in START:
		if typeof(a.get(k)) != typeof(START[k]): return false
		if START[k] is float and (not is_finite(a[k]) or a[k] < 0): return false
		if START[k] is int and (a[k] < START[k] or a[k] > 1000000000): return false
	if a.route != "" and not RIDES.has(a.route): return false
	if a.stage >= RIDES.get(a.route,[""]).size(): return false
	if a.course > 3 or a.exam > 2 or a.festival > 2 or a.guest > 2: return false
	if a.date not in ["","望山路","河畔营地"] or (a.guest < 0) != (a.date == ""): return false
	if a.contacts.size() != 3 or a.chat.size() != 3 or a.ledger.size() > 5: return false
	for n in a.contacts:
		if not n is int or n < 0 or n > 100: return false
	for s in a.chat + a.ledger:
		if not s is String or s.length() > 100: return false
	if a.has("spring_home") and not preload("res://脚本/乡村春节账.gd").valid(a.spring_home):return false
	if a.has("kite") and a.kite not in ["bag","truck"]: return false
	if a.has("kite_day") and (not a.has("kite") or not a.kite_day is int or a.kite_day<0): return false
	if a.has("kite_friend_day") and (not a.kite_friend_day is int or a.kite_friend_day<0 or a.kite_friend_day>a.get("kite_day",-1)):return false
	if a.items.size() > 40: return false
	for item in a.items:
		if not item is Array or item.size() != 4 or not GOODS.has(item[0]): return false
		if not item[1] is Vector3 or not item[1].is_finite(): return false
		for i in [2,3]:
			if not item[i] is int or item[i] < 0 or item[i] >= 4: return false
	return true
