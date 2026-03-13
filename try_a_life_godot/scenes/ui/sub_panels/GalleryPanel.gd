extends Control

var list_container: VBoxContainer
var loading_lbl: Label
var inner_panel: Panel

func _ready():
	_build_layout()
	hide()

func _build_layout():
	self.set_anchors_preset(Control.PRESET_FULL_RECT)
	self.mouse_filter = Control.MOUSE_FILTER_STOP
	
	var bg_dim = ColorRect.new()
	bg_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_dim.color = Color(0, 0, 0, 0.6)
	add_child(bg_dim)
	
	var bg_btn = Button.new()
	bg_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_btn.flat = true
	bg_btn.pressed.connect(close_panel)
	add_child(bg_btn)
	
	inner_panel = Panel.new()
	inner_panel.custom_minimum_size = Vector2(460, 650)
	inner_panel.size = Vector2(460, 650)
	inner_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	inner_panel.self_modulate = Color(0.05, 0.05, 0.05, 0.98) 
	add_child(inner_panel)
	
	var vbox = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.set_offset(SIDE_LEFT, 20); vbox.set_offset(SIDE_TOP, 20)
	vbox.set_offset(SIDE_RIGHT, -20); vbox.set_offset(SIDE_BOTTOM, -20)
	inner_panel.add_child(vbox)
	
	var title = Label.new()
	title.text = "【轮回殿 - 历代英杰】"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.8, 0.8, 1.0))
	vbox.add_child(title)
	
	loading_lbl = Label.new()
	loading_lbl.text = "正在沟通天地法则(拉取数据)..."
	loading_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(loading_lbl)
	
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)
	
	list_container = VBoxContainer.new()
	list_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_container.add_theme_constant_override("separation", 20)
	scroll.add_child(list_container)
	
	var close_btn = Button.new()
	close_btn.text = "离开轮回殿"
	close_btn.custom_minimum_size = Vector2(0, 50)
	close_btn.pressed.connect(close_panel)
	vbox.add_child(close_btn)

func open_panel():
	show()
	loading_lbl.show()
	for child in list_container.get_children(): child.queue_free()
	
	inner_panel.scale = Vector2(0.8, 0.8)
	create_tween().tween_property(inner_panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	
	var result = await NetworkManager.get_leaderboard()
	_render_data(result.get("data", []))

func close_panel():
	if EventBus: EventBus.play_sfx.emit("click")
	hide()

func _render_data(leaderboard_data: Array):
	loading_lbl.hide()
	
	if leaderboard_data.is_empty():
		var empty_lbl = Label.new()
		empty_lbl.text = "轮回殿目前空空如也..."
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list_container.add_child(empty_lbl)
		return
		
	for i in range(leaderboard_data.size()):
		var data = leaderboard_data[i]
		var entry = RichTextLabel.new()
		entry.bbcode_enabled = true
		entry.fit_content = true
		
		var color = "#ffd700" if i == 0 else ("#c0c0c0" if i == 1 else "#cd7f32") 
		if i > 2: color = "#ffffff"
		
		var p_name = str(data.get("name", "无名"))
		var p_world = str(data.get("world", "未知"))
		var p_score = str(data.get("score", 0))
		var p_achieve = str(data.get("achievement", "凡尘客：一生平凡。"))
		var p_age = str(data.get("age", 0))
		
		var text = "[color=" + color + "]No." + str(i+1) + " " + p_name + "[/color] (" + p_world + ", 享年 " + p_age + ")\n"
		text += "轮回评分: " + p_score + "\n"
		text += "[color=#a9a9a9]判词：" + p_achieve + "[/color]"
		
		entry.text = text
		list_container.add_child(entry)
