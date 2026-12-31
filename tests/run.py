"""Runs the Lua tests on Lua 5.1, the version used by the game, and the tooling tests.
Requires `lupa`.
"""
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / ".tools" / "py"))

from lupa import lua51  # noqa: E402


def main() -> int:
    os.chdir(ROOT)
    failures = 0
    for test in sorted(Path("tests").glob("test_*.lua")):
        try:
            lua51.LuaRuntime().globals().dofile(test.as_posix())
            print(f"PASS {test.name}")
        except lua51.LuaError as error:
            failures += 1
            print(f"FAIL {test.name}: {error}")
    for test in sorted(Path("tests").glob("test_*.py")):
        failed = subprocess.run([sys.executable, str(test)]).returncode != 0
        failures += failed
        print(f"{'FAIL' if failed else 'PASS'} {test.name}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
