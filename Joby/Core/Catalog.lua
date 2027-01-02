local _, ns = ...

-- Read-only queries over the game data. Pure: the data tables are injected.
local Catalog = {}
Catalog.__index = Catalog
ns.Catalog = Catalog

local Professions = ns.Professions
local GATHER_KIND, SKINNING, BOOK_SKILL = Professions.GATHER_KIND, Professions.SKINNING, Professions.BOOK_SKILL
local WORLD_DROP_SOURCES = 5
local WORLD_DROP_CHANCE = 3
local WORLD_DROP_EXAMPLES = 3
local WEAPON, ARMOR, RECIPE_CLASS = 2, 4, 9

function Catalog.new(data)
    return setmetatable({ data = data, cache = {} }, Catalog)
end

function Catalog:section(name)
    return self.data.get(name)
end

-- Derived lists, rebuilt when new data is learnt.
function Catalog:derived()
    if self.revision ~= self.data.revision then
        self.cache, self.revision = {}, self.data.revision
    end
    return self.cache
end

function Catalog:item(id)
    return self:section("items")[id]
end

function Catalog:recipe(id)
    return self:section("recipes")[id]
end

function Catalog:mapName(uiMap)
    return self:section("maps")[uiMap]
end

-- A creature ("c12"), object ("o34") or container item ("i56").
function Catalog:entity(key)
    local kind, id = key:sub(1, 1), tonumber(key:sub(2))
    if kind == "c" then
        return self:section("npcs")[id]
    elseif kind == "o" then
        return self:section("objects")[id]
    end
    return self:item(id)
end

-- Entrances of a dungeon, in the shape of creature positions: {uiMap, x*10, y*10}.
function Catalog:entrances(dungeon)
    local spots, points = {}, dungeon and dungeon.x or {}
    for index = 1, #points, 3 do
        spots[#spots + 1] = { points[index], points[index + 1], points[index + 2] }
    end
    return spots
end

function Catalog:dungeonNamed(name)
    local index = self:derived().dungeonNames
    if not index then
        index = {}
        for _, dungeon in pairs(self:section("dungeons")) do
            index[dungeon.n] = dungeon
        end
        self.cache.dungeonNames = index
    end
    return index[name]
end

-- Where to travel to reach a source: what is inside a dungeon is reached through its entrance.
function Catalog:positions(entity)
    if not entity then
        return {}
    end
    local spots = entity.dg and self:entrances(self:dungeonNamed(entity.dg))
    return spots and spots[1] and spots or entity.p or {}
end

-- First known position: zone name, uiMap and percentage coordinates.
function Catalog:location(entity)
    local spawn = self:positions(entity)[1]
    if not spawn then
        return nil
    end
    return { map = spawn[1], zone = self:mapName(spawn[1]), x = spawn[2] / 10, y = spawn[3] / 10 }
end

local function byLevelThenName(a, b)
    if a.recipe.l ~= b.recipe.l then
        return a.recipe.l < b.recipe.l
    end
    return a.recipe.n < b.recipe.n
end

function Catalog:recipesFor(skill)
    local key = "recipes" .. skill
    if not self:derived()[key] then
        local list = {}
        for id, recipe in pairs(self:section("recipes")) do
            if recipe.s == skill then
                list[#list + 1] = { id = id, recipe = recipe }
            end
        end
        table.sort(list, byLevelThenName)
        self.cache[key] = list
    end
    return self.cache[key]
end

-- Whether a trainer would teach the recipe to the character right now.
function Catalog.learnable(entry, rank, known)
    local recipe = entry.recipe
    return not known[entry.id] and recipe.t ~= nil and recipe.t[1] ~= nil and recipe.l <= rank
end

-- Every material of every profession, by name.
function Catalog:allMaterials()
    if not self:derived().everyMaterial then
        local skills = { [SKINNING] = true }
        for skill in pairs(GATHER_KIND) do
            skills[skill] = true
        end
        for _, recipe in pairs(self:section("recipes")) do
            skills[recipe.s] = true
        end
        self.cache.everyMaterial = self:materialsOf(skills)
    end
    return self.cache.everyMaterial
end

-- The game's own item types, grouped the way players talk about materials.
local TRADE_KINDS = { [1] = "parts", [2] = "parts", [3] = "parts", [5] = "cloth", [6] = "leather",
    [7] = "metal", [8] = "meat", [9] = "herb", [10] = "elemental", [12] = "enchanting" }
Catalog.MATERIAL_KINDS = { "cloth", "leather", "metal", "herb", "meat", "elemental", "enchanting",
    "parts", "consumable", "other" }

function Catalog:materialKind(itemId)
    local item = self:item(itemId)
    if item.c == 0 then
        return "consumable"
    end
    return item.c == 7 and TRADE_KINDS[item.sc] or "other"
end

-- Recipes that consume the item: of one profession, or of all of them.
function Catalog:recipesUsing(itemId, skill)
    local index = self:derived().consumers
    if not index then
        index = {}
        for id, recipe in pairs(self:section("recipes")) do
            for position = 1, #(recipe.re or {}), 2 do
                local reagent = recipe.re[position]
                index[reagent] = index[reagent] or {}
                table.insert(index[reagent], id)
            end
        end
        for _, ids in pairs(index) do
            table.sort(ids)
        end
        self.cache.consumers = index
    end
    local found = {}
    for _, id in ipairs(index[itemId] or {}) do
        if not skill or self:recipe(id).s == skill then
            found[#found + 1] = id
        end
    end
    return found
end

function Catalog:producers(itemId)
    local index = self:derived().producers
    if not index then
        index = {}
        for id, recipe in pairs(self:section("recipes")) do
            if recipe.m then
                index[recipe.m] = index[recipe.m] or {}
                table.insert(index[recipe.m], id)
            end
        end
        for _, ids in pairs(index) do
            table.sort(ids)
        end
        self.cache.producers = index
    end
    return index[itemId] or {}
end

-- Items the profession consumes, or produces from the world for gathering professions.
function Catalog:materials(skill)
    local key = "materials" .. skill
    if not self:derived()[key] then
        local found = {}
        for _, entry in ipairs(self:recipesFor(skill)) do
            local reagents = entry.recipe.re or {}
            for index = 1, #reagents, 2 do
                found[reagents[index]] = true
            end
        end
        local kind = GATHER_KIND[skill]
        for id, item in pairs(self:section("items")) do
            if skill == SKINNING and item.sk then
                found[id] = true
            elseif kind then
                if kind == "f" and item.fz then
                    found[id] = true
                end
                for _, objectId in ipairs(item.g or {}) do
                    local object = self:section("objects")[objectId]
                    if object and object.k == kind then
                        found[id] = true
                    end
                end
            end
        end
        local list = {}
        for id in pairs(found) do
            if self:item(id) then
                list[#list + 1] = id
            end
        end
        table.sort(list, function(a, b)
            return self:item(a).n < self:item(b).n
        end)
        self.cache[key] = list
    end
    return self.cache[key]
end

-- The materials of several professions ({[skill] = true}) together, for searching.
function Catalog:materialsOf(skills)
    local found, list = {}, {}
    for skill in pairs(skills) do
        for _, id in ipairs(self:materials(skill)) do
            if not found[id] then
                found[id] = true
                list[#list + 1] = id
            end
        end
    end
    table.sort(list, function(a, b)
        return self:item(a).n < self:item(b).n
    end)
    return list
end

function Catalog:trainers(skill)
    local found, list = {}, {}
    for _, entry in ipairs(self:recipesFor(skill)) do
        for _, npcId in ipairs(entry.recipe.t or {}) do
            if not found[npcId] and self:section("npcs")[npcId] then
                found[npcId] = true
                list[#list + 1] = npcId
            end
        end
    end
    local npcs = self:section("npcs")
    table.sort(list, function(a, b)
        return npcs[a].n < npcs[b].n
    end)
    return list
end

-- Ranks of a profession by step (1 apprentice ... 4 artisan): requirements and where each is learnt.
function Catalog:ranks(skill)
    return self:section("ranks")[skill] or {}
end

function Catalog:quests(skill)
    local list = {}
    for id, quest in pairs(self:section("quests")) do
        if quest.s == skill then
            list[#list + 1] = id
        end
    end
    local quests = self:section("quests")
    table.sort(list, function(a, b)
        local first, second = quests[a].sv or 0, quests[b].sv or 0
        if first ~= second then
            return first < second
        end
        return a < b
    end)
    return list
end

-- Profession quests the character has yet to do: those in the log first, then those it can take
-- now. `skills` is {[skill] = rank}; `done` and `active` say how the game sees a quest.
function Catalog:pendingQuests(skills, level, done, active)
    local quests, found = self:section("quests"), {}
    local function any(ids, test)
        for _, id in ipairs(ids or {}) do
            if test(id) then
                return true
            end
        end
        return false
    end
    local function available(quest, rank)
        return quest.g and quest.l <= level and quest.sv <= rank
            and (not quest.pa or any(quest.pa, done))
            and not any(quest.pn, function(id)
                return not done(id)
            end)
            -- A branch already chosen closes the others.
            and not any(quest.x, function(id)
                return done(id) or active(id)
            end)
    end
    for id, quest in pairs(quests) do
        local rank = quest.s and skills[quest.s]
        if rank and not done(id) then
            local taken = active(id)
            if taken or not quest.r and available(quest, rank) then
                found[#found + 1] = { id = id, quest = quest, active = taken }
            end
        end
    end
    table.sort(found, function(a, b)
        if a.active ~= b.active then
            return a.active
        end
        if a.quest.sv ~= b.quest.sv then
            return a.quest.sv < b.quest.sv
        end
        return a.id < b.id
    end)
    -- The same errand given by several people is listed once.
    local listed, once = {}, {}
    for _, entry in ipairs(found) do
        local key = entry.quest.s .. entry.quest.n
        if not listed[key] then
            listed[key] = true
            once[#once + 1] = entry
        end
    end
    return once
end

function Catalog:disenchant(itemId)
    local item = self:item(itemId)
    if not item or (item.c ~= WEAPON and item.c ~= ARMOR) then
        return nil
    end
    local rules = self:section("deRules")
    for index = 1, #rules do
        local class, subclass, quality, minimum, maximum, loot = unpack(rules[index])
        if class == item.c and (subclass == -1 or subclass == item.sc) and quality == item.q
            and item.l >= minimum and item.l <= maximum then
            return self:section("deLoot")[loot]
        end
    end
end

-- Which kind of equipment gives the material when disenchanted: one entry per quality.
function Catalog:disenchantedFrom(materialId)
    local byQuality, list = {}, {}
    local loot = self:section("deLoot")
    for _, rule in ipairs(self:section("deRules")) do
        for _, result in ipairs(loot[rule[6]] or {}) do
            if result[1] == materialId then
                local quality, minimum, maximum = rule[3], rule[4], rule[5]
                local range = byQuality[quality]
                if not range then
                    range = { quality = quality, minimum = minimum, maximum = maximum }
                    byQuality[quality] = range
                    list[#list + 1] = range
                end
                range.minimum = math.min(range.minimum, minimum)
                range.maximum = math.max(range.maximum, maximum)
            end
        end
    end
    return list
end

-- Dungeons and raids, easiest first.
function Catalog:dungeons()
    local list = {}
    for id, dungeon in pairs(self:section("dungeons")) do
        list[#list + 1] = { id = id, dungeon = dungeon }
    end
    table.sort(list, function(a, b)
        if a.dungeon.l ~= b.dungeon.l then
            return a.dungeon.l < b.dungeon.l
        end
        return a.dungeon.n < b.dungeon.n
    end)
    return list
end

local function itemIndex(self)
    local index = self:derived().uses
    if not index then
        index = { teaches = {}, usedBy = {} }
        for id, recipe in pairs(self:section("recipes")) do
            for _, itemId in ipairs(recipe.i or {}) do
                index.teaches[itemId] = id
            end
            local reagents = recipe.re or {}
            for position = 1, #reagents, 2 do
                local skills = index.usedBy[reagents[position]] or {}
                skills[recipe.s] = true
                index.usedBy[reagents[position]] = skills
            end
        end
        self.cache.uses = index
    end
    return index
end

-- The recipe an item teaches, if any.
function Catalog:teaches(itemId)
    return itemIndex(self).teaches[itemId]
end

-- Sorted once for each set of professions: thousands of names, redrawn often.
local function byName(self, kind, skills, collect)
    local chosen = {}
    for skill in pairs(skills or {}) do
        chosen[#chosen + 1] = skill
    end
    table.sort(chosen)
    local key = kind .. (skills and table.concat(chosen, ",") or "*")
    if not self:derived()[key] then
        local found, list = {}, {}
        collect(found)
        for id in pairs(found) do
            if self:item(id) then
                list[#list + 1] = id
            end
        end
        table.sort(list, function(a, b)
            return self:item(a).n < self:item(b).n
        end)
        self.cache[key] = list
    end
    return self.cache[key]
end

-- What the recipes of these professions ({[skill] = true}, nil for all) make.
function Catalog:products(skills)
    return byName(self, "products", skills, function(found)
        for _, recipe in pairs(self:section("recipes")) do
            if recipe.m and (not skills or skills[recipe.s]) then
                found[recipe.m] = true
            end
        end
    end)
end

-- The patterns, formulas and the like that teach their recipes.
function Catalog:recipeItems(skills)
    return byName(self, "recipeItems", skills, function(found)
        for itemId, recipeId in pairs(itemIndex(self).teaches) do
            if not skills or skills[self:recipe(recipeId).s] then
                found[itemId] = true
            end
        end
    end)
end

-- Professions that consume the item, as a sorted list of skill lines.
function Catalog:usedBy(itemId)
    local list = {}
    for skill in pairs(itemIndex(self).usedBy[itemId] or {}) do
        list[#list + 1] = skill
    end
    table.sort(list)
    return list
end

-- Profession loot of one source, what matters most to the player first: recipes still
-- missing, then materials, then known recipes, then other professions' things.
-- `drops` is {itemId, chance, ...}; `skinned` marks loot that needs Skinning.
function Catalog:loot(drops, own, known, skinned, into)
    local list = into or {}
    for index = 1, #(drops or {}), 2 do
        local itemId, chance = drops[index], drops[index + 1]
        local recipeId = self:teaches(itemId)
        local recipe = recipeId and self:recipe(recipeId)
        local skills = self:usedBy(itemId)
        -- Who the item is for: the recipe's profession, else whoever consumes it.
        local professions = {}
        if recipe then
            professions[1] = recipe.s
        else
            for index2, skill in ipairs(skills) do
                professions[index2] = skill
            end
            local item = self:item(itemId)
            if #professions == 0 and item and item.c == RECIPE_CLASS then
                professions[1] = BOOK_SKILL[item.sc]
            end
        end
        if skinned then
            professions[#professions + 1] = SKINNING
        end
        local mine = false
        for _, list2 in ipairs({ professions, skills }) do
            for _, skill in ipairs(list2) do
                mine = mine or own[skill] == true
            end
        end
        local learned = recipeId and known[recipeId] and true or false
        local rank
        if mine then
            rank = learned and 3 or recipe and 1 or 2
        else
            rank = recipe and 4 or 5
        end
        list[#list + 1] = { id = itemId, chance = chance, recipeId = recipeId, recipe = recipe,
            skills = skills, professions = professions, mine = mine, known = learned, skinned = skinned,
            rank = rank }
    end
    return list
end

function Catalog.sortLoot(list)
    table.sort(list, function(a, b)
        if a.rank ~= b.rank then
            return a.rank < b.rank
        end
        if a.chance ~= b.chance then
            return a.chance > b.chance
        end
        return a.id < b.id
    end)
    return list
end

local function add(list, kind, key, extra)
    extra = extra or {}
    extra.kind, extra.key = kind, key
    list[#list + 1] = extra
end

-- So many enemies drop it so rarely that hunting one of them is not worth it.
local function worldDrop(item)
    return (item.dn or 0) > WORLD_DROP_SOURCES and item.d[1][2] < WORLD_DROP_CHANCE
end

-- Elites, rares and bosses out in the world that the Alliance can attack and that drop a
-- recipe of the profession still unknown: {key, npc, recipes = {{id, recipe, item, chance}}}.
function Catalog:rares(skill, known)
    local list, byKey = {}, {}
    for _, entry in ipairs(self:recipesFor(skill)) do
        for _, itemId in ipairs(not known[entry.id] and entry.recipe.i or {}) do
            local item = self:item(itemId)
            for _, drop in ipairs(item and item.d and not worldDrop(item) and item.d or {}) do
                local key = drop[1]
                local npc = key:sub(1, 1) == "c" and self:entity(key)
                if npc and npc.r and npc.p and not npc.dg and not (npc.f or ""):find("A") then
                    local enemy = byKey[key]
                    if not enemy then
                        enemy = { key = key, npc = npc, recipes = {}, listed = {} }
                        byKey[key] = enemy
                        list[#list + 1] = enemy
                    end
                    if not enemy.listed[entry.id] then
                        enemy.listed[entry.id] = true
                        enemy.recipes[#enemy.recipes + 1] = { id = entry.id, recipe = entry.recipe,
                            item = itemId, chance = drop[2] }
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b)
        local first, second = a.npc.a or 0, b.npc.a or 0
        if first ~= second then
            return first < second
        end
        if a.npc.n ~= b.npc.n then
            return a.npc.n < b.npc.n
        end
        return a.key < b.key
    end)
    return list
end

-- Where a container item itself comes from: what holds, drops or sells it in a known place.
-- Boxes inside boxes are not followed, so two holding each other never loop.
function Catalog:origins(itemId)
    local item, found = self:item(itemId), {}
    local function consider(key)
        if key:sub(1, 1) ~= "i" and self:positions(self:entity(key))[1] then
            found[#found + 1] = key
        end
    end
    for _, objectId in ipairs(item and item.g or {}) do
        consider("o" .. objectId)
    end
    for _, drop in ipairs(item and item.d or {}) do
        consider(drop[1])
    end
    for _, npcId in ipairs(item and item.v or {}) do
        consider("c" .. npcId)
    end
    return found
end

function Catalog:addDrops(list, item)
    local drops = item.d or {}
    if #drops == 0 then
        return
    end
    local world = worldDrop(item)
    if world then
        add(list, "world", nil, { count = item.dn })
    end
    -- Containers nobody knows where to find say the least, so they come last.
    local nowhere = {}
    for index, drop in ipairs(drops) do
        if world and index > WORLD_DROP_EXAMPLES then
            break
        end
        local entity = self:entity(drop[1])
        if entity then
            local kind = entity.dg and "dungeon" or (drop[1]:sub(1, 1) == "c" and "drop" or "container")
            local lost = drop[1]:sub(1, 1) == "i" and not self:origins(tonumber(drop[1]:sub(2)))[1]
            add(lost and nowhere or list, kind, drop[1], { chance = drop[2], level = drop[3] })
        end
    end
    for _, source in ipairs(nowhere) do
        list[#list + 1] = source
    end
end

function Catalog:addVendors(list, item)
    for index, npcId in ipairs(item.v or {}) do
        add(list, "vendor", "c" .. npcId, { price = item.buy, level = item.vx and item.vx[index] })
    end
end

function Catalog:recipeSources(recipeId)
    local recipe = self:recipe(recipeId)
    local list = {}
    if not recipe then
        return list
    end
    if recipe.a then
        add(list, "note", nil, { note = "AUTO" })
    end
    for index, npcId in ipairs(recipe.t or {}) do
        add(list, "trainer", "c" .. npcId, { level = recipe.tx and recipe.tx[index] })
    end
    for _, itemId in ipairs(recipe.i or {}) do
        local item = self:item(itemId)
        if item then
            if item.how then
                add(list, "note", nil, { note = item.how })
            end
            self:addVendors(list, item)
            for _, questId in ipairs(item.qr or {}) do
                add(list, "quest", nil, { quest = questId })
            end
            self:addDrops(list, item)
            -- What binds when picked up is never for sale.
            if not item.bop then
                add(list, "auction", nil, { item = itemId })
            end
        end
    end
    return list
end

-- Whether the data says where to get a recipe. An auction house line alone does not:
-- it only means the item could be traded.
function Catalog:recipeSourced(recipeId)
    local cache, key = self:derived(), "sourcedRecipe" .. recipeId
    if cache[key] == nil then
        cache[key] = false
        for _, source in ipairs(self:recipeSources(recipeId)) do
            if source.kind ~= "auction" then
                cache[key] = true
                break
            end
        end
    end
    return cache[key]
end

-- The same for a material. Crafting it only counts when that recipe can be got too.
function Catalog:itemSourced(itemId)
    local cache, key = self:derived(), "sourcedItem" .. itemId
    if cache[key] == nil then
        cache[key] = false
        for _, source in ipairs(self:itemSources(itemId)) do
            if source.kind ~= "craft" or self:recipeSourced(source.recipe) then
                cache[key] = true
                break
            end
        end
    end
    return cache[key]
end

function Catalog:itemSources(itemId)
    local item = self:item(itemId)
    local list = {}
    if not item then
        return list
    end
    if item.how then
        add(list, "note", nil, { note = item.how })
    end
    self:addVendors(list, item)
    for _, objectId in ipairs(item.g or {}) do
        local object = self:section("objects")[objectId]
        if object then
            add(list, object.k == "f" and "fishing" or "node", "o" .. objectId, { skill = object.sk })
        end
    end
    local anywhere = {}
    for _, uiMap in ipairs(item.fa or {}) do
        anywhere[uiMap] = true
    end
    for _, uiMap in ipairs(item.fz or {}) do
        add(list, "water", nil, { map = uiMap, level = 0, anywhere = anywhere[uiMap] })
    end
    for _, skin in ipairs(item.sk or {}) do
        add(list, "skin", "c" .. skin[1], { chance = skin[2], level = skin[3] })
    end
    for _, recipeId in ipairs(self:producers(itemId)) do
        add(list, "craft", nil, { recipe = recipeId })
    end
    for _, range in ipairs(self:disenchantedFrom(itemId)) do
        add(list, "disenchant", nil, range)
    end
    self:addDrops(list, item)
    return list
end
