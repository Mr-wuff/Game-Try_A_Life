import logging
from typing import Dict, Any, List

logger = logging.getLogger("LifeSimulator.Systems.Inventory")

class Item:
    """标准化的道具数据模型"""
    def __init__(self, name: str, description: str, item_type: str = "permanent", uses: int = 1, scope: str = "all"):
        self.name = name
        self.description = description
        self.type = item_type  # "permanent" (永久法宝/被动), "consumable" (消耗品)
        self.uses = uses if item_type == "consumable" else None
        self.scope = scope

    def to_dict(self) -> Dict[str, Any]:
        return {
            "name": self.name, 
            "description": self.description, 
            "type": self.type, 
            "uses": self.uses, 
            "scope": self.scope
        }

    @staticmethod
    def from_dict(d: Dict[str, Any]) -> 'Item':
        return Item(
            name=d.get("name", "神秘物品"), 
            description=d.get("description", "散发着微弱的光芒。"), 
            item_type=d.get("type", "permanent"), 
            uses=d.get("uses", 1), 
            scope=d.get("scope", "all")
        )

class InventorySystem:
    """管理玩家背包逻辑的系统类"""

    @staticmethod
    def add_item(session: Any, item_data: Dict[str, Any]) -> None:
        """安全地向玩家背包添加道具，处理堆叠逻辑"""
        try:
            new_item = Item.from_dict(item_data)
            
            # 查找是否已经拥有同名道具
            existing_item = next((it for it in session.inventory if it.name == new_item.name), None)
            
            if existing_item:
                # 如果是消耗品，则增加使用次数
                if new_item.type == "consumable" and existing_item.type == "consumable":
                    existing_item.uses = (existing_item.uses or 1) + (new_item.uses or 1)
                    logger.info(f"道具堆叠: [{new_item.name}] 次数增加至 {existing_item.uses}")
                else:
                    logger.info(f"重复获得永久道具: [{new_item.name}]，已忽略。")
            else:
                session.inventory.append(new_item)
                logger.info(f"获得新道具: [{new_item.name}] - {new_item.description}")
        except Exception as e:
            logger.error(f"解析和添加道具失败: {e} | 数据: {item_data}")

    @staticmethod
    def consume_item(session: Any, item_name: str) -> bool:
        """消耗一次道具，如果次数耗尽则移除。返回是否成功消耗。"""
        for it in session.inventory:
            if it.name == item_name:
                if it.type == "consumable":
                    it.uses = (it.uses or 1) - 1
                    if it.uses <= 0:
                        session.inventory.remove(it)
                        logger.info(f"道具 [{item_name}] 已耗尽，从背包中移除。")
                return True
        return False

    @staticmethod
    def get_inventory_list(session: Any) -> List[Dict[str, Any]]:
        """获取序列化后的背包列表，供前端 API 使用"""
        return [item.to_dict() for item in session.inventory]