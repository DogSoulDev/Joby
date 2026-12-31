"""Uploads the packaged addon to CurseForge, whose app then updates every player automatically.
Does nothing unless the author has set CF_API_TOKEN and CF_PROJECT_ID.
"""
import json
import os
import re
import subprocess
import sys
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
API = "https://wow.curseforge.com/api"
# CurseForge wants every file to say what changed, in English.
DATA_ONLY = "Profession data updated from the public sources."


def notes(subjects: list) -> str:
    changes = ["- " + subject for subject in subjects if not subject.startswith("Release ")]
    return "\n".join(changes) or DATA_ONLY


def changelog() -> str:
    """Commit subjects since the previous release."""
    def git(*args):
        return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True,
                              encoding="utf-8", check=True).stdout.strip()
    try:
        previous = git("describe", "--tags", "--abbrev=0", "--match", "v*", "HEAD^")
        return notes(git("log", "--format=%s", previous + "..HEAD").splitlines())
    except (OSError, subprocess.CalledProcessError):
        return DATA_ONLY


def client_version(interface: int) -> str:
    return "%d.%d.%d" % (interface // 10000, interface // 100 % 100, interface % 100)


def metadata(version: str, game: str, game_versions: list, changes: str = DATA_ONLY) -> dict:
    ids = [entry["id"] for entry in game_versions if entry["name"] == game]
    if not ids:
        raise ValueError(f"CurseForge does not list game version {game} yet")
    return {"changelog": changes, "changelogType": "markdown", "displayName": f"Joby {version}",
            "gameVersions": ids, "releaseType": "release"}


def multipart(fields: dict, filename: str, content: bytes):
    boundary = uuid.uuid4().hex
    body = b""
    for name, value in fields.items():
        body += (f'--{boundary}\r\nContent-Disposition: form-data; name="{name}"\r\n\r\n'
                 f"{value}\r\n").encode()
    body += (f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="{filename}"'
             "\r\nContent-Type: application/zip\r\n\r\n").encode()
    body += content + f"\r\n--{boundary}--\r\n".encode()
    return body, f"multipart/form-data; boundary={boundary}"


def call(url: str, token: str, body: bytes = None, content_type: str = None):
    headers = {"X-Api-Token": token, "User-Agent": "Joby release"}
    if content_type:
        headers["Content-Type"] = content_type
    request = urllib.request.Request(url, data=body, headers=headers)
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)


def main() -> int:
    token = os.environ.get("CF_API_TOKEN", "").strip()
    project = os.environ.get("CF_PROJECT_ID", "").strip()
    if not token or not project:
        print("CurseForge is not configured: nothing to upload.")
        return 0
    if not project.isdigit():
        print("CF_PROJECT_ID must be the numeric project id.")
        return 1

    toc = (ROOT / "Joby" / "Joby.toc").read_text(encoding="utf-8")
    version = re.search(r"(?m)^## Version: ([\w.\-]+)$", toc).group(1)
    interface = int(re.search(r"(?m)^## Interface: (\d+)", toc).group(1))
    package = ROOT / "CurseForge" / f"Joby-{version}.zip"

    info = metadata(version, client_version(interface), call(f"{API}/game/versions", token),
                    changelog())
    body, content_type = multipart({"metadata": json.dumps(info)}, package.name,
                                   package.read_bytes())
    uploaded = call(f"{API}/projects/{project}/upload-file", token, body, content_type)
    print(f"Uploaded {package.name} to CurseForge (file {uploaded['id']}).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
