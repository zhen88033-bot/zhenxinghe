extends "res://脚本/活计.gd"
## 每一步都在真实单位坐标下发生，玩家可走开；只计件一次。
var instructions: Array[String] = []
var stage := 0
var correct := 0
var completed := false
var jkn_appointment := -1

func setup(words: Array,kind: int,count: int) -> void:
	for w in words: instructions.append(w)
	title = instructions[0]
	minutes = 1.2 if kind in [1,3,4] else 0.8
	correct = count%3 if kind==2 else count%2
	brief = instructions[1]

func step() -> String: return instructions[mini(stage+1,instructions.size()-1)]
func begin() -> void: post.unit.start_work(self)
func tick(dt: float) -> void: post.unit.work_tick(self,dt)
func clear() -> void: post.unit.clear_work(completed)
func advance() -> void:
	stage += 1
	if stage+1>=instructions.size():
		completed=true
		finish()
	else:
		post.unit.show_step(self)
		post.say(step(),6)
