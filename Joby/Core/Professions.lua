local _, ns = ...

local Professions = {}
ns.Professions = Professions

local MAX_SKILL = 1000
local MAX_NAME_BYTES = 80

-- What sets a profession apart, by skill line. Adding one starts here.
local SKINNING = 393
Professions.SKINNING = SKINNING
-- Kind of resource each profession picks up in the world: herbs, mines and fishing pools.
Professions.GATHER_KIND = { [182] = "h", [186] = "m", [356] = "f" }
-- Subclass of a recipe item -> profession, for recipes nothing is known about yet.
Professions.BOOK_SKILL = { 165, 197, 202, 164, 185, 171, 129, 333, 356 }

-- Skinning gathers too, but from creatures instead of places.
function Professions.gathers(skillLine)
    return skillLine == SKINNING or Professions.GATHER_KIND[skillLine] ~= nil
end

local function skill(value)
    if type(value) ~= "number" or value ~= value then
        return 0
    end
    return math.floor(math.max(0, math.min(MAX_SKILL, value)))
end

-- Doubles pipes so external text cannot inject colours, textures or links.
function Professions.escape(text)
    return (text:gsub("|", "||"))
end

-- Converts raw game data into the model shown by the UI, discarding invalid entries.
function Professions.build(rawList)
    local list = {}
    for _, raw in ipairs(rawList) do
        -- In Joby's language, which may not be the game's.
        local name = ns.L and raw.skillLine and rawget(ns.L, "SKILL_" .. raw.skillLine) or raw.name
        if type(name) == "string" and name ~= "" and #name <= MAX_NAME_BYTES then
            local maxRank = skill(raw.maxRank)
            list[#list + 1] = {
                name = Professions.escape(name),
                icon = raw.icon,
                skillLine = raw.skillLine,
                rank = math.min(skill(raw.rank), maxRank),
                maxRank = maxRank,
                bonus = skill(raw.bonus),
            }
        end
    end
    return list
end
