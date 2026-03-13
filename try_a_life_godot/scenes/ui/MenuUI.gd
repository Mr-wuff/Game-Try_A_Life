extends Control

var menu_panel: Panel
var stat_alloc_panel: Panel
var settings_panel: Panel

var name_input: LineEdit
var world_option: OptionButton
var gender_option: OptionButton
var diff_option: OptionButton
var alloc_option: OptionButton
var stat_sliders = {}
var points_left_label: Label
var max_manual_points = 140

func _ready():
	# 【核心修复 1】让透明的根壳子彻底放行鼠标，不再阻挡底层点击！
	mouse_filter = Control.MOUSE_FILTER_IGNORE 
	
	_build_dynamic_ui()
	if stat_alloc_panel: stat_alloc_panel.hide()
	if settings_panel: settings_panel.hide()

func hide_menu():
	var fade_menu = create_tween()
	if menu_panel:
		fade_menu.tween_property(menu_panel, "modulate:a", 0.0, 0.4)
	await fade_menu.finished
	
	if menu_panel: menu_panel.hide()
	if stat_alloc_panel: stat_alloc_panel.hide()
	if settings_panel: settings_panel.hide()
	
	# 【核心修复 2】子面板隐藏后，把整个菜单的透明外壳也彻底隐藏，完全交出鼠标控制权！
	self.hide() 

func _create_row(label_text: String, control: Control, grid: GridContainer) -> Control:
	var lbl = Label.new()
	lbl.text = label_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(100, 40)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE # 防止标签吸附点击
	grid.add_child(lbl)
	
	control.custom_minimum_size = Vector2(260, 40)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(control)
	return control

func _build_dynamic_ui():
	# --- 1. 主菜单 ---
	menu_panel = Panel.new()
	menu_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_panel.self_modulate = Color(0.1, 0.1, 0.1, 0.95)
	menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(menu_panel)
	
	var menu_vbox = VBoxContainer.new()
	menu_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_vbox.add_theme_constant_override("separation", 30)
	menu_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE # 极度关键：防止容器吸附点击
	menu_panel.add_child(menu_vbox)
	
	var title = Label.new()
	title.text = "【无限人生模拟器】\nInfinite Life Simulator"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1, 0.8, 0.2))
	menu_vbox.add_child(title)
	
	var form_grid = GridContainer.new()
	form_grid.columns = 2
	form_grid.add_theme_constant_override("h_separation", 20)
	form_grid.add_theme_constant_override("v_separation", 15)
	form_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER 
	form_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_vbox.add_child(form_grid)
	
	name_input = _create_row("角色姓名:", LineEdit.new(), form_grid) as LineEdit
	name_input.placeholder_text = "旅人"
	
	world_option = _create_row("选择世界:", OptionButton.new(), form_grid) as OptionButton
	world_option.add_item("现代都市"); world_option.set_item_metadata(0, "modern")
	world_option.add_item("玄幻修仙"); world_option.set_item_metadata(1, "xianxia")
	world_option.add_item("古代乱世"); world_option.set_item_metadata(2, "ancient")
	
	gender_option = _create_row("角色性别:", OptionButton.new(), form_grid) as OptionButton
	gender_option.add_item("随机"); gender_option.add_item("男"); gender_option.add_item("女")
	
	diff_option = _create_row("游戏难度:", OptionButton.new(), form_grid) as OptionButton
	diff_option.add_item("普通"); diff_option.add_item("简单"); diff_option.add_item("困难"); diff_option.add_item("地狱")
	
	alloc_option = _create_row("属性分配:", OptionButton.new(), form_grid) as OptionButton
	alloc_option.add_item("系统随机 (150点)"); alloc_option.add_item("自主分配 (140点)")
	
	var btn_vbox = VBoxContainer.new()
	btn_vbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_vbox.add_theme_constant_override("separation", 15)
	btn_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_vbox.add_child(btn_vbox)

	var start_btn = Button.new()
	start_btn.text = "▶ 开始命运轮回"
	start_btn.custom_minimum_size = Vector2(250, 60)
	start_btn.add_theme_font_size_override("font_size", 24)
	start_btn.add_theme_color_override("font_color", Color(0.2, 1, 0.2))
	start_btn.pressed.connect(_on_start_btn_pressed)
	start_btn.mouse_entered.connect(_on_btn_hover)
	start_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn_vbox.add_child(start_btn)
	
	var set_btn = Button.new()
	set_btn.text = "⚙️ 系统设置"
	set_btn.custom_minimum_size = Vector2(250, 45)
	set_btn.pressed.connect(_on_set_btn_pressed)
	set_btn.mouse_entered.connect(_on_btn_hover)
	set_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn_vbox.add_child(set_btn)

	# --- 2. 系统设置面板 ---
	settings_panel = Panel.new()
	settings_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_panel.self_modulate = Color(0, 0, 0, 0.98)
	settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(settings_panel)
	settings_panel.hide()
	
	var set_vbox = VBoxContainer.new()
	set_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	set_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	set_vbox.add_theme_constant_override("separation", 30)
	set_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_panel.add_child(set_vbox)
	
	var set_title = Label.new()
	set_title.text = "【系统设置】"
	set_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	set_title.add_theme_font_size_override("font_size", 28)
	set_vbox.add_child(set_title)
	
	var vol_hbox = HBoxContainer.new()
	vol_hbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vol_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vol_lbl = Label.new()
	vol_lbl.text = "主音量:"
	vol_lbl.custom_minimum_size = Vector2(80, 0)
	var vol_slider = HSlider.new()
	vol_slider.custom_minimum_size = Vector2(200, 40)
	vol_slider.max_value = 1.0
	vol_slider.step = 0.05
	
	if Engine.has_singleton("SaveManager"):
		var sm = Engine.get_singleton("SaveManager")
		if "config" in sm and sm.config != null:
			vol_slider.value = float(sm.config.get_value("Audio", "MasterVolume", 0.5))
		else:
			vol_slider.value = 0.5
	else:
		vol_slider.value = 0.5
		
	vol_slider.value_changed.connect(_on_volume_changed)
	vol_hbox.add_child(vol_lbl); vol_hbox.add_child(vol_slider)
	set_vbox.add_child(vol_hbox)
	
	var close_set_btn = Button.new()
	close_set_btn.text = "返回菜单"
	close_set_btn.custom_minimum_size = Vector2(200, 50)
	close_set_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_set_btn.pressed.connect(_on_close_set_btn_pressed)
	set_vbox.add_child(close_set_btn)

	# --- 3. 属性分配 ---
	stat_alloc_panel = Panel.new()
	stat_alloc_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	stat_alloc_panel.self_modulate = Color(0.1, 0.1, 0.2, 0.98)
	stat_alloc_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(stat_alloc_panel)
	stat_alloc_panel.hide()
	
	var alloc_vbox = VBoxContainer.new()
	alloc_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	alloc_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	alloc_vbox.add_theme_constant_override("separation", 20)
	alloc_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stat_alloc_panel.add_child(alloc_vbox)
	
	points_left_label = Label.new()
	points_left_label.text = "剩余点数: " + str(max_manual_points)
	points_left_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	points_left_label.add_theme_color_override("font_color", Color(1, 1, 0))
	points_left_label.add_theme_font_size_override("font_size", 26)
	alloc_vbox.add_child(points_left_label)
	
	var stat_grid = GridContainer.new()
	stat_grid.columns = 3
	stat_grid.add_theme_constant_override("h_separation", 15)
	stat_grid.add_theme_constant_override("v_separation", 10)
	stat_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stat_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alloc_vbox.add_child(stat_grid)
	
	var stats_keys = ["体质", "智力", "魅力", "财富", "运气", "社交", "意志"]
	for k in stats_keys:
		var lbl = Label.new()
		lbl.text = k
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lbl.custom_minimum_size = Vector2(60, 40)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		
		var slider = HSlider.new()
		slider.custom_minimum_size = Vector2(220, 40)
		slider.max_value = 100
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		
		var val_lbl = Label.new()
		val_lbl.text = " 0"
		val_lbl.custom_minimum_size = Vector2(40, 40)
		val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		
		slider.value_changed.connect(_on_stat_slider_changed.bind(k, slider, val_lbl))
		stat_sliders[k] = slider
		stat_grid.add_child(lbl); stat_grid.add_child(slider); stat_grid.add_child(val_lbl)
		
	var alloc_btns = VBoxContainer.new()
	alloc_btns.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	alloc_btns.add_theme_constant_override("separation", 15)
	alloc_btns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alloc_vbox.add_child(alloc_btns)
	
	var confirm_alloc_btn = Button.new()
	confirm_alloc_btn.text = "确认并开始"
	confirm_alloc_btn.custom_minimum_size = Vector2(250, 55)
	confirm_alloc_btn.add_theme_color_override("font_color", Color(0.2, 1, 0.2))
	confirm_alloc_btn.pressed.connect(_on_confirm_manual_alloc)
	alloc_btns.add_child(confirm_alloc_btn)
	
	var back_btn = Button.new()
	back_btn.text = "返回菜单"
	back_btn.custom_minimum_size = Vector2(250, 45)
	back_btn.pressed.connect(_on_back_btn_pressed)
	alloc_btns.add_child(back_btn)

func _on_btn_hover():
	EventBus.play_sfx.emit("hover")

func _on_set_btn_pressed():
	EventBus.play_sfx.emit("click")
	if settings_panel: settings_panel.show()

func _on_close_set_btn_pressed():
	EventBus.play_sfx.emit("click")
	if settings_panel: settings_panel.hide()

func _on_back_btn_pressed():
	EventBus.play_sfx.emit("click")
	if stat_alloc_panel: stat_alloc_panel.hide()
	if menu_panel: menu_panel.show()

func _on_volume_changed(val: float):
	var safe_val = float(val)
	AudioServer.set_bus_volume_db(0, linear_to_db(safe_val))
	if Engine.has_singleton("SaveManager"):
		var sm = Engine.get_singleton("SaveManager")
		if sm.has_method("save_setting"):
			sm.save_setting("Audio", "MasterVolume", safe_val)

func _on_stat_slider_changed(new_val: float, stat_name: String, slider: HSlider, val_label: Label):
	var total_used = 0
	for k in stat_sliders.keys():
		if stat_sliders[k] != slider:
			total_used += stat_sliders[k].value
			
	if total_used + new_val > max_manual_points:
		new_val = max_manual_points - total_used
		slider.set_value_no_signal(new_val)
		
	val_label.text = " " + str(new_val)
	points_left_label.text = "剩余点数: " + str(max_manual_points - (total_used + new_val))

func _on_start_btn_pressed():
	EventBus.play_sfx.emit("click")
	if alloc_option.get_selected_id() == 0:
		var random_stats = {"体质":10, "智力":10, "魅力":10, "财富":10, "运气":10, "社交":10, "意志":10}
		var keys = random_stats.keys()
		for i in range(80):
			random_stats[keys[randi() % keys.size()]] += 1
		_dispatch_start(random_stats)
	else:
		if menu_panel: menu_panel.hide()
		if stat_alloc_panel: stat_alloc_panel.show()

func _on_confirm_manual_alloc():
	EventBus.play_sfx.emit("click")
	var manual_stats = {}
	for k in stat_sliders.keys():
		manual_stats[k] = int(stat_sliders[k].value)
	_dispatch_start(manual_stats)

func _dispatch_start(final_stats: Dictionary):
	var w_idx = world_option.get_selected_id()
	var w_key = world_option.get_item_metadata(w_idx)
	var c_name = name_input.text if name_input.text != "" else "旅人"
	var g_idx = gender_option.get_selected_id()
	
	var gender_str = "随机"
	if g_idx == 1: gender_str = "男"
	elif g_idx == 2: gender_str = "女"
	
	var d_idx = diff_option.get_selected_id()
	var diff_str = diff_option.get_item_text(d_idx)
	
	EventBus.game_start_requested.emit(w_key, c_name, gender_str, diff_str, final_stats)
