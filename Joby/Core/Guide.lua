local _, ns = ...

-- The cheapest way of raising a profession, point by point. Pure.
local Guide = {}
ns.Guide = Guide

Guide.TARGET = 300
-- A recipe is not swapped for another one to save less than this.
local SWITCH_MARGIN = 1.1
-- Rough price of a reagent nobody has priced, from what a vendor pays for it.
local UNPRICED_MARKUP = 4

-- Whether the character can get hold of the recipe without luck.
local function obtainable(catalog, id, recipe, known)
    if known[id] then
        return true
    end
    -- Sold only during a seasonal event.
    if recipe.ev then
        return false
    end
    if recipe.a or (recipe.t and recipe.t[1]) then
        return true
    end
    for _, itemId in ipairs(recipe.i or {}) do
        local item = catalog:item(itemId)
        if item and item.v and item.v[1] then
            return true
        end
    end
    return false
end

local function craftCost(catalog, recipe, unitCost)
    local total, estimated = 0, false
    for index = 1, #recipe.re, 2 do
        local id = recipe.re[index]
        local unit = unitCost(id)
        if not unit then
            local item = catalog:item(id)
            unit, estimated = math.max((item and item.sell or 0) * UNPRICED_MARKUP, 1), true
        end
        total = total + unit * recipe.re[index + 1]
    end
    return total, estimated
end

local function candidates(catalog, skill, known, unitCost)
    local found = {}
    for _, entry in ipairs(catalog:recipesFor(skill)) do
        local recipe = entry.recipe
        -- Recipes on cooldown cannot be repeated to level.
        if not recipe.cd and recipe.re and recipe.re[1] and recipe.r and recipe.y
            and obtainable(catalog, entry.id, recipe, known) then
            local cost, estimated = craftCost(catalog, recipe, unitCost)
            found[#found + 1] = { id = entry.id, learn = recipe.l, yellow = recipe.y, grey = recipe.r,
                cost = cost, estimated = estimated }
        end
    end
    return found
end

-- Chance of a skill point: certain while orange, then falling until the recipe turns grey.
local function chance(candidate, skill)
    if skill < candidate.learn or skill >= candidate.grey then
        return nil
    elseif skill < candidate.yellow then
        return 1
    end
    return (candidate.grey - skill) / (candidate.grey - candidate.yellow)
end

local function best(list, skill, previous)
    local found, score, odds
    for _, candidate in ipairs(list) do
        local probability = chance(candidate, skill)
        if probability and (not score or candidate.cost / probability < score) then
            found, score, odds = candidate, candidate.cost / probability, probability
        end
    end
    local kept = previous and chance(previous, skill)
    if kept and previous.cost / kept <= score * SWITCH_MARGIN then
        return previous, kept
    end
    return found, odds
end

-- Points a piece of advice looks ahead.
local ADVICE_POINTS = 10

-- What is worth crafting right now: { kind = "auction" | "cheap" | "known", id, from, to, crafts,
-- cost, back, estimated }. `resale(recipeId)` is what one craft fetches at auction, or nil.
function Guide.options(catalog, skill, rank, known, unitCost, resale, target)
    local from = math.max(rank, 1)
    local cap = ns.Advisor.RANK_CAP
    local to = math.min(from + ADVICE_POINTS, (math.floor(from / cap) + 1) * cap, target or Guide.TARGET)
    local list = {}
    for _, candidate in ipairs(candidates(catalog, skill, known, unitCost)) do
        local crafts, points = 0, from
        while points < to do
            local odds = chance(candidate, points)
            if not odds then
                break
            end
            crafts, points = crafts + 1 / odds, points + 1
        end
        if points == to and to > from then
            crafts = math.ceil(crafts - 1e-6)
            local sold = resale(candidate.id)
            list[#list + 1] = { id = candidate.id, from = from, to = to, crafts = crafts,
                cost = candidate.cost * crafts, back = sold and sold * crafts, estimated = candidate.estimated }
        end
    end

    local options, taken = {}, {}
    local function pick(kind, score)
        local found, lowest
        for _, option in ipairs(list) do
            local value = score(option)
            if value and (not lowest or value < lowest) then
                found, lowest = option, value
            end
        end
        if found and not taken[found.id] then
            taken[found.id] = true
            found.kind = kind
            options[#options + 1] = found
        end
    end
    -- What it costs once the crafts are sold; only meaningful with auction prices.
    pick("auction", function(option)
        return option.back and option.cost - option.back
    end)
    pick("cheap", function(option)
        return option.cost
    end)
    pick("known", function(option)
        return known[option.id] and option.cost or nil
    end)
    return options
end

-- Steps from `rank` to the target, split at every rank of the profession:
-- { id, from, to, crafts, cost, estimated }; `id` is nil where no recipe gives points.
-- `unitCost(itemId)` is the price of a reagent or nil.
function Guide.build(catalog, skill, rank, known, unitCost, target)
    local list = candidates(catalog, skill, known, unitCost)
    local steps, step, previous = {}, nil, nil
    for points = math.max(rank, 1), (target or Guide.TARGET) - 1 do
        local chosen, odds = best(list, points, previous)
        if not step or step.id ~= (chosen and chosen.id) or points % ns.Advisor.RANK_CAP == 0 then
            step = { id = chosen and chosen.id, from = points, crafts = 0, cost = 0,
                estimated = chosen ~= nil and chosen.estimated }
            steps[#steps + 1] = step
        end
        step.to = points + 1
        if chosen then
            step.crafts = step.crafts + 1 / odds
            step.cost = step.cost + chosen.cost / odds
        end
        previous = chosen
    end
    for _, entry in ipairs(steps) do
        entry.crafts = math.ceil(entry.crafts - 1e-6)
    end
    return steps
end
