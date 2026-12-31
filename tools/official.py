"""Facts taken from the game client tables: they win over any community source."""
import csv
import math

CREATE_ITEM = "24"
LEARN_SPELL = "36"


def _rows(folder, table):
    with open(folder / (table + ".csv"), encoding="utf-8-sig", newline="") as stream:
        yield from csv.DictReader(stream)


class Official:
    def __init__(self, folder, skills):
        self.build = folder.name
        self.recipes, self.teaches, self.items = {}, {}, {}
        for row in _rows(folder, "SkillLineAbility"):
            if int(row["SkillLine"]) in skills:
                self.recipes[int(row["Spell"])] = {
                    "s": int(row["SkillLine"]), "l": int(row["MinSkillLineRank"]),
                    "y": int(row["TrivialSkillLineRankLow"]), "r": int(row["TrivialSkillLineRankHigh"])}
        for row in _rows(folder, "SpellReagents"):
            recipe = self.recipes.get(int(row["SpellID"]))
            if recipe is not None:
                recipe["re"] = {int(row["Reagent_%d" % i]): int(row["ReagentCount_%d" % i])
                                for i in range(8) if int(row["Reagent_%d" % i]) > 0}
        for row in _rows(folder, "SpellEffect"):
            spell = int(row["SpellID"])
            if row["Effect"] == LEARN_SPELL:
                self.teaches[spell] = int(row["EffectTriggerSpell"])
            elif row["Effect"] == CREATE_ITEM and spell in self.recipes and int(row["EffectItemType"]) > 0:
                self.recipes[spell]["m"] = int(row["EffectItemType"])
                self.recipes[spell]["c"] = max(1, int(float(row["EffectBasePointsF"])))
        self.spell_names = {int(row["ID"]): row["Name_lang"] for row in _rows(folder, "SpellName")}
        screens = {row["ID"]: int(row["MainImageFileDataID"]) or int(row["NarrowScreenFileDataID"])
                   for row in _rows(folder, "LoadingScreens")}
        self.map_names, self.map_pictures = {}, {}
        for row in _rows(folder, "Map"):
            self.map_names[int(row["ID"])] = row["MapName_lang"]
            if screens.get(row["LoadingScreenID"]):
                self.map_pictures[int(row["ID"])] = screens[row["LoadingScreenID"]]
        self.zone_names = {int(row["ID"]): row["Name_lang"] for row in _rows(folder, "UiMap")}
        areas = {int(row["ID"]): row for row in _rows(folder, "AreaTable")}
        # Subzone id -> name of the zone it belongs to.
        self.area_zones = {}
        for area_id, row in areas.items():
            while int(row["ParentAreaID"]) in areas:
                row = areas[int(row["ParentAreaID"])]
            self.area_zones[area_id] = row["AreaName_lang"]
        for row in _rows(folder, "ItemSparse"):
            stack = max(1, int(row["VendorStackCount"]))
            self.items[int(row["ID"])] = {
                "n": row["Display_lang"],
                "q": int(row["OverallQualityID"]),
                "l": int(row["ItemLevel"]),
                "sell": int(row["SellPrice"]),
                "buy": math.ceil(int(row["BuyPrice"]) / stack),
            }
