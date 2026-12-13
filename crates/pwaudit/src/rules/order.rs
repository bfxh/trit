/// 候选的枚举顺序。`Word` 按词逐个走完全部规则（旧口径）；`Class` 按规则类别铺开——
/// 先所有词的纯字典变体，再按数字从小到大、年份从新到旧，最后掩码。
/// `Rank` 在 `Class` 上再按「尾巴常见度」重排：短数字 → 年份 → 符号类 → 四位数字 → 补零四位。
///
/// 三种顺序都只重排、不生成新候选，候选多重集合与 `Word` 完全相同，
/// 所以 `estimate()` 不变，变的只是「命中前猜了几个」。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Order {
    Word,
    Class,
    Rank,
    /// 参数化排序：块的先后与词内顺序都由 `ScoreModel` 决定（`--score <权重文件>`）。
    Score,
}

impl Order {
    pub fn parse(s: &str) -> Option<Self> {
        match s.trim().to_ascii_lowercase().as_str() {
            "word" => Some(Order::Word),
            "class" => Some(Order::Class),
            "rank" => Some(Order::Rank),
            "score" => Some(Order::Score),
            _ => None,
        }
    }

    pub fn name(self) -> &'static str {
        match self {
            Order::Word => "word",
            Order::Class => "class",
            Order::Rank => "rank",
            Order::Score => "score",
        }
    }
}
