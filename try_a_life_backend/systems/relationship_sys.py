import logging
from typing import Any

logger = logging.getLogger("LifeSimulator.Systems.Relationship")

class RelationshipSystem:
    """管理 NPC 好感度与全局命运羁绊的系统类"""

    @staticmethod
    def add_causal_tag(session: Any, new_tag: str) -> None:
        """添加命运羁绊，保持队列长度，防止喂给大模型的 Prompt 过长"""
        if not new_tag:
            return
            
        new_tag = new_tag.strip()
        if new_tag and new_tag not in session.causal_tags:
            session.causal_tags.append(new_tag)
            # 维持最多 5 个最深刻的近期羁绊
            if len(session.causal_tags) > 5: 
                dropped_tag = session.causal_tags.pop(0)
                logger.debug(f"遗忘了久远的羁绊: {dropped_tag}")
                
            logger.info(f"缔结新羁绊: 【{new_tag}】")

    @staticmethod
    def update_npc_affinity(session: Any, npc_name: str, affinity_change: int, description: str = "") -> None:
        """更新特定 NPC 的好感度字典 (为后续的图鉴或情缘系统打基础)"""
        if not hasattr(session, "npc_relations"):
            session.npc_relations = {} # 形如 { "王师兄": {"affinity": 20, "desc": "内门弟子"} }

        if npc_name not in session.npc_relations:
            session.npc_relations[npc_name] = {"affinity": 0, "desc": description}
            
        session.npc_relations[npc_name]["affinity"] += affinity_change
        
        # 可选更新描述
        if description:
            session.npc_relations[npc_name]["desc"] = description
            
        logger.info(f"NPC [{npc_name}] 好感度变化: {affinity_change:+d} -> 当前: {session.npc_relations[npc_name]['affinity']}")