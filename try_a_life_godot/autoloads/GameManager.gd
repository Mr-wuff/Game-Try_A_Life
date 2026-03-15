extends Node
# ==========================================
# GameManager.gd v4.1 — 世界观解耦版
# 缓存后端下发的世界观配置供前端各模块读取
# ==========================================

var world_name: String = "未知世界"
var world_key: String = ""
var char_name: String = "旅人"
var current_age: int = 1
var current_stats: Dictionary = {}
var is_dead: bool = false
var cause_of_death: String = ""

# 进阶玩法缓存
var inventory: Array = []
var causal_tags: Array = []

# 【解耦】后端下发的世界观配置缓存
var loading_texts: Dictionary = {}
var age_headers: Dictionary = {}
var stat_descriptions: Dictionary = {}

func _ready():
	EventBus.game_state_updated.connect(_on_state_updated)
	EventBus.game_start_requested.connect(_on_game_start_requested)

func _on_game_start_requested(w_key: String, c_name: String, _gender: String, _diff: String, _stats: Dictionary):
	world_key = w_key
	char_name = c_name
	# 重置缓存
	loading_texts = {}
	age_headers = {}
	stat_descriptions = {}

func _on_state_updated(state_dict: Dictionary):
	if state_dict.has("world_name"): world_name = state_dict["world_name"]
	if state_dict.has("character_name"): char_name = state_dict["character_name"]
	if state_dict.has("age"): current_age = state_dict["age"]
	if state_dict.has("stats"): current_stats = state_dict["stats"]
	if state_dict.has("is_dead"): is_dead = state_dict["is_dead"]
	if state_dict.has("cause_of_death"): cause_of_death = state_dict["cause_of_death"]
	if state_dict.has("inventory"): inventory = state_dict["inventory"]
	if state_dict.has("causal_tags"): causal_tags = state_dict["causal_tags"]
	
	# 【解耦】缓存后端下发的世界观配置
	if state_dict.has("loading_texts"): loading_texts = state_dict["loading_texts"]
	if state_dict.has("age_headers"): age_headers = state_dict["age_headers"]
	if state_dict.has("stat_descriptions"): stat_descriptions = state_dict["stat_descriptions"]
	
	# 生命值警告
	if current_stats.has("生命值") and current_stats["生命值"] <= 20 and not is_dead:
		EventBus.health_warning.emit()
