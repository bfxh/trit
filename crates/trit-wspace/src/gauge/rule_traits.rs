//! `GaugeRule` 的深树安全 trait 实现：Display / Debug / Clone / PartialEq / Drop
//! 全部迭代化，避免手工构造的极深 `Seq` 在格式化、比较、克隆或析构时吃栈。

use std::fmt;

use super::GaugeRule;

impl fmt::Display for GaugeRule {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        enum Item<'a> {
            Rule(&'a GaugeRule),
            Text(&'static str),
        }
        let mut stack = vec![Item::Rule(self)];
        while let Some(item) = stack.pop() {
            match item {
                Item::Text(text) => f.write_str(text)?,
                Item::Rule(rule) => match rule {
                    GaugeRule::Nop => f.write_str("nop")?,
                    GaugeRule::SwapAdjacent { layer } => write!(f, "swap-adjacent {layer}")?,
                    GaugeRule::SwapAdjacentRow { layer, row } => {
                        write!(f, "swap-adjacent-row {layer} {row}")?
                    }
                    GaugeRule::NegateRow { layer, row } => write!(f, "negate-row {layer} {row}")?,
                    GaugeRule::SetScale { layer, row, value } => {
                        write!(f, "set-scale {layer} {row} {value}")?
                    }
                    GaugeRule::Seq { first, second } => {
                        stack.push(Item::Text(")"));
                        stack.push(Item::Rule(second));
                        stack.push(Item::Text(") ("));
                        stack.push(Item::Rule(first));
                        stack.push(Item::Text("seq ("));
                    }
                },
            }
        }
        Ok(())
    }
}

impl fmt::Debug for GaugeRule {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        enum Item<'a> {
            Rule(&'a GaugeRule),
            Text(&'static str),
        }
        let mut stack = vec![Item::Rule(self)];
        while let Some(item) = stack.pop() {
            match item {
                Item::Text(text) => f.write_str(text)?,
                Item::Rule(rule) => match rule {
                    GaugeRule::Nop => f.write_str("Nop")?,
                    GaugeRule::SwapAdjacent { layer } => {
                        write!(f, "SwapAdjacent {{ layer: {layer} }}")?
                    }
                    GaugeRule::SwapAdjacentRow { layer, row } => {
                        write!(f, "SwapAdjacentRow {{ layer: {layer}, row: {row} }}")?
                    }
                    GaugeRule::NegateRow { layer, row } => {
                        write!(f, "NegateRow {{ layer: {layer}, row: {row} }}")?
                    }
                    GaugeRule::SetScale { layer, row, value } => write!(
                        f,
                        "SetScale {{ layer: {layer}, row: {row}, value: {value:?} }}"
                    )?,
                    GaugeRule::Seq { first, second } => {
                        stack.push(Item::Text(" }"));
                        stack.push(Item::Rule(second));
                        stack.push(Item::Text(", second: "));
                        stack.push(Item::Rule(first));
                        stack.push(Item::Text("Seq { first: "));
                    }
                },
            }
        }
        Ok(())
    }
}

impl Clone for GaugeRule {
    fn clone(&self) -> Self {
        enum Task<'a> {
            Visit(&'a GaugeRule),
            BuildSeq,
        }
        let mut tasks = vec![Task::Visit(self)];
        let mut built = Vec::new();
        while let Some(task) = tasks.pop() {
            match task {
                Task::Visit(rule) => match rule {
                    GaugeRule::Nop => built.push(GaugeRule::Nop),
                    GaugeRule::SwapAdjacent { layer } => {
                        built.push(GaugeRule::SwapAdjacent { layer: *layer });
                    }
                    GaugeRule::SwapAdjacentRow { layer, row } => {
                        built.push(GaugeRule::SwapAdjacentRow {
                            layer: *layer,
                            row: *row,
                        });
                    }
                    GaugeRule::NegateRow { layer, row } => {
                        built.push(GaugeRule::NegateRow {
                            layer: *layer,
                            row: *row,
                        });
                    }
                    GaugeRule::SetScale { layer, row, value } => {
                        built.push(GaugeRule::SetScale {
                            layer: *layer,
                            row: *row,
                            value: *value,
                        });
                    }
                    GaugeRule::Seq { first, second } => {
                        tasks.push(Task::BuildSeq);
                        tasks.push(Task::Visit(second));
                        tasks.push(Task::Visit(first));
                    }
                },
                Task::BuildSeq => {
                    let second = built.pop().expect("seq second");
                    let first = built.pop().expect("seq first");
                    built.push(GaugeRule::Seq {
                        first: Box::new(first),
                        second: Box::new(second),
                    });
                }
            }
        }
        built.pop().expect("rule clone")
    }
}

impl PartialEq for GaugeRule {
    fn eq(&self, other: &Self) -> bool {
        let mut stack = vec![(self, other)];
        while let Some((left, right)) = stack.pop() {
            match (left, right) {
                (GaugeRule::Nop, GaugeRule::Nop) => {}
                (GaugeRule::SwapAdjacent { layer: l1 }, GaugeRule::SwapAdjacent { layer: l2 })
                    if l1 == l2 => {}
                (
                    GaugeRule::SwapAdjacentRow { layer: l1, row: r1 },
                    GaugeRule::SwapAdjacentRow { layer: l2, row: r2 },
                ) if l1 == l2 && r1 == r2 => {}
                (
                    GaugeRule::NegateRow { layer: l1, row: r1 },
                    GaugeRule::NegateRow { layer: l2, row: r2 },
                ) if l1 == l2 && r1 == r2 => {}
                (
                    GaugeRule::SetScale {
                        layer: l1,
                        row: r1,
                        value: v1,
                    },
                    GaugeRule::SetScale {
                        layer: l2,
                        row: r2,
                        value: v2,
                    },
                ) if l1 == l2 && r1 == r2 && v1 == v2 => {}
                (
                    GaugeRule::Seq {
                        first: a,
                        second: b,
                    },
                    GaugeRule::Seq {
                        first: c,
                        second: d,
                    },
                ) => {
                    stack.push((b.as_ref(), d.as_ref()));
                    stack.push((a.as_ref(), c.as_ref()));
                }
                _ => return false,
            }
        }
        true
    }
}

impl Drop for GaugeRule {
    fn drop(&mut self) {
        let mut stack = Vec::new();
        detach_children(self, &mut stack);
        while let Some(mut node) = stack.pop() {
            detach_children(&mut node, &mut stack);
        }
    }
}

fn detach_children(rule: &mut GaugeRule, stack: &mut Vec<GaugeRule>) {
    if let GaugeRule::Seq { first, second } = rule {
        let first = std::mem::replace(first.as_mut(), GaugeRule::Nop);
        let second = std::mem::replace(second.as_mut(), GaugeRule::Nop);
        stack.push(first);
        stack.push(second);
    }
}
