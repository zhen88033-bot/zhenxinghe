extends SceneTree
const Unit := preload("res://脚本/政务与监管.gd")
const Work := preload("res://脚本/政务与监管活计.gd")
class Ground extends Node3D:
	func clear_site(_at: Transform3D,_extent: Vector2): pass
class Job:
	var unit
	var player
	var count := 0
	func say(_msg: String): pass
	func finished(_piece): count += 1
var p: Player
var checks := 0
var failures := 0
func _initialize() -> void:
	run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ",label)
func face(u: Node3D, spot: StaticBody3D) -> void:
	p.global_position=spot.global_position+u.global_basis.z*1.75
	p.global_position.y=u.global_position.y+0.25
	var d: Vector3 = (spot.get_child(0).global_position-p.eye()).normalized()
	p.look_to(atan2(-d.x,-d.z),asin(d.y))
	for i in 3: await physics_frame
	p._find_target()
func run() -> void:
	var holder := Ground.new()
	root.add_child(holder)
	p = preload("res://场景/玩家.tscn").instantiate()
	holder.add_child(p)
	p.set_physics_process(false)
	for inspect in [false,true]:
		var u := Unit.new()
		u.inspect=inspect
		u.boss="测试"
		holder.add_child(u)
		u.position.x = 24 if inspect else 0
		u.build()
		u.player=p
		u.post.player=p
		u.post.unit=u
		u.chief.actor.position=u.chief.at
		u.carry.setup(p)
		check(u.points.size()==3,"三实体台面")
		check(u.route_points.size()==(2 if inspect else 3),"分类分格")
		check(u.packet!=null and u.board!=null,"样本和提示牌")
		for i in 3:
			var a := Work.new()
			a.setup(inspect,i)
			var j := Job.new()
			j.unit=u
			j.player=p
			a.post=j
			u.post.piece=a
			u.add_child(a)
			a.begin()
			check(a.stage==0 and a.variant==i and not a.checked,"初始工作单")
			await face(u,u.points[0])
			check(p.target==u.points[0],"真实领取射线")
			u.points[0].use()
			check(a.stage==1 and not u.carry.held.is_empty(),"实物携带")
			a.drop_packet()
			check(u.packet.visible and u.carry.held.is_empty(),"放下")
			u.packet_spot.use()
			check(not u.packet.visible and not u.carry.held.is_empty(),"捡回")
			await face(u,u.points[1])
			check(p.target==u.points[1],"真实核验射线")
			u.points[1].use()
			p.touch_keys[KEY_E]=1.0
			a.tick(0.4)
			check(a.elapsed>0 and a.stage==1,"保持进度")
			p.touch_keys.erase(KEY_E)
			a.tick(0.1)
			check(a.elapsed==0,"松手复位")
			u.points[1].use()
			p.touch_keys[KEY_E]=1.0
			a.tick(1.2)
			p.touch_keys.erase(KEY_E)
			check(a.stage==2,"核验完成")
			var correct := (0 if i==0 else 1) if inspect else i
			var wrong := (correct+1)%u.route_points.size()
			u.route_points[wrong].use()
			check(a.stage==2 and j.count==0,"错格不计件")
			await face(u,u.route_points[correct])
			check(p.target==u.route_points[correct],"真实交接射线")
			u.route_points[correct].use()
			check(a.over and j.count==1 and u.filed[correct].visible and u.carry.held.is_empty(),"结单回执")
			u.post.piece=null
			u.clear_order()
			a.free()
		u.post.free()
	print("政务轻测：",checks," assertions, failures ",failures)
	holder.free()
	quit(1 if failures else 0)
