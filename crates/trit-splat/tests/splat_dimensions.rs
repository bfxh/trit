//! transforms.json w/h 与 Frame::new 的像素预算（#762）。

use trit_splat::Frame;
use trit_splat::camera::parse_transforms;

fn transforms(root_w: u32, root_h: u32, frame_w: Option<u32>, frame_h: Option<u32>) -> String {
    let frame_extra = match (frame_w, frame_h) {
        (Some(w), Some(h)) => format!(",\"w\":{w},\"h\":{h},\"fl_x\":100"),
        _ => String::new(),
    };
    format!(
        "{{\"w\":{root_w},\"h\":{root_h},\"fl_x\":100,\
         \"frames\":[{{\"file_path\":\"a.png\",\"transform_matrix\":\
         [[1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,1]]{frame_extra}}}]}}"
    )
}

#[test]
fn rejects_huge_transforms_dimensions() {
    assert!(parse_transforms(&transforms(u32::MAX, u32::MAX, None, None)).is_err());
    assert!(parse_transforms(&transforms(2, 2, Some(u32::MAX), Some(u32::MAX))).is_err());
}

#[test]
fn accepts_normal_transforms_dimensions() {
    assert!(parse_transforms(&transforms(2, 2, None, None)).is_ok());
}

#[test]
fn frame_new_checks_budget_and_allocates_rgb() {
    assert!(Frame::new(u32::MAX, u32::MAX, [0.0; 3]).is_err());
    let frame = Frame::new(2, 2, [1.0, 0.0, 0.0]).expect("2×2 合法");
    assert_eq!(frame.rgb.len(), 12);
}
