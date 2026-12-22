extends SceneTree
## 车撞上大型物体后要能脱身。用 --headless --fixed-fps 60 运行。
var failed := false
var wall: StaticBody3D

func _initialize() -> void:
	OS.set_environment("DREAM_TEST","1")
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("通过 " if ok else "失败 ",label)
	if not ok: failed = true

func block(size: Vector3, at: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var s := CollisionShape3D.new()
	s.shape = BoxShape3D.new()
	s.shape.size = size
	b.add_child(s)
	b.position = at
	root.add_child(b)
	return b

func go(v: DriveVehicle, gas: float, turn: float, n: int) -> void:
	for i in n:
		await physics_frame
		v.drive(gas,turn,false,1.0/60)

func reset(v: DriveVehicle, at: Vector3, yaw: float, speed := 0.0) -> void:
	v.park(Transform3D(Basis(Vector3.UP,yaw),at))
	v.service()
	v.speed = speed
	await physics_frame

const Body := preload("res://脚本/公交造型.gd")

func bus() -> StaticBody3D:
	var b := StaticBody3D.new()
	for q: Array in Body.walls():
		var s := CollisionShape3D.new()
		s.shape = BoxShape3D.new()
		s.shape.size = q[1]
		s.position = q[0]
		b.add_child(s)
	b.rotation.y = PI/2
	b.add_to_group(DriveVehicle.MOVING)
	root.add_child(b)
	return b

func run() -> void:
	block(Vector3(800,1,800),Vector3(0,-0.5,0))
	# 可以在 -- 后面写车名，分开同时跑
	var kinds := OS.get_cmdline_user_args()
	if kinds.is_empty(): kinds = ["三轮车","皮卡","跑车","流星","逐日","破晓"]
	for big in ["墙","公交"]:
		var wide := 1.25 if big=="墙" else Body.WIDE
		wall = block(Vector3(12,3,2.5),Vector3(0,1.5,0)) if big=="墙" else bus()
		for kind in kinds:
			var v: DriveVehicle = load("res://物件/%s.tscn" % kind).instantiate()
			root.add_child(v)
			await physics_frame
			await ram(v,big+" "+kind,wide)
			if big=="公交": await crushed(v,kind,wide)
			v.queue_free()
			await physics_frame
		wall.queue_free()
		await physics_frame
	quit(int(failed))

## 各种角度撞上长边，再试着脱身
func ram(v: DriveVehicle, title: String, wide: float) -> void:
	for deg in [5,15,30,45,60,75,90]:
		for side in [1,-1]:
			var yaw := deg_to_rad(deg) if side==1 else PI-deg_to_rad(deg)
			var dir := Basis(Vector3.UP,yaw).x
			for q in [[1,0,"接着给油"],[1,side,"给油往外打"],[-1,0,"直倒"],[-1,1,"倒车右"],[-1,-1,"倒车左"]]:
				if q[0]>0 and q[1]==0 and deg>45: continue  # 正对着顶本来就该停
				await reset(v,Vector3(0,0,wide)-dir*(7.0 if deg>20 else 5.0),yaw,8.0)
				await go(v,1,0,45)
				if q[0]<0:
					for i in 200:
						if v.speed==0: break
						await physics_frame
						v.drive(0,0,true,1.0/60)
				var p := v.global_position
				await go(v,q[0],q[1],150 if q[0]>0 else 240)  # 倒车慢，车尾还可能先顶到墙角再绕开
				var far := p.distance_to(v.global_position)
				check(far>2.5 and absf(v.global_position.y)<0.1 and not v._blocked(v.global_basis),"%s %d° %s 走 %.2f 米 速 %.2f" % [title,deg*side,q[2],far,v.speed])

## 公交压进车身，或自己开过来
func crushed(v: DriveVehicle, kind: String, wide: float) -> void:
	for depth in [0.1,0.5,1.0,1.8]:
		for nose in [true,false]:
			var half: float = v._shape.shape.size.x/2 if nose else v._shape.shape.size.z/2
			await reset(v,Vector3(0,0,wide+half-depth),PI/2 if nose else 0.0)
			await go(v,-1,0,150)
			var p := v.global_position
			await go(v,-1,0,90)
			var far := p.distance_to(v.global_position)
			check(far>2 and absf(v.global_position.y)<0.1 and not v._blocked(v.global_basis),"公交压住%s%s %.1f 米能开走 %.2f 米" % [kind,"车头" if nose else "侧面",depth,far])
	for yaw in [0.0,PI/2]:
		await reset(v,Vector3(0,0,8),yaw)
		for i in 90:
			wall.position.z += 5.0/60
			await go(v,0,0,1)
		await go(v,-1,0,60)
		var p := v.global_position
		await go(v,-1,0,90)
		check(p.distance_to(v.global_position)>2 and absf(v.global_position.y)<0.1 and not v._blocked(v.global_basis),"公交开过来顶%s（朝向 %d°）后能开走 %.2f 米" % [kind,rad_to_deg(yaw),p.distance_to(v.global_position)])
		wall.position.z = 0
