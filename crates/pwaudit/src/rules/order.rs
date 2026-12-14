/// 候选的枚举顺序：`Word` 按词逐个走完全部规则（旧口径）；`Class` 按规则类别铺开；
/// `Rank` 在 `Class` 上按尾巴常见度重排。三者都只重排、不增删，候选多重集合与 `Word` 相同，
/// 所以 `estimate()` 不变，变的只是「命中前猜了几个」。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Order {
    Word,
    Class,
    Rank,
    /// 参数化排序：块的先后与词内顺序都由 `ScoreModel` 决定（`--score <权重文件>`）。
    Score,
    Feature, // 候选级特征打分（rules/feature.rs）
}

impl Order {
    pub fn parse(s: &str) -> Option<Self> {
        match s.trim().to_ascii_lowercase().as_str() {
            "word" => Some(Order::Word),
            "class" => Some(Order::Class),
            "rank" => Some(Order::Rank),
            "score" => Some(Order::Score),
            "feature" => Some(Order::Feature),
            _ => None,
        }
    }

    pub fn name(self) -> &'static str {
        match self {
            Order::Word => "word",
            Order::Class => "class",
            Order::Rank => "rank",
            Order::Score => "score",
            Order::Feature => "feature",
        }
    }
}
