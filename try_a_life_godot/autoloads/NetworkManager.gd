extends Node
# ==========================================
# NetworkManager.gd v4.1 — 含三阶段流程接口
# ==========================================

const BASE_URL = "http://127.0.0.1:8000/api"

func _make_async_request(endpoint: String, method: int, data: Dictionary = {}) -> Dictionary:
	var http_request = HTTPRequest.new()
	add_child(http_request)
	var headers = ["Content-Type: application/json"]
	var body = ""
	if not data.is_empty():
		body = JSON.stringify(data)
	var error = http_request.request(BASE_URL + endpoint, headers, method, body)
	if error != OK:
		push_error("HTTP 请求创建失败！请检查 Python 服务器是否开启。")
		http_request.queue_free()
		return {"error": "request_failed", "detail": "后端未启动"}
	var result = await http_request.request_completed
	http_request.queue_free()
	var response_code = result[1]
	var response_body = result[3].get_string_from_utf8()
	if response_code >= 200 and response_code < 300:
		var json_res = JSON.parse_string(response_body)
		if typeof(json_res) == TYPE_DICTIONARY:
			return json_res
		else:
			push_error("JSON 解析失败: " + response_body)
			return {"error": "json_parse_error"}
	else:
		push_error("服务器报错 [" + str(response_code) + "] : " + response_body)
		return {"error": "http_error", "code": response_code}

# --- 基础接口 ---
func start_game(w_key: String, c_name: String, gender: String, diff: String, stats: Dictionary) -> Dictionary:
	return await _make_async_request("/start_game", HTTPClient.METHOD_POST, {"world_key": w_key, "character_name": c_name, "gender": gender, "difficulty": diff, "stats": stats})

func get_state() -> Dictionary:
	return await _make_async_request("/get_state", HTTPClient.METHOD_GET)

func generate_event() -> Dictionary:
	return await _make_async_request("/generate_event", HTTPClient.METHOD_GET)

func submit_normal_choice(choice_index: int) -> Dictionary:
	return await _make_async_request("/submit_normal_choice", HTTPClient.METHOD_POST, {"choice_index": choice_index})

func submit_node_choice(investments: Dictionary) -> Dictionary:
	return await _make_async_request("/submit_node_choice", HTTPClient.METHOD_POST, {"investments": investments})

func get_leaderboard() -> Dictionary:
	return await _make_async_request("/get_leaderboard", HTTPClient.METHOD_GET)

# --- 三阶段流程接口 ---
func roll_dice(choice_index: int) -> Dictionary:
	return await _make_async_request("/roll_dice", HTTPClient.METHOD_POST, {"choice_index": choice_index})

func poll_narrative() -> Dictionary:
	return await _make_async_request("/poll_narrative", HTTPClient.METHOD_GET)

func poll_next_event() -> Dictionary:
	return await _make_async_request("/poll_next_event", HTTPClient.METHOD_GET)
