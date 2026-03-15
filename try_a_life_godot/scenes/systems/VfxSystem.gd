extends Control
class_name VFXSystem

# =========================================================
# VfxSystem.gd v4.1 — 视觉特效系统
# =========================================================

var cinematic_bg: ColorRect
var damage_overlay: ColorRect

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_overlay = ColorRect.new()
	damage_overlay.color = Color(1.0, 0.0, 0.0, 0.0)
	damage_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	damage_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(damage_overlay)
	
	EventBus.health_warning.connect(_on_health_warning)
	EventBus.spawn_floating_text.connect(_on_spawn_floating_text)
	EventBus.play_sfx.connect(_on_sfx_flash)

func _on_health_warning():
	# 双重脉冲（心跳节奏）
	var tw = create_tween()
	tw.tween_property(damage_overlay, "color:a", 0.25, 0.15)
	tw.tween_property(damage_overlay, "color:a", 0.08, 0.1)
	tw.tween_property(damage_overlay, "color:a", 0.2, 0.15)
	tw.tween_property(damage_overlay, "color:a", 0.0, 0.5)

func _on_spawn_floating_text(msg: String, is_positive: bool):
	var lbl = Label.new()
	lbl.text = msg
	lbl.add_theme_font_size_override("font_size", 36)
	lbl.add_theme_color_override("font_color", Color(0.2, 1.0, 0.3) if is_positive else Color(1.0, 0.3, 0.3))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(size.x * randf_range(0.2, 0.8), size.y * 0.4)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lbl)
	
	# 弹跳入场
	lbl.scale = Vector2(0.3, 0.3)
	var tw = create_tween().set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2(1.2, 1.2), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	
	# 停留
	await get_tree().create_timer(0.5).timeout
	
	# 上飘消失
	var tw2 = create_tween().set_parallel(true)
	tw2.tween_property(lbl, "position:y", lbl.position.y - 80, 1.5)
	tw2.tween_property(lbl, "modulate:a", 0.0, 1.5)
	tw2.tween_property(lbl, "scale", Vector2(0.6, 0.6), 1.5)
	await tw2.finished
	lbl.queue_free()

func _on_sfx_flash(sfx_name: String):
	if sfx_name == "success":
		_screen_flash(Color(1.0, 0.85, 0.2, 0.15))
	elif sfx_name == "fail":
		_screen_flash(Color(1.0, 0.1, 0.1, 0.15))

func _screen_flash(color: Color):
	var flash = ColorRect.new()
	flash.color = color
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	var tw = create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.4)
	await tw.finished
	flash.queue_free()

# 史诗结局演出
func play_epic_ending_cinematic(epic_text: String, age: int, death_cause: String):
	mouse_filter = Control.MOUSE_FILTER_STOP
	cinematic_bg = ColorRect.new()
	cinematic_bg.color = Color.BLACK
	cinematic_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	cinematic_bg.modulate.a = 0.0
	add_child(cinematic_bg)
	
	var fade = create_tween()
	fade.tween_property(cinematic_bg, "modulate:a", 1.0, 2.0)
	await fade.finished
	
	# 获取世界观专属分隔线
	var divider = "—— 生死流转，岁月无声 ——"
	var custom_texts = GameManager.loading_texts
	if custom_texts is Dictionary and custom_texts.has("ending_divider"):
		divider = custom_texts["ending_divider"]
	
	var lbl = RichTextLabel.new()
	lbl.bbcode_enabled = true
	var header = "[center][color=#ff3333]享年 " + str(age) + " 岁[/color]\n死因：" + death_cause + "[/center]\n\n"
	var div_text = "[center][color=#a9a9a9]" + divider + "[/color][/center]\n\n"
	lbl.text = header + div_text + "[center]" + epic_text + "[/center]"
	lbl.add_theme_font_size_override("normal_font_size", 22)
	lbl.add_theme_constant_override("line_separation", 8)
	lbl.custom_minimum_size = Vector2(size.x - 80, 2000)
	lbl.position = Vector2(40, size.y + 100)
	add_child(lbl)
	
	var scroll_dur = max(15.0, epic_text.length() * 0.12)
	var scroll_tw = create_tween()
	scroll_tw.tween_property(lbl, "position:y", -800.0, scroll_dur).set_trans(Tween.TRANS_LINEAR)
	await scroll_tw.finished
	await get_tree().create_timer(1.5).timeout
	
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var btn = Button.new()
	btn.text = "重入轮回"
	btn.custom_minimum_size = Vector2(250, 60)
	btn.add_theme_font_size_override("font_size", 24)
	btn.modulate.a = 0.0
	btn.pressed.connect(func(): get_tree().reload_current_scene())
	center.add_child(btn)
	create_tween().tween_property(btn, "modulate:a", 1.0, 1.5)
