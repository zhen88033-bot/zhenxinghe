class_name Pillow
extends StaticBody3D
## 星河枕：按 E 枕上去就入梦，机制在 脚本/枕河.gd。摆的时候让 +Z 朝脚那头。

func prompt() -> String:
	var d := _dream()
	return d.prompt() if d else "枕头"

func use() -> void:
	var d := _dream()
	if d: d.sleep(self)

## 躺下以后眼睛在哪、脸朝哪
func eye() -> Vector3:
	return $眼睛.global_position

func yaw() -> float:
	return $眼睛.global_rotation.y

func _dream() -> Dream:
	return get_tree().get_first_node_in_group("枕河") as Dream
