use super::super::{Figure, PanelContent};
use super::geometry::figure_geometry;
use crate::ext::DataError;
use crate::ext::advanced::export::SvgScene;
use crate::ext::advanced::text::{TextAlign, TextStyle};
use crate::ext::advanced::ttf::Font;

impl Figure {
    /// 导出为 SVG 矢量场景。
    ///
    /// 曲线与热力图面板保持矢量并平移到网格位置；包含 `Plot3D` 面板时返回错误。
    pub fn to_svg(&self, font: &Font, style: &TextStyle) -> Result<SvgScene, DataError> {
        let geometry = figure_geometry(self, font, style)?;
        let mut scene = SvgScene::new(self.width, self.height).with_background(self.background);
        if !self.title.is_empty() {
            let center_style = TextStyle {
                align: TextAlign::Center,
                wrap_width: 0,
                ..*style
            };
            scene.add_text(
                font,
                i32::from(self.width) / 2,
                4,
                &center_style,
                &self.title,
            )?;
        }
        let label_style = TextStyle {
            align: TextAlign::Left,
            wrap_width: 0,
            ..*style
        };
        for (panel, slot) in self.panels.iter().zip(&geometry.panels) {
            let cell_width = u16::try_from(slot.width).unwrap_or(u16::MAX);
            let cell_height = u16::try_from(slot.height).unwrap_or(u16::MAX);
            let cell = match &panel.content {
                PanelContent::Curve(plot) => {
                    let mut cell = plot.clone();
                    cell.width = cell_width;
                    cell.height = cell_height;
                    cell.to_svg(font, style)?
                }
                PanelContent::Heatmap(plot) => {
                    let mut cell = plot.clone();
                    cell.width = cell_width;
                    cell.height = cell_height;
                    cell.to_svg(font, style)?
                }
                PanelContent::Plot3D(_) => {
                    return Err(DataError::new(
                        "figure SVG export supports only curve and heatmap panels",
                    ));
                }
            };
            scene.append_scene_translated(&cell, f64::from(slot.x), f64::from(slot.y));
            if !panel.label.is_empty() {
                scene.add_text(
                    font,
                    slot.x.saturating_add(4),
                    slot.y.saturating_add(4),
                    &label_style,
                    &panel.label,
                )?;
            }
        }
        Ok(scene)
    }
}
