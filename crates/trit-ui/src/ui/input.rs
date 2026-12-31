use super::{NodeId, Role, Ui};
use crate::raster::rounded;

/// 主指针或键盘输入，坐标单位为视口像素。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Input {
    /// 指针移动。
    Move(i32, i32),
    /// 主键按下。
    Down(i32, i32),
    /// 主键松开。
    Up(i32, i32),
    /// 指针离开视口。
    Leave,
    /// 键盘按键。
    Key(Key),
}

/// 键盘导航与激活。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Key {
    /// 顺序遍历。
    Tab,
    /// 逆序遍历。
    ShiftTab,
    /// 激活焦点按钮。
    Enter,
    /// 激活焦点按钮。
    Space,
    /// 清空焦点。
    Escape,
}

/// 向应用派发的有序事件。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Event {
    /// 目标控件。
    pub target: NodeId,
    /// 事件类型。
    pub kind: EventKind,
}

/// 单个按钮上的事件。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum EventKind {
    /// 进入热区。
    Enter,
    /// 离开热区。
    Leave,
    /// 热区内移动。
    Move,
    /// 主键按下。
    Down,
    /// 释放，发送给原按下按钮。
    Up,
    /// 同按钮按下并抬起，或键盘激活。
    Click,
    /// 获得键盘焦点。
    Focus,
    /// 失去键盘焦点。
    Blur,
}

/// 瞬时交互状态，变化无需重排。
#[derive(Debug, Default, Clone, Copy, PartialEq, Eq)]
pub struct State {
    /// 指针当前命中。
    pub hovered: bool,
    /// 持有主键按压。
    pub pressed: bool,
    /// 当前键盘焦点。
    pub focused: bool,
}

#[derive(Default)]
pub(super) struct Interaction {
    pointer: Option<(i32, i32)>,
    hover: Option<NodeId>,
    press: Option<NodeId>,
    pub(super) focus: Option<NodeId>,
}

fn emit(out: &mut Vec<Event>, target: Option<NodeId>, kind: EventKind) {
    if let Some(target) = target {
        out.push(Event { target, kind });
    }
}

fn transition(
    slot: &mut Option<NodeId>,
    to: Option<NodeId>,
    out: &mut Vec<Event>,
    events: (EventKind, EventKind),
) {
    if *slot == to {
        return;
    }
    emit(out, *slot, events.0);
    *slot = to;
    emit(out, to, events.1);
}

impl Ui {
    pub(super) fn focusable(&self, id: NodeId) -> bool {
        let entry = &self.entries[id.0];
        entry.node.role == Role::Button
            && entry
                .geometry
                .is_some_and(|g| !g.clip.intersect(g.bounds).empty())
    }

    fn hit(&self, x: i32, y: i32) -> Option<NodeId> {
        self.order.iter().rev().copied().find(|&id| {
            let entry = &self.entries[id.0];
            let g = entry.geometry.unwrap();
            entry.node.role == Role::Button
                && g.clip.contains(x, y)
                && rounded(g.bounds, entry.node.style.radius, x, y)
        })
    }

    /// 从最后绘制的按钮向前扫描，采用与渲染相同的圆角与裁剪。
    pub fn hit_test(&mut self, x: i32, y: i32) -> Option<NodeId> {
        self.layout();
        self.hit(x, y)
    }

    pub(super) fn cancel_subtree(&mut self, id: NodeId) {
        let outside = |other: &NodeId| {
            let mut cursor = Some(*other);
            while let Some(n) = cursor {
                if n == id {
                    return false;
                }
                cursor = self.entries[n.0].parent;
            }
            true
        };
        let i = &mut self.interaction;
        i.hover = i.hover.filter(outside);
        i.focus = i.focus.filter(outside);
        i.press = i.press.filter(outside);
    }

    pub(super) fn reconcile(&mut self) {
        self.interaction.hover = self.interaction.pointer.and_then(|(x, y)| self.hit(x, y));
        self.interaction.press = self.interaction.press.filter(|&id| self.focusable(id));
        self.interaction.focus = self.interaction.focus.filter(|&id| self.focusable(id));
    }

    pub(super) fn current(&self, id: NodeId) -> State {
        State {
            hovered: self.interaction.hover == Some(id),
            pressed: self.interaction.press == Some(id),
            focused: self.interaction.focus == Some(id),
        }
    }

    /// 返回按钮状态，必要时先重排。
    pub fn state(&mut self, id: NodeId) -> State {
        self.layout();
        self.current(id)
    }

    fn focus(&mut self, to: Option<NodeId>, out: &mut Vec<Event>) {
        transition(
            &mut self.interaction.focus,
            to,
            out,
            (EventKind::Blur, EventKind::Focus),
        );
    }

    fn key(&mut self, key: Key, out: &mut Vec<Event>) {
        match key {
            Key::Enter | Key::Space => emit(out, self.interaction.focus, EventKind::Click),
            Key::Escape => self.focus(None, out),
            Key::Tab | Key::ShiftTab => {
                let mut order: Vec<_> = self
                    .order
                    .iter()
                    .copied()
                    .filter(|&id| self.focusable(id))
                    .collect();
                if order.is_empty() {
                    return;
                }
                if key == Key::ShiftTab {
                    order.reverse();
                }
                let next = order
                    .iter()
                    .position(|&id| Some(id) == self.interaction.focus)
                    .map_or(0, |i| (i + 1) % order.len());
                self.focus(Some(order[next]), out);
            }
        }
    }

    /// 返回本次输入产生的事件，先更新热区。按下时聚焦，抬起时独立命中并比对。
    pub fn dispatch(&mut self, input: Input) -> Vec<Event> {
        use EventKind::*;
        self.layout();
        let mut out = Vec::new();
        let pos = match input {
            Input::Move(x, y) | Input::Down(x, y) | Input::Up(x, y) => Some((x, y)),
            Input::Leave => None,
            Input::Key(key) => {
                self.key(key, &mut out);
                return out;
            }
        };
        self.interaction.pointer = pos;
        let target = pos.and_then(|(x, y)| self.hit(x, y));
        transition(
            &mut self.interaction.hover,
            target,
            &mut out,
            (Leave, Enter),
        );
        match input {
            Input::Move(..) => emit(&mut out, target, Move),
            Input::Down(..) => {
                self.interaction.press = target;
                emit(&mut out, target, Down);
                self.focus(target, &mut out);
            }
            Input::Up(..) => {
                let pressed = self.interaction.press.take();
                emit(&mut out, pressed, Up);
                if pressed == target {
                    emit(&mut out, pressed, Click);
                }
            }
            _ => {}
        }
        out
    }
}
