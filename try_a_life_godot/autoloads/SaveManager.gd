extends Node
# ==========================================
# SaveManager.gd - 负责读写本地配置文件和存档
# ==========================================

const SETTINGS_PATH = "user://settings.cfg"
var config = ConfigFile.new()

func _ready():
	load_settings()

func load_settings():
	var err = config.load(SETTINGS_PATH)
	if err == OK:
		# 读取主音量并应用到总线
		var master_vol = config.get_value("Audio", "MasterVolume", 0.5)
		AudioServer.set_bus_volume_db(0, linear_to_db(master_vol))
	else:
		# 默认设置
		save_setting("Audio", "MasterVolume", 0.5)

func save_setting(section: String, key: String, value: Variant):
	config.set_value(section, key, value)
	config.save(SETTINGS_PATH)
