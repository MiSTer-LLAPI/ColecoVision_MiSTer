"""The refreshed source must not accidentally execute its inherited build recipe."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


class PendingBuildRecipe(unittest.TestCase):
    def environment(self, directory):
        fake_bin = directory / "bin"
        fake_bin.mkdir()
        for name in ("quartus_sh", "quartus_sta", "docker"):
            path = fake_bin / name
            path.write_text('#!/bin/sh\ntouch "$BLOCK_MARKER"\nexit 99\n')
            path.chmod(0o755)
        return dict(os.environ, PATH=str(fake_bin) + os.pathsep + os.environ.get("PATH", ""),
                    BLOCK_MARKER=str(directory / "compiler-called"))

    def assert_blocked(self, command, directory, env):
        result = subprocess.run(command, cwd=directory, env=env, text=True, capture_output=True)
        self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
        self.assertIn("BUILD BLOCKED", result.stdout + result.stderr)
        self.assertFalse((directory / "compiler-called").exists(), "A compiler was invoked")
        self.assertFalse(list(directory.rglob("*.rbf")), "A binary was created")
        self.assertFalse((directory / "build-evidence").exists(), "A build receipt was created")

    def test_python_build_command_is_blocked_before_compiler_or_artifact(self):
        with tempfile.TemporaryDirectory(prefix="coleco-blocked-helper-") as temporary:
            directory = Path(temporary)
            self.assert_blocked([sys.executable, str(ROOT / "llapi/build_candidate.py"),
                                 "--revision", "ColecoVision", "--output", str(directory / "build-evidence")],
                                directory, self.environment(directory))

    def test_manual_workflow_cannot_run_the_old_compiler_recipe(self):
        workflow = (ROOT / ".github/workflows/llapi-controller-profiles.yml").read_text()
        self.assertIn("  workflow_dispatch:\n", workflow)
        for forbidden in ("  push:", "  pull_request:", "BUILD_IMAGE:", "uses:", "docker run", "quartus_sh", "quartus_sta"):
            self.assertNotIn(forbidden, workflow)
        self.assertEqual(workflow.count("run: |"), 1)
        script = workflow.split("        run: |\n", 1)[1]
        self.assertTrue(all(not line.strip() or line.startswith("          ") for line in script.splitlines()))
        script = "\n".join(line[10:] for line in script.splitlines()) + "\n"
        with tempfile.TemporaryDirectory(prefix="coleco-blocked-workflow-") as temporary:
            directory = Path(temporary)
            self.assert_blocked(["/bin/bash", "-c", script], directory, self.environment(directory))


if __name__ == "__main__":
    unittest.main()
