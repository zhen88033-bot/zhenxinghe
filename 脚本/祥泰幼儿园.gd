extends "res://脚本/幼儿园.gd"
## 星河幼儿园：东影北路东侧，原点在西门。只参考祥泰花园一带的区位，园舍和院落为虚构。
## 人生里上幼儿园就在这儿，一天的安排在 人生幼儿园.gd。

func _ready() -> void:
	var parent := get_parent() as City
	parent.clear_site(transform.translated_local(Vector3(18,0,0)), Vector2(36,32))
	begin(parent,"星河幼儿园",0)
