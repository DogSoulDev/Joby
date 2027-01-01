"""Downloads the data sources. A source that is down or returns garbage never breaks the
build: the next address is tried and, failing that, the last good copy is used.
"""
import csv
import gzip
import io
import json
import shutil
import urllib.request
import zipfile

WAGO_BUILDS = "https://wago.tools/api/builds"
# With hotfixes: Blizzard adds items and recipes that way without releasing a new client.
WAGO_TABLE = "https://wago.tools/db2/{table}/csv?build={build}&locale={locale}&useHotfixes=true"
PRODUCT = "wowf"
TABLES = {
    "SkillLineAbility": ("Spell", "SkillLine", "MinSkillLineRank", "TrivialSkillLineRankLow",
                         "TrivialSkillLineRankHigh", "AcquireMethod", "RaceMasks_0"),
    "SpellReagents": ("SpellID", "Reagent_0", "ReagentCount_0"),
    "SpellEffect": ("SpellID", "Effect", "EffectItemType", "EffectBasePointsF", "EffectTriggerSpell"),
    "SpellName": ("ID", "Name_lang"),
    "ItemSparse": ("ID", "Display_lang", "SellPrice", "BuyPrice", "VendorStackCount",
                   "OverallQualityID", "ItemLevel", "Bonding"),
    "Item": ("ID", "ClassID", "SubclassID"),
    "ItemEffect": ("ID", "TriggerType", "SpellID"),
    "ItemXItemEffect": ("ItemEffectID", "ItemID"),
    "Spell": ("ID", "Description_lang"),
    "SpellMisc": ("SpellID", "DurationIndex", "DifficultyID"),
    "SpellDuration": ("ID", "Duration"),
    "SpellCooldowns": ("SpellID", "RecoveryTime", "CategoryRecoveryTime"),
    "Map": ("ID", "MapName_lang", "LoadingScreenID"),
    "UiMap": ("ID", "Name_lang"),
    "AreaTable": ("ID", "AreaName_lang", "ParentAreaID", "FactionGroupMask"),
    "LoadingScreens": ("ID", "NarrowScreenFileDataID", "MainImageFileDataID"),
    "DungeonEncounter": ("ID", "Name_lang", "MapID", "DifficultyID", "OrderIndex"),
    "LFGDungeons": ("Name_lang", "ContentTuningID"),
    "ContentTuning": ("ID", "MinLevelSquish"),
}
# Tables whose names are also needed in English, kept in an "enUS" folder beside the others.
ENGLISH_TABLES = ("SpellName", "Spell", "ItemSparse", "Map", "UiMap", "AreaTable", "DungeonEncounter",
                  "LFGDungeons")
# Tables without names, taken from the English client: it receives the hotfixes first.
NAMELESS_TABLES = ("SkillLineAbility", "SpellReagents", "SpellEffect", "Item", "ItemEffect",
                   "ItemXItemEffect", "SpellMisc", "SpellDuration", "SpellCooldowns", "LoadingScreens", "ContentTuning")
# Names of hotfixed items the Spanish tables do not carry yet.
NAME_URL = "https://nether.wowhead.com/forever/tooltip/item/{id}?locale=6"
# English names of creatures the community database leaves unnamed.
NPC_NAME_URL = "https://nether.wowhead.com/forever/tooltip/npc/{id}?locale=0"
# Tables with fewer rows than the usual sanity limit.
SMALL_TABLES = {"SpellDuration": 30, "Map": 40, "UiMap": 40, "LoadingScreens": 40, "LFGDungeons": 30, "ContentTuning": 30}

FOREVER_URLS = (
    "https://codeload.github.com/foreverfraddons/forever-db/zip/refs/heads/main",
    "https://github.com/foreverfraddons/forever-db/archive/refs/heads/main.zip",
)

CLASSIC_LISTING = "https://api.github.com/repos/cmangos/classic-db/contents/Full_DB"
CLASSIC_FILES = (
    "https://raw.githubusercontent.com/cmangos/classic-db/master/Full_DB/{name}",
    "https://cdn.jsdelivr.net/gh/cmangos/classic-db@master/Full_DB/{name}",
)
CLASSIC_KNOWN_NAME = "ClassicDB_1_12_1_z2815.sql.gz"


def fetch(path, urls, check, report):
    """Refreshes the cached file at `path`; `check` raises when the content is not usable."""
    for url in urls:
        try:
            request = urllib.request.Request(url, headers={"User-Agent": "Joby-data-build"})
            with urllib.request.urlopen(request, timeout=600) as response:
                data = response.read()
            check(data)
        except Exception as error:  # any network or format problem means "try elsewhere"
            report.append("failed: %s (%s)" % (url, error))
            continue
        path.parent.mkdir(parents=True, exist_ok=True)
        partial = path.with_name(path.name + ".part")
        partial.write_bytes(data)
        partial.replace(path)
        report.append("updated: %s" % path.name)
        return path
    if path.is_file():
        report.append("using the cached copy of %s" % path.name)
        return path
    raise LookupError("no copy of %s available" % path.name)


def _check_table(columns, minimum=100):
    def check(data):
        rows = csv.reader(io.StringIO(data.decode("utf-8-sig")))
        header = next(rows)
        missing = [column for column in columns if column not in header]
        if missing or sum(1 for _ in rows) < minimum:
            raise ValueError("unexpected table, missing columns %s" % missing)
    return check


def _latest_build(data):
    return max(json.loads(data)[PRODUCT], key=lambda build: build["created_at"])["version"]


def _files():
    """(file inside a build folder, table, locale) of every client table."""
    for table in TABLES:
        yield table + ".csv", table, "enUS" if table in NAMELESS_TABLES else "esES"
    for table in ENGLISH_TABLES:
        yield "enUS/%s.csv" % table, table, "enUS"


def official(cache, report):
    """Folder with the client tables of the newest game build that is complete."""
    root = cache / "wago"
    try:
        builds = fetch(root / "builds.json", [WAGO_BUILDS], _latest_build, report)
        build = _latest_build(builds.read_bytes())
        for name, table, locale in _files():
            url = WAGO_TABLE.format(table=table, build=build, locale=locale)
            check = _check_table(TABLES[table], SMALL_TABLES.get(table, 100))
            fetch(root / build / name, [url], check, report)
        return root / build
    except LookupError as error:
        report.append(str(error))
    complete = [folder for folder in root.glob("*")
                if all((folder / name).is_file() for name, _, _ in _files())]
    if not complete:
        raise SystemExit("No official client data available: keeping the previous data.")
    newest = max(complete, key=lambda folder: int(folder.name.rsplit(".", 1)[-1]))
    report.append("using the cached build %s" % newest.name)
    return newest


def item_names(path, ids, report, url=NAME_URL):
    """Names of `ids` (Spanish items unless `url` says otherwise), remembered in `path` so each
    is asked for only once."""
    names = json.loads(path.read_text(encoding="utf-8")) if path.is_file() else {}
    for item_id in sorted(ids):
        if str(item_id) in names:
            continue
        try:
            request = urllib.request.Request(url.format(id=item_id), headers={"User-Agent": "Joby-data-build"})
            with urllib.request.urlopen(request, timeout=30) as response:
                name = json.loads(response.read())["name"]
        except Exception as error:  # the English name stays until a later build finds it
            report.append("no name for %d (%s)" % (item_id, error))
            continue
        names[str(item_id)] = name
    path.write_text(json.dumps(names, ensure_ascii=False, indent=0, sort_keys=True) + "\n",
                    encoding="utf-8", newline="\n")
    return {int(key): value for key, value in names.items()}


def _check_forever(data):
    names = zipfile.ZipFile(io.BytesIO(data)).namelist()
    if not any(name.endswith("ForeverDB/ForeverDB.toc") for name in names):
        raise ValueError("not a ForeverDB archive")


def forever(cache, report):
    """Folder with the extracted community database."""
    target = cache / "forever-db-main"
    try:
        archive = fetch(cache / "forever-db.zip", FOREVER_URLS, _check_forever, report)
    except LookupError as error:
        if (target / "ForeverDB").is_dir():
            report.append("using the extracted copy of ForeverDB")
            return target
        raise SystemExit("%s: keeping the previous data." % error)
    shutil.rmtree(target, ignore_errors=True)
    with zipfile.ZipFile(archive) as content:
        for name in content.namelist():
            parts = name.split("/")
            if len(parts) > 1 and parts[1].startswith("ForeverDB") and ".." not in parts:
                content.extract(name, cache)
    return target


def _check_classic(data):
    with gzip.open(io.BytesIO(data), "rt", encoding="utf-8", errors="replace") as dump:
        if "CREATE TABLE `npc_vendor`" not in dump.read():
            raise ValueError("not a classic database dump")


def classic(cache, report):
    """Path of the classic-era server database dump, or None: it is only a second opinion."""
    name = CLASSIC_KNOWN_NAME

    def latest(data):
        return max(entry["name"] for entry in json.loads(data) if entry["name"].endswith(".sql.gz"))

    try:
        listing = fetch(cache / "classic" / "listing.json", [CLASSIC_LISTING], latest, report)
        name = latest(listing.read_bytes())
    except LookupError as error:
        report.append(str(error))
    urls = [url.format(name=name) for url in CLASSIC_FILES]
    try:
        return fetch(cache / "classic" / "classic-db.sql.gz", urls, _check_classic, report)
    except LookupError as error:
        report.append(str(error))
        return None
