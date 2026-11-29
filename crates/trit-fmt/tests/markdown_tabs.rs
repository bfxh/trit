//! Markdown tab 缩进按列切片的 UTF-8/越界回归（#759）。

use trit_fmt::format_path;

#[test]
fn tab_only_and_cjk_lines_do_not_panic() {
    for source in [
        "  ```\n\t\n  ```\n",
        "  ```\n\t中\n  ```\n",
        "- a\n\t中\n",
        "  ```\n \t中\n  ```\n",
    ] {
        format_path("note.md", source).unwrap_or_else(|e| panic!("{source:?}: {e}"));
    }
}
