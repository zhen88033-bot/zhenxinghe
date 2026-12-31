extends RefCounted
## 市区、校园共用的树。走近看是一片片叶子，远一点换成同一棵树的简化版。网格由 工具/行道树.gd 预先烘焙。
const FINE := 38.0   # 多近才用细模
const FADE := 3.0
const PLAIN := 110.0  # 再远一片片叶子连一个像素都不到，换成和整片远树一样的那份
const Lod := preload("res://脚本/减面.gd")
const Props := preload("res://脚本/街边造型.gd")

## at 是树根的位置，缩放和转角都在 basis 里。far 是简化版画到多远，0 表示一直画
static func plant(parent: Node3D,at: Transform3D,far := 0.0, suffix := "",on_break := Callable()) -> void:
	var models := []
	var kind := absi(hash(at.origin.snapped(Vector3.ONE*0.01)))%3
	for near: bool in [true,false]:
		var mi := MeshInstance3D.new()
		mi.name = ("树" if near else "树远")+suffix
		mi.mesh = load("res://资源/网格/枝叶%d.res"%kind) if near else Lod.load_mesh("res://资源/网格/枝叶中%d.res"%kind)
		mi.transform = at
		if near:
			mi.visibility_range_end = FINE
			mi.visibility_range_end_margin = FADE
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var shade := MeshInstance3D.new()  # 影子用简化版投，省一大半面数
			shade.name = "树影"+suffix
			shade.mesh = Lod.load_mesh("res://资源/网格/枝叶中%d.res"%kind)
			shade.transform = at
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			shade.visibility_range_end = FINE
			shade.visibility_range_end_margin = FADE
			parent.add_child(shade,true)
			models.append(shade)
		else:
			mi.visibility_range_begin = FINE
			mi.visibility_range_begin_margin = FADE
			mi.visibility_range_end = minf(PLAIN,far) if far else PLAIN
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var shade := MeshInstance3D.new()  # 远处的影子只看得出一团，用最省的那份投
			shade.name = "树远影"+suffix
			shade.mesh = Lod.load_mesh("res://资源/网格/枝叶远.res")
			shade.transform = at
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			shade.visibility_range_begin = FINE
			shade.visibility_range_end = far
			parent.add_child(shade,true)
			models.append(shade)
			if far==0 or far>PLAIN:
				var plain := MeshInstance3D.new()
				plain.name = "树更远"+suffix
				plain.mesh = shade.mesh
				plain.transform = at
				plain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				plain.visibility_range_begin = PLAIN
				plain.visibility_range_end = far
				parent.add_child(plain,true)
				models.append(plain)
		parent.add_child(mi,true)
		models.append(mi)
	trunk(parent,at,0.24,_fell.bind(models,on_break))

static func _fell(models: Array,on_break: Callable) -> Mesh:
	if on_break.is_valid(): on_break.call()
	for model in models: model.hide()
	return models[1].mesh

# 圆柱只包主干，随树的缩放变化，树冠下仍能通行。
static func trunk(parent: Node3D,at: Transform3D,radius := 0.24,detach := Callable()) -> void:
	var girth := at.basis.x.length()
	var tall := 3.0*at.basis.y.length()
	var body := Props.body(parent) as Props.Breakable
	var id := Props.add_shape(body,Props.pillar(radius*girth,tall),Transform3D(Basis.IDENTITY,at.origin+Vector3.UP*tall/2))
	body.register([id],"树",at,detach)
