use crate::{Palette, Q16, Rect, Style, number};
mod input;
mod layout;
mod paint;
use input::Interaction;
pub use input::{Event, EventKind, Input, Key, State};

/// 节点语义，同时决定布局、输入和无障碍行为。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Role {
    /// 子树容器。
    Panel,
    /// 单行文字。
    Label,
    /// 可聚焦并激活的控件。
    Button,
    /// 占位元素。
    Spacer,
}

/// 构建节点时的声明。
#[derive(Debug, Clone)]
pub struct Node {
    role: Role,
    label: String,
    style: Style,
}

impl Node {
    fn new(role: Role, label: impl Into<String>) -> Self {
        Self {
            role,
            label: label.into(),
            style: Style::new(),
        }
    }
    /// 面板名称仅用于无障碍。
    pub fn panel(name: impl Into<String>) -> Self {
        Self::new(Role::Panel, name)
    }
    /// 声明单行文字。
    pub fn label(text: impl Into<String>) -> Self {
        Self::new(Role::Label, text)
    }
    /// 数制转换后的文字同步用作无障碍名称。
    pub fn number(system: number::System<'_>, value: i128) -> Result<Self, number::Error> {
        Ok(Self::label(system.format(value)?))
    }
    /// 定点小数标签。
    pub fn fixed(q: Q16, base: u32, places: usize) -> Result<Self, number::Error> {
        Ok(Self::label(q.format(base, places)?))
    }
    /// 自带默认底色、圆角和内边距的按钮。
    pub fn button(text: impl Into<String>) -> Self {
        Self::new(Role::Button, text).style(
            Style::new()
                .palette(Palette::default().background([26, 84, 153, 255]))
                .padding(4)
                .radius(3),
        )
    }
    /// 默认吸收剩余主轴空间。
    pub fn spacer() -> Self {
        Self::new(Role::Spacer, "").style(Style::new().grow(1))
    }
    /// 用指定样式替换节点的全部默认值。
    pub fn style(mut self, style: Style) -> Self {
        self.style = style;
        self
    }
}

/// 当前树中的稳定索引，只能在创建它的 Ui 中使用。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub struct NodeId(usize);

#[derive(Clone, Copy)]
struct Geometry {
    bounds: Rect,
    clip: Rect,
}

struct Entry {
    node: Node,
    parent: Option<NodeId>,
    children: Vec<NodeId>,
    geometry: Option<Geometry>,
}

impl Entry {
    fn new(node: Node, parent: Option<NodeId>) -> Self {
        Self {
            node,
            parent,
            children: Vec::new(),
            geometry: None,
        }
    }
}

/// 以前序和父索引导出无障碍树。隐藏节点及其子树不会出现。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Accessible {
    /// 稳定标识。
    pub id: NodeId,
    /// 根节点为 None。
    pub parent: Option<NodeId>,
    /// 语义。
    pub role: Role,
    /// 未经点阵字体替换的原始标签。
    pub label: String,
    /// 布局边框盒，保留被裁掉的部分。
    pub bounds: Rect,
    /// 是否可获得键盘焦点。
    pub focusable: bool,
    /// 是否具有键盘焦点。
    pub focused: bool,
}

/// 保留式树。按需计算布局，树的深度不消耗递归栈。
pub struct Ui {
    entries: Vec<Entry>,
    viewport: Rect,
    dirty: bool,
    order: Vec<NodeId>,
    interaction: Interaction,
}

impl Ui {
    /// 创建视口；根节点必须为面板，始终占满视口。
    pub fn new(width: u16, height: u16, root: Node) -> Self {
        assert_eq!(root.role, Role::Panel, "the root must be a panel");
        Self {
            entries: vec![Entry::new(root, None)],
            viewport: Rect::new(0, 0, width, height),
            dirty: true,
            order: Vec::new(),
            interaction: Interaction::default(),
        }
    }
    /// 根面板。
    pub fn root(&self) -> NodeId {
        NodeId(0)
    }
    /// 将节点添加到指定面板末尾。非面板父节点或无效索引属于调用错误。
    pub fn add(&mut self, parent: NodeId, node: Node) -> NodeId {
        let id = NodeId(self.entries.len());
        let p = &mut self.entries[parent.0];
        assert_eq!(p.node.role, Role::Panel, "only panels accept children");
        p.children.push(id);
        self.entries.push(Entry::new(node, Some(parent)));
        self.dirty = true;
        id
    }
    /// 获取样式副本，可链式修改后传给 set_style。
    pub fn style(&self, id: NodeId) -> Style {
        self.entries[id.0].node.style
    }
    /// 更新样式。隐藏子树会取消其焦点和按压。
    pub fn set_style(&mut self, id: NodeId, style: Style) {
        if self.style(id) == style {
            return;
        }
        if !style.visible {
            self.cancel_subtree(id);
        }
        self.entries[id.0].node.style = style;
        self.dirty = true;
    }
    /// 替换标签或面板名称。
    pub fn set_label(&mut self, id: NodeId, label: impl Into<String>) {
        let node = &mut self.entries[id.0].node;
        let label = label.into();
        if node.label != label {
            node.label = label;
            self.dirty = true;
        }
    }
    /// 改变根视口大小。
    pub fn resize(&mut self, width: u16, height: u16) {
        let rect = Rect::new(0, 0, width, height);
        self.dirty |= self.viewport != rect;
        self.viewport = rect;
    }
    /// 是否需要重排。
    pub fn is_dirty(&self) -> bool {
        self.dirty
    }
    /// 取布局结果，节点或祖先隐藏时返回 None。
    pub fn bounds(&mut self, id: NodeId) -> Option<Rect> {
        self.layout();
        self.entries[id.0].geometry.map(|g| g.bounds)
    }

    /// 导出前序树，键盘遍历与绘制也使用这个顺序。
    pub fn accessibility(&mut self) -> Vec<Accessible> {
        self.layout();
        self.order
            .iter()
            .map(|&id| {
                let e = &self.entries[id.0];
                Accessible {
                    id,
                    parent: e.parent,
                    role: e.node.role,
                    label: e.node.label.clone(),
                    bounds: e.geometry.unwrap().bounds,
                    focusable: self.focusable(id),
                    focused: self.interaction.focus == Some(id),
                }
            })
            .collect()
    }
}
