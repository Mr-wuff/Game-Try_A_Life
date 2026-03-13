import uvicorn
import logging
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

# =========================================================
# 1. 工业级日志配置
# =========================================================
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s"
)
logger = logging.getLogger("LifeSimulator")

# =========================================================
# 2. FastAPI 应用工厂函数
# =========================================================
def create_app() -> FastAPI:
    """工厂模式创建应用，方便后续编写单元测试和拓展"""
    app = FastAPI(
        title="无限人生模拟器 (Infinite Life Simulator)",
        description="基于大语言模型驱动的工业级模块化 API 引擎",
        version="2.0.0"
    )

    # --- 配置 CORS (跨域资源共享) ---
    # 确保 Godot 客户端可以无缝调用 API
    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    # --- 全局异常拦截器 (兜底保护) ---
    # 防止因为某个未知 Bug 导致服务器直接崩溃，而是返回优雅的 JSON 报错
    @app.exception_handler(Exception)
    async def global_exception_handler(request: Request, exc: Exception):
        logger.error(f"❌ 未捕获的全局异常: {exc}", exc_info=True)
        return JSONResponse(
            status_code=500,
            content={
                "error": "internal_server_error", 
                "detail": "服务器内部发生了未预期的错误，请查看控制台日志。"
            }
        )

    # --- 动态挂载路由 ---
    # 使用 try-except 机制，这样即使我们还没创建好 api 文件夹，服务器也能跑起来
    try:
        from api.routers import router as game_router
        app.include_router(game_router, prefix="/api", tags=["GameFlow"])
        logger.info("✅ 游戏路由模块 (api/routers.py) 加载成功！")
    except ImportError as e:
        logger.warning(f"⚠️ 暂未检测到路由模块 ({e})。没关系，这是正常现象，等待下一步创建。")

    # --- 健康检查探针 ---
    @app.get("/", tags=["System"])
    async def health_check():
        return {
            "status": "online",
            "message": "世界之轴已启动，随时准备重塑命运。",
            "version": "2.0.0"
        }

    return app

# 初始化实例
app = create_app()

# =========================================================
# 3. 启动入口
# =========================================================
if __name__ == "__main__":
    logger.info("🚀 正在点火启动无限人生模拟器服务器...")
    # 使用 reload=True，代码只要一保存，服务器就会自动热重启，极大提升开发效率
    uvicorn.run("main:app", host="127.0.0.1", port=8000, reload=True)