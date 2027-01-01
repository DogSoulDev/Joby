local _, ns = ...

local Catalog = ns.Catalog
local GATHER_KIND = ns.Professions.GATHER_KIND

-- Where the player has gathered. Pure: spots[uiMap] = { { o = node, x, y (tenths of %), n = times, i = item } }.
local Gathering = {}
ns.Gathering = Gathering

-- Two finds this close (tenths of a percent) are the same spot.
local MERGE = 10

local KINDS = {}
for _, kind in pairs(GATHER_KIND) do
    KINDS[kind] = true
end

function Gathering.isNode(object)
    return object ~= nil and KINDS[object.k] == true
end

function Gathering.add(spots, uiMap, node, item, x, y)
    x, y = math.floor(x * 10 + 0.5), math.floor(y * 10 + 0.5)
    local list = spots[uiMap] or {}
    spots[uiMap] = list
    for _, spot in ipairs(list) do
        if spot.o == node and math.abs(spot.x - x) <= MERGE and math.abs(spot.y - y) <= MERGE then
            spot.n, spot.i = spot.n + 1, spot.i or item
            return
        end
    end
    list[#list + 1] = { o = node, x = x, y = y, n = 1, i = item }
    -- The oldest go first, so the saved file never grows without end.
    if #list > ns.Config.SPOTS_PER_MAP then
        table.remove(list, 1)
    end
end

-- "red" cannot gather yet, then the game's own colours by how often it raises the skill.
-- Nil when the level of the node is unknown.
function Gathering.difficulty(required, rank, bonus)
    if not required or not rank then
        return nil
    elseif rank + (bonus or 0) < required then
        return "red"
    elseif rank < required + 25 then
        return "orange"
    elseif rank < required + 50 then
        return "yellow"
    elseif rank < required + 100 then
        return "green"
    end
    return "grey"
end

-- The spots of one gathering profession; `name` narrows them to one resource.
-- Returns { { map, x, y (percentages), name, key, required, item, times } } by map and age.
function Gathering.find(catalog, spots, skill, name)
    local kind, objects, found, maps = GATHER_KIND[skill], catalog:section("objects"), {}, {}
    for uiMap in pairs(spots) do
        maps[#maps + 1] = uiMap
    end
    table.sort(maps)
    for _, uiMap in ipairs(maps) do
        for _, spot in ipairs(spots[uiMap]) do
            local object = objects[spot.o]
            local key = object and object.n:lower()
            if object and object.k == kind and (not name or key == name) then
                found[#found + 1] = { map = uiMap, x = spot.x / 10, y = spot.y / 10, name = object.n,
                    key = key, required = object.sk, item = spot.i, times = spot.n }
            end
        end
    end
    return found
end

-- One entry per resource gathered, the lowest level first: { key, name, required, item, times }.
function Gathering.resources(catalog, spots, skill)
    local byKey, list = {}, {}
    for _, spot in ipairs(Gathering.find(catalog, spots, skill)) do
        local entry = byKey[spot.key]
        if not entry then
            entry = { key = spot.key, name = spot.name, required = spot.required, item = spot.item, times = 0 }
            byKey[spot.key] = entry
            list[#list + 1] = entry
        end
        entry.times = entry.times + spot.times
    end
    table.sort(list, function(a, b)
        if (a.required or 0) ~= (b.required or 0) then
            return (a.required or 0) < (b.required or 0)
        end
        return a.name < b.name
    end)
    return list
end
