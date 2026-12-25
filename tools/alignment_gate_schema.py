"""alignment_gate 的清单 schema 常量与校验失败异常（无 IO、无业务逻辑）。"""

from __future__ import annotations

import re


SCHEMA_V1 = "alignment/1"

SCHEMA_V2 = "alignment/2"

SCHEMA_V3 = "alignment/3"

SCHEMAS = (SCHEMA_V1, SCHEMA_V2, SCHEMA_V3)

SCHEMA = SCHEMA_V1  # 旧清单的默认形状（helpers 与旧测试沿用）

TOP_FIELDS = {"schema", "goal", "goals", "requirements", "artifacts", "evidence",
              "non_goals", "allow_unlinked", "notes"}

GOAL_V1_FIELDS = {"id", "text", "notes"}

GOAL_V2_FIELDS = {"id", "text", "parent", "notes"}

GOAL_FIELDS = GOAL_V1_FIELDS  # 兼容旧名字

REQ_FIELDS = {"id", "text", "priority", "parent", "artifacts", "evidence",
              "changes", "contradicts", "notes", "tags", "owner"}

ART_FIELDS = {"id", "path", "locator", "sha256", "kind", "notes", "tags"}

EV_FIELDS = {"id", "path", "locator", "sha256", "notes", "tags"}

EV_FIELDS_V3 = EV_FIELDS | {"kind", "command"}

NG_FIELDS = {"id", "text", "paths", "artifacts", "evidence", "notes"}

PRIORITIES = ("must", "should", "may")

EVIDENCE_KINDS = ("file", "run")

LOCATOR_RX = re.compile(r"^L(\d+)(?:-L?(\d+))?$")

SHA_RX = re.compile(r"^[0-9a-fA-F]{64}$")

CHANGE_BAD_RX = re.compile(r"^[A-Za-z]:[\\/]")

class AlignmentFailure(Exception):
    def __init__(self, code, message, node=None):
        super().__init__(message)
        self.code = code
        self.message = message
        self.node = node
