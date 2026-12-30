//! `Simulator` 的输入赋值与槽位查询。

use trit_core::value::Ternary;

use super::Simulator;

impl Simulator<'_> {
    /// 全部信号槽位数（主输入 + 门输出，按首次出现去重）。
    pub(crate) fn signal_count(&self) -> usize {
        self.values.len()
    }

    /// 用给定的主输入赋值求值；`inputs` 顺序与 `circuit.inputs` 一致。
    ///
    /// 与 [`Simulator::eval_binary`] 不同，这里不走 `u64` 位掩码，所以主输入可以超过 64 个。
    pub(crate) fn eval_inputs(&mut self, inputs: &[Ternary]) -> &[Ternary] {
        self.values.fill(Ternary::Unknown);
        for (&slot, &value) in self.inputs.iter().zip(inputs.iter()) {
            self.values[slot] = value;
        }
        self.run(None, &[]);
        &self.values
    }
}
