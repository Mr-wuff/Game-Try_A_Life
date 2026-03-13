extends Node2D
class_name ThemeSystem

# 预留给未来的粒子系统特效
var ambient_particles: CPUParticles2D

func _ready():
	# 监听游戏开始信号，在第一时间获知当前世界
	EventBus.game_start_requested.connect(_on_game_start)

func _on_game_start(world_key: String, _c_name: String, _gender: String, _diff: String, _stats: Dictionary):
	_apply_world_theme(world_key)

func _apply_world_theme(world_key: String):
	# 清理旧粒子
	if ambient_particles:
		ambient_particles.queue_free()
		ambient_particles = null
		
	# 根据不同的世界标识，切换全局滤镜或生成环境粒子
	match world_key:
		"xianxia":
			_create_xianxia_particles()
		"ancient":
			_create_ancient_particles()
		"modern":
			pass # 现代都市保持原样

func _create_xianxia_particles():
	ambient_particles = CPUParticles2D.new()
	ambient_particles.amount = 30
	ambient_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	
	# 【核心修复】动态获取屏幕尺寸，完美自适应任何分辨率
	var screen_size = get_viewport_rect().size
	ambient_particles.emission_rect_extents = Vector2(screen_size.x / 2.0, screen_size.y / 2.0) 
	ambient_particles.position = Vector2(screen_size.x / 2.0, screen_size.y / 2.0) 
	
	ambient_particles.direction = Vector2(0, -1) # 向上飘
	ambient_particles.gravity = Vector2(0, -5)
	ambient_particles.initial_velocity_min = 10.0
	ambient_particles.initial_velocity_max = 30.0
	ambient_particles.scale_amount_min = 1.0
	ambient_particles.scale_amount_max = 3.0
	ambient_particles.color = Color(0.5, 1.0, 0.8, 0.4) # 青色半透明灵气
	add_child(ambient_particles)

func _create_ancient_particles():
	ambient_particles = CPUParticles2D.new()
	ambient_particles.amount = 50
	ambient_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	
	# 【核心修复】动态获取屏幕尺寸
	var screen_size = get_viewport_rect().size
	ambient_particles.emission_rect_extents = Vector2(screen_size.x / 2.0, 10) 
	ambient_particles.position = Vector2(screen_size.x / 2.0, -20) # 屏幕顶部发射
	
	ambient_particles.direction = Vector2(0, 1) # 向下落
	ambient_particles.gravity = Vector2(0, 30)
	ambient_particles.initial_velocity_max = 20.0
	ambient_particles.scale_amount_min = 2.0
	ambient_particles.scale_amount_max = 4.0
	ambient_particles.color = Color(0.3, 0.3, 0.3, 0.6) # 黑色灰烬
	add_child(ambient_particles)
