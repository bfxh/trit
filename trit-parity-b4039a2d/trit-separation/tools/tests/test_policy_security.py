"""Regression tests for the policy bypasses found by the security audit.

Run: python -m unittest discover -s tools/tests -p "test_policy_security.py"
"""

import os
import subprocess
import sys
import unittest

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
POLICY = os.path.join(TOOLS, "policy.py")


def classify(command, *extra):
    proc = subprocess.run(
        [sys.executable, POLICY, "-Profile", "read-only", *extra, "-Command", command],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    return proc.returncode, proc.stdout + proc.stderr


class PolicyBypassTests(unittest.TestCase):
    def assert_denied(self, command, *extra):
        rc, output = classify(command, *extra)
        self.assertEqual(rc, 1, output)
        self.assertIn("DENY", output)
        return output

    def test_newline_does_not_hide_rm(self):
        self.assert_denied("echo ok\nrm -f victim.txt")

    def test_interpreter_does_not_hide_curl(self):
        self.assert_denied('bash -c "curl https://example.com"')

    def test_powershell_command_does_not_hide_network(self):
        self.assert_denied('powershell -NoProfile -Command "Invoke-WebRequest https://example.com"')

    def test_python_urllib_is_network(self):
        self.assert_denied(
            "python -c \"import urllib.request; urllib.request.urlopen('https://example.com')\""
        )

    def test_pathlib_unlink_is_deletion(self):
        self.assert_denied(
            "python -c \"from pathlib import Path; Path('C:/temp/x').unlink()\""
        )

    def test_dotnet_delete_is_deletion(self):
        self.assert_denied(
            "powershell -Command \"[System.IO.File]::Delete('C:/temp/x')\""
        )

    def test_safe_inline_echo_is_allowed(self):
        rc, output = classify('bash -c "echo ok"')
        self.assertEqual(rc, 0, output)

    def test_explicit_network_grant_allows_inline_curl(self):
        rc, output = classify('bash -c "curl https://example.com"', "-AllowNetwork")
        self.assertEqual(rc, 0, output)


if __name__ == "__main__":
    unittest.main()
