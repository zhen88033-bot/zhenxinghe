extends SceneTree
## DREAM_TEST=1 XDG_DATA_HOME="$PWD/.godot/test/JKN实地" godot --headless --fixed-fps 60 --script res://工具/JKN服务实地测试.gd
## 真正主场景中的银行、保险、房产与物业园林，验证玩家不在那里时NPC仍实际办事。
const Book:=preload("res://脚本/服务预约账.gd")
var failures:=0
func _initialize():
	if not OS.has_environment("DREAM_TEST"): quit(2); return
	run.call_deferred()
func check(ok:bool,title:String):
	print("通过 " if ok else "失败 ",title)
	if not ok: failures+=1
func run():
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed
	await physics_frame
	var ui=current_scene.get_node("界面")
	var p:Player=ui.player
	ui.travel.arrange(true)
	ui.day_night.running=false
	ui.day_night.date=DayNight.day_of(2026,10,14)
	ui.day_night.hour=11
	ui.day_night.weather_mode=2
	p.life.data.erase("trade")
	p.life.data.enabled=false
	var initial_cash:int=p.life.data.cash
	var initial_bank:int=p.life.data.bank
	var units: Array=ui.travel.city.units.filter(func(v):return v.name=="星华里银行柜台" or (v.trade=="商务外勤" and v.kind<=2) or v.trade in ["房地产","园林环境"])
	check(units.size()==6,"JKN六处真实现场单位")
	# 玩家在银行外街道活动，其它现场依然按自己的节奏承接服务。
	var bank:Node3D=units.filter(func(v):return v.name=="星华里银行柜台")[0]
	p.global_position=bank.to_global(Vector3(0,.25,40))
	p.velocity=Vector3.ZERO
	for i in 60*65:
		await physics_frame
		if i%60==0 and units.all(func(u):return u.post.row().get("jkn_service",{}).get("npc",0)>=1): break
	for u in units:
		var row:Dictionary=u.post.row()
		check(row.get("jkn_service",{}).get("npc",0)>=1 and row.owed==0 and Book.valid(row),"离屏独立办单与存档 "+String(u.name))
		if u.trade in ["房地产","园林环境"]:
			check(u.completed.any(func(v):return v),"真实修复状态 "+String(u.name))
	check(p.life.data.cash==initial_cash and p.life.data.bank==initial_bank,"NPC办事不动玩家钱")
	print("JKN真实测试失败数 ",failures)
	quit(1 if failures else 0)
