import json
import random
from typing import Any


class PromptBuilder:
    """
    v4.0 —— 世界观解耦 + 奖惩限制 + 叙事推理
    """

    # =============================================================
    # System Prompt
    # =============================================================
    @staticmethod
    def build_system_prompt(session: Any, is_node: bool = False) -> str:
        history_hint = "；".join(session.history[-5:]) if session.history else "无"
        causal_hint = f"【命运羁绊】：{'、'.join(session.causal_tags)}" if session.causal_tags else "暂无羁绊"

        age_constraint_text = next(
            (text for (amin, amax), text in session.age_constraints.items() if amin <= session.age <= amax),
            "无特殊限制"
        )

        diff_hint = f"【当前游戏难度：{session.difficulty}】。"
        if session.difficulty == "简单":
            diff_hint += "请多生成充满机遇、好运的顺境事件，检定难度偏低（10-30）。"
        elif session.difficulty == "困难":
            diff_hint += "请多生成充满挑战、人际冲突的逆境事件，检定难度偏高（40-70）。"
        elif session.difficulty == "地狱":
            diff_hint += "请生成极度残酷的绝境事件，检定难度极高（60-90）。"

        gender_hint = f"角色性别：【{session.gender}】。事件须符合该性别的社会逻辑和生理特点。"
        stat_personality = PromptBuilder._build_stat_personality(session)
        streak_hint = PromptBuilder._build_streak_hint(session)

        # 【解耦】从世界观配置读取NPC信息，注入提示词
        npc_hint = PromptBuilder._build_npc_hint(session)

        return (
            f"你是一个脑洞极大、文笔细腻的文字游戏引擎。当前世界：{session.world_name}。\n"
            f"【世界规则】\n{session.world_info.get('rules', '')}\n{session.world_specific_rules}\n"
            f"角色：{session.character_name}，年龄：{session.age}岁。\n"
            f"{gender_hint}\n{diff_hint}\n{age_constraint_text}\n{causal_hint}\n"
            f"{stat_personality}\n{streak_hint}\n{npc_hint}\n"
            f"【近期经历（重要！请让新事件与过去形成因果呼应）】{history_hint}\n"
            "【文风要求】事件描述须包含至少一句环境描写或心理描写。\n"
            "严格输出合法的JSON，禁止Markdown符号或额外解释。"
        )

    @staticmethod
    def _build_stat_personality(session: Any) -> str:
        hints = []
        stats = session.stats
        display = session.stat_to_display
        for key in ["魅力", "智力", "财富", "社交", "运气", "意志", "体质"]:
            val = stats.get(key, 0)
            name = display.get(key, key)
            if val >= 35:
                hints.append(f"{name}极高（{val}），请生成与此优势相关的机遇")
            elif val <= 8 and key != "生命值":
                hints.append(f"{name}极低（{val}），请生成与此短板相关的困境")
        if hints:
            return "【角色特质】" + "；".join(hints) + "。"
        return ""

    @staticmethod
    def _build_streak_hint(session: Any) -> str:
        streak = getattr(session, "streak", 0)
        if streak >= 3:
            return "【命运倾向】角色近期连续顺利，请适当制造意外挫折，让剧情跌宕起伏。"
        elif streak <= -3:
            return "【命运倾向】角色近期连续遭遇不幸，请安排一线转机给玩家希望。"
        return ""

    @staticmethod
    def _build_npc_hint(session: Any) -> str:
        """从世界观配置的NPC列表中，筛选当前年龄可出场的NPC，注入提示词"""
        npcs = getattr(session, 'npcs_config', [])
        if not npcs:
            return ""
        available = []
        for npc in npcs:
            condition = npc.get("appear_condition", "")
            if condition:
                try:
                    if eval(condition, {"age": session.age, "__builtins__": {}}):
                        available.append(npc)
                except:
                    available.append(npc)
            else:
                available.append(npc)
        if not available:
            return ""
        npc_descs = []
        for npc in available[:5]:
            name = npc.get("name", "")
            personality = npc.get("personality", "")
            role = npc.get("role", "")
            if name:
                npc_descs.append(f"  - {name}（{role}）：{personality[:60]}")
        if npc_descs:
            return "【世界中的重要人物（可在事件中出现）】\n" + "\n".join(npc_descs)
        return ""

    # =============================================================
    # Event Prompt
    # =============================================================
    @staticmethod
    def build_event_prompt(session: Any, theme: str) -> str:
        stats_display = {session.get_display_name(k): v for k, v in session.stats.items()}
        diff_range = "10到30" if session.age <= 6 else ("20到50" if session.age <= 12 else "30到80")
        penalty_range = "-1到-3" if session.age <= 6 else ("-2到-5" if session.age <= 12 else "-3到-8")

        # 羁绊回收
        causal_instruction = ""
        if session.causal_tags and random.random() < 0.35:
            tag = random.choice(session.causal_tags)
            causal_instruction = (
                f"\n【伏笔回收】本次事件必须与羁绊【{tag}】产生联系（重逢、报恩、反转、升华）。\n"
            )

        hidden_trigger = getattr(session, "_hidden_trigger_hint", "")

        return (
            f"角色年龄：{session.age}岁。本年度命运主题：【{theme}】。\n"
            f"当前属性：{json.dumps(stats_display, ensure_ascii=False)}。\n"
            f"{causal_instruction}{hidden_trigger}"
            f"请围绕【{theme}】生成一个突发事件。\n"
            "【要求】：\n"
            f"1. 提供 2-4 个选项，包含 check_stat 和 difficulty（{diff_range}）。\n"
            "2. 分别写出成功和失败的结果描述。\n"
            f"3. 属性变化须克制：奖励 1-5，惩罚 {penalty_range}。\n"
            "4. 如涉及重要人物，在 new_causal_tag 写入羁绊标签。\n"
            "5. event_description 须包含环境描写。\n"
            "输出JSON模板：\n"
            '{"event_description": "描述", "choices": [{"text": "动作", "check_stat": "属性", "difficulty": 30, '
            '"success_outcome": "成功", "fail_outcome": "失败", '
            '"success_stat_changes": {"属性": 2}, "fail_stat_changes": {"属性": -3}, '
            '"new_causal_tag": "", "is_dead": false}]}'
        )

    # =============================================================
    # Hidden Event Prompt
    # =============================================================
    @staticmethod
    def build_hidden_event_prompt(session: Any, trigger_desc: str) -> str:
        stats_display = {session.get_display_name(k): v for k, v in session.stats.items()}
        return (
            f"角色年龄：{session.age}岁。\n"
            f"当前属性：{json.dumps(stats_display, ensure_ascii=False)}。\n"
            f"【隐藏事件触发】{trigger_desc}\n"
            "这是属性极值触发的特殊事件，应比普通事件更戏剧性。\n"
            "选项属性变化可稍大（奖励1-8，惩罚-1到-10），但仍需合理。\n"
            "【要求】：\n"
            "1. 提供 2-3 个选项，包含 check_stat 和 difficulty（30-70）。\n"
            "2. 在至少一个选项写入 new_causal_tag。\n"
            "输出JSON模板：\n"
            '{"event_description": "描述", "is_hidden": true, "choices": [{"text": "动作", "check_stat": "属性", '
            '"difficulty": 50, "success_outcome": "成功", "fail_outcome": "失败", '
            '"success_stat_changes": {"属性": 5}, "fail_stat_changes": {"属性": -8}, '
            '"new_causal_tag": "羁绊", "is_dead": false}]}'
        )

    # =============================================================
    # Narrative Prompt（骰子后叙事推理）
    # =============================================================
    @staticmethod
    def build_narrative_prompt(session: Any, choice_text: str, check_stat: str,
                                is_success: bool, roll_total: int, difficulty: int) -> str:
        stats_display = {session.get_display_name(k): v for k, v in session.stats.items()}
        history_hint = "；".join(session.history[-3:]) if session.history else "无"
        causal_hint = "、".join(session.causal_tags) if session.causal_tags else "无"

        result_word = "成功" if is_success else "失败"
        margin = roll_total - difficulty
        if is_success:
            if margin >= 20: margin_desc = "大获全胜，远超预期"
            elif margin >= 10: margin_desc = "顺利通过，游刃有余"
            else: margin_desc = "险些失败，惊险过关"
        else:
            if margin <= -20: margin_desc = "惨败，局面完全失控"
            elif margin <= -10: margin_desc = "明显失败，后果严重"
            else: margin_desc = "差一点就成功了，功亏一篑"

        # 【解耦】从世界观配置读取奖惩限制
        limits = getattr(session, 'reward_limits', {})
        max_r = limits.get("max_reward", 5)
        max_p = limits.get("max_penalty", -8)

        return (
            f"当前世界：{session.world_name}。角色：{session.character_name}，{session.age}岁，性别：{session.gender}。\n"
            f"当前属性：{json.dumps(stats_display, ensure_ascii=False)}\n"
            f"近期经历：{history_hint}\n"
            f"命运羁绊：{causal_hint}\n\n"
            f"【事件】{session.current_event_data.get('event_description', '')}\n"
            f"【玩家选择】{choice_text}\n"
            f"【检定】{check_stat}，总分 {roll_total} vs 难度 {difficulty} → {result_word}（{margin_desc}）\n\n"
            "请推理并叙述事件的完整经过和结局。\n"
            "【要求】：\n"
            "1. 第三人称叙述，像小说片段，有场景、动作、心理描写。\n"
            "2. 长度 80-150 字。\n"
            "3. 结局必须与检定结果一致（成功/失败），程度匹配差值。\n"
            "4. 如涉及重要人物，末尾标注【羁绊：人物名】。\n"
            f"5. 属性变化必须合理克制：奖励 1-{max_r}，惩罚 1-{abs(max_p)}。\n"
            "   末尾标注格式：【属性变化】{\"属性名\": 变化值}\n"
            "6. 只输出叙述文本和末尾标注，不要其他格式。"
        )

    # =============================================================
    # Inner Monologue
    # =============================================================
    @staticmethod
    def build_inner_monologue_prompt(session: Any, event_desc: str, outcome: str, is_success: bool) -> str:
        return (
            f"你是{session.character_name}，{session.age}岁，生活在{session.world_name}。\n"
            f"刚才发生：{event_desc[:80]}\n"
            f"结果{'成功' if is_success else '失败'}：{outcome[:80]}\n"
            "请用第一人称写一句内心独白（不超过25字），只输出独白本身。"
        )

    # =============================================================
    # Node Prompt
    # =============================================================
    @staticmethod
    def build_node_prompt(session: Any, investments: dict) -> str:
        stats_after = {session.get_display_name(k): v for k, v in session.stats.items()}
        inv_display = {session.get_display_name(k): v for k, v in investments.items()}
        return (
            f"角色年龄：{session.age}岁，节点事件：{session.current_event_data['event_description']}\n"
            f"投入后属性：{json.dumps(stats_after, ensure_ascii=False)}\n"
            f"玩家投入：{json.dumps(inv_display, ensure_ascii=False)}\n"
            "请根据投入分析结果。属性变化小（1-5），不要轻易致死。\n"
            "输出JSON：{'outcome': '描述', 'stat_changes': {'属性名': 变化}, 'is_dead': false}\n"
        )

    # =============================================================
    # Epic Ending
    # =============================================================
    @staticmethod
    def build_epic_ending_prompt(session: Any) -> str:
        milestones_str = "\n".join(
            [f"转折：{m['event']} -> {m['outcome']}" for m in session.milestones]
        ) if session.milestones else "一生宛如静水"
        tags_str = "、".join(session.causal_tags) if session.causal_tags else "无特别羁绊"
        stats_str = "、".join([f"{session.get_display_name(k)}:{v}" for k, v in session.stats.items()])

        streak = getattr(session, "streak", 0)
        streak_desc = ""
        if streak >= 3: streak_desc = "这个人晚年一帆风顺。"
        elif streak <= -3: streak_desc = "这个人晚年坎坷不断，但始终没有放弃。"

        return (
            f"在【{session.world_name}】世界中，【{session.character_name}】"
            f"走过了 {session.age} 载春秋，因【{session.cause_of_death}】画上句号。\n"
            f"【灵魂刻痕】：{stats_str}\n【岁月羁绊】：{tags_str}\n"
            f"【生命浪花】：\n{milestones_str}\n{streak_desc}\n\n"
            "请撰写【史诗结局判词】（300字内）。\n"
            "要求：体现平淡中追求幸福的挣扎，第二人称叙述，禁止罗列年份数据。"
        )

    # =============================================================
    # 【新增】节点事件投入评估 Prompt（Boss 战核心）
    # =============================================================
    @staticmethod
    def build_node_resolve_prompt(session: Any, investments: dict) -> str:
        """
        让 LLM 分析玩家的属性投入是否"对路"，然后给出结果。
        这是整个 Boss 战系统的灵魂——LLM 充当裁判。
        """
        stats_display = {session.get_display_name(k): v for k, v in session.stats.items()}
        inv_display = {session.get_display_name(k): v for k, v in investments.items() if v > 0}
        total_invested = sum(investments.values())
        
        event_desc = session.current_event_data.get("event_description", "")
        history_hint = "；".join(session.history[-3:]) if session.history else "无"
        causal_hint = "、".join(session.causal_tags) if session.causal_tags else "无"

        return (
            f"当前世界：{session.world_name}。角色：{session.character_name}，{session.age}岁。\n"
            f"投入前属性：{json.dumps(stats_display, ensure_ascii=False)}\n"
            f"近期经历：{history_hint}\n"
            f"命运羁绊：{causal_hint}\n\n"
            f"【关键节点事件（Boss 战）】{event_desc}\n"
            f"【玩家投入的属性】{json.dumps(inv_display, ensure_ascii=False)}\n"
            f"【投入总量】{total_invested} 点\n\n"
            "你是公正的裁判。请按以下步骤分析：\n"
            "1. 判断哪些属性投入是'对路'的（逻辑上有助于解决此事件），哪些是'不对路'的。\n"
            "2. 计算有效投入 = 对路属性的投入总量。无效投入 = 不对路属性的投入总量。\n"
            "3. 根据有效投入量判定结果等级：\n"
            "   - 有效投入 >= 25 且无效投入 < 5：大成功\n"
            "   - 有效投入 >= 15：小成功\n"
            "   - 有效投入 >= 8：平局\n"
            "   - 有效投入 < 8 且投入总量 > 0：小失败\n"
            "   - 投入总量 = 0 或全部无效：大失败\n"
            "4. 根据结果等级，撰写 100-200 字的叙事（第三人称，有场景感）。\n"
            "5. 根据结果等级设定属性变化：\n"
            "   - 大成功：总奖励 +10 到 +15（分配到多个属性）\n"
            "   - 小成功：总奖励 +3 到 +8\n"
            "   - 平局：总变化 -2 到 +2\n"
            "   - 小失败：总惩罚 -5 到 -10\n"
            "   - 大失败：总惩罚 -10 到 -20（必须包含生命值扣除）\n"
            "6. 大成功和小成功时，可以奖励一件道具（name + description + type）。\n"
            "   大失败时，给予一件负面道具（描述其负面效果）。\n"
            "7. 如果涉及重要因果，标注羁绊。\n\n"
            "严格按以下 JSON 格式输出：\n"
            "{\n"
            '  "result_level": "大成功/小成功/平局/小失败/大失败",\n'
            '  "reasoning": "你的分析过程（50字以内）",\n'
            '  "outcome": "叙事文本（100-200字）",\n'
            '  "stat_changes": {"属性显示名": 变化值},\n'
            '  "item": {"name": "道具名", "description": "描述", "type": "permanent/consumable"} 或 null,\n'
            '  "new_causal_tag": "羁绊标签或空字符串",\n'
            '  "is_dead": false\n'
            "}"
        )