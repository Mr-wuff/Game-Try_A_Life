extends Label
class_name FloatingText

# =========================================================
# 浮动飘字组件（增强版）
# 弹跳入场 + 脉冲放大 + 上飘淡出
# =========================================================

func setup(msg: String, is_positive: bool, start_position: Vector2):
	text = msg
	position = start_position
	
	# 大字号以确保可读性
	add_theme_font_size_override("font_size", 36)
	# 黑色描边确保在任何背景上都可读
	add_theme_constant_override("outline_size", 5)
	add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	
	# 动态颜色
	if is_positive:
		add_theme_color_override("font_color", Color(0.2, 1.0, 0.4))
	else:
		add_theme_color_override("font_color", Color(1.0, 0.25, 0.2))
	
	# 初始状态：透明 + 缩小
	modulate.a = 0.0
	scale = Vector2(0.3, 0.3)
	pivot_offset = size / 2.0  # 确保缩放以中心为锚点
	
	_play_enhanced_animation(is_positive)


func _play_enhanced_animation(is_positive: bool):
	# === 第一段：弹跳入场（0.3 秒）===
	var tw_enter = create_tween().set_parallel(true)
	
	# 淡入
	tw_enter.tween_property(self, "modulate:a", 1.0, 0.15)
	
	# 弹跳放大（从 0.3 弹到 1.2 再回到 1.0）
	var overshoot = 1.3 if not is_positive else 1.2
	tw_enter.tween_property(self, "scale", Vector2(overshoot, overshoot), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	
	await tw_enter.finished
	
	# 回弹到正常大小
	var tw_settle = create_tween()
	tw_settle.tween_property(self, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_SINE)
	await tw_settle.finished
	
	# === 短暂停留让玩家看清内容（0.5 秒）===
	await get_tree().create_timer(0.5).timeout
	
	# === 第二段：上飘淡出（1.5 秒）===
	var tw_exit = create_tween().set_parallel(true)
	
	# 向上漂移 120 像素
	var target_y = position.y - 120.0
	tw_exit.tween_property(self, "position:y", target_y, 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	
	# 透明度淡出
	tw_exit.tween_property(self, "modulate:a", 0.0, 1.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)
	
	# 缓慢缩小
	tw_exit.tween_property(self, "scale", Vector2(0.7, 0.7), 1.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	
	# 动画结束后自动销毁
	tw_exit.chain().tween_callback(queue_free)
