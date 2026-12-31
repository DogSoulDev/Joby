"""A data source that is down or returns garbage must not break the build."""
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
import sources  # noqa: E402


def only_good(data):
    if data != b"good":
        raise ValueError("garbage")


with tempfile.TemporaryDirectory() as folder:
    folder = Path(folder)
    good, bad = folder / "good.txt", folder / "bad.txt"
    good.write_bytes(b"good")
    bad.write_bytes(b"<html>error page</html>")
    down = (folder / "missing.txt").as_uri()
    cache = folder / "cache" / "data.txt"

    try:
        sources.fetch(cache, [down], only_good, [])
        raise AssertionError("no source and no cache must be reported")
    except LookupError:
        pass

    # The next address is used when the first one is down.
    sources.fetch(cache, [down, good.as_uri()], only_good, [])
    assert cache.read_bytes() == b"good"

    # Neither a dead nor a broken source overwrites the last good copy.
    report = []
    assert sources.fetch(cache, [down, bad.as_uri()], only_good, report) == cache
    assert cache.read_bytes() == b"good" and "cached" in report[-1]
