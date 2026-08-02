"""Ollama REST streaming agent. Communicates with local ollama service."""

import json
from typing import Generator

import requests

from .base import BaseAgent


class OllamaAgent(BaseAgent):
    """Streams chat completions from a local Ollama instance."""

    def __init__(self, model: str, base_url: str = "http://localhost:11434"):
        super().__init__(model)
        self.base_url = base_url.rstrip("/")

    def chat_stream(self, messages: list[dict], system_prompt: str = "") -> Generator[str, None, None]:
        payload = {
            "model": self.model,
            "messages": messages,
            "stream": True,
        }
        if system_prompt:
            payload["messages"] = [{"role": "system", "content": system_prompt}] + payload["messages"]

        try:
            resp = requests.post(
                f"{self.base_url}/api/chat",
                json=payload,
                stream=True,
                timeout=120,
            )
            resp.raise_for_status()
        except requests.ConnectionError:
            yield "[ERROR] Ollama service unreachable at " + self.base_url
            return
        except requests.HTTPError as e:
            yield f"[ERROR] Ollama HTTP {e.response.status_code}: {e.response.text[:200]}"
            return

        for line in resp.iter_lines():
            if not line:
                continue
            try:
                chunk = json.loads(line)
                content = chunk.get("message", {}).get("content", "")
                if content:
                    yield content
                if chunk.get("done", False):
                    return
            except json.JSONDecodeError:
                continue

    def list_models(self) -> list[str]:
        """Return locally available model tags."""
        try:
            resp = requests.get(f"{self.base_url}/api/tags", timeout=5)
            resp.raise_for_status()
            return [m["name"] for m in resp.json().get("models", [])]
        except Exception:
            return []
