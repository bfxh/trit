#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) enum Verdict {
    Cracked,
    NotWithinBudget,
    Unknown,
}

impl Verdict {
    pub(crate) fn as_str(self) -> &'static str {
        match self {
            Verdict::Cracked => "cracked",
            Verdict::NotWithinBudget => "not_within_budget",
            Verdict::Unknown => "unknown",
        }
    }
}

pub(crate) struct Outcome {
    pub(crate) verdict: Verdict,
    pub(crate) found: Option<String>,
    pub(crate) via: Option<&'static str>,
    pub(crate) tries: u64,
    pub(crate) budget_hit: Option<&'static str>,
    pub(crate) reason: Option<&'static str>,
}
