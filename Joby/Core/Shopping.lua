local _, ns = ...

-- The shopping list: { [recipeId] = times to craft it }. Pure.
local Shopping = {}
ns.Shopping = Shopping

Shopping.MAX = 999

-- Recipes on the list that still exist, by name.
function Shopping.recipes(catalog, list)
    local found = {}
    for id, count in pairs(list) do
        local recipe = catalog:recipe(id)
        if recipe then
            found[#found + 1] = { id = id, recipe = recipe, count = count }
        end
    end
    table.sort(found, function(a, b)
        if a.recipe.n ~= b.recipe.n then
            return a.recipe.n < b.recipe.n
        end
        return a.id < b.id
    end)
    return found
end

-- Every material of the whole list added up: { id, need }, by name.
function Shopping.materials(catalog, list)
    local totals, found = {}, {}
    for _, entry in ipairs(Shopping.recipes(catalog, list)) do
        local reagents = entry.recipe.re or {}
        for index = 1, #reagents, 2 do
            local id = reagents[index]
            if not totals[id] then
                totals[id] = { id = id, need = 0 }
                found[#found + 1] = totals[id]
            end
            totals[id].need = totals[id].need + reagents[index + 1] * entry.count
        end
    end
    table.sort(found, function(a, b)
        return catalog:item(a.id).n < catalog:item(b.id).n
    end)
    return found
end

-- How many materials are short and what buying them costs (nil when a price is unknown).
-- count(itemId) is what the character owns; unitCost(itemId) is optional.
function Shopping.missing(materials, count, unitCost)
    local short, cost = 0, 0
    for _, material in ipairs(materials) do
        local lacking = material.need - count(material.id)
        if lacking > 0 then
            short = short + 1
            local unit = unitCost and unitCost(material.id)
            cost = unit and cost and cost + unit * lacking or nil
        end
    end
    return short, cost
end
