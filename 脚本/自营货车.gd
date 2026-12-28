extends "res://脚本/街车驾驶.gd"
## 始终存在的待售实车。独立 model 让原车队油量/维修账不与公车混用。
var company
func prompt()->String:
	return "驾驶自营货车" if company and company.owns() else "待售货车 · 到车场负责人处购置"
func use()->void:
	if not company or not company.owns():
		if company:company.logistics.say("这辆车尚未购置。去车场经营登记台找负责人。")
		return
	super()

func _life_state()->Dictionary:
	return rider.life.vehicle(model) if rider and rider.life.data.enabled and company and company.owns() else {}

func mount(p:Player,smooth:=true)->void:
	# 原街车（租用）不登记资产；自营车建立独立车辆状态并保留。
	if company and company.owns():p.life.vehicle(model)
	super(p,smooth)
	if company and company.owns():p.life.data.car=model
