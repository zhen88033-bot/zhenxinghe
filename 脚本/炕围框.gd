@tool
extends StyleBox
## 照炕围画画的面板框：外墨线、色带、内墨线，再留一道纸边和一根细墨线。色带跟季节换。

const SEASONS := [Color("6e8b3d"), Color("3e7b67"), Color("a8642a"), Color("2e4a7d")]  # 春柳芽 夏石绿 秋赭石 冬群青
@export var paper := Color("efe6d2")
@export var ink := Color("23201c")
@export var band := Color("2e4a7d"):
	set(v):
		band = v
		emit_changed()

func season(index: int) -> void:
	band = SEASONS[clampi(index, 0, 3)]

func _draw(ci: RID, rect: Rect2) -> void:
	for layer in [[0.0, ink], [2.0, band], [8.0, ink], [10.0, paper], [14.0, ink], [15.5, paper]]:
		RenderingServer.canvas_item_add_rect(ci, rect.grow(-layer[0]), layer[1])
