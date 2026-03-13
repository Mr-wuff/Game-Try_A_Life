import random
import logging
from typing import Dict, Any

try:
    from systems.inventory_sys import InventorySystem
except ImportError:
    pass

logger = logging.getLogger("LifeSimulator.Core.Resolver")
STAT_KEYS = ["体质", "智力", "魅力", "财富", "运气", "社交", "意志"]

class EventResolver:
    """
    负责游戏中所有的数值计算、骰子检定、死亡判定规则。
    """
    
    @staticmethod
    def resolve_normal_choice(session: Any, choice_index: int) -> Dict[str, Any]:
        choices = session.current_event_data.get("choices", [])
        if choice_index < 0 or choice_index >= len(choices):
            choice_index = 0
            
        choice = choices[choice_index]
        check_stat_display = choice.get("check_stat", "运气")
        stat_key = session.display_to_stat.get(check_stat_display, "运气")
        player_stat_val = session.stats.get(stat_key, 0)
        
        difficulty = choice.get("difficulty", 40)
        roll_max = 40
        if session.difficulty == "地狱": roll_max = 30
        elif session.difficulty == "简单": roll_max = 50
            
        roll_val = random.randint(1, roll_max)
        total_roll = player_stat_val + roll_val
        is_success = total_roll >= difficulty
        
        outcome = choice.get("success_outcome", "成功了。") if is_success else choice.get("fail_outcome", "失败了。")
        changes_raw = choice.get("success_stat_changes", {}) if is_success else choice.get("fail_stat_changes", {})
        
        # 羁绊系统记录
        new_tag = choice.get("new_causal_tag", "").strip()
        if new_tag and new_tag not in session.causal_tags:
            session.causal_tags.append(new_tag)
            if len(session.causal_tags) > 5: session.causal_tags.pop(0)

        # 【核心修复】道具掉落系统接入，解析 JSON 提取物品
        items_raw = choice.get("items", [])
        if is_success and items_raw and isinstance(items_raw, list):
            for item_dict in items_raw:
                if isinstance(item_dict, dict) and "name" in item_dict:
                    try:
                        InventorySystem.add_item(session, item_dict)
                        outcome += f"\n[获得道具]: {item_dict['name']}"
                    except Exception as e:
                        logger.error(f"处理掉落道具失败: {e}")

        # 属性结算
        applied_changes = {}
        if isinstance(changes_raw, dict):
            for k, v in changes_raw.items():
                sk = session.display_to_stat.get(k, k)
                if sk in STAT_KEYS or sk == "生命值":
                    session.stats[sk] = max(0, min(200 if sk == "生命值" else 100, session.stats[sk] + v))
                    applied_changes[sk] = v

        # 幼年光环保护
        if not choice.get("is_dead") and session.age < 8 and session.stats["体质"] <= 0:
            session.stats["体质"] = 1
            session.stats["生命值"] -= 20
            outcome += "\n[幼年光环] 你大病一场险些夭折，但冥冥中的护佑让你挺了过来！"

        # 死亡结算判定
        if choice.get("is_dead") or session.stats["生命值"] <= 0:
            session.is_dead = True
            session.cause_of_death = "遭遇意外" if choice.get("is_dead") else "生命值耗尽"
        elif session.stats["体质"] <= 0:
            session.is_dead = True
            session.cause_of_death = "体质耗尽，身体崩溃"

        # 记录历史并长一岁
        session.history.append(f"{session.age}岁：{session.current_event_data.get('event_description', '')[:15]}… -> {outcome[:20]}…")
        session.age_up()

        epic_ending = None
        if session.is_dead:
            from .prompt_builder import PromptBuilder
            epic_prompt = PromptBuilder.build_epic_ending_prompt(session)
            epic_ending = session.llm.generate_text(epic_prompt, "你是一位极具共情能力的史诗传记作家，文风深邃、苍凉且充满温度。")
            if not epic_ending:
                epic_ending = "在这浩瀚的岁月长河中，你或许微小如尘埃，却依然努力绽放过独属于你的微光。"

        return {
            "is_success": is_success,
            "roll_data": {"base": player_stat_val, "roll": roll_val, "total": total_roll, "difficulty": difficulty, "check_stat": check_stat_display},
            "outcome_text": outcome,
            "stat_changes": applied_changes,
            "is_dead": session.is_dead,
            "cause_of_death": session.cause_of_death,
            "epic_ending": epic_ending
        }

    @staticmethod
    def resolve_node_event(session: Any, investments: Dict[str, int], llm_data: Dict[str, Any]) -> Dict[str, Any]:
        if not llm_data or "outcome" not in llm_data:
            for stat, val in investments.items(): 
                session.stats[stat] += val
            llm_data = {"outcome": "投入似乎没有引起太大波澜，岁月平淡流逝。", "stat_changes": {}, "is_dead": False}

        applied_changes = {}
        for k, v in llm_data.get("stat_changes", {}).items():
            sk = session.display_to_stat.get(k, k)
            if sk in STAT_KEYS or sk == "生命值":
                session.stats[sk] = max(0, min(200 if sk == "生命值" else 100, session.stats[sk] + v))
                applied_changes[sk] = v

        if llm_data.get("is_dead") or session.stats["生命值"] <= 0:
            session.is_dead = True
            session.cause_of_death = "遭遇意外" if llm_data.get("is_dead") else "生命值耗尽"

        session.milestones.append({"age": session.age, "event": session.current_event_data['event_description'][:10], "outcome": llm_data["outcome"][:15]})
        session.history.append(f"{session.age}岁（节点）：{llm_data['outcome'][:20]}…")
        session.age_up()

        epic_ending = None
        if session.is_dead:
            from .prompt_builder import PromptBuilder
            epic_prompt = PromptBuilder.build_epic_ending_prompt(session)
            epic_ending = session.llm.generate_text(epic_prompt, "你是一位极具共情能力的史诗传记作家，文风深邃、苍凉且充满温度。")
            if not epic_ending:
                epic_ending = "一生平凡。"

        return {
            "outcome_text": llm_data["outcome"],
            "stat_changes": applied_changes,
            "is_dead": session.is_dead,
            "cause_of_death": session.cause_of_death,
            "epic_ending": epic_ending
        }