import random
import logging
from typing import Dict, Any

from .prompt_builder import PromptBuilder
from .event_resolver import EventResolver

logger = logging.getLogger("LifeSimulator.Core")

class GameSession:
    """
    游戏进程的核心状态机 (State Machine)。
    记录玩家当前周目的所有信息，扮演调度器的角色。
    """
    def __init__(self, llm, world_config: Dict[str, Any], char_name: str, gender: str, difficulty: str, stats: Dict[str, int]):
        self.llm = llm
        
        # 世界观与配置缓存
        self.config = world_config
        self.world_info = world_config["info"]
        self.world_name = self.world_info["name"]
        self.attr_cfg = world_config["attributes"]
        self.node_ages = world_config.get("node_ages", [])
        self.node_templates = world_config.get("node_templates", {})
        self.age_themes = world_config.get("age_themes", {})
        self.age_constraints = world_config.get("age_constraints", {})
        self.world_specific_rules = world_config.get("world_specific_rules", "")
        self.display_to_stat = self.attr_cfg["display_to_stat"]
        self.stat_to_display = self.attr_cfg["display_names"]

        # 玩家设定与状态
        self.character_name = char_name
        self.gender = gender
        self.difficulty = difficulty
        self.age = 1
        self.stats = stats
        if "生命值" not in self.stats:
            self.stats["生命值"] = 100
            
        self.mood = 50
        self.is_dead = False
        self.cause_of_death = ""
        
        # 记忆与进度记录
        self.history = []
        self.milestones = []
        self.causal_tags = []
        
        # 【核心修复】初始化进阶系统的容器，防止存入数据时崩溃
        self.inventory = [] 
        self.npc_relations = {}
        
        # 缓存当前尚未解决的事件
        self.current_event_data = None 
        logger.info(f"【系统】核心状态机初始化完毕：[{char_name}] 降生于 [{self.world_name}]")
        
    def get_display_name(self, stat_key: str) -> str:
        return self.stat_to_display.get(stat_key, stat_key)

    def age_up(self):
        """流转岁月，执行每年必须扣除的消耗"""
        if self.is_dead: return
        self.age += 1
        self.stats["生命值"] -= 1  # 岁月的侵蚀
        
        if self.stats["生命值"] <= 0:
            self.is_dead = True
            self.cause_of_death = "寿终正寝"
        elif self.age >= 100:
            self.is_dead = True
            self.cause_of_death = "百年大限，含笑而终"

    def generate_next_event(self) -> Dict[str, Any]:
        """调度生成下一年度的事件"""
        
        # 1. 检查是否到达世界观设定的关键节点
        if self.age in self.node_ages:
            event_desc = self.node_templates.get(self.age, f"你迎来了人生的重要时刻（{self.age}岁节点）。")
            self.current_event_data = {"type": "node", "event_description": event_desc, "current_stats": self.stats}
            return self.current_event_data

        # 2. 抽取今年的人生主题，调用大模型生成
        theme = next((random.choice(th) for (amin, amax), th in self.age_themes.items() if amin <= self.age <= amax), "平平淡淡的一天")
        
        prompt = PromptBuilder.build_event_prompt(self, theme)
        sys_prompt = PromptBuilder.build_system_prompt(self, is_node=False)
        
        data = self.llm.generate_json(prompt, sys_prompt)
        
        # 3. 数据容错与兜底
        if not data or "choices" not in data or not isinstance(data["choices"], list):
            data = {
                "event_description": "这一年平平安安地过去了，没发生什么特别的事。",
                "choices": [{"text": "安静度日", "check_stat": "运气", "difficulty": 10, "success_outcome": "平安无事。", "fail_outcome": "稍有波折。", "success_stat_changes": {}, "fail_stat_changes": {}}]
            }
        
        data["type"] = "normal"
        self.current_event_data = data
        return data

    def resolve_normal_choice(self, choice_index: int) -> Dict[str, Any]:
        """委托 EventResolver 进行结算"""
        return EventResolver.resolve_normal_choice(self, choice_index)

    def resolve_node_event(self, investments: Dict[str, int]) -> Dict[str, Any]:
        """处理节点投入事件"""
        for stat, val in investments.items():
            self.stats[stat] -= val
        
        prompt = PromptBuilder.build_node_prompt(self, investments)
        sys_prompt = PromptBuilder.build_system_prompt(self, is_node=True)
        llm_data = self.llm.generate_json(prompt, sys_prompt, retry=1)
        
        return EventResolver.resolve_node_event(self, investments, llm_data)