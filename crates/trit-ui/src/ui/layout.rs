use super::{Entry, Geometry, NodeId, Role, Ui};
use crate::{Align, Direction, Justify, Rect, Style, font};

type Size = (u16, u16);

fn axes(direction: Direction, (w, h): Size) -> Size {
    match direction {
        Direction::Row => (w, h),
        Direction::Column => (h, w),
    }
}

fn children(entries: &[Entry], id: NodeId) -> impl DoubleEndedIterator<Item = NodeId> + '_ {
    entries[id.0]
        .children
        .iter()
        .copied()
        .filter(|child| entries[child.0].node.style.visible)
}

fn measure(entries: &[Entry], id: NodeId, sizes: &[Size]) -> Size {
    let node = &entries[id.0].node;
    let s = node.style;
    if !s.visible {
        return (0, 0);
    }
    let (w, h) = match node.role {
        Role::Label | Role::Button => font::measure(&node.label, s.scale),
        Role::Spacer => (0, 0),
        Role::Panel => {
            let mut main = 0u16;
            let mut cross = 0u16;
            for (i, child) in children(entries, id).enumerate() {
                let (m, c) = axes(s.direction, sizes[child.0]);
                let margin = entries[child.0].node.style.margin.saturating_mul(2);
                if i > 0 {
                    main = main.saturating_add(s.gap);
                }
                main = main.saturating_add(m).saturating_add(margin);
                cross = cross.max(c.saturating_add(margin));
            }
            axes(s.direction, (main, cross))
        }
    };
    let inset = s.border.saturating_add(s.padding).saturating_mul(2);
    (
        s.width.unwrap_or(w.saturating_add(inset)),
        s.height.unwrap_or(h.saturating_add(inset)),
    )
}

struct Child {
    id: NodeId,
    main: u16,
    cross: u16,
    auto_cross: bool,
    margin: u16,
    grow: u16,
}

// Hamilton 最大余数法。先取商，再按余数降序、兄弟次序升序补齐。
fn grow(items: &mut [Child], free: u16) -> u16 {
    let total: u64 = items.iter().map(|c| u64::from(c.grow)).sum();
    if total == 0 || free == 0 {
        return free;
    }
    let mut rest = free;
    let mut ranked = Vec::new();
    for (i, c) in items.iter_mut().enumerate() {
        if c.grow == 0 {
            continue;
        }
        let numerator = u64::from(free) * u64::from(c.grow);
        let floor = (numerator / total) as u16;
        c.main += floor;
        rest -= floor;
        ranked.push((std::cmp::Reverse(numerator % total), i));
    }
    ranked.sort_unstable();
    for &(_, i) in ranked.iter().take(usize::from(rest)) {
        items[i].main += 1;
    }
    0
}

fn distribute(s: Style, len: u16, items: &mut [Child]) -> (u16, u16, u16) {
    let mut free = len;
    for (i, item) in items.iter().enumerate() {
        if i > 0 {
            free = free.saturating_sub(s.gap);
        }
        free = free
            .saturating_sub(item.main)
            .saturating_sub(item.margin.saturating_mul(2));
    }
    let free = grow(items, free);
    let gaps = items.len().saturating_sub(1);
    match s.justify {
        Justify::Center => (free / 2, s.gap, 0),
        Justify::End => (free, s.gap, 0),
        Justify::SpaceBetween if gaps > 0 => {
            let per = usize::from(free) / gaps;
            (
                0,
                s.gap.saturating_add(per as u16),
                (usize::from(free) % gaps) as u16,
            )
        }
        _ => (0, s.gap, 0),
    }
}

fn place(entries: &mut [Entry], id: NodeId, sizes: &[Size], stack: &mut Vec<NodeId>) {
    let parent = &entries[id.0];
    if parent.children.is_empty() {
        return;
    }
    let s = parent.node.style;
    let g = parent.geometry.unwrap();
    let inner = g.bounds.inset(s.border);
    let clip = if s.clip {
        g.clip.intersect(inner)
    } else {
        g.clip
    };
    let content = inner.inset(s.padding);
    let (len, span) = axes(s.direction, (content.w, content.h));
    let mut items: Vec<_> = children(entries, id)
        .map(|child| {
            let style = entries[child.0].node.style;
            let (main, cross) = axes(s.direction, sizes[child.0]);
            let auto_cross = match s.direction {
                Direction::Row => style.height,
                Direction::Column => style.width,
            }
            .is_none();
            Child {
                id: child,
                main,
                cross,
                auto_cross,
                margin: style.margin,
                grow: style.grow,
            }
        })
        .collect();
    let (start, gap, extra) = distribute(s, len, &mut items);
    let mut cursor = i32::from(start);
    stack.extend(items.iter().rev().map(|c| c.id));
    for (i, c) in items.into_iter().enumerate() {
        let margin = i32::from(c.margin);
        cursor = cursor.saturating_add(margin);
        let room = span.saturating_sub(c.margin.saturating_mul(2));
        let cross = if s.align == Align::Stretch && c.auto_cross {
            room
        } else {
            c.cross
        };
        let slack = room.saturating_sub(cross);
        let offset = margin
            + i32::from(match s.align {
                Align::Center => slack / 2,
                Align::End => slack,
                _ => 0,
            });
        let (x, y) = match s.direction {
            Direction::Row => (cursor, offset),
            Direction::Column => (offset, cursor),
        };
        let (w, h) = axes(s.direction, (c.main, cross));
        let bounds = Rect::new(
            content.x.saturating_add(x),
            content.y.saturating_add(y),
            w,
            h,
        );
        entries[c.id.0].geometry = Some(Geometry { bounds, clip });
        cursor = cursor.saturating_add(
            i32::from(c.main) + margin + i32::from(gap) + i32::from(i < usize::from(extra)),
        );
    }
}

impl Ui {
    /// 自底向上测量，再自顶向下分配像素。缓存命中返回 false。
    pub fn layout(&mut self) -> bool {
        if !self.dirty {
            return false;
        }
        self.order.clear();
        let mut sizes = vec![(0, 0); self.entries.len()];
        for i in (0..self.entries.len()).rev() {
            self.entries[i].geometry = None;
            sizes[i] = measure(&self.entries, NodeId(i), &sizes);
        }
        if self.entries[0].node.style.visible {
            self.entries[0].geometry = Some(Geometry {
                bounds: self.viewport,
                clip: self.viewport,
            });
            let mut stack = vec![self.root()];
            while let Some(id) = stack.pop() {
                self.order.push(id);
                place(&mut self.entries, id, &sizes, &mut stack);
            }
        }
        self.dirty = false;
        self.reconcile();
        true
    }
}
