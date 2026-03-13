import os
import json
import re
import importlib
import logging
from typing import Dict, Any

logger = logging.getLogger("LifeSimulator.WorldData")

def load_world_config(world_key: str) -> Dict[str, Any]:
    """
    工业级多态配置加载器。
    优先尝试读取 JSON 玩家模组，如果不存在，则读取系统内置的 Python 配置。
    """
    base_dir = os.path.dirname(os.path.abspath(__file__))
    json_path = os.path.join(base_dir, "worlds", f"{world_key}.json")

    # 1. 优先检测是否存在玩家自定义的 JSON 模组
    if os.path.exists(json_path):
        logger.info(f"检测到外挂模组: 加载 JSON 世界配置 [{world_key}.json]")
        return _load_json_config(json_path)

    # 2. 如果没有 JSON，尝试加载官方内置的 Python 模块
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

    raise ValueError(f"未知世界标识符: {world_key}，找不到对应的 .py 或 .json 配置文件。")

def _load_json_config(filepath: str) -> Dict[str, Any]:
    """解析玩家 DIY 的 JSON 模组，并进行底层数据类型的反序列化转换"""
    with open(filepath, 'r', encoding='utf-8') as f:
        data = json.load(f)
    
    # 核心修复：JSON 的 Key 只能是字符串。
    # 玩家在 JSON 里写 "0-3": "描述"，这里将它转换回 Python 引擎所需的 (0, 3): "描述" 格式
    _parse_json_tuples(data, "age_themes")
    _parse_json_tuples(data, "age_constraints")
    
    # 将 node_templates 的 Key 从字符串 "10" 转换为整数 10
    if "node_templates" in data:
        data["node_templates"] = {int(k): v for k, v in data["node_templates"].items()}
        
    return _process_config(data)

def _parse_json_tuples(data: dict, key: str):
    """将 JSON 中的 "min-max" 字符串键转换为 Python 的 (min, max) 元组键"""
    if key in data and isinstance(data[key], dict):
        new_dict = {}
        for k, v in data[key].items():
            if isinstance(k, str) and "-" in k:
                try:
                    parts = k.split("-")
                    new_dict[(int(parts[0]), int(parts[1]))] = v
                except ValueError:
                    logger.warning(f"JSON 模组 {key} 字段中存在非法的区间键: {k}，已跳过。")
            else:
                new_dict[k] = v
        data[key] = new_dict

def _process_config(config: Dict[str, Any]) -> Dict[str, Any]:
    """统一的后处理流水线：编译正则、补全默认字段"""
    # 1. 自动推导属性映射 (根骨 -> 体质)
    if "display_to_stat" not in config["attributes"]:
        config["attributes"]["display_to_stat"] = {
            v: k for k, v in config["attributes"]["display_names"].items()
        }
        
    # 2. 预编译所有违禁词正则，极大提升大模型文本清洗时的速度
    forbidden_list = config.get("forbidden_patterns", [])
    config["compiled_forbidden"] = [re.compile(p, re.IGNORECASE) for p in forbidden_list]
    
    # 3. 兜底保护
    config.setdefault("node_ages", [])
    config.setdefault("age_constraints", {})
    config.setdefault("causal_tags", [])
    
    return config