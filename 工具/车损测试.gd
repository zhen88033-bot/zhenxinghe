extends SceneTree

var failed := 0
func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	if not ok:
		push_error(label)
		failed += 1

func run():
	if OS.get_environment("DREAM_TEST")!="1":
		quit(2)
		return
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(.2,4,6)
	wall.add_child(shape)
	root.add_child(wall)
	for key in ["跑车","皮卡","流星","逐日","破晓","私家车","轿车","两厢","越野","面包"]:
		var v: DriveVehicle
		if key in ["轿车","两厢","越野","面包"]:
			v = preload("res://脚本/街车驾驶.gd").of(key)
		else:
			v = load("res://物件/%s.tscn"%("跑车" if key=="私家车" else key)).instantiate()
			if key=="私家车": v.model=key
		root.add_child(v)
		var body: MeshInstance3D = v.get_node("车架/车身")
		var src := body.mesh
		var fx = v.damage_fx
		v.condition=10
		fx._process(.1)
		check(fx.age<0 and fx.plume!=null and body.mesh!=src,key+" 低车况冒烟不自燃")
		v.service()
		fx._process(.1)
		check(body.mesh==src and fx.plume==null,key+" 修复")
		wall.position.x=v._shape.position.x+v._shape.shape.size.x*.5+.14
		await physics_frame
		v.condition=40
		v.speed=36
		v._roll(1.0/60,1)
		check(fx.age>=0,key+" 撞墙点燃")
		fx._process(2)
		check(fx.flame!=null,key+" 起火")
		fx.restore(5.9)
		fx._process(.2)
		check(fx.burst!=null and v.condition==0,key+" 爆炸")
		fx.restore(6.3)
		check(fx.burst==null,key+" 读档不重复爆炸")
		fx._process(6)
		check(fx.get_child_count()==0 and body.mesh!=src,key+" 熄火保留车损")
		v.condition=15
		fx._process(.1)
		check(fx.age<0,key+" 救援")
		v.impact_damage(7)
		v.service()
		fx._process(8)
		check(v.condition==100 and body.mesh==src and fx.get_child_count()==0,key+" 中断起火")
		v.free()
	print("车损测试 10 车型，失败 ",failed)
	quit(int(failed>0))
