extends SceneTree
const Book:=preload("res://脚本/人生旅行账.gd")
const Story:=preload("res://脚本/人生档案.gd")
var ok:=0
var fail_n:=0
func _initialize()->void:run.call_deferred()
func check(v:bool,label:String)->void:
	print("PASS " if v else "FAIL ",label)
	if v:ok+=1
	else:fail_n+=1
func run()->void:
	var day:=DayNight.day_of(2027,9,7)
	var s:=Story.born(73,day-int(65*365.25));s.track="退休"
	check(Story.valid(s) and not s.has("travel_life"),"legacy save")
	check(Book.record(s,day,"铁路","枕川东站"),"actual destination recorded")
	check(not Book.record(s,day,"铁路","枕川东站"),"duplicate arrival not counted")
	check(Book.record(s,day,"铁路","枕川站"),"distinct return destination")
	check(Book.record(s,day+1,"航空观光","素塔机场（往返）"),"same airport sight-seeing route honest")
	check(s.travel_life.total==3 and s.travel_life.retired==3,"retirement lifetime trip counts")
	check(not Book.record(s,day,"铁路","其他站"),"rewound day not creating trips")
	check(not Book.record(s,day+2,"购票","枕川站"),"purchase not travel")
	check(Story.valid(s),"complete real story valid")
	var bad:=s.duplicate(true);bad.travel_life.total=100
	check(not Story.valid(bad),"fake journey totals refused")
	var youth:=Story.born(401,day-int(25*365.25));youth.track="工作";Book.record(youth,day,"铁路","枕川东站")
	check(youth.travel_life.total==1 and youth.travel_life.retired==0,"youth trip history distinct from retired travel")
	check(not Book.record({},day,"铁路","枕川站"),"free exploration does not invent life profile")
	print("LIFE TRAVEL ",ok," pass / ",fail_n," fail")
	quit(fail_n)
