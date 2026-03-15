import random
import re
import json
import logging
from typing import Dict, Any, Tuple

try:
    from systems.inventory_sys import InventorySystem
except ImportError:
    pass

logger = logging.getLogger("LifeSimulator.Core.Resolver")
STAT_KEYS = ["体质", "智力", "魅力", "财富", "运气", "社交", "意志"]


class EventResolver:
    """
    v4.1 —— 稳定性修复版
    修复：属性变化钳位、兜底叙事增强、LLM 输出容错
    """

    # =============================================================
    # Phase 1: 掷骰子（瞬时，纯数学）
    # =============================================================
    @staticmethod
    def roll_dice(session: Any, choice_index: int) -> Dict[str, Any]:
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

        return {
            "choice_index": choice_index,
            "choice_text": choice.get("text", ""),
            "check_stat": check_stat_display,
            "is_success": is_success,
            "roll_data": {
                "base": player_stat_val,
                "roll": roll_val,
                "total": total_roll,
                "difficulty": difficulty,
            }
        }

    # =============================================================
    # Phase 2: LLM 叙事推理（耗时，后台线程执行）
    # =============================================================
    @staticmethod
    def resolve_narrative(session: Any, roll_result: Dict[str, Any]) -> Dict[str, Any]:
        from .prompt_builder import PromptBuilder

        choice_index = roll_result["choice_index"]
        choice_text = roll_result["choice_text"]
        check_stat = roll_result["check_stat"]
        is_success = roll_result["is_success"]
        roll_data = roll_result["roll_data"]

        choices = session.current_event_data.get("choices", [])
        choice = choices[choice_index] if choice_index < len(choices) else {}

        # --- 调用 LLM 推理叙事 ---
        narrative_prompt = PromptBuilder.build_narrative_prompt(
            session, choice_text, check_stat,
            is_success, roll_data["total"], roll_data["difficulty"]
        )
        sys_prompt = (
            f"你是{session.world_name}世界中的全知叙述者。"
            "用富有画面感的文笔叙述事件经过。"
            "严格遵循检定结果（成功或失败）。"
        )

        raw_narrative = ""
        try:
            raw_narrative = session.llm.generate_text(narrative_prompt, sys_prompt)
        except Exception as e:
            logger.error(f"LLM 叙事推理异常: {e}")

        # 【稳定性修复】LLM 返回空时，使用选项中预写的 outcome 作为兜底
        if not raw_narrative or len(raw_narrative.strip()) < 5:
            fallback_key = "success_outcome" if is_success else "fail_outcome"
            raw_narrative = choice.get(fallback_key, "事情就这样发生了，结果出乎意料。")
            logger.warning(f"LLM 叙事为空，使用兜底文本: {raw_narrative[:30]}...")

        # --- 从叙事文本中提取属性变化和羁绊 ---
        narrative_text, stat_changes_from_llm, new_tag = EventResolver._parse_narrative(raw_narrative)

        # 如果 LLM 没有输出属性变化，使用选项中预设的
        if not stat_changes_from_llm:
            changes_raw = choice.get("success_stat_changes" if is_success else "fail_stat_changes", {})
        else:
            changes_raw = stat_changes_from_llm

        # 【核心修复】属性变化钳位——防止 LLM 输出过大的数值
        reward_limits = getattr(session, 'reward_limits', {})
        changes_raw = EventResolver._clamp_stat_changes(changes_raw, reward_limits)

        # --- 属性结算 ---
        applied_changes = {}
        if isinstance(changes_raw, dict):
            for k, v in changes_raw.items():
                try:
                    v = int(v)
                except (ValueError, TypeError):
                    continue
                sk = session.display_to_stat.get(k, k)
                if sk in STAT_KEYS or sk == "生命值":
                    session.stats[sk] = max(0, min(200 if sk == "生命值" else 100, session.stats[sk] + v))
                    applied_changes[sk] = v

        # 羁绊
        if new_tag and new_tag not in session.causal_tags:
            session.causal_tags.append(new_tag)
            if len(session.causal_tags) > 5:
                session.causal_tags.pop(0)

        # 道具
        items_raw = choice.get("items", [])
        if is_success and items_raw and isinstance(items_raw, list):
            for item_dict in items_raw:
                if isinstance(item_dict, dict) and "name" in item_dict:
                    try:
                        InventorySystem.add_item(session, item_dict)
                        narrative_text += f"\n[获得道具]: {item_dict['name']}"
                    except:
                        pass

        # 幼年光环
        start_age = getattr(session, '_start_age', 1)
        if not choice.get("is_dead") and session.age < start_age + 7 and session.stats.get("体质", 1) <= 0:
            session.stats["体质"] = 1
            session.stats["生命值"] -= 20
            narrative_text += "\n（幼年光环：大病一场险些夭折，但冥冥中的护佑让你挺了过来！）"

        # 死亡判定
        if choice.get("is_dead") or session.stats.get("生命值", 0) <= 0:
            session.is_dead = True
            session.cause_of_death = "遭遇意外" if choice.get("is_dead") else "生命值耗尽"
        elif session.stats.get("体质", 1) <= 0:
            session.is_dead = True
            session.cause_of_death = "体质耗尽，身体崩溃"

        # 记录历史
        event_desc = session.current_event_data.get("event_description", "")
        session.history.append(f"{session.age}岁：{event_desc[:15]}… -> {narrative_text[:20]}…")

        # 里程碑（只记录有戏剧性的事件）
        total_change = abs(sum(applied_changes.values())) if applied_changes else 0
        if total_change >= 5 or new_tag or session.is_dead:
            session.milestones.append({
                "age": session.age, "event": event_desc[:20],
                "outcome": narrative_text[:20], "success": is_success
            })

        session.age_up()

        # 史诗结局
        epic_ending = None
        if session.is_dead:
            try:
                epic_prompt = PromptBuilder.build_epic_ending_prompt(session)
                epic_ending = session.llm.generate_text(
                    epic_prompt, "你是一位极具共情能力的史诗传记作家。"
                )
            except Exception as e:
                logger.error(f"史诗结局生成失败: {e}")
            if not epic_ending:
                epic_ending = "在这浩瀚的岁月长河中，你或许微小如尘埃，却依然努力绽放过独属于你的微光。"

        session.current_event_data = None

        return {
            "narrative_text": narrative_text,
            "stat_changes": applied_changes,
            "is_dead": session.is_dead,
            "cause_of_death": session.cause_of_death,
            "epic_ending": epic_ending,
        }

    # =============================================================
    # 【核心修复】属性变化钳位
    # =============================================================
    @staticmethod
    def _clamp_stat_changes(changes: Dict, reward_limits: Dict = None) -> Dict:
        """将属性变化值钳位到合理范围，防止 LLM 输出极端数值"""
        max_reward = 5
        max_penalty = -8
        hp_max_penalty = -15

        if reward_limits:
            max_reward = reward_limits.get("max_reward", 5)
            max_penalty = reward_limits.get("max_penalty", -8)
            hp_max_penalty = reward_limits.get("hp_max_penalty", -15)

        clamped = {}
        for k, v in changes.items():
            try:
                v = int(v)
            except (ValueError, TypeError):
                continue
            if k == "生命值" or k == "hp":
                v = max(hp_max_penalty, min(max_reward * 2, v))
            else:
                if v > 0:
                    v = min(max_reward, v)
                else:
                    v = max(max_penalty, v)
            if v != 0:
                clamped[k] = v
        return clamped

    @staticmethod
    def _parse_narrative(raw: str) -> Tuple[str, Dict, str]:
        """从 LLM 输出中提取叙事文本、属性变化、羁绊标签"""
        narrative = raw
        stat_changes = {}
        new_tag = ""

        # 提取【属性变化】JSON
        stat_match = re.search(r'【属性变化】\s*(\{[^}]+\})', raw)
        if stat_match:
            try:
                stat_changes = json.loads(stat_match.group(1))
            except:
                pass
            narrative = raw[:stat_match.start()].strip()

        # 提取【羁绊：xxx】
        tag_match = re.search(r'【羁绊[：:]([^】]+)】', narrative)
        if tag_match:
            new_tag = tag_match.group(1).strip()
            narrative = narrative[:tag_match.start()].strip()

        return narrative.strip(), stat_changes, new_tag

    # =============================================================
    # 节点事件（增加钳位）
    # =============================================================
    @staticmethod
    def resolve_node_event(session: Any, investments: Dict[str, int], llm_data: Dict[str, Any]) -> Dict[str, Any]:
        """
        Boss 战结算：LLM 评估投入适配度，给出大幅奖惩。
        """
        # LLM 推理失败时的兜底
        if not llm_data or "outcome" not in llm_data:
            for stat, val in investments.items():
                session.stats[stat] += val
            llm_data = {
                "result_level": "平局",
                "reasoning": "世界线波动，投入已返还",
                "outcome": "你的投入似乎没有引起太大波澜，日子照常过去。",
                "stat_changes": {},
                "is_dead": False,
                "item": None,
                "new_causal_tag": ""
            }

        result_level = llm_data.get("result_level", "平局")
        reasoning = llm_data.get("reasoning", "")
        outcome_text = llm_data.get("outcome", "事件结束了。")

        # 属性变化钳位（Boss 战允许更大幅度）
        node_limits = {
            "大成功": {"max_single": 8, "max_total": 15},
            "小成功": {"max_single": 5, "max_total": 8},
            "平局":   {"max_single": 3, "max_total": 4},
            "小失败": {"max_single": -10, "min_total": -10},
            "大失败": {"max_single": -15, "min_total": -20},
        }
        limits = node_limits.get(result_level, {"max_single": 5, "max_total": 8})

        raw_changes = llm_data.get("stat_changes", {})
        applied_changes = {}
        for k, v in raw_changes.items():
            try:
                v = int(v)
            except (ValueError, TypeError):
                continue
            sk = session.display_to_stat.get(k, k)
            if sk in STAT_KEYS or sk == "生命值":
                # 根据结果等级钳位
                if v > 0:
                    v = min(v, limits.get("max_single", 8))
                else:
                    v = max(v, limits.get("max_single", -10))
                session.stats[sk] = max(0, min(200 if sk == "生命值" else 100, session.stats[sk] + v))
                applied_changes[sk] = v

        # 道具处理
        item_data = llm_data.get("item")
        item_awarded = None
        if item_data and isinstance(item_data, dict) and "name" in item_data:
            try:
                InventorySystem.add_item(session, item_data)
                item_awarded = item_data
            except:
                pass

        # 羁绊
        new_tag = llm_data.get("new_causal_tag", "").strip()
        if new_tag and new_tag not in session.causal_tags:
            session.causal_tags.append(new_tag)
            if len(session.causal_tags) > 5:
                session.causal_tags.pop(0)

        # 死亡判定（仅大失败可能致死）
        if llm_data.get("is_dead") or session.stats.get("生命值", 0) <= 0:
            session.is_dead = True
            session.cause_of_death = "关键节点遭遇致命打击"

        # 记录
        event_desc = session.current_event_data.get("event_description", "")
        session.milestones.append({
            "age": session.age,
            "event": f"[节点]{event_desc[:15]}",
            "outcome": f"[{result_level}]{outcome_text[:15]}",
            "success": result_level in ["大成功", "小成功"]
        })
        session.history.append(f"{session.age}岁（关键节点·{result_level}）：{outcome_text[:20]}…")
        session.age_up()

        # 死亡时生成结局
        epic_ending = None
        if session.is_dead:
            from .prompt_builder import PromptBuilder
            epic_prompt = PromptBuilder.build_epic_ending_prompt(session)
            epic_ending = session.llm.generate_text(epic_prompt, "你是一位史诗传记作家。")
            if not epic_ending:
                epic_ending = "一生平凡。"

        session.current_event_data = None

        return {
            "result_level": result_level,
            "reasoning": reasoning,
            "outcome_text": outcome_text,
            "stat_changes": applied_changes,
            "item": item_awarded,
            "new_causal_tag": new_tag,
            "is_dead": session.is_dead,
            "cause_of_death": session.cause_of_death,
            "epic_ending": epic_ending,
        }