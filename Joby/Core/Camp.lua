local _, ns = ...

-- The objects the professions set up at a campfire. Pure.
local Camp = {}
ns.Camp = Camp

-- Some effects are written once per level bracket: {level, text, level, text...}.
function Camp.effect(description, level)
    if type(description) ~= "table" then
        return description
    end
    local text = description[2]
    for index = 1, #description, 2 do
        if level >= description[index] then
            text = description[index + 1]
        end
    end
    return text
end

local function byLevelThenName(a, b)
    if a.recipe.l ~= b.recipe.l then
        return a.recipe.l < b.recipe.l
    end
    return a.recipe.n < b.recipe.n
end

-- One group per profession, the character's own first: { skill, mine, objects = {{id, recipe, camp}} }.
function Camp.groups(catalog, professions)
    local groups, bySkill = {}, {}
    local function group(skill, mine)
        if not bySkill[skill] then
            bySkill[skill] = { skill = skill, mine = mine, objects = {} }
            groups[#groups + 1] = bySkill[skill]
        end
        return bySkill[skill]
    end
    for id, camp in pairs(catalog:section("camps")) do
        local recipe = catalog:recipe(id)
        if recipe then
            table.insert(group(recipe.s, false).objects, { id = id, recipe = recipe, camp = camp })
        end
    end
    local order = {}
    for index, profession in ipairs(professions) do
        local own = profession.skillLine and bySkill[profession.skillLine]
        if own then
            own.mine, order[own.skill] = true, index
        end
    end
    for _, entry in ipairs(groups) do
        table.sort(entry.objects, byLevelThenName)
    end
    table.sort(groups, function(a, b)
        if a.mine ~= b.mine then
            return a.mine
        end
        if a.mine then
            return order[a.skill] < order[b.skill]
        end
        return a.skill < b.skill
    end)
    return groups
end
