extends Control

var list_container: VBoxContainer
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
	inner_panel.custom_minimum_size = Vector2(400, 600)
	inner_panel.size = Vector2(400, 600)
	inner_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	inner_panel.self_modulate = Color(0.15, 0.1, 0.1, 0.98)
	add_child(inner_panel)
	
	var vbox = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.set_offset(SIDE_LEFT, 20); vbox.set_offset(SIDE_TOP, 20)
	vbox.set_offset(SIDE_RIGHT, -20); vbox.set_offset(SIDE_BOTTOM, -20)
	inner_panel.add_child(vbox)
	
	var title = Label.new()
	title.text = "【命运羁绊】"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	vbox.add_child(title)
	
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 450)
	vbox.add_child(scroll)
	
	list_container = VBoxContainer.new()
	list_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_container.add_theme_constant_override("separation", 15)
	scroll.add_child(list_container)
	
	var close_btn = Button.new()
	close_btn.text = "收起"
	close_btn.custom_minimum_size = Vector2(0, 50)
	close_btn.pressed.connect(close_panel)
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
	
	var tags = GameManager.causal_tags
	if tags.is_empty():
		var empty_lbl = Label.new()
		empty_lbl.text = "你孤身一人，未沾染任何因果。"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list_container.add_child(empty_lbl)
		return
		
	for tag in tags:
		var lbl = Label.new()
		lbl.text = "✨ " + str(tag)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_color_override("font_color", Color(1.0, 0.6, 0.8))
		list_container.add_child(lbl)
