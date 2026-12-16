#!/usr/bin/env python3
"""CLI alias; evidence discovery, checks and exit status belong to tools/task_evidence.py."""
from pathlib import Path
import runpy

if __name__ == "__main__":
    runpy.run_path(str(Path(__file__).resolve().parents[1] / "tools" / "task_evidence.py"), run_name="__main__")
