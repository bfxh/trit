use trit_ui::{
    Align, Direction, Input, Justify, Key, Node, Palette, Q16, Rect, Style, Ui, font,
    number::System,
};

fn root(width: u16, height: u16, style: Style) -> Ui {
    Ui::new(width, height, Node::panel("root").style(style))
}

#[test]
fn row_boxes_and_growth_account_for_every_pixel() {
    let style = Style::new()
        .direction(Direction::Row)
        .align(Align::Stretch)
        .padding(3)
        .border(2, [128; 4])
        .gap(2);
    let mut ui = root(101, 40, style);
    let a = ui.add(
        ui.root(),
        Node::spacer().style(Style::new().width(10).grow(1).margin(1)),
    );
    let b = ui.add(
        ui.root(),
        Node::spacer().style(Style::new().width(10).grow(2).margin(2)),
    );
    let c = ui.add(
        ui.root(),
        Node::spacer().style(Style::new().width(8).height(6)),
    );
    // 91 - 28 - 6 - 4 = 53；权重 1:2 的份额为 18、35。
    assert_eq!(ui.bounds(a), Some(Rect::new(6, 6, 28, 28)));
    assert_eq!(ui.bounds(b), Some(Rect::new(39, 7, 45, 26)));
    assert_eq!(ui.bounds(c), Some(Rect::new(88, 5, 8, 6)));
}

#[test]
fn hamilton_ties_are_stable_and_weights_are_not_rounded_early() {
    let mut ui = root(11, 10, Style::new().direction(Direction::Row));
    let ids =
        [1, 1, 1, 0].map(|grow| ui.add(ui.root(), Node::spacer().style(Style::new().grow(grow))));
    assert_eq!(ids.map(|id| ui.bounds(id).unwrap().w), [4, 4, 3, 0]);
    // 极端值与小视口同走一条算法。独立检查上下取整界与余数优先级。
    for weights in [
        [0u16, 1, 3, 7],
        [3, 4, 5, 13],
        [u16::MAX, 65534, 1, 0],
        [1, 1, 1, 1],
    ] {
        for (id, w) in ids.into_iter().zip(weights) {
            ui.set_style(id, ui.style(id).grow(w));
        }
        let total: u64 = weights.iter().map(|&v| u64::from(v)).sum();
        for width in (0..=257u16).chain([u16::MAX]) {
            ui.resize(width, 30);
            let actual = ids.map(|id| u64::from(ui.bounds(id).unwrap().w));
            let nom = weights.map(|w| u64::from(w) * u64::from(width));
            assert_eq!(actual.iter().sum::<u64>(), u64::from(width));
            for i in 0..4 {
                assert!((nom[i] / total..=nom[i].div_ceil(total)).contains(&actual[i]));
                for j in 0..4 {
                    if actual[i] > nom[i] / total && actual[j] == nom[j] / total {
                        assert!(
                            nom[i] % total > nom[j] % total
                                || (nom[i] % total == nom[j] % total && i < j)
                        );
                    }
                }
            }
        }
    }
}

#[test]
fn column_justify_cross_axis_and_overflow() {
    let style = Style::new()
        .align(Align::Center)
        .justify(Justify::Center)
        .gap(2);
    let mut ui = root(23, 31, style);
    let ids = [0; 3].map(|_| ui.add(ui.root(), Node::label("A")));
    assert_eq!(ui.bounds(ids[0]), Some(Rect::new(10, 6, 3, 5)));
    assert_eq!(ui.bounds(ids[2]), Some(Rect::new(10, 20, 3, 5)));
    ui.set_style(ui.root(), style.align(Align::End).justify(Justify::End));
    assert_eq!(ui.bounds(ids[2]), Some(Rect::new(20, 26, 3, 5)));
    ui.resize(23, 32);
    ui.set_style(
        ui.root(),
        style.align(Align::Stretch).justify(Justify::SpaceBetween),
    );
    assert_eq!(ids.map(|id| ui.bounds(id).unwrap().y), [0, 14, 27]);
    assert_eq!(ui.bounds(ids[1]).unwrap().w, 23);
    ui.resize(2, 4);
    assert_eq!(ui.bounds(ids[2]), Some(Rect::new(0, 14, 2, 5)));
}

#[test]
fn nested_intrinsics_hidden_nodes_and_cache() {
    let mut ui = root(200, 60, Style::new().padding(2).gap(3));
    let nested = ui.add(
        ui.root(),
        Node::panel("group").style(Style::new().padding(1).gap(1)),
    );
    let text = ui.add(nested, Node::label("Hi").style(Style::new().scale(2)));
    let num = ui.add(nested, Node::number(System::Balanced, 8).unwrap());
    let last = ui.add(ui.root(), Node::fixed(Q16(98304), 2, 1).unwrap());
    assert!(ui.is_dirty());
    assert!(ui.layout());
    assert_eq!(ui.bounds(nested), Some(Rect::new(2, 2, 16, 18)));
    assert_eq!(ui.bounds(num), Some(Rect::new(3, 14, 11, 5)));
    assert_eq!(ui.bounds(last), Some(Rect::new(2, 23, 11, 5)));
    ui.set_label(text, "Hi");
    ui.set_style(text, ui.style(text));
    ui.resize(200, 60);
    assert!(!ui.layout());
    ui.set_label(text, "TRIT");
    assert!(ui.is_dirty());
    assert_eq!(ui.bounds(nested).unwrap().w, 32);
    ui.set_style(nested, ui.style(nested).visible(false));
    assert_eq!(ui.bounds(text), None);
    assert_eq!(ui.bounds(last), Some(Rect::new(2, 2, 11, 5)));
    let tree = ui.accessibility();
    assert_eq!(tree.len(), 2);
    assert_eq!(tree[1].label, "1.1");
    assert_eq!(ui.frame().quads.len(), 3);
    assert!(!ui.layout());
    ui.set_style(ui.root(), Style::new().visible(false));
    assert!(ui.accessibility().is_empty());
    assert!(ui.frame().quads.is_empty());
    assert!(ui.dispatch(Input::Key(Key::Tab)).is_empty());
}

#[test]
fn bitmap_metrics_and_masks() {
    assert_eq!(font::measure("", 4), (0, 0));
    assert_eq!(font::measure("A B", 2), (22, 10));
    assert_eq!(font::measure("A", 0), (3, 5));
    assert_eq!(font::measure(&"A".repeat(17000), 255), (65535, 1275));
    assert_eq!(font::glyph(' '), 0);
    assert_eq!(font::glyph('a'), font::glyph('A'));
    assert_eq!(font::glyph('你'), font::glyph('?'));
    assert_eq!(font::glyph('L'), 0b111_001_001_001_001);
    assert_eq!(font::glyph('+'), 0b000_010_111_010_000);
}

#[test]
fn clipped_and_unclipped_children_share_geometry() {
    let mut ui = root(40, 20, Style::new());
    let style = Style::new()
        .width(14)
        .height(16)
        .border(1, [10, 20, 30, 255])
        .clip(true);
    let panel = ui.add(ui.root(), Node::panel("crop").style(style));
    let button = ui.add(
        panel,
        Node::button("").style(
            Style::new()
                .width(30)
                .height(18)
                .palette(Palette::new([50, 60, 70, 255], [255; 4])),
        ),
    );
    assert_eq!(ui.bounds(button), Some(Rect::new(1, 1, 30, 18)));
    assert_eq!(ui.hit_test(12, 14), Some(button));
    assert_eq!(ui.hit_test(13, 14), None);
    assert_eq!(ui.hit_test(12, 15), None);
    let f = ui.frame();
    assert_eq!(f.quads[1].clip, Rect::new(1, 1, 12, 14));
    let pixels = trit_ui::rasterize(&f).unwrap();
    assert_eq!(&pixels[41 * 4..42 * 4], &[50, 60, 70, 255]);
    assert_eq!(&pixels[53 * 4..54 * 4], &[10, 20, 30, 255]);
    assert_eq!(&pixels[54 * 4..55 * 4], &[0; 4]);
    ui.set_style(panel, style.clip(false));
    assert_eq!(ui.hit_test(29, 17), Some(button));
    assert_eq!(ui.frame().quads[1].clip, Rect::new(0, 0, 40, 20));
    ui.resize(10, 10);
    assert_eq!(ui.hit_test(10, 9), None);
}

#[test]
fn deep_panels_use_iterative_passes() {
    let mut ui = root(60, 24, Style::new());
    let mut parent = ui.root();
    for _ in 0..4096 {
        parent = ui.add(parent, Node::panel(""));
    }
    let label = ui.add(parent, Node::label("X"));
    assert_eq!(ui.bounds(label), Some(Rect::new(0, 0, 3, 5)));
    assert_eq!(ui.accessibility().len(), 4098);
    assert_eq!(ui.frame().quads.len(), 1);
}
