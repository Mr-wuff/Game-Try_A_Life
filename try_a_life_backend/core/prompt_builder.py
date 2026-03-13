import json
from typing import Any

class PromptBuilder:
    """
    负责组装发给大语言模型 (LLM) 的 System Prompt 和 User Prompt。
    将 Prompt 逻辑从核心状态机中剥离，极其方便后续针对 Prompt 进行 A/B 测试和微调。
    """

    @staticmethod
    def build_system_prompt(session: Any, is_node: bool = False) -> str:
        history_hint = "；".join(session.history[-3:]) if session.history else "无"
        causal_hint = f"【羁绊】：{'、'.join(session.causal_tags)}" if session.causal_tags else "暂无羁绊"
        
        # 获取当前年龄对应的世界观限制
        age_constraint_text = next(
            (text for (amin, amax), text in session.age_constraints.items() if amin <= session.age <= amax), 
            "无特殊限制"
        )
        
        # 动态难度植入
        diff_hint = f"【当前游戏难度：{session.difficulty}】。"
        if session.difficulty == "简单":
            diff_hint += "请多生成充满机遇、好运的顺境事件，检定难度偏低（10-30）。"
        elif session.difficulty == "困难":
            diff_hint += "请多生成充满挑战、人际冲突的逆境事件，检定难度偏高（40-70）。"
        elif session.difficulty == "地狱":
            diff_hint += "请生成极度残酷、动辄危及生命、倾家荡产的绝境事件，检定难度极高（60-90）。"

        gender_hint = f"角色性别：【{session.gender}】。请在生成事件时，务必符合该性别的社会客观逻辑和生理特点。"

        return (
            f"你是一个脑洞极大的文字游戏引擎。当前世界：{session.world_name}。\n"
            f"【世界规则】\n{session.world_info.get('rules', '')}\n{session.world_specific_rules}\n"
            f"角色：{session.character_name}，年龄：{session.age}岁。\n"
            f"{gender_hint}\n"
            f"{diff_hint}\n"
            f"{age_constraint_text}\n{causal_hint}\n"
            f"【近期经历】{history_hint}\n"
            "严格输出合法的JSON，禁止Markdown符号或额外解释。"
        )

    @staticmethod
    def build_event_prompt(session: Any, theme: str) -> str:
        stats_display = {session.get_display_name(k): v for k, v in session.stats.items()}
        # 动态惩罚与难度区间
        diff_range = "10到30" if session.age <= 6 else ("20到50" if session.age <= 12 else "30到80")
        penalty_range = "-1到-3" if session.age <= 6 else ("-2到-5" if session.age <= 12 else "-5到-10")

        return (
            f"角色年龄：{session.age}岁。本年度命运主题是：【{theme}】。\n"
            f"当前属性：{json.dumps(stats_display, ensure_ascii=False)}。\n"
            f"请围绕【{theme}】生成一个突发事件。\n"
            "【要求】：\n"
            f"1. 提供 2-4 个选项。必须包含判定属性（check_stat）和难度（difficulty {diff_range}）。\n"
            "2. 必须分别写出成功和失败的结果描述。\n"
            f"3. 设定成功和失败时的属性变化，惩罚应在 {penalty_range} 之间。\n"
            "输出JSON模板：\n"
            '{"event_description": "描述", "choices": [{"text": "动作", "check_stat": "体质", "difficulty": 30, "success_outcome": "成功", "fail_outcome": "失败", "success_stat_changes": {"魅力": 2}, "fail_stat_changes": {"生命值": -5}, "new_causal_tag": "羁绊", "is_dead": false}]}'
        )

    @staticmethod
    def build_node_prompt(session: Any, investments: dict) -> str:
        stats_after_display = {session.get_display_name(k): v for k, v in session.stats.items()}
        inv_display = {session.get_display_name(k): v for k, v in investments.items()}
        return (
            f"角色年龄：{session.age}岁，节点事件：{session.current_event_data['event_description']}\n"
            f"投入后当前属性：{json.dumps(stats_after_display, ensure_ascii=False)}\n"
            f"玩家投入值：{json.dumps(inv_display, ensure_ascii=False)}\n"
            "请根据投入分析结果。要求属性变化小，不要轻易致死。\n"
            "输出JSON：{'outcome': '描述', 'stat_changes': {'属性名': 变化}, 'is_dead': false}\n"
        )

    @staticmethod
    def build_epic_ending_prompt(session: Any) -> str:
        milestones_str = "\n".join([f"转折：{m['event']} -> {m['outcome']}" for m in session.milestones]) if session.milestones else "一生宛如静水"
        tags_str = "、".join(session.causal_tags) if session.causal_tags else "无特别羁绊"
        stats_str = "、".join([f"{session.get_display_name(k)}:{v}" for k, v in session.stats.items()])

        return (
            f"在这个名为【{session.world_name}】的世界里，一个名为【{session.character_name}】的灵魂走过了 {session.age} 载春秋，最终因【{session.cause_of_death}】画上了句号。\n"
            f"【灵魂刻痕】：{stats_str}\n【岁月羁绊】：{tags_str}\n【生命浪花】：\n{milestones_str}\n\n"
            "请为这个灵魂撰写一段【史诗结局判词】（300字内）。\n"
            "要求：体现平淡中追求幸福的挣扎。第二人称叙述。严禁罗列年份数据，将其化为优美的散文意象。"
        )