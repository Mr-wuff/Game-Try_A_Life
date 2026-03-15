import random
import logging
from typing import Dict, Any, Optional

from .prompt_builder import PromptBuilder
from .event_resolver import EventResolver

logger = logging.getLogger("LifeSimulator.Core")


class GameSession:
    """
    游戏进程的核心状态机 v4.0
    世界观完全解耦版：初始年龄、最大寿命、奖惩限制、NPC、过场文本等全部从世界观配置读取
    """

    def __init__(self, llm, world_config: Dict[str, Any], char_name: str,
                 gender: str, difficulty: str, stats: Dict[str, int]):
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
        self.display_to_stat = self.attr_cfg.get("display_to_stat", {})
        self.stat_to_display = self.attr_cfg.get("display_names", {})

        # 【解耦】从世界观配置读取角色设定
        char_config = world_config.get("character", {})
        self._start_age = char_config.get("start_age", 1)
        self._max_age = char_config.get("max_age", 100)
        self._initial_hp = char_config.get("initial_hp", 100)

        # 【解耦】奖惩限制
        self.reward_limits = world_config.get("reward_limits", {
            "max_reward": 5, "max_penalty": -8, "hp_max_penalty": -15
        })

        # 【解耦】过场文本配置
        self.loading_texts = world_config.get("loading_texts", {})

        # 【解耦】NPC 配置
        self.npcs_config = world_config.get("npcs", [])

        # 【解耦】年龄标题配置
        self.age_headers = world_config.get("age_headers", {})

        # 玩家设定与状态
        self.character_name = char_name
        self.gender = gender
        self.difficulty = difficulty
        self.age = self._start_age  # 使用世界观配置的初始年龄
        self.stats = stats
        if "生命值" not in self.stats:
            self.stats["生命值"] = self._initial_hp

        self.mood = 50
        self.is_dead = False
        self.cause_of_death = ""

        # 记忆与进度
        self.history = []
        self.milestones = []
        self.causal_tags = []

        # 进阶系统
        self.inventory = []
        self.npc_relations = {}
        self.streak = 0
        self._hidden_event_cooldown = 0
        self._hidden_trigger_hint = ""

        self.current_event_data = None
        logger.info(f"【系统】状态机初始化：[{char_name}] 降生于 [{self.world_name}]，初始年龄 {self.age}")

    def get_display_name(self, stat_key: str) -> str:
        return self.stat_to_display.get(stat_key, stat_key)

    def age_up(self):
        if self.is_dead:
            return
        self.age += 1
        self.stats["生命值"] -= 1

        if self.stats["生命值"] <= 0:
            self.is_dead = True
            self.cause_of_death = "寿终正寝"
        elif self.age >= self._max_age:  # 使用世界观配置的最大寿命
            self.is_dead = True
            self.cause_of_death = "大限已至，含笑而终"

        if self._hidden_event_cooldown > 0:
            self._hidden_event_cooldown -= 1

    # =============================================================
    # 生成下一年度事件
    # =============================================================
    def generate_next_event(self) -> Dict[str, Any]:
        self._hidden_trigger_hint = ""

        # 1. 关键节点
        if self.age in self.node_ages:
            event_desc = self.node_templates.get(
                self.age, f"你迎来了人生的重要时刻（{self.age}岁节点）。"
            )
            self.current_event_data = {
                "type": "node",
                "event_description": event_desc,
                "current_stats": self.stats
            }
            return self.current_event_data

        # 2. 隐藏事件
        hidden_trigger = self._check_hidden_triggers()
        if hidden_trigger:
            return self._generate_hidden_event(hidden_trigger)

        # 3. 常规事件
        theme = next(
            (random.choice(th) for (amin, amax), th in self.age_themes.items()
             if amin <= self.age <= amax),
            "平平淡淡的一天"
        )

        prompt = PromptBuilder.build_event_prompt(self, theme)
        sys_prompt = PromptBuilder.build_system_prompt(self, is_node=False)
        data = self.llm.generate_json(prompt, sys_prompt)

        if not data or "choices" not in data or not isinstance(data["choices"], list):
            data = {
                "event_description": "这一年平平安安地过去了，没发生什么特别的事。",
                "choices": [{
                    "text": "安静度日", "check_stat": "运气", "difficulty": 10,
                    "success_outcome": "平安无事。", "fail_outcome": "稍有波折。",
                    "success_stat_changes": {}, "fail_stat_changes": {}
                }]
            }

        data["type"] = "normal"
        self.current_event_data = data
        return data

    def _check_hidden_triggers(self) -> Optional[str]:
        if self._hidden_event_cooldown > 0:
            return None
        if random.random() > 0.20:
            return None

        triggers = []
        if self.stats.get("魅力", 0) >= 35:
            triggers.append("极高的魅力引来了意想不到的邂逅或陷阱")
        if self.stats.get("智力", 0) >= 40:
            triggers.append("过人的才智让你发现了常人无法注意到的秘密")
        if self.stats.get("财富", 0) >= 40:
            triggers.append("巨额财富引来了觊觎者的目光")
        if self.stats.get("运气", 0) >= 35:
            triggers.append("难以置信的好运降临")
        if self.stats.get("财富", 0) <= 5 and self.age > self._start_age + 17:
            triggers.append("穷困潦倒之际，命运的转折悄然来临")
        if self.stats.get("意志", 0) <= 5 and self.age > self._start_age + 11:
            triggers.append("意志力跌入谷底，一场心理危机正在逼近")
        if self.stats.get("生命值", 0) <= 25 and self.stats.get("生命值", 0) > 0:
            triggers.append("在死亡的阴影笼罩下，你对生命有了全新的感悟")
        if self.stats.get("智力", 0) >= 35 and self.stats.get("运气", 0) >= 30:
            triggers.append("天赋异禀且运势亨通，改变命运轨迹的契机出现了")

        if triggers:
            chosen = random.choice(triggers)
            logger.info(f"🌟 隐藏事件触发：{chosen}")
            return chosen
        return None

    def _generate_hidden_event(self, trigger_desc: str) -> Dict[str, Any]:
        self._hidden_event_cooldown = 8
        prompt = PromptBuilder.build_hidden_event_prompt(self, trigger_desc)
        sys_prompt = PromptBuilder.build_system_prompt(self, is_node=False)
        data = self.llm.generate_json(prompt, sys_prompt)

        if not data or "choices" not in data or not isinstance(data["choices"], list):
            logger.warning("隐藏事件生成失败，回退普通事件")
            self._hidden_trigger_hint = f"【特殊提示】{trigger_desc}。请围绕这个主题生成事件。"
            return self.generate_next_event()

        data["type"] = "normal"
        data["is_hidden"] = True
        self.current_event_data = data
        return data

    def generate_inner_monologue(self, event_desc: str, outcome: str, is_success: bool) -> str:
        try:
            prompt = PromptBuilder.build_inner_monologue_prompt(self, event_desc, outcome, is_success)
            sys_prompt = f"你是{self.world_name}世界中名为{self.character_name}的角色。只输出一句话。"
            text = self.llm.generate_text(prompt, sys_prompt)
            if text:
                text = text.strip().strip('"').strip("'").strip("\u201c").strip("\u201d").strip()
                if len(text) <= 50:
                    return text
            return ""
        except Exception as e:
            logger.warning(f"内心独白生成失败: {e}")
            return ""

    # 委托结算
    def resolve_normal_choice(self, choice_index: int) -> Dict[str, Any]:
        return EventResolver.resolve_normal_choice(self, choice_index)

    def resolve_node_event(self, investments: Dict[str, int]) -> Dict[str, Any]:
        """Boss 战：先扣除投入，再调用 LLM 评估"""
        # 扣除投入的属性点
        for stat, val in investments.items():
            self.stats[stat] -= val

        # 使用新的 Boss 战 Prompt
        prompt = PromptBuilder.build_node_resolve_prompt(self, investments)
        sys_prompt = (
            f"你是{self.world_name}世界的公正裁判。"
            "严格按照投入适配度评分标准判定结果。"
            "输出合法的 JSON，禁止额外解释。"
        )
        llm_data = self.llm.generate_json(prompt, sys_prompt, retry=1)

        return EventResolver.resolve_node_event(self, investments, llm_data)