"""Builds Joby's bundled data files by contrasting several sources:

* the game client tables (official; names, reagents, skill thresholds, yields, prices),
* the ForeverDB community database (GPL-3.0; where things are found),
* the cMaNGOS classic database (second opinion on vendors, trainers and drops).

Only what the addon needs is extracted. Run from anywhere:

    python tools/build_data.py [path-to-forever-db]

Existing data files are only replaced when the new data passes validation.
"""
import json
import re
import shutil
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / ".tools" / "py"))
sys.path.insert(0, str(ROOT / "tools"))
from lupa import lua51  # noqa: E402

import camp  # noqa: E402
import sources  # noqa: E402
from classic import Classic  # noqa: E402
from official import Official  # noqa: E402
from routes import best_zones, skinning  # noqa: E402

CACHE = ROOT / ".tools" / "data"
OUTPUT = ROOT / "Joby" / "Data"
ADDON = OUTPUT.parent
BASELINE = ROOT / "tools" / "baseline_client_spells.json"
SPANISH_NAMES = ROOT / "tools" / "names_esES.json"
BOSS_NAMES = ROOT / "tools" / "names_boss.json"
# Client encounters the database lists under the names of who is fought: Ravus and Darlissa.
COVERED_ENCOUNTERS = {3485}

# How much a "where to get it" fact can be trusted.
UNVERIFIED, CONTRASTED, SEEN_IN_GAME = 0, 1, 2
CLASSIC_NOTICE = """Vendor, trainer, drop and skinning data is cross-checked against the
cMaNGOS classic database, https://github.com/cmangos/classic-db, licensed under the
GNU General Public License v3.0.
"""

# Durotar, Mulgore, Orgrimmar, Thunder Bluff and Undercity.
HORDE_MAPS = {1411, 1412, 1454, 1456, 1458}
SKILLS = {129, 164, 165, 171, 182, 185, 186, 197, 202, 333, 356, 393}
MAX_DROPS = 8
MAX_VENDORS = 8
MAX_NODES = 6
MAX_MAPS = 3
MAX_POINTS = 24
CHUNK = 200
NOTICES = ("LICENSE-DATA.txt", "LICENSE-AllTheThings.txt", "LICENSE-pfQuest.txt", "LICENSE-DropTables.txt")
MINIMUMS = {"recipes": 1500, "items": 2000, "npcs": 1000, "objects": 50, "maps": 30, "dungeons": 20, "ranks": 12,
            "camps": 30}
# The campfire is recognised by how long one rests by it, other features by their shared cooldown.
CAMP_REST_SPELL, CAMP_COOLDOWN_SPELL = 1229739, 1308027
# Winter Veil vendors in Smokywood Pastures.
SEASONAL_VENDORS = {13433, 13435}
# Item class and subclasses of what is gathered: ore and stone, herbs, leather.
TRADE_GOODS, LEATHER = 7, 6
NODE_GOODS = {"m": 7, "h": 9}
# Alterac Valley, Warsong Gulch and Arathi Basin are no place to gather in.
BATTLEGROUNDS = {1459, 1460, 1461}
RECIPE_CLASS = 9
# What counts as a catch among everything classic fishing gives: fish, quest fish and
# bloated fish, leaving out potions, weapons and trophies.
FISH_KINDS = {(7, 8), (7, 11), (0, 5), (0, 8), (12, 0), (15, 4)}
# Rarer drops from ordinary dungeon enemies are world drops, not worth a visit.
MIN_TRASH_CHANCE = 1
# Instances from this map id on were added by Forever.
FIRST_NEW_INSTANCE = 2950
MAX_BOSS_LEVEL = 63
# Classic raids: unobtainable for as long as Forever does not list them among its instances.
CLASSIC_RAIDS = {309, 409, 469, 509, 531, 533}
# Zul'Gurub materials the community database places outdoors.
CLOSED_ITEMS = {19726: 309, 19774: 309}
# Developer leftovers the client still carries.
NOT_IN_GAME = re.compile(r"DEPRECATED|TESTING|\bTEST\b|Fishing Location")
# Season of Discovery materials with no way to get them in Forever, and a deprecated one.
LEFTOVER_ITEMS = {23567, 213370, 213373, 213378, 213381, 239016, 239017,
                  # Dreamscale: skinned from the Emerald Dragons, which are not in Forever.
                  20381}
# Aisarra Praderanoche trades the patterns of these sets for essences or a seal.
SET_VENDOR = 264797
SET_PATTERN = re.compile(r"^(?:Pattern|Plans): .*\b(?:Justice|Glory|Conviction|Grimstitch|Spiritcaller|"
                         r"Wildstalker's|Manaflare|Grovekeeper|Demonheart)\b")
# Catches the classic database does not know: item -> zone maps.
FOREVER_FISHING = {251524: [1433]}
# Ways to get a material that no source table records (HOW_* in the locales).
BONUS_FINDS = (249274, 249391, 249399, 249424, 249425, 249426, 249427, 249428, 249429)
HOW = {**{item_id: "BONUS" for item_id in BONUS_FINDS},
       15409: "SALT", 15410: "ONYXIA", 248822: "LOTUS", 274030: "ESSENCE",
       273295: "STEAKS", 251524: "WHIMSYFIN"}
# Herb seeds, by tier: a bonus from herb nodes that no recipe consumes.
SEEDS = (268415, 268416, 268417, 268418)
HOW.update(dict.fromkeys(SEEDS, "SEED"))
# The Seed Hybridizer no longer takes the highest tier (hotfix of 19 November 2026).
HOW[268418] = "SEED_SCARCE"
# Boss drops only Wowhead has: {item: (npc, chance %)}.
BOSS_FINDS = {266138: (247207, 0.08), 266141: (261809, 0.08)}
# Nodes the database leaves in English, and the herb that names them.
NODE_HERBS = {657410: 248821, 657411: 248823}


class Database:
    def __init__(self, source, locale="esES"):
        self.lua = lua51.LuaRuntime(unpack_returned_tuples=True, max_memory=1024 ** 3)
        self.env, self._run = self.lua.eval("""function()
            local env = {setmetatable = setmetatable}
            local function run(code, name, ns)
                local chunk = assert(loadstring(code, name))
                setfenv(chunk, env)
                debug.sethook(function() error("external database instruction limit exceeded") end,
                    "", 100000000)
                return chunk(name, ns)
            end
            return env, run
        end""")()
        for folder in ("ForeverDB", "ForeverDB_Full", "ForeverDB_Locales"):
            self._load(source / folder, folder)
        self.core = self.env.ForeverDB
        self.full = self.env.ForeverDBFull
        # The database's own names are the English ones.
        self.locale = self.env.ForeverDBLocale.loc[locale] if locale != "enUS" else None

    def run(self, code, name, namespace):
        if code.startswith("\x1b"):
            raise ValueError("external Lua bytecode is not allowed")
        return self._run(code, name, namespace)

    def _load(self, base, folder):
        namespace = self.lua.table()
        for line in next(base.glob("*.toc")).read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if line.endswith(".lua"):
                path = (base / line.replace("\\", "/")).resolve()
                if not path.is_relative_to(base.resolve()):
                    raise ValueError("database manifest references a file outside its directory: " + line)
                if "API" not in line:
                    self.run(path.read_text(encoding="utf-8"), folder, namespace)

    def row(self, table, key):
        data = self.full[table] if self.full[table] is not None else self.core[table]
        return data[key] if data is not None else None

    def name(self, kind, key, fallback=None):
        table = self.locale[kind] if self.locale is not None else None
        value = table[key] if table is not None else None
        return value or fallback


def array(table):
    if table is None:
        return []
    return [table[i] for i in range(1, len(table) + 1)]


def pairs_of(table):
    values = array(table)
    return list(zip(values[::2], values[1::2]))


class Builder:
    def __init__(self, db, official, classic=None, boss_names=None):
        self.db, self.official, self.classic = db, official, classic
        # Creature id -> name, for bosses the database leaves unnamed.
        self.boss_names = boss_names or {}
        self.stats = Counter()
        self.recipes, self.items, self.npcs, self.objects = {}, {}, {}, {}
        self.quests, self.maps, self.gathered, self.fished = {}, {}, {}, {}
        self.fished_anywhere = {}
        self.instances = {key: value for key, value in db.core.inst.items()}

    # --- world entities ---

    def map_name(self, ui_map):
        if ui_map not in self.maps:
            row = self.db.row("uimap", ui_map)
            fallback = row[1] if row is not None and not isinstance(row, str) else row
            name = self.db.name("uimap", ui_map, fallback) or self.official.zone_names.get(ui_map)
            if not name:
                return None
            self.maps[ui_map] = name
        return self.maps[ui_map]

    def positions(self, key, limit):
        spawns = self.db.row("spz", key)
        if spawns is None:
            return []
        found = []
        for ui_map, flat in spawns.items():
            points = pairs_of(flat)
            if points and self.map_name(ui_map):
                found.append((len(points), ui_map, points))
        found.sort(key=lambda entry: (-entry[0], entry[1]))
        result = []
        for _, ui_map, points in found[:MAX_MAPS]:
            step = max(1, -(-len(points) // limit))
            result.append([ui_map] + [value for point in points[::step] for value in point])
        return result

    def instance_of(self, key):
        for spawn in array(self.db.row("spw", key)):
            instance = self.instances.get(spawn[1])
            if instance is not None:
                # Same name as the dungeon's entry, which is how the addon finds its entrance.
                return (self.official.map_names.get(spawn[1])
                        or self.db.name("map", spawn[1], instance.n))
        return None

    def npc(self, npc_id, limit=MAX_POINTS):
        if npc_id not in self.npcs:
            row = self.db.row("npc", npc_id)
            if row is None:
                return None
            key = "c%d" % npc_id
            entry = {"n": self.db.name("npc", npc_id, row[1])}
            sub = self.db.name("npcsub", npc_id, row[2])
            if sub:
                entry["s"] = sub
            if row[3]:
                entry["a"], entry["b"] = row[3], row[4] or row[3]
            if row[5]:
                entry["r"] = row[5]
            friend = self.db.row("nfac", npc_id)
            if friend:
                entry["f"] = friend
            positions = self.positions(key, limit)
            if positions:
                entry["p"] = positions
            dungeon = self.instance_of(key)
            if dungeon:
                entry["dg"] = dungeon
            self.npcs[npc_id] = entry
        return self.npcs[npc_id]

    def friendly_npc(self, npc_id):
        """NPCs an Alliance player can talk to (vendors, trainers, quest givers)."""
        friend = self.db.row("nfac", npc_id)
        if friend == "H":
            return False
        entry = self.npc(npc_id)
        if entry is None:
            return False
        # Neutral on paper, but out of reach when they only stand in Horde land.
        spots = entry.get("p")
        return not (spots and friend != "A" and all(spot[0] in HORDE_MAPS for spot in spots))

    def level(self, kind, npc_id, key, seen=False):
        """Reliability of "this creature offers `key`", where kind names a classic table."""
        agrees = self.classic is not None and npc_id in getattr(self.classic, kind).get(key, ())
        level = SEEN_IN_GAME if seen else CONTRASTED if agrees else UNVERIFIED
        self.stats["%s level %d" % (kind, level)] += 1
        return level

    def friendly_offers(self, kind, key, listed, seen=False):
        """Vendors or trainers with their reliability, most reliable first.

        When the community database knows none, the classic one fills the gap.
        """
        npcs = [npc for npc in listed if self.friendly_npc(npc)]
        if not npcs and self.classic is not None:
            npcs = [npc for npc in getattr(self.classic, kind).get(key, ())
                    if self.friendly_npc(npc) and self.npcs[npc].get("p")]
            levels = dict.fromkeys(npcs, UNVERIFIED)
            self.stats["%s filled from classic" % kind] += bool(npcs)
        else:
            levels = {npc: self.level(kind, npc, key, seen) for npc in npcs}
        npcs.sort(key=lambda npc: (-levels[npc], not self.npcs[npc].get("p"), npc))
        npcs = npcs[:MAX_VENDORS]
        return npcs, [levels[npc] for npc in npcs]

    def object(self, object_id):
        if object_id not in self.objects:
            row = self.db.row("obj", object_id)
            if row is None:
                return None
            entry = {"n": self.db.name("obj", object_id, row[1])}
            if NOT_IN_GAME.search(row[1]) or NOT_IN_GAME.search(entry["n"]):
                return None
            herb = self.official.items.get(NODE_HERBS.get(object_id))
            if herb:
                entry["n"] = herb["n"]
            positions = self.positions("o%d" % object_id, MAX_POINTS)
            if positions:
                entry["p"] = positions
            dungeon = self.instance_of("o%d" % object_id)
            if dungeon:
                entry["dg"] = dungeon
            node = self.db.row("gnode", object_id)
            if node is not None:
                entry["k"] = node.k
                if node.sk:
                    entry["sk"] = node.sk
            self.objects[object_id] = entry
        return self.objects[object_id]

    def quest(self, quest_id):
        if quest_id not in self.quests:
            row = self.db.row("quest", quest_id)
            flags = self.db.row("qflag", quest_id) or ""
            if row is None or "H" in flags or "u" in flags or self.db.row("qgone", quest_id):
                return None
            entry = {"n": self.db.name("quest", quest_id, row[1]), "l": row[2] or 0}
            givers = []
            for key in array(self.db.row("qg", quest_id)):
                kind, number = key[0], int(key[1:])
                if kind == "c" and self.friendly_npc(number):
                    givers.append(key)
                elif kind == "o" and self.object(number):
                    givers.append(key)
            if givers:
                entry["g"] = givers[:3]
            self.quests[quest_id] = entry
        return self.quests[quest_id]

    # --- items and their sources ---

    def drops(self, item_id):
        candidates = []
        # The source data also lists vendors as droppers of their own stock.
        vendors = set(array(self.db.row("vend", item_id)))
        for table, kind in (("drop", "c"), ("odrop", "o"), ("idrop", "i")):
            values = array(self.db.row(table, item_id))
            for source, chance in zip(values[::2], values[1::2]):
                if kind == "c" and source in vendors:
                    continue
                seen = self.db.row("seen", "%s%d" % (kind, source))
                candidates.append((chance, seen is not None and seen[item_id] is not None, kind, source))
        total = len(candidates)
        candidates.sort(key=lambda c: (-c[0], not c[1], c[2], c[3]))
        chosen = []
        for chance, confirmed, kind, source in candidates:
            if len(chosen) == MAX_DROPS:
                break
            if kind == "c":
                entry = self.npc(source)
            elif kind == "o":
                entry = self.object(source)
            else:
                # With its own sources: "it comes in a clam" is useless without where clams drop.
                self.item(source)
                entry = self.items.get(source)
            if entry is not None and (kind == "i" or entry.get("p") or entry.get("dg")):
                if kind == "c":
                    level = self.level("drops", source, item_id, confirmed)
                else:
                    level = SEEN_IN_GAME if confirmed else UNVERIFIED
                chosen.append(["%s%d" % (kind, source), round(chance / 100, 1), level])
        return chosen, total

    def item(self, item_id, with_sources=True):
        entry = self.items.get(item_id)
        if entry is None:
            row = self.db.row("item", item_id)
            client = self.official.items.get(item_id)
            # What the current client does not describe is no longer (or not yet) in the game.
            if client is None or not client["n"] or item_id in LEFTOVER_ITEMS or NOT_IN_GAME.search(client["n"]):
                return None
            if row is not None and item_id in self.official.untranslated:
                client = dict(client, n=self.db.name("item", item_id, client["n"]))
            if row is None:
                # Too new for the community database: the client alone describes it.
                entry = {"n": client["n"], "q": client["q"], "l": client["l"], "c": client["c"], "sc": client["sc"]}
                if client["sell"]:
                    entry["sell"] = client["sell"]
            else:
                entry = {"n": self.db.name("item", item_id, row[1]), "q": row[2] or 1, "l": row[4] or 0,
                         "c": row[5] or 0, "sc": row[6] or 0}
                if row[8]:
                    entry["ic"] = row[8]
                price = self.db.row("iprice", item_id)
                if price is not None and price[2]:
                    entry["sell"] = price[2]
            for field in ("n", "q", "l", "sell"):
                value = client[field]
                if (value or field == "q") and value != entry.get(field):
                    self.stats["item %s corrected by the client" % field] += 1
                    entry[field] = value
            if client["bop"]:
                entry["bop"] = True
            self.items[item_id] = entry
        if with_sources and not entry.get("_done"):
            entry["_done"] = True
            self.sources(item_id, entry)
        return entry

    def sources(self, item_id, entry):
        vendors, levels = self.friendly_offers("vendors", item_id, array(self.db.row("vend", item_id)))
        if vendors:
            entry["v"], entry["vx"] = vendors, levels
            price = self.db.row("iprice", item_id)
            client = self.official.items.get(item_id)
            if client is not None and client["buy"]:
                entry["buy"] = client["buy"]
            elif price is not None and price[1]:
                entry["buy"] = -(-price[1] // (price[3] or 1))
        drops, total = self.drops(item_id)
        if drops:
            entry["d"] = drops
            entry["dn"] = total
        skin = []
        for npc, chance in pairs_of(self.db.row("skin", item_id)):
            if self.npc(npc) and (self.npcs[npc].get("p") or self.npcs[npc].get("dg")):
                skin.append([npc, round(chance / 100, 1), self.level("skins", npc, item_id)])
        if skin:
            entry["sk"] = sorted(skin, key=lambda s: -s[1])[:MAX_DROPS]
        nodes = [node for node in self.gathered.get(item_id, []) if self.object(node)]
        nodes.sort(key=lambda node: (not self.objects[node].get("p"), node))
        # Death Lotus has no node of its own: the listed ones would mislead.
        if nodes and HOW.get(item_id) != "LOTUS":
            unique = {}
            for node in nodes:
                unique.setdefault(self.objects[node]["n"], node)
            entry["g"] = list(unique.values())[:MAX_NODES]
        if item_id in self.fished:
            entry["fz"] = self.fished[item_id]
        if item_id in self.fished_anywhere:
            entry["fa"] = self.fished_anywhere[item_id]
        if item_id in HOW:
            entry["how"] = HOW[item_id]
        reachable = any(self.objects[node].get("p") or self.objects[node].get("dg") for node in nodes)
        if not reachable and not any(field in entry for field in ("v", "d", "sk", "fz", "how")):
            if self.only_in_closed_raids(item_id):
                entry["na"] = True
        if item_id in CLOSED_ITEMS:
            entry["na"] = True

    def only_in_closed_raids(self, item_id):
        """Whether every known source of an item is in a raid that has not opened."""
        keys = ["%s%d" % (kind, source)
                for table, kind in (("drop", "c"), ("skin", "c"), ("odrop", "o"))
                for source in array(self.db.row(table, item_id))[::2]]
        keys += ["o%d" % node for node in self.gathered.get(item_id, [])]
        places = {spawn[1] for key in keys for spawn in array(self.db.row("spw", key))}
        return bool(places) and places <= CLASSIC_RAIDS and not places & set(self.instances)

    def prune_closed(self):
        """Drops what only a closed raid gives, and the recipes that cannot be made without it."""
        closed = {item_id for item_id, entry in self.items.items() if entry.get("na")}
        while True:
            dead = [spell for spell, recipe in self.recipes.items()
                    if closed.intersection(recipe.get("re", ())[::2])
                    or (recipe.get("i") and closed.issuperset(recipe["i"])
                        and not recipe.get("t") and not recipe.get("k"))]
            if not dead:
                break
            for spell in dead:
                product = self.recipes.pop(spell).get("m")
                entry = self.items.get(product)
                if (entry and not any(field in entry for field in ("v", "d", "sk", "g", "fz", "how"))
                        and all(other.get("m") != product for other in self.recipes.values())):
                    closed.add(product)
                self.stats["recipes of closed raids, dropped"] += 1
        for recipe in self.recipes.values():
            if "i" in recipe:
                recipe["i"] = [item_id for item_id in recipe["i"] if item_id not in closed]
                if not recipe["i"]:
                    del recipe["i"]
        for item_id in closed:
            del self.items[item_id]
        self.stats["items of closed raids, dropped"] = len(closed)

    # --- recipes, quests, disenchanting ---

    def index_nodes(self):
        for object_id, node in self.db.core.gnode.items():
            for item_id in array(node.i):
                self.gathered.setdefault(item_id, []).append(object_id)
        # The database records seeds among what the object drops, not as the node's harvest.
        for item_id in SEEDS:
            for object_id in array(self.db.row("odrop", item_id))[::2]:
                node = self.db.row("gnode", object_id)
                if node is not None and node.k == "h" and object_id not in self.gathered.get(item_id, []):
                    self.gathered.setdefault(item_id, []).append(object_id)

    def index_fishing(self):
        """Zones where open water gives each fish. The community database has none of this."""
        for item_id, maps in FOREVER_FISHING.items():
            self.fished[item_id] = [ui_map for ui_map in maps if self.map_name(ui_map)]
        if self.classic is None:
            return
        zones = {}
        for ui_map, name in sorted(self.official.zone_names.items(), reverse=True):
            if ui_map not in HORDE_MAPS:
                zones[name] = ui_map
        # Every water with its own catches, by zone.
        waters = {}
        for area in set().union(*self.classic.fishing.values()):
            waters.setdefault(zones.get(self.official.area_zones.get(area)), set()).add(area)
        for item_id, areas in self.classic.fishing.items():
            client = self.official.items.get(item_id)
            row = self.db.row("item", item_id)
            if client is None or row is None or client["q"] == 0 or (row[5], row[6]) not in FISH_KINDS:
                continue
            found = {zones.get(self.official.area_zones.get(area)) for area in areas} - {None}
            maps = [ui_map for ui_map in found if self.map_name(ui_map)]
            if maps:
                self.fished[item_id] = sorted(maps, key=self.map_name)
            # Anywhere: the zone's general water and every part with its own catches give it.
            anywhere = [ui_map for ui_map in maps
                        if waters[ui_map] <= areas and waters[ui_map] & self.official.root_areas]
            if anywhere:
                self.fished_anywhere[item_id] = sorted(anywhere)

    def index_rewards(self):
        rewards = {}
        for quest_id, row in self.db.core.qrw.items():
            # {money, XP, choice item ids, fixed item ids}
            for item_id in array(row[3]) + array(row[4]):
                rewards.setdefault(item_id, set()).add(quest_id)
        return rewards

    def build_recipes(self):
        rewards = self.index_rewards()
        for spell, row in self.db.core.recipe.items():
            if row.s not in SKILLS:
                continue
            client = self.official.recipes.get(spell)
            if client is None:
                self.stats["recipes not in the client, dropped"] += 1
                continue
            spell_row = self.db.row("spell", spell)
            community = self.db.name("spell", spell, spell_row.n if spell_row is not None else None)
            name = self.official.spell_names.get(spell) or community
            if not name:
                continue
            self.stats["recipe names corrected by the client"] += name != community
            entry = {"n": name, "s": row.s, "l": row.l or 0, "y": row.y or 0, "g": row.g or 0, "r": row.r or 0}
            if client["r"] > 0:
                self.stats["recipe thresholds corrected by the client"] += (
                    (entry["y"], entry["r"]) != (client["y"], client["r"]))
                entry["y"], entry["r"] = client["y"], client["r"]
                entry["g"] = (client["y"] + client["r"]) // 2
            if row.k:
                entry["k"] = row.k
            if client.get("a"):
                entry["a"] = 1
            product = client.get("m") or row.m
            listed = dict(row.re.items()) if row.re is not None else {}
            wanted = client.get("re") or listed
            self.stats["recipe reagents corrected by the client"] += wanted != listed
            if not all([self.item(item_id) for item_id in ([product] if product else []) + list(wanted)]):
                self.stats["recipes with items not in the client, dropped"] += 1
                continue
            if product:
                entry["m"] = product
                if client.get("c", 1) > 1:
                    entry["c"] = client["c"]
            reagents = [value for pair in sorted(wanted.items()) for value in pair]
            if reagents:
                entry["re"] = reagents
            trainers, levels = self.friendly_offers("trainers", spell, array(row.t), bool(row.k))
            if trainers:
                entry["t"], entry["tx"] = trainers, levels
            taught_by = []
            for item_id in array(row.i):
                if self.item(item_id):
                    taught_by.append(item_id)
                    quests = [quest for quest in sorted(rewards.get(item_id, ())) if self.quest(quest)]
                    if quests:
                        self.items[item_id]["qr"] = quests[:3]
            if taught_by:
                entry["i"] = taught_by
            self.recipes[spell] = entry

    def build_client_recipes(self):
        """Recipes a patch added that the community database does not list yet.

        The client also carries unused recipes from other game versions, so only what
        appeared after the baseline was taken counts.
        """
        candidates = {spell for spell, data in self.official.recipes.items()
                      if spell not in self.recipes and data.get("re")}
        if not BASELINE.is_file():
            BASELINE.write_text(json.dumps(sorted(candidates)) + "\n", encoding="utf-8")
        for spell in sorted(candidates - set(json.loads(BASELINE.read_text(encoding="utf-8")))):
            data = self.official.recipes[spell]
            product = self.official.items.get(data.get("m"))
            name = self.official.spell_names.get(spell) or product and product["n"]
            reagents = [value for item_id, count in sorted(data["re"].items())
                        if self.item(item_id) for value in (item_id, count)]
            if not name or len(reagents) != 2 * len(data["re"]) or data.get("m") and not self.item(data["m"]):
                continue
            entry = {"n": name, "s": data["s"], "l": data["l"], "y": data["y"], "r": data["r"],
                     "g": (data["y"] + data["r"]) // 2, "re": reagents}
            if data.get("a"):
                entry["a"] = 1
            if data.get("m"):
                entry["m"] = data["m"]
                if data["c"] > 1:
                    entry["c"] = data["c"]
            trainers, levels = self.friendly_offers("trainers", spell, [])
            if trainers:
                entry["t"], entry["tx"] = trainers, levels
            taught_by = [item_id for item_id in sorted(self.official.taught_by.get(spell, ())) if self.item(item_id)]
            if taught_by:
                entry["i"] = taught_by
            self.recipes[spell] = entry
            self.stats["recipes added from the client"] += 1

    def build_camps(self):
        """What each craftable camp feature does: {recipe spell: {d = text, f = slots}}.

        A campfire says how long one has to stay by it; every other feature, that all of
        them share one cooldown.
        """
        camps = {}
        for spell, recipe in sorted(self.recipes.items()):
            for use in self.official.uses.get(recipe.get("m"), ()):
                template = self.official.spell_texts.get(use, "")
                fire = "$%dd" % CAMP_REST_SPELL in template
                if not fire and "$%dd" % CAMP_COOLDOWN_SPELL not in template:
                    continue
                entry = {}
                text = camp.render(template, use, self.official.values, self.official.durations,
                                   CAMP_COOLDOWN_SPELL)
                if text:
                    entry["d"] = text
                else:
                    self.stats["camp descriptions not understood"] += 1
                if fire:
                    entry["f"] = int(self.official.values[use][0])
                camps[spell] = entry
                break
        return camps

    def spawns(self, key):
        """{zone: how many places} of a creature or object."""
        found = {}
        for ui_map, flat in (self.db.row("spz", key) or {}).items():
            points = pairs_of(flat)
            if points and self.map_name(ui_map):
                found[ui_map] = len(points)
        return found

    def build_routes(self):
        """Zones of every herb and vein ("h", "m") and of skinnable beasts by level ("s")."""
        closed = BATTLEGROUNDS | {ui_map for ui_map, side in self.official.zone_factions.items() if side == "H"}
        harvest = {}
        for item_id, nodes in self.gathered.items():
            client = self.official.items.get(item_id)
            if client is None or client["c"] != TRADE_GOODS or item_id not in self.items:
                continue
            for node_id in nodes:
                node = self.db.row("gnode", node_id)
                if node is not None and client["sc"] == NODE_GOODS.get(node.k):
                    harvest[node_id] = min(item_id, harvest.get(node_id, item_id))
        result = {}
        for kind in NODE_GOODS:
            byname = {}
            for node_id in sorted(harvest):
                node = self.db.row("gnode", node_id)
                if node.k != kind or not node.sk or not self.object(node_id):
                    continue
                entry = byname.setdefault(self.objects[node_id]["n"],
                                          {"n": node_id, "sk": node.sk, "i": harvest[node_id], "z": Counter()})
                entry["z"].update(self.spawns("o%d" % node_id))
            found = [dict(entry, z=best_zones(entry["z"], closed)) for entry in byname.values()]
            result[kind] = sorted((entry for entry in found if entry["z"]),
                                  key=lambda entry: (entry["sk"], entry["n"]))
        leathers = {}
        for item_id in sorted(self.items):
            client = self.official.items.get(item_id)
            if client is not None and client["c"] == TRADE_GOODS and client["sc"] == LEATHER:
                for npc_id, chance in pairs_of(self.db.row("skin", item_id)):
                    # What the creature gives most often, not its rare hide.
                    if chance > leathers.get(npc_id, (0, 0))[0]:
                        leathers[npc_id] = (chance, item_id)
        creatures = []
        for npc_id, (_, item_id) in sorted(leathers.items()):
            row = self.db.row("npc", npc_id)
            # Elites and rares are not farmed, and neither is what is inside an instance.
            if row is None or not row[3] or row[5] or self.instance_of("c%d" % npc_id):
                continue
            places = self.spawns("c%d" % npc_id)
            if places:
                creatures.append(((row[3] + (row[4] or row[3])) // 2, item_id, places))
        result["s"], result["zl"] = skinning(creatures, closed)
        return result

    def mark_set_vendor(self):
        if not self.friendly_npc(SET_VENDOR):
            return
        for recipe in self.recipes.values():
            for item_id in recipe.get("i", ()):
                if SET_PATTERN.match(self.official.english_names.get(item_id, "")):
                    entry = self.items[item_id]
                    entry["v"], entry["vx"], entry["how"] = [SET_VENDOR], [CONTRASTED], "SET"

    def boss_sources(self, dungeons):
        """Materials only the dungeon journal places on a boss get that boss as their source."""
        reagents = {item_id for recipe in self.recipes.values() for item_id in recipe.get("re", ())[::2]}
        for dungeon in dungeons.values():
            for boss in dungeon.get("b", ()):
                for item_id, chance in zip(boss.get("i", ())[::2], boss.get("i", ())[1::2]):
                    entry = self.items.get(item_id)
                    if (item_id not in reagents or not entry or "c" not in boss
                            or any(field in entry for field in ("v", "d", "sk", "g", "fz", "how"))):
                        continue
                    npc = self.npc(boss["c"])
                    if npc is None:
                        continue
                    npc.setdefault("dg", dungeon["n"])
                    entry["d"], entry["dn"] = [["c%d" % boss["c"], chance, UNVERIFIED]], 1

    def build_ranks(self):
        """Where each profession is learnt and raised: {skill: {step: rank}}.

        A rank is sold by trainers or, for some professions, taught by a book or a quest.
        """
        teaching = {spell: self.official.ranks[result] for spell, result in self.official.teaches.items()
                    if result in self.official.ranks}
        trainers, terms = defaultdict(dict), defaultdict(Counter)
        for npc_id, row in self.db.core.trainer.items():
            for spell, offer in row.s.items():
                rank = teaching.get(spell)
                if rank:
                    terms[rank][(offer[1], offer[3] or 0, offer[4] or 0)] += 1
                    entry = self.friendly_npc(npc_id) and self.npcs[npc_id]
                    # Some only stand inside a dungeon, without a point on any map.
                    if entry and (entry.get("p") or entry.get("dg")):
                        level = self.level("trainers", npc_id, spell)
                        trainers[rank][npc_id] = max(level, trainers[rank].get(npc_id, level))
        ranks = defaultdict(dict)
        for spell, rank in sorted(teaching.items()):
            skill, step = rank
            entry = ranks[skill].setdefault(step, {})
            if rank in terms:
                entry["cost"], required, level = terms[rank].most_common(1)[0][0]
                if required:
                    entry["req"] = required
                if level:
                    entry["lvl"] = level
            for item_id in sorted(getattr(self.classic, "books", {}).get(spell, ())):
                if self.item(item_id):
                    row = self.db.row("item", item_id)
                    entry.setdefault("i", []).append(item_id)
                    if row is not None and row[11]:
                        entry["req"] = row[11]
                        if row[3]:
                            entry["lvl"] = row[3]
            for quest_id in sorted(getattr(self.classic, "rewards", {}).get(spell, ())):
                if self.quest(quest_id):
                    extra, row = self.db.row("qx", quest_id), self.db.row("quest", quest_id)
                    entry.setdefault("q", []).append(quest_id)
                    if extra is not None and extra[14] is not None:
                        entry["req"] = extra[14][2]
                    if row[3]:
                        entry["lvl"] = row[3]
        for (skill, step), found in trainers.items():
            chosen = sorted(found, key=lambda npc: (-found[npc], npc))
            ranks[skill][step]["t"] = chosen
            ranks[skill][step]["tx"] = [found[npc] for npc in chosen]
        return dict(ranks)

    def build_quests(self):
        result = []
        for quest_id, row in self.db.core.qx.items():
            required = row[14]
            if required is not None and required[1] in SKILLS and self.quest(quest_id):
                entry = self.quests[quest_id]
                entry["s"] = required[1]
                entry["sv"] = required[2]
                self.chain(entry, quest_id, row)
                result.append(quest_id)
        return result

    def chain(self, entry, quest_id, row):
        """What a profession quest needs first, what rules it out, and whether it is a one-off."""
        for key, column in (("pa", 3), ("pn", 4), ("x", 5)):
            if array(row[column]):
                entry[key] = array(row[column])
        # Repeatable, seasonal, optional pointers and quests nobody can start are never pending.
        if set(self.db.row("qflag", quest_id) or "") & set("pebn"):
            entry["r"] = True

    def build_disenchant(self):
        rules, loot = [], {}
        for _, rule in sorted(self.db.core.drule.items()):
            values = array(rule)
            rules.append(values[:6])
            loot_id = values[5]
            if loot_id in loot:
                continue
            results = []
            for result in array(self.db.core.dloot[loot_id]):
                item_id, chance, low, high = array(result)
                if self.item(item_id):
                    results.append([item_id, round(chance / 100, 1), low, high])
            loot[loot_id] = results
        return rules, loot

    # --- dungeons and raids: only what matters to professions ---

    def instance_spawns(self):
        """Instance id -> keys ("c12", "o34") of what spawns inside."""
        table = self.db.full.spw if self.db.full.spw is not None else self.db.core.spw
        found = {}
        for key, spawns in table.items():
            for spawn in array(spawns):
                if spawn[1] in self.instances:
                    found.setdefault(spawn[1], set()).add(key)
        return found

    def chances(self, table, item_id):
        return {source: round(chance / 100, 1) for source, chance in pairs_of(self.db.row(table, item_id))}

    def boss_name(self, boss, npc_ids):
        names = []
        for npc_id in npc_ids:
            row = self.db.row("npc", npc_id)
            name = self.db.name("npc", npc_id, (row[1] if row is not None else None) or self.boss_names.get(npc_id))
            if name and name not in names:
                names.append(name)
        if not names and boss.e:
            encounter = self.db.core.enc[boss.e]
            names = [encounter[1]] if encounter is not None else []
        return " / ".join(names)

    def english_name(self, npc_id):
        row = self.db.row("npc", npc_id)
        return ((row[1] if row is not None else None) or self.boss_names.get(npc_id) or "").lower()

    def named_npcs(self, name, inside):
        """The creature called `name`, looking inside the instance first."""
        for candidates in (inside, self.db.core.npc):
            found = sorted(npc for npc in candidates if self.english_name(npc) == name.lower())
            if found:
                return found[:1]
        return []

    def instance_bosses(self, instance_id, instance, inside):
        """[(name, npc ids, loot pool)]: the database journal plus the fights only the client lists.
        Which bosses appear, and in what order, must not depend on the language."""
        new = instance_id >= FIRST_NEW_INSTANCE
        encounters = self.official.encounters.get(instance_id, [])
        order = {encounter_id: index for index, (encounter_id, _, _) in enumerate(encounters)}
        localized = {encounter_id: name for encounter_id, _, name in encounters}
        by_name = {english.lower(): encounter_id for encounter_id, english, _ in encounters}
        covered, found = set(COVERED_ENCOUNTERS), []
        for _, boss in sorted(instance.b.items()) if instance.b is not None else []:
            npc_ids = array(boss.n)
            matches = [by_name[name] for name in map(self.english_name, npc_ids) if name in by_name]
            if new and boss.e in order:
                matches.insert(0, boss.e)
            covered.update(matches)
            # New bosses have no translation in the database, but the client names their fight.
            name = localized[matches[0]] if new and matches else self.boss_name(boss, npc_ids)
            if name:
                found.append((order.get(matches[0]) if matches else None, name, npc_ids, array(boss.i)))
        for encounter_id, english, name in encounters:
            if encounter_id in covered:
                continue
            npc_ids = self.named_npcs(english, inside)
            # Classic lists also name events and chests, which are not creatures.
            if new or npc_ids:
                if npc_ids and not new:
                    name = self.db.name("npc", npc_ids[0], name)
                found.append((order[encounter_id], name, npc_ids, []))
        if new:
            found.sort(key=lambda entry: len(order) if entry[0] is None else entry[0])
        return [entry[1:] for entry in found]

    def boss_entry(self, name, npc_ids, loot, skins):
        entry = {"n": name}
        if npc_ids:
            entry["c"] = npc_ids[0]
        rows = [self.db.row("npc", npc_id) for npc_id in npc_ids]
        levels = [row[4] or row[3] for row in rows if row is not None and row[3]]
        levels = [level for level in levels if 0 < level <= MAX_BOSS_LEVEL]
        if levels:
            entry["l"] = max(levels)
        models = self.classic.models if self.classic is not None else {}
        model = next((models[npc_id] for npc_id in npc_ids if npc_id in models), None)
        if model:
            entry["m"] = model
        if loot:
            entry["i"] = loot
        skinned = {}
        for item_id, chances in skins.items():
            found = max([chances.get(npc_id, 0) for npc_id in npc_ids] or [0])
            if found > 0 and self.item(item_id):
                skinned[item_id] = found
        if skinned:
            entry["s"] = [value for item_id in sorted(skinned, key=lambda i: (-skinned[i], i))
                          for value in (item_id, skinned[item_id])]
        return entry

    def profession_items(self):
        """Items that teach a recipe and items a recipe consumes."""
        wanted = set()
        for recipe in self.recipes.values():
            wanted.update(recipe.get("i", ()))
            wanted.update(recipe.get("re", ())[::2])
        return wanted

    def relevant(self, item_id, wanted):
        if item_id in wanted:
            return True
        row = self.db.row("item", item_id)
        return row is not None and row[5] == RECIPE_CLASS and self.item(item_id) is not None

    def recipe_drops(self):
        """{item id: {source: chance}} of every recipe item that drops somewhere."""
        found = {}
        for item_id, row in self.db.core.item.items():
            if row[5] == RECIPE_CLASS:
                chances = self.chances("drop", item_id)
                if chances:
                    found[item_id] = chances
        return found

    def build_dungeons(self):
        wanted = self.profession_items()
        recipe_drops = self.recipe_drops()
        rewards = self.index_rewards()
        quest_items = {}
        for item_id, quests in rewards.items():
            if item_id in wanted:
                for quest_id in quests:
                    quest_items.setdefault(quest_id, []).append(item_id)
        drops = {item_id: self.chances("drop", item_id) for item_id in wanted}
        chests = {item_id: self.chances("odrop", item_id) for item_id in wanted}
        skins = {item_id: self.chances("skin", item_id) for item_id in wanted}
        trainers = {npc for recipe in self.recipes.values() for npc in recipe.get("t", ())}
        spawns = self.instance_spawns()
        dungeons = {}
        for instance_id, instance in self.instances.items():
            entry = {"n": self.official.map_names.get(instance_id)
                     or self.db.name("map", instance_id, instance.n),
                     "l": self.official.instance_levels.get(instance_id) or instance.lv or 0}
            if instance.raid:
                entry["raid"] = True
            entrances = array(instance.x)
            points = []
            for index in range(0, len(entrances) - 2, 3):
                if self.map_name(entrances[index]):
                    points += entrances[index:index + 3]
            if points:
                entry["x"] = points

            inside = spawns.get(instance_id, set())
            npcs = {int(key[1:]) for key in inside if key[0] == "c"}
            objects = {int(key[1:]) for key in inside if key[0] == "o"}
            bosses, boss_npcs = [], set()
            for name, npc_ids, pool in self.instance_bosses(instance_id, instance, npcs):
                boss_npcs.update(npc_ids)
                loot = []
                # Recipes the journal leaves out but this boss is known to drop.
                unlisted = sorted(item_id for item_id, chances in recipe_drops.items() if item_id not in pool
                                  and max(chances.get(npc, 0) for npc in npc_ids or [0]) >= MIN_TRASH_CHANCE)
                extra = {item_id: chance for item_id, (npc, chance) in BOSS_FINDS.items() if npc in npc_ids}
                for item_id in pool + unlisted + list(extra):
                    if self.relevant(item_id, wanted):
                        known = drops.get(item_id) or self.chances("drop", item_id)
                        chance = extra.get(item_id) or max([known.get(npc, 0) for npc in npc_ids] or [0])
                        row = self.db.row("item", item_id)
                        # A zero is a drop nobody has seen: worth listing only for a recipe.
                        if (chance > 0 or row is not None and row[5] == RECIPE_CLASS) and self.item(item_id):
                            loot += [item_id, chance]
                bosses.append(self.boss_entry(name, npc_ids, loot, skins))
            if bosses:
                entry["b"] = bosses
                levels = [boss["l"] for boss in bosses if "l" in boss]
                if levels:
                    # The community database has no level for some of the new dungeons.
                    entry["l"] = entry["l"] or min(levels)
                    if max(levels) > entry["l"]:
                        entry["lm"] = max(levels)
            picture = self.official.map_pictures.get(instance_id)
            if picture:
                entry["p"] = picture
            if instance_id in self.official.wide_pictures:
                entry["pw"] = True
            if instance_id >= FIRST_NEW_INSTANCE:
                entry["new"] = True

            trash, skinned = {}, {}
            for item_id in wanted:
                found = [chance for npc, chance in drops[item_id].items()
                         if npc in npcs and npc not in boss_npcs]
                found += [chance for chest, chance in chests[item_id].items() if chest in objects]
                if found and max(found) >= MIN_TRASH_CHANCE:
                    trash[item_id] = max(found)
                found = [chance for npc, chance in skins[item_id].items() if npc in npcs]
                if found:
                    skinned[item_id] = max(found)
            for field, found in (("t", trash), ("s", skinned)):
                # Recipes first: they are the reason to come back.
                ordered = sorted(found, key=lambda i: (self.db.row("item", i) is None
                                                       or self.db.row("item", i)[5] != RECIPE_CLASS,
                                                       -found[i], i))
                listed = [value for i in ordered if self.item(i)
                          for value in (i, found[i])]
                if listed:
                    entry[field] = listed

            nodes = {}
            for object_id in sorted(objects):
                node = self.db.row("gnode", object_id)
                if node is not None and node.k in ("h", "m", "f") and self.object(object_id):
                    nodes.setdefault(self.objects[object_id]["n"], object_id)
            if nodes:
                entry["g"] = sorted(nodes.values())
            teachers = sorted(npc for npc in npcs & trainers if self.friendly_npc(npc))
            if teachers:
                entry["tr"] = teachers
            quests = [[quest_id, item_id] for quest_id in array(instance.q) if quest_id in quest_items
                      and self.quest(quest_id) for item_id in sorted(quest_items[quest_id])
                      if self.item(item_id)]
            if quests:
                entry["q"] = quests
            dungeons[instance_id] = entry
        return dungeons

    def mark_portraits(self):
        """Display ids of what can be hunted: the client draws the face, so no image is shipped."""
        if self.classic is None:
            return
        for entry in self.items.values():
            for source in entry.get("d", []) + [["c%d" % skin[0]] for skin in entry.get("sk", [])]:
                if source[0].startswith("c"):
                    npc_id = int(source[0][1:])
                    if npc_id in self.classic.models:
                        self.npcs[npc_id]["m"] = self.classic.models[npc_id]

    def build(self):
        self.index_nodes()
        self.index_fishing()
        # Every catch is listed, whether or not a recipe uses it.
        for item_id in (*self.fished, *SEEDS):
            self.item(item_id)
        self.build_recipes()
        self.build_client_recipes()
        self.prune_closed()
        self.mark_set_vendor()
        rules, loot = self.build_disenchant()
        self.build_quests()
        ranks = self.build_ranks()
        dungeons = self.build_dungeons()
        self.boss_sources(dungeons)
        for entry in self.items.values():
            entry.pop("_done", None)
        self.mark_portraits()
        camps = self.build_camps()
        for spell in self.official.cooldowns & set(self.recipes):
            self.recipes[spell]["cd"] = 1
        # Recipes whose only sellers are there during a seasonal event.
        for entry in self.recipes.values():
            vendors = {npc for item in entry.get("i", []) for npc in self.items.get(item, {}).get("v", [])}
            if vendors and vendors <= SEASONAL_VENDORS and not entry.get("t") and not entry.get("a"):
                entry["ev"] = 1
        routes = self.build_routes()
        factions = {ui_map: self.official.zone_factions[ui_map] for ui_map in self.maps
                    if ui_map in self.official.zone_factions}
        meta = {"build": self.official.build}
        cooldown = self.official.durations.get(CAMP_COOLDOWN_SPELL)
        if cooldown:
            meta["campCooldown"] = camp.duration(cooldown)
        return {"routes": routes, "camps": camps, "recipes": self.recipes, "items": self.items, "npcs": self.npcs, "objects": self.objects,
                "quests": self.quests, "maps": self.maps, "deRules": dict(enumerate(rules, 1)), "deLoot": loot,
                "dungeons": dungeons, "ranks": ranks, "factions": factions, "meta": meta}


def lua_value(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return str(int(value)) if value == int(value) else str(value)
    if isinstance(value, str):
        escaped = value.replace("\\", "\\\\").replace('"', '\\"').replace("\r", "").replace("\n", " ")
        return '"%s"' % escaped.replace("|", "||")
    if isinstance(value, list):
        return "{%s}" % ",".join(lua_value(v) for v in value)
    return "{%s}" % ",".join(
        "%s=%s" % (k if isinstance(k, str) else "[%d]" % k, lua_value(v))
        for k, v in value.items() if v is not None)


def lua_file(section, entries):
    # Each chunk is its own function: Lua 5.1 limits the constants of a single one.
    lines = ["-- Generated by tools/build_data.py (client tables, ForeverDB, classic-db). Do not edit.",
             "local _, ns = ...", ""]
    keys = sorted(entries)
    for start in range(0, len(keys), CHUNK):
        chunk = {key: entries[key] for key in keys[start:start + CHUNK]}
        lines.append('ns.Data.add("%s", function() return %s end)' % (section, lua_value(chunk)))
    return "\n".join(lines) + "\n"


def recipe_name(builder, spell):
    spell_row = builder.db.row("spell", spell)
    return (builder.official.spell_names.get(spell)
            or builder.db.name("spell", spell, spell_row.n if spell_row is not None else None))


def translate(data, builder):
    """The names of `data` as `builder` (another language) gives them, by section."""
    builder.recipes = data["recipes"]
    names = {}
    # First, so that bosses placed by the journal carry their dungeon's name below.
    dungeons = builder.build_dungeons()
    builder.boss_sources(dungeons)

    def collect(section, ids, fields_of):
        found = {}
        for key in ids:
            fields = fields_of(key)
            if fields:
                found[key] = fields
        names["en_" + section] = found

    def fields(entry, *keys):
        return {key: entry[key] for key in keys if entry and entry.get(key)}

    def recipe(spell):
        name = recipe_name(builder, spell)
        return {"n": name} if name else None

    collect("recipes", data["recipes"], recipe)
    camps = builder.build_camps()
    collect("camps", data["camps"], lambda key: fields(camps.get(key), "d"))
    collect("items", data["items"], lambda key: fields(builder.item(key, with_sources=False), "n"))
    collect("npcs", data["npcs"], lambda key: fields(builder.npc(key), "n", "s", "dg"))
    # A title nobody has written in this language is hidden rather than left in the other one.
    for key, entry in data["npcs"].items():
        if "s" in entry and "s" not in names["en_npcs"].get(key, {}):
            names["en_npcs"].setdefault(key, {})["s"] = False
    collect("objects", data["objects"], lambda key: fields(builder.object(key), "n", "dg"))
    collect("quests", data["quests"], lambda key: fields(builder.quest(key), "n"))
    collect("maps", data["maps"], builder.map_name)

    def dungeon(key):
        other = dungeons.get(key)
        if other is None:
            return None
        result = fields(other, "n")
        if other.get("b"):
            result["bosses"] = [boss["n"] for boss in other["b"]]
        return result

    collect("dungeons", data["dungeons"], dungeon)
    return names


def main():
    report = []
    source = Path(sys.argv[1]) if len(sys.argv) > 1 else sources.forever(CACHE, report)
    client = sources.official(CACHE, report)
    official = Official(client, SKILLS)
    report.append("client build %s" % official.build)
    classic = None
    dump = sources.classic(CACHE, report)
    if dump:
        try:
            classic = Classic(dump, official.teaches)
        except Exception as error:  # the second opinion is optional
            report.append("classic database unreadable, skipped (%s)" % error)
    database = Database(source)
    unnamed = {npc_id for instance in database.core.inst.values() if instance.b is not None
               for boss in instance.b.values() for npc_id in array(boss.n)
               if database.row("npc", npc_id) is None or not database.row("npc", npc_id)[1]}
    boss_names = sources.item_names(BOSS_NAMES, unnamed, report, sources.NPC_NAME_URL)
    builder = Builder(database, official, classic, boss_names)
    data = builder.build()
    spanish = sources.item_names(SPANISH_NAMES, official.untranslated & set(data["items"]), report)
    for recipe in data["recipes"].values():
        product = recipe.get("m")
        if product in spanish and recipe["n"] == data["items"][product]["n"]:
            recipe["n"] = spanish[product]
    for item_id in official.untranslated & set(spanish) & set(data["items"]):
        data["items"][item_id]["n"] = spanish[item_id]
    report += ["%6d  %s" % (count, label) for label, count in sorted(builder.stats.items())]
    print("\n".join(report))
    (CACHE / "build_report.txt").write_text("\n".join(report) + "\n", encoding="utf-8")
    for section, minimum in MINIMUMS.items():
        if len(data[section]) < minimum:
            raise SystemExit("Only %d %s: keeping the previous data." % (len(data[section]), section))

    staging = OUTPUT.with_name("Data.new")
    staging.mkdir(parents=True, exist_ok=True)
    english = Builder(Database(source, "enUS"), Official(client, SKILLS, client / "enUS"), classic, boss_names)
    data.update(translate(data, english))
    for section, entries in data.items():
        name = "".join(part[0].upper() + part[1:] for part in section.split("_")) + ".lua"
        (staging / name).write_text(lua_file(section, entries), encoding="utf-8", newline="\n")
        print("%-8s %5d entries %8d KB" % (section, len(entries), (staging / name).stat().st_size // 1024))
    OUTPUT.mkdir(exist_ok=True)
    for path in staging.iterdir():
        path.replace(OUTPUT / path.name)
    shutil.rmtree(staging)
    # The data licences require their notices to travel with the data.
    for name in NOTICES:
        shutil.copyfile(source / "ForeverDB" / name, OUTPUT / name)
    (OUTPUT / "LICENSE-ClassicDB.txt").write_text(CLASSIC_NOTICE, encoding="utf-8", newline="\n")
    update_interface(official.build)


def update_interface(build):
    """Keeps the game from flagging Joby as out of date after a patch."""
    major, minor, patch = (int(part) for part in build.split(".")[:3])
    toc = ADDON / "Joby.toc"
    text = toc.read_text(encoding="utf-8")
    interface = major * 10000 + minor * 100 + patch
    toc.write_text(re.sub(r"(?m)^## Interface: \d+", "## Interface: %d" % interface, text),
                   encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
