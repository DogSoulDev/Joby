"""Raises the patch number of the addon version and prints the new one."""
import re
from pathlib import Path

toc = Path(__file__).resolve().parent.parent / "Joby" / "Joby.toc"
text = toc.read_text(encoding="utf-8")
major, minor, patch = re.search(r"(?m)^## Version: (\d+)\.(\d+)\.(\d+)", text).groups()
version = "%s.%s.%d" % (major, minor, int(patch) + 1)
toc.write_text(re.sub(r"(?m)^## Version: .*$", "## Version: " + version, text),
               encoding="utf-8", newline="\n")
print(version)
