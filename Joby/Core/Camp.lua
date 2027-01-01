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

-- One group per profession of the character, in its order: { skill, objects = {{id, recipe, camp}} }.
function Camp.groups(catalog, professions)
    local objects = {}
    for id, camp in pairs(catalog:section("camps")) do
        local recipe = catalog:recipe(id)
        if recipe then
            objects[recipe.s] = objects[recipe.s] or {}
            table.insert(objects[recipe.s], { id = id, recipe = recipe, camp = camp })
        end
    end
    local groups = {}
    for _, profession in ipairs(professions) do
        local list = objects[profession.skillLine]
        if list then
            table.sort(list, byLevelThenName)
            groups[#groups + 1] = { skill = profession.skillLine, objects = list }
        end
    end
    return groups
end
