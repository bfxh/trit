use crate::ext::advanced::clip::ClipPlane;
use crate::math::Vec3;
use crate::{Camera, Color, ColorMap, DataError, Image, Lighting, Projection, Volume};

/// 传递函数上的一个控制点：归一化标量位置与颜色（alpha 通道即不透明度）。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct TransferPoint {
    /// 归一化标量位置，必须位于 `[0, 1]`。
    pub scalar: f64,
    /// 该位置的直通 RGBA8 颜色，alpha 为 `0` 表示完全透明。
    pub color: Color,
}

/// 分段线性传递函数：把归一化标量值映射为带不透明度的颜色。
#[derive(Debug, Clone, PartialEq)]
pub struct TransferFunction {
    /// 至少两个、按 `scalar` 严格递增的控制点。
    pub stops: Vec<TransferPoint>,
}

impl TransferFunction {
    /// 构造传递函数；要求至少两个有限控制点、标量位于 `[0, 1]` 且严格递增。
    pub fn new(stops: Vec<TransferPoint>) -> Result<Self, DataError> {
        if stops.len() < 2 {
            return Err(DataError::new("transfer function needs at least two stops"));
        }
        for point in &stops {
            if !point.scalar.is_finite() || !(0.0..=1.0).contains(&point.scalar) {
                return Err(DataError::new(
                    "transfer function stops must be finite and inside [0, 1]",
                ));
            }
        }
        for pair in stops.windows(2) {
            if pair[0].scalar >= pair[1].scalar {
                return Err(DataError::new(
                    "transfer function stops must be strictly increasing",
                ));
            }
        }
        Ok(Self { stops })
    }

    /// 由连续色图构造传递函数，所有 stop 的 alpha 统一设为 `opacity`。
    pub fn from_color_map(map: &ColorMap, opacity: u8) -> Self {
        let mut stops = Vec::with_capacity(17);
        for index in 0..17 {
            let scalar = index as f64 / 16.0;
            let mut color = map.sample(scalar);
            color[3] = opacity;
            stops.push(TransferPoint { scalar, color });
        }
        Self { stops }
    }

    /// 在归一化标量 `t` 处采样；`t` 会夹到 `[0, 1]`，NaN 按 0 处理。
    pub fn sample(&self, t: f64) -> Color {
        let t = if t.is_nan() { 0.0 } else { t.clamp(0.0, 1.0) };
        let first = self.stops[0];
        if t <= first.scalar {
            return first.color;
        }
        for pair in self.stops.windows(2) {
            let (a, b) = (pair[0], pair[1]);
            if t <= b.scalar {
                let u = (t - a.scalar) / (b.scalar - a.scalar);
                return [
                    lerp_u8(a.color[0], b.color[0], u),
                    lerp_u8(a.color[1], b.color[1], u),
                    lerp_u8(a.color[2], b.color[2], u),
                    lerp_u8(a.color[3], b.color[3], u),
                ];
            }
        }
        self.stops[self.stops.len() - 1].color
    }
}

/// 体渲染模式。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum VolumeRenderMode {
    /// 沿光线做不透明度积分（front-to-back composite）。
    Composite,
    /// 最大密度投影：取光线上标量最大值并查传递函数。
    MaxIntensity,
    /// 不绘制体数据，仅返回背景图像；用于只显示切片或自定义几何的场景。
    Disabled,
}

/// 等值面叠加参数。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct IsosurfaceOverlay {
    /// 等值面标量阈值。
    pub level: f64,
    /// 等值面基础颜色。
    pub color: Color,
}

impl IsosurfaceOverlay {
    /// 构造等值面叠加；阈值必须有限。
    pub fn new(level: f64, color: Color) -> Result<Self, DataError> {
        if !level.is_finite() {
            return Err(DataError::new("isosurface level must be finite"));
        }
        Ok(Self { level, color })
    }
}

/// 直接体渲染配置。
#[derive(Debug, Clone, PartialEq)]
pub struct VolumeRenderOptions {
    /// 渲染模式，默认 [`VolumeRenderMode::Composite`]。
    pub mode: VolumeRenderMode,
    /// 标量到颜色的传递函数。
    pub transfer: TransferFunction,
    /// 显式数据值域；`None` 时使用体数据的有限最小/最大值。
    pub value_range: Option<(f64, f64)>,
    /// 世界空间步长；`None` 时取最小网格间距的一半。
    pub step: Option<f64>,
    /// 是否启用体梯度光照。
    pub lighting: Option<Lighting>,
    /// 可选等值面叠加。
    pub isosurface: Option<IsosurfaceOverlay>,
    /// 可选半空间裁剪平面（保留 `signed_distance >= 0` 的一侧）。
    pub clip: Option<ClipPlane>,
    /// 背景直通 RGBA8 颜色。
    pub background: Color,
}
impl Default for VolumeRenderOptions {
    fn default() -> Self {
        Self {
            mode: VolumeRenderMode::Composite,
            transfer: TransferFunction::from_color_map(&ColorMap::viridis(), 200),
            value_range: None,
            step: None,
            lighting: None,
            isosurface: None,
            clip: None,
            background: [0, 0, 0, 255],
        }
    }
}
impl VolumeRenderOptions {
    /// 用给定传递函数构造默认配置。
    pub fn new(transfer: TransferFunction) -> Self {
        Self {
            transfer,
            ..Self::default()
        }
    }
    /// 设置渲染模式。
    pub fn with_mode(mut self, mode: VolumeRenderMode) -> Self {
        self.mode = mode;
        self
    }
    /// 设置显式数据值域；要求有限且 `min < max`。
    pub fn with_range(mut self, min: f64, max: f64) -> Result<Self, DataError> {
        validate_range(min, max)?;
        self.value_range = Some((min, max));
        Ok(self)
    }
    /// 设置世界空间采样步长；要求有限正数。
    pub fn with_step(mut self, step: f64) -> Result<Self, DataError> {
        if !step.is_finite() || step <= 0.0 {
            return Err(DataError::new(
                "volume render step must be finite and positive",
            ));
        }
        self.step = Some(step);
        Ok(self)
    }
    /// 启用体梯度光照。
    pub fn with_lighting(mut self, lighting: Lighting) -> Self {
        self.lighting = Some(lighting);
        self
    }

    /// 叠加一个等值面。
    pub fn with_isosurface(mut self, isosurface: IsosurfaceOverlay) -> Self {
        self.isosurface = Some(isosurface);
        self
    }

    /// 设置半空间裁剪平面。
    pub fn with_clip(mut self, clip: ClipPlane) -> Self {
        self.clip = Some(clip);
        self
    }

    /// 设置背景色。
    pub fn with_background(mut self, background: Color) -> Self {
        self.background = background;
        self
    }
}

impl Volume {
    /// 用直接体渲染生成图像。
    pub fn render_dvr(
        &self,
        width: u16,
        height: u16,
        camera: &Camera,
        options: &VolumeRenderOptions,
    ) -> Result<Image, DataError> {
        if width == 0 || height == 0 {
            return Err(DataError::new("volume render needs a non-empty viewport"));
        }
        self.validate()?;
        if options.mode == VolumeRenderMode::Disabled {
            return Image::new(width, height, options.background)
                .map_err(|error| DataError::new(format!("cannot allocate volume image: {error}")));
        }
        let (low, high) = resolve_range(self, options.value_range)?;
        let reference_step = self.spacing.iter().copied().fold(f64::INFINITY, f64::min) * 0.5;
        let step = options.step.unwrap_or(reference_step);
        if !step.is_finite() || step <= 0.0 {
            return Err(DataError::new(
                "volume render step must be finite and positive",
            ));
        }
        let isosurface = validate_isosurface(options.isosurface)?;
        let shading = options.lighting.map(ShadeLight::new).transpose()?;
        let basis = CameraBasis::new(camera)?;
        let bounds = self.bounds();
        let diagonal = (bounds[1] - bounds[0]).length();
        let max_steps = (diagonal / step).ceil().max(1.0) + 1.0;
        if max_steps > 8192.0 {
            return Err(DataError::new(
                "volume render needs more than 8192 steps; increase step",
            ));
        }
        let max_steps = max_steps as usize;
        let mut image = Image::new(width, height, options.background)
            .map_err(|error| DataError::new(format!("cannot allocate volume image: {error}")))?;
        let aspect = f64::from(width) / f64::from(height);
        for py in 0..height {
            for px in 0..width {
                let ndc_x = (2.0 * (f64::from(px) + 0.5) / f64::from(width)) - 1.0;
                let ndc_y = 1.0 - (2.0 * (f64::from(py) + 0.5) / f64::from(height));
                let ray = basis.ray(ndc_x, ndc_y, aspect);
                if let Some((t0, t1)) = intersect_aabb(&ray, bounds) {
                    let color = trace_pixel(
                        self,
                        &ray,
                        t0,
                        t1,
                        &TraceContext {
                            options,
                            low,
                            high,
                            step,
                            opacity_scale: step / reference_step,
                            max_steps,
                            isosurface,
                            shading,
                        },
                    );
                    let offset = 4 * (usize::from(py) * usize::from(width) + usize::from(px));
                    image.rgba[offset..offset + 4].copy_from_slice(&color);
                }
            }
        }
        Ok(image)
    }
}

fn validate_range(min: f64, max: f64) -> Result<(), DataError> {
    if !min.is_finite() || !max.is_finite() || min >= max {
        return Err(DataError::new(
            "volume value range must be finite with min < max",
        ));
    }
    Ok(())
}

fn validate_isosurface(
    isosurface: Option<IsosurfaceOverlay>,
) -> Result<Option<IsosurfaceOverlay>, DataError> {
    match isosurface {
        Some(value) => Ok(Some(IsosurfaceOverlay::new(value.level, value.color)?)),
        None => Ok(None),
    }
}

fn resolve_range(volume: &Volume, requested: Option<(f64, f64)>) -> Result<(f64, f64), DataError> {
    if let Some((min, max)) = requested {
        validate_range(min, max)?;
        return Ok((min, max));
    }
    let mut low = f64::INFINITY;
    let mut high = f64::NEG_INFINITY;
    for &value in &volume.values {
        low = low.min(value);
        high = high.max(value);
    }
    if !low.is_finite() || !high.is_finite() {
        return Err(DataError::new("volume has no finite scalar data"));
    }
    if high <= low {
        let pad = if low == 0.0 {
            1.0
        } else {
            (low.abs() * 0.1).max(0.5)
        };
        return Ok((low - pad, high + pad));
    }
    Ok((low, high))
}

struct TraceContext<'a> {
    options: &'a VolumeRenderOptions,
    low: f64,
    high: f64,
    step: f64,
    opacity_scale: f64,
    max_steps: usize,
    isosurface: Option<IsosurfaceOverlay>,
    shading: Option<ShadeLight>,
}

fn trace_pixel(volume: &Volume, ray: &Ray, t0: f64, t1: f64, context: &TraceContext<'_>) -> Color {
    let bg = context.options.background;
    let bg_alpha = f64::from(bg[3]) / 255.0;
    let bg_rgb = [
        f64::from(bg[0]) / 255.0 * bg_alpha,
        f64::from(bg[1]) / 255.0 * bg_alpha,
        f64::from(bg[2]) / 255.0 * bg_alpha,
    ];
    if t1 <= t0 {
        return bg;
    }
    let mut accumulated = [0.0_f64; 4];
    let mut max_scalar = f64::NEG_INFINITY;
    let mut isosurface_color = None;
    let mut previous_t = t0;
    let mut previous_value = sample_volume(volume, ray.at(t0));
    for step_index in 0..context.max_steps {
        let t = (t0 + context.step * step_index as f64).min(t1);
        let point = ray.at(t);
        let value = sample_volume(volume, point);
        let visible = context
            .options
            .clip
            .is_none_or(|plane| plane.signed_distance(point.to_array()) >= 0.0);
        if let Some(isosurface) = context.isosurface
            && crosses(previous_value, value, isosurface.level)
            && t > t0
        {
            let hit_t =
                refine_crossing(volume, ray, previous_t, t, previous_value, isosurface.level);
            let hit_point = ray.at(hit_t);
            let hit_visible = context
                .options
                .clip
                .is_none_or(|plane| plane.signed_distance(hit_point.to_array()) >= 0.0);
            if hit_visible {
                let normal = volume_gradient(volume, hit_point);
                let color = shade_color(isosurface.color, normal, context.shading.as_ref());
                isosurface_color = Some(color);
                if context.options.mode == VolumeRenderMode::Composite && visible {
                    let normalized = normalize(value, context.low, context.high);
                    integrate_sample(
                        &mut accumulated,
                        color_at(volume, point, context, normalized),
                        context.opacity_scale,
                    );
                }
                break;
            }
        }
        if visible {
            let normalized = normalize(value, context.low, context.high);
            if context.options.mode == VolumeRenderMode::Composite {
                integrate_sample(
                    &mut accumulated,
                    color_at(volume, point, context, normalized),
                    context.opacity_scale,
                );
                if accumulated[3] >= 0.999 {
                    break;
                }
            } else if normalized > max_scalar {
                max_scalar = normalized;
            }
        }
        previous_t = t;
        previous_value = value;
        if t >= t1 {
            break;
        }
    }
    if context.options.mode == VolumeRenderMode::MaxIntensity {
        if let Some(color) = isosurface_color {
            return composite_over_background(color, bg);
        }
        let color = if max_scalar.is_finite() {
            context.options.transfer.sample(max_scalar)
        } else {
            [0, 0, 0, 0]
        };
        return composite_over_background(color, bg);
    }
    if let Some(color) = isosurface_color {
        composite_surface(&mut accumulated, color);
    }
    let alpha = accumulated[3];
    let keep = 1.0 - alpha;
    let mut out = [0_u8; 4];
    for channel in 0..3 {
        let value = accumulated[channel] + keep * bg_rgb[channel];
        out[channel] = (value * 255.0).round().clamp(0.0, 255.0) as u8;
    }
    let out_alpha = alpha + keep * bg_alpha;
    out[3] = (out_alpha * 255.0).round().clamp(0.0, 255.0) as u8;
    out
}

fn color_at(volume: &Volume, point: Vec3, context: &TraceContext<'_>, normalized: f64) -> Color {
    let color = context.options.transfer.sample(normalized);
    match context.shading.as_ref() {
        Some(shading) => shade_color(color, volume_gradient(volume, point), Some(shading)),
        None => color,
    }
}

fn integrate_sample(accumulated: &mut [f64; 4], color: Color, opacity_scale: f64) {
    let alpha = f64::from(color[3]) / 255.0;
    if alpha <= 0.0 {
        return;
    }
    let alpha = if (opacity_scale - 1.0).abs() <= 1e-12 {
        alpha
    } else {
        1.0 - (1.0 - alpha).powf(opacity_scale)
    };
    let weight = (1.0 - accumulated[3]) * alpha;
    for channel in 0..3 {
        accumulated[channel] += weight * f64::from(color[channel]) / 255.0;
    }
    accumulated[3] += weight;
}

fn composite_surface(accumulated: &mut [f64; 4], color: Color) {
    let alpha = f64::from(color[3]) / 255.0;
    for channel in 0..3 {
        accumulated[channel] =
            f64::from(color[channel]) / 255.0 * alpha + (1.0 - alpha) * accumulated[channel];
    }
    accumulated[3] = alpha + (1.0 - alpha) * accumulated[3];
}

fn composite_over_background(color: Color, background: Color) -> Color {
    let mut out = [0_u8; 4];
    let alpha = f64::from(color[3]) / 255.0;
    let keep = 1.0 - alpha;
    let bg_alpha = f64::from(background[3]) / 255.0;
    for channel in 0..3 {
        let source = f64::from(color[channel]) / 255.0 * alpha;
        let under = f64::from(background[channel]) / 255.0 * bg_alpha * keep;
        out[channel] = ((source + under) * 255.0).round().clamp(0.0, 255.0) as u8;
    }
    let out_alpha = alpha + keep * bg_alpha;
    out[3] = (out_alpha * 255.0).round().clamp(0.0, 255.0) as u8;
    out
}

fn shade_color(color: Color, normal: Vec3, shading: Option<&ShadeLight>) -> Color {
    let Some(shading) = shading else {
        return color;
    };
    let factor = shading.factor(normal);
    let convert =
        |channel: u8| -> u8 { (f64::from(channel) * factor).round().clamp(0.0, 255.0) as u8 };
    [
        convert(color[0]),
        convert(color[1]),
        convert(color[2]),
        color[3],
    ]
}

#[derive(Clone, Copy)]
struct ShadeLight {
    direction: Vec3,
    ambient: f64,
    diffuse: f64,
    two_sided: bool,
}

impl ShadeLight {
    fn new(lighting: Lighting) -> Result<Self, DataError> {
        if !lighting.ambient.is_finite()
            || !lighting.diffuse.is_finite()
            || lighting.ambient < 0.0
            || lighting.diffuse < 0.0
        {
            return Err(DataError::new(
                "lighting ambient/diffuse must be finite and non-negative",
            ));
        }
        let direction = Vec3::from_array(lighting.direction)
            .normalized()
            .filter(|value| value.is_finite())
            .ok_or_else(|| DataError::new("lighting direction must be finite and non-zero"))?;
        Ok(Self {
            direction,
            ambient: lighting.ambient,
            diffuse: lighting.diffuse,
            two_sided: lighting.two_sided,
        })
    }

    fn factor(&self, normal: Vec3) -> f64 {
        let facing = if self.two_sided {
            normal.dot(self.direction).abs()
        } else {
            normal.dot(self.direction).max(0.0)
        };
        (self.ambient + self.diffuse * facing).clamp(0.0, 4.0)
    }
}

struct CameraBasis {
    eye: Vec3,
    right: Vec3,
    up: Vec3,
    forward: Vec3,
    projection: Projection,
}

impl CameraBasis {
    fn new(camera: &Camera) -> Result<Self, DataError> {
        let eye = camera.eye();
        let forward = (camera.target() - eye)
            .normalized()
            .filter(|value| value.is_finite())
            .ok_or_else(|| DataError::new("camera has degenerate view direction"))?;
        let right = forward
            .cross(camera.up())
            .normalized()
            .filter(|value| value.is_finite())
            .ok_or_else(|| DataError::new("camera has degenerate up direction"))?;
        let up = right.cross(forward);
        Ok(Self {
            eye,
            right,
            up,
            forward,
            projection: camera.projection(),
        })
    }

    fn ray(&self, ndc_x: f64, ndc_y: f64, aspect: f64) -> Ray {
        let near = self.projection.near();
        let max_t = self.projection.far() - near;
        match self.projection {
            Projection::Orthographic { half_height, .. } => {
                let x = ndc_x * half_height * aspect;
                let y = ndc_y * half_height;
                Ray {
                    origin: self.eye + self.right * x + self.up * y + self.forward * near,
                    direction: self.forward,
                    max_t,
                }
            }
            Projection::Perspective { fov_y_deg, .. } => {
                let focal = 1.0 / (fov_y_deg.to_radians() * 0.5).tan();
                let direction = (self.forward
                    + self.right * (ndc_x * aspect / focal)
                    + self.up * (ndc_y / focal))
                    .normalized()
                    .unwrap_or(self.forward);
                Ray {
                    origin: self.eye + direction * near,
                    direction,
                    max_t,
                }
            }
        }
    }
}

struct Ray {
    origin: Vec3,
    direction: Vec3,
    max_t: f64,
}

impl Ray {
    fn at(&self, t: f64) -> Vec3 {
        self.origin + self.direction * t
    }
}

fn intersect_aabb(ray: &Ray, bounds: [Vec3; 2]) -> Option<(f64, f64)> {
    let mut t_min = 0.0_f64;
    let mut t_max = f64::INFINITY;
    let origin = ray.origin.to_array();
    let direction = ray.direction.to_array();
    let min = bounds[0].to_array();
    let max = bounds[1].to_array();
    for axis in 0..3 {
        let d = direction[axis];
        if d.abs() <= 1e-15 {
            if origin[axis] < min[axis] || origin[axis] > max[axis] {
                return None;
            }
            continue;
        }
        let mut enter = (min[axis] - origin[axis]) / d;
        let mut exit = (max[axis] - origin[axis]) / d;
        if enter > exit {
            std::mem::swap(&mut enter, &mut exit);
        }
        t_min = t_min.max(enter);
        t_max = t_max.min(exit);
        if t_min > t_max {
            return None;
        }
    }
    let t_min = t_min.max(0.0);
    let t_max = t_max.min(ray.max_t);
    (t_max >= t_min).then_some((t_min, t_max))
}

fn sample_volume(volume: &Volume, point: Vec3) -> f64 {
    let mut grid = [0.0_f64; 3];
    for axis in 0..3 {
        grid[axis] = ((point.to_array()[axis] - volume.origin[axis]) / volume.spacing[axis])
            .clamp(0.0, (volume.dims[axis] - 1) as f64);
    }
    let mut base = [0_usize; 3];
    let mut fraction = [0.0_f64; 3];
    for axis in 0..3 {
        base[axis] = grid[axis].floor() as usize;
        fraction[axis] = grid[axis] - base[axis] as f64;
    }
    let nx = volume.dims[0];
    let ny = volume.dims[1];
    let nz = volume.dims[2];
    let x0 = base[0].min(nx - 1);
    let y0 = base[1].min(ny - 1);
    let z0 = base[2].min(nz - 1);
    let x1 = (x0 + 1).min(nx - 1);
    let y1 = (y0 + 1).min(ny - 1);
    let z1 = (z0 + 1).min(nz - 1);
    let at = |x: usize, y: usize, z: usize| volume.values[z * ny * nx + y * nx + x];
    let c00 = lerp_f64(at(x0, y0, z0), at(x1, y0, z0), fraction[0]);
    let c10 = lerp_f64(at(x0, y1, z0), at(x1, y1, z0), fraction[0]);
    let c01 = lerp_f64(at(x0, y0, z1), at(x1, y0, z1), fraction[0]);
    let c11 = lerp_f64(at(x0, y1, z1), at(x1, y1, z1), fraction[0]);
    let c0 = lerp_f64(c00, c10, fraction[1]);
    let c1 = lerp_f64(c01, c11, fraction[1]);
    lerp_f64(c0, c1, fraction[2])
}

fn volume_gradient(volume: &Volume, point: Vec3) -> Vec3 {
    let p = point.to_array();
    let mut gradient = [0.0_f64; 3];
    for axis in 0..3 {
        let delta = volume.spacing[axis] * 0.5;
        let mut plus = p;
        let mut minus = p;
        plus[axis] += delta;
        minus[axis] -= delta;
        gradient[axis] = (sample_volume(volume, Vec3::from_array(plus))
            - sample_volume(volume, Vec3::from_array(minus)))
            / (2.0 * delta);
    }
    Vec3::from_array(gradient)
        .normalized()
        .unwrap_or(Vec3::new(0.0, 0.0, 1.0))
}

fn crosses(a: f64, b: f64, level: f64) -> bool {
    (a - level) * (b - level) <= 0.0
}

fn refine_crossing(
    volume: &Volume,
    ray: &Ray,
    lower: f64,
    upper: f64,
    lower_value: f64,
    level: f64,
) -> f64 {
    let mut a = lower;
    let mut b = upper;
    let mut fa = lower_value - level;
    for _ in 0..12 {
        let mid = (a + b) * 0.5;
        let fm = sample_volume(volume, ray.at(mid)) - level;
        if fm.abs() < 1e-9 {
            return mid;
        }
        if fa * fm >= 0.0 {
            a = mid;
            fa = fm;
        } else {
            b = mid;
        }
    }
    (a + b) * 0.5
}

fn normalize(value: f64, low: f64, high: f64) -> f64 {
    ((value - low) / (high - low)).clamp(0.0, 1.0)
}

fn lerp_f64(a: f64, b: f64, t: f64) -> f64 {
    a + (b - a) * t
}

fn lerp_u8(a: u8, b: u8, t: f64) -> u8 {
    (f64::from(a) + (f64::from(b) - f64::from(a)) * t)
        .round()
        .clamp(0.0, 255.0) as u8
}

trait VolumeBounds {
    fn bounds(&self) -> [Vec3; 2];
}

impl VolumeBounds for Volume {
    fn bounds(&self) -> [Vec3; 2] {
        [
            Vec3::from_array(self.origin),
            Vec3::new(
                self.origin[0] + self.spacing[0] * (self.dims[0] - 1) as f64,
                self.origin[1] + self.spacing[1] * (self.dims[1] - 1) as f64,
                self.origin[2] + self.spacing[2] * (self.dims[2] - 1) as f64,
            ),
        ]
    }
}
