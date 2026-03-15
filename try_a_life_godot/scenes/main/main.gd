extends Node2D

@onready var ui_layer = $UILayer
@onready var overlay_layer = $OverlayLayer
@onready var camera = $Camera2D

var menu_ui: Control; var game_ui: Control; var vfx_sys: Control; var loading_ui: Control
var shake_tween: Tween; var _is_first_event: bool = true

@export_group("Audio - BGM")
@export var bgm_menu: AudioStream
@export var bgm_stages: Array[AudioStream]
@export var bgm_epic: AudioStream
@export_group("Audio - SFX")
@export var sfx_hover: AudioStream; @export var sfx_click: AudioStream
@export var sfx_type: AudioStream; @export var sfx_dice: AudioStream
@export var sfx_roll_success: AudioStream; @export var sfx_roll_fail: AudioStream
@export var sfx_outcome_good: AudioStream; @export var sfx_outcome_bad: AudioStream

var _fallback_birth = {"modern":"一声啼哭划破产房的寂静…","xianxia":"混沌之中，一缕灵魂穿越轮回…","ancient":"烽烟四起的乱世中，又一个生命呱呱坠地…"}

func _ready():
	_init_scenes(); _connect_bus()
	if menu_ui: menu_ui.show()
	if game_ui: game_ui.hide()
	if AudioManager and bgm_menu: AudioManager.crossfade_bgm(bgm_menu)

func _init_scenes():
	var P = {"m":"res://scenes/ui/MenuUI.tscn","g":"res://scenes/ui/GameUI.tscn","v":"res://scenes/systems/VFXSystem.tscn","l":"res://scenes/ui/LoadingUI.tscn","t":"res://scenes/systems/ThemeSystem.tscn"}
	if ResourceLoader.exists(P["m"]): menu_ui = load(P["m"]).instantiate(); ui_layer.add_child(menu_ui)
	if ResourceLoader.exists(P["g"]): game_ui = load(P["g"]).instantiate(); ui_layer.add_child(game_ui)
	if ResourceLoader.exists(P["v"]): vfx_sys = load(P["v"]).instantiate(); overlay_layer.add_child(vfx_sys)
	if ResourceLoader.exists(P["l"]): loading_ui = load(P["l"]).instantiate(); overlay_layer.add_child(loading_ui)
	if ResourceLoader.exists(P["t"]): add_child(load(P["t"]).instantiate())

func _connect_bus():
	EventBus.game_start_requested.connect(_on_game_start)
	EventBus.choice_made.connect(_on_choice_made)
	EventBus.node_investment_made.connect(_on_node_invest)
	EventBus.event_generated.connect(_on_event_received)
	EventBus.screen_shake_requested.connect(_on_shake)
	EventBus.game_over.connect(_on_game_over)
	EventBus.play_sfx.connect(_on_sfx)
	EventBus.bgm_stage_changed.connect(_update_bgm)

# ==================== 音频 ====================
func _on_sfx(n: String):
	if not AudioManager: return
	match n:
		"hover": AudioManager.play_sfx(sfx_hover)
		"click": AudioManager.play_sfx(sfx_click)
		"type": AudioManager.play_type_sound(sfx_type)
		"dice": AudioManager.play_sfx(sfx_dice)
		"success": AudioManager.play_sfx(sfx_roll_success)
		"fail": AudioManager.play_sfx(sfx_roll_fail)
		"good": AudioManager.play_sfx(sfx_outcome_good)
		"bad": AudioManager.play_sfx(sfx_outcome_bad)

func _update_bgm(age: int):
	if bgm_stages.is_empty() or not AudioManager: return
	var i = 0
	if age > 6: i = 1
	if age > 15: i = 2
	if age > 25: i = 3
	if age > 40: i = 4
	if age > 55: i = 5
	if age > 70: i = 6
	if age > 85: i = 7
	i = clampi(i, 0, bgm_stages.size() - 1)
	if bgm_stages[i]: AudioManager.crossfade_bgm(bgm_stages[i])

# ==================== 游戏开始 ====================
func _on_game_start(w_key: String, c_name: String, gender: String, diff: String, stats: Dictionary):
	_is_first_event = true
	EventBus.ui_show_loading.emit(_fallback_birth.get(w_key, "一段崭新的命运即将展开..."))
	var res = await NetworkManager.start_game(w_key, c_name, gender, diff, stats)
	if res.has("error"): EventBus.ui_hide_loading.emit(); return
	if menu_ui: menu_ui.hide()
	if game_ui: game_ui.show(); game_ui.modulate.a = 0.0; create_tween().tween_property(game_ui, "modulate:a", 1.0, 0.5)
	_fetch_first_event()

func _fetch_first_event():
	var state = await NetworkManager.get_state()
	if state.has("error"): EventBus.ui_hide_loading.emit(); return
	EventBus.game_state_updated.emit(state)
	var ct = state.get("loading_texts", {})
	if ct.has("birth") and ct["birth"] != "": EventBus.ui_show_loading.emit(ct["birth"])
	if state.get("is_dead", false): EventBus.ui_hide_loading.emit(); return
	var ev = await NetworkManager.generate_event()
	EventBus.ui_hide_loading.emit()
	if ev.has("error"): return
	_is_first_event = false; _update_bgm(state.get("age", 1))
	EventBus.event_generated.emit(ev)

func _fetch_legacy():
	EventBus.ui_show_loading.emit("")
	var state = await NetworkManager.get_state()
	if state.has("error"): EventBus.ui_hide_loading.emit(); return
	EventBus.game_state_updated.emit(state)
	if state.get("is_dead", false): EventBus.ui_hide_loading.emit(); return
	var ev = await NetworkManager.generate_event()
	EventBus.ui_hide_loading.emit()
	if ev.has("error"): return
	_update_bgm(state.get("age", 1)); EventBus.event_generated.emit(ev)

# ==================== 事件中转（区分普通/节点） ====================
func _on_event_received(event_data: Dictionary):
	if event_data.get("type", "") == "node":
		_handle_node_event(event_data)
	else:
		if game_ui and game_ui.has_method("render_new_event"):
			game_ui.render_new_event(event_data)

# ==================== 普通事件：骰子 → 叙事 → 下一事件 ====================
func _on_choice_made(index: int):
	var roll = await NetworkManager.roll_dice(index)
	if roll.has("error"): return
	if game_ui and game_ui.has_method("play_dice_animation"): await game_ui.play_dice_animation(roll)
	else: await get_tree().create_timer(3.0).timeout
	var narr = await _wait_narrative()
	if narr.is_empty(): _fetch_legacy(); return
	var is_s = roll.get("is_success", false)
	if game_ui and game_ui.has_method("play_narrative_display"): await game_ui.play_narrative_display(narr, is_s)
	else: await get_tree().create_timer(2.0).timeout
	var state = await NetworkManager.get_state()
	if not state.has("error"): EventBus.game_state_updated.emit(state); _update_bgm(state.get("age", 1))
	if narr.get("is_dead", false):
		var age = state.get("age", 0) if not state.has("error") else 0
		EventBus.game_over.emit(narr.get("epic_ending", "一生平凡。"), age, narr.get("cause_of_death", "未知")); return
	await _consume_next()

func _wait_narrative() -> Dictionary:
	var f = await NetworkManager.poll_narrative()
	if f.get("ready", false): return f.get("data", {})
	if f.has("error"): return {}
	for i in range(30):
		await get_tree().create_timer(0.5).timeout
		var r = await NetworkManager.poll_narrative()
		if r.get("ready", false): return r.get("data", {})
		if r.has("error"): return {}
	return {}

func _consume_next():
	var f = await NetworkManager.poll_next_event()
	if f.get("ready", false): _apply_next(f); return
	EventBus.ui_show_loading.emit("")
	for i in range(40):
		await get_tree().create_timer(0.5).timeout
		var r = await NetworkManager.poll_next_event()
		if r.get("ready", false): EventBus.ui_hide_loading.emit(); _apply_next(r); return
	EventBus.ui_hide_loading.emit(); _fetch_legacy()

func _apply_next(data: Dictionary):
	var st = data.get("state", {}); var ev = data.get("event_data", {})
	if not st.is_empty(): EventBus.game_state_updated.emit(st); _update_bgm(st.get("age", 1))
	if st.get("is_dead", false): return
	if not ev.is_empty() and not ev.has("error"): EventBus.event_generated.emit(ev)
	else: _fetch_legacy()

# ==================== 节点事件（Boss 战） ====================
func _handle_node_event(event_data: Dictionary):
	var state = await NetworkManager.get_state()
	if not state.has("error"): EventBus.game_state_updated.emit(state)
	# 先展示事件描述
	if game_ui and game_ui.has_method("render_new_event"):
		await game_ui.render_new_event(event_data)
	# 然后弹出投入面板
	if game_ui and game_ui.has_method("show_node_event"):
		game_ui.show_node_event(event_data)

func _on_node_invest(investments: Dictionary):
	EventBus.ui_show_loading.emit("命运的天平正在称量你的付出...")
	var result = await NetworkManager.submit_node_choice(investments)
	EventBus.ui_hide_loading.emit()
	if result.has("error"): return
	if game_ui and game_ui.has_method("play_node_result"):
		await game_ui.play_node_result(result)
	var state = await NetworkManager.get_state()
	if not state.has("error"): EventBus.game_state_updated.emit(state); _update_bgm(state.get("age", 1))
	if result.get("is_dead", false):
		var age = state.get("age", 0) if not state.has("error") else 0
		EventBus.game_over.emit(result.get("epic_ending", "一生平凡。"), age, result.get("cause_of_death", "未知")); return
	_fetch_legacy()

# ==================== 震屏 & 结束 ====================
func _on_shake(intensity: float, duration: float):
	if not camera: return
	if shake_tween and shake_tween.is_valid(): shake_tween.kill()
	shake_tween = create_tween()
	for i in range(int(duration / 0.05)):
		shake_tween.tween_property(camera, "offset", Vector2(randf_range(-intensity, intensity), randf_range(-intensity, intensity)), 0.05)
	shake_tween.tween_property(camera, "offset", Vector2.ZERO, 0.05)

func _on_game_over(epic_ending: String, age: int, cause: String):
	if game_ui: create_tween().tween_property(game_ui, "modulate:a", 0.0, 1.5)
	if AudioManager and bgm_epic: AudioManager.crossfade_bgm(bgm_epic)
	if vfx_sys and vfx_sys.has_method("play_epic_ending_cinematic"):
		vfx_sys.play_epic_ending_cinematic(epic_ending, age, cause)
	else: await get_tree().create_timer(2.0).timeout; get_tree().reload_current_scene()
