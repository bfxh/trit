"""Shared receipt/session context for one agent_verify chain run."""

from agent_verify_receipt import compact_view, emit_delta, emit_receipt, write_view


class VerifyContext:
    """Mutable state owned by one chain invocation and shared across phase modules.

    The context keeps the receipt document, its ordered step log, and the callbacks
    that append a step or finish the chain, so phase modules can record evidence
    without reaching into each other's locals.
    """

    def __init__(self, a, root, lang, profile, task_id, store, agent_id,
                 spent_token, caps, delta_ctx, doc, effective, deadlines,
                 t_chain_start):
        self.a = a
        self.root = root
        self.lang = lang
        self.profile = profile
        self.task_id = task_id
        self.store = store
        self.agent_id = agent_id
        self.spent_token = spent_token
        self.caps = caps
        self.delta_ctx = delta_ctx
        self.doc = doc
        self.effective = effective
        self.deadlines = deadlines
        self.t_chain_start = t_chain_start
        self.steps = []
        self.commands = []
        self.proven = False
        self.mem_init = False
        self.tl_init = False
        self.alignment_manifest = ""
        self.align_cfg = {}

    def add(self, name, r, verdict):
        self.steps.append({"step": name, "verdict": verdict, "exit": r["code"],
                           "seconds": r["seconds"], "output": r["out"][-6:]})

    def finish(self, verdict, code):
        # steps assigned LAST on purpose: assigning before the remaining steps run leaves an
        # empty step list in the receipt, which is exactly the audit trail we wanted.
        self.doc["steps"] = self.steps
        self.doc["verdict"] = verdict
        self.doc["exit"] = code
        if self.delta_ctx is not None:
            emit_delta(self.a["receipt"], self.doc, self.steps, self.delta_ctx)
        else:
            emit_receipt(self.a["receipt"], self.doc, self.steps, self.a.get("compact"))
        if self.a.get("model_receipt"):
            # Separate surfaces: the caller keeps the full (or delta) audit receipt
            # and gives the model only the compact routing view.  No field used by a
            # gate is removed from the audit artifact.
            write_view(self.a["model_receipt"],
                       compact_view(self.doc, self.steps), True)
        return code
