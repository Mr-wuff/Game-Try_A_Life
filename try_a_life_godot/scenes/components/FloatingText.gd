extends Label
class_name FloatingText

# 组件的自我驱动生命周期
func setup(msg: String, is_positive: bool, start_position: Vector2):
	text = msg
	position = start_position
	
	# 动态设置颜色：好结果为亮绿，坏结果为鲜红
	if is_positive:
		add_theme_color_override("font_color", Color(0.2, 0.9, 0.2))
	else:
		add_theme_color_override("font_color", Color(1.0, 0.2, 0.2))
		
	# 启动漂浮动画
	_play_float_animation()

func _play_float_animation():
	var tween = create_tween().set_parallel(true)
	
	# 1. 向上漂移 100 像素，使用 Cubic 缓动让初始速度快，后期减速
	var target_y = position.y - 100.0
	tween.tween_property(self, "position:y", target_y, 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	
	# 2. 透明度淡出，使用 Expo 缓动让淡出在后半段加速
	tween.tween_property(self, "modulate:a", 0.0, 1.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)
	
	# 3. 动画结束后，自动销毁节点释放内存！
	tween.chain().tween_callback(queue_free)
