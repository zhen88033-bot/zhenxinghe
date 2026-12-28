extends SceneTree
## DREAM_TEST=1 godot --headless --script res://工具/朋友聚会账测试.gd
const Book:=preload("res://脚本/手机账.gd")
const Meetup:=preload("res://脚本/朋友聚会.gd")
class Life:
	var data:Dictionary={}
class CityFixture:
	var a:Dictionary={"guest":0,"date":"望山路"}
	var world:Dictionary={"day_night":{"date":20000,"hour":11.0},"player":{"life":Life.new()}}
var fails:=0
func check(ok:bool,word:String) -> void:
	print("通过 " if ok else "失败 ",word)
	if not ok:fails+=1
func _initialize() -> void:
	if not OS.has_environment("DREAM_TEST"):quit(2);return
	var c:=CityFixture.new()
	var m:=Meetup.new()
	m.city=c
	check(Book.valid(Book.fresh()),"旧手机账合法")
	check(m.state().is_empty(),"旧预约未擅自扣款")
	m._adopt()
	var s:Dictionary=m.state()
	check(s.start==20000*1440+18*60 and s.end==20000*1440+23*60 and s.stage==0,"旧夜市预约转换为当天实际时间窗口")
	check(s.with=="城市熟人:0" and s.owner=="free-exploration","稳定人物身份")
	check(Book.valid(Book.of(c.world.player.life.data)),"预约档通过手机验证")
	check(not m._open(s),"提前到场不完成")
	c.world.day_night.hour=18
	check(m._open(s),"准时进入营业时段")
	c.world.day_night.hour=23
	check(not m._open(s),"到期不可进行")
	m._adopt()
	check(m.state().start==20001*1440+18*60,"闭市预约次日")
	c.a.date="河畔营地";c.world.day_night.hour=12
	m._adopt();s=m.state()
	check(s.start==20000*1440+9*60 and s.end==20000*1440+18*60,"营地日间时间窗口")
	var d:=Book.of(c.world.player.life.data)
	var save:=d.duplicate(true)
	save.meetup.stage=2;save.meetup.bites=1
	check(Book.valid(save),"已付款、吃过一口阶段可保存")
	save.meetup.bites=3
	check(not Book.valid(save),"拒绝无效进度")
	save.meetup.bites=0;save.meetup.with="匿名路人"
	check(not Book.valid(save),"拒绝无效身份")
	save.meetup.with="城市熟人:0";save.meetup.end+=24
	check(not Book.valid(save),"拒绝无效约定日期窗口")
	print("聚会账失败数 ",fails)
	quit(fails)
