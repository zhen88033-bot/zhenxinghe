extends RefCounted
## 市区、校园共用的树。走近看是一片片叶子，远一点换成同一棵树的简化版。网格由 工具/行道树.gd 预先烘焙。
const FINE := 38.0   # 多近才用细模
const FADE := 3.0
const Props := preload("res://脚本/街边造型.gd")

## at 是树根的位置，缩放和转角都在 basis 里。far 是简化版画到多远，0 表示一直画
static func plant(parent: Node3D,at: Transform3D,far := 0.0) -> void:
	# 树干挡人挡车，树冠不挡
	var girth := at.basis.x.length()
	var tall := 2.6*at.basis.y.length()
	Props.add_shape(Props.body(parent),Props.pillar(0.24*girth,tall),Transform3D(Basis.IDENTITY,at.origin+Vector3.UP*tall/2))
	var kind := absi(hash(at.origin.snapped(Vector3.ONE*0.01)))%3
	for near: bool in [true,false]:
		var mi := MeshInstance3D.new()
		mi.name = "树" if near else "树远"
		mi.mesh = load("res://资源/网格/%s%d.res"%["枝叶" if near else "枝叶中",kind])
		mi.transform = at
		if near:
			mi.visibility_range_end = FINE
			mi.visibility_range_end_margin = FADE
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var shade := MeshInstance3D.new()  # 影子用简化版投，省一大半面数
			shade.name = "树影"
			shade.mesh = load("res://资源/网格/枝叶中%d.res"%kind)
			shade.transform = at
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			shade.visibility_range_end = FINE
			shade.visibility_range_end_margin = FADE
			parent.add_child(shade,true)
		else:
			mi.visibility_range_begin = FINE
			mi.visibility_range_begin_margin = FADE
			mi.visibility_range_end = far
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var shade := MeshInstance3D.new()  # 远处的影子只看得出一团，用最省的那份投
			shade.name = "树远影"
			shade.mesh = load("res://资源/网格/枝叶远.res")
			shade.transform = at
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			shade.visibility_range_begin = FINE
			shade.visibility_range_end = far
			parent.add_child(shade,true)
		parent.add_child(mi,true)
