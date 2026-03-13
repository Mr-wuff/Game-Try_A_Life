extends Control

var bg_rect: ColorRect
var title_label: Label
var flavor_label: Label

var dots_timer: float = 0.0
var dots_count: int = 0
var base_text: String = "命运推演中"

var flavor_texts = [
	"正在抽取命运的丝线...", "天道法则运转中...", "大模型正在拼命推演...",
	"掷出了一把看不见的骰子...", "正在为您加载世界线...", "历史的尘埃正在重组..."
]

func _ready():
	_build_ui()
	# 【核心修复】初始化时彻底隐藏自身，释放鼠标控制权！
	hide()
	modulate.a = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	EventBus.ui_show_loading.connect(show_loading)
	EventBus.ui_hide_loading.connect(hide_loading)

func _process(delta):
	if visible:
		dots_timer += delta
		if dots_timer > 0.4:
			dots_timer = 0.0
			dots_count = (dots_count + 1) % 4
			title_label.text = base_text + ".".repeat(dots_count)

func _build_ui():
	bg_rect = ColorRect.new()
	bg_rect.color = Color(0.05, 0.05, 0.07, 0.98)
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_rect.mouse_filter = Control.MOUSE_FILTER_STOP # 拦截点击
	add_child(bg_rect)
	
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	
	var vbox = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(vbox)
	
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 36)
	title_label.add_theme_color_override("font_color", Color(0.2, 1.0, 1.0))
	vbox.add_child(title_label)
	
	flavor_label = Label.new()
	flavor_label.add_theme_font_size_override("font_size", 20)
	flavor_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	vbox.add_child(flavor_label)

func show_loading(text: String = "命运推演中"):
	show() # 激活节点，开始拦截鼠标
	base_text = text
	title_label.text = base_text
	flavor_label.text = flavor_texts[randi() % flavor_texts.size()]
	
	var tw = create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.3)

func hide_loading():
	var tw = create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	await tw.finished
	hide() # 【核心修复】动画结束后彻底销声匿迹，交出鼠标！
