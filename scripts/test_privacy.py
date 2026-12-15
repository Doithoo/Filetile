"""Exercise privacy gates with synthetic data, never the developer's index."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile

import check_privacy as privacy


PRIVATE_EMAIL = "fixture" + "@private.invalid"
HOME_PATH = "/" + "Users/" + "fixture/Documents"


class PrivacyTests(unittest.TestCase):
    def test_metadata(self):
        for image in (privacy.PNG + b"\0\0\0\x01eXIfx0000",
                      b"RIFF\x10\0\0\0WEBP" + b"XMP \x04\0\0\0test",
                      b"\xff\xd8\xff\xe1\0\x06Exif\xff\xd9"):
            with self.assertRaisesRegex(SystemExit, "metadata"):
                privacy.check("screenshot", image)
        privacy.check("pixels.png", privacy.PNG + b"\0\0\0\x04IDATeXIf0000")

    def test_artifacts(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            archive = folder / "install.zip"
            with zipfile.ZipFile(archive, "w") as z:
                z.writestr("Demo.app/Contents/MacOS/Demo", b"\0" + HOME_PATH.encode("utf-16le"))
            with self.assertRaisesRegex(SystemExit, "local user"):
                privacy.check_zip(archive)
            archive.unlink()
            (folder / "shortcut").symlink_to(HOME_PATH)
            with self.assertRaisesRegex(SystemExit, "local user"):
                privacy.check_disk(folder)

    def test_staged_content_and_hooks(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
            env.update(GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull,
                       GIT_AUTHOR_NAME="Fixture", GIT_COMMITTER_NAME="Fixture",
                       GIT_AUTHOR_EMAIL="fixture@users.noreply.github.com",
                       GIT_COMMITTER_EMAIL="fixture@users.noreply.github.com")

            def run(*args, reject=None):
                result = subprocess.run(args, cwd=root, env=env, capture_output=True, text=True)
                if reject:
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn(reject, result.stderr)
                    for value in (PRIVATE_EMAIL, HOME_PATH):
                        self.assertNotIn(value, result.stderr + result.stdout)
                else:
                    self.assertEqual(result.returncode, 0, result.stderr)

            source = Path(privacy.__file__).resolve()
            checker = "scripts/check_privacy.py"
            (root / "scripts").mkdir()
            shutil.copyfile(source, root / checker)
            shutil.copyfile(source.parents[1] / ".gitignore", root / ".gitignore")
            run("git", "init", "--quiet")
            file = root / "note.txt"
            file.write_text(PRIVATE_EMAIL)
            run("git", "add", "note.txt")
            file.write_text("name@example.com")
            run(sys.executable, checker, "--staged", reject="email address")
            run("git", "add", "note.txt")
            file.write_text(HOME_PATH)
            run(sys.executable, checker, "--staged")
            env["GIT_AUTHOR_EMAIL"] = PRIVATE_EMAIL
            run(sys.executable, checker, "--staged", reject="noreply")
            env["GIT_AUTHOR_EMAIL"] = env["GIT_COMMITTER_EMAIL"]
            (root / ".env.local").write_text("fixture")
            run("git", "check-ignore", ".env.local", "reports/crash.ips")
            run("git", "add", "-f", ".env.local")
            run(sys.executable, checker, reject="local-only")
            run("git", "rm", "--cached", ".env.local")
            run("git", "add", "note.txt")
            run(sys.executable, checker, "--staged", reject="local user")

            # CI may use an older Git. Always exercise the message scanner.
            (root / "msg").write_text("docs(test): Check subject\n\n" + PRIVATE_EMAIL)
            run(sys.executable, checker, "--message", "msg", reject="email address")
            if b"hook.<friendly-name>.event" in subprocess.check_output(
                    ["git", "help", "--config"], cwd=root, env=env):
                run(sys.executable, checker, "--install")
                run("git", "hook", "run", "pre-commit", reject="local user")
                run("git", "hook", "run", "commit-msg", "--", "msg", reject="email address")


if __name__ == "__main__":
    unittest.main()
