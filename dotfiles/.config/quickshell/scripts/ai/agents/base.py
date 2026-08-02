"""Abstract base agent interface for the orchestrator."""

from abc import ABC, abstractmethod
from typing import Generator


class BaseAgent(ABC):
    """All agents must implement chat_stream for streaming responses."""

    def __init__(self, model: str):
        self.model = model

    @abstractmethod
    def chat_stream(self, messages: list[dict], system_prompt: str = "") -> Generator[str, None, None]:
        """Yield response chunks as strings.

        Args:
            messages: List of {"role": "user"|"assistant", "content": str}
            system_prompt: Optional system-level instruction.

        Yields:
            Partial text chunks.
        """
        ...

    def chat(self, messages: list[dict], system_prompt: str = "") -> str:
        """Non-streaming convenience wrapper."""
        return "".join(self.chat_stream(messages, system_prompt))
