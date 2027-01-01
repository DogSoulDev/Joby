"""Facts taken from the game client tables: they win over any community source."""
import csv
import math

CREATE_ITEM = "24"
LEARN_SPELL = "36"
SKILL_RANK = "118"
# Item effect that teaches a spell, and binding when picked up.
TEACHES_ON_USE, BIND_ON_PICKUP = "6", "1"
ZONE_FACTIONS = {"0": "C", "2": "A", "4": "H"}
# Group finder entries that are not called like their map.
FINDER_MAPS = {"Stormwind Stockades": 34, "Sunken Temple": 109, "Zul'Farak": 209, "Onyxia": 249,
               "Lower Blackrock Spire": 229, "Upper Blackrock Spire": 229, "Dire Maul - East": 429,
               "Dire Maul - West": 429, "Dire Maul - North": 429, "Hall of Thanes": 3065}


def horde_only(race_mask):
    """0 and -1 mean any race; 77 holds the bits of the four Alliance ones."""
    return race_mask not in (0, -1) and not race_mask & 77


def _rows(folder, table):
    with open(folder / (table + ".csv"), encoding="utf-8-sig", newline="") as stream:
        yield from csv.DictReader(stream)


class Official:
    def __init__(self, folder, skills, names=None):
        """`names` is the folder holding the tables with names in another language."""
        names = names or folder
        self.build = folder.name
        self.recipes, self.teaches, self.items, self.ranks = {}, {}, {}, {}
        for row in _rows(folder, "SkillLineAbility"):
            if int(row["SkillLine"]) in skills and not horde_only(int(row["RaceMasks_0"])):
                self.recipes[int(row["Spell"])] = {
                    "s": int(row["SkillLine"]), "l": int(row["MinSkillLineRank"]),
                    "y": int(row["TrivialSkillLineRankLow"]), "r": int(row["TrivialSkillLineRankHigh"]),
                    # Learnt by itself on taking up the profession.
                    "a": row["AcquireMethod"] == "1"}
        for row in _rows(folder, "SpellReagents"):
            recipe = self.recipes.get(int(row["SpellID"]))
            if recipe is not None:
                recipe["re"] = {int(row["Reagent_%d" % i]): int(row["ReagentCount_%d" % i])
                                for i in range(8) if int(row["Reagent_%d" % i]) > 0}
        # Spell -> {effect index: value}.
        self.values = {}
        for row in _rows(folder, "SpellEffect"):
            spell = int(row["SpellID"])
            self.values.setdefault(spell, {})[int(row["EffectIndex"])] = float(row["EffectBasePointsF"])
            if row["Effect"] == SKILL_RANK and int(row["EffectMiscValue_0"]) in skills:
                # Spell -> (profession, rank) it gives: 1 apprentice ... 4 artisan.
                self.ranks[spell] = (int(row["EffectMiscValue_0"]), int(float(row["EffectBasePointsF"])))
            elif row["Effect"] == LEARN_SPELL:
                self.teaches[spell] = int(row["EffectTriggerSpell"])
            elif row["Effect"] == CREATE_ITEM and spell in self.recipes and int(row["EffectItemType"]) > 0:
                self.recipes[spell]["m"] = int(row["EffectItemType"])
                self.recipes[spell]["c"] = max(1, int(float(row["EffectBasePointsF"])))
        self.spell_names = {int(row["ID"]): row["Name_lang"] for row in _rows(names, "SpellName")}
        screens = {row["ID"]: row for row in _rows(folder, "LoadingScreens")}
        self.map_names, self.map_pictures, self.wide_pictures = {}, {}, set()
        for row in _rows(names, "Map"):
            self.map_names[int(row["ID"])] = row["MapName_lang"]
            screen = screens.get(row["LoadingScreenID"])
            if screen is None:
                continue
            wide = int(screen["MainImageFileDataID"])
            picture = wide or int(screen["NarrowScreenFileDataID"])
            if picture:
                self.map_pictures[int(row["ID"])] = picture
            if wide:
                self.wide_pictures.add(int(row["ID"]))
        self.zone_names = {int(row["ID"]): row["Name_lang"] for row in _rows(names, "UiMap")}
        self._read_instances(folder, names)
        areas = {int(row["ID"]): row for row in _rows(names, "AreaTable")}
        # Subzone id -> name of the zone it belongs to.
        self.area_zones = {}
        # Areas that are a zone themselves, not a part of one.
        self.root_areas = {area_id for area_id, row in areas.items() if int(row["ParentAreaID"]) not in areas}
        for area_id, row in areas.items():
            while int(row["ParentAreaID"]) in areas:
                row = areas[int(row["ParentAreaID"])]
            self.area_zones[area_id] = row["AreaName_lang"]
        # Zone map -> who it belongs to: Alliance, Horde or contested.
        zone_masks = {}
        for row in sorted(areas.values(), key=lambda area: -int(area["ID"])):
            if row["ParentAreaID"] == "0":
                zone_masks[row["AreaName_lang"]] = row["FactionGroupMask"]
        self.zone_factions = {ui_map: ZONE_FACTIONS[zone_masks[name]] for ui_map, name in self.zone_names.items()
                              if zone_masks.get(name) in ZONE_FACTIONS}
        classes = {int(row["ID"]): (int(row["ClassID"]), int(row["SubclassID"])) for row in _rows(folder, "Item")}
        # Hotfixed items reach the English tables before the other languages.
        english = {int(row["ID"]): row for row in _rows(folder / "enUS", "ItemSparse")}
        rows = {int(row["ID"]): row for row in _rows(names, "ItemSparse")}
        self.untranslated = set(english) - set(rows)
        self.english_names = {item_id: row["Display_lang"] for item_id, row in english.items()}
        for item_id, row in {**english, **rows}.items():
            stack = max(1, int(row["VendorStackCount"]))
            item_class, subclass = classes.get(item_id, (0, 0))
            self.items[item_id] = {
                "n": row["Display_lang"],
                "q": int(row["OverallQualityID"]),
                "l": int(row["ItemLevel"]),
                "sell": int(row["SellPrice"]),
                "buy": math.ceil(int(row["BuyPrice"]) / stack),
                "c": item_class,
                "sc": subclass,
                "bop": row["Bonding"] == BIND_ON_PICKUP,
            }
        # Item -> spells cast on using it.
        used = {row["ID"]: int(row["SpellID"]) for row in _rows(folder, "ItemEffect") if row["TriggerType"] == "0"}
        self.uses = {}
        for row in _rows(folder, "ItemXItemEffect"):
            if row["ItemEffectID"] in used:
                self.uses.setdefault(int(row["ItemID"]), []).append(used[row["ItemEffectID"]])
        self.spell_texts = {int(row["ID"]): row["Description_lang"] for row in _rows(names, "Spell")}
        lengths = {row["ID"]: int(row["Duration"]) for row in _rows(folder, "SpellDuration")}
        self.durations = {int(row["SpellID"]): lengths[row["DurationIndex"]]
                          for row in _rows(folder, "SpellMisc")
                          if row["DifficultyID"] == "0" and row["DurationIndex"] in lengths}
        # Spells that cannot be cast again for an hour or more.
        self.cooldowns = {int(row["SpellID"]) for row in _rows(folder, "SpellCooldowns")
                          if max(int(row["RecoveryTime"]), int(row["CategoryRecoveryTime"])) >= 3600000}
        # Recipe spell -> items that teach it.
        effects = {row["ID"]: int(row["SpellID"]) for row in _rows(folder, "ItemEffect")
                   if row["TriggerType"] == TEACHES_ON_USE}
        self.taught_by = {}
        for row in _rows(folder, "ItemXItemEffect"):
            spell = effects.get(row["ItemEffectID"])
            if spell in self.recipes:
                self.taught_by.setdefault(spell, []).append(int(row["ItemID"]))

    def _read_instances(self, folder, names):
        english = folder / "enUS"
        # Map -> [(encounter id, English name, name)] in the order they are fought.
        localized = {row["ID"]: row["Name_lang"] for row in _rows(names, "DungeonEncounter")}
        self.encounters = {}
        # Other difficulties repeat the same fights for other versions of the game.
        rows = [row for row in _rows(english, "DungeonEncounter") if row["DifficultyID"] == "0"]
        for row in sorted(rows, key=lambda row: (int(row["OrderIndex"]), int(row["ID"]))):
            self.encounters.setdefault(int(row["MapID"]), []).append(
                (int(row["ID"]), row["Name_lang"], localized.get(row["ID"]) or row["Name_lang"]))
        # Map -> the level the group finder gives the instance.
        maps = {plain_name(row["MapName_lang"]): int(row["ID"]) for row in _rows(english, "Map")}
        maps.update({plain_name(name): map_id for name, map_id in FINDER_MAPS.items()})
        tuning = {row["ID"]: int(row["MinLevelSquish"]) for row in _rows(folder, "ContentTuning")}
        self.instance_levels = {}
        for row in _rows(english, "LFGDungeons"):
            map_id, level = maps.get(plain_name(row["Name_lang"])), tuning.get(row["ContentTuningID"], 0)
            if map_id and level:
                self.instance_levels[map_id] = min(level, self.instance_levels.get(map_id, level))


def plain_name(name):
    return name.lower().removeprefix("the ")
