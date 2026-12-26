extends Node
## 一件活。各行业自己的活继承它：begin 摆好场面，tick 每步推进，到头了叫 finish，半路撂下叫 drop。
## 活不锁人：手里的东西随时能放，人走远了由同事接着干，干完的照样算钱。
var post                   # 岗位.gd
var title := ""            # 叫什么
var brief := ""            # 派活时怎么交代
var minutes := 1.0         # 预计要几分钟（现实时间），工钱按它算
var twist := ""            # 这回带的变数
var spent := 0.0           # 干了多久，秒
var over := false

func begin() -> void: pass
func tick(_dt: float) -> void: pass
## 收拾场面，做完和撂下都会叫
func clear() -> void: pass
## 干活的地方，世界坐标；离开它太远就算走开了
func where() -> Vector3: return post.unit.global_position
## 问起来怎么说：眼下该干什么
func step() -> String: return brief

func finish() -> void:
	if over: return
	over = true
	clear()
	post.finished(self)

func drop() -> void:
	if over: return
	over = true
	clear()
