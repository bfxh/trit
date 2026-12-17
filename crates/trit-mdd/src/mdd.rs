//! 多值决策图（MDD）：分层打包 + 哈希 cons + 逐层 `apply`。
//!
//! 与双导轨 BDD 的区别在**变量粒度**：这里一个节点对应[一层](crate::domain::Packing)
//! （一组变量），小孩数 = 层基数。约简规则只有一条——小孩全同则抹掉该层——
//! 加上哈希 cons 与固定层序，得到的图就是该层序下的 canonical 形式：
//!
//! - **等价 = 节点编号相等**，不需要 `¬(t ∧ x)` 这类全局约束；
//! - 差集用 `Diff`（值不等给 `True`，相等给 `False`，**全函数**），
//!   所以 `Diff(a, b) == False` 精确等价于两个函数逐点相同，`Unknown` 不会
//!   混进判定结果；
//! - 反例从 `Diff` 的一条根到叶路径取，逐层展开回全局赋值。

use std::collections::HashMap;

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;

use crate::domain::{DomainError, Packing};

/// 节点编号。
pub type NodeId = u32;

/// `False` 终端。
pub const TERM_FALSE: NodeId = 0;
/// `Unknown` 终端。
pub const TERM_UNKNOWN: NodeId = 1;
/// `True` 终端。
pub const TERM_TRUE: NodeId = 2;

const TERMINALS: usize = 3;

/// 二元运算。
///
/// 前五个与 [`Algebra`] 的语义一一对应（和 [`trit_eval::eval()`] 同源），
/// 后两个是验证专用：`Same` 值相等给 `True`，`Diff` 值不等给 `True`。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum BinOp {
    /// 合取。
    And,
    /// 析取。
    Or,
    /// 强加法。
    Xor,
    /// 蕴含。
    Implies,
    /// 等价（代数语义，可能给 `Unknown`）。
    Equiv,
    /// 逐点相等（全函数）。
    Same,
    /// 逐点不等（全函数）。
    Diff,
}

impl BinOp {
    const fn code(self) -> u8 {
        match self {
            Self::And => 0,
            Self::Or => 1,
            Self::Xor => 2,
            Self::Implies => 3,
            Self::Equiv => 4,
            Self::Same => 5,
            Self::Diff => 6,
        }
    }
}

/// MDD 运算错误。
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum MddError {
    /// 节点数超过预算。
    #[error("MDD 节点数超过上限 {limit}")]
    Budget {
        /// 上限。
        limit: usize,
    },
    /// 变量不在打包方案里。
    #[error("表达式里的变量 {0:?} 不在打包方案里")]
    UnknownVariable(String),
    /// 变量数超出调用方预算。
    #[error("变量数 {vars} 超过上限 {limit}")]
    TooManyVariables {
        /// 实际变量数。
        vars: usize,
        /// 上限。
        limit: usize,
    },
    /// 打包方案错误。
    #[error(transparent)]
    Domain(#[from] DomainError),
    /// 内部不变量被破坏。
    #[error("MDD 内部不变量被破坏：{0}")]
    Malformed(&'static str),
}

#[derive(Debug, Clone, PartialEq, Eq, Hash)]
struct Node {
    level: u32,
    children: Box<[NodeId]>,
}

/// 一个 MDD 管理器：持有打包方案、节点表与哈希 cons 表。
#[derive(Debug, Clone)]
pub struct Mdd {
    packing: Packing,
    nodes: Vec<Node>,
    unique: HashMap<Node, NodeId>,
    limit: usize,
}

impl Mdd {
    /// 用给定打包方案建一个空管理器；`limit` 是节点数上限（不含 3 个终端）。
    pub fn new(packing: Packing, limit: usize) -> Self {
        let terminal = Node {
            level: u32::MAX,
            children: Box::new([]),
        };
        Self {
            packing,
            nodes: vec![terminal; TERMINALS],
            unique: HashMap::new(),
            limit,
        }
    }

    /// 打包方案。
    pub fn packing(&self) -> &Packing {
        &self.packing
    }

    /// 真实节点数（不含终端）。
    pub fn size(&self) -> usize {
        self.nodes.len() - TERMINALS
    }

    /// 是否为终端编号。
    pub const fn is_terminal(id: NodeId) -> bool {
        id < TERMINALS as NodeId
    }

    /// 终端编号对应的取值；非终端返回 `None`。
    pub const fn constant_of(&self, id: NodeId) -> Option<Ternary> {
        match id {
            TERM_FALSE => Some(Ternary::False),
            TERM_UNKNOWN => Some(Ternary::Unknown),
            TERM_TRUE => Some(Ternary::True),
            _ => None,
        }
    }

    /// 节点所在层；终端返回 `None`。
    pub fn level_of(&self, id: NodeId) -> Option<usize> {
        if Self::is_terminal(id) {
            None
        } else {
            Some(self.nodes[id as usize].level as usize)
        }
    }

    fn level_or_max(&self, id: NodeId) -> usize {
        self.level_of(id).unwrap_or(usize::MAX)
    }

    /// 取某个小孩；层内序号越界或终端返回 `None`。
    pub fn child(&self, id: NodeId, digit: u32) -> Option<NodeId> {
        if Self::is_terminal(id) {
            return None;
        }
        self.nodes[id as usize]
            .children
            .get(digit as usize)
            .copied()
    }

    /// 小孩个数（终端为 0）。
    pub fn arity(&self, id: NodeId) -> usize {
        if Self::is_terminal(id) {
            0
        } else {
            self.nodes[id as usize].children.len()
        }
    }

    /// 哈希 cons + 约简（小孩全同则返回该小孩）。
    pub(crate) fn mk(&mut self, level: u32, children: Vec<NodeId>) -> Result<NodeId, MddError> {
        let expected = self.packing.radix(level as usize)? as usize;
        if children.len() != expected {
            return Err(MddError::Malformed("小孩数与层基数不一致"));
        }
        if let Some(&first) = children.first()
            && children.iter().all(|&c| c == first)
        {
            return Ok(first);
        }
        let node = Node {
            level,
            children: children.into_boxed_slice(),
        };
        if let Some(&id) = self.unique.get(&node) {
            return Ok(id);
        }
        if self.nodes.len() - TERMINALS >= self.limit {
            return Err(MddError::Budget { limit: self.limit });
        }
        let id = NodeId::try_from(self.nodes.len())
            .map_err(|_| MddError::Malformed("节点编号溢出 u32"))?;
        self.nodes.push(node.clone());
        self.unique.insert(node, id);
        Ok(id)
    }

    /// 单变量函数：层内每个序号取该变量对应的终端。
    pub fn variable(&mut self, var: usize) -> Result<NodeId, MddError> {
        let (level, slot) = self
            .packing
            .slot_of(var)
            .ok_or_else(|| MddError::UnknownVariable(var.to_string()))?;
        let radix = self.packing.radix(level)?;
        let layer = self.packing.level(level)?.clone();
        let mut children = Vec::with_capacity(radix as usize);
        for digit in 0..radix {
            let value = layer
                .value_of(digit, slot)
                .ok_or(MddError::Malformed("层内序号越界"))?;
            children.push(Self::terminal(value));
        }
        self.mk(level as u32, children)
    }

    /// 终端编号。
    pub const fn terminal(value: Ternary) -> NodeId {
        match value {
            Ternary::False => TERM_FALSE,
            Ternary::Unknown => TERM_UNKNOWN,
            Ternary::True => TERM_TRUE,
        }
    }

    /// 逐层 `apply`，按 `(op, a, b)` 记忆化。
    pub fn apply(
        &mut self,
        op: BinOp,
        alg: Algebra,
        a: NodeId,
        b: NodeId,
    ) -> Result<NodeId, MddError> {
        let mut memo = HashMap::new();
        self.apply_rec(op, alg, a, b, &mut memo)
    }

    fn apply_rec(
        &mut self,
        op: BinOp,
        alg: Algebra,
        a: NodeId,
        b: NodeId,
        memo: &mut HashMap<(u8, NodeId, NodeId), NodeId>,
    ) -> Result<NodeId, MddError> {
        let key = (op.code(), a, b);
        if let Some(&hit) = memo.get(&key) {
            return Ok(hit);
        }
        let result = match (self.constant_of(a), self.constant_of(b)) {
            (Some(x), Some(y)) => Self::terminal(apply_truth(op, alg, x, y)),
            _ => {
                let la = self.level_or_max(a);
                let lb = self.level_or_max(b);
                let level = la.min(lb);
                let radix = self.packing.radix(level)?;
                let mut children = Vec::with_capacity(radix as usize);
                for digit in 0..radix {
                    let ca = if la == level {
                        self.child(a, digit)
                            .ok_or(MddError::Malformed("小孩缺失"))?
                    } else {
                        a
                    };
                    let cb = if lb == level {
                        self.child(b, digit)
                            .ok_or(MddError::Malformed("小孩缺失"))?
                    } else {
                        b
                    };
                    children.push(self.apply_rec(op, alg, ca, cb, memo)?);
                }
                self.mk(level as u32, children)?
            }
        };
        memo.insert(key, result);
        Ok(result)
    }

    /// 逐点取反。
    pub fn negate(&mut self, a: NodeId, alg: Algebra) -> Result<NodeId, MddError> {
        let mut memo = HashMap::new();
        self.negate_rec(a, alg, &mut memo)
    }

    fn negate_rec(
        &mut self,
        a: NodeId,
        alg: Algebra,
        memo: &mut HashMap<NodeId, NodeId>,
    ) -> Result<NodeId, MddError> {
        if let Some(value) = self.constant_of(a) {
            return Ok(Self::terminal(alg.not(value)));
        }
        if let Some(&hit) = memo.get(&a) {
            return Ok(hit);
        }
        let level = self.nodes[a as usize].level;
        let radix = self.packing.radix(level as usize)?;
        let mut children = Vec::with_capacity(radix as usize);
        for digit in 0..radix {
            let child = self
                .child(a, digit)
                .ok_or(MddError::Malformed("小孩缺失"))?;
            children.push(self.negate_rec(child, alg, memo)?);
        }
        let id = self.mk(level, children)?;
        memo.insert(a, id);
        Ok(id)
    }

    /// 把表达式编译成 MDD；同一子树的指针在本次编译内只算一次。
    pub fn build_expr(&mut self, expr: &Expr, alg: Algebra) -> Result<NodeId, MddError> {
        let mut memo = HashMap::new();
        self.build_rec(expr, alg, &mut memo)
    }

    fn build_rec(
        &mut self,
        expr: &Expr,
        alg: Algebra,
        memo: &mut HashMap<usize, NodeId>,
    ) -> Result<NodeId, MddError> {
        let key = expr as *const Expr as usize;
        if let Some(&hit) = memo.get(&key) {
            return Ok(hit);
        }
        let id = match expr {
            Expr::Const(value) => Self::terminal(*value),
            Expr::Var(name) => {
                let var = self
                    .packing
                    .var_id(name)
                    .ok_or_else(|| MddError::UnknownVariable(name.clone()))?;
                self.variable(var)?
            }
            Expr::Not(inner) => {
                let x = self.build_rec(inner.as_ref(), alg, memo)?;
                self.negate(x, alg)?
            }
            Expr::And(lhs, rhs) => self.build_bin(BinOp::And, lhs, rhs, alg, memo)?,
            Expr::Or(lhs, rhs) => self.build_bin(BinOp::Or, lhs, rhs, alg, memo)?,
            Expr::Xor(lhs, rhs) => self.build_bin(BinOp::Xor, lhs, rhs, alg, memo)?,
            Expr::Implies(lhs, rhs) => self.build_bin(BinOp::Implies, lhs, rhs, alg, memo)?,
            Expr::Equiv(lhs, rhs) => self.build_bin(BinOp::Equiv, lhs, rhs, alg, memo)?,
        };
        memo.insert(key, id);
        Ok(id)
    }

    fn build_bin(
        &mut self,
        op: BinOp,
        lhs: &Expr,
        rhs: &Expr,
        alg: Algebra,
        memo: &mut HashMap<usize, NodeId>,
    ) -> Result<NodeId, MddError> {
        let a = self.build_rec(lhs, alg, memo)?;
        let b = self.build_rec(rhs, alg, memo)?;
        self.apply(op, alg, a, b)
    }

    /// 函数是否处处不取 `Unknown`。
    pub fn is_valid(&self, id: NodeId) -> bool {
        let mut seen = vec![false; self.nodes.len()];
        let mut stack = vec![id];
        while let Some(node) = stack.pop() {
            if node == TERM_UNKNOWN {
                return false;
            }
            if Self::is_terminal(node) {
                continue;
            }
            if std::mem::replace(&mut seen[node as usize], true) {
                continue;
            }
            stack.extend(self.nodes[node as usize].children.iter().copied());
        }
        true
    }

    /// 取一条根到**指定终端**的路径（各层层内序号）；缺失的层补 0。
    pub fn witness_to(&self, id: NodeId, target: Ternary) -> Option<Vec<u32>> {
        let mut digits = vec![0u32; self.packing.level_count()];
        let mut path = Vec::new();
        if self.walk(id, target, &mut digits, &mut path) {
            Some(digits)
        } else {
            None
        }
    }

    fn walk(
        &self,
        id: NodeId,
        target: Ternary,
        digits: &mut [u32],
        path: &mut Vec<NodeId>,
    ) -> bool {
        if let Some(value) = self.constant_of(id) {
            return value == target;
        }
        if path.contains(&id) {
            return false;
        }
        path.push(id);
        let level = self.nodes[id as usize].level as usize;
        for (digit, &child) in self.nodes[id as usize].children.iter().enumerate() {
            // 每个分支用独立副本：失败分支写过的深层序号不能留在结果里，
            // 否则会拼出一条与路径不一致的赋值。
            let mut trial = digits.to_vec();
            trial[level] = digit as u32;
            if self.walk(child, target, &mut trial, path) {
                digits.copy_from_slice(&trial);
                return true;
            }
        }
        path.pop();
        false
    }

    /// 按全局取值求值（用于自检，不是判定路径）。
    pub fn evaluate(&self, id: NodeId, values: &[Ternary]) -> Result<Ternary, MddError> {
        let mut cursor = id;
        while !Self::is_terminal(cursor) {
            let level = self.nodes[cursor as usize].level as usize;
            let digit = self.packing.digit_at(level, values)?;
            cursor = self.nodes[cursor as usize]
                .children
                .get(digit as usize)
                .copied()
                .ok_or(MddError::Malformed("小孩缺失"))?;
        }
        self.constant_of(cursor)
            .ok_or(MddError::Malformed("非法终端编号"))
    }
}

fn apply_truth(op: BinOp, alg: Algebra, a: Ternary, b: Ternary) -> Ternary {
    match op {
        BinOp::And => alg.and(a, b),
        BinOp::Or => alg.or(a, b),
        BinOp::Xor => alg.strong_add(a, b),
        BinOp::Implies => alg.implies(a, b),
        BinOp::Equiv => alg.equiv(a, b),
        BinOp::Same => Ternary::from_bool(a == b),
        BinOp::Diff => Ternary::from_bool(a != b),
    }
}
