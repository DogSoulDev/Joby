"""Builds CurseForge/Joby-<version>.zip with a single Joby/ folder, ready to upload or to extract
into AddOns. Older ZIPs are removed, so the one there is always the one to upload.
"""
import re
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ADDON = ROOT / "Joby"


def main() -> int:
    toc = (ADDON / "Joby.toc").read_text(encoding="utf-8")
    version = re.search(r"^## Version: ([\w.\-]+)$", toc, re.MULTILINE).group(1)
    listed = [line.strip().replace("\\", "/") for line in toc.splitlines()
              if line.strip() and not line.startswith("#")]
    missing = [name for name in listed if not (ADDON / name).is_file()]
    if missing:
        print(f"Files listed in the TOC are missing: {missing}")
        return 1

    target = ROOT / "CurseForge" / f"Joby-{version}.zip"
    target.parent.mkdir(exist_ok=True)
    for old in target.parent.glob("Joby-*.zip"):
        old.unlink()
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as archive:
        # Only what the TOC loads and the textures are shipped, so development files can never leak in.
        for name in ["Joby.toc", *listed]:
            archive.write(ADDON / name, f"Joby/{name}")
        for texture in sorted((ADDON / "Art").glob("*.tga")):
            archive.write(texture, f"Joby/Art/{texture.name}")
        archive.write(ROOT / "LICENSE", "Joby/LICENSE")
        for notice in sorted((ADDON / "Data").glob("LICENSE-*.txt")):
            archive.write(notice, f"Joby/Data/{notice.name}")
    print(f"Created {target.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
