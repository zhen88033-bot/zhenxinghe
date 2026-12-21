@tool
extends StyleBox
## 梦里的签条：一块蓝印花布，撒着白点，边上一圈白线针脚。醒着用麻纸，入梦就换成它。

@export var cloth := Color("1b2340")
@export var thread := Color("e9e4d6")
@export var inset := 6.0
@export var dots := true

func _draw(ci: RID, rect: Rect2) -> void:
	RenderingServer.canvas_item_add_rect(ci, rect, cloth)
	if dots:
		# 印花：错开排的小白点，不碰到针脚。
		var area := rect.grow(-inset - 4)
		var row := 0
		var y := area.position.y + 4
		while y < area.end.y:
			var x := area.position.x + (9.0 if row % 2 else 0.0) + 4
			while x < area.end.x:
				RenderingServer.canvas_item_add_circle(ci, Vector2(x, y), 1.3, Color(thread, 0.16))
				x += 18
			y += 15
			row += 1
	# 针脚：四条边各画一串短线。
	var r := rect.grow(-inset)
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var length := a.distance_to(b)
		var dir := (b - a) / maxf(length, 1)
		var t := 0.0
		while t < length:
			RenderingServer.canvas_item_add_line(ci, a + dir * t, a + dir * minf(t + 6, length), thread, 1.5, true)
			t += 10
