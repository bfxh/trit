use super::{Geometry, Node, Role, State, Ui};
use crate::{Frame, Quad, Rect, font};

fn text(frame: &mut Frame, node: &Node, geometry: Geometry) {
    let s = node.style;
    let inner = geometry.bounds.inset(s.border);
    let area = inner.inset(s.padding);
    let clip = if s.clip {
        geometry.clip.intersect(inner)
    } else {
        geometry.clip
    };
    let (w, h) = font::measure(&node.label, s.scale);
    let scale = u16::from(s.scale.max(1));
    let mut x = area.x;
    if node.role == Role::Button {
        x = x.saturating_add((i32::from(area.w) - i32::from(w)).div_euclid(2));
    }
    let y = area
        .y
        .saturating_add((i32::from(area.h) - i32::from(h)).div_euclid(2));
    for c in node.label.chars() {
        if x >= clip.x.saturating_add(clip.w.into()) {
            break;
        }
        let mask = font::glyph(c);
        let bounds = Rect::new(x, y, 3 * scale, h);
        if mask != 0 && !clip.intersect(bounds).empty() {
            frame
                .quads
                .push(Quad::glyph(bounds, clip, s.palette.foreground, mask));
        }
        x = x.saturating_add(i32::from(scale) * 4);
    }
}

fn paint(frame: &mut Frame, node: &Node, g: Geometry, state: State) {
    let s = node.style;
    let background = if state.pressed {
        s.palette.pressed
    } else if state.hovered {
        s.palette.hover
    } else {
        s.palette.background
    };
    let edge = if state.focused {
        s.palette.focus
    } else {
        s.border_color
    };
    let width = s.border.max(u16::from(state.focused));
    if width != 0 && edge[3] != 0 && !g.bounds.intersect(g.clip).empty() {
        frame
            .quads
            .push(Quad::solid(g.bounds, g.clip, edge, s.radius));
    }
    let inner = g.bounds.inset(width);
    if background[3] != 0 && !inner.intersect(g.clip).empty() {
        frame.quads.push(Quad::solid(
            inner,
            g.clip,
            background,
            s.radius.saturating_sub(width),
        ));
    }
    if matches!(node.role, Role::Button | Role::Label) && s.palette.foreground[3] != 0 {
        text(frame, node, g);
    }
}

impl Ui {
    /// 按当前交互状态生成独立显示列表；帧不借用树。
    pub fn frame(&mut self) -> Frame {
        self.layout();
        let mut frame = Frame::new(self.viewport.w, self.viewport.h);
        for &id in &self.order {
            let entry = &self.entries[id.0];
            let geometry = entry.geometry.unwrap();
            if !geometry.clip.empty() {
                paint(&mut frame, &entry.node, geometry, self.current(id));
            }
        }
        frame
    }
}
