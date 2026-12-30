import contextlib
import io
import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
import refactor_guard


class PreflightTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = pathlib.Path(self.tmp.name)
        self.crate = self.root / "crates" / "trit-orch"
        self.write("Cargo.toml", '[package]\nname = "trit-orch"\nversion = "0.1.0"\nedition = "2024"\n')
        self.write("src/lib.rs", "")

    def write(self, path, text):
        target = self.crate / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text, encoding="utf-8")

    def check(self, expected):
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            code = refactor_guard.preflight(str(self.root), "trit-orch")
        self.assertEqual(code, expected, output.getvalue())
        return output.getvalue()

    def explicit_root(self):
        self.write("Cargo.toml", '[package]\nname = "trit-orch"\nversion = "0.1.0"\nedition = "2024"\nautotests = false\n\n[[test]]\nname = "kernel"\npath = "tests/kernel/main.rs"\n')
        self.write("tests/kernel/main.rs", "")

    def test_standalone_test_without_main(self):
        self.write("tests/admission.rs", "#[test] fn admission() {}\n")
        self.check(0)

    def test_multiple_automatic_roots(self):
        self.write("tests/admission.rs", "#[test] fn admission() {}\n")
        self.write("tests/budget.rs", "#[test] fn budget() {}\n")
        self.check(0)

    def test_automatic_directory_root(self):
        self.write("tests/kernel/main.rs", "mod suite;\n")
        self.write("tests/kernel/suite.rs", "#[test] fn suite() {}\n")
        self.check(0)

    def test_disabled_autotests_does_not_admit_orphan_root(self):
        self.explicit_root()
        self.write("tests/orphan.rs", "#[test] fn orphan() {}\n")
        self.assertIn("unreachable test file", self.check(1))

    def test_explicit_nonstandard_root(self):
        self.write("Cargo.toml", '[package]\nname = "trit-orch"\nversion = "0.1.0"\nedition = "2024"\nautotests = false\n\n[[test]]\nname = "kernel"\npath = "tests/kernel/entry.rs"\n')
        self.write("tests/kernel/entry.rs", "mod suite;\n")
        self.write("tests/kernel/suite.rs", "#[test] fn suite() {}\n")
        self.check(0)

    def test_nested_module_directory(self):
        self.explicit_root()
        self.write("tests/kernel/main.rs", "mod suite;\n")
        self.write("tests/kernel/suite.rs", "mod nested;\n")
        self.write("tests/kernel/suite/nested.rs", "#[test] fn nested() {}\n")
        self.check(0)

    def test_path_attributes_and_parent_paths(self):
        self.write("tests/finish.rs", '#[path = "finish/core.rs"]\nmod core;\n')
        self.write("tests/finish/core.rs", '#[path = "../support/mod.rs"]\nmod support;\n')
        self.write("tests/support/mod.rs", "#[test] fn support() {}\n")
        self.check(0)

    def test_path_attribute_after_other_attribute(self):
        self.write("tests/finish.rs", '#[cfg(all())]\n#[path = "finish/core.rs"]\nmod core;\n')
        self.write("tests/finish/core.rs", "#[test] fn core() {}\n")
        self.check(0)

    def test_missing_module_remains_rejected(self):
        self.write("tests/admission.rs", "mod ghost;\n")
        self.assertIn("mod ghost", self.check(1))

    def test_missing_path_remains_rejected(self):
        self.write("tests/admission.rs", '#[path = "missing.rs"]\nmod ghost;\n')
        self.assertIn("mod ghost", self.check(1))

    def test_unreachable_nested_test_remains_rejected(self):
        self.write("tests/admission.rs", "#[test] fn admission() {}\n")
        self.write("tests/unused/orphan.rs", "#[test] fn orphan() {}\n")
        self.assertIn("unused/orphan.rs", self.check(1))

    def test_unreachable_mod_file_remains_rejected(self):
        self.write("tests/admission.rs", "#[test] fn admission() {}\n")
        self.write("tests/unused/mod.rs", "#[test] fn orphan() {}\n")
        self.assertIn("unused/mod.rs", self.check(1))

    def test_invalid_manifest_fails_closed(self):
        self.write("Cargo.toml", "[package\n")
        self.write("tests/kernel/main.rs", "")
        self.check(2)

    def test_manifestless_module_fixture(self):
        with tempfile.TemporaryDirectory() as temporary:
            tests = pathlib.Path(temporary) / "crates/trit-orch/tests/kernel"
            tests.mkdir(parents=True)
            (tests / "main.rs").write_text("mod suite;\n", encoding="utf-8")
            (tests / "suite.rs").write_text("#[test] fn suite() {}\n", encoding="utf-8")
            with contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(refactor_guard.preflight(temporary, "trit-orch"), 0)
                (tests / "orphan.rs").write_text("#[test] fn orphan() {}\n", encoding="utf-8")
                self.assertEqual(refactor_guard.preflight(temporary, "trit-orch"), 1)


if __name__ == "__main__":
    unittest.main()
