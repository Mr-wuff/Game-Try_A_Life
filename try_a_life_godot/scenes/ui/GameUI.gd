extends Control

# 【极度安全】使用 preload 显式加载依赖，彻底避免 class_name 冲突报错！
var ChoiceCardScene = preload("res://scenes/components/ChoiceCard.tscn")
var InventoryPanelClass = preload("res://scenes/ui/sub_panels/InventoryPanel.gd")
var RosterPanelClass = preload("res://scenes/ui/sub_panels/RosterPanel.gd")
var GalleryPanelClass = preload("res://scenes/ui/sub_panels/GalleryPanel.gd")

var main_container: VBoxContainer
var stats_label: RichTextLabel
var event_label: RichTextLabel
var choices_container: VBoxContainer
var scroll_container: ScrollContainer

# 进阶系统面板实例
var panel_inventory
var panel_roster
var panel_gallery

var is_typing = false

func _ready():
	_build_ui()
	_init_sub_panels()
	_connect_events()

func _connect_events():
	EventBus.event_generated.connect(render_new_event)
	EventBus.game_state_updated.connect(update_stats_ui)
	# 核心机制：监听玩家做出选择，立刻禁用所有其他卡片（防连点器/手抖并发）
	EventBus.choice_made.connect(_on_any_choice_made)

# ---------------------------------------------------------
# UI 架构构建
# ---------------------------------------------------------
func _build_ui():
	var bg = ColorRect.new()
	bg.color = Color(0.08, 0.08, 0.08, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	
	main_container = VBoxContainer.new()
	main_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_container.set_offset(SIDE_LEFT, 20); main_container.set_offset(SIDE_TOP, 30)
	main_container.set_offset(SIDE_RIGHT, -20); main_container.set_offset(SIDE_BOTTOM, -20)
	add_child(main_container)
	
	# 顶部栏：包含属性和功能按钮
	var top_bar = HBoxContainer.new()
	top_bar.custom_minimum_size = Vector2(0, 70)
	main_container.add_child(top_bar)
	
	stats_label = RichTextLabel.new()
	stats_label.bbcode_enabled = true
	stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top_bar.add_child(stats_label)
	
	var btn_vbox = VBoxContainer.new()
	btn_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_child(btn_vbox)
	
	var hbox_btns = HBoxContainer.new()
	hbox_btns.add_theme_constant_override("separation", 10)
	btn_vbox.add_child(hbox_btns)
	
	# 生成高级玩法入口按钮 (绑定音效)
	var btn_inv = Button.new(); btn_inv.text = "🎒 行囊"; btn_inv.custom_minimum_size = Vector2(70, 40)
	btn_inv.pressed.connect(func(): EventBus.play_sfx.emit("click"); panel_inventory.open_panel())
	
	var btn_ros = Button.new(); btn_ros.text = "👥 羁绊"; btn_ros.custom_minimum_size = Vector2(70, 40)
	btn_ros.pressed.connect(func(): EventBus.play_sfx.emit("click"); panel_roster.open_panel())
	
	var btn_gal = Button.new(); btn_gal.text = "🏆 轮回殿"; btn_gal.custom_minimum_size = Vector2(80, 40)
	btn_gal.pressed.connect(func(): EventBus.play_sfx.emit("click"); panel_gallery.open_panel())
	
	hbox_btns.add_child(btn_inv); hbox_btns.add_child(btn_ros); hbox_btns.add_child(btn_gal)
	
	var separator = ColorRect.new()
	separator.custom_minimum_size = Vector2(0, 2); separator.color = Color(0.3, 0.3, 0.3, 0.5)
	main_container.add_child(separator)
	
	scroll_container = ScrollContainer.new()
	scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL 
	scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_container.add_child(scroll_container)
	
	var scroll_vbox = VBoxContainer.new()
	scroll_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_vbox.add_theme_constant_override("separation", 20)
	scroll_container.add_child(scroll_vbox)
	
	event_label = RichTextLabel.new()
	event_label.bbcode_enabled = true
	event_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	event_label.fit_content = true 
	event_label.add_theme_font_size_override("normal_font_size", 22)
	scroll_vbox.add_child(event_label)
	
	choices_container = VBoxContainer.new()
	choices_container.add_theme_constant_override("separation", 15)
	scroll_vbox.add_child(choices_container)

func _init_sub_panels():
	# 实例化高级面板并添加为子节点，层级在最上方
	panel_inventory = InventoryPanelClass.new()
	panel_roster = RosterPanelClass.new()
	panel_gallery = GalleryPanelClass.new()
	add_child(panel_inventory); add_child(panel_roster); add_child(panel_gallery)

# ---------------------------------------------------------
# 数据渲染与动画演出
# ---------------------------------------------------------
func update_stats_ui(state: Dictionary):
	var stats = state.get("stats", {})
	var ui_text = "[color=#00ffff]当前面板 >> [/color] "
	for key in stats.keys(): 
		ui_text += key + ": " + str(stats[key]) + "  |  "
	stats_label.text = ui_text

func render_new_event(event_data: Dictionary):
	_clear_choices()
	var age = GameManager.current_age
	var display_text = "[color=#ffd700]【第 " + str(age) + " 岁】[/color]\n\n" + event_data.get("event_description", "")
	await typewrite_text(display_text)
	
	if event_data.has("choices"):
		_create_choice_buttons(event_data["choices"])

func play_choice_resolution(result: Dictionary):
	var roll_data = result.get("roll_data", {})
	var is_success = result.get("is_success", false)
	
	await animate_dice_roll(roll_data.get("base", 0), roll_data.get("difficulty", 0), roll_data.get("roll", 0))
	await get_tree().create_timer(0.6).timeout 
	
	var outcome_msg = "\n" + ("[color=#00ff00]✅ 检定成功！[/color]\n\n" if is_success else "[color=#ff4444]❌ 检定失败！[/color]\n\n")
	outcome_msg += result.get("outcome_text", "")
	
	var stat_changes = result.get("stat_changes", {})
	var severe_damage = false
	for stat_name in stat_changes.keys():
		var val = stat_changes[stat_name]
		if val != 0:
			EventBus.spawn_floating_text.emit(stat_name + (" +" if val > 0 else " ") + str(val), val > 0)
			if stat_name == "生命值" and val < 0: severe_damage = true
				
	if severe_damage or result.get("is_dead", false):
		EventBus.screen_shake_requested.emit(15.0, 0.6)
		
	await typewrite_text(event_label.text + outcome_msg)
	await get_tree().create_timer(3.5).timeout

func _auto_scroll():
	await get_tree().process_frame
	if scroll_container:
		scroll_container.scroll_vertical = int(scroll_container.get_v_scroll_bar().max_value)

func typewrite_text(text: String):
	is_typing = true
	event_label.text = text
	var total_chars = event_label.get_parsed_text().length()
	event_label.visible_characters = 0
	
	for i in range(total_chars):
		if not is_inside_tree(): break 
		event_label.visible_characters += 1
		_auto_scroll()
		await get_tree().create_timer(0.02).timeout
	is_typing = false

func animate_dice_roll(base: int, difficulty: int, final_roll: int):
	var base_msg = "\n[color=#00ffff]🎲 命运的骰子正在滚动...[/color]\n\n"
	var original_text = event_label.text
	for i in range(12):
		if not is_inside_tree(): return 
		var fake_roll = randi() % 40 + 1
		event_label.text = original_text + base_msg + "基础 " + str(base) + " + 骰子 [b][color=#ffff00]" + str(fake_roll) + "[/color][/b] = " + str(base+fake_roll) + "  vs  难度 " + str(difficulty)
		_auto_scroll()
		await get_tree().create_timer(0.05).timeout
	
	EventBus.screen_shake_requested.emit(5.0, 0.2)
	event_label.text = original_text + base_msg + "基础 " + str(base) + " + 骰子 [b][color=#00ff00]" + str(final_roll) + "[/color][/b] = " + str(base+final_roll) + "  vs  难度 " + str(difficulty)
	_auto_scroll()

func _create_choice_buttons(choices: Array):
	for i in range(choices.size()):
		var card = ChoiceCardScene.instantiate()
		choices_container.add_child(card)
		card.setup(i, choices[i], i * 0.15) 
		
	await get_tree().create_timer(0.1).timeout
	_auto_scroll()

# 当玩家点下任意一个选项时，锁定防手抖，禁用并淡出所有剩余选项
func _on_any_choice_made(_choice_index: int):
	for child in choices_container.get_children():
		if child is Button:
			child.disabled = true
			create_tween().tween_property(child, "modulate:a", 0.4, 0.2)

func _clear_choices():
	for child in choices_container.get_children():
		child.queue_free()
