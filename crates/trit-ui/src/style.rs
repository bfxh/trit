use crate::Color;

/// 容器主轴方向。
#[derive(Debug, Default, Clone, Copy, PartialEq, Eq)]
pub enum Direction {
    /// 从左到右。
    Row,
    /// 从上到下。
    #[default]
    Column,
}

/// 主轴剩余空间的处理。
#[derive(Debug, Default, Clone, Copy, PartialEq, Eq)]
pub enum Justify {
    /// 靠前。
    #[default]
    Start,
    /// 居中，奇数像素余量放在末端。
    Center,
    /// 靠后。
    End,
    /// 在原有间距上平均分配余量。
    SpaceBetween,
}

/// 交叉轴上的子节点对齐。
#[derive(Debug, Default, Clone, Copy, PartialEq, Eq)]
pub enum Align {
    /// 靠前。
    #[default]
    Start,
    /// 居中。
    Center,
    /// 靠后。
    End,
    /// 未显式指定交叉轴尺寸时填满可用空间。
    Stretch,
}

/// 全部尺寸以像素计。宽高含边框与内边距，外边距另计。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Style {
    /// 显式宽，None 表示自动测量。
    pub width: Option<u16>,
    /// 显式高，None 表示自动测量。
    pub height: Option<u16>,
    /// 主轴。
    pub direction: Direction,
    /// 主轴上的增长权重。
    pub grow: u16,
    /// 主轴对齐。
    pub justify: Justify,
    /// 交叉轴对齐。
    pub align: Align,
    /// 兄弟间距。
    pub gap: u16,
    /// 四周内边距。
    pub padding: u16,
    /// 四周外边距。
    pub margin: u16,
    /// 边框宽度。
    pub border: u16,
    /// 边框底色。
    pub border_color: Color,
    /// 圆角半径。
    pub radius: u16,
    /// 裁剪子树到边框内侧。
    pub clip: bool,
    /// 隐藏时整棵子树不参加布局。
    pub visible: bool,
    /// 字体点大小，零按一处理。
    pub scale: u8,
    /// 节点颜色。
    pub palette: Palette,
}

/// 样式颜色，独立于盒模型。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Palette {
    /// 背景色。
    pub background: Color,
    /// 文字色。
    pub foreground: Color,
    /// 按钮悬停色。
    pub hover: Color,
    /// 按钮按压色。
    pub pressed: Color,
    /// 焦点边框色。
    pub focus: Color,
}
impl Default for Palette {
    fn default() -> Self {
        Self {
            background: [0; 4],
            foreground: [245, 248, 255, 255],
            hover: [42, 104, 179, 255],
            pressed: [19, 64, 131, 255],
            focus: [255, 194, 72, 255],
        }
    }
}
impl Palette {
    /// 设置正常状态的背景和文字颜色。
    pub fn new(background: Color, foreground: Color) -> Self {
        Self {
            background,
            foreground,
            ..Self::default()
        }
    }
    /// 设置背景色。
    pub fn background(mut self, value: Color) -> Self {
        self.background = value;
        self
    }
    /// 设置文字色。
    pub fn foreground(mut self, value: Color) -> Self {
        self.foreground = value;
        self
    }
    /// 设置按钮悬停色。
    pub fn hover(mut self, value: Color) -> Self {
        self.hover = value;
        self
    }
    /// 设置按钮按压色。
    pub fn pressed(mut self, value: Color) -> Self {
        self.pressed = value;
        self
    }
    /// 设置焦点边框色。
    pub fn focus(mut self, value: Color) -> Self {
        self.focus = value;
        self
    }
}

impl Default for Style {
    fn default() -> Self {
        Self {
            width: None,
            height: None,
            direction: Direction::Column,
            grow: 0,
            justify: Justify::Start,
            align: Align::Start,
            gap: 0,
            padding: 0,
            margin: 0,
            border: 0,
            border_color: [0, 0, 0, 255],
            radius: 0,
            clip: false,
            visible: true,
            palette: Palette::default(),
            scale: 1,
        }
    }
}

impl Style {
    /// 创建透明、自动测量、纵向排列的样式。
    pub fn new() -> Self {
        Self::default()
    }
    /// 指定包含边框的宽度。
    pub fn width(mut self, px: u16) -> Self {
        self.width = Some(px);
        self
    }
    /// 指定包含边框的高度。
    pub fn height(mut self, px: u16) -> Self {
        self.height = Some(px);
        self
    }
    /// 设置边框宽度和底色。
    pub fn border(mut self, px: u16, color: Color) -> Self {
        self.border = px;
        self.border_color = color;
        self
    }

    /// 设置子元素排列方向。
    pub fn direction(mut self, value: Direction) -> Self {
        self.direction = value;
        self
    }
    /// 设置主轴增长权重，零表示保持原长。
    pub fn grow(mut self, value: u16) -> Self {
        self.grow = value;
        self
    }
    /// 设置主轴对齐。
    pub fn justify(mut self, value: Justify) -> Self {
        self.justify = value;
        self
    }
    /// 设置交叉轴对齐。
    pub fn align(mut self, value: Align) -> Self {
        self.align = value;
        self
    }
    /// 设置相邻可见子元素的最小间距。
    pub fn gap(mut self, value: u16) -> Self {
        self.gap = value;
        self
    }
    /// 设置四周内边距。
    pub fn padding(mut self, value: u16) -> Self {
        self.padding = value;
        self
    }
    /// 设置四周外边距。
    pub fn margin(mut self, value: u16) -> Self {
        self.margin = value;
        self
    }
    /// 设置圆角半径。
    pub fn radius(mut self, value: u16) -> Self {
        self.radius = value;
        self
    }
    /// 设置是否把内容裁剪到边框内侧。
    pub fn clip(mut self, value: bool) -> Self {
        self.clip = value;
        self
    }
    /// 设置子树是否可见。
    pub fn visible(mut self, value: bool) -> Self {
        self.visible = value;
        self
    }
    /// 设置3×5 字形的点大小。
    pub fn scale(mut self, value: u8) -> Self {
        self.scale = value;
        self
    }
    /// 设置文字、背景和交互状态配色。
    pub fn palette(mut self, value: Palette) -> Self {
        self.palette = value;
        self
    }
}
