import logging
from fastapi import APIRouter, HTTPException
from typing import Dict, Any

from .schemas import StartGameRequest, NormalChoiceRequest, NodeChoiceRequest

# 【修复】移除 try-except，现在如果导入失败会直接报错，方便排查
from core.game_session import GameSession
from world_data.config_loader import load_world_config
from llm.ollama_client import OllamaBackend
from systems.inventory_sys import InventorySystem
from systems.achievement_sys import AchievementSystem

logger = logging.getLogger("LifeSimulator.API")
router = APIRouter()

class SessionManager:
    def __init__(self):
        self.session = None
        self.llm_backend = OllamaBackend(model_name="qwen2.5:3b")

manager = SessionManager()

@router.post("/start_game", summary="初始化全新人生")
async def start_game(req: StartGameRequest):
    logger.info(f"收到创世请求: 角色 [{req.character_name}] 即将降生于 [{req.world_key}] 世界")
    try:
        world_config = load_world_config(req.world_key)
        manager.session = GameSession(
            llm=manager.llm_backend, 
            world_config=world_config, 
            char_name=req.character_name, 
            gender=req.gender,             
            difficulty=req.difficulty,     
            stats=req.stats
        )
        return {"status": "success", "message": "游戏已初始化", "age": manager.session.age, "world_name": manager.session.world_name}
    except Exception as e:
        logger.error(f"初始化世界失败: {e}")
        raise HTTPException(status_code=500, detail=f"创世引擎异常: {str(e)}")

@router.get("/get_state", summary="获取当前角色状态")
async def get_state():
    if not manager.session: 
        raise HTTPException(status_code=400, detail="游戏未初始化")
    
    return {
        "character_name": manager.session.character_name,
        "world_name": manager.session.world_name,
        "age": manager.session.age,
        "stats": manager.session.stats,
        "is_dead": manager.session.is_dead,
        "cause_of_death": manager.session.cause_of_death,
        "inventory": InventorySystem.get_inventory_list(manager.session),
        "causal_tags": manager.session.causal_tags
    }

@router.get("/generate_event", summary="推演下一年度事件")
async def generate_event():
    if not manager.session: 
        raise HTTPException(status_code=400, detail="游戏未初始化")
    if manager.session.is_dead: 
        raise HTTPException(status_code=400, detail="角色已死亡")
    return manager.session.generate_next_event()

@router.post("/submit_normal_choice", summary="提交普通事件选项")
async def submit_normal_choice(req: NormalChoiceRequest):
    if not manager.session: raise HTTPException(status_code=400, detail="游戏未初始化")
    current_event = manager.session.current_event_data
    if current_event is None or current_event.get("type") != "normal":
        raise HTTPException(status_code=400, detail="当前没有需要处理的普通事件")
    
    result = manager.session.resolve_normal_choice(req.choice_index)
    manager.session.current_event_data = None 
    
    # 【核心新增】如果角色死亡，自动结算分数并录入排行榜
    if result.get("is_dead"):
        _finalize_game()
        
    return result

@router.post("/submit_node_choice", summary="提交重大节点事件投入")
async def submit_node_choice(req: NodeChoiceRequest):
    if not manager.session: raise HTTPException(status_code=400, detail="游戏未初始化")
    current_event = manager.session.current_event_data
    if current_event is None or current_event.get("type") != "node":
        raise HTTPException(status_code=400, detail="当前没有需要处理的节点事件")
    
    result = manager.session.resolve_node_event(req.investments)
    manager.session.current_event_data = None
    
    if result.get("is_dead"):
        _finalize_game()
        
    return result

# 【新增】供前端查询轮回殿图鉴的接口
@router.get("/get_leaderboard", summary="获取历史排行榜")
async def get_leaderboard():
    return {"status": "success", "data": AchievementSystem.get_leaderboard()}

def _finalize_game():
    """处理死后结算逻辑"""
    score = AchievementSystem.calculate_score(manager.session)
    ach_name, ach_desc = AchievementSystem.generate_achievement(manager.session)
    full_achievement = f"{ach_name}：{ach_desc}"
    AchievementSystem.save_to_leaderboard(
        name=manager.session.character_name,
        score=score,
        achievement=full_achievement,
        age=manager.session.age,
        world_name=manager.session.world_name
    )