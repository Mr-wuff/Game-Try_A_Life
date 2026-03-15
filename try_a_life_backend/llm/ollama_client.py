import json
import time
import logging
import urllib.request
from typing import Dict, Any

from .base import LLMBackend

logger = logging.getLogger("LifeSimulator.LLM.Ollama")

class OllamaBackend(LLMBackend):
    """
    Ollama 本地大模型客户端实现。
    使用 Python 内置的 urllib 保证零第三方依赖运行。
    """
    def __init__(self, model_name: str = "qwen2.5:3b", base_url: str = "http://localhost:11434"):
        self.model_name = model_name
        self.base_url = base_url.rstrip("/")
        logger.info(f"已连接本地 Ollama，驱动模型：[{model_name}]")

    def generate_json(self, prompt: str, system_prompt: str, retry: int = 1) -> Dict[str, Any]:
        payload = json.dumps({
            "model": self.model_name,
            "prompt": prompt,
            "system": system_prompt,
            "format": "json",
            "stream": False,
            "options": {
                "temperature": 0.6,
                "top_p": 0.9,
                "repeat_penalty": 1.05,
                "num_predict": 1200
            }
        }).encode("utf-8")

        for attempt in range(retry + 1):
            try:
                req = urllib.request.Request(
                    f"{self.base_url}/api/generate",
                    data=payload,
                    headers={"Content-Type": "application/json"},
                    method="POST"
                )
                # 【稳定性修复】JSON 生成超时从 300 改为 180，避免无限等待
                with urllib.request.urlopen(req, timeout=180) as resp:
                    result_text = json.loads(resp.read().decode("utf-8")).get("response", "")
                    return self._clean_and_parse_json(result_text)
                    
            except Exception as e:
                logger.warning(f"Ollama JSON 推演失败 (尝试 {attempt+1}/{retry+1}): {e}")
                if attempt == retry:
                    logger.error("已达到最大重试次数，推演流产。")
                    return {}
                time.sleep(1)

    def generate_text(self, prompt: str, system_prompt: str) -> str:
        payload = json.dumps({
            "model": self.model_name,
            "prompt": prompt,
            "system": system_prompt,
            "stream": False,
            "options": {
                "temperature": 0.7,
                "num_predict": 600
            }
        }).encode("utf-8")

        try:
            req = urllib.request.Request(
                f"{self.base_url}/api/generate",
                data=payload,
                headers={"Content-Type": "application/json"},
                method="POST"
            )
            # 【稳定性修复】文本生成超时从 60 改为 120，防止叙事推理因超时返回空
            with urllib.request.urlopen(req, timeout=120) as resp:
                return json.loads(resp.read().decode("utf-8")).get("response", "").strip()
        except Exception as e:
            logger.error(f"Ollama 文本推演失败: {e}")
            return ""