"""Vendors, trainers and drops of the cMaNGOS classic database, used as a second opinion."""
import gzip
import re
from collections import defaultdict

FIELD = re.compile(r"'(?:[^'\\]|\\.|'')*'|[^,]+")
ROW = re.compile(r"\(((?:'(?:[^'\\]|\\.|'')*'|[^()'])*)\)")


class Classic:
    def __init__(self, dump, teaches):
        with gzip.open(dump, "rt", encoding="utf-8", errors="replace") as stream:
            self.text = stream.read()
        templates = list(self._table("creature_template", "Entry", "VendorTemplateId",
                                     "TrainerTemplateId", "LootId", "SkinningLootId"))
        self.vendors = self._linked(templates, 1, "npc_vendor", "npc_vendor_template", "item")
        taught = self._linked(templates, 2, "npc_trainer", "npc_trainer_template", "spell")
        self.trainers = defaultdict(set)
        for spell, npcs in taught.items():
            # Trainers sell a "teaching" spell that learns the recipe.
            self.trainers[spell] |= npcs
            if spell in teaches:
                self.trainers[teaches[spell]] |= npcs
        # Teaching spell -> the books that cast it and the quests that reward it.
        self.books, self.rewards = defaultdict(set), defaultdict(set)
        for item, spell in self._table("item_template", "entry", "spellid_1"):
            if spell in teaches:
                self.books[spell].add(item)
        for quest, spell in self._table("quest_template", "entry", "RewSpellCast"):
            if spell in teaches:
                self.rewards[spell].add(quest)
        # Display ids, to draw portraits.
        self.models = {row[0]: row[1] for row in self._table("creature_template", "Entry", "ModelId1")
                       if row[1] > 0}
        references = self._loot("reference_loot_template")
        self.drops = self._droppers(templates, 3, self._loot("creature_loot_template"), references)
        self.skins = self._droppers(templates, 4, self._loot("skinning_loot_template"), references)
        # Item -> ids of the areas whose open water gives it.
        self.fishing = defaultdict(set)
        for area, rows in self._loot("fishing_loot_template").items():
            for item in self._expand(rows, references, set()):
                self.fishing[item].add(area)
        del self.text

    def _table(self, table, *wanted):
        schema = re.search(r"CREATE TABLE `%s` \((.*?)\n\)" % table, self.text, re.S)
        columns = re.findall(r"^\s*`(\w+)`", schema.group(1), re.M)
        positions = [columns.index(name) for name in wanted]
        for insert in re.finditer(r"^INSERT INTO `%s` VALUES (.*);\r?$" % table, self.text, re.M):
            for row in ROW.finditer(insert.group(1)):
                fields = FIELD.findall(row.group(1))
                yield [int(float(fields[position])) for position in positions]

    def _linked(self, templates, column, direct, shared, value):
        """Value -> creatures offering it, directly or through a shared template."""
        result, by_template = defaultdict(set), defaultdict(list)
        for row in templates:
            if row[column]:
                by_template[row[column]].append(row[0])
        for npc, offered in self._table(direct, "entry", value):
            result[offered].add(npc)
        for template, offered in self._table(shared, "entry", value):
            result[offered].update(by_template.get(template, ()))
        return result

    def _loot(self, table):
        loot = defaultdict(list)
        for entry, item, reference in self._table(table, "entry", "item", "mincountOrRef"):
            loot[entry].append((item, reference))
        return loot

    def _expand(self, rows, references, seen):
        """Items of a loot table, following its references."""
        for item, reference in rows:
            if reference >= 0:
                yield item
            elif -reference not in seen:
                seen.add(-reference)
                yield from self._expand(references.get(-reference, ()), references, seen)

    def _droppers(self, templates, column, loot, references):
        result, resolved = defaultdict(set), {}
        for row in templates:
            loot_id = row[column]
            if loot_id:
                if loot_id not in resolved:
                    resolved[loot_id] = set(self._expand(loot.get(loot_id, ()), references, set()))
                for item in resolved[loot_id]:
                    result[item].add(row[0])
        return result
