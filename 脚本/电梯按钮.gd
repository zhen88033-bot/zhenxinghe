class_name LiftButton
extends StaticBody3D
## 电梯的一个按钮：门厅里叫电梯，轿厢里选楼层。

@export var text := "叫电梯"
@export var stop := 0  ## 第几个停站
@export var lift: Lift

func prompt() -> String:
	return text

func use() -> void:
	$声音.play()
	lift.call_to(stop)
