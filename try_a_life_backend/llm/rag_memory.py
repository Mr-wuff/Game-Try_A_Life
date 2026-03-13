import logging
from typing import List

logger = logging.getLogger("LifeSimulator.LLM.RAG")

class RAGMemorySystem:
    """
    长线记忆向量检索系统 (Retrieval-Augmented Generation)
    解决角色岁数过大时，LLM 出现的“失忆”与“伏笔断裂”问题。
    """
    def __init__(self):
        # 目前使用轻量级内存列表，未来可一键替换为 ChromaDB 或 FAISS 向量检索
        self.memory_store = []
        logger.info("RAG 记忆模块已装载 (当前为轻量级内存模式)")

    def add_memory(self, age: int, event_desc: str, outcome: str):
        """将重要的人生节点刻入灵魂记忆"""
        memory_snippet = f"在 {age} 岁时：遇到了 {event_desc[:30]}... 最终结果是：{outcome[:30]}..."
        self.memory_store.append(memory_snippet)

    def retrieve_relevant_memories(self, current_theme: str, top_k: int = 3) -> List[str]:
        """
        根据当前人生主题，检索过去最相关的回忆。
        （当前返回最近发生的重大事件，后续版本将加入 Sentence-Transformers 余弦相似度计算）
        """
        if not self.memory_store:
            return []
            
        # 基础实现：优先返回印象最深的近期大事件
        return self.memory_store[-top_k:]