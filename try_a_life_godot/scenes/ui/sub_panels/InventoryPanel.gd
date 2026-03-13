extends Control

var list_container: VBoxContainer
var inner_panel: Panel

func _ready():
	_build_layout()
	hide() 

func _build_layout():
	# 1. 设置自身为全屏，并阻挡鼠标穿透
	self.set_anchors_preset(Control.PRESET_FULL_RECT)
	self.mouse_filter = Control.MOUSE_FILTER_STOP
	
	# 2. 生成半透明黑底遮罩
	var bg_dim = ColorRect.new()
	bg_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_dim.color = Color(0, 0, 0, 0.6)
	add_child(bg_dim)
	
	# 3. 点击黑底任意位置关闭弹窗
	var bg_btn = Button.new()
	bg_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_btn.flat = true
	bg_btn.pressed.connect(close_panel)
	add_child(bg_btn)
	
	# 4. 生成居中的主面板
	inner_panel = Panel.new()
	inner_panel.custom_minimum_size = Vector2(400, 600)
	inner_panel.size = Vector2(400, 600)
	inner_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	inner_panel.self_modulate = Color(0.1, 0.1, 0.15, 0.98)
	add_child(inner_panel)
	
	var vbox = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.set_offset(SIDE_LEFT, 20); vbox.set_offset(SIDE_TOP, 20)
	vbox.set_offset(SIDE_RIGHT, -20); vbox.set_offset(SIDE_BOTTOM, -20)
	vbox.add_theme_constant_override("separation", 15)
	inner_panel.add_child(vbox)
	
	var title = Label.new()
	title.text = "【行囊与法宝】"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	vbox.add_child(title)
	
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)
	
	list_container = VBoxContainer.new()
	list_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_container.add_theme_constant_override("separation", 10)
	scroll.add_child(list_container)
	
	var close_btn = Button.new()
	close_btn.text = "关闭行囊"
	close_btn.custom_minimum_size = Vector2(0, 50)
	close_btn.pressed.connect(close_panel) # 【修复】显式绑定关闭函数
	vbox.add_child(close_btn)

func open_panel():
	_refresh_list()
	show()
	inner_panel.scale = Vector2(0.8, 0.8)
	create_tween().tween_property(inner_panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func close_panel():
	if EventBus: EventBus.play_sfx.emit("click")
	hide()

func _refresh_list():
	for child in list_container.get_children(): child.queue_free()
	
	var items = GameManager.inventory
	if items.is_empty():
		var empty_lbl = Label.new()
		empty_lbl.text = "空空如也..."
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list_container.add_child(empty_lbl)
		return
		
	for item in items:
		var item_lbl = RichTextLabel.new()
		item_lbl.bbcode_enabled = true
		item_lbl.fit_content = true
		
		var name_str = item.get("name", "未知物品")
		var desc_str = item.get("description", "没有描述")
		var type_str = "消耗品" if item.get("type") == "consumable" else "永久"
		var count_str = ("x" + str(item.get("uses", 1))) if item.get("type") == "consumable" else ""
		
		item_lbl.text = "[color=#ffd700]【" + name_str + "】[/color] " + count_str + " (" + type_str + ")\n" + "[color=#a0a0a0]" + desc_str + "[/color]"
		list_container.add_child(item_lbl)
