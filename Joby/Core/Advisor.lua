local _, ns = ...

local Catalog = ns.Catalog

-- What the player's professions can do next. Pure: the pages only decide how it looks.
local Advisor = {}
ns.Advisor = Advisor

Advisor.RANK_CAP = 75

local NO_COST = 1e9

-- The rank a profession can be raised to right now, if any.
function Advisor.nextRank(catalog, profession)
    local step = math.floor((profession.maxRank or 0) / Advisor.RANK_CAP) + 1
    local rank = profession.skillLine and catalog:ranks(profession.skillLine)[step]
    if rank and rank.req and profession.rank >= rank.req then
        return step
    end
end

-- Chance of a skill point: 3 orange, 2 yellow, 1 green, nil when it gives none.
function Advisor.skillUp(recipe, rank)
    if rank >= recipe.r then
        return nil
    elseif rank >= recipe.g then
        return 1
    elseif rank >= recipe.y then
        return 2
    end
    return 3
end

-- Things worth doing with one profession: { kind, step or count }.
function Advisor.actions(catalog, character, profession)
    local actions, skill = {}, profession.skillLine
    if not skill then
        return actions
    end
    local step = Advisor.nextRank(catalog, profession)
    if step then
        actions[#actions + 1] = { kind = "rank", step = step }
    end
    local recipes = catalog:recipesFor(skill)
    if #recipes > 0 then
        if not character.read[skill] then
            actions[#actions + 1] = { kind = "read" }
        else
            local count = 0
            for _, entry in ipairs(recipes) do
                if Catalog.learnable(entry, profession.rank, character.known) then
                    count = count + 1
                end
            end
            if count > 0 then
                actions[#actions + 1] = { kind = "learn", count = count }
            end
        end
    end
    if ns.Professions.gathers(skill) then
        actions[#actions + 1] = { kind = "gather" }
    end
    return actions
end

-- "Future" is what nobody knows how to get yet. It stops being so by itself once the data names
-- a source, the character has it or somebody sells it. `price(itemId)` is the auction price.
function Advisor.futureRecipe(catalog, character, recipeId, price)
    if character.known[recipeId] or character.sources[recipeId] or catalog:recipeSourced(recipeId) then
        return false
    end
    for _, itemId in ipairs(catalog:recipe(recipeId).i or {}) do
        if price(itemId) then
            return false
        end
    end
    return true
end

-- `have(itemId)` is how many the character owns.
function Advisor.futureItem(catalog, character, itemId, price, have)
    if have(itemId) > 0 or price(itemId) or catalog:itemSourced(itemId) then
        return false
    end
    for _, recipeId in ipairs(catalog:producers(itemId)) do
        if character.known[recipeId] then
            return false
        end
    end
    return true
end

-- Filters that leave the future recipes out, so that they only list what can be acted on.
local HIDE_FUTURE = { missing = true, all = true }

local FILTERS = {
    future = function()
        return true
    end,
    missing = function(entry, _, character)
        return not character.known[entry.id]
    end,
    known = function(entry, _, character)
        return character.known[entry.id] == true
    end,
    learnable = function(entry, profession, character)
        return Catalog.learnable(entry, profession.rank, character.known)
    end,
    favorite = function(entry, _, character)
        return character.favorites[entry.id] == true
    end,
    all = function()
        return true
    end,
}

-- Sort key of a row, higher first; nil leaves the recipe out of that order.
local ORDERS = {
    level = function(entry)
        return -entry.recipe.l
    end,
    profit = function(_, result)
        return result.profit and result.profit > 0 and result.profit or nil
    end,
    saving = function(_, result)
        return result.saving and result.saving > 0 and result.saving or nil
    end,
    -- Best chance first, the cheapest among equals.
    skillup = function(entry, result, profession, character)
        local recipe = entry.recipe
        local chance = Advisor.skillUp(recipe, profession.rank)
        if chance and recipe.l <= profession.rank and character.known[entry.id] then
            return chance * 1e10 - (result.cost or NO_COST)
        end
    end,
}

-- The recipes of a profession for one filter and order.
-- query: { filter, order, matches(name), evaluate(recipeId), price(itemId) }.
-- Rows: { id, recipe, result }.
function Advisor.recipes(catalog, character, profession, query)
    local keep, order = FILTERS[query.filter], ORDERS[query.order]
    local function shown(entry)
        if query.filter ~= "future" and not HIDE_FUTURE[query.filter] then
            return true
        end
        return Advisor.futureRecipe(catalog, character, entry.id, query.price) == (query.filter == "future")
    end
    local rows = {}
    for _, entry in ipairs(catalog:recipesFor(profession.skillLine)) do
        if keep(entry, profession, character) and query.matches(entry.recipe.n) and shown(entry) then
            local result = query.evaluate(entry.id)
            local key
            if query.order == "skillup" then
                key = order(entry, result, profession, character)
            else
                key = order(entry, result)
            end
            if key then
                rows[#rows + 1] =
                    { id = entry.id, recipe = entry.recipe, result = result, key = key, index = #rows }
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.key ~= b.key then
            return a.key > b.key
        end
        return a.index < b.index
    end)
    return rows
end
