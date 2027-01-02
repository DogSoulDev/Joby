local _, ns = ...

-- Turns model values into game styled text.
local L = ns.L

local Format = {}
ns.Format = Format

local QUALITY = {
    [0] = "ff9d9d9d", [1] = "ffffffff", [2] = "ff1eff00", [3] = "ff0070dd", [4] = "ffa335ee", [5] = "ffff8000",
}

Format.VERDICTS = {
    profit = { icon = "Interface\\RaidFrame\\ReadyCheck-Ready", color = "ff20ff20", text = "VERDICT_PROFIT" },
    low = { icon = "Interface\\MoneyFrame\\UI-GoldIcon", color = "ffffd100", text = "VERDICT_LOW" },
    loss = { icon = "Interface\\RaidFrame\\ReadyCheck-NotReady", color = "ffff4040", text = "VERDICT_LOSS" },
    nodata = { icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", color = "ff9d9d9d", text = "VERDICT_NODATA" },
}

Format.ENTRANCE_ICON = "Interface\\Minimap\\Dungeon"

Format.SOURCE_ICONS = {
    trainer = "Interface\\GossipFrame\\TrainerGossipIcon",
    vendor = "Interface\\GossipFrame\\VendorGossipIcon",
    quest = "Interface\\GossipFrame\\AvailableQuestIcon",
    drop = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8",
    dungeon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8",
    world = "Interface\\Icons\\INV_Misc_Map_01",
    container = "Interface\\Icons\\INV_Box_01",
    skin = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
    node = "Interface\\Icons\\INV_Misc_Bag_10",
    fishing = "Interface\\Icons\\Trade_Fishing",
    water = "Interface\\Icons\\Trade_Fishing",
    craft = "Interface\\Icons\\Trade_BlackSmithing",
    disenchant = "Interface\\Icons\\Trade_Engraving",
    auction = "Interface\\MoneyFrame\\UI-GoldIcon",
    note = "Interface\\Icons\\INV_Misc_Note_01",
}

-- A place to travel to, and one where the beasts are too strong.
Format.ZONE_ICON = "Interface\\Icons\\INV_Misc_Map_01"
Format.DANGER_ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"

-- By the kind of the object gathered: herb, mineral vein or fishing pool.
Format.GATHER_ICONS = {
    h = "Interface\\Icons\\Trade_Herbalism",
    m = "Interface\\Icons\\Trade_Mining",
    f = "Interface\\Icons\\Trade_Fishing",
}

-- What is crafted shows the profession that crafts it.
local CRAFT_ICONS = {
    [129] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
    [164] = "Interface\\Icons\\Trade_BlackSmithing",
    [165] = "Interface\\Icons\\Trade_LeatherWorking",
    [171] = "Interface\\Icons\\Trade_Alchemy",
    [185] = "Interface\\Icons\\INV_Misc_Food_15",
    [186] = "Interface\\Icons\\Trade_Mining",
    [197] = "Interface\\Icons\\Trade_Tailoring",
    [202] = "Interface\\Icons\\Trade_Engineering",
    [333] = "Interface\\Icons\\Trade_Engraving",
}

-- How worthwhile a gathering spot is, in the game's own difficulty colours.
Format.DIFFICULTIES = { "red", "orange", "yellow", "green", "grey" }
Format.DIFFICULTY_COLORS = {
    red = { 1, 0.25, 0.25 },
    orange = { 1, 0.5, 0.25 },
    yellow = { 1, 1, 0 },
    green = { 0.25, 0.75, 0.25 },
    grey = { 0.6, 0.6, 0.6 },
}

function Format.difficulty(level)
    local r, g, b = unpack(Format.DIFFICULTY_COLORS[level])
    local code = ("ff%02x%02x%02x"):format(r * 255, g * 255, b * 255)
    return "|c" .. code .. L["SPOT_" .. level:upper()] .. "|r"
end

function Format.color(code, text)
    return "|c" .. code .. text .. "|r"
end

function Format.quality(item)
    return Format.color(QUALITY[item.q] or QUALITY[1], item.n)
end

-- A recipe is as rare as what it makes, or else as the item that teaches it (enchants).
local function recipeQuality(catalog, recipe)
    local item = recipe.m and catalog:item(recipe.m) or recipe.i and catalog:item(recipe.i[1])
    return item and item.q
end

function Format.recipeName(catalog, recipe)
    local quality = recipeQuality(catalog, recipe)
    return quality and Format.color(QUALITY[quality] or QUALITY[1], recipe.n) or recipe.n
end

-- The rarity in words and in its colour, or nil when nothing says which it is.
function Format.rarity(quality)
    return quality and QUALITY[quality] and Format.color(QUALITY[quality], L["RARITY_" .. quality]) or nil
end

-- Second line of a recipe's title: rarity and skill needed.
function Format.recipeInfo(catalog, recipe)
    local parts = {}
    parts[#parts + 1] = Format.rarity(recipeQuality(catalog, recipe))
    if recipe.l > 0 then
        parts[#parts + 1] = L.SKILL_NEEDED:format(recipe.l)
    end
    return table.concat(parts, " · ")
end

local function coin(amount, name)
    return amount .. "|TInterface\\MoneyFrame\\UI-" .. name .. "Icon:0|t"
end

function Format.money(copper)
    if not copper then
        return Format.color("ff9d9d9d", L.VERDICT_NODATA)
    end
    local sign = copper < 0 and "-" or ""
    copper = math.floor(math.abs(copper) + 0.5)
    local gold = math.floor(copper / 10000)
    local silver = math.floor(copper / 100) % 100
    local parts = {}
    if gold > 0 then
        parts[#parts + 1] = coin(gold, "Gold")
    end
    if silver > 0 then
        parts[#parts + 1] = coin(silver, "Silver")
    end
    if copper % 100 > 0 or #parts == 0 then
        parts[#parts + 1] = coin(copper % 100, "Copper")
    end
    return sign .. table.concat(parts, " ")
end

function Format.coords(location)
    return ("%.1f, %.1f"):format(location.x, location.y)
end

local function npcLevel(npc)
    if not npc.a then
        return nil
    end
    local level = npc.a == npc.b and tostring(npc.a) or (npc.a .. "-" .. npc.b)
    return L.LEVEL:format(level)
end

-- What is needed to show a creature ("c12"), and the function that draws its face into a
-- texture; nil for anything else.
local function creatureOf(catalog, key)
    local npc = key and key:sub(1, 1) == "c" and catalog:entity(key)
    if not npc then
        return nil
    end
    local creature = { c = tonumber(key:sub(2)), m = npc.m, name = npc.n }
    return creature, function(texture, redraw)
        return ns.Game.portrait(texture, creature, redraw)
    end
end

-- What is hunted shows its face; vendors and the like keep their icon.
local HUNTED = { drop = true, skin = true, dungeon = true }
local FACE_SIZE = 28

-- One source of an item or recipe as list lines: title, detail and where it is.
function Format.source(catalog, source)
    local kind = source.kind
    local entity = source.key and catalog:entity(source.key)
    local label = L["SOURCE_" .. kind:upper()]
    local name, detail = "", {}
    if kind == "quest" then
        local quest = catalog:section("quests")[source.quest]
        name = quest and quest.n or ""
        local giver = quest and quest.g and catalog:entity(quest.g[1])
        if giver then
            entity, source.key = giver, quest.g[1]
            detail[#detail + 1] = L.QUEST_GIVER:format(giver.n)
        end
    elseif kind == "world" then
        name = L.WORLD_DROP:format(source.count)
    elseif kind == "water" then
        name = catalog:mapName(source.map)
    elseif kind == "note" then
        name = L["HOW_" .. source.note]
    elseif kind == "auction" then
        name = Format.quality(catalog:item(source.item))
    elseif kind == "craft" then
        name = Format.recipeName(catalog, catalog:recipe(source.recipe))
    elseif kind == "disenchant" then
        name = L.DISENCHANT_RANGE:format(L["QUALITY_" .. source.quality], source.minimum, source.maximum)
    elseif entity then
        name = entity.n
        detail[#detail + 1] = npcLevel(entity)
        -- Whether the one to farm can be killed alone; nothing to say about vendors or trainers.
        if entity.r and (kind == "drop" or kind == "skin") then
            detail[#detail + 1] = L["ENEMY_RANK_" .. entity.r]
        end
    end

    -- A container is as far as it can be found: its place is where it comes from.
    local place, spots = entity, nil
    if kind == "container" and source.key and source.key:sub(1, 1) == "i" then
        local origins = catalog:origins(tonumber(source.key:sub(2)))
        place = origins[1] and catalog:entity(origins[1])
        if place then
            local from = L.COMES_FROM:format(place.n)
            if #origins > 1 then
                from = from .. " " .. L.MORE_SOURCES:format(#origins - 1)
            end
            detail[#detail + 1] = from
            spots = {}
            for _, key in ipairs(origins) do
                for _, spawn in ipairs(catalog:positions(catalog:entity(key))) do
                    spots[#spots + 1] = spawn
                end
            end
        else
            detail[#detail + 1] = L.ORIGIN_UNKNOWN
        end
    end

    -- A whole zone has a map but no point in it.
    local location = place and catalog:location(place) or source.map and { map = source.map }
    if place and place.dg then
        detail[#detail + 1] = L.DUNGEON:format(place.dg)
    end
    if location and location.x and location.zone then
        detail[#detail + 1] = location.zone .. " (" .. Format.coords(location) .. ")"
    end
    if source.anywhere then
        detail[#detail + 1] = L.FISH_ANYWHERE
    end
    if source.skill and source.skill > 0 then
        detail[#detail + 1] = L.SKILL_NEEDED:format(source.skill)
    end
    if source.chance and source.chance > 0 then
        -- A container's chance is of what is inside it, so it goes before where to find it.
        local first = kind == "container" and source.key:sub(1, 1) == "i"
        table.insert(detail, first and 1 or #detail + 1, L.CHANCE:format(source.chance))
    end
    if source.price then
        detail[#detail + 1] = Format.money(source.price)
    end
    local icon = Format.SOURCE_ICONS[kind]
    if kind == "node" and entity then
        icon = Format.GATHER_ICONS[entity.k] or icon
    elseif kind == "craft" then
        icon = CRAFT_ICONS[catalog:recipe(source.recipe).s] or icon
    end
    local creature, portrait
    if HUNTED[kind] then
        creature, portrait = creatureOf(catalog, source.key)
    end
    return {
        icon = icon,
        portrait = portrait,
        creature = creature,
        face = FACE_SIZE,
        text = Format.color("ffffd100", label .. ": ") .. name,
        sub = table.concat(detail, " · "),
        reliability = source.level and L["RELIABILITY_" .. source.level],
        location = location,
        key = source.key,
        spots = spots,
        -- What a map pin of this source is called.
        title = place and (place.dg or place.n),
    }
end

-- The way into a dungeon, as one more source line.
function Format.entrance(catalog, dungeon)
    local spots = catalog:entrances(dungeon)
    local first = spots[1]
    local location = first and { map = first[1], zone = catalog:mapName(first[1]), x = first[2] / 10,
        y = first[3] / 10 }
    return {
        icon = Format.ENTRANCE_ICON,
        text = Format.color("ffffd100", L.SOURCE_DUNGEON .. ": ") .. dungeon.n,
        sub = location and (location.zone or "") .. " (" .. Format.coords(location) .. ")" or L.NO_ENTRANCE,
        location = location,
        spots = spots,
        title = dungeon.n,
    }
end
