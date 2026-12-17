//! 文件检查点写盘边界：任务/版本目录链路出现符号链接（Windows 用 junction）
//! 时必须在创建任何目录或临时文件之前拒绝，不能在链接目标里留下任务目录。

use std::path::Path;

use tempfile::TempDir;
use trit_schedule::{Checkpoint, CheckpointError, FileCheckpointStore};

fn symlink_dir(target: &Path, link: &Path) {
    #[cfg(unix)]
    {
        std::os::unix::fs::symlink(target, link).expect("创建符号链接失败");
    }
    #[cfg(windows)]
    {
        let status = std::process::Command::new("cmd")
            .args(["/C", "mklink", "/J"])
            .arg(link)
            .arg(target)
            .stdout(std::process::Stdio::null())
            .stderr(std::process::Stdio::null())
            .status()
            .expect("调用 mklink 失败");
        assert!(status.success(), "创建 junction 失败");
    }
}

#[test]
fn symlinked_version_dir_rejected_without_creating_target() {
    let root = TempDir::new().expect("临时根目录创建失败");
    let outside = TempDir::new().expect("临时外部目录创建失败");
    let store = FileCheckpointStore::new(root.path());
    let version_dir = store.version_dir();
    assert!(
        !version_dir.exists(),
        "测试前版本目录不应存在: {}",
        version_dir.display()
    );
    symlink_dir(outside.path(), &version_dir);

    let task_dir = store.task_dir("symlink-task");
    let task_name = task_dir
        .file_name()
        .expect("任务目录必须有文件名")
        .to_os_string();
    let result = store.save(&Checkpoint::new("symlink-task", vec![1, 2, 3]));

    let Err(CheckpointError::Io(message)) = result else {
        panic!("符号链接版本目录必须拒绝保存，实测 {result:?}");
    };
    assert!(
        message.contains("符号链接") || message.contains("链接"),
        "错误应点明链接目录: {message}"
    );
    assert!(
        !outside.path().join(&task_name).exists(),
        "拒绝前不得在链接目标里创建任务目录"
    );
    assert!(
        outside
            .path()
            .read_dir()
            .expect("读取外部目录失败")
            .next()
            .is_none(),
        "链接目标目录必须保持为空"
    );
}
