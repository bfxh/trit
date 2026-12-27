//! Read-only view of the step loss so the stats window can fold it on device.
use super::Training;

impl Training {
    pub(crate) fn loss_buffer(&self) -> &wgpu::Buffer {
        &self.loss
    }
}
