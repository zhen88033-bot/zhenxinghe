extends CanvasLayer
## 头两次亲历的眼睛：出生那天只有脸那么近的东西看得清，远处是一团团淡淡的光；两个半月时远处还有一点虚。
## 过了四个多月就看清了。「设置 · 操控」里能关掉，免得头晕。挂在 抱娃.gd 下面。
const CLEAR := 4.5 / 12      ## 几岁就全看清了
const NEAR := .75            ## 刚出生时多近的东西还清楚

var life
var player: Player
var haze := 0.0              # 现在糊几成
var _lens := CameraAttributesPractical.new()
var _pane := ColorRect.new()

func setup(owner_life) -> void:
	life = owner_life
	player = life.player
	name = "新生儿视野"
	layer = -99
	_pane.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pane.material = ShaderMaterial.new()
	_pane.material.shader = preload("res://着色器/新生儿视野.gdshader")
	add_child(_pane)
	_lens.dof_blur_far_enabled = true
	hide()

func _exit_tree() -> void:
	if is_instance_valid(player) and player.cam.attributes == _lens: player.cam.attributes = null

## 这个月龄该糊几成：出生那天是一，两个半月不到三成
static func blur_at(years: float) -> float:
	return pow(clampf(1.0 - years / CLEAR, 0, 1), 1.6)

func _process(_dt: float) -> void:
	var on: bool = life.active() and life.s.alive and player.baby != null and not player.third_person and life.hud.settings.v.get("newborn", true)
	haze = blur_at(life.years()) if on else 0.0
	visible = haze > .01
	if not visible:
		if player.cam.attributes == _lens: player.cam.attributes = null
		return
	player.cam.attributes = _lens
	# 眼睛只够得着抱着你的那张脸，再远就化开了
	_lens.dof_blur_far_distance = lerpf(5.0, NEAR, sqrt(haze))
	_lens.dof_blur_far_transition = lerpf(6.0, 1.3, sqrt(haze))
	_lens.dof_blur_amount = .22 * sqrt(haze)
	_pane.material.set_shader_parameter("haze", haze)
