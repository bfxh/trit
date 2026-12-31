use trit_ui::{
    Accessible, Direction, Event,
    EventKind::{self, *},
    Input, Key, Node, NodeId, Palette, Rect, Role, State, Style, Ui,
    gpu::{decode, encode},
    rasterize,
};

fn buttons() -> (Ui, NodeId, NodeId) {
    let mut ui = Ui::new(
        80,
        30,
        Node::panel("menu").style(Style::new().direction(Direction::Row).gap(5)),
    );
    let s = Style::new().width(30).height(20).radius(6).palette(
        Palette::new([1, 2, 3, 255], [220, 230, 240, 255])
            .hover([10, 20, 30, 255])
            .pressed([40, 50, 60, 255])
            .focus([100; 4]),
    );
    let a = ui.add(ui.root(), Node::button("A").style(s));
    let b = ui.add(ui.root(), Node::button("B").style(s));
    (ui, a, b)
}

fn e(target: NodeId, kind: EventKind) -> Event {
    Event { target, kind }
}

#[test]
fn pointer_crossing_capture_and_click() {
    let (mut ui, a, b) = buttons();
    assert_eq!(ui.hit_test(0, 0), None);
    assert_eq!(ui.dispatch(Input::Move(8, 8)), [e(a, Enter), e(a, Move)]);
    assert!(ui.state(a).hovered);
    assert_eq!(ui.dispatch(Input::Move(9, 8)), [e(a, Move)]);
    assert_eq!(ui.dispatch(Input::Down(9, 8)), [e(a, Down), e(a, Focus)]);
    assert_eq!(
        ui.state(a),
        State {
            hovered: true,
            pressed: true,
            focused: true
        }
    );
    assert_eq!(
        ui.dispatch(Input::Move(42, 8)),
        [e(a, Leave), e(b, Enter), e(b, Move)]
    );
    assert_eq!(
        ui.state(a),
        State {
            hovered: false,
            pressed: true,
            focused: true
        }
    );
    assert_eq!(ui.dispatch(Input::Up(42, 8)), [e(a, Up)]);
    assert!(!ui.state(a).pressed);
    assert_eq!(
        ui.dispatch(Input::Down(42, 8)),
        [e(b, Down), e(a, Blur), e(b, Focus)]
    );
    assert_eq!(ui.dispatch(Input::Up(52, 9)), [e(b, Up), e(b, Click)]);
    assert_eq!(ui.dispatch(Input::Leave), [e(b, Leave)]);
    assert_eq!(ui.dispatch(Input::Down(74, 4)), [e(b, Blur)]);
    assert_eq!(ui.dispatch(Input::Up(8, 8)), [e(a, Enter)]);
    assert_eq!(ui.dispatch(Input::Down(8, 8)), [e(a, Down), e(a, Focus)]);
    assert_eq!(ui.dispatch(Input::Up(-1, -1)), [e(a, Leave), e(a, Up)]);
    assert!(ui.dispatch(Input::Up(-1, -1)).is_empty());
    assert!(!ui.layout());
}

#[test]
fn keyboard_cycles_through_buttons_in_tree_order() {
    use Input::Key as K;
    let (mut ui, a, b) = buttons();
    assert!(ui.dispatch(K(Key::Enter)).is_empty());
    assert_eq!(ui.dispatch(K(Key::ShiftTab)), [e(b, Focus)]);
    assert_eq!(ui.dispatch(K(Key::Tab)), [e(b, Blur), e(a, Focus)]);
    assert_eq!(ui.dispatch(K(Key::Tab)), [e(a, Blur), e(b, Focus)]);
    assert_eq!(ui.dispatch(K(Key::ShiftTab)), [e(b, Blur), e(a, Focus)]);
    assert_eq!(ui.dispatch(K(Key::ShiftTab)), [e(a, Blur), e(b, Focus)]);
    assert_eq!(ui.dispatch(K(Key::Enter)), [e(b, Click)]);
    assert_eq!(ui.dispatch(K(Key::Space)), [e(b, Click)]);
    assert_eq!(ui.dispatch(K(Key::Escape)), [e(b, Blur)]);
    assert!(!ui.state(b).focused);
    assert!(ui.dispatch(K(Key::Space)).is_empty());
    ui.set_style(b, ui.style(b).visible(false));
    assert_eq!(ui.dispatch(K(Key::Tab)), [e(a, Focus)]);
    assert!(ui.dispatch(K(Key::Tab)).is_empty());
    ui.resize(0, 0);
    assert!(ui.dispatch(K(Key::Enter)).is_empty());
    assert!(!ui.state(a).focused);
}

#[test]
fn accessible_preorder_hidden_ancestor_and_stale_press() {
    let mut ui = Ui::new(120, 60, Node::panel("root").style(Style::new().gap(4)));
    let root = ui.root();
    let group = ui.add(root, Node::panel("actions"));
    let other = ui.add(root, Node::button("next"));
    let label = ui.add(group, Node::label("submit?"));
    let submit = ui.add(group, Node::button("OK"));
    let at = ui.bounds(submit).unwrap();
    let (x, y) = (at.x + 4, at.y + 4);
    assert_eq!(
        ui.dispatch(Input::Down(x, y)),
        [e(submit, Enter), e(submit, Down), e(submit, Focus)]
    );
    let tree = ui.accessibility();
    assert_eq!(
        tree.iter().map(|a| a.id).collect::<Vec<_>>(),
        [root, group, label, submit, other]
    );
    assert!(!tree[2].focusable);
    assert_eq!(
        tree[3],
        Accessible {
            id: submit,
            parent: Some(group),
            role: Role::Button,
            label: "OK".into(),
            bounds: Rect::new(0, 5, 15, 13),
            focusable: true,
            focused: true
        }
    );
    assert_eq!(
        ui.dispatch(Input::Key(Key::Tab)),
        [e(submit, Blur), e(other, Focus)]
    );
    ui.dispatch(Input::Key(Key::Tab));
    ui.set_style(group, ui.style(group).visible(false));
    assert_eq!(ui.accessibility().len(), 2);
    assert_eq!(ui.state(submit), State::default());
    ui.set_style(group, ui.style(group).visible(true));
    assert!(
        ui.dispatch(Input::Up(x, y))
            .iter()
            .all(|event| event.kind != Click)
    );
    assert!(ui.dispatch(Input::Key(Key::Enter)).is_empty());
}

#[test]
fn painting_tracks_interaction_without_relayout() {
    let (mut ui, a, _) = buttons();
    let normal = ui.frame();
    assert_eq!(normal.quads[0].color, [1, 2, 3, 255]);
    assert_eq!(normal.quads[1].bounds, Rect::new(13, 7, 3, 5));
    ui.dispatch(Input::Move(8, 8));
    let hover = ui.frame();
    assert_eq!(hover.quads[0].color, [10, 20, 30, 255]);
    ui.dispatch(Input::Down(8, 8));
    let held = ui.frame();
    assert_eq!(held.quads[0].color, [100; 4]);
    assert_eq!(held.quads[1].color, [40, 50, 60, 255]);
    assert_eq!(held.quads[1].bounds, Rect::new(1, 1, 28, 18));
    assert_eq!(held.quads[2].bounds, normal.quads[1].bounds);
    ui.dispatch(Input::Up(8, 8));
    assert!(ui.state(a).focused);
    assert_eq!(ui.frame().quads[1].color, [10, 20, 30, 255]);
    assert!(!ui.layout());
    for frame in [normal, hover, held, ui.frame()] {
        let decoded = decode(&encode(&frame).unwrap()).unwrap();
        assert_eq!(decoded, frame);
        assert_eq!(rasterize(&frame).unwrap(), rasterize(&decoded).unwrap());
    }
}
