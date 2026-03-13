import json
import os
import time
import logging
from typing import Any, Tuple, List, Dict

logger = logging.getLogger("LifeSimulator.Systems.Achievement")

# STAT_KEYS 需要和核心保持一致
STAT_KEYS = ["体质", "智力", "魅力", "财富", "运气", "社交", "意志"]

class AchievementSystem:
    """处理寿命终结时的算分、成就生成与排行榜落地"""

    @staticmethod
    def calculate_score(session: Any) -> int:
        """计算人生最终得分"""
        base = sum(session.stats.get(k, 0) for k in STAT_KEYS) * 2
        age_bonus = session.age * 5
        # 活过 50 岁有额外生存分
        survival_bonus = max(0, (session.age - 50) * 5)
        # 非自然死亡惩罚
        death_penalty = -50 if session.cause_of_death != "寿终正寝" and session.cause_of_death != "百年大限，含笑而终" else 0
        
        total = base + age_bonus + survival_bonus + death_penalty
        return max(0, total)

    @staticmethod
    def generate_achievement(session: Any) -> Tuple[str, str]:
        """呼叫大模型，根据人生的最后 5 件大事，提炼专属成就"""
        if not session.history:
            return "白纸一张", "这一生，未曾留下任何痕迹。"

        recent_history = "\n".join(session.history[-5:])
        prompt = (
            f"根据以下角色的人生轨迹，为其生成一个极具概括性的【专属成就】。\n"
            f"格式要求必须是：成就名：成就描述（描述控制在20字以内）。\n\n"
            f"【人生轨迹】\n{recent_history}"
        )
        sys_prompt = "你是一个成就设计师。直接输出一行，包含成就名和描述，用冒号分隔，禁止输出其他废话。"
        
        text = session.llm.generate_text(prompt, sys_prompt)
        
        if text and ":" in text:
            parts = text.split(":", 1)
            name = parts[0].strip()
            desc = parts[1].strip()
            if name and desc: 
                return name, desc
                
        return "凡尘客", "平凡度过了一生。"

    @staticmethod
    def save_to_leaderboard(name: str, score: int, achievement: str, age: int, world_name: str) -> None:
        """将成绩安全地写入本地 leaderboard.json，并保持前十名"""
        filepath = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "leaderboard.json")
        
        # 确保 data 目录存在
        os.makedirs(os.path.dirname(filepath), exist_ok=True)

        leaderboard = []
        if os.path.exists(filepath):
            try:
                with open(filepath, "r", encoding="utf-8") as f:
                    leaderboard = json.load(f)
            except Exception as e:
                logger.warning(f"读取排行榜失败，将创建新榜单: {e}")
                leaderboard = []

        new_entry = {
            "name": name,
            "world": world_name,
            "score": score,
            "achievement": achievement,
            "age": age,
            "date": time.strftime("%Y-%m-%d %H:%M")
        }
        leaderboard.append(new_entry)
        
        # 按分数从高到低排序，只保留前 10 名
        leaderboard.sort(key=lambda x: x.get("score", 0), reverse=True)
        leaderboard = leaderboard[:10]

        try:
            with open(filepath, "w", encoding="utf-8") as f:
                json.dump(leaderboard, f, indent=2, ensure_ascii=False)
            logger.info(f"成绩已计入排行榜: {name} - {score}分")
        except Exception as e:
            logger.error(f"写入排行榜失败: {e}")

    @staticmethod
    def get_leaderboard() -> List[Dict[str, Any]]:
        """供前端 API 查询排行榜"""
        filepath = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "leaderboard.json")
        if os.path.exists(filepath):
            try:
                with open(filepath, "r", encoding="utf-8") as f:
                    return json.load(f)
            except Exception:
                return []
        return []