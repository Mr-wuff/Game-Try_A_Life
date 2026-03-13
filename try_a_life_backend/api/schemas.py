from pydantic import BaseModel, Field
from typing import Dict

# =========================================================
# 接收：游戏初始化请求
# =========================================================
class StartGameRequest(BaseModel):
    world_key: str = Field(..., description="世界标识符，如 'modern', 'xianxia', 'ancient'")
    character_name: str = Field(..., description="玩家设定的角色姓名")
    gender: str = Field(..., description="角色性别：男/女/随机")
    difficulty: str = Field(..., description="游戏难度：普通/简单/困难/地狱")
    stats: Dict[str, int] = Field(..., description="初始分配的属性字典")

# =========================================================
# 接收：普通事件选项提交
# =========================================================
class NormalChoiceRequest(BaseModel):
    choice_index: int = Field(..., description="玩家点击的选项按钮索引 (0, 1, 2...)")

# =========================================================
# 接收：节点(岁数)事件投入提交
# =========================================================
class NodeChoiceRequest(BaseModel):
    investments: Dict[str, int] = Field(..., description="玩家在人生重要节点投入的属性值字典")