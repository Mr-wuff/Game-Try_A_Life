extends Node
# ==========================================
# GameManager.gd - 前端游戏状态缓存库
# 任何 UI 都可以直接读取 GameManager.current_stats
# ==========================================

var world_name: String = "未知世界"
var char_name: String = "旅人"
var current_age: int = 1
var current_stats: Dictionary = {}
var is_dead: bool = false
var cause_of_death: String = ""

# 进阶玩法缓存
var inventory: Array = []
var causal_tags: Array = []

func _ready():
	# 监听状态更新信号，自动同步本地缓存
	EventBus.game_state_updated.connect(_on_state_updated)

func _on_state_updated(state_dict: Dictionary):
	if state_dict.has("world_name"): world_name = state_dict["world_name"]
	if state_dict.has("character_name"): char_name = state_dict["character_name"]
	if state_dict.has("age"): current_age = state_dict["age"]
	if state_dict.has("stats"): current_stats = state_dict["stats"]
	if state_dict.has("is_dead"): is_dead = state_dict["is_dead"]
	if state_dict.has("cause_of_death"): cause_of_death = state_dict["cause_of_death"]
	
	# 如果后端传来了进阶数据
	if state_dict.has("inventory"): inventory = state_dict["inventory"]
	if state_dict.has("causal_tags"): causal_tags = state_dict["causal_tags"]
	
	# 检测生命值警告
	if current_stats.has("生命值") and current_stats["生命值"] <= 20 and not is_dead:
		EventBus.health_warning.emit()
