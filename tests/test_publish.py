import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))

import publish_curseforge as publish  # noqa: E402


def no_network(*_args):
    raise AssertionError("must not call CurseForge without configuration")


os.environ.pop("CF_API_TOKEN", None)
os.environ["CF_PROJECT_ID"] = "123"
publish.call = no_network
assert publish.main() == 0

assert publish.client_version(16001) == "1.60.1"
versions = [{"id": 7, "name": "1.60.1"}, {"id": 8, "name": "1.15.0"}]
assert publish.metadata("1.0.0", "1.60.1", versions)["gameVersions"] == [7]
assert publish.notes(["Release 1.0.1", "Fix the map"]) == "- Fix the map"
assert publish.notes(["Release 1.0.1"]) == publish.DATA_ONLY
try:
    publish.metadata("1.0.0", "1.61.0", versions)
    raise AssertionError("an unknown game version must stop the upload")
except ValueError:
    pass

body, content_type = publish.multipart({"metadata": "{}"}, "Joby.zip", b"PK")
boundary = content_type.split("boundary=")[1].encode()
assert body.count(b"--" + boundary) == 3 and b'filename="Joby.zip"' in body and b"PK\r\n" in body
