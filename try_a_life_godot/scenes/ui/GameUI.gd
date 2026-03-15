extends Control

# =========================================================
# GameUI.gd — 动画延长版
# 骰子动画 ~10 秒（覆盖叙事推理）+ 叙事展示 ~8 秒（覆盖下一事件生成）= ~18 秒
# =========================================================

var ChoiceCardScene = preload("res://scenes/components/ChoiceCard.tscn")
var InventoryPanelClass = preload("res://scenes/ui/sub_panels/InventoryPanel.gd")
var RosterPanelClass = preload("res://scenes/ui/sub_panels/RosterPanel.gd")
var GalleryPanelClass = preload("res://scenes/ui/sub_panels/GalleryPanel.gd")

var main_container: VBoxContainer
var stats_container: HFlowContainer
var event_label: RichTextLabel
var choices_container: VBoxContainer
var scroll_container: ScrollContainer
var bg_rect: ColorRect
var tooltip_popup: PanelContainer
var panel_inventory; var panel_roster; var panel_gallery
var is_typing = false

var node_panel: Panel
var node_sliders: Dictionary = {}
var node_total_label: Label
var node_event_desc_label: RichTextLabel

var stat_icons = {"体质":"💪","智力":"🧠","魅力":"✨","财富":"💰","运气":"🍀","社交":"🤝","意志":"🔥","生命值":"❤️"}
var _stat_desc_cache: Dictionary = {}
var age_bg_colors = {0:Color(0.04,0.06,0.12),12:Color(0.05,0.10,0.06),25:Color(0.10,0.07,0.04),40:Color(0.08,0.05,0.10),55:Color(0.06,0.06,0.08),70:Color(0.05,0.04,0.04),85:Color(0.03,0.03,0.05)}

func _ready():
	_build_ui(); _build_tooltip(); _build_node_panel(); _init_sub_panels(); _connect_events()

func _connect_events():
	EventBus.game_state_updated.connect(update_stats_ui)
	EventBus.choice_made.connect(_on_any_choice_made)

# ==================== UI 构建 ====================
func _build_ui():
	bg_rect = ColorRect.new(); bg_rect.color = Color(0.04, 0.06, 0.12, 1.0)
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(bg_rect)
	main_container = VBoxContainer.new(); main_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_container.set_offset(SIDE_LEFT, 24); main_container.set_offset(SIDE_TOP, 16)
	main_container.set_offset(SIDE_RIGHT, -24); main_container.set_offset(SIDE_BOTTOM, -16); add_child(main_container)
	stats_container = HFlowContainer.new(); stats_container.add_theme_constant_override("h_separation", 6)
	stats_container.add_theme_constant_override("v_separation", 4); stats_container.custom_minimum_size = Vector2(0, 30)
	main_container.add_child(stats_container)
	var bb = HBoxContainer.new(); bb.alignment = BoxContainer.ALIGNMENT_END; bb.add_theme_constant_override("separation", 8)
	bb.custom_minimum_size = Vector2(0, 32); main_container.add_child(bb)
	_add_btn(bb, "🎒 行囊", func(): EventBus.play_sfx.emit("click"); panel_inventory.open_panel())
	_add_btn(bb, "👥 羁绊", func(): EventBus.play_sfx.emit("click"); panel_roster.open_panel())
	_add_btn(bb, "🏆 轮回殿", func(): EventBus.play_sfx.emit("click"); panel_gallery.open_panel())
	var sep = ColorRect.new(); sep.custom_minimum_size = Vector2(0, 1); sep.color = Color(1, 1, 1, 0.08); main_container.add_child(sep)
	scroll_container = ScrollContainer.new(); scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; main_container.add_child(scroll_container)
	var sv = VBoxContainer.new(); sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_theme_constant_override("separation", 20); scroll_container.add_child(sv)
	event_label = RichTextLabel.new(); event_label.bbcode_enabled = true; event_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	event_label.fit_content = true; event_label.add_theme_font_size_override("normal_font_size", 20)
	event_label.add_theme_constant_override("line_separation", 4); sv.add_child(event_label)
	choices_container = VBoxContainer.new(); choices_container.add_theme_constant_override("separation", 12); sv.add_child(choices_container)

func _add_btn(parent: HBoxContainer, text: String, cb: Callable):
	var b = Button.new(); b.text = text; b.custom_minimum_size = Vector2(0, 32)
	b.add_theme_font_size_override("font_size", 14); b.pressed.connect(cb)
	b.mouse_entered.connect(func(): EventBus.play_sfx.emit("hover")); parent.add_child(b)

func _init_sub_panels():
	panel_inventory = InventoryPanelClass.new(); panel_roster = RosterPanelClass.new(); panel_gallery = GalleryPanelClass.new()
	add_child(panel_inventory); add_child(panel_roster); add_child(panel_gallery)

# ==================== 悬停提示 ====================
func _build_tooltip():
	tooltip_popup = PanelContainer.new(); tooltip_popup.visible = false; tooltip_popup.mouse_filter = Control.MOUSE_FILTER_IGNORE; tooltip_popup.z_index = 100
	var s = StyleBoxFlat.new(); s.bg_color = Color(0.1, 0.1, 0.15, 0.95); s.set_corner_radius_all(6); s.set_content_margin_all(10)
	s.border_color = Color(0.3, 0.3, 0.4, 0.8); s.set_border_width_all(1); tooltip_popup.add_theme_stylebox_override("panel", s)
	var l = Label.new(); l.name = "TL"; l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9)); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(200, 0); tooltip_popup.add_child(l); add_child(tooltip_popup)

func _show_tooltip(sn: String, pos: Vector2):
	var l = tooltip_popup.get_node("TL") as Label
	var d = _stat_desc_cache.get(sn, "")
	if d == "":
		var fb = {"体质":"身体素质","智力":"学习能力","魅力":"人际吸引力","财富":"金钱储备","运气":"好运概率","社交":"人脉广度","意志":"心理韧性","生命值":"归零则死亡"}
		d = fb.get(sn, "")
	l.text = sn + "\n" + d; tooltip_popup.visible = true; tooltip_popup.global_position = pos + Vector2(10, 25)

func _hide_tooltip(): tooltip_popup.visible = false

# ==================== 属性面板 ====================
func update_stats_ui(state: Dictionary):
	var stats = state.get("stats", {}); var age = state.get("age", GameManager.current_age)
	_update_bg(age)
	if state.has("stat_descriptions"): _stat_desc_cache = state["stat_descriptions"]
	for c in stats_container.get_children(): c.queue_free()
	for key in stats.keys():
		var val = stats[key]; var icon = stat_icons.get(key, "•"); var color = _stat_color(key, val)
		if key == "生命值":
			var hb = HBoxContainer.new(); hb.add_theme_constant_override("separation", 2)
			var il = Label.new(); il.text = icon + str(val); il.add_theme_font_size_override("font_size", 16)
			il.add_theme_color_override("font_color", Color(color)); il.mouse_filter = Control.MOUSE_FILTER_IGNORE; hb.add_child(il)
			var bl = RichTextLabel.new(); bl.bbcode_enabled = true; bl.text = _hp_bar(val); bl.fit_content = true
			bl.custom_minimum_size = Vector2(100, 20); bl.add_theme_font_size_override("normal_font_size", 14)
			bl.mouse_filter = Control.MOUSE_FILTER_IGNORE; hb.add_child(bl)
			var ha = Button.new(); ha.flat = true; ha.custom_minimum_size = Vector2(140, 26); ha.mouse_filter = Control.MOUSE_FILTER_STOP
			ha.add_child(hb); ha.mouse_entered.connect(_show_tooltip.bind("生命值", Vector2.ZERO)); ha.mouse_exited.connect(_hide_tooltip)
			stats_container.add_child(ha)
		else:
			var b = Button.new(); b.flat = true; b.text = icon + str(val); b.add_theme_font_size_override("font_size", 16)
			b.add_theme_color_override("font_color", Color(color)); b.custom_minimum_size = Vector2(0, 26)
			var sk = key; b.mouse_entered.connect(func(): _show_tooltip(sk, b.global_position)); b.mouse_exited.connect(_hide_tooltip)
			stats_container.add_child(b)

func _stat_color(k: String, v: int) -> String:
	if k == "生命值":
		if v <= 20: return "#ff3333"
		if v <= 40: return "#ff8800"
		return "#44ff44"
	if v >= 35: return "#00ffcc"
	if v >= 20: return "#aaddff"
	if v >= 10: return "#cccccc"
	return "#ff6666"

func _hp_bar(hp: int) -> String:
	var f = clampi(int(float(hp) / 100.0 * 10), 0, 10); var e = 10 - f
	var c = "#44ff44"
	if hp <= 20: c = "#ff3333"
	elif hp <= 40: c = "#ff8800"
	return "[color=" + c + "]" + "█".repeat(f) + "[/color][color=#333333]" + "█".repeat(e) + "[/color]"

func _update_bg(age: int):
	var t = Color(0.04, 0.06, 0.12)
	for th in age_bg_colors.keys():
		if age >= th: t = age_bg_colors[th]
	if bg_rect.color != t: create_tween().tween_property(bg_rect, "color", t, 2.0).set_trans(Tween.TRANS_SINE)

# ==================== 普通事件渲染 ====================
func render_new_event(event_data: Dictionary):
	_clear_choices(); event_label.text = ""; event_label.visible_characters = -1
	var age = GameManager.current_age
	await typewrite_text(_age_header(age) + "\n\n" + event_data.get("event_description", ""))
	if event_data.has("choices"): _create_choice_buttons(event_data["choices"])

func _age_header(age: int) -> String:
	var cfg = GameManager.age_headers
	if cfg is Dictionary and cfg.has("stages") and cfg["stages"] is Dictionary:
		var sn = _match_stage(age, cfg["stages"])
		if sn != "": return "[color=#888888]── " + sn + " ──[/color]\n[color=#ffd700]" + str(age) + " 岁[/color]"
	var wk = GameManager.world_key
	match wk:
		"xianxia":
			var r = "凡胎肉体"
			if age > 10: r = "炼气期"
			if age > 20: r = "筑基期"
			if age > 30: r = "金丹期"
			if age > 50: r = "元婴期"
			if age > 70: r = "化神期"
			if age > 100: r = "渡劫期"
			return "[color=#555555]━━ " + r + " ━━[/color]\n[color=#00ffcc]修行第 " + str(age) + " 载[/color]"
		_: return "[color=#ffd700]【第 " + str(age) + " 岁】[/color]"

func _match_stage(age: int, stages: Dictionary) -> String:
	for rk in stages.keys():
		var rs = str(rk)
		if "-" in rs:
			var p = rs.split("-")
			if p.size() == 2 and age >= int(p[0]) and age <= int(p[1]): return stages[rk]
	return ""

# ==================== 骰子动画（延长版 ~10秒 覆盖叙事推理） ====================
func play_dice_animation(roll_result: Dictionary):
	var rd = roll_result.get("roll_data", {}); var is_s = roll_result.get("is_success", false)
	var base = rd.get("base", 0); var diff = rd.get("difficulty", 0); var fr = rd.get("roll", 0)
	var cs = roll_result.get("check_stat", "运气")
	event_label.visible_characters = -1; var saved = event_label.text
	
	# === 阶段一：蓄力（2.5秒）——低频震动 + 检定信息展示 ===
	EventBus.play_sfx.emit("dice")
	event_label.text = saved + "\n\n[center][color=#00ffff]🎲 命运之骰正在凝聚力量...[/color][/center]\n[center][color=#888888]检定: " + cs + " (" + str(base) + ") | 难度: " + str(diff) + "[/color][/center]"
	_scroll()
	for i in range(10):  # 10 × 0.25 = 2.5 秒
		if not is_inside_tree(): return
		EventBus.screen_shake_requested.emit(0.5 + i * 0.5, 0.12)
		await get_tree().create_timer(0.25).timeout
	
	# === 阶段二：翻滚（4秒）——45帧，从极快到极慢的减速曲线 ===
	var h = "\n\n[center][color=#ffd700]⚡ 骰子在命运的洪流中翻滚 ⚡[/color][/center]\n\n"
	for i in range(45):  # 帧数增加到 45
		if not is_inside_tree(): return
		var fk = randi() % 40 + 1; var tot = base + fk
		var c = "#ff4444"
		if tot >= diff: c = "#00ff00"
		elif tot >= diff - 5: c = "#ffff00"
		event_label.text = saved + h + "[center]基础 [b]" + str(base) + "[/b] + 骰子 [b][color=#ffff00]" + str(fk) + "[/color][/b] = [color=" + c + "][b]" + str(tot) + "[/b][/color]  ⚔  难度 [b][color=#ff8800]" + str(diff) + "[/color][/b][/center]"
		_scroll()
		# 三次方减速曲线：前半段极快（0.02秒/帧），后半段极慢（0.25秒/帧）
		var p = float(i) / 45.0
		var delay = 0.02 + p * p * p * 0.25
		await get_tree().create_timer(delay).timeout
	
	# === 阶段三：定格揭晓（3.5秒）——强震 + 闪屏 + 大字号结果 ===
	EventBus.screen_shake_requested.emit(18.0, 0.6)
	if is_s: EventBus.play_sfx.emit("success")
	else: EventBus.play_sfx.emit("fail")
	var tf = base + fr; var rc = "#00ff00" if is_s else "#ff4444"
	var em = "✨" if is_s else "💀"; var wd = "成 功" if is_s else "失 败"
	event_label.text = saved + "\n\n[center][font_size=32][color=" + rc + "][b]" + em + "  " + str(base) + " + " + str(fr) + " = " + str(tf) + "  vs  " + str(diff) + "  " + em + "[/b][/color][/font_size][/center]\n[center][font_size=24][color=" + rc + "]━━━  " + wd + "  ━━━[/color][/font_size][/center]"
	_scroll()
	await get_tree().create_timer(3.5).timeout  # 延长定格时间

# ==================== 叙事展示（延长版 ~8秒 覆盖下一事件生成） ====================
func play_narrative_display(narrative: Dictionary, is_success: bool):
	var text = narrative.get("narrative_text", "")
	if text.is_empty(): return
	
	# 分隔线 + 结果标签
	var d = event_label.text + "\n\n[color=#555555]────────────────────[/color]\n\n"
	d += ("[color=#00ff00]✅ 检定成功[/color]\n\n" if is_success else "[color=#ff4444]❌ 检定失败[/color]\n\n")
	d += text
	
	# 打字机速度降低为 0.03 秒/字（原来 0.02），100 字 = 3 秒，150 字 = 4.5 秒
	await _typewrite_slow(d)
	
	# 属性飘字（每项间隔 0.4 秒，7 项最多 2.8 秒）
	var changes = narrative.get("stat_changes", {})
	var idx = 0
	for sn in changes.keys():
		var v = changes[sn]
		if v == 0: continue
		var s = "+" if v > 0 else ""
		EventBus.spawn_floating_text.emit(sn + " " + s + str(v), v > 0)
		if sn == "生命值" and v <= -15: EventBus.health_warning.emit()
		await get_tree().create_timer(0.4).timeout  # 间隔从 0.25 增加到 0.4
		idx += 1
	
	if narrative.get("is_dead", false):
		EventBus.screen_shake_requested.emit(18.0, 0.8)
	
	# 结果停留时间延长到 2.5 秒
	await get_tree().create_timer(2.5).timeout

func _typewrite_slow(text: String):
	"""慢速打字机——每字 0.03 秒，为下一事件生成争取更多时间"""
	is_typing = true; event_label.text = text
	var total = event_label.get_parsed_text().length(); event_label.visible_characters = 0
	for i in range(total):
		if not is_inside_tree(): break
		event_label.visible_characters += 1; _scroll()
		if i % 3 == 0: EventBus.play_sfx.emit("type")
		await get_tree().create_timer(0.03).timeout  # 慢速
	event_label.visible_characters = -1; is_typing = false

# ==================== Boss 战面板 ====================
func _build_node_panel():
	node_panel = Panel.new(); node_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	node_panel.self_modulate = Color(0.08, 0.05, 0.12, 0.98); node_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	node_panel.visible = false; add_child(node_panel)
	var vb = VBoxContainer.new(); vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.set_offset(SIDE_LEFT, 30); vb.set_offset(SIDE_TOP, 20); vb.set_offset(SIDE_RIGHT, -30); vb.set_offset(SIDE_BOTTOM, -20)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER; vb.add_theme_constant_override("separation", 10); node_panel.add_child(vb)
	var tt = Label.new(); tt.text = "⚔️ 关键节点 · 命运抉择 ⚔️"; tt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tt.add_theme_font_size_override("font_size", 28); tt.add_theme_color_override("font_color", Color(1.0, 0.7, 0.2)); vb.add_child(tt)
	node_event_desc_label = RichTextLabel.new(); node_event_desc_label.bbcode_enabled = true; node_event_desc_label.fit_content = true
	node_event_desc_label.add_theme_font_size_override("normal_font_size", 18); node_event_desc_label.custom_minimum_size = Vector2(0, 60); vb.add_child(node_event_desc_label)
	var hint = Label.new(); hint.text = "投入正确的属性将获丰厚回报，投错则后果严重！（投入的点数会被消耗）"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.8, 0.5, 0.5)); hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; vb.add_child(hint)
	var grid = GridContainer.new(); grid.columns = 3; grid.add_theme_constant_override("h_separation", 15)
	grid.add_theme_constant_override("v_separation", 6); grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; vb.add_child(grid)
	for key in ["体质", "智力", "魅力", "财富", "运气", "社交", "意志"]:
		var ic = stat_icons.get(key, "•")
		var lb = Label.new(); lb.text = ic + key; lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lb.custom_minimum_size = Vector2(80, 32); lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var sl = HSlider.new(); sl.custom_minimum_size = Vector2(200, 32); sl.max_value = 0; sl.step = 1
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var vl = Label.new(); vl.text = "0"; vl.custom_minimum_size = Vector2(40, 32); vl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sl.value_changed.connect(func(v): vl.text = str(int(v)); _update_node_total())
		node_sliders[key] = {"slider": sl, "label": vl}
		grid.add_child(lb); grid.add_child(sl); grid.add_child(vl)
	node_total_label = Label.new(); node_total_label.text = "总投入：0 点"; node_total_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node_total_label.add_theme_font_size_override("font_size", 20); node_total_label.add_theme_color_override("font_color", Color(1, 1, 0.3)); vb.add_child(node_total_label)
	var sub = Button.new(); sub.text = "⚔️ 提交投入"; sub.custom_minimum_size = Vector2(220, 55)
	sub.add_theme_font_size_override("font_size", 20); sub.add_theme_color_override("font_color", Color(1.0, 0.8, 0.2))
	sub.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; sub.pressed.connect(_on_node_submit); vb.add_child(sub)

func _update_node_total():
	var total = 0
	for k in node_sliders.keys(): total += int(node_sliders[k]["slider"].value)
	node_total_label.text = "总投入：" + str(total) + " 点"
	var c = Color(0.6, 0.6, 0.6)
	if total >= 20: c = Color(1.0, 0.3, 0.3)
	elif total > 0: c = Color(1.0, 1.0, 0.3)
	node_total_label.add_theme_color_override("font_color", c)

func show_node_event(event_data: Dictionary):
	node_event_desc_label.text = "[color=#ffd700]【关键节点】[/color]\n" + event_data.get("event_description", "")
	var stats = GameManager.current_stats
	for key in node_sliders.keys():
		node_sliders[key]["slider"].max_value = stats.get(key, 0)
		node_sliders[key]["slider"].value = 0; node_sliders[key]["label"].text = "0"
	_update_node_total(); node_panel.visible = true; node_panel.modulate.a = 0.0
	create_tween().tween_property(node_panel, "modulate:a", 1.0, 0.3)

func _on_node_submit():
	EventBus.play_sfx.emit("click")
	var inv = {}
	for key in node_sliders.keys():
		var v = int(node_sliders[key]["slider"].value)
		if v > 0: inv[key] = v
	var tw = create_tween(); tw.tween_property(node_panel, "modulate:a", 0.0, 0.3)
	await tw.finished; node_panel.visible = false
	EventBus.node_investment_made.emit(inv)

func play_node_result(result: Dictionary):
	event_label.visible_characters = -1
	var level = result.get("result_level", "平局"); var reasoning = result.get("reasoning", "")
	var outcome = result.get("outcome_text", "")
	var lc = "#ffffff"
	match level:
		"大成功": lc = "#ffd700"
		"小成功": lc = "#00ff00"
		"平局": lc = "#cccccc"
		"小失败": lc = "#ff8800"
		"大失败": lc = "#ff0000"
	var d = "\n\n[center][font_size=26][color=" + lc + "][b]【" + level + "】[/b][/color][/font_size][/center]\n\n"
	if reasoning != "": d += "[color=#888888]" + reasoning + "[/color]\n\n"
	d += "[color=#555555]────────────────────[/color]\n\n" + outcome
	await _typewrite_slow(event_label.text + d)
	var item = result.get("item")
	if item != null and item is Dictionary and item.has("name"):
		var ic = "#ffd700" if level.find("成功") >= 0 else "#ff4444"
		event_label.text += "\n\n[color=" + ic + "]📦 获得道具：" + str(item["name"]) + " — " + str(item.get("description", "")) + "[/color]"
		_scroll()
	_show_stat_floats(result.get("stat_changes", {}))
	if result.get("is_dead", false): EventBus.screen_shake_requested.emit(20.0, 1.0)
	elif level == "大失败": EventBus.screen_shake_requested.emit(15.0, 0.8)
	elif level == "大成功": EventBus.play_sfx.emit("success")
	await get_tree().create_timer(2.5).timeout

func _show_stat_floats(changes: Dictionary):
	var idx = 0
	for sn in changes.keys():
		var v = changes[sn]
		if v == 0: continue
		EventBus.spawn_floating_text.emit(sn + " " + ("+" if v > 0 else "") + str(v), v > 0)
		if sn == "生命值" and v <= -15: EventBus.health_warning.emit()
		await get_tree().create_timer(0.4).timeout
		idx += 1

# ==================== 工具 ====================
func _scroll():
	await get_tree().process_frame
	if scroll_container: scroll_container.scroll_vertical = int(scroll_container.get_v_scroll_bar().max_value)

func typewrite_text(text: String):
	"""标准速打字机（用于事件描述等非掩盖阶段）"""
	is_typing = true; event_label.text = text
	var total = event_label.get_parsed_text().length(); event_label.visible_characters = 0
	for i in range(total):
		if not is_inside_tree(): break
		event_label.visible_characters += 1; _scroll()
		if i % 4 == 0: EventBus.play_sfx.emit("type")
		await get_tree().create_timer(0.02).timeout
	event_label.visible_characters = -1; is_typing = false

func _create_choice_buttons(choices: Array):
	for i in range(choices.size()):
		var card = ChoiceCardScene.instantiate(); choices_container.add_child(card); card.setup(i, choices[i], i * 0.15)
	await get_tree().create_timer(0.1).timeout; _scroll()

func _on_any_choice_made(_idx: int):
	for c in choices_container.get_children():
		if c is Button: c.disabled = true; create_tween().tween_property(c, "modulate:a", 0.4, 0.2)

func _clear_choices():
	for c in choices_container.get_children(): c.queue_free()
