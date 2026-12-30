use std::fs;

use tempfile::TempDir;
use trit_schedule::{Checkpoint, FileCheckpointStore};

#[test]
fn save_roundtrip_leaves_no_temp_residue() {
    let dir = TempDir::new().unwrap();
    let store = FileCheckpointStore::new(dir.path());
    assert_eq!(store.save(&Checkpoint::new("task", vec![1])).unwrap(), 1);
    assert_eq!(store.save(&Checkpoint::new("task", vec![2])).unwrap(), 2);
    let loaded = store.load("task").unwrap().unwrap();
    assert_eq!(loaded.state, vec![2]);
    let leftovers: Vec<_> = fs::read_dir(store.task_dir("task"))
        .unwrap()
        .filter_map(Result::ok)
        .filter(|entry| {
            let name = entry.file_name().to_string_lossy().into_owned();
            !name.ends_with(".json")
        })
        .collect();
    assert!(leftovers.is_empty(), "不应留下临时文件: {leftovers:?}");
}

#[cfg(unix)]
#[test]
fn save_rejects_symlinked_task_dir_without_touching_victim() {
    let root = TempDir::new().unwrap();
    let outside = TempDir::new().unwrap();
    let store = FileCheckpointStore::new(root.path());
    fs::create_dir_all(store.version_dir()).unwrap();
    let task_dir = store.task_dir("task");
    std::os::unix::fs::symlink(outside.path(), &task_dir).unwrap();
    let error = store.save(&Checkpoint::new("task", vec![1]));
    assert!(error.is_err(), "符号链接任务目录必须拒绝");
    assert_eq!(fs::read_dir(outside.path()).unwrap().count(), 0);
}

#[cfg(unix)]
#[test]
fn save_rejects_symlinked_version_dir() {
    let root = TempDir::new().unwrap();
    let outside = TempDir::new().unwrap();
    let store = FileCheckpointStore::new(root.path());
    std::os::unix::fs::symlink(outside.path(), store.version_dir()).unwrap();
    assert!(store.save(&Checkpoint::new("task", vec![1])).is_err());
    assert_eq!(fs::read_dir(outside.path()).unwrap().count(), 0);
}
