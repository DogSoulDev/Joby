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


# --- bosses: the database journal completed with the fights the client lists ---
from types import SimpleNamespace  # noqa: E402

import build_data  # noqa: E402
import camp  # noqa: E402
import official  # noqa: E402
import routes  # noqa: E402

# Community Lua data must not have access to the build process or its credentials.
with tempfile.TemporaryDirectory() as folder:
    source = Path(folder)
    for name in ("ForeverDB", "ForeverDB_Full", "ForeverDB_Locales"):
        directory = source / name
        directory.mkdir()
        (directory / (name + ".toc")).write_text(name + ".lua\n", encoding="utf-8")
        global_name = {"ForeverDB": "ForeverDB", "ForeverDB_Full": "ForeverDBFull",
                       "ForeverDB_Locales": "ForeverDBLocale"}[name]
        content = global_name + " = {loc={esES={}}}" if name == "ForeverDB_Locales" else global_name + " = {}"
        (directory / (name + ".lua")).write_text(content, encoding="utf-8")
    database = build_data.Database(source)
    exposed = database.run("return os, io, package, python, require, loadstring, dofile, _G",
                           "probe", database.lua.table())
    assert exposed == (None,) * 8, "external data must not access the host or Python bridge"
    try:
        database.run("os.execute('unreachable')", "probe", database.lua.table())
        raise AssertionError("external data must not run shell commands")
    except build_data.lua51.LuaError:
        pass
    try:
        database.run("while true do end", "probe", database.lua.table())
        raise AssertionError("external data must not run indefinitely")
    except build_data.lua51.LuaError as error:
        assert "instruction limit exceeded" in str(error)
    try:
        database.run("\x1bLua", "bytecode", database.lua.table())
        raise AssertionError("external Lua bytecode must not be loaded")
    except ValueError:
        pass
    (source / "ForeverDB" / "ForeverDB.toc").write_text("../outside.lua\n", encoding="utf-8")
    try:
        build_data.Database(source)
        raise AssertionError("database manifests must not read outside their directory")
    except ValueError:
        pass

# Gathering routes: richest zones first, closed ones left out, skinning by creature level.
assert routes.best_zones({1: 3, 2: 9, 3: 9, 4: 50}, closed={4}) == [2, 9, 3, 9, 1, 3]
levels, medians = routes.skinning([(10, 7, {1: 3}), (10, 8, {1: 1, 2: 1}), (30, 9, {1: 9, 4: 2})], closed={4})
assert levels == {10: {"i": 7, "z": [1, 4, 2, 1]}, 30: {"i": 9, "z": [1, 9]}}
assert medians == {1: 30, 2: 10}

# Race masks of the two Faction Banner recipes, and unrestricted ones.
assert official.horde_only(1309324210) and not official.horde_only(-1321907123)
assert not official.horde_only(0) and not official.horde_only(-1)

# Camp effects: values, durations, plurals, level brackets and the shared cooldown sentence.
assert camp.render("Da $s1 p. durante $7d. Comparte $8d de reutilización.", 5, {5: {0: -4}},
                   {7: 3600000}, shared=8) == "Da 4 p. durante 1 h."
assert camp.render("+$9s1 $l punto:puntos; más$?$PL<20[ poco]?$PL>39[ mucho][ algo].", 5, {9: {0: 1}}, {}) \
    == [1, "+1 punto más poco.", 20, "+1 punto más algo.", 40, "+1 punto más mucho."]
assert camp.render("Da $s2 p.", 5, {5: {0: 3}}, {}) is None, "an unknown value is not shown half done"


class Journal(dict):
    def __len__(self):
        return max(self, default=0)


def npc_list(*ids):
    return Journal(enumerate(ids, 1))


database = SimpleNamespace(
    core=SimpleNamespace(inst={}, enc={}, npc={10: {1: "Nameless Keeper"}, 20: {1: "Ironaya"}}),
    row=lambda table, key: {10: {1: "Ravus"}, 20: {1: "Ironaya"}}.get(key),
    name=lambda kind, key, fallback=None: fallback)
official = SimpleNamespace(encounters={
    3000: [(1, "Sonya", "Sonya ES"), (2, "The Council", "El Consejo")],
    70: [(3, "Ironaya", "Hierraya"), (4, "Ring of Law", "Círculo")]})
builder = build_data.Builder(database, official, boss_names={30: "Sonya"})


def bosses(instance_id, *journal):
    instance = SimpleNamespace(b=Journal((index, SimpleNamespace(n=npcs, i=None, e=None))
                                         for index, npcs in enumerate(journal, 1)))
    return [(name, ids) for name, ids, _ in builder.instance_bosses(instance_id, instance, set())]


# A nameless creature is recovered, and a new fight without one is still listed, in client order.
assert bosses(3000, npc_list(30)) == [("Sonya ES", [30]), ("El Consejo", [])]
# Classic: a missing creature is added; an event that is no creature is not.
assert bosses(70) == [("Hierraya", [20])]