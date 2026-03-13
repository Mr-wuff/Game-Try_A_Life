extends Button
class_name ChoiceCard

# 组件私有状态
var choice_index: int = -1

func _ready():
	# 绑定悬停与点击事件
	mouse_entered.connect(_on_hover)
	mouse_exited.connect(_on_unhover)
	pressed.connect(_on_pressed)

# 供外部 (如 GameUI) 调用的初始化函数
func setup(index: int, data: Dictionary, delay_time: float = 0.0):
	choice_index = index
	
	var btn_text = data.get("text", "...")
	var check_stat = data.get("check_stat", "运气")
	var diff = str(data.get("difficulty", 50))
	self.text = btn_text + "\n(检定: " + check_stat + " | 难度: " + diff + ")"
	
	# 入场动画 (逐渐淡入并稍微放大弹跳)
	modulate.a = 0.0
	scale = Vector2(0.9, 0.9)
	
	var tw = create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.3).set_delay(delay_time)
	tw.tween_property(self, "scale", Vector2.ONE, 0.3).set_delay(delay_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_hover():
	# 悬停时微微放大，并告诉全局音频管理器播放音效
	var tw = create_tween()
	tw.tween_property(self, "scale", Vector2(1.03, 1.03), 0.1)
	
	# 如果你配置了具体的音效路径，可以取消下面的注释
	# EventBus.play_sfx.emit("hover")

func _on_unhover():
	# 鼠标离开恢复原状
	var tw = create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.1)

func _on_pressed():
	# 防止重复点击
	disabled = true
	
	# 按钮按下的微缩反馈动画
	var tw = create_tween()
	tw.tween_property(self, "scale", Vector2(0.95, 0.95), 0.1)
	
	# EventBus.play_sfx.emit("click")
	
	# 【核心解耦】自己不管后续发生了什么，只负责向天空大喊：“我被点了！”
	EventBus.choice_made.emit(choice_index)
