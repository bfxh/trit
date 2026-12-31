//! 两个示例共用的实际界面、交互脚本和事件处理。
use trit_ui::{
    Align, Color, Direction, Event, EventKind, Input, Justify, Key, Node, NodeId, Palette, Q16,
    Style, Ui,
    number::System::{self, *},
};

const INK: Color = [16, 21, 33, 255];
const CARD: Color = [33, 41, 61, 255];
const LINE: Color = [58, 71, 99, 255];
const PAPER: Color = [236, 241, 255, 255];
const MUTED: Color = [157, 175, 209, 255];
const MINT: Color = [99, 237, 188, 255];
const GOLD: Color = [255, 195, 89, 255];
const SYSTEMS: [System<'static>; 5] = [Balanced, Base(10), Base(2), Negative(-3), Factoradic];

fn colors(bg: Color, fg: Color) -> Palette {
    Palette::new(bg, fg)
        .hover([114, 140, 255, 255])
        .pressed([64, 96, 192, 255])
        .focus(GOLD)
}
fn text(scale: u8, color: Color) -> Style {
    Style::new().scale(scale).palette(colors([0; 4], color))
}
fn line(height: u16) -> Style {
    Style::new()
        .height(height)
        .direction(Direction::Row)
        .align(Align::Center)
        .gap(14)
}
fn card() -> Style {
    Style::new()
        .palette(colors(CARD, PAPER))
        .radius(12)
        .border(1, LINE)
        .padding(18)
}

pub(super) struct Inspector {
    pub(super) ui: Ui,
    values: [NodeId; 5],
    zeck: NodeId,
    buttons: [NodeId; 3],
    pub(super) value: i128,
}

impl Inspector {
    pub(super) fn new() -> Self {
        let root = Node::panel("Radix inspector").style(
            Style::new()
                .palette(colors(INK, PAPER))
                .padding(24)
                .gap(16)
                .align(Align::Stretch)
                .clip(true),
        );
        let mut ui = Ui::new(720, 440, root);
        let r = ui.root();
        let header = ui.add(r, Node::panel("Title").style(line(32)));
        ui.add(header, Node::label("TRIT").style(text(5, MINT)));
        ui.add(header, Node::label("/").style(text(4, LINE)));
        ui.add(header, Node::label("RADIX LAB").style(text(4, PAPER)));
        ui.add(header, Node::spacer());
        ui.add(
            header,
            Node::spacer().style(
                Style::new()
                    .width(10)
                    .height(10)
                    .radius(5)
                    .palette(colors(MINT, MINT)),
            ),
        );
        ui.add(header, Node::label("CPU + GPU").style(text(2, MUTED)));

        let primary = ui.add(
            r,
            Node::panel("Selection").style(
                card()
                    .height(120)
                    .grow(1)
                    .direction(Direction::Row)
                    .align(Align::Stretch)
                    .gap(20),
            ),
        );
        let secondary = ui.add(
            r,
            Node::panel("Conversions").style(line(92).align(Align::Stretch)),
        );
        let mut i = 0;
        let values = [
            "BALANCED TERNARY",
            "DECIMAL",
            "BINARY",
            "BASE -3",
            "FACTORADIC",
        ]
        .map(|title| {
            let (parent, style) = match i {
                0 => (primary, Style::new().grow(1)),
                1 => (primary, Style::new().width(150)),
                _ => (secondary, card().width(0).grow(1)),
            };
            let group = ui.add(
                parent,
                Node::panel(title).style(style.justify(Justify::Center).gap(14)),
            );
            ui.add(group, Node::label(title).style(text(2, MUTED)));
            let scale = [12, 12, 4, 4, 4][i];
            let fg = [MINT, PAPER, PAPER, GOLD, PAPER][i];
            i += 1;
            ui.add(group, Node::label("").style(text(scale, fg)))
        });

        let info = ui.add(r, Node::panel("More formats").style(line(24)));
        ui.add(info, Node::label("ZECKENDORF").style(text(2, MUTED)));
        let zeck = ui.add(
            info,
            Node::number(Zeckendorf, 42).unwrap().style(text(2, PAPER)),
        );
        ui.add(info, Node::spacer());
        ui.add(info, Node::label("Q16.16").style(text(2, MUTED)));
        ui.add(
            info,
            Node::fixed(Q16(98304), 10, 2)
                .unwrap()
                .style(text(2, PAPER)),
        );
        ui.add(info, Node::spacer());
        ui.add(info, Node::label("TIME").style(text(2, MUTED)));
        ui.add(
            info,
            Node::number(Mixed(&[24, 60, 60]), 45296)
                .unwrap()
                .style(text(2, PAPER)),
        );

        let actions = ui.add(
            r,
            Node::panel("Actions").style(line(52).align(Align::Stretch)),
        );
        let buttons = ["STEP +1", "STEP +3", "RESET"].map(|title| {
            let palette = if title == "STEP +1" {
                colors(MINT, INK)
            } else {
                colors(CARD, PAPER)
            };
            ui.add(
                actions,
                Node::button(title).style(
                    Style::new()
                        .scale(3)
                        .width(0)
                        .grow(1)
                        .border(2, LINE)
                        .radius(10)
                        .palette(palette),
                ),
            )
        });
        let mut inspector = Self {
            ui,
            values,
            zeck,
            buttons,
            value: 42,
        };
        inspector.update();
        inspector
    }

    fn update(&mut self) {
        for (id, system) in self.values.into_iter().zip(SYSTEMS) {
            self.ui.set_label(id, system.format(self.value).unwrap());
        }
        self.ui
            .set_label(self.zeck, Zeckendorf.format(self.value).unwrap());
    }

    pub(super) fn sequence(&mut self) -> [Input; 6] {
        let first = self.ui.bounds(self.buttons[0]).unwrap();
        let x = first.x + i32::from(first.w / 2);
        let y = first.y + i32::from(first.h / 2);
        [
            Input::Move(x, y),
            Input::Down(x, y),
            Input::Up(x, y),
            Input::Leave,
            Input::Key(Key::Tab),
            Input::Key(Key::Enter),
        ]
    }

    pub(super) fn send(&mut self, input: Input) -> Vec<Event> {
        let events = self.ui.dispatch(input);
        for event in &events {
            if event.kind == EventKind::Click {
                if event.target == self.buttons[0] {
                    self.value += 1;
                } else if event.target == self.buttons[1] {
                    self.value += 3;
                } else {
                    self.value = 42;
                }
                self.update();
            }
        }
        events
    }
}
