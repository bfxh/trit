import contextlib
import io
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
import constraints


class PublicApiMigrationTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = pathlib.Path(self.tmp.name)
        self.src = "crates/sample/src/"
        self.rules = self.root / ".agent/constraints.json"

    def write(self, relative, content):
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8")

    def git(self, *args):
        result = subprocess.run(["git", *args], cwd=self.root, capture_output=True,
                                text=True, encoding="utf-8")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result.stdout

    def baseline(self, api, extra=None):
        self.write("Cargo.toml", '[workspace]\nmembers = ["crates/sample"]\nresolver = "3"\n')
        self.write("crates/sample/Cargo.toml", '[package]\nname = "sample"\nversion = "0.1.0"\nedition = "2024"\n')
        self.write(self.src + "lib.rs", "pub mod api;\n")
        self.write(self.src + "api.rs", api)
        self.write(".agent/constraints.json", json.dumps(constraints.DEFAULT_RULES))
        for name, content in (extra or {}).items():
            self.write(self.src + name, content)
        self.git("init", "-q")
        self.git("add", "--", "Cargo.toml", "crates/sample", ".agent/constraints.json")
        self.git("commit", "-qm", "test baseline")

    def migrate(self, implementation, exports="pub use implementation::f;", attributes=""):
        self.write(self.src + "api.rs", attributes + "mod implementation;\n" + exports + "\n")
        self.write(self.src + "api/implementation.rs", implementation)

    def check(self, expected):
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            result = constraints.cmd_check(str(self.root), str(self.rules), {})
        self.assertEqual(result, expected, output.getvalue())
        return output.getvalue()

    def test_direct_reexport_preserves_function(self):
        self.baseline("pub fn f(x: u32) -> u32 { x }\n")
        self.migrate("pub fn f(x: u32) -> u32 { x + 1 }\n")
        self.assertIn("PRESERVED-API", self.check(0))

    def test_grouped_reexports_preserve_all_items(self):
        self.baseline("pub fn f() {}\npub fn g() {}\n")
        self.migrate("pub fn f() {}\npub fn g() {}\n", "pub use implementation::{f, g};")
        self.check(0)

    def test_alias_preserves_external_name(self):
        self.baseline("pub fn f() {}\n")
        self.migrate("pub fn renamed() {}\n", "pub use implementation::renamed as f;")
        self.check(0)

    def test_glob_reexport_is_resolved(self):
        self.baseline("pub fn f() {}\npub fn g() {}\n")
        self.migrate("pub fn f() {}\npub fn g() {}\nfn hidden() {}\n", "pub use implementation::*;")
        self.check(0)

    def test_multilevel_reexport_is_resolved(self):
        self.baseline("pub fn f() {}\n")
        self.migrate("mod inner;\npub use inner::f;\n")
        self.write(self.src + "api/implementation/inner.rs", "pub fn f() {}\n")
        self.check(0)

    def test_tuple_type_and_methods_preserve_public_paths(self):
        old = "#[repr(transparent)]\npub struct P(u8);\nimpl P { pub fn value(&self) -> u8 { self.0 } }\n"
        self.baseline(old)
        self.migrate(old.replace("P(u8)", "P(pub(super) u8)"), "pub use implementation::P;")
        self.check(0)

    def test_signature_change_is_blocked(self):
        self.baseline("pub fn f(x: u32) -> u32 { x }\n")
        self.migrate("pub fn f(x: u64) -> u64 { x }\n")
        self.assertIn("public-api-change", self.check(1))

    def test_deleted_function_is_blocked(self):
        self.baseline("pub fn f() {}\n")
        self.write(self.src + "api.rs", "")
        self.check(1)

    def test_dropped_item_is_not_hidden_by_other_reexport(self):
        self.baseline("pub fn f() {}\npub fn g() {}\n")
        self.migrate("pub fn f() {}\n")
        self.check(1)

    def test_wrong_alias_is_blocked(self):
        self.baseline("pub fn f() {}\n")
        self.migrate("pub fn f() {}\n", "pub use implementation::f as other;")
        self.check(1)

    def test_restricted_reexport_is_blocked(self):
        self.baseline("pub fn f() {}\n")
        self.migrate("pub fn f() {}\n", "pub(crate) use implementation::f;")
        self.check(1)

    def test_private_definition_cannot_be_reexported(self):
        self.baseline("pub fn f() {}\n")
        self.migrate("fn f() {}\n")
        self.check(1)

    def test_missing_target_is_blocked(self):
        self.baseline("pub fn f() {}\n")
        self.migrate("pub fn g() {}\n")
        self.check(1)

    def test_reexport_cycle_is_blocked(self):
        self.baseline("pub fn f() {}\n")
        self.migrate("pub use super::f;\n")
        self.check(1)

    def test_comments_do_not_create_exports(self):
        self.baseline("pub fn f() {}\n")
        self.migrate("pub fn f() {}\n", "/* outer /* nested */ pub use implementation::f; */")
        self.check(1)

    def test_raw_string_does_not_create_exports(self):
        self.baseline("pub fn f() {}\n")
        self.migrate("pub fn f() {}\n", 'const NOTE: &str = r#"pub use implementation::f;"#;')
        self.check(1)

    def test_conditional_export_cannot_replace_unconditional_api(self):
        self.baseline("pub fn f() {}\n")
        self.migrate("pub fn f() {}\n", '#[cfg(feature = "optional")]\npub use implementation::f;')
        self.check(1)

    def test_same_condition_on_module_preserves_api(self):
        self.baseline('#[cfg(feature = "optional")]\npub fn f() {}\n')
        self.migrate("pub fn f() {}\n", '#[cfg(feature = "optional")]\npub use implementation::f;', '#[cfg(feature = "optional")]\n')
        self.check(0)

    def test_changed_type_representation_is_blocked(self):
        self.baseline("#[repr(transparent)]\npub struct P(u8);\n")
        self.migrate("#[repr(C)]\npub struct P(u8);\n", "pub use implementation::P;")
        self.check(1)

    def test_changed_method_is_blocked(self):
        self.baseline("pub struct P(u8);\nimpl P { pub fn value(&self) -> u8 { self.0 } }\n")
        self.migrate("pub struct P(u8);\nimpl P { pub fn value(&self) -> u16 { self.0 as u16 } }\n", "pub use implementation::P;")
        self.check(1)

    def test_import_binding_change_is_blocked(self):
        self.baseline("use crate::a::T;\npub fn f(x: T) -> T { x }\n", {
            "a.rs": "pub struct T;\n", "b.rs": "pub struct T;\n"})
        self.write(self.src + "lib.rs", "pub mod api;\npub mod a;\npub mod b;\n")
        self.git("add", "--", self.src + "lib.rs")
        self.git("commit", "-qm", "test module declarations")
        self.migrate("use crate::b::T;\npub fn f(x: T) -> T { x }\n")
        self.check(1)

    def test_inline_module_reexport_is_resolved(self):
        self.baseline("pub fn f() {}\n")
        self.write(self.src + "api.rs", "mod implementation { pub fn f() {} }\npub use implementation::f;\n")
        self.check(0)

    def test_path_attribute_is_resolved(self):
        self.baseline("pub fn f() {}\n")
        self.write(self.src + "api.rs", '#[path = "implementation.rs"]\nmod implementation;\npub use implementation::f;\n')
        self.write(self.src + "implementation.rs", "pub fn f() {}\n")
        self.check(0)

    def test_generic_function_preserves_signature(self):
        old = "pub fn f<T: Copy>(x: T) -> T { x }\n"
        self.baseline(old)
        self.migrate(old)
        self.check(0)

    def test_generic_type_preserves_methods(self):
        old = "pub struct P<T>(T);\nimpl<T: Copy> P<T> { pub fn value(&self) -> T { self.0 } }\n"
        self.baseline(old)
        self.migrate(old.replace("P<T>(T)", "P<T>(pub(super) T)"), "pub use implementation::P;")
        self.check(0)

    def test_changed_return_type_is_blocked(self):
        self.baseline("pub fn f() -> u32 { 0 }\n")
        self.migrate("pub fn f() -> u64 { 0 }\n")
        self.check(1)

    def test_changed_generic_bound_is_blocked(self):
        self.baseline("pub fn f<T: Copy>(x: T) -> T { x }\n")
        self.migrate("pub fn f<T: Clone>(x: T) -> T { x }\n")
        self.check(1)

    def test_private_module_alias_cannot_preserve_public_module(self):
        self.baseline("pub fn f() {}\n")
        self.write(self.src + "api.rs", "")
        self.write(self.src + "lib.rs", "mod implementation;\npub use implementation as api;\n")
        self.write(self.src + "implementation.rs", "pub fn f() {}\n")
        self.check(1)

    def test_broken_duplicate_export_is_blocked(self):
        self.baseline("pub fn f() {}\n")
        self.migrate("pub fn f() {}\n", "pub use missing::f;\npub use implementation::f;")
        self.check(1)

    def test_unknown_public_attribute_is_not_guessed(self):
        self.baseline("pub fn f() {}\n")
        self.migrate("#[unknown_attribute]\npub fn f() {}\n")
        self.check(1)

    def test_unmodeled_trait_implementation_is_not_guessed(self):
        self.baseline("pub struct P;\nimpl Default for P { fn default() -> Self { P } }\n")
        self.migrate("pub struct P;\n", "pub use implementation::P;")
        self.check(1)

    def test_unmodeled_impl_macro_is_not_guessed(self):
        old = "macro_rules! methods { () => { pub fn value(&self) -> u8 { self.0 } } }\npub struct P(u8);\nimpl P { methods!(); }\n"
        self.baseline(old)
        self.migrate("pub struct P(u8);\n", "pub use implementation::P;")
        self.check(1)

    def test_ambiguous_conditional_members_are_not_guessed(self):
        old = 'pub struct P(u8);\nimpl P { #[cfg(feature = "a")] pub fn value(&self) -> u8 { self.0 } #[cfg(not(feature = "a"))] pub fn value(&self) -> u16 { self.0 as u16 } }\n'
        self.baseline(old)
        self.migrate(old.replace("-> u8", "-> u32"), "pub use implementation::P;")
        self.check(1)

    def test_unresolved_macro_type_is_not_guessed(self):
        old = "macro_rules! define { () => { type foo = u32; } }\ndefine!();\npub fn f(x: foo) -> foo { x }\n"
        self.baseline(old)
        self.migrate("pub fn f(x: foo) -> foo { x }\n")
        self.check(1)

    def test_whole_file_deletion_remains_blocked(self):
        self.baseline("pub fn f() {}\n")
        self.write(self.src + "lib.rs", "pub mod implementation;\npub use implementation::f;\n")
        self.write(self.src + "implementation.rs", "pub fn f() {}\n")
        (self.root / (self.src + "api.rs")).unlink()
        self.assertIn("main-tree-raw-delete", self.check(1))


def legacy_self_test(api):
    in_scope, diff_files = api.in_scope, api.diff_files
    trash_entry_exists = api.trash_entry_exists
    command_deletion_segments = api.command_deletion_segments
    cmd_check, DEFAULT_RULES = api.cmd_check, api.DEFAULT_RULES
    passed = 0
    total = 0
    def ck(name, cond, detail=""):
        nonlocal passed, total
        total += 1
        if cond:
            passed += 1
            print(f"ok   {name}")
        else:
            print(f"FAIL {name}: {detail}")

    ck("glob ** spans directories", in_scope("crates/a/src/lib.rs", ["crates/**/src/**"]))
    ck("glob rejects sibling path", not in_scope("crates/a/src2/lib.rs", ["crates/**/src/**"]))
    with tempfile.TemporaryDirectory() as td:
        diff_path = os.path.join(td, "change.diff")
        with open(diff_path, "w", encoding="utf-8", newline="") as fh:
            fh.write("--- a/crates/a/src/lib.rs\n+++ b/crates/a/src/lib.rs\n@@ -0,0 +1 @@\n+pub fn x() {}\n"
                     "--- a/crates/a/tests/t.rs\n+++ /dev/null\n@@ -1 +0,0 @@\n-#[test]\n")
        files = diff_files(td, diff_path)
        ck("diff parser captures added line",
           files.get("crates/a/src/lib.rs", {}).get("added") == ["pub fn x() {}"], repr(files))
        ck("whole-file deletion is marked",
           files.get("crates/a/tests/t.rs", {}).get("deleted") is True, repr(files))
        ck("trash entry is required for no-raw-delete",
           not trash_entry_exists(td, "crates/a/tests/t.rs"))
        manifest = os.path.join(td, ".journal", "trash", "manifest.json")
        os.makedirs(os.path.dirname(manifest), exist_ok=True)
        with open(manifest, "w", encoding="utf-8") as fh:
            json.dump({"entries": [{"path": "crates/a/tests/t.rs"}]}, fh)
        ck("trash manifest credits the deleted path",
           trash_entry_exists(td, "crates/a/tests/t.rs"))
    ck("command-side rm is classified for deletion",
       len(command_deletion_segments("rm -rf build")) == 1)
    with tempfile.TemporaryDirectory() as td:
        store = os.path.join(td, ".agent")
        os.makedirs(store, exist_ok=True)
        rules_path = os.path.join(store, "constraints.json")
        with open(rules_path, "w", encoding="utf-8") as fh:
            json.dump(DEFAULT_RULES, fh)

        def check_diff(diff_text, commands="", allow=None, approval_note=""):
            diff_path = os.path.join(td, "case.diff")
            with open(diff_path, "w", encoding="utf-8", newline="") as fh:
                fh.write(diff_text)
            args = {"diff": diff_path, "commands": commands, "allow": allow or [],
                    "approval_note": approval_note, "no_prune": False}
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                code = cmd_check(td, rules_path, args)
            return code, buf.getvalue()

        def ck_e2e(name, diff_text, want_code, want_text, **kw):
            code, out = check_diff(diff_text, **kw)
            ok = code == want_code and want_text in out
            ck(name, ok, f"code={code} want={want_code} text={want_text!r} out={out[:120]!r}")

        unsafe_diff = ("--- a/crates/a/src/lib.rs\n+++ b/crates/a/src/lib.rs\n"
                       "@@ -0,0 +1,2 @@\n+unsafe { }\n")
        safety_diff = ("--- a/crates/a/src/lib.rs\n+++ b/crates/a/src/lib.rs\n"
                       "@@ -0,0 +1,3 @@\n+// SAFETY: caller guarantees\n+unsafe { }\n")
        println_diff = ("--- a/crates/a/src/lib.rs\n+++ b/crates/a/src/lib.rs\n"
                        "@@ -0,0 +1,2 @@\n+println!(\"x\");\n")
        unwrap_diff = ("--- a/crates/a/src/lib.rs\n+++ b/crates/a/src/lib.rs\n"
                       "@@ -0,0 +1,2 @@\n+let x = foo().unwrap();\n")
        pub_diff = ("--- a/crates/a/src/lib.rs\n+++ b/crates/a/src/lib.rs\n"
                    "@@ -1,2 +1 @@\n-pub fn api() {}\n")
        del_src = ("--- a/crates/a/src/old.rs\n+++ /dev/null\n@@ -1 +0,0 @@\n-fn old() {}\n")
        del_test = ("--- a/crates/a/tests/t.rs\n+++ /dev/null\n@@ -1 +0,0 @@\n-#[test]\n")

        ck_e2e("unsafe without SAFETY note blocks", unsafe_diff, 1, "unsafe-needs-safety-note")
        ck_e2e("unsafe with SAFETY note passes", safety_diff, 0, "pass (")
        ck_e2e("println! in src blocks", println_diff, 1, "no-debug-output")
        ck_e2e("unwrap in src warns but passes", unwrap_diff, 0, "WARN [no-new-unwrap]")
        ck_e2e("removed pub fn blocks", pub_diff, 1, "public-api-change")
        ck_e2e("whole test-file deletion blocks", del_test, 1, "no-test-deletion")
        ck_e2e("raw source deletion blocks without trash entry", del_src, 1, "no-raw-delete")
        ck_e2e("raw rm command blocks", "", 1, "命令侧裸删", commands="rm -rf build")
        manifest = os.path.join(td, ".journal", "trash", "manifest.json")
        os.makedirs(os.path.dirname(manifest), exist_ok=True)
        with open(manifest, "w", encoding="utf-8") as fh:
            json.dump({"entries": [{"path": "crates/a/src/old.rs"}]}, fh)
        ck_e2e("trash entry lets raw source deletion pass", del_src, 0, "pass (")
        with open(rules_path, "w", encoding="utf-8") as fh:
            json.dump([], fh)
        ck_e2e("emptied rule table still restores kernel rules", unsafe_diff, 1,
               "kernel rule(s) absent")

    print(f"constraints self-test: {passed}/{total}")
    return 0 if passed == total else 1


if __name__ == "__main__":
    unittest.main()
