import json
import subprocess
import shutil
import os
import traceback
from typing import Generator
from .base import BaseAgent

class GeminiAgent(BaseAgent):
    def __init__(self, model: str = "auto-gemini-3", api_key: str = "", autonomous: bool = False):
        # Extract model ID from provider:model format
        self.cli_model = model.split(":", 1)[1] if ":" in model else model
        super().__init__(self.cli_model)
        self._cli_path = shutil.which("gemini")
        self.autonomous = autonomous

    def _build_prompt(self, messages: list[dict], system_prompt: str = "") -> str:
        parts = []
        if system_prompt:
            parts.append(f"[System]: {system_prompt}")
        for msg in messages:
            role = msg.get("role", "USER").upper()
            content = msg.get("content", "")
            parts.append(f"[{role}]: {content}")
        return "\n\n".join(parts)

    def chat_stream(self, messages: list[dict], system_prompt: str = "", attachments: list[str] = None) -> Generator[dict, None, None]:
        if not self._cli_path:
            yield {"type": "text", "content": "[ERROR] gemini CLI not found"}
            return

        prompt = self._build_prompt(messages, system_prompt)
        cmd = [self._cli_path, "-p", prompt, "-m", self.cli_model, "-o", "stream-json", "--skip-trust"]
        if attachments:
            for att in attachments:
                cmd.append(att)
        if self.autonomous:
            cmd.append("-y")

        env = os.environ.copy()
        env["TERM"] = "xterm-256color"
        env["COLORTERM"] = "truecolor"
        env["FORCE_COLOR"] = "0"

        cwd_path = "/home/sekkei/.gemini/workspaces/system"
        os.makedirs(cwd_path, exist_ok=True)

        try:
            proc = subprocess.Popen(
                cmd, 
                stdout=subprocess.PIPE, 
                stderr=subprocess.PIPE, 
                text=True, 
                bufsize=1, 
                env=env, 
                cwd=cwd_path
            )
        except Exception as e:
            yield {"type": "text", "content": f"[ERROR] Failed to spawn CLI: {e}"}
            return

        try:
            for line in proc.stdout:
                line = line.strip()
                if not line: continue
                try:
                    event = json.loads(line)
                    etype = event.get("type", "")
                    
                    # Log raw data for detail window
                    yield {"type": "raw_log", "data": event}

                    if etype == "message":
                        if event.get("role") == "assistant" and event.get("delta"):
                            content = event.get("content", "")
                            if content:
                                yield {"type": "text", "content": content}
                    elif etype == "tool_use":
                        yield {
                            "type": "tool_call", 
                            "name": event.get("tool_name"), 
                            "id": event.get("tool_id"), 
                            "params": event.get("parameters")
                        }
                    elif etype == "tool_result":
                        yield {
                            "type": "tool_result", 
                            "id": event.get("tool_id"), 
                            "status": event.get("status"), 
                            "output": event.get("output")
                        }
                    elif etype == "error":
                        yield {"type": "text", "content": f"[ERROR] {event.get('message')}"}
                except json.JSONDecodeError:
                    continue

            proc.wait(timeout=15)
            if proc.returncode != 0:
                err = proc.stderr.read()
                if err: yield {"type": "text", "content": f"[ERROR] CLI exit {proc.returncode}: {err[:200]}"}
        except Exception as e:
            yield {"type": "text", "content": f"[ERROR] Stream error: {e}"}
        finally:
            if proc.poll() is None:
                proc.terminate()
