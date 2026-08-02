"""JSON-file backed session manager for chat contexts."""
import json
from pathlib import Path

SESSIONS_DIR = Path.home() / ".local" / "share" / "quickshell-ai" / "sessions"

def _ensure_dir() -> None:
    SESSIONS_DIR.mkdir(parents=True, exist_ok=True)

def _session_path(name: str) -> Path:
    safe = "".join(c for c in name if c.isalnum() or c in "-_").strip() or "default"
    return SESSIONS_DIR / f"{safe}.json"

def load_session(name: str) -> dict:
    path = _session_path(name)
    if path.exists():
        try:
            return json.loads(path.read_text())
        except Exception: pass
    return {"name": name, "messages": [], "model": "gemini:auto-gemini-3"}

def save_session(name: str, data: dict) -> None:
    _ensure_dir()
    path = _session_path(name)
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False))

def list_sessions() -> list[str]:
    _ensure_dir()
    return sorted(p.stem for p in SESSIONS_DIR.glob("*.json"))

def create_session(name: str, model: str = "gemini:auto-gemini-3") -> dict:
    data = {"name": name, "messages": [], "model": model}
    save_session(name, data)
    return data

def delete_session(name: str) -> bool:
    path = _session_path(name)
    if path.exists():
        path.unlink()
        return True
    return False
