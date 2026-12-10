//! 扁平子句表：`lits` 按 `starts` 分段，段内文字有序，段与段之间按切片字典序有序。
//!
//! **第 0 段永远是空段**，它是分支时插单位子句的位置：单位子句插进来不用挪动任何已有
//! 文字之外的东西（只多搬一次尾巴），同时保住「整表有序」这个不变量 —— `cache_key` 的
//! 规范形依赖它。子句数与遍历都从第 1 段开始算。
//!
//! 从 `dpll.rs` 拆出来只为守住模块预算（那边已顶到 652 行）：这里全是表自己的事，
//! 不碰搜索。

/// 扁平子句表，见模块文档。
#[derive(Clone, Debug)]
pub(super) struct Table {
    pub(super) lits: Vec<i32>,
    /// 长度 = 段数 + 1，末位是 `lits.len()`。
    pub(super) starts: Vec<u32>,
}

impl Table {
    /// 由嵌套子句表建表；第 0 段的占位由本方法补上。
    pub(super) fn from_nested(clauses: &[Vec<i32>]) -> Self {
        let literals: usize = clauses.iter().map(Vec::len).sum();
        let mut table = Self {
            lits: Vec::with_capacity(literals),
            starts: Vec::with_capacity(clauses.len() + 2),
        };
        table.starts.push(0);
        table.starts.push(0);
        for clause in clauses {
            table.lits.extend_from_slice(clause);
            let end = table.lits.len() as u32;
            table.starts.push(end);
        }
        table
    }

    /// 真实子句数（不含第 0 段的占位）。
    pub(super) fn len(&self) -> usize {
        self.starts.len() - 2
    }

    /// 全部文字数（占位段是空的，所以直接就是 `lits` 的长度）。
    pub(super) fn literals(&self) -> usize {
        self.lits.len()
    }

    /// 第 `segment` 段的文字切片。
    pub(super) fn clause(&self, segment: usize) -> &[i32] {
        let from = self.starts[segment] as usize;
        let to = self.starts[segment + 1] as usize;
        &self.lits[from..to]
    }

    /// 遍历真实子句（第 1 段起）。
    pub(super) fn iter(&self) -> impl Iterator<Item = &[i32]> {
        (1..self.starts.len() - 1).map(|segment| self.clause(segment))
    }

    /// 把单位子句插回有序位置，返回它所在的下标（调用方递归完要原位摘掉，表格才能复用）。
    pub(super) fn insert_unit(&mut self, lit: i32) -> usize {
        let unit = [lit];
        // 整表有序，所以「小于单位子句的真实段数」就是插入点；+1 跳过第 0 段的占位。
        let at = 1 + self
            .iter()
            .take_while(|clause| *clause < unit.as_slice())
            .count();
        let from = self.starts[at] as usize;
        self.lits.insert(from, lit);
        for start in &mut self.starts[at + 1..] {
            *start += 1;
        }
        self.starts.insert(at + 1, self.starts[at] + 1);
        at
    }

    /// 摘掉 `insert_unit` 插进去的那一段。
    pub(super) fn remove_unit(&mut self, at: usize) {
        let from = self.starts[at] as usize;
        let to = self.starts[at + 1] as usize;
        debug_assert_eq!(to - from, 1, "摘掉的必须是单位子句");
        self.lits.drain(from..to);
        self.starts.remove(at + 1);
        for start in &mut self.starts[at + 1..] {
            *start -= 1;
        }
    }

    /// 按切片字典序重排真实子句（第 0 段的占位不动）。
    pub(super) fn sort(&mut self) {
        let mut order: Vec<usize> = (1..=self.len()).collect();
        order.sort_by(|&left, &right| {
            let (a, b) = (self.starts[left] as usize, self.starts[left + 1] as usize);
            let (c, d) = (self.starts[right] as usize, self.starts[right + 1] as usize);
            self.lits[a..b].cmp(&self.lits[c..d])
        });
        let mut lits = Vec::with_capacity(self.lits.len());
        let mut starts = Vec::with_capacity(self.starts.len());
        // 重排会重建整张表，第 0 段的占位必须一起重建：少写一个 0 就等于把第一条
        // 真实子句当成占位丢掉（实测症状是计数偏大，被 cnf_fuzz 的穷举对拍当场抓住）。
        starts.push(0u32);
        starts.push(0u32);
        for &segment in &order {
            lits.extend_from_slice(self.clause(segment));
            let end = lits.len() as u32;
            starts.push(end);
        }
        self.lits = lits;
        self.starts = starts;
    }
}
