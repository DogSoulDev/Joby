"""The hotfix watcher reads the article, compares quantities and reports each day once."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))

import hotfix_watch as watch  # noqa: E402

PAGE = """
<p><strong><span style="color:#daa520">December 18, 2026</span></strong></p>
<p><strong>Professions</strong></p>
<ul><li>Alchemy<ul>
<li>Flask of the Titans now requires 20 Gromsblood (was 30) and 6 Stonescale Oil (was 10).</li>
<li>Elixir of Sages now requires 3 Dreamfoil (was 4) and a Crystal Vial.</li></ul></li></ul>
<p><strong>Classes</strong></p>
<ul><li>Sap no longer hurts @everyone.</li></ul>
<p><strong>December 9, 2026</strong></p>
<ul><li>Flask of the Titans now requires 30 Gromsblood.</li></ul>
"""
RECIPES = {"flask of the titans": {"gromsblood": 20, "stonescale oil": 10}, "elixir of sages": {"dreamfoil": 3}}

# The shipped data must load whole, or every comparison passes by comparing nothing.
shipped = watch.load_recipes()
assert len(shipped) > 1500
assert shipped["flask of the titans"]["gromsblood"] > 0

entries = watch.parse(PAGE)
assert [entry[0] for entry in entries].count("2026-12-09") == 1
assert ("2026-12-18", "Classes", "Sap no longer hurts @everyone.") in entries
# The older 30 Gromsblood is superseded; only the oil is wrong.
assert watch.mismatches(entries, RECIPES) == [("2026-12-18", "Flask of the Titans", "Stonescale Oil", 6, 10)]

title, body = watch.issue(entries, None, RECIPES)
assert title == "Blizzard hotfixes 2026-12-18"
assert "Elixir of Sages" in body and "Sap" not in body and "2026-12-09" not in body
assert watch.issue(entries, "2026-12-18", RECIPES) is None
assert "Flask" in watch.issue(entries, "2026-12-09", RECIPES)[1]
try:
    watch.issue([], None, RECIPES)
except ValueError:
    pass
else:
    raise AssertionError("a changed page must fail loudly")
