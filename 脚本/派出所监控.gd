extends Node3D
## 值班室的监控墙：六块屏都是街上、院里真的画面。人进了值班室才拍，几块屏轮着刷新，省得拖慢。
## 对准哪块按 E，那一路的镜头就转一把。最后一路平常看办公区，有警情时切到现场。
const Spot := preload("res://脚本/人生互动.gd")
const FONT := preload("res://资源/字体.tres")
const SIZE := Vector2i(384,232)
const TURN := [0.0,0.35,0.7,0.35,0.0,-0.35,-0.7,-0.35]
## [名字, 镜头在哪, 看哪]，派出所的坐标
const EYES := [
	["院门",Vector3(15.6,4.0,15.5),Vector3(8.5,0.8,24)],
	["前院",Vector3(-5.5,4.4,1.9),Vector3(9,0.3,8)],
	["大厅",Vector3(7.5,3.35,-1.5),Vector3(-2.5,0.8,-6.5)],
	["人行道北",Vector3(5,4.4,20.6),Vector3(-12,0.6,23.8)],
	["人行道南",Vector3(15,4.4,20.6),Vector3(33,0.6,23.0)],
	["办公区",Vector3(7.5,3.35,-9.5),Vector3(-2,0.9,-12.6)]]

var station: Node3D
var watching := false
var _views: Array[SubViewport] = []
var _cams: Array[Camera3D] = []
var _names: Array[Label3D] = []
var _turn := [0,0,0,0,0,0]
var _yaw := [0.0,0.0,0.0,0.0,0.0,0.0]
var _screens: Array[MeshInstance3D] = []
var _clock := 0.0
var _turned := 0

func build() -> void:
	name = "监控墙"
	for n in 6:
		var i := n%3
		var j := 1-n/3
		var view := SubViewport.new()
		view.size = SIZE
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		view.positional_shadow_atlas_size = 0
		view.mesh_lod_threshold = 6.0
		view.gui_disable_input = true
		view.handle_input_locally = false
		add_child(view)
		var cam := Camera3D.new()
		cam.fov = 68
		cam.far = 130
		view.add_child(cam)
		cam.current = true
		_views.append(view)
		_cams.append(cam)
		var at := Vector3(-13.2+i*1.15,1.875+j*0.72,-13.79)
		var glass := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.98,0.592)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color("1b2226")
		quad.material = m
		glass.mesh = quad
		glass.position = at
		glass.visibility_range_end = 30
		add_child(glass)
		_screens.append(glass)
		var l := Label3D.new()
		l.font = FONT
		l.font_size = 48
		l.pixel_size = 0.075/48
		l.outline_size = 16
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.position = at+Vector3(-0.47,0.24,0.004)
		l.visibility_range_end = 12
		add_child(l)
		_names.append(l)
		Spot.make(self,at+Vector3(0,-0.3,0.03),Vector3(1.0,0.6,0.12),"",_pan.bind(n)).words = func() -> String: return "转一转「%s」的镜头"%_title(n)

func _title(n: int) -> String:
	return station.cases.label if n==5 and station.cases.open else EYES[n][0]

func _pan(n: int) -> void: _turn[n] = (_turn[n]+1)%TURN.size()

func _aim(n: int) -> void:
	var from: Vector3 = EYES[n][1]
	var to: Vector3 = EYES[n][2]
	if n==5 and station.cases.open:
		var c = station.cases
		from = c.spot*Vector3(7,5.5,8)
		to = c.spot*Vector3(-1,0.8,0)
	var d := (to-from).rotated(Vector3.UP,_yaw[n])
	var world: Transform3D = station.global_transform
	_cams[n].look_at_from_position(world*from,world*(from+d),Vector3.UP)

func tick(dt: float, here: Vector3) -> void:
	var now := here.x<-7.6 and here.x>-14 and here.z<-7.5 and here.z>-14 and here.y<3.4
	if now!=watching:
		watching = now
		for n in 6:
			var m: StandardMaterial3D = _screens[n].mesh.material
			if now:
				m.albedo_color = Color.WHITE
				m.albedo_texture = _views[n].get_texture()
				m.albedo_texture_force_srgb = true
			else:   # 人走了就黑屏，不留一张旧画面
				m.albedo_texture = null
				m.albedo_color = Color("1b2226")
			_names[n].visible = now
	station.cases.watched = now and station.cases.open
	if not now: return
	for n in 6: _yaw[n] = move_toward(_yaw[n],TURN[_turn[n]],dt*0.6)
	_clock -= dt
	if _clock>0: return
	_clock = 0.16   # 一块屏一秒刷一回，跟真监控差不多；再快就拖帧
	_turned = (_turned+1)%6
	_aim(_turned)
	_views[_turned].render_target_update_mode = SubViewport.UPDATE_ONCE
	_names[_turned].text = _title(_turned)+"  %02d:%02d"%[int(station.travel.day_night.hour),int(fposmod(station.travel.day_night.hour,1.0)*60)]
