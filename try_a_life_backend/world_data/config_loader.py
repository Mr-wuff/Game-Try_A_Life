import os
import json
import re
import importlib
import logging
from typing import Dict, Any

logger = logging.getLogger("LifeSimulator.WorldData")


def load_world_config(world_key: str) -> Dict[str, Any]:
    """
    工业级多态配置加载器 v2.0
    优先 JSON 玩家模组，否则读取内置 Python 配置。
    支持完全解耦的世界观字段（character、npcs、reward_limits、loading_texts 等）。
    """
    base_dir = os.path.dirname(os.path.abspath(__file__))
    json_path = os.path.join(base_dir, "worlds", f"{world_key}.json")

    if os.path.exists(json_path):
        logger.info(f"检测到外挂模组: 加载 JSON 世界配置 [{world_key}.json]")
        return _load_json_config(json_path)

    module_map = {
        "modern": "world_data.worlds.modern",
        "xianxia": "world_data.worlds.xianxia",
        "ancient": "world_data.worlds.ancient",
    }

    if world_key in module_map:
        try:
            logger.info(f"加载官方内置世界: [{world_key}]")
            module = importlib.import_module(module_map[world_key])
            raw_config = module.WORLD_CONFIG
            return _process_config(raw_config)
        except Exception as e:
            logger.error(f"加载内置世界 {world_key} 失败: {e}")
            raise

    raise ValueError(f"未知世界标识符: {world_key}")


def _load_json_config(filepath: str) -> Dict[str, Any]:
    with open(filepath, 'r', encoding='utf-8') as f:
        data = json.load(f)

    _parse_json_tuples(data, "age_themes")
    _parse_json_tuples(data, "age_constraints")

    if "node_templates" in data:
        data["node_templates"] = {int(k): v for k, v in data["node_templates"].items()}

    return _process_config(data)


def _parse_json_tuples(data: dict, key: str):
    if key in data and isinstance(data[key], dict):
        new_dict = {}
        for k, v in data[key].items():
            if isinstance(k, str) and "-" in k:
                try:
                    parts = k.split("-")
                    new_dict[(int(parts[0]), int(parts[1]))] = v
                except ValueError:
                    logger.warning(f"JSON 模组 {key} 字段中存在非法区间键: {k}，已跳过。")
            else:
                new_dict[k] = v
        data[key] = new_dict


def _process_config(config: Dict[str, Any]) -> Dict[str, Any]:
    """统一后处理：补全默认字段、编译正则、自动推导映射"""

    # 1. 属性映射自动推导
    attrs = config.get("attributes", {})
    if "display_to_stat" not in attrs and "display_names" in attrs:
        attrs["display_to_stat"] = {v: k for k, v in attrs["display_names"].items()}
    # 补全 descriptions 默认值
    attrs.setdefault("descriptions", {})

    # 2. 编译违禁词正则
    forbidden_list = config.get("forbidden_patterns", [])
    config["compiled_forbidden"] = [re.compile(p, re.IGNORECASE) for p in forbidden_list]

    # 3. 基础字段兜底
    config.setdefault("node_ages", [])
    config.setdefault("node_templates", {})
    config.setdefault("age_constraints", {})
    config.setdefault("age_themes", {})
    config.setdefault("world_specific_rules", "")
    config.setdefault("place_pattern", "")
    config.setdefault("common_characters", [])

    # 4. 【新增】解耦字段兜底
    config.setdefault("character", {
        "start_age": 1,
        "max_age": 100,
        "initial_hp": 100,
        "birth_description": "一段崭新的命运即将展开...",
        "backstory": ""
    })
    config.setdefault("npcs", [])
    config.setdefault("relationships", {})
    config.setdefault("reward_limits", {
        "max_reward": 5,
        "max_penalty": -8,
        "hp_max_penalty": -15
    })
    config.setdefault("loading_texts", {})
    config.setdefault("age_headers", {})

    # 5. info 字段兜底
    config.setdefault("info", {"name": "未知世界", "rules": "", "description": ""})

    return config