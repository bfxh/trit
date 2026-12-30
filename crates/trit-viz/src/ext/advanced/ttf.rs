use std::cell::RefCell;
use std::collections::HashMap;
use std::fs;
use std::path::Path;

use crate::ext::DataError;

/// 一个光栅化后的字形位图，覆盖率为 0..=255。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct GlyphBitmap {
    /// 位图宽度（像素）。
    pub width: u16,
    /// 位图高度（像素）。
    pub height: u16,
    /// 位图左上角相对排版笔位置的横向偏移（像素）。
    pub x_offset: i32,
    /// 位图左上角相对基线的纵向偏移（像素，向下为正）。
    pub y_offset: i32,
    /// 行主序覆盖率，长度为 `width × height`。
    pub coverage: Vec<u8>,
}

/// 解析后的 TrueType 字体；支持 `glyf` 轮廓、`cmap` format 4/12 与复合字形。
#[derive(Debug)]
pub struct Font {
    data: Vec<u8>,
    units_per_em: u16,
    ascender: i32,
    descender: i32,
    num_glyphs: u16,
    loca: Vec<u32>,
    glyf_offset: usize,
    glyf_length: usize,
    advances: Vec<u16>,
    cmap: Cmap,
    cache: RefCell<HashMap<(u16, u16), Option<GlyphBitmap>>>,
}

impl Font {
    /// 从 TrueType 文件读取字体。
    pub fn load(path: impl AsRef<Path>) -> Result<Self, DataError> {
        let path = path.as_ref();
        let bytes = fs::read(path)
            .map_err(|error| DataError::new(format!("cannot read {}: {error}", path.display())))?;
        Self::parse(&bytes)
    }

    /// 从字节解析 TrueType 字体；不支持 CFF/OTTO 与字体集合。
    pub fn parse(bytes: &[u8]) -> Result<Self, DataError> {
        let mut data = Vec::new();
        data.try_reserve_exact(bytes.len())
            .map_err(|_| DataError::new("font is too large"))?;
        data.extend_from_slice(bytes);
        let version = be_u32(&data, 0)?;
        if version != 0x0001_0000 && version != 0x7472_7565 {
            return Err(DataError::new(
                "only TrueType glyf fonts are supported (not CFF/OTTO)",
            ));
        }
        let count = usize::from(be_u16(&data, 4)?);
        let mut tables: HashMap<[u8; 4], (usize, usize)> = HashMap::new();
        for index in 0..count {
            let record = 12 + index * 16;
            let tag = data
                .get(record..record + 4)
                .ok_or_else(|| DataError::new("truncated font table directory"))?;
            let tag = [tag[0], tag[1], tag[2], tag[3]];
            let offset = be_u32(&data, record + 8)? as usize;
            let length = be_u32(&data, record + 12)? as usize;
            let end = offset
                .checked_add(length)
                .ok_or_else(|| DataError::new("font table offset overflow"))?;
            if end > data.len() {
                return Err(DataError::new("font table extends past end of file"));
            }
            tables.insert(tag, (offset, length));
        }
        let table = |tag: &[u8; 4]| -> Result<(usize, usize), DataError> {
            tables
                .get(tag)
                .copied()
                .ok_or_else(|| DataError::new(format!("font is missing table {:?}", tag)))
        };
        let (head, head_len) = table(b"head")?;
        if head_len < 54 {
            return Err(DataError::new("font head table is truncated"));
        }
        let units_per_em = be_u16(&data, head + 18)?;
        if units_per_em == 0 {
            return Err(DataError::new("font unitsPerEm must be positive"));
        }
        let index_to_loc = be_i16(&data, head + 50)?;
        if index_to_loc != 0 && index_to_loc != 1 {
            return Err(DataError::new("font indexToLocFormat must be 0 or 1"));
        }
        let (maxp, maxp_len) = table(b"maxp")?;
        if maxp_len < 6 {
            return Err(DataError::new("font maxp table is truncated"));
        }
        let num_glyphs = be_u16(&data, maxp + 4)?;
        let (hhea, hhea_len) = table(b"hhea")?;
        if hhea_len < 36 {
            return Err(DataError::new("font hhea table is truncated"));
        }
        let ascender = i32::from(be_i16(&data, hhea + 4)?);
        let descender = i32::from(be_i16(&data, hhea + 6)?);
        let num_hmetrics = usize::from(be_u16(&data, hhea + 34)?);
        if num_hmetrics == 0 || num_hmetrics > usize::from(num_glyphs) {
            return Err(DataError::new("font numberOfHMetrics is invalid"));
        }
        let (hmtx, hmtx_len) = table(b"hmtx")?;
        let needed = num_hmetrics * 4 + (usize::from(num_glyphs) - num_hmetrics) * 2;
        if hmtx_len < num_hmetrics * 4 {
            return Err(DataError::new("font hmtx table is truncated"));
        }
        let _ = needed;
        let mut advances = Vec::with_capacity(usize::from(num_glyphs));
        for index in 0..num_hmetrics {
            advances.push(be_u16(&data, hmtx + index * 4)?);
        }
        let last_advance = *advances
            .last()
            .ok_or_else(|| DataError::new("font hmtx has no metrics"))?;
        advances.resize(usize::from(num_glyphs), last_advance);
        let (loca_offset, loca_len) = table(b"loca")?;
        let entry_size = if index_to_loc == 0 { 2 } else { 4 };
        if loca_len < (usize::from(num_glyphs) + 1) * entry_size {
            return Err(DataError::new("font loca table is truncated"));
        }
        let mut loca = Vec::with_capacity(usize::from(num_glyphs) + 1);
        for index in 0..=usize::from(num_glyphs) {
            let offset = if index_to_loc == 0 {
                usize::from(be_u16(&data, loca_offset + index * 2)?) * 2
            } else {
                be_u32(&data, loca_offset + index * 4)? as usize
            };
            loca.push(u32::try_from(offset).map_err(|_| DataError::new("font is too large"))?);
        }
        let (glyf_offset, glyf_length) = table(b"glyf")?;
        if loca.last().copied().unwrap_or(0) as usize > glyf_length {
            return Err(DataError::new("font loca exceeds glyf table"));
        }
        let cmap = parse_cmap(&data, table(b"cmap")?)?;
        Ok(Self {
            data,
            units_per_em,
            ascender,
            descender,
            num_glyphs,
            loca,
            glyf_offset,
            glyf_length,
            advances,
            cmap,
            cache: RefCell::new(HashMap::new()),
        })
    }

    /// 字体的 em 方块大小（字体单位）。
    pub fn units_per_em(&self) -> u16 {
        self.units_per_em
    }

    /// 字体是否包含该字符的映射。
    pub fn has_glyph(&self, ch: char) -> bool {
        self.glyph_id(ch).is_some_and(|id| id != 0)
    }

    /// 字符映射到的字形编号；不存在时返回 `None`。
    pub fn glyph_id(&self, ch: char) -> Option<u16> {
        let id = self.cmap.lookup(&self.data, u32::from(ch))?;
        (id < self.num_glyphs && id != 0).then_some(id)
    }

    /// 字符在指定像素字号下的排版步进（像素）。
    pub fn advance(&self, ch: char, size_px: u16) -> i32 {
        let Some(id) = self.glyph_id(ch) else {
            return 0;
        };
        let units = i32::from(self.advances[id as usize]);
        scale_round(units, size_px, self.units_per_em)
    }

    /// 行高（像素），由 ascender - descender 换算，至少为 1。
    pub fn line_height(&self, size_px: u16) -> i32 {
        let units = (self.ascender - self.descender).max(1);
        scale_round(units, size_px, self.units_per_em).max(1)
    }

    /// 基线到行顶的距离（像素），由 ascender 换算。
    pub fn ascent(&self, size_px: u16) -> i32 {
        scale_round(self.ascender, size_px, self.units_per_em)
    }

    /// 把字符光栅化成覆盖率位图；空白或缺失字符返回 `None`。
    pub fn glyph_bitmap(&self, ch: char, size_px: u16) -> Option<GlyphBitmap> {
        let id = self.glyph_id(ch)?;
        if size_px == 0 {
            return None;
        }
        let key = (id, size_px);
        if let Some(cached) = self.cache.borrow().get(&key) {
            return cached.clone();
        }
        let bitmap = self.rasterize_glyph(id, size_px).ok().flatten();
        self.cache.borrow_mut().insert(key, bitmap.clone());
        bitmap
    }

    fn rasterize_glyph(&self, id: u16, size_px: u16) -> Result<Option<GlyphBitmap>, DataError> {
        let contours = self.glyph_outline(id, 0)?;
        if contours.is_empty() {
            return Ok(None);
        }
        let scale = f64::from(size_px) / f64::from(self.units_per_em);
        let mut polygons: Vec<Vec<(f64, f64)>> = Vec::new();
        let mut min_x = f64::INFINITY;
        let mut min_y = f64::INFINITY;
        let mut max_x = f64::NEG_INFINITY;
        let mut max_y = f64::NEG_INFINITY;
        for contour in &contours {
            let mut polygon = flatten_contour(contour, scale);
            for point in &polygon {
                min_x = min_x.min(point.0);
                max_x = max_x.max(point.0);
                min_y = min_y.min(point.1);
                max_y = max_y.max(point.1);
            }
            polygon.shrink_to_fit();
            polygons.push(polygon);
        }
        if !min_x.is_finite() || !min_y.is_finite() || max_x <= min_x || max_y <= min_y {
            return Ok(None);
        }
        let x0 = min_x.floor() as i32;
        let y0 = min_y.floor() as i32;
        let x1 = max_x.ceil() as i32;
        let y1 = max_y.ceil() as i32;
        let width = (x1 - x0).clamp(0, 4096) as u16;
        let height = (y1 - y0).clamp(0, 4096) as u16;
        if width == 0 || height == 0 {
            return Ok(None);
        }
        let mut edges = Vec::new();
        for polygon in &polygons {
            if polygon.len() < 3 {
                continue;
            }
            for index in 0..polygon.len() {
                let a = polygon[index];
                let b = polygon[(index + 1) % polygon.len()];
                if (a.1 - b.1).abs() > f64::EPSILON {
                    edges.push((a.0, a.1, b.0, b.1));
                }
            }
        }
        if edges.is_empty() {
            return Ok(None);
        }
        const SAMPLES: u32 = 4;
        let mut coverage = vec![0_u8; usize::from(width) * usize::from(height)];
        for py in 0..usize::from(height) {
            for px in 0..usize::from(width) {
                let mut inside = 0_u32;
                for sy in 0..SAMPLES {
                    let y = f64::from(y0 + py as i32) + (f64::from(sy) + 0.5) / f64::from(SAMPLES);
                    for sx in 0..SAMPLES {
                        let x =
                            f64::from(x0 + px as i32) + (f64::from(sx) + 0.5) / f64::from(SAMPLES);
                        let mut winding = 0_i32;
                        for &(ax, ay, bx, by) in &edges {
                            if ay <= y {
                                if by > y && (bx - ax) * (y - ay) - (x - ax) * (by - ay) > 0.0 {
                                    winding += 1;
                                }
                            } else if by <= y && (bx - ax) * (y - ay) - (x - ax) * (by - ay) < 0.0 {
                                winding -= 1;
                            }
                        }
                        if winding != 0 {
                            inside += 1;
                        }
                    }
                }
                coverage[py * usize::from(width) + px] =
                    ((inside * 255 + SAMPLES * SAMPLES / 2) / (SAMPLES * SAMPLES)) as u8;
            }
        }
        if coverage.iter().all(|&value| value == 0) {
            return Ok(None);
        }
        Ok(Some(GlyphBitmap {
            width,
            height,
            x_offset: x0,
            y_offset: y0,
            coverage,
        }))
    }

    pub(crate) fn glyph_outline(&self, gid: u16, depth: u8) -> Result<Vec<Contour>, DataError> {
        if depth > 8 {
            return Err(DataError::new("composite glyph nesting is too deep"));
        }
        let index = usize::from(gid);
        let Some((&start, &end)) = self.loca.get(index).zip(self.loca.get(index + 1)) else {
            return Ok(Vec::new());
        };
        let start = start as usize;
        let end = end as usize;
        if end <= start {
            return Ok(Vec::new());
        }
        if end > self.glyf_length || end - start < 10 {
            return Err(DataError::new("font glyph record is truncated"));
        }
        let offset = self.glyf_offset + start;
        let limit = self.glyf_offset + end;
        let contours = be_i16(&self.data, offset)?;
        if contours >= 0 {
            return self.simple_glyph(offset, limit, contours as usize);
        }
        self.composite_glyph(offset + 10, limit, depth)
    }

    fn simple_glyph(
        &self,
        offset: usize,
        limit: usize,
        contour_count: usize,
    ) -> Result<Vec<Contour>, DataError> {
        let mut cursor = offset + 10;
        let end_points_offset = cursor;
        let end_points_len = contour_count
            .checked_mul(2)
            .ok_or_else(|| DataError::new("glyph contour count overflow"))?;
        if cursor + end_points_len + 2 > limit {
            return Err(DataError::new("font glyph contour table is truncated"));
        }
        let mut end_points = Vec::with_capacity(contour_count);
        let mut previous = None;
        for index in 0..contour_count {
            let point = be_u16(&self.data, end_points_offset + index * 2)? as usize;
            if previous.is_some_and(|value| point <= value) {
                return Err(DataError::new("font glyph contours are not increasing"));
            }
            previous = Some(point);
            end_points.push(point);
        }
        cursor += end_points_len;
        let point_count = end_points.last().map_or(0, |value| value.saturating_add(1));
        let instruction_len = usize::from(be_u16(&self.data, cursor)?);
        cursor += 2;
        cursor = cursor
            .checked_add(instruction_len)
            .ok_or_else(|| DataError::new("font glyph instructions overflow"))?;
        if cursor > limit {
            return Err(DataError::new("font glyph instructions are truncated"));
        }
        let mut flags = Vec::with_capacity(point_count);
        while flags.len() < point_count {
            if cursor >= limit {
                return Err(DataError::new("font glyph flags are truncated"));
            }
            let flag = self.data[cursor];
            cursor += 1;
            flags.push(flag);
            if flag & 0x08 != 0 {
                if cursor >= limit {
                    return Err(DataError::new("font glyph flag repeat is truncated"));
                }
                let repeat = usize::from(self.data[cursor]);
                cursor += 1;
                if flags.len() + repeat > point_count {
                    return Err(DataError::new("font glyph flag repeat overflows points"));
                }
                flags.extend(std::iter::repeat_n(flag, repeat));
            }
        }
        let mut x = 0_i32;
        let mut coordinates = Vec::with_capacity(point_count);
        for &flag in &flags {
            let delta = if flag & 0x02 != 0 {
                if cursor >= limit {
                    return Err(DataError::new("font glyph X coordinates are truncated"));
                }
                let value = i32::from(self.data[cursor]);
                cursor += 1;
                if flag & 0x10 != 0 { value } else { -value }
            } else if flag & 0x10 != 0 {
                0
            } else {
                if cursor + 2 > limit {
                    return Err(DataError::new("font glyph X coordinates are truncated"));
                }
                let value = i32::from(be_i16(&self.data, cursor)?);
                cursor += 2;
                value
            };
            x = x
                .checked_add(delta)
                .ok_or_else(|| DataError::new("font glyph coordinate overflow"))?;
            coordinates.push(x);
        }
        let mut y = 0_i32;
        let mut points = Vec::with_capacity(point_count);
        for (index, &flag) in flags.iter().enumerate() {
            let delta = if flag & 0x04 != 0 {
                if cursor >= limit {
                    return Err(DataError::new("font glyph Y coordinates are truncated"));
                }
                let value = i32::from(self.data[cursor]);
                cursor += 1;
                if flag & 0x20 != 0 { value } else { -value }
            } else if flag & 0x20 != 0 {
                0
            } else {
                if cursor + 2 > limit {
                    return Err(DataError::new("font glyph Y coordinates are truncated"));
                }
                let value = i32::from(be_i16(&self.data, cursor)?);
                cursor += 2;
                value
            };
            y = y
                .checked_add(delta)
                .ok_or_else(|| DataError::new("font glyph coordinate overflow"))?;
            points.push(Point {
                x: f64::from(coordinates[index]),
                y: f64::from(y),
                on_curve: flag & 0x01 != 0,
            });
        }
        let mut contours = Vec::with_capacity(contour_count);
        let mut start = 0;
        for end in end_points {
            if end >= points.len() {
                return Err(DataError::new("font glyph contour index out of range"));
            }
            contours.push(Contour {
                points: points[start..=end].to_vec(),
            });
            start = end + 1;
        }
        Ok(contours)
    }

    fn composite_glyph(
        &self,
        mut cursor: usize,
        limit: usize,
        depth: u8,
    ) -> Result<Vec<Contour>, DataError> {
        let mut result = Vec::new();
        loop {
            if cursor + 4 > limit {
                return Err(DataError::new("font composite glyph is truncated"));
            }
            let flags = be_u16(&self.data, cursor)?;
            let component = be_u16(&self.data, cursor + 2)?;
            cursor += 4;
            let (dx, dy) = if flags & 0x0001 != 0 {
                if cursor + 4 > limit {
                    return Err(DataError::new("font composite args are truncated"));
                }
                let a = be_i16(&self.data, cursor)?;
                let b = be_i16(&self.data, cursor + 2)?;
                cursor += 4;
                (f64::from(a), f64::from(b))
            } else {
                if cursor + 2 > limit {
                    return Err(DataError::new("font composite args are truncated"));
                }
                let a = i8::from_be_bytes([self.data[cursor]]);
                let b = i8::from_be_bytes([self.data[cursor + 1]]);
                cursor += 2;
                (f64::from(a), f64::from(b))
            };
            let mut matrix = [1.0_f64, 0.0, 0.0, 1.0];
            if flags & 0x0008 != 0 {
                let a = read_f2dot14(&self.data, &mut cursor, limit)?;
                matrix = [a, 0.0, 0.0, a];
            } else if flags & 0x0040 != 0 {
                let a = read_f2dot14(&self.data, &mut cursor, limit)?;
                let d = read_f2dot14(&self.data, &mut cursor, limit)?;
                matrix = [a, 0.0, 0.0, d];
            } else if flags & 0x0080 != 0 {
                let a = read_f2dot14(&self.data, &mut cursor, limit)?;
                let b = read_f2dot14(&self.data, &mut cursor, limit)?;
                let c = read_f2dot14(&self.data, &mut cursor, limit)?;
                let d = read_f2dot14(&self.data, &mut cursor, limit)?;
                matrix = [a, b, c, d];
            }
            let mut contours = self.glyph_outline(component, depth + 1)?;
            for contour in &mut contours {
                for point in &mut contour.points {
                    let x = point.x;
                    let y = point.y;
                    point.x = matrix[0] * x + matrix[1] * y + dx;
                    point.y = matrix[2] * x + matrix[3] * y + dy;
                }
            }
            result.append(&mut contours);
            if flags & 0x0020 == 0 {
                break;
            }
        }
        Ok(result)
    }
}

#[derive(Debug, Clone)]
struct Point {
    x: f64,
    y: f64,
    on_curve: bool,
}

#[derive(Debug, Clone)]
pub(crate) struct Contour {
    points: Vec<Point>,
}

pub(crate) fn flatten_contour(contour: &Contour, scale: f64) -> Vec<(f64, f64)> {
    let points = &contour.points;
    if points.is_empty() {
        return Vec::new();
    }
    let mut cyclic: Vec<(f64, f64, bool)> = Vec::with_capacity(points.len() + 1);
    if let Some(start) = points.iter().position(|point| point.on_curve) {
        for offset in 0..points.len() {
            let point = &points[(start + offset) % points.len()];
            cyclic.push((point.x * scale, -point.y * scale, point.on_curve));
        }
    } else {
        let first = &points[0];
        let last = &points[points.len() - 1];
        cyclic.push((
            (first.x + last.x) * 0.5 * scale,
            -(first.y + last.y) * 0.5 * scale,
            true,
        ));
        for point in points {
            cyclic.push((point.x * scale, -point.y * scale, false));
        }
    }
    if cyclic.len() < 2 {
        return Vec::new();
    }
    let mut polygon = vec![(cyclic[0].0, cyclic[0].1)];
    let mut current = (cyclic[0].0, cyclic[0].1);
    let mut index = 1;
    while index < cyclic.len() {
        let point = cyclic[index];
        if point.2 {
            polygon.push((point.0, point.1));
            current = (point.0, point.1);
            index += 1;
        } else {
            let next = if index + 1 < cyclic.len() {
                cyclic[index + 1]
            } else {
                cyclic[0]
            };
            let end = if next.2 {
                (next.0, next.1)
            } else {
                ((point.0 + next.0) * 0.5, (point.1 + next.1) * 0.5)
            };
            let control = (point.0, point.1);
            for step in 1..=8 {
                let t = f64::from(step) / 8.0;
                let u = 1.0 - t;
                let x = u * u * current.0 + 2.0 * u * t * control.0 + t * t * end.0;
                let y = u * u * current.1 + 2.0 * u * t * control.1 + t * t * end.1;
                polygon.push((x, y));
            }
            current = end;
            index += if next.2 { 2 } else { 1 };
        }
    }
    if polygon.len() > 1 && polygon[0] == polygon[polygon.len() - 1] {
        polygon.pop();
    }
    polygon
}

fn scale_round(units: i32, size_px: u16, units_per_em: u16) -> i32 {
    (f64::from(units) * f64::from(size_px) / f64::from(units_per_em)).round() as i32
}

fn read_f2dot14(data: &[u8], cursor: &mut usize, limit: usize) -> Result<f64, DataError> {
    if *cursor + 2 > limit {
        return Err(DataError::new("font composite transform is truncated"));
    }
    let value = be_i16(data, *cursor)?;
    *cursor += 2;
    Ok(f64::from(value) / 16384.0)
}

#[derive(Debug)]
enum Cmap {
    Format4 { segments: Vec<Segment4> },
    Format12 { groups: Vec<(u32, u32, u32)> },
}

#[derive(Debug)]
struct Segment4 {
    start: u16,
    end: u16,
    delta: u16,
    range_offset: u16,
    range_word_offset: usize,
}

impl Cmap {
    fn lookup(&self, data: &[u8], codepoint: u32) -> Option<u16> {
        match self {
            Self::Format4 { segments } => {
                let cp = u16::try_from(codepoint).ok()?;
                let segment = segments
                    .iter()
                    .find(|segment| cp >= segment.start && cp <= segment.end)?;
                let raw = if segment.range_offset == 0 {
                    cp
                } else {
                    let offset = segment.range_word_offset
                        + usize::from(segment.range_offset)
                        + 2 * usize::from(cp - segment.start);
                    u16::from_be_bytes([*data.get(offset)?, *data.get(offset + 1)?])
                };
                if raw == 0 {
                    None
                } else {
                    Some(raw.wrapping_add(segment.delta))
                }
            }
            Self::Format12 { groups } => {
                let group = groups
                    .iter()
                    .find(|(start, end, _)| codepoint >= *start && codepoint <= *end)?;
                let glyph = group.2.checked_add(codepoint - group.0)?;
                u16::try_from(glyph).ok()
            }
        }
    }
}

fn parse_cmap(data: &[u8], table: (usize, usize)) -> Result<Cmap, DataError> {
    let (offset, length) = table;
    let limit = offset + length;
    let count = usize::from(be_u16(data, offset + 2)?);
    let mut best4 = None;
    let mut best12 = None;
    for index in 0..count {
        let record = offset + 4 + index * 8;
        if record + 8 > limit {
            return Err(DataError::new("font cmap directory is truncated"));
        }
        let platform = be_u16(data, record)?;
        let encoding = be_u16(data, record + 2)?;
        let sub_offset = be_u32(data, record + 4)? as usize;
        let sub = offset
            .checked_add(sub_offset)
            .ok_or_else(|| DataError::new("font cmap offset overflow"))?;
        if sub + 2 > limit {
            continue;
        }
        let format = be_u16(data, sub)?;
        if format == 12 {
            best12.get_or_insert(sub);
        } else if format == 4 && (platform == 3 && encoding == 1 || platform == 0) {
            best4.get_or_insert(sub);
        }
    }
    if let Some(sub) = best12 {
        let groups = be_u32(data, sub + 12)? as usize;
        let start = sub + 16;
        let end = start
            .checked_add(
                groups
                    .checked_mul(12)
                    .ok_or_else(|| DataError::new("cmap overflow"))?,
            )
            .ok_or_else(|| DataError::new("cmap overflow"))?;
        if end > limit {
            return Err(DataError::new("font cmap format 12 is truncated"));
        }
        let mut table = Vec::with_capacity(groups);
        for index in 0..groups {
            let off = start + index * 12;
            table.push((
                be_u32(data, off)?,
                be_u32(data, off + 4)?,
                be_u32(data, off + 8)?,
            ));
        }
        return Ok(Cmap::Format12 { groups: table });
    }
    let Some(sub) = best4 else {
        return Err(DataError::new("font cmap has no format 4 or 12 subtable"));
    };
    let seg_count = usize::from(be_u16(data, sub + 6)?) / 2;
    let end_codes = sub + 14;
    let start_codes = end_codes + seg_count * 2 + 2;
    let deltas = start_codes + seg_count * 2;
    let ranges = deltas + seg_count * 2;
    if ranges + seg_count * 2 > limit {
        return Err(DataError::new("font cmap format 4 is truncated"));
    }
    let mut segments = Vec::with_capacity(seg_count);
    for index in 0..seg_count {
        let range_offset = be_u16(data, ranges + index * 2)?;
        segments.push(Segment4 {
            start: be_u16(data, start_codes + index * 2)?,
            end: be_u16(data, end_codes + index * 2)?,
            delta: be_u16(data, deltas + index * 2)?,
            range_offset,
            range_word_offset: ranges + index * 2,
        });
    }
    Ok(Cmap::Format4 { segments })
}

fn be_u16(data: &[u8], offset: usize) -> Result<u16, DataError> {
    let bytes = data
        .get(offset..offset + 2)
        .ok_or_else(|| DataError::new("unexpected end of font data"))?;
    Ok(u16::from_be_bytes([bytes[0], bytes[1]]))
}

fn be_i16(data: &[u8], offset: usize) -> Result<i16, DataError> {
    Ok(be_u16(data, offset)? as i16)
}

fn be_u32(data: &[u8], offset: usize) -> Result<u32, DataError> {
    let bytes = data
        .get(offset..offset + 4)
        .ok_or_else(|| DataError::new("unexpected end of font data"))?;
    Ok(u32::from_be_bytes([bytes[0], bytes[1], bytes[2], bytes[3]]))
}
