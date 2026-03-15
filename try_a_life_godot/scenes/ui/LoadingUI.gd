extends Control

# =========================================================
# LoadingUI.gd v4.1 — 世界观解耦版
# 优先从后端下发的 loading_texts 读取文案，否则走硬编码兜底
# =========================================================

var bg_rect: ColorRect
var title_label: Label
var flavor_label: Label

var dots_timer: float = 0.0
var dots_count: int = 0
var base_text: String = "命运推演中"
var flavor_swap_timer: float = 0.0
var flavor_swap_interval: float = 3.0

# 硬编码兜底文本
var flavor_universal = ["往事如烟，徐徐展开...", "命运的齿轮缓缓转动...", "时光之河奔涌而去...", "冥冥之中，因果交织...", "一切尚未注定..."]
var flavor_modern = ["城市的霓虹灯明灭不定...", "手机震动了一下...", "窗外传来车流声...", "日历又翻过了一页...", "地铁报站声渐渐模糊...", "咖啡的余温还留在杯底...", "外卖小哥的电动车驶过楼下...", "便利店的门铃叮咚一声..."]
var flavor_xianxia = ["灵气潮汐涌动...", "天机不可泄露，正在推演...", "道法自然，万物轮转...", "仙鹤掠过云端...", "丹炉中的火焰忽明忽暗...", "远处传来悠远的钟声...", "一片落叶穿过了禁制...", "玉简上的文字若隐若现..."]
var flavor_ancient = ["宫墙深深，烛影摇曳...", "战鼓声在远方隐隐传来...", "竹简翻动的声音...", "朝堂之上，暗流涌动...", "茶馆里说书人拍了一下惊堂木...", "远处烽火台亮了...", "更夫的梆子声由远及近...", "一封密信被塞到了门缝下..."]

var titles_universal = ["光阴流转，命运继续...", "岁月不居，时节如流...", "又是新的一年..."]
var titles_modern = ["日子一天天过去...", "又是平凡的一天？", "生活还在继续...", "新的一年，新的故事...", "城市不曾为谁停留..."]
var titles_xianxia = ["光阴流转，道心不改...", "岁月如梭，修行不止...", "天道轮回，因果循环...", "灵气复苏，万象更新..."]
var titles_ancient = ["春去秋来，岁月如梭...", "朝代更迭，命运无常...", "风云际会...", "江山如画，人事已非...", "历史的车轮滚滚向前..."]

var age_moods = {
	6: "(你还太小，对这一切懵懵懂懂...)",
	12: "(少年不识愁滋味...)",
	18: "(青春的迷茫与期待交织...)",
	30: "(肩上的担子越来越重了...)",
	50: "(回忆开始比未来更长...)",
	70: "(每一天都是恩赐...)",
	85: "(夕阳无限好...)",
}

func _ready():
	_build_ui()
	hide()
	modulate.a = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	EventBus.ui_show_loading.connect(show_loading)
	EventBus.ui_hide_loading.connect(hide_loading)

func _process(delta):
	if not visible: return
	dots_timer += delta
	if dots_timer > 0.4:
		dots_timer = 0.0
		dots_count = (dots_count + 1) % 4
		title_label.text = base_text + ".".repeat(dots_count)
	flavor_swap_timer += delta
	if flavor_swap_timer >= flavor_swap_interval:
		flavor_swap_timer = 0.0
		_swap_flavor_text()
	# 呼吸光效
	var breath = 0.85 + sin(Time.get_ticks_msec() * 0.002) * 0.15
	title_label.modulate.a = breath

func _build_ui():
	bg_rect = ColorRect.new()
	bg_rect.color = Color(0.05, 0.05, 0.07, 0.98)
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg_rect)
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var vbox = VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(vbox)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 36)
	title_label.add_theme_color_override("font_color", Color(0.2, 1.0, 1.0))
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title_label)
	flavor_label = Label.new()
	flavor_label.add_theme_font_size_override("font_size", 20)
	flavor_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	flavor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(flavor_label)

# ---------------------------------------------------------
# 【解耦】优先使用后端下发的世界观文本
# ---------------------------------------------------------
func _get_flavor_pool() -> Array:
	# 优先从 GameManager 缓存的 loading_texts 读取
	var custom = GameManager.loading_texts
	if custom is Dictionary and custom.has("flavor_texts"):
		var arr = custom["flavor_texts"]
		if arr is Array and arr.size() > 0:
			return arr
	# 兜底硬编码
	match GameManager.world_key:
		"modern": return flavor_modern
		"xianxia": return flavor_xianxia
		"ancient": return flavor_ancient
		_: return flavor_universal

func _get_random_flavor() -> String:
	var pool = _get_flavor_pool()
	var text = pool[randi() % pool.size()]
	var age = GameManager.current_age
	var mood = ""
	for threshold in age_moods.keys():
		if age <= threshold:
			mood = age_moods[threshold]
			break
	if mood != "":
		text += "\n" + mood
	return text

func get_random_title() -> String:
	# 优先从后端配置读取
	var custom = GameManager.loading_texts
	if custom is Dictionary and custom.has("transition_titles"):
		var arr = custom["transition_titles"]
		if arr is Array and arr.size() > 0:
			return arr[randi() % arr.size()]
	# 兜底
	var pool: Array
	match GameManager.world_key:
		"modern": pool = titles_modern
		"xianxia": pool = titles_xianxia
		"ancient": pool = titles_ancient
		_: pool = titles_universal
	return pool[randi() % pool.size()]

func _swap_flavor_text():
	var tw = create_tween()
	tw.tween_property(flavor_label, "modulate:a", 0.0, 0.3)
	await tw.finished
	flavor_label.text = _get_random_flavor()
	create_tween().tween_property(flavor_label, "modulate:a", 1.0, 0.3)

func show_loading(text: String = ""):
	show()
	if text == "" or text == "命运推演中":
		base_text = get_random_title()
	else:
		base_text = text
	title_label.text = base_text
	flavor_label.text = _get_random_flavor()
	flavor_label.modulate.a = 1.0
	flavor_swap_timer = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)

func hide_loading():
	var tw = create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	await tw.finished
	hide()
