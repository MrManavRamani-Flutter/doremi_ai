"""
Doremi AI - Runtime Issue Tracker & Self-Healing Diagnostic Engine
Captures, catalogs, deduplicates, and stores any runtime errors, failed commands,
or system warnings into logs/runtime_issues.json for continuous self-healing and updates.
"""

import os
import json
import time
import traceback
from datetime import datetime
from pathlib import Path
from typing import Dict, Any, Optional

ISSUES_FILE = Path(__file__).resolve().parent.parent / "logs" / "runtime_issues.json"

class RuntimeIssueTracker:
    def __init__(self):
        ISSUES_FILE.parent.mkdir(parents=True, exist_ok=True)
        self.issues: Dict[str, Dict[str, Any]] = {}
        self._load_existing_issues()

    def _load_existing_issues(self):
        """Loads prior issues log to maintain persistent diagnostic memory."""
        if ISSUES_FILE.exists():
            try:
                with open(ISSUES_FILE, "r", encoding="utf-8") as f:
                    self.issues = json.load(f)
            except Exception:
                self.issues = {}

    def _save_issues(self):
        """Saves deduplicated issues to persistent storage."""
        try:
            with open(ISSUES_FILE, "w", encoding="utf-8") as f:
                json.dump(self.issues, f, ensure_ascii=False, indent=2)
        except Exception:
            pass

    def record_issue(
        self,
        error_type: str,
        message: str,
        context: str = "",
        exc: Optional[Exception] = None,
        suggested_fix: str = ""
    ) -> str:
        """
        Records a runtime error or failed command into the diagnostic store.
        Deduplicates identical errors and increments their occurrence counter.
        """
        # Create deterministic fingerprint signature
        sig = f"{error_type}:{message.split(':')[0]}:{context[:40]}"

        tb_str = ""
        if exc is not None:
            tb_str = "".join(traceback.format_exception(type(exc), exc, exc.__traceback__))

        now_str = datetime.now().isoformat()

        if sig in self.issues:
            self.issues[sig]["frequency"] += 1
            self.issues[sig]["last_occurred"] = now_str
            self.issues[sig]["latest_context"] = context
        else:
            self.issues[sig] = {
                "id": f"issue_{len(self.issues) + 1}",
                "signature": sig,
                "error_type": error_type,
                "message": message,
                "first_occurred": now_str,
                "last_occurred": now_str,
                "frequency": 1,
                "context": context,
                "suggested_fix": suggested_fix,
                "traceback": tb_str,
                "status": "logged"
            }

        self._save_issues()
        print(f"⚠️ [Issue Tracker] Recorded runtime issue ({error_type}): {message} | Occurrences: {self.issues[sig]['frequency']}")
        return self.issues[sig]["id"]

    def get_unresolved_issues(self) -> Dict[str, Dict[str, Any]]:
        """Returns all logged issues."""
        return self.issues

    def get_issues(self) -> Dict[str, Dict[str, Any]]:
        """Alias for get_unresolved_issues."""
        return self.get_unresolved_issues()

    def clear_issues(self):
        """Clears issue history."""
        self.issues.clear()
        self._save_issues()

# Global Singleton
issue_tracker = RuntimeIssueTracker()
