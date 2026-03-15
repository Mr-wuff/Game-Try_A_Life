import logging
import threading
from fastapi import APIRouter, HTTPException
from typing import Dict, Any

from .schemas import StartGameRequest, NormalChoiceRequest, NodeChoiceRequest
from core.game_session import GameSession
from core.event_resolver import EventResolver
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


# =========================================================
# 后台异步任务系统 v2（增加错误上报）
# =========================================================
class BackgroundTaskSystem:
    def __init__(self):
        self._lock = threading.Lock()
        self._narrative_result: Dict = {}
        self._narrative_ready: bool = False
        self._narrative_error: str = ""  # 【修复】错误上报字段
        self._next_state: Dict = {}
        self._next_event: Dict = {}
        self._next_ready: bool = False
        self._narrative_running: bool = False
        self._next_running: bool = False

    def start_resolve_and_prefetch(self, roll_result: Dict):
        with self._lock:
            self._narrative_ready = False
            self._narrative_error = ""
            self._next_ready = False
            self._narrative_running = True
            self._next_running = False

        thread = threading.Thread(
            target=self._do_resolve_then_prefetch,
            args=(roll_result,), daemon=True
        )
        thread.start()

    def _do_resolve_then_prefetch(self, roll_result: Dict):
        try:
            session = manager.session
            if not session: return

            # Task 1: 叙事推理
            narrative = EventResolver.resolve_narrative(session, roll_result)

            with self._lock:
                self._narrative_result = narrative
                self._narrative_ready = True
                self._narrative_running = False

            logger.info("✅ 叙事推理完成")

            # Task 2: 生成下一事件
            if not session.is_dead:
                with self._lock:
                    self._next_running = True

                state = {
                    "character_name": session.character_name,
                    "world_name": session.world_name,
                    "age": session.age,
                    "stats": dict(session.stats),
                    "is_dead": session.is_dead,
                    "cause_of_death": session.cause_of_death,
                    "inventory": InventorySystem.get_inventory_list(session),
                    "causal_tags": list(session.causal_tags),
                }
                event_data = session.generate_next_event()

                with self._lock:
                    self._next_state = state
                    self._next_event = event_data
                    self._next_ready = True
                    self._next_running = False

                logger.info("✅ 下一事件预取完成")
            else:
                _finalize_game()

        except Exception as e:
            logger.error(f"❌ 后台任务异常: {e}", exc_info=True)
            with self._lock:
                # 【修复】写入错误信息，让 poll 立即感知
                if self._narrative_running:
                    self._narrative_error = str(e)
                self._narrative_running = False
                self._next_running = False

    def poll_narrative(self) -> Dict:
        with self._lock:
            if self._narrative_ready:
                result = {"ready": True, "data": self._narrative_result}
                self._narrative_ready = False
                self._narrative_result = {}
                return result
            # 【修复】有错误时立即返回，前端不必继续轮询
            if self._narrative_error:
                err = self._narrative_error
                self._narrative_error = ""
                return {"ready": False, "error": err}
            return {"ready": False}

    def poll_next_event(self) -> Dict:
        with self._lock:
            if self._next_ready:
                result = {"ready": True, "state": self._next_state, "event_data": self._next_event}
                self._next_ready = False
                self._next_state = {}
                self._next_event = {}
                return result
            return {"ready": False}

    def reset(self):
        with self._lock:
            self._narrative_ready = False
            self._narrative_error = ""
            self._next_ready = False
            self._narrative_running = False
            self._next_running = False


bg_tasks = BackgroundTaskSystem()


# =========================================================
# API 路由
# =========================================================

@router.post("/start_game", summary="初始化全新人生")
async def start_game(req: StartGameRequest):
    logger.info(f"收到创世请求: [{req.character_name}] 降生于 [{req.world_key}]")
    try:
        bg_tasks.reset()
        world_config = load_world_config(req.world_key)
        manager.session = GameSession(
            llm=manager.llm_backend, world_config=world_config,
            char_name=req.character_name, gender=req.gender,
            difficulty=req.difficulty, stats=req.stats
        )
        return {
            "status": "success",
            "age": manager.session.age,
            "world_name": manager.session.world_name
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/get_state", summary="获取当前角色状态")
async def get_state():
    if not manager.session: raise HTTPException(400, "游戏未初始化")
    s = manager.session
    return {
        "character_name": s.character_name,
        "world_name": s.world_name,
        "age": s.age,
        "stats": s.stats,
        "is_dead": s.is_dead,
        "cause_of_death": s.cause_of_death,
        "inventory": InventorySystem.get_inventory_list(s),
        "causal_tags": s.causal_tags,
        # 【解耦】下发世界观配置给前端
        "loading_texts": s.loading_texts,
        "age_headers": s.age_headers,
        "stat_descriptions": s.attr_cfg.get("descriptions", {}),
    }


@router.get("/generate_event", summary="生成事件（首次/兜底）")
async def generate_event():
    if not manager.session: raise HTTPException(400, "游戏未初始化")
    if manager.session.is_dead: raise HTTPException(400, "角色已死亡")
    return manager.session.generate_next_event()


@router.post("/roll_dice", summary="Phase 1: 掷骰子 + 启动后台推理")
async def roll_dice(req: NormalChoiceRequest):
    if not manager.session: raise HTTPException(400, "游戏未初始化")
    event = manager.session.current_event_data
    if not event or event.get("type") != "normal":
        raise HTTPException(400, "当前没有普通事件")

    roll_result = EventResolver.roll_dice(manager.session, req.choice_index)
    bg_tasks.start_resolve_and_prefetch(roll_result)
    return roll_result


@router.get("/poll_narrative", summary="Phase 2: 轮询叙事推理结果")
async def poll_narrative():
    return bg_tasks.poll_narrative()


@router.get("/poll_next_event", summary="Phase 3: 轮询下一事件")
async def poll_next_event():
    return bg_tasks.poll_next_event()


# 旧版兼容
@router.post("/submit_normal_choice", summary="旧版提交（兼容）")
async def submit_normal_choice(req: NormalChoiceRequest):
    if not manager.session: raise HTTPException(400, "游戏未初始化")
    event = manager.session.current_event_data
    if not event or event.get("type") != "normal":
        raise HTTPException(400, "当前没有普通事件")
    result = manager.session.resolve_normal_choice(req.choice_index)
    manager.session.current_event_data = None
    if result.get("is_dead"): _finalize_game()
    return result


@router.post("/submit_node_choice", summary="提交节点事件")
async def submit_node_choice(req: NodeChoiceRequest):
    if not manager.session: raise HTTPException(400, "游戏未初始化")
    event = manager.session.current_event_data
    if not event or event.get("type") != "node":
        raise HTTPException(400, "当前没有节点事件")
    result = manager.session.resolve_node_event(req.investments)
    manager.session.current_event_data = None
    if result.get("is_dead"): _finalize_game()
    return result


@router.get("/get_leaderboard", summary="获取排行榜")
async def get_leaderboard():
    return {"status": "success", "data": AchievementSystem.get_leaderboard()}


def _finalize_game():
    score = AchievementSystem.calculate_score(manager.session)
    ach_name, ach_desc = AchievementSystem.generate_achievement(manager.session)
    AchievementSystem.save_to_leaderboard(
        name=manager.session.character_name, score=score,
        achievement=f"{ach_name}：{ach_desc}",
        age=manager.session.age, world_name=manager.session.world_name
    )