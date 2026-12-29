use crate::error::Error;
use crate::image::Image;

struct Fragment {
    pixel: usize,
    z: f64,
    color: [f64; 4],
}

pub(crate) struct Target<'a> {
    image: &'a mut Image,
    depth: Vec<f64>,
    fragments: Vec<Fragment>,
    pub(crate) width: usize,
    pub(crate) height: usize,
}

impl<'a> Target<'a> {
    pub(crate) fn new(image: &'a mut Image) -> Result<Self, Error> {
        let width = usize::from(image.width);
        let height = usize::from(image.height);
        let pixels = width.checked_mul(height).ok_or(Error::TooLarge)?;
        let mut depth = Vec::new();
        depth
            .try_reserve_exact(pixels)
            .map_err(|_| Error::TooLarge)?;
        depth.resize(pixels, f64::INFINITY);
        Ok(Self {
            image,
            depth,
            fragments: Vec::new(),
            width,
            height,
        })
    }

    pub(crate) fn write(&mut self, pixel: usize, z: f64, color: [f64; 4]) {
        if !z.is_finite() {
            return;
        }
        let alpha = quantize(color[3]);
        if alpha == 0 {
            return;
        }
        let z = z.clamp(0.0, 1.0);
        if alpha == 255 {
            if z >= self.depth[pixel] {
                return;
            }
            self.depth[pixel] = z;
            blend_pixel(self.image, pixel, color);
        } else {
            self.fragments.push(Fragment { pixel, z, color });
        }
    }

    pub(crate) fn flush(&mut self) {
        let mut fragments = std::mem::take(&mut self.fragments);
        fragments.sort_by(|a, b| a.pixel.cmp(&b.pixel).then_with(|| b.z.total_cmp(&a.z)));
        for fragment in fragments {
            if fragment.z < self.depth[fragment.pixel] {
                blend_pixel(self.image, fragment.pixel, fragment.color);
            }
        }
    }
}

fn blend_pixel(image: &mut Image, pixel: usize, color: [f64; 4]) {
    let alpha = quantize(color[3]);
    if alpha == 0 {
        return;
    }
    let alpha_f = f64::from(alpha);
    let keep = 255.0 - alpha_f;
    let offset = pixel * 4;
    let dst = &mut image.rgba[offset..offset + 4];
    for index in 0..3 {
        let src = color[index].clamp(0.0, 255.0) * alpha_f / 255.0;
        let under = f64::from(dst[index]) * keep / 255.0;
        dst[index] = quantize(src + under);
    }
    let under_alpha = f64::from(dst[3]) * keep / 255.0;
    dst[3] = quantize(alpha_f + under_alpha);
}

fn quantize(value: f64) -> u8 {
    value.clamp(0.0, 255.0).round() as u8
}
