import json
import re
import logging
from typing import Dict, Any

logger = logging.getLogger("LifeSimulator.LLM.Base")

class LLMBackend:
    """
    大语言模型抽象基类。
    规范了所有模型客户端必须实现的方法。
    """
    def generate_json(self, prompt: str, system_prompt: str, retry: int = 1) -> Dict[str, Any]:
        """生成并返回严格格式化的 JSON 字典"""
        raise NotImplementedError

    def generate_text(self, prompt: str, system_prompt: str) -> str:
        """生成普通的纯文本内容"""
        raise NotImplementedError

    # _clean_and_parse_json函数
    @staticmethod
    def _clean_and_parse_json(raw_text: str, debug: bool = True) -> Dict[str, Any]:
        if not raw_text or raw_text.strip() == "":
            return {}
        
        # 保持和原代码一致
        # 预处理：移除 think 标签和 markdown 代码块
        text = re.sub(r'<think>.*?</think>', '', raw_text, flags=re.DOTALL)
        # 提取代码块
        code_block = re.search(r'```(?:json)?\s*(\{.*?\})\s*```', text, re.DOTALL)
        if code_block:
            text = code_block.group(1)
        else:
            brace_match = re.search(r'(\{.*\})', text, re.DOTALL)
            if brace_match:
                text = brace_match.group(1)
            try:
                return json.loads(text.strip())
            except json.JSONDecodeError as e:
                if debug:
                    print(f"[数据解码警告] JSON 结构破损，启动强力正则特征提取机制...")
                
                result = {}
                desc_match = re.search(r'"event_description"\s*:\s*"([^"]+)"', raw_text)
                if desc_match:
                    result["event_description"] = desc_match.group(1)
                else:
                    sentences = re.split(r'[。！？]', raw_text)
                    result["event_description"] = sentences[0] + "。" if sentences else "突发了一些未知的状况。"
                
                choices = []
                option_blocks = re.findall(r'\{[^{]*?"text"[^{]*?\}', raw_text, re.DOTALL)
                for opt_str in option_blocks:
                    try:
                        opt = json.loads(opt_str)
                        if "text" in opt:
                            choices.append(opt)
                    except:
                        opt_simple = {}
                        text_match = re.search(r'"text"\s*:\s*"([^"]+)"', opt_str)
                        opt_simple["text"] = text_match.group(1) if text_match else "做出一个神秘的决定"
                        
                        stat_match = re.search(r'"check_stat"\s*:\s*"([^"]+)"', opt_str)
                        opt_simple["check_stat"] = stat_match.group(1) if stat_match else "运气"
                        
                        diff_match = re.search(r'"difficulty"\s*:\s*(\d+)', opt_str)
                        opt_simple["difficulty"] = int(diff_match.group(1)) if diff_match else 30
                        
                        succ_match = re.search(r'"success_outcome"\s*:\s*"([^"]+)"', opt_str)
                        opt_simple["success_outcome"] = succ_match.group(1) if succ_match else "你成功了。"
                        
                        fail_match = re.search(r'"fail_outcome"\s*:\s*"([^"]+)"', opt_str)
                        opt_simple["fail_outcome"] = fail_match.group(1) if fail_match else "你失败了。"
                        
                        opt_simple["success_stat_changes"] = {}
                        opt_simple["fail_stat_changes"] = {}
                        opt_simple["is_dead"] = False
                        opt_simple["items"] = []
                        choices.append(opt_simple)
                
                if not choices:
                    choices = [
                        {"text": "静观其变", "check_stat": "运气", "difficulty": 10, "success_outcome": "你平安无事。", "fail_outcome": "你被卷入其中。", "success_stat_changes": {}, "fail_stat_changes": {}},
                        {"text": "冒险一搏", "check_stat": "体质", "difficulty": 60, "success_outcome": "你获得了极大的好处！", "fail_outcome": "你受了重伤。", "success_stat_changes": {"魅力": 5}, "fail_stat_changes": {"生命值": -10}}
                    ]
                
                result["choices"] = choices
                loc_match = re.search(r'"location"\s*:\s*"([^"]+)"', raw_text)
                result["location"] = loc_match.group(1) if loc_match else "未知之地"
                return result