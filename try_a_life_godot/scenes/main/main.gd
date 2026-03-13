extends Node2D

@onready var ui_layer = $UILayer
@onready var overlay_layer = $OverlayLayer
@onready var camera = $Camera2D

var menu_ui: Control
var game_ui: Control
var vfx_sys: Control
var loading_ui: Control

var shake_tween: Tween

# =========================================================
# 🎵 音频资源导出槽 (这里就是右侧面板会显示的槽位！)
# =========================================================
@export_group("Audio - BGM (背景音乐)")
@export var bgm_menu: AudioStream             
@export var bgm_stages: Array[AudioStream]    
@export var bgm_epic: AudioStream             

@export_group("Audio - SFX (音效)")
@export var sfx_hover: AudioStream            
@export var sfx_click: AudioStream            
@export var sfx_type: AudioStream             
@export var sfx_dice: AudioStream             
@export var sfx_roll_success: AudioStream     
@export var sfx_roll_fail: AudioStream        
@export var sfx_outcome_good: AudioStream     
@export var sfx_outcome_bad: AudioStream      

func _ready():
	_init_sub_scenes()
	_connect_event_bus()
	
	if menu_ui: menu_ui.show()
	if game_ui: game_ui.hide()
	
	# 启动时播放主菜单 BGM
	if AudioManager and bgm_menu:
		AudioManager.crossfade_bgm(bgm_menu)

func _init_sub_scenes():
	# 动态加载所有子场景模块 (彻底解决 Unknown Class 报错)
	var menu_path = "res://scenes/ui/MenuUI.tscn"
	var game_path = "res://scenes/ui/GameUI.tscn"
	var vfx_path = "res://scenes/systems/VFXSystem.tscn"
	var loading_path = "res://scenes/ui/LoadingUI.tscn"
	var theme_path = "res://scenes/systems/ThemeSystem.tscn"
	
	if ResourceLoader.exists(menu_path):
		menu_ui = load(menu_path).instantiate()
		ui_layer.add_child(menu_ui)
		
	if ResourceLoader.exists(game_path):
		game_ui = load(game_path).instantiate()
		ui_layer.add_child(game_ui)
		
	if ResourceLoader.exists(vfx_path):
		vfx_sys = load(vfx_path).instantiate()
		overlay_layer.add_child(vfx_sys)
		
	if ResourceLoader.exists(loading_path):
		loading_ui = load(loading_path).instantiate()
		overlay_layer.add_child(loading_ui)
		
	if ResourceLoader.exists(theme_path):
		var theme_sys = load(theme_path).instantiate()
		add_child(theme_sys)

func _connect_event_bus():
	EventBus.game_start_requested.connect(_on_game_start_requested)
	EventBus.choice_made.connect(_on_choice_made)
	EventBus.screen_shake_requested.connect(_on_screen_shake)
	EventBus.game_over.connect(_on_game_over)
	
	# 音频路由绑定
	EventBus.play_sfx.connect(_on_play_sfx)
	EventBus.bgm_stage_changed.connect(_update_stage_bgm)

# --- 音效总控路由 ---
func _on_play_sfx(sfx_name: String):
	if not AudioManager: return
	match sfx_name:
		"hover": AudioManager.play_sfx(sfx_hover)
		"click": AudioManager.play_sfx(sfx_click)
		"type": AudioManager.play_type_sound(sfx_type)
		"dice": AudioManager.play_sfx(sfx_dice)
		"success": AudioManager.play_sfx(sfx_roll_success)
		"fail": AudioManager.play_sfx(sfx_roll_fail)
		"good": AudioManager.play_sfx(sfx_outcome_good)
		"bad": AudioManager.play_sfx(sfx_outcome_bad)

# --- BGM 总控路由 ---
func _update_stage_bgm(age: int):
	if bgm_stages.is_empty() or not AudioManager: return
	
	var target_stage = 0
	if age <= 6: target_stage = 0
	elif age <= 15: target_stage = 1
	elif age <= 25: target_stage = 2
	elif age <= 40: target_stage = 3
	elif age <= 55: target_stage = 4
	elif age <= 70: target_stage = 5
	elif age <= 85: target_stage = 6
	else: target_stage = 7
	
	target_stage = clampi(target_stage, 0, bgm_stages.size() - 1)
	var stream = bgm_stages[target_stage]
	if stream:
		AudioManager.crossfade_bgm(stream)

# --- 游戏核心控制流 ---
func _on_game_start_requested(w_key: String, c_name: String, gender: String, diff: String, stats: Dictionary):
	EventBus.ui_show_loading.emit("神明正在重塑躯体...")
	
	var res = await NetworkManager.start_game(w_key, c_name, gender, diff, stats)
	
	if res.has("error"):
		EventBus.ui_hide_loading.emit()
		push_error("创世异常: " + str(res))
		return
		
	if menu_ui: 
		menu_ui.hide()
	if game_ui: 
		game_ui.show()
		game_ui.modulate.a = 0.0
		create_tween().tween_property(game_ui, "modulate:a", 1.0, 0.5)
	
	_update_stage_bgm(1) # 进入第一阶段音乐
	fetch_next_event()

func fetch_next_event():
	EventBus.ui_show_loading.emit("光阴流转，命运继续...")
	
	var state = await NetworkManager.get_state()
	if state.has("error"): 
		EventBus.ui_hide_loading.emit()
		return
		
	EventBus.game_state_updated.emit(state)
	
	if state.get("is_dead", false): 
		EventBus.ui_hide_loading.emit()
		return 
		
	var event_data = await NetworkManager.generate_event()
	EventBus.ui_hide_loading.emit()
	
	if event_data.has("error"): return
		
	EventBus.event_generated.emit(event_data)

func _on_choice_made(index: int):
	var result = await NetworkManager.submit_normal_choice(index)
	if result.has("error"): return
	
	if game_ui and game_ui.has_method("play_choice_resolution"):
		await game_ui.play_choice_resolution(result)
	else:
		await get_tree().create_timer(2.0).timeout 
		
	if result.get("is_dead", false):
		var state = await NetworkManager.get_state()
		var ending = result.get("epic_ending", "一生平凡。")
		EventBus.game_over.emit(ending, state.get("age", 0), state.get("cause_of_death", "未知"))
		return
		
	fetch_next_event()

func _on_screen_shake(intensity: float, duration: float):
	if not camera: return
	if shake_tween and shake_tween.is_valid(): 
		shake_tween.kill() 
		
	shake_tween = create_tween()
	var steps = int(duration / 0.05)
	for i in range(steps):
		var random_offset = Vector2(randf_range(-intensity, intensity), randf_range(-intensity, intensity))
		shake_tween.tween_property(camera, "offset", random_offset, 0.05)
	shake_tween.tween_property(camera, "offset", Vector2.ZERO, 0.05)

func _on_game_over(epic_ending: String, age: int, cause: String):
	if game_ui:
		create_tween().tween_property(game_ui, "modulate:a", 0.0, 1.5)
		
	# 播放史诗谢幕 BGM
	if AudioManager and bgm_epic:
		AudioManager.crossfade_bgm(bgm_epic)
		
	if vfx_sys and vfx_sys.has_method("play_epic_ending_cinematic"):
		vfx_sys.play_epic_ending_cinematic(epic_ending, age, cause)
	else:
		await get_tree().create_timer(2.0).timeout
		get_tree().reload_current_scene()
