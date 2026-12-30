extends PanelContainer
signal chosen(options: Dictionary)
signal back
const Room := preload("res://脚本/同游房间.gd")
var address := LineEdit.new()
var port := LineEdit.new()
var message := Label.new()
var host := Button.new()
var join := Button.new()

func _ready() -> void:
	name = "同游入口"
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size.x = 660
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("102344")
	paper.set_content_margin_all(36)
	paper.set_corner_radius_all(14)
	add_theme_stylebox_override("panel",paper)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",16)
	add_child(box)
	var title := Label.new()
	title.text = "星兜沟同游　·　最多 8 人"
	title.add_theme_font_size_override("font_size",32)
	box.add_child(title)
	var info := Label.new()
	info.text = "步行、跑跳和东院西院的门可同步，固定午后。\n人生、经济、载具与其他互动关闭，不读写单机存档。\n仅限可信网络，同版本直连 UDP，无密码、无中继。\n跨网需可达地址，NAT 可能阻断连接。"
	info.add_theme_font_size_override("font_size",20)
	box.add_child(info)
	var row := HBoxContainer.new()
	box.add_child(row)
	address.text = "127.0.0.1"
	address.max_length = 15
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	port.text = "38245"
	port.max_length = 5
	port.custom_minimum_size.x = 142
	row.add_child(address)
	row.add_child(port)
	message.text = "创建填本机 IPv4，加入填主机 IPv4。127.0.0.1 仅限本机。"
	message.add_theme_font_size_override("font_size",18)
	message.modulate = Color("ffcf89")
	box.add_child(message)
	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	var cancel := Button.new()
	for b in [host,join,cancel]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(b)
	host.text = "创建房间"
	join.text = "加入房间"
	cancel.text = "返回"
	host.pressed.connect(_choose.bind(true))
	join.pressed.connect(_choose.bind(false))
	cancel.pressed.connect(back.emit)
	for label in [title,info,message]: label.add_theme_color_override("font_color",Color.WHITE)
	reset_size()
	position = (get_viewport_rect().size-size)*.5
	address.grab_focus()

func _choose(hosting: bool) -> void:
	var ip := address.text.strip_edges()
	if not Room.valid_address(ip,port.text):
		message.text = "请填写有效 IPv4 和 1024–65535 端口"
		return
	if hosting and not IP.get_local_addresses().has(ip) and ip != "127.0.0.1":
		message.text = "创建房间请填本机网卡地址"
		return
	chosen.emit({"host":hosting,"ip":ip,"port":port.text.to_int()})

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"): back.emit()
