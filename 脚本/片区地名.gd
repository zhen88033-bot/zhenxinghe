extends Area3D
## 各片初中的地名。校园没搭起来时也报得出名字，范围就是地块的轮廓。
var lot := PackedVector2Array()

func contains_local(p: Vector3) -> bool: return p.y>-2 and p.y<60 and Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),lot)
