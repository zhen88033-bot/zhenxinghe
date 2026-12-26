extends Control
## 当面谈事：对方说一句，底下几句能回的，按 1、2、3。不停钟、不锁人，走开几步就算不谈了。
const Look := preload("res://脚本/界面样式.gd")
const WIDE := 620.0
var hud
var who := ""
var line := ""
var options := []
var _act := Callable()     # 选了第几句
var _near := Callable()    # 人还在跟前没有

func setup(owner_hud) -> void:
	hud = owner_hud
	name = "问答"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()

func ask(speaker: String, words: String, answers: Array, act: Callable, near: Callable) -> void:
	who = speaker
	line = words
	options = answers
	_act = act
	_near = near
	show()
	queue_redraw()

func close() -> void:
	options = []
	hide()

func asking() -> bool: return visible and not options.is_empty()

func key(code: int) -> bool:
	if not asking(): return false
	var i := [KEY_1,KEY_2,KEY_3].find(code)
	if i<0: return false
	if i<options.size():
		var act := _act
		close()   # 答完可能接着问下一句，先收起来
		act.call(i)
	return true

func _process(_dt: float) -> void:
	if not visible: return
	var p: Player = hud.player
	if p.locked or p.riding or p.held or not _near.call(): close()

func _wrap(words: String, width: float, px: int) -> PackedStringArray:
	var r := PackedStringArray()
	var now := ""
	for ch in words:
		if Look.FONT.get_string_size(now+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width and not ch in "，。？！、：":
			r.append(now)
			now = ""
		now += ch
	if now: r.append(now)
	return r

func _draw() -> void:
	var rows := _wrap(hud.touch.words(line) if hud.touch else line,WIDE-44,21)
	var h := 52+rows.size()*30+options.size()*34+10
	var box := Rect2((size.x-WIDE)/2,150 if hud.touch else size.y*0.93-h-44,WIDE,h)
	Look.slip(self,box)
	draw_rect(Rect2(box.position,Vector2(WIDE,34)),Look.BLUE)
	draw_string(Look.FONT,box.position+Vector2(20,24),who,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Look.SLIP)
	var y := box.position.y+64
	for r in rows:
		draw_string(Look.FONT,Vector2(box.position.x+22,y),r,HORIZONTAL_ALIGNMENT_LEFT,-1,21,Look.INK)
		y += 30
	y += 8
	for i in options.size():
		var at := Vector2(box.position.x+22,y-21)
		draw_rect(Rect2(at,Vector2(28,27)),Look.RED)
		draw_string(Look.FONT,at+Vector2(0,20),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,28,18,Look.SLIP)
		draw_string(Look.FONT,at+Vector2(42,20),options[i],HORIZONTAL_ALIGNMENT_LEFT,-1,19,Look.INK)
		y += 34
