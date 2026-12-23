extends SceneTree
## 把二进制场景和资源里的真实地名换成虚拟地名，不用重新生成场景。换法跟 工具/地名.py 一致，已经换过的再跑一遍也不会变。
##   Godot --headless --path . --script res://工具/场景换地名.gd
const Names := preload("res://脚本/旧地名.gd")
const SCENES := ["res://场景/市区.scn", "res://场景/旷野.scn", "res://场景/内大南校区.scn"]
const TABLES := {"res://资源/地图.res": ["stations"], "res://资源/公交线网.res": ["names", "lines"]}
var exact := {}
var changed := 0

func _initialize() -> void: run.call_deferred()

func swap(v: Variant) -> Variant:
	match typeof(v):
		TYPE_STRING, TYPE_STRING_NAME, TYPE_NODE_PATH:
			var s := str(v)
			var n: String = exact.get(s, "")
			if n == "": n = Names.fix(s)
			if n == s: return v
			changed += 1
			return StringName(n) if v is StringName else NodePath(n) if v is NodePath else n
		TYPE_PACKED_STRING_ARRAY:
			var r := PackedStringArray()
			for x in v: r.append(swap(x))
			return r
		TYPE_ARRAY:
			for i in v.size():
				var n = swap(v[i])
				if not is_same(n, v[i]): v[i] = n
		TYPE_DICTIONARY:
			for k in v.keys():
				var n = swap(v[k])
				if not is_same(n, v[k]): v[k] = n
				var to = swap(k)
				if to != k:
					v[to] = v[k]
					v.erase(k)
	return v

func run() -> void:
	var known: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://工具/数据/地名对照.json"))
	for title in known: exact.merge(known[title])
	exact.erase("")
	for path: String in SCENES:
		changed = 0
		var scene: PackedScene = load(path)
		var d: Dictionary = scene._bundled
		d.names = swap(d.names)
		d.variants = swap(d.variants)
		scene._bundled = d
		if changed: print(path, " 换了 ", changed, "，", error_string(ResourceSaver.save(scene, path, ResourceSaver.FLAG_COMPRESS)))
	for path: String in TABLES:
		changed = 0
		var res: Resource = load(path)
		for key in TABLES[path]: res.set_meta(key, swap(res.get_meta(key).duplicate()))
		if changed: print(path, " 换了 ", changed, "，", error_string(ResourceSaver.save(res, path, ResourceSaver.FLAG_COMPRESS)))
	quit()
