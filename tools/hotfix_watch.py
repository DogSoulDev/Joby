"""Opens a GitHub issue when Blizzard publishes new WoW: Forever hotfixes about professions.

It only reports: data never changes from prose. Nothing here is shipped in the addon.
`--dry-run` prints the issue instead of creating it.
"""
import html
import json
import re
import subprocess
import sys
import urllib.request
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / ".tools" / "py"))

# Blizzard keeps adding every hotfix to this one article.
ARTICLE = "https://news.blizzard.com/en-us/article/24315281/wow-forever-hotfixes"
TITLE = "Blizzard hotfixes "
PROFESSION_SECTIONS = re.compile(r"profession|camping|crafting", re.I)
PROFESSION_WORDS = re.compile(
    r"\b(recipes?|patterns?|plans|schematics?|formulas?|blueprints?|reagents?|craft\w*|professions?|"
    r"alchemy|blacksmithing|enchant\w*|engineering|tailoring|leatherworking|cooking|fishing|herb\w*|"
    r"mining|ore|skinning|first aid|camping|vendors?)\b|now requires? \d", re.I)
QUANTITY = re.compile(r"(\d+) ([A-Z][^,.()]*?)(?=\s*\(|\s*,|\s*\.|\s+and\b|\s+to craft\b|\s*$)")


def parse(page):
    """[(date, section, text)] for every line of the article, newest first as published."""
    entries, date, section = [], None, ""
    for heading, item in re.findall(
            r"<p\b[^>]*>\s*<strong>(.*?)</strong>\s*</p>|<li\b[^>]*>((?:(?!</?(?:li|ul)\b|<p\b).)*)", page, re.S):
        text = " ".join(html.unescape(re.sub(r"<[^>]+>", "", heading or item)).split())
        if not text:
            continue
        if item:
            if date:
                entries.append((date, section, text))
            continue
        try:
            date, section = datetime.strptime(text, "%B %d, %Y").date().isoformat(), ""
        except ValueError:
            section = text
    return entries


def relevant(section, text):
    return bool(PROFESSION_SECTIONS.search(section) or PROFESSION_WORDS.search(text))


def normal(name):
    return name.replace("\u2019", "'").strip().lower()


def mismatches(entries, recipes):
    """Quantities that differ from `recipes` ({recipe name: {reagent name: quantity}}).
    Only the newest hotfix about each reagent counts."""
    newest = {}
    for date, _, text in sorted(entries, key=lambda entry: entry[0], reverse=True):
        change = re.match(r"(.+?) now requires (.+)", text)
        if change and normal(change[1]) in recipes:
            for quantity, reagent in QUANTITY.findall(change[2]):
                newest.setdefault((change[1], reagent), (int(quantity), date))
    found = []
    for (recipe, reagent), (quantity, date) in newest.items():
        have = {name.rstrip("s"): count for name, count in recipes[normal(recipe)].items()}
        count = have.get(normal(reagent).rstrip("s"))
        if count != quantity:
            found.append((date, recipe, reagent, quantity, count))
    return sorted(found)


def load_recipes():
    from lupa import lua51

    load = lua51.LuaRuntime(unpack_returned_tuples=True).eval("""function(code)
        local out = {}
        -- Each file adds its table in several blocks.
        assert(loadstring(code))("Joby", { Data = { add = function(_, build)
            for key, value in pairs(build()) do out[key] = value end
        end } })
        return out
    end""")

    def data(name):
        return load((ROOT / "Joby" / "Data" / (name + ".lua")).read_text(encoding="utf-8"))

    items, names, recipes = data("EnItems"), data("EnRecipes"), {}
    for recipe_id, recipe in data("Recipes").items():
        english = names[recipe_id]
        if english and recipe.re:
            flat = list(recipe.re.values())
            recipes[normal(english.n)] = {normal(items[item].n): count
                                          for item, count in zip(flat[::2], flat[1::2]) if items[item]}
    return recipes


def issue(entries, reported, recipes):
    """(title, body) for what is newer than `reported`, or None. The first time, only the latest day."""
    if not entries:
        raise ValueError("no hotfixes found: has the article changed its layout?")
    latest = max(date for date, _, _ in entries)
    news = [entry for entry in entries
            if (entry[0] > reported if reported else entry[0] == latest) and relevant(entry[1], entry[2])]
    if not news:
        return None
    lines = ["Blizzard ha publicado cambios que pueden afectar a las profesiones: " + ARTICLE, ""]
    differ = mismatches(entries, recipes)
    lines.append("## Cantidades que no coinciden con Joby")
    lines += ["- %s · **%s**: %s → Blizzard %d, Joby %s" % (date, recipe, reagent, quantity,
                                                          "no lo tiene" if count is None else count)
              for date, recipe, reagent, quantity, count in differ] or ["Ninguna."]
    lines += ["", "## Para revisar"]
    lines += ["- [ ] %s · %s%s" % (date, section + ": " if section else "", text) for date, section, text in news]
    # A zero-width space keeps text from the web from mentioning anybody.
    return TITLE + latest, "\n".join(lines).replace("@", "@\u200b")[:60000]


def gh(*arguments, text=None):
    return subprocess.run(["gh", *arguments], input=text, capture_output=True, check=True,
                          encoding="utf-8").stdout


def main():
    dry = "--dry-run" in sys.argv
    request = urllib.request.Request(ARTICLE, headers={"User-Agent": "Mozilla/5.0"})
    page = urllib.request.urlopen(request, timeout=60).read().decode("utf-8")
    titles = [] if dry else [entry["title"] for entry in json.loads(
        gh("issue", "list", "--state", "all", "--limit", "200", "--json", "title"))]
    reported = max((title[len(TITLE):] for title in titles if title.startswith(TITLE)), default=None)
    found = issue(parse(page), reported, load_recipes())
    if not found:
        print("Nothing new about professions")
    elif dry:
        sys.stdout.reconfigure(encoding="utf-8")
        print(*found, sep="\n")
    else:
        print(gh("issue", "create", "--title", found[0], "--body-file", "-", text=found[1]))


if __name__ == "__main__":
    main()
