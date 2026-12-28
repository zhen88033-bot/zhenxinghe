extends SceneTree
const S:=preload("res://脚本/人生档案.gd")
const F:=preload("res://脚本/人生家庭账.gd")
const Supply:=preload("res://脚本/供货链账.gd")
var fails:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,t:String)->void:
	print("PASS " if ok else "FAIL ",t)
	if not ok:fails+=1
func frames(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	change_scene_to_file("res://场景/主场景.tscn")
	await scene_changed;await frames(10)
	var ui=current_scene.get_node("界面")
	var p:Player=ui.player;var world:Travel=ui.travel;var story=ui.life_story
	world.arrange(true);world.day_night.running=false;world.day_night.hour=10.0
	var day:int=world.day_night.date
	var s:=S.born(19,day-80*365);s.track="退休";s.partner="林安安";s.married=true;s.kids=1;s.last=day-1
	var f:=F.ensure(s,day)
	f.children[0].born=day-40*365
	var child:Dictionary=f.children[0].duplicate()
	p.life.data.story=s;p.life.data.cash=300;p.life.data.bank=120;p.life.data.enabled=true
	story._restored();await frames(10)
	ui.freight.auto=false;ui.freight.supply.auto=false
	check(Supply.deposit(p.life,"c9","display",2,"inherit-real-world-fixture",day*24),"fixture existing world stock")
	var before:Dictionary=s.home.duplicate(true)
	s.alive=false;s.cause="自然离世";story._show_review()
	check(story.opened and story.page=="回顾" and "继承0" in story.actions,"review visible adult child option")
	print("Invoking actual inheritance")
	story.run("继承0")
	print("Inheritance invoked")
	for i in 1200:
		if story.s.alive and story.s.name==child.name and not p.locked and not world._busy:break
		await physics_frame
	check(story.s.alive and story.s.name==child.name and story.s.born==child.born,"real next generation now controls actual existing adult child")
	print("Inheritance values ",p.life.data.cash," bank ",p.life.data.bank," stock ",Supply.available(p.life,"c9","display")," supply ",Supply.data(p.life,false))
	check(p.life.data.cash==300 and p.life.data.bank==120 and Supply.available(p.life,"c9","display")==2,"family assets and actual world inventory survive")
	check(story.s.home==before and not story.s.has("career") and S.valid(story.s),"same residence, distinct valid personal history")
	check(not story.opened and not paused and not p.locked,"free exploration restored after inheritance choice")
	print("INHERITANCE failure ",fails);quit(0 if fails==0 else 1)
