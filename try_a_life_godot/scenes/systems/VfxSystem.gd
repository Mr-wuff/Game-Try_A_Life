extends Control
class_name VFXSystem

var cinematic_bg: ColorRect
var damage_overlay: ColorRect

func _ready():
	# 强行确保根节点不阻挡鼠标
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	# 建立“濒死/重伤闪红”的全局滤镜遮罩
	damage_overlay = ColorRect.new()
	damage_overlay.color = Color(1.0, 0.0, 0.0, 0.0) # 初始完全透明
	damage_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	damage_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(damage_overlay)
	
	# 监听全局事件总线
	EventBus.health_warning.connect(_on_health_warning)

func _on_health_warning():
	# 屏幕泛红警告特效 (心跳感闪烁)
	var tw = create_tween()
	tw.tween_property(damage_overlay, "color:a", 0.25, 0.2).set_trans(Tween.TRANS_SINE)
	tw.tween_property(damage_overlay, "color:a", 0.0, 0.5).set_trans(Tween.TRANS_SINE)

# 供 Main.gd 调用的史诗结局演出
func play_epic_ending_cinematic(epic_text: String, age: int, death_cause: String):
	# 进入电影模式，强行阻挡底层所有鼠标点击
	mouse_filter = Control.MOUSE_FILTER_STOP
	
	# 1. 缓慢淡入纯黑背景
	cinematic_bg = ColorRect.new()
	cinematic_bg.color = Color.BLACK
	cinematic_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	cinematic_bg.modulate.a = 0.0
	add_child(cinematic_bg)
	
	var fade_tw = create_tween()
	fade_tw.tween_property(cinematic_bg, "modulate:a", 1.0, 2.0)
	await fade_tw.finished
	
	# 2. 组装史诗级墓志铭字幕
	var cinematic_label = RichTextLabel.new()
	cinematic_label.bbcode_enabled = true
	var header = "[center][color=#ff3333]享年 " + str(age) + " 岁[/color]\n死因：" + death_cause + "[/center]\n\n"
	var divider = "[center][color=#a9a9a9]—— 生死流转，岁月无声 ——[/color][/center]\n\n"
	cinematic_label.text = header + divider + "[center]" + epic_text + "[/center]"
	
	# 样式设置：确保高度足够容纳几百字的滚动
	cinematic_label.add_theme_font_size_override("normal_font_size", 22)
	cinematic_label.add_theme_constant_override("line_separation", 8)
	cinematic_label.custom_minimum_size = Vector2(size.x - 80, 2000) 
	
	# 初始位置：屏幕正下方，完全处于视野外
	cinematic_label.position = Vector2(40, size.y + 100) 
	add_child(cinematic_label)
	
	# 3. 电影级滚屏动画 (Credits Scroll)
	var scroll_tween = create_tween()
	# 滚屏时间根据文本长度动态计算，保证阅读节奏舒适
	var scroll_duration = max(15.0, epic_text.length() * 0.12) 
	scroll_tween.tween_property(cinematic_label, "position:y", -800.0, scroll_duration).set_trans(Tween.TRANS_LINEAR)
	
	await scroll_tween.finished
	await get_tree().create_timer(1.5).timeout
	
	# 4. 显示返回菜单按钮
	var center_cont = CenterContainer.new()
	center_cont.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center_cont)
	
	var restart_btn = Button.new()
	restart_btn.text = "重入轮回"
	restart_btn.custom_minimum_size = Vector2(250, 60)
	restart_btn.add_theme_font_size_override("font_size", 24)
	restart_btn.modulate.a = 0.0 # 初始透明
	restart_btn.pressed.connect(func(): get_tree().reload_current_scene())
	center_cont.add_child(restart_btn)
	
	create_tween().tween_property(restart_btn, "modulate:a", 1.0, 1.5)
