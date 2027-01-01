local _, ns = ...

-- Where to gather at a given skill and what is worth the most. Pure.
local Routes = {}
ns.Routes = Routes

local FISHING, SKINNING = 356, ns.Professions.SKINNING
local NODE_SECTIONS = { [182] = "h", [186] = "m" }
-- Zones this far above the character are left for later.
local LEVEL_MARGIN = 5
-- Creature levels taken together when skinning.
local BAND = 3

-- Fishing skill with which nothing gets away, by zone (uiMap). Source: wow.gg/professions/forever/fishing
Routes.FISHING_ZONES = {
    { skill = 25, maps = { 1426, 1429, 1438 } },
    { skill = 75, maps = { 1439, 1432, 1436, 1453, 1455, 1457 } },
    { skill = 150, maps = { 1431, 1433, 1437, 1424, 1440, 1442 } },
    { skill = 225, maps = { 1416, 1417, 1434, 1435, 1443, 1445, 1441 } },
    { skill = 300, maps = { 1425, 1444, 1446, 1447, 1448, 1449, 1422, 1450 } },
}

local function safe(level, playerLevel)
    return not level or level <= playerLevel + LEVEL_MARGIN
end

-- { map, count, level, safe } from a flat {map, count, ...}: reachable first, then the richest.
local function zones(flat, levels, playerLevel)
    local list = {}
    for index = 1, #flat, 2 do
        local level = levels[flat[index]]
        list[#list + 1] = { map = flat[index], count = flat[index + 1], level = level,
            safe = safe(level, playerLevel) }
    end
    table.sort(list, function(a, b)
        if a.safe ~= b.safe then
            return a.safe
        end
        if not a.safe and a.level ~= b.level then
            return a.level < b.level
        end
        return a.count > b.count
    end)
    return list
end

-- Skill a creature of that level asks for.
function Routes.skinSkill(level)
    if level <= 10 then
        return 1
    elseif level <= 20 then
        return (level - 10) * 10
    end
    return level * 5
end

local function skinLevel(skill)
    return math.floor(skill < 100 and skill / 10 + 10 or skill / 5)
end

-- The one with the highest score; nil scores are left out.
local function top(list, score)
    local found, best
    for _, entry in ipairs(list) do
        local value = score(entry)
        if value and (not best or value > best) then
            found, best = entry, value
        end
    end
    return found
end

local function nodes(data, levels, skill, rank, reach, playerLevel, price)
    local open, nextUp = {}, nil
    for _, node in ipairs(data) do
        local pick = { node = node.n, item = node.i, required = node.sk, price = price(node.i),
            zones = zones(node.z, levels, playerLevel) }
        if node.sk <= reach then
            open[#open + 1] = pick
        elseif not nextUp or node.sk < nextUp.required
            or node.sk == nextUp.required and pick.zones[1].count > nextUp.zones[1].count then
            nextUp = pick
        end
    end
    -- Skill points come while the node is not grey; reachable places count before plenty.
    local train = top(open, function(pick)
        local zone = pick.zones[1]
        if rank >= pick.required + 100 or rank >= ns.Guide.TARGET then
            return nil
        end
        local chance = rank < pick.required + 25 and 1 or (pick.required + 100 - rank) / 75
        return chance * zone.count + (zone.safe and 1000000 or 0)
    end)
    local gold = top(open, function(pick)
        return pick.price and pick.price + (pick.zones[1].safe and 1e9 or 0)
    end)
    return train, gold, nextUp
end

local function skins(data, levels, rank, reach, playerLevel, price)
    local highest = skinLevel(reach)
    local function pick(from, to, item)
        local counts, flat = {}, {}
        for level = from, to do
            local entry = data[level]
            if entry and (not item or entry.i == item) then
                item = item or entry.i
                for index = 1, #entry.z, 2 do
                    counts[entry.z[index]] = (counts[entry.z[index]] or 0) + entry.z[index + 1]
                end
            end
        end
        for map, count in pairs(counts) do
            flat[#flat + 1], flat[#flat + 2] = map, count
        end
        if not flat[1] then
            return nil
        end
        return { item = item, price = price(item), from = from, to = to, required = Routes.skinSkill(to),
            zones = zones(flat, levels, playerLevel) }
    end

    local train
    if rank < ns.Guide.TARGET then
        -- Beasts of the character's reach; lower ones when those are too dangerous.
        local to = math.min(highest, playerLevel + LEVEL_MARGIN)
        train = pick(math.max(to - BAND, 1), to)
    end
    local leathers, seen = {}, {}
    for level = math.max(math.min(highest, playerLevel + LEVEL_MARGIN), 1), 1, -1 do
        local item = data[level] and data[level].i
        if item and not seen[item] then
            seen[item] = true
            leathers[#leathers + 1] = pick(math.max(level - BAND, 1), level, item)
        end
    end
    local gold = top(leathers, function(entry)
        return entry.price
    end)
    local nextUp
    for level = highest + 1, highest + 10 do
        if data[level] then
            nextUp = pick(level, level + BAND)
            nextUp.required = Routes.skinSkill(level)
            break
        end
    end
    return train, gold, nextUp
end

local function fishing(catalog, levels, rank, reach, playerLevel, price)
    local function tier(entry)
        local list = {}
        for _, map in ipairs(entry.maps) do
            list[#list + 1] = { map = map, level = levels[map], safe = safe(levels[map], playerLevel) }
        end
        table.sort(list, function(a, b)
            if a.safe ~= b.safe then
                return a.safe
            end
            -- Places with no beasts around (cities) come after the open country.
            return (a.level or math.huge) < (b.level or math.huge)
        end)
        return { required = entry.skill, zones = list }
    end

    local train, nextUp, open = nil, nil, {}
    for _, entry in ipairs(Routes.FISHING_ZONES) do
        local found = tier(entry)
        if entry.skill <= reach or not train then
            if found.zones[1].safe or not train then
                train = found
            end
            if entry.skill <= reach then
                for _, zone in ipairs(found.zones) do
                    open[zone.map] = zone.safe
                end
            end
        else
            nextUp = nextUp or found
        end
    end

    local fish = {}
    for id, item in pairs(catalog:section("items")) do
        for _, map in ipairs(item.fz or {}) do
            if open[map] then
                fish[#fish + 1] = { id = id, item = item }
                break
            end
        end
    end
    table.sort(fish, function(a, b)
        return a.id < b.id
    end)
    local best = top(fish, function(entry)
        return price(entry.id)
    end)
    local gold
    if best then
        local list = {}
        for _, map in ipairs(best.item.fz) do
            if open[map] then
                list[#list + 1] = { map = map, level = levels[map], safe = true }
            end
        end
        gold = { item = best.id, price = price(best.id), zones = list }
    end
    if rank >= ns.Guide.TARGET then
        train = nil
    end
    return train, gold, nextUp
end

-- Up to three suggestions for a gathering profession, each
-- { kind = "train" | "gold" | "next", item, node, required, price, zones, from, to }.
-- `price(itemId)` is the auction price or nil; `bonus` counts towards what can be gathered.
function Routes.gathering(catalog, skill, rank, bonus, playerLevel, price)
    local data = catalog:section("routes")
    local levels, reach = data.zl or {}, rank + (bonus or 0)
    local train, gold, nextUp
    if skill == FISHING then
        train, gold, nextUp = fishing(catalog, levels, rank, reach, playerLevel, price)
    elseif skill == SKINNING and data.s then
        train, gold, nextUp = skins(data.s, levels, rank, reach, playerLevel, price)
    elseif data[NODE_SECTIONS[skill] or ""] then
        train, gold, nextUp = nodes(data[NODE_SECTIONS[skill]], levels, skill, rank, reach, playerLevel, price)
    end
    local list = {}
    local function add(kind, entry)
        if entry then
            local copy = { kind = kind }
            for key, value in pairs(entry) do
                copy[key] = value
            end
            list[#list + 1] = copy
        end
    end
    add("train", train)
    add("gold", gold)
    add("next", nextUp)
    return list
end
