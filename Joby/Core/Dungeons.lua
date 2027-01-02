local _, ns = ...

-- Which dungeons and which of their loot matter to the player. Pure.
local Dungeons = {}
ns.Dungeons = Dungeons

Dungeons.LEVEL_BANDS = { { 10, 24 }, { 25, 39 }, { 40, 54 }, { 55, 60 } }

function Dungeons.skills(professions)
    local skills = {}
    for _, profession in ipairs(professions) do
        if profession.skillLine then
            skills[profession.skillLine] = true
        end
    end
    return skills
end

-- query: { kind = "all"|"dungeon"|"raid", band = index of LEVEL_BANDS, matches(name) }.
-- The search finds a dungeon by its own name or by one of its bosses.
function Dungeons.matches(dungeon, query)
    local band = Dungeons.LEVEL_BANDS[query.band]
    if query.kind == "raid" and not dungeon.raid or query.kind == "dungeon" and dungeon.raid then
        return false
    end
    if band and (dungeon.l < band[1] or dungeon.l > band[2]) then
        return false
    end
    if query.matches(dungeon.n) then
        return true
    end
    for _, boss in ipairs(dungeon.b or {}) do
        if query.matches(boss.n) then
            return true
        end
    end
    return false
end

-- Only what the player's professions can use.
local function wanted(item, found, query)
    if query.mode == "missing" then
        return found.mine and found.recipe ~= nil and not found.known
    end
    return found.mine and (query.mode ~= "recipes" or found.recipe ~= nil or item.c == 9)
end

local function ownOnly(skills, own)
    local kept = {}
    for _, skill in ipairs(skills) do
        if own[skill] then
            kept[#kept + 1] = skill
        end
    end
    return kept
end

-- Profession loot of a boss or of a plain item list, most useful first.
-- query: { skills, known, mode = "mine"|"recipes"|"missing" }.
function Dungeons.loot(catalog, query, drops, skins)
    local found = catalog:loot(drops, query.skills, query.known)
    catalog:loot(skins, query.skills, query.known, true, found)
    local kept = {}
    for _, entry in ipairs(found) do
        local item = catalog:item(entry.id)
        -- Class books drop too, but belong to no profession.
        if item and (item.c ~= 9 or #entry.professions > 0) and wanted(item, entry, query) then
            -- A material shared with other professions is only labelled with the player's.
            entry.skills = ownOnly(entry.skills, query.skills)
            kept[#kept + 1] = entry
        end
    end
    return catalog.sortLoot(kept)
end

-- Things the player could use and has not learnt. A zero chance is a drop nobody has confirmed.
function Dungeons.countForYou(loot)
    local count = 0
    for _, entry in ipairs(loot) do
        count = count + (entry.mine and not entry.known and entry.chance ~= 0 and 1 or 0)
    end
    return count
end

-- How many of the player's recipes the place holds that are still to learn, and how many are
-- already learned: bosses, other enemies and quest rewards, each recipe once.
function Dungeons.recipes(catalog, query, dungeon)
    local missing, known, seen = 0, 0, {}
    local function add(drops, skins)
        local found = catalog:loot(drops, query.skills, query.known)
        for _, entry in ipairs(catalog:loot(skins, query.skills, query.known, true, found)) do
            if entry.mine and entry.recipe and not seen[entry.recipeId] then
                seen[entry.recipeId] = true
                if entry.known then
                    known = known + 1
                else
                    missing = missing + 1
                end
            end
        end
    end
    for _, boss in ipairs(dungeon.b or {}) do
        add(boss.i, boss.s)
    end
    add(dungeon.t, dungeon.s)
    local quests = catalog:section("quests")
    for _, reward in ipairs(dungeon.q or {}) do
        if quests[reward[1]] then
            add({ reward[2], 0 })
        end
    end
    return missing, known
end

-- The same over every boss, whatever the filter shows.
function Dungeons.totalForYou(catalog, query, dungeon)
    local count = 0
    for _, boss in ipairs(dungeon.b or {}) do
        local found = catalog:loot(boss.i, query.skills, query.known)
        count = count + Dungeons.countForYou(catalog:loot(boss.s, query.skills, query.known, true, found))
    end
    return count
end
